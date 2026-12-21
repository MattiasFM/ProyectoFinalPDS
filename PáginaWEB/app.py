import csv
import io
import math
import re
import threading
import time
from collections import deque

import serial
from flask import Flask, jsonify, render_template, request

try:
    import numpy as np
    HAS_NUMPY = True
except ImportError:
    HAS_NUMPY = False

SERIAL_PORT = "COM16"
BAUD_RATE = 921600
NOMINAL_FS_HZ = 250.0
MAX_BUFFER_SAMPLES = 4000
FFT_SIZE = 256

app = Flask(__name__)

lock = threading.Lock()
raw_mv_buf = deque(maxlen=MAX_BUFFER_SAMPLES)
filt_mv_buf = deque(maxlen=MAX_BUFFER_SAMPLES)
timestamps_buf = deque(maxlen=MAX_BUFFER_SAMPLES)
recorded_rows = []
is_recording = False

latest_bpm = 0.0
latest_v_mv = 0.0
latest_filt_mv = 0.0
latest_rr_ms = None
actual_fs_hz = 0.0
beat_seq = 0
last_beat_time = 0.0
last_peak_val = 0.0
serial_status = "Desconectado"
serial_connected = False

LINE_PATTERN = re.compile(
    r"V_mV:(-?\d+),Filt_cMV:(-?\d+),BPM:(-?\d+)"
)


def compute_fft(samples, fs_hz, n_fft=FFT_SIZE):
    n = len(samples)
    if n < 32 or fs_hz <= 1.0:
        return {"n_fft": n_fft, "freqs_hz": [], "mag": [], "dominant_hz": 0.0}

    window_samples = samples[-n_fft:] if n >= n_fft else samples
    m = len(window_samples)

    if HAS_NUMPY:
        x = np.asarray(window_samples, dtype=np.float64)
        x = x - np.mean(x)
        win = np.hanning(m)
        xw = x * win
        spec = np.abs(np.fft.rfft(xw, n=n_fft)) / (m * 0.5)
        freqs = np.fft.rfftfreq(n_fft, d=1.0 / fs_hz)

        # Ignorar bin 0 Hz al buscar frecuencia dominante
        if len(spec) > 1:
            dom_idx = int(np.argmax(spec[1:])) + 1
            dominant_hz = float(freqs[dom_idx])
        else:
            dominant_hz = 0.0

        return {
            "n_fft": n_fft,
            "freqs_hz": [round(float(f), 2) for f in freqs],
            "mag": [round(float(v), 4) for v in spec],
            "dominant_hz": round(dominant_hz, 2),
        }

    # Respaldo en Python puro si numpy no está disponible
    mean_val = sum(window_samples) / m
    xw = [
        (window_samples[i] - mean_val)
        * (0.5 * (1.0 - math.cos(2.0 * math.pi * i / max(1, m - 1))))
        for i in range(m)
    ]
    half = n_fft // 2
    freqs = [round(k * fs_hz / n_fft, 2) for k in range(half + 1)]
    mag = []
    for k in range(half + 1):
        re_sum = 0.0
        im_sum = 0.0
        for i in range(m):
            angle = -2.0 * math.pi * k * i / n_fft
            re_sum += xw[i] * math.cos(angle)
            im_sum += xw[i] * math.sin(angle)
        mag.append(round(math.hypot(re_sum, im_sum) / (m * 0.5), 4))

    dom_hz = freqs[1 + mag[1:].index(max(mag[1:]))] if len(mag) > 1 else 0.0
    return {"n_fft": n_fft, "freqs_hz": freqs, "mag": mag, "dominant_hz": dom_hz}


def serial_reader_loop():
    global latest_bpm, latest_v_mv, latest_filt_mv, latest_rr_ms
    global actual_fs_hz, beat_seq, last_beat_time, last_peak_val
    global serial_status, serial_connected

    msg_times = deque(maxlen=120)
    last_sound_trigger = 0.0

    while True:
        try:
            with serial.Serial(SERIAL_PORT, BAUD_RATE, timeout=0.5) as ser:
                with lock:
                    serial_status = "Conectado"
                    serial_connected = True

                while True:
                    raw = ser.readline()
                    if not raw:
                        with lock:
                            if last_beat_time > 0.0 and (time.monotonic() - last_beat_time) > 3.0:
                                latest_bpm = 0.0
                                latest_rr_ms = None
                        continue

                    text = raw.decode("utf-8", errors="ignore").strip()
                    match = LINE_PATTERN.search(text)
                    if not match:
                        continue

                    now = time.monotonic()
                    v_mv = float(match.group(1))
                    filt_mv = float(match.group(2)) / 100.0
                    bpm = float(match.group(3))

                    msg_times.append(now)
                    if len(msg_times) >= 2:
                        span = msg_times[-1] - msg_times[0]
                        est_hz = (len(msg_times) - 1) / span if span > 0 else NOMINAL_FS_HZ
                    else:
                        est_hz = NOMINAL_FS_HZ

                    with lock:
                        actual_fs_hz = round(min(max(est_hz, 0.0), 1000.0), 1)
                        latest_v_mv = v_mv
                        latest_filt_mv = filt_mv

                        amp = abs(filt_mv)
                        min_refractory = 0.28

                        if bpm > 0:
                            latest_bpm = bpm
                            latest_rr_ms = round(60000.0 / bpm, 0)
                            last_beat_time = now

                            beat_period = 60.0 / max(bpm, 35.0)
                            if (now - last_sound_trigger) >= max(min_refractory, beat_period * 0.90):
                                beat_seq += 1
                                last_sound_trigger = now

                        elif amp > 3.0 and amp > last_peak_val * 1.12 and (now - last_beat_time) >= min_refractory:
                            if last_beat_time > 0.0 and (now - last_beat_time) <= 2.5:
                                latest_rr_ms = round((now - last_beat_time) * 1000.0, 0)
                            last_beat_time = now
                            last_peak_val = amp
                            if (now - last_sound_trigger) >= min_refractory:
                                beat_seq += 1
                                last_sound_trigger = now
                        else:
                            last_peak_val *= 0.96

                        if last_beat_time > 0.0 and (now - last_beat_time) > 3.0:
                            latest_bpm = 0.0
                            latest_rr_ms = None

                        raw_mv_buf.append(v_mv)
                        filt_mv_buf.append(filt_mv)
                        timestamps_buf.append(now)

                        if is_recording:
                            recorded_rows.append([
                                round(now, 4),
                                v_mv,
                                filt_mv,
                                latest_bpm,
                                latest_rr_ms if latest_rr_ms is not None else ""
                            ])

        except Exception:
            with lock:
                serial_status = "Desconectado"
                serial_connected = False
                actual_fs_hz = 0.0
            time.sleep(1.0)


@app.route("/")
def index():
    return render_template("index.html")


@app.route("/api/data")
def api_data():
    window_sec = float(request.args.get("window", 4.0))
    source = request.args.get("source", "filt")
    fft_source = request.args.get("fft_source", source)

    with lock:
        fs_ref = actual_fs_hz if actual_fs_hz > 20.0 else NOMINAL_FS_HZ
        n_samples = max(10, min(len(filt_mv_buf), int(window_sec * fs_ref)))

        raw_list = list(raw_mv_buf)
        filt_list = list(filt_mv_buf)
        buf = raw_list if source == "raw" else filt_list
        plot_sig = buf[-n_samples:] if n_samples > 0 else []

        fft_buf = raw_list if fft_source == "raw" else filt_list
        fft_data = compute_fft(fft_buf, fs_ref, n_fft=FFT_SIZE)

        return jsonify({
            "connected": serial_connected,
            "status": serial_status,
            "bpm": latest_bpm,
            "rr_ms": latest_rr_ms,
            "fs_hz": actual_fs_hz,
            "v_mv": latest_v_mv,
            "filt_mv": latest_filt_mv,
            "beat_seq": beat_seq,
            "recording": is_recording,
            "recorded_count": len(recorded_rows),
            "signal": [round(float(x), 2) for x in plot_sig],
            "raw_signal": [round(float(x), 2) for x in raw_list[-n_samples:]] if n_samples > 0 else [],
            "filt_signal": [round(float(x), 2) for x in filt_list[-n_samples:]] if n_samples > 0 else [],
            "fft": fft_data,
        })


@app.route("/api/record", methods=["POST"])
def toggle_record():
    global is_recording, recorded_rows
    action = request.json.get("action") if request.is_json else None

    with lock:
        if action == "start":
            recorded_rows = [["timestamp_s", "v_mv", "filt_mv", "bpm", "rr_ms"]]
            is_recording = True
            return jsonify({"recording": True, "count": 0})
        else:
            is_recording = False
            output = io.StringIO()
            writer = csv.writer(output)
            writer.writerows(recorded_rows)
            csv_data = output.getvalue()
            count = max(0, len(recorded_rows) - 1)
            return jsonify({"recording": False, "count": count, "csv": csv_data})


if __name__ == "__main__":
    t = threading.Thread(target=serial_reader_loop, daemon=True)
    t.start()
    app.run(host="127.0.0.1", port=5000, debug=False)

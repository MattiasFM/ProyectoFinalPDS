clear; clc; close all;
set(0,'DefaultFigureWindowStyle','docked');

%% 1. Configuracion general
fs = 250.0;                 % Frecuencia de muestreo [Hz]
f_hp = 0.5;                 % Corte inferior banda util [Hz]
f_lp = 40.0;                % Corte superior banda util [Hz]
f_notch = 60.0;             % Frecuencia de red [Hz]
q_notch = 30.0;             % Factor de calidad del notch
fir_order = 100;            % Orden FIR base (100 -> 101 taps por etapa)

%% 2. Localizar el CSV mas reciente (prioriza ecg_pds_*.csv)
searchDirs = {pwd, fullfile(pwd, '..'), fullfile(getenv('USERPROFILE'), 'Downloads')};
files = [];
for i = 1:numel(searchDirs)
    d = searchDirs{i};
    if isfolder(d)
        f1 = dir(fullfile(d, 'ecg_pds_*.csv'));
        if ~isempty(f1)
            files = [files; f1]; %#ok<AGROW>
        end
    end
end
if isempty(files)
    for i = 1:numel(searchDirs)
        d = searchDirs{i};
        if isfolder(d)
            f2 = dir(fullfile(d, '*.csv'));
            if ~isempty(f2)
                files = [files; f2]; %#ok<AGROW>
            end
        end
    end
end
assert(~isempty(files), 'No se encontro ningun archivo .csv en las carpetas de busqueda.');

[~, idxNewest] = max([files.datenum]);
csvPath = fullfile(files(idxNewest).folder, files(idxNewest).name);
fprintf('Archivo seleccionado: %s\n', csvPath);

%% 3. Cargar senal y determinar amplitud
T = readtable(csvPath);
varNames = lower(T.Properties.VariableNames);
if any(strcmp(varNames, 'v_mv'))
    x_raw = double(T{:, strcmp(varNames, 'v_mv')});
elseif any(strcmp(varNames, 'filt_mv'))
    x_raw = double(T{:, strcmp(varNames, 'filt_mv')});
else
    x_raw = double(T{:, min(2, width(T))});
end
x_raw = x_raw(~isnan(x_raw));
N = numel(x_raw);
t = (0:N-1).' / fs;

% Centrar en DC para analisis AC
x_ac = x_raw - mean(x_raw);
vpp_mv = max(x_ac) - min(x_ac);
rms_mv = rms(x_ac);
crest_factor = max(abs(x_ac)) / (rms_mv + eps);

%% 4. Ancho de banda efectivo (95% y 99% de energia) y FFT
[f_fft, mag_fft_raw, bw95_raw, bw99_raw, f_peak_raw] = compute_spectrum_bw(x_ac, fs, f_hp);
p60_raw = band_power(f_fft, mag_fft_raw.^2, f_notch - 1.5, f_notch + 1.5);
p_tot_raw = band_power(f_fft, mag_fft_raw.^2, f_hp, fs/2) + eps;
ratio_60_raw_db = 10*log10(p60_raw / p_tot_raw + eps);

%% 5. Diseno IIR (SOS: HP + Notch + LP) y FIR (bandpass + notch en cascada)
% 5a) IIR en secciones de segundo orden (HP unificado con f_hp)
[b_hp, a_hp] = butter(1, f_hp/(fs/2), 'high');
sos_hp = tf2sos(b_hp, a_hp);

wo = f_notch / (fs/2);
bw = wo / q_notch;
[b_n, a_n] = iirnotch(wo, bw);
sos_n = tf2sos(b_n, a_n);

[b_lp, a_lp] = butter(2, f_lp/(fs/2), 'low');
sos_lp = tf2sos(b_lp, a_lp);

sos_iir = [sos_hp; sos_n; sos_lp];
y_iir = sosfilt(sos_iir, x_ac);

% 5b) FIR pasa-banda (f_hp - f_lp) + muesca FIR en 60 Hz normalizado en banda util
b_fir_bp = fir1(fir_order, [f_hp, f_lp]/(fs/2), 'bandpass', hamming(fir_order + 1));
b_fir_notch = fir1(fir_order, [57, 63]/(fs/2), 'stop', hamming(fir_order + 1));
b_fir = conv(b_fir_bp, b_fir_notch);
[h_tmp, f_tmp] = freqz(b_fir, 1, 2048, fs);
mask_pass = (f_tmp >= 5) & (f_tmp <= 35);
b_fir = b_fir / (max(abs(h_tmp(mask_pass))) + eps);

y_fir = filter(b_fir, 1, x_ac);

% Alineacion solo para visualizacion temporal (sin alterar el retardo real)
gd_fir_all = grpdelay(b_fir, 1, 1024, fs);
delay_fir_samples = max(0, round(mean(gd_fir_all)));
if delay_fir_samples > 0 && delay_fir_samples < N
    y_fir_plot = [y_fir(delay_fir_samples+1:end); zeros(delay_fir_samples, 1)];
else
    y_fir_plot = y_fir;
end

%% 6. Evaluacion de SNR (estimado en banda), atenuacion, retardo y costo
[snr_raw_db, snr_iir_db, att60_iir_db, att80_iir_db, delay_iir_ms, mac_iir] = ...
    evaluate_metrics(x_ac, y_iir, sos_iir, [], fs, f_hp, f_lp, f_notch);

[~, snr_fir_db, att60_fir_db, att80_fir_db, delay_fir_ms, mac_fir] = ...
    evaluate_metrics(x_ac, y_fir, [], b_fir, fs, f_hp, f_lp, f_notch);

%% 7. Extraccion de parametro fisiologico (descartando borde inicial de 0.5 s)
ecg_metrics = extract_ecg_params(t, y_iir, fs);

%% 8. Imprimir resumen en consola
fprintf('\n=== RESUMEN TECNICO ECG (SILABO PDS) ===\n');
fprintf('Muestras: %d | Duracion: %.2f s | Fs: %.1f Hz\n', N, t(end), fs);
fprintf('Amplitud AC: Vpp = %.3f mV | RMS = %.3f mV | Factor cresta = %.2f\n', vpp_mv, rms_mv, crest_factor);
fprintf('Ancho de banda (senal): Pico = %.2f Hz | BW95 = %.2f Hz | BW99 = %.2f Hz | Pot60Hz/Total = %.2f dB\n', ...
    f_peak_raw, bw95_raw, bw99_raw, ratio_60_raw_db);
fprintf('BPM promedio: %.1f | RR medio: %.1f ms | SDNN: %.1f ms | RMSSD: %.1f ms | Latidos validos: %d\n', ...
    ecg_metrics.bpm, ecg_metrics.rr_mean_ms, ecg_metrics.sdnn_ms, ecg_metrics.rmssd_ms, ecg_metrics.beats);
fprintf('Nota: SNR reportado es estimado por banda; FIR tiene %d taps (retardo real %.1f ms).\n', ...
    numel(b_fir), delay_fir_ms);

fprintf('\n%-22s | %-12s | %-12s\n', 'Metrica', 'IIR (SOS)', 'FIR (Cascada)');
fprintf('------------------------------------------------------\n');
fprintf('%-22s | %10.2f dB | %10.2f dB\n', 'SNR entrada (est.)', snr_raw_db, snr_raw_db);
fprintf('%-22s | %10.2f dB | %10.2f dB\n', 'SNR salida (est.)', snr_iir_db, snr_fir_db);
fprintf('%-22s | %10.2f dB | %10.2f dB\n', 'Atenuacion 60 Hz', att60_iir_db, att60_fir_db);
fprintf('%-22s | %10.2f dB | %10.2f dB\n', 'Atenuacion 80 Hz', att80_iir_db, att80_fir_db);
fprintf('%-22s | %10.2f ms | %10.2f ms\n', 'Retardo grupo', delay_iir_ms, delay_fir_ms);
fprintf('%-22s | %10d    | %10d\n', 'MACs/muestra', mac_iir, mac_fir);

%% 9. Guardar tabla CSV y figuras para el informe
outDir = fullfile(files(idxNewest).folder, 'resultados_pds_matlab');
if ~isfolder(outDir), mkdir(outDir); end

resTable = table( ...
    ["SNR_salida_est_dB"; "Atenuacion_60Hz_dB"; "Atenuacion_80Hz_dB"; "Retardo_grupo_ms"; "MACs_por_muestra"], ...
    [snr_iir_db; att60_iir_db; att80_iir_db; delay_iir_ms; double(mac_iir)], ...
    [snr_fir_db; att60_fir_db; att80_fir_db; delay_fir_ms; double(mac_fir)], ...
    'VariableNames', {'Metrica', 'IIR_SOS', 'FIR_Cascada'});
writetable(resTable, fullfile(outDir, 'comparacion_fir_iir.csv'));

% Figura 1: Respuesta en frecuencia y fase
[h_iir, f_h] = freqz(sos_iir, 2048, fs);
[h_fir, ~]   = freqz(b_fir, 1, 2048, fs);

isDocked = strcmpi(get(0, 'DefaultFigureWindowStyle'), 'docked');
if isDocked
    fig1 = figure;
else
    fig1 = figure('Position', [100 100 1200 700]);
end
subplot(2,1,1);
plot(f_h, 20*log10(abs(h_iir)+eps), 'LineWidth', 1.4); hold on;
plot(f_h, 20*log10(abs(h_fir)+eps), 'LineWidth', 1.4);
grid on; xlim([0 fs/2]); ylim([-120 10]);
xlabel('Frecuencia (Hz)'); ylabel('Magnitud (dB)');
title(sprintf('Comparacion Magnitud IIR (HP %.1f Hz + Notch + LP) vs FIR (%d taps)', f_hp, numel(b_fir)));
legend('IIR (SOS)', 'FIR (Cascada)');

subplot(2,1,2);
plot(f_h, unwrap(angle(h_iir)), 'LineWidth', 1.4); hold on;
plot(f_h, unwrap(angle(h_fir)), 'LineWidth', 1.4);
grid on; xlim([0 fs/2]);
xlabel('Frecuencia (Hz)'); ylabel('Fase (rad)');
title('Fase Desenvuelta');
legend('IIR (SOS)', 'FIR (Cascada)');
exportgraphics(fig1, fullfile(outDir, 'respuesta_frecuencia_fase.png'), 'Resolution', 200);

% Figura 2: Tiempo (alineado para comparacion visual), FFT y picos R
if isDocked
    fig2 = figure;
else
    fig2 = figure('Position', [120 120 1200 750]);
end
nShow = min(N, round(5*fs));
subplot(3,1,1);
plot(t(1:nShow), x_ac(1:nShow), 'Color', [0.6 0.6 0.6]); hold on;
plot(t(1:nShow), y_iir(1:nShow), 'LineWidth', 1.2);
plot(t(1:nShow), y_fir_plot(1:nShow), '--', 'LineWidth', 1.1);
grid on; xlabel('Tiempo (s)'); ylabel('mV');
title(sprintf('Senal ECG: Entrada vs IIR vs FIR (FIR alineado -%.0f ms para visualizacion)', delay_fir_ms));
legend('Entrada AC', 'IIR', 'FIR (alineado)');

subplot(3,1,2);
plot(f_fft, 20*log10(mag_fft_raw + eps), 'LineWidth', 1.2);
grid on; xlim([0 fs/2]);
xlabel('Frecuencia (Hz)'); ylabel('Magnitud (dB)');
title(sprintf('Espectro FFT (BW95 = %.2f Hz, Pico = %.2f Hz)', bw95_raw, f_peak_raw));

subplot(3,1,3);
plot(t, y_iir, 'b'); hold on;
if ~isempty(ecg_metrics.r_locs)
    plot(t(ecg_metrics.r_locs), y_iir(ecg_metrics.r_locs), 'ro', 'MarkerSize', 5);
end
grid on; xlabel('Tiempo (s)'); ylabel('mV');
title(sprintf('Deteccion de Picos R -> %.1f BPM (RR = %.1f ms, SDNN = %.1f ms)', ...
    ecg_metrics.bpm, ecg_metrics.rr_mean_ms, ecg_metrics.sdnn_ms));
exportgraphics(fig2, fullfile(outDir, 'tiempo_fft_picos_r.png'), 'Resolution', 200);

fprintf('Resultados guardados en: %s\n', outDir);

%% Funciones auxiliares
function [f, mag, bw95, bw99, f_peak] = compute_spectrum_bw(x, fs, f_min)
    N = numel(x);
    w = hann(N);
    X = fft(x .* w);
    nHalf = floor(N/2) + 1;
    f = (0:nHalf-1).' * (fs / N);
    mag = abs(X(1:nHalf)) / (sum(w)/2);
    psd = mag.^2;

    mask = (f >= f_min) & (f <= fs/2);
    fb = f(mask);
    pb = psd(mask);
    cdf = cumsum(pb) / (sum(pb) + eps);

    bw95 = fb(min(numel(fb), find(cdf >= 0.95, 1, 'first'))) - f_min;
    bw99 = fb(min(numel(fb), find(cdf >= 0.99, 1, 'first'))) - f_min;
    [~, imax] = max(pb);
    f_peak = fb(imax);
end

function p = band_power(f, psd, f1, f2)
    m = (f >= f1) & (f <= f2);
    p = sum(psd(m));
end

function [snr_in_db, snr_out_db, att60_db, att80_db, delay_ms, macs] = ...
        evaluate_metrics(x_in, y_out, sos_iir, b_fir, fs, f_hp, f_lp, f_notch)
    [b_sig, a_sig] = butter(4, [f_hp, f_lp]/(fs/2), 'bandpass');
    [b_noi, a_noi] = butter(4, 45/(fs/2), 'high');

    sig_est = filter(b_sig, a_sig, y_out);
    noi_in  = filter(b_noi, a_noi, x_in);
    noi_out = filter(b_noi, a_noi, y_out);

    p_sig = mean(sig_est.^2) + eps;
    snr_in_db  = 10*log10(p_sig / (mean(noi_in.^2) + eps));
    snr_out_db = 10*log10(p_sig / (mean(noi_out.^2) + eps));

    if ~isempty(sos_iir)
        h = freqz(sos_iir, [f_notch, 80], fs);
        gd = grpdelay(sos_iir, linspace(f_hp, f_lp, 100), fs);
        nSec = size(sos_iir, 1);
        macs = nSec * 5;
    else
        h = freqz(b_fir, 1, [f_notch, 80], fs);
        gd = grpdelay(b_fir, 1, linspace(f_hp, f_lp, 100), fs);
        macs = numel(b_fir);
    end

    att60_db = -20*log10(abs(h(1)) + eps);
    att80_db = -20*log10(abs(h(2)) + eps);
    delay_ms = mean(gd) / fs * 1000;
end

function out = extract_ecg_params(t, y, fs)
    y_norm = y / (max(abs(y)) + eps);
    minDist = round(0.35 * fs);
    minProm = 0.35;
    try
        [~, locs] = findpeaks(y_norm, 'MinPeakDistance', minDist, 'MinPeakProminence', minProm);
    catch
        locs = [];
        for k = 2:numel(y_norm)-1
            if y_norm(k) > y_norm(k-1) && y_norm(k) >= y_norm(k+1) && y_norm(k) > minProm
                if isempty(locs) || (k - locs(end)) >= minDist
                    locs(end+1) = k; %#ok<AGROW>
                end
            end
        end
    end

    % Descartar picos en los primeros 0.5 s por transitorio inicial
    minSample = round(0.5 * fs);
    locs = locs(locs > minSample);

    out.r_locs = locs;
    out.beats = numel(locs);
    if numel(locs) >= 2
        rr_s = diff(t(locs));
        rr_ms = rr_s * 1000;
        out.rr_mean_ms = mean(rr_ms);
        out.bpm = 60 / mean(rr_s);
        out.sdnn_ms = std(rr_ms);
        out.rmssd_ms = sqrt(mean(diff(rr_ms).^2));
    else
        out.rr_mean_ms = NaN;
        out.bpm = NaN;
        out.sdnn_ms = NaN;
        out.rmssd_ms = NaN;
    end
end

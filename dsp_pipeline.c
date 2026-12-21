#include "dsp_pipeline.h"
#include <math.h>
#include <string.h>

#ifndef M_PI
#define M_PI 3.14159265358979323846f
#endif

typedef struct {
    float b0, b1, b2;
    float a1, a2;
    float z1, z2;
} Biquad_t;

static Biquad_t hp_filter;
static Biquad_t notch_filter;
static Biquad_t lp_filter;

static float fft_ring[DSP_FFT_SIZE];
static float fft_mag[DSP_FFT_SIZE / 2U];
static uint16_t fft_write_idx = 0U;
static volatile bool fft_ready = false;

static uint32_t sample_counter = 0U;
static uint32_t last_beat_sample = 0U;
static bool     have_last_beat = false;
static uint32_t refractory_left = 0U;

static float prev_prev_filt = 0.0f;
static float prev_filt = 0.0f;
static float peak_envelope = 0.40f;
static float heart_rate_bpm = 0.0f;

static float biquad_process(Biquad_t *bq, float x)
{
    float y = bq->b0 * x + bq->z1;
    bq->z1 = bq->b1 * x - bq->a1 * y + bq->z2;
    bq->z2 = bq->b2 * x - bq->a2 * y;
    return y;
}

static void biquad_init_highpass(Biquad_t *bq, float fs, float fc, float q)
{
    float w0 = 2.0f * (float)M_PI * fc / fs;
    float c = cosf(w0), s = sinf(w0);
    float alpha = s / (2.0f * q);
    float a0 = 1.0f + alpha;
    bq->b0 = ((1.0f + c) * 0.5f) / a0;
    bq->b1 = (-(1.0f + c)) / a0;
    bq->b2 = ((1.0f + c) * 0.5f) / a0;
    bq->a1 = (-2.0f * c) / a0;
    bq->a2 = (1.0f - alpha) / a0;
    bq->z1 = bq->z2 = 0.0f;
}

static void biquad_init_lowpass(Biquad_t *bq, float fs, float fc, float q)
{
    float w0 = 2.0f * (float)M_PI * fc / fs;
    float c = cosf(w0), s = sinf(w0);
    float alpha = s / (2.0f * q);
    float a0 = 1.0f + alpha;
    bq->b0 = ((1.0f - c) * 0.5f) / a0;
    bq->b1 = (1.0f - c) / a0;
    bq->b2 = ((1.0f - c) * 0.5f) / a0;
    bq->a1 = (-2.0f * c) / a0;
    bq->a2 = (1.0f - alpha) / a0;
    bq->z1 = bq->z2 = 0.0f;
}

static void biquad_init_notch(Biquad_t *bq, float fs, float f0, float q)
{
    float w0 = 2.0f * (float)M_PI * f0 / fs;
    float c = cosf(w0), s = sinf(w0);
    float alpha = s / (2.0f * q);
    float a0 = 1.0f + alpha;
    bq->b0 = 1.0f / a0;
    bq->b1 = (-2.0f * c) / a0;
    bq->b2 = 1.0f / a0;
    bq->a1 = (-2.0f * c) / a0;
    bq->a2 = (1.0f - alpha) / a0;
    bq->z1 = bq->z2 = 0.0f;
}

static void fft_radix2(float *real, float *imag, uint16_t n)
{
    uint16_t j = 0U;
    for (uint16_t i = 0U; i < n; i++)
    {
        if (i < j)
        {
            float tr = real[i]; real[i] = real[j]; real[j] = tr;
            float ti = imag[i]; imag[i] = imag[j]; imag[j] = ti;
        }
        uint16_t m = n >> 1;
        while (m >= 1U && j >= m) { j -= m; m >>= 1; }
        j += m;
    }

    for (uint16_t s = 2U; s <= n; s <<= 1)
    {
        float ang = -2.0f * (float)M_PI / (float)s;
        float wlen_r = cosf(ang), wlen_i = sinf(ang);
        uint16_t half = s >> 1;

        for (uint16_t i = 0U; i < n; i += s)
        {
            float w_r = 1.0f, w_i = 0.0f;
            for (uint16_t k = 0U; k < half; k++)
            {
                uint16_t idx1 = i + k, idx2 = idx1 + half;
                float tr = w_r * real[idx2] - w_i * imag[idx2];
                float ti = w_r * imag[idx2] + w_i * real[idx2];
                real[idx2] = real[idx1] - tr;
                imag[idx2] = imag[idx1] - ti;
                real[idx1] += tr;
                imag[idx1] += ti;

                float next_wr = w_r * wlen_r - w_i * wlen_i;
                w_i = w_r * wlen_i + w_i * wlen_r;
                w_r = next_wr;
            }
        }
    }
}

static void dsp_compute_fft_hann(void)
{
    float real[DSP_FFT_SIZE];
    float imag[DSP_FFT_SIZE];

    for (uint16_t n = 0U; n < DSP_FFT_SIZE; n++)
    {
        uint16_t ring_idx = (fft_write_idx + n) % DSP_FFT_SIZE;
        float w = 0.5f * (1.0f - cosf(2.0f * (float)M_PI * (float)n / (float)(DSP_FFT_SIZE - 1U)));
        real[n] = fft_ring[ring_idx] * w;
        imag[n] = 0.0f;
    }

    fft_radix2(real, imag, DSP_FFT_SIZE);

    for (uint16_t k = 0U; k < (DSP_FFT_SIZE / 2U); k++)
    {
        fft_mag[k] = sqrtf(real[k] * real[k] + imag[k] * imag[k]) / (float)DSP_FFT_SIZE;
    }
    fft_ready = true;
}

void DSP_Init(void)
{
    biquad_init_highpass(&hp_filter, DSP_FS_HZ, 0.5f, 0.707f);
    biquad_init_notch(&notch_filter, DSP_FS_HZ, 60.0f, 30.0f);
    biquad_init_lowpass(&lp_filter, DSP_FS_HZ, 40.0f, 0.707f);

    memset(fft_ring, 0, sizeof(fft_ring));
    memset(fft_mag, 0, sizeof(fft_mag));
    fft_write_idx = 0U;
    fft_ready = false;

    sample_counter = 0U;
    last_beat_sample = 0U;
    have_last_beat = false;
    refractory_left = 0U;
    prev_prev_filt = 0.0f;
    prev_filt = 0.0f;
    peak_envelope = 0.40f;
    heart_rate_bpm = 0.0f;
}

DSP_SampleResult_t DSP_ProcessSample(uint32_t adc_counts)
{
    DSP_SampleResult_t out;
    memset(&out, 0, sizeof(out));

    float volts = ((float)adc_counts / DSP_ADC_MAX_COUNTS) * DSP_VREF_VOLTS;
    float gain = (DSP_ANALOG_GAIN > 0.0f) ? DSP_ANALOG_GAIN : 1.0f;
    float signal_mv = ((volts - DSP_OFFSET_VOLTS) / gain) * 1000.0f;

    float y = biquad_process(&hp_filter, signal_mv);
    y = biquad_process(&notch_filter, y);
    y = biquad_process(&lp_filter, y);

    fft_ring[fft_write_idx] = y;
    fft_write_idx = (fft_write_idx + 1U) % DSP_FFT_SIZE;
    if (fft_write_idx == 0U)
    {
        dsp_compute_fft_hann();
    }

    bool beat = false;
    if (refractory_left > 0U)
    {
        refractory_left--;
    }
    else
    {
        float threshold = fmaxf(DSP_MIN_PEAK_MV, 0.55f * peak_envelope);
        if ((prev_filt > prev_prev_filt) && (prev_filt >= y) && (prev_filt >= threshold))
        {
            beat = true;
            refractory_left = DSP_REFRACTORY_SAMPLES;
            peak_envelope = 0.875f * peak_envelope + 0.125f * prev_filt;

            if (have_last_beat)
            {
                uint32_t rr_samples = sample_counter - last_beat_sample;
                if (rr_samples > 0U)
                {
                    float bpm = 60.0f / ((float)rr_samples / DSP_FS_HZ);
                    if (bpm >= 30.0f && bpm <= 240.0f)
                    {
                        heart_rate_bpm = (heart_rate_bpm <= 0.0f)
                                           ? bpm
                                           : (0.75f * heart_rate_bpm + 0.25f * bpm);
                    }
                }
            }
            last_beat_sample = sample_counter;
            have_last_beat = true;
        }
    }

    prev_prev_filt = prev_filt;
    prev_filt = y;
    sample_counter++;

    out.raw_volts = volts;
    out.signal_mv = signal_mv;
    out.filtered_mv = y;
    out.heart_rate_bpm = heart_rate_bpm;
    out.beat_detected = beat;
    out.fft_frame_ready = fft_ready;

    return out;
}

const float* DSP_GetFftBuffer(void) { return fft_mag; }
void DSP_ClearFftReadyFlag(void) { fft_ready = false; }

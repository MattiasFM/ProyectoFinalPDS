#ifndef INC_DSP_PIPELINE_H_
#define INC_DSP_PIPELINE_H_

#include <stdint.h>
#include <stdbool.h>

#define DSP_FS_HZ               250.0f      /* Frecuencia de muestreo [Hz] */
#define DSP_VREF_VOLTS          3.30f       /* Referencia ADC [V] */
#define DSP_ADC_MAX_COUNTS      4095.0f     /* Resolución 12 bits */
#define DSP_OFFSET_VOLTS        1.65f       /* Offset DC de acondicionamiento [V] */
#define DSP_ANALOG_GAIN         558.9f      /* Ganancia total de etapa analógica */

#define DSP_FFT_SIZE            256U

#define DSP_REFRACTORY_SAMPLES  62U         /* ~248 ms a 250 Hz */
#define DSP_MIN_PEAK_MV         0.25f       /* Umbral mínimo de pico filtrado [mV] */

typedef struct {
    float raw_volts;            /* Voltaje medido en pin PB1 [V] */
    float signal_mv;            /* Señal referida a entrada tras ganancia/offset [mV] */
    float filtered_mv;          /* Señal tras filtro digital IIR [mV] */
    float heart_rate_bpm;       /* Frecuencia cardíaca estimada [BPM] */
    bool  beat_detected;        /* True en el sample donde se detecta un pico */
    bool  fft_frame_ready;      /* True cuando se completa una ventana de DSP_FFT_SIZE */
} DSP_SampleResult_t;

void DSP_Init(void);
DSP_SampleResult_t DSP_ProcessSample(uint32_t adc_counts);
const float* DSP_GetFftBuffer(void);
void DSP_ClearFftReadyFlag(void);

#endif /* INC_DSP_PIPELINE_H_ */

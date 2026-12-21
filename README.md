# Sistema de adquisición y procesamiento digital de señales ECG

## 1. Descripción general del proyecto

El proyecto desarrolla un sistema de adquisición y procesamiento digital de una señal electrocardiográfica (ECG), utilizando un microcontrolador STM32.

El sistema permite adquirir la señal mediante un ADC, aplicar filtrado digital en tiempo real, analizar su espectro mediante FFT y extraer información fisiológica, como la frecuencia cardíaca (BPM).

Adicionalmente, se utiliza MATLAB para diseñar y comparar filtros digitales FIR e IIR, evaluando su desempeño mediante diferentes métricas.

**Características principales:**
- Adquisición de ECG mediante ADC de 12 bits.
- Frecuencia de muestreo de 250 Hz.
- Procesamiento digital en tiempo real.
- Análisis espectral mediante FFT de 256 muestras.
- Estimación de frecuencia cardíaca.
- Comparación de filtros FIR e IIR mediante MATLAB.

## 2. Descripción general del hardware de acondicionamiento de señal

El hardware está diseñado para adaptar la señal ECG a los niveles de tensión permitidos por el ADC del STM32.

Las principales etapas son:

- **Entrada diferencial:** recepción de las señales de los electrodos LA, RA y RL.
- **Amplificación instrumental:** utilización del AD620 para amplificar la pequeña señal diferencial ECG.
- **Filtrado analógico:** etapas pasa-altos, pasa-bajos y rechazo de banda para reducir componentes no deseadas.
- **Desplazamiento de nivel DC:** adaptación de la señal a una referencia aproximada de 1.65 V.
- **Adquisición:** conexión de la salida acondicionada al pin PB1 (ADC3, canal 1) del STM32.

El acondicionamiento busca mantener la señal dentro del rango de entrada del ADC de 0 a 3.3 V.

## 3. Descripción general del firmware

El firmware está desarrollado en lenguaje C utilizando STM32CubeIDE y la biblioteca HAL.

Sus principales funciones son:

- Configuración del reloj del sistema y periféricos.
- Configuración del ADC3 de 12 bits.
- Configuración del temporizador TIM6 para establecer una frecuencia de muestreo de 250 Hz.
- Almacenamiento temporal de muestras mediante un buffer circular.
- Aplicación de filtros digitales IIR en tiempo real.
- Cálculo de FFT mediante un algoritmo Radix-2.
- Detección de picos R y estimación de frecuencia cardíaca.
- Transmisión de resultados mediante comunicación serial UART.

El procesamiento digital implementado utiliza tres etapas IIR: pasa-altos de 0.5 Hz, rechazo de 60 Hz y pasa-bajos de 40 Hz.

La FFT utiliza ventanas de 256 muestras con ventana Hann.

## 4. Análisis y comparación mediante MATLAB

Se utiliza MATLAB como herramienta complementaria para analizar las muestras adquiridas por el STM32.

El programa realiza las siguientes operaciones:

- Importación automática de archivos CSV.
- Cálculo de amplitud pico a pico (Vpp), RMS y factor de cresta.
- Determinación del ancho de banda mediante el 95 % y 99 % de energía.
- Obtención del espectro de frecuencia mediante FFT.
- Diseño de filtros IIR mediante secciones de segundo orden (SOS).
- Diseño de filtros FIR mediante ventanas Hamming.
- Comparación de respuestas en magnitud y fase.
- Evaluación de SNR, atenuación a 60 y 80 Hz, retardo y costo computacional.
- Detección de picos R y cálculo de BPM, intervalo RR, SDNN y RMSSD.
- Exportación de tablas CSV y gráficas de resultados.

## 5. Requerimientos para su reproducibilidad

### Hardware
- Placa de desarrollo STM32 con ADC3 y temporizador TIM6.
- Circuito analógico de acondicionamiento ECG.
- Amplificador instrumental AD620.
- Amplificadores operacionales TL082.
- Conexión serial para visualizar los datos adquiridos.

### Software
- STM32CubeIDE.
- STM32CubeMX integrado en el entorno.
- STM32 HAL y BSP correspondientes a la placa.
- MATLAB.
- Signal Processing Toolbox de MATLAB.

### Configuración del sistema

| Parámetro | Configuración |
|---|---|
| Resolución ADC | 12 bits |
| Referencia ADC | 3.3 V |
| Frecuencia de muestreo | 250 Hz |
| Offset analógico | 1.65 V |
| Ganancia configurada | 558.9 |
| Filtro pasa-altos | 0.5 Hz |
| Filtro Notch | 60 Hz |
| Filtro pasa-bajos | 40 Hz |
| Tamaño FFT | 256 muestras |
| Comunicación serial | 921600 baudios |

Las versiones exactas de STM32CubeIDE, STM32CubeMX, MATLAB y sus toolboxes deben especificarse según las instalaciones utilizadas. El proyecto debe incluir los archivos fuente y configuraciones necesarios para su compilación y reproducción.

---

**Estructura del repositorio:**

```text
ECG-PDS/
│
├── STM32/
│   ├── Core/
│   │   ├── Inc/
│   │   └── Src/
│   │       ├── main.c
│   │       ├── dsp_pipeline.c
│   │       └── dsp_pipeline.h
│   ├── Drivers/
│   └── PF_PDS.ioc
│
├── MATLAB/
│   └── analisis_ecg.m
│
└── README.md
```

El repositorio contiene los códigos fuente, configuraciones y recursos necesarios para reproducir el proyecto. El informe técnico en PDF se entrega por separado y no forma parte del repositorio de GitHub.

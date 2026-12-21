# Sistema de adquisición y procesamiento digital de señales ECG

## Universidad Nacional de Piura (UNP)

| Información | Detalle |
|---|---|
| Universidad | Universidad Nacional de Piura |
| Curso | Procesamiento Digital de Señales |
| Docente |Roosebelt Yonatan Carmen Aguirre |
| Integrante 1 | Flores Mogollón Mattias |
| Integrante 2 | Briceño Palacios Ariana Edelmira |
| Integrante 3 | Granadino Chinchay Jimmy Gabriel |
| Integrante 4 | Rinza Yajahuanca Gian |

---

## 1. Descripción general del proyecto

El proyecto consiste en el diseño e implementación de un sistema de adquisición y procesamiento digital de una señal electrocardiográfica (ECG), utilizando un microcontrolador STM32.

El sistema integra tres etapas principales: acondicionamiento analógico de la señal, adquisición y procesamiento digital mediante STM32, y visualización y análisis en una computadora mediante Python, Flask y MATLAB.

**Características principales:**
- Adquisición mediante ADC de 12 bits.
- Frecuencia de muestreo de 250 Hz.
- Procesamiento digital en tiempo real.
- Análisis espectral mediante FFT.
- Filtrado digital mediante alternativas FIR e IIR.
- Detección de picos R y estimación de frecuencia cardíaca (BPM).
- Visualización de datos mediante una aplicación web.
- Evaluación de SNR, atenuación, retardo y costo computacional.

## 2. Descripción general del hardware de acondicionamiento de señal

El circuito analógico acondiciona la señal ECG para adaptarla al rango de entrada del ADC del STM32.

Está compuesto por las siguientes etapas:

- **Entrada diferencial:** recepción de señales mediante electrodos LA, RA y RL.
- **Amplificador instrumental:** topología INA de tres amplificadores operacionales TL082, equivalente funcional al AD620.
- **Circuito DRL (Driven Right Leg):** reducción de interferencias de modo común.
- **Fuente de alimentación dual:** ICL7660 para obtener alimentación de aproximadamente ±5 V.
- **Protección de entrada:** diodos BAT54.
- **Filtrado analógico:** etapas pasa-altos, pasa-bajos y rechazo de banda.
- **Desplazamiento DC:** referencia de aproximadamente 1.65 V para adaptar la señal al ADC.

La salida acondicionada se conecta al pin PB1 (ADC3, canal 1) del STM32.

## 3. Descripción general del firmware STM32

Desarrollado en lenguaje C mediante STM32CubeIDE y bibliotecas HAL.

**Funciones principales:**
- Configuración del ADC3 de 12 bits.
- Temporizador TIM6 para muestreo a 250 Hz.
- Buffer circular para almacenamiento de muestras.
- Filtrado digital IIR en tiempo real.
- FFT Radix-2 de 256 muestras con ventana Hann.
- Detección de picos R.
- Estimación de frecuencia cardíaca en BPM.
- Transmisión de muestras y resultados mediante UART a 921600 baudios.

**Filtros IIR implementados:**

| Filtro | Frecuencia |
|---|---:|
| Pasa-altos | 0.5 Hz |
| Notch | 60 Hz |
| Pasa-bajos | 40 Hz |

## 4. Aplicación de PC: Python y Flask

Se desarrolla una aplicación de computadora para recibir, procesar y visualizar los datos transmitidos por el STM32.

**Componentes principales:**
- **Python:** lenguaje de programación de la aplicación.
- **Flask:** servidor web para la interfaz de monitorización.
- **PySerial:** comunicación serial con el STM32.
- **NumPy:** operaciones y procesamiento numérico.

La aplicación permite visualizar los datos adquiridos y supervisar el comportamiento de la señal ECG durante su funcionamiento.

## 5. Análisis y comparación mediante MATLAB

MATLAB se utiliza como herramienta complementaria para evaluar el comportamiento de la señal adquirida y comparar los filtros digitales FIR e IIR.

**Operaciones principales:**
- Importación de datos ECG desde archivos CSV.
- Cálculo de amplitud pico a pico, RMS y factor de cresta.
- Determinación del ancho de banda mediante 95 % y 99 % de energía.
- Análisis espectral mediante FFT.
- Diseño de filtros IIR mediante secciones de segundo orden (SOS).
- Diseño de filtros FIR mediante ventanas Hamming.
- Comparación de respuestas en magnitud y fase.
- Evaluación de SNR, atenuación a 60 y 80 Hz, retardo y costo computacional.
- Detección de picos R y cálculo de BPM, intervalo RR, SDNN y RMSSD.
- Generación de gráficas y tablas comparativas.

El filtro IIR se implementa en tiempo real en el STM32, mientras que las alternativas FIR e IIR se comparan en MATLAB.

## 6. Requerimientos para su reproducibilidad

### Hardware
- Placa STM32G474RE.
- Circuito de acondicionamiento ECG.
- Amplificadores operacionales TL082.
- Convertidor de alimentación ICL7660.
- Diodos de protección BAT54.
- Electrodos de adquisición ECG.
- Conexión USB/UART para comunicación con la PC.

### Software y herramientas

| Herramienta | Aplicación |
|---|---|
| STM32CubeIDE | Desarrollo del firmware |
| STM32CubeMX | Configuración de periféricos |
| STM32 HAL / BSP | Control de periféricos |
| Python | Aplicación de PC |
| Flask | Servidor web |
| PySerial | Comunicación serial |
| NumPy | Procesamiento numérico |
| MATLAB | Análisis y comparación de filtros |
| Signal Processing Toolbox | Diseño y evaluación de filtros |

Las versiones exactas de cada herramienta y biblioteca deben corresponder a las utilizadas durante el desarrollo.

### Parámetros de configuración

| Parámetro | Valor |
|---|---:|
| Resolución ADC | 12 bits |
| Referencia ADC | 3.3 V |
| Frecuencia de muestreo | 250 Hz |
| Offset DC | 1.65 V |
| Ganancia configurada | 558.9 |
| Tamaño FFT | 256 muestras |
| Comunicación UART | 921600 baudios |

---

## 7. Estructura del repositorio

```text
ECG-PDS/
│
├── STM32/
│   ├── Core/
│   │   ├── Inc/
│   │   │   └── dsp_pipeline.h
│   │   └── Src/
│   │       ├── main.c
│   │       └── dsp_pipeline.c
│   ├── Drivers/
│   └── PF_PDS.ioc
│
├── PC/
│   ├── app.py
│   ├── requirements.txt
│   ├── templates/
│   │   └── index.html
│   └── static/
│       ├── css/
│       └── js/
│
├── MATLAB/
│   └── analisis_ecg.m
│
└── README.md
```

La estructura de la carpeta PC representa los componentes de la aplicación Flask; los nombres de archivos deben ajustarse a los utilizados en la implementación real.


El repositorio contiene los códigos fuente, configuraciones y recursos necesarios para reproducir el proyecto. El informe técnico en PDF se entrega por separado y no forma parte del repositorio de GitHub.

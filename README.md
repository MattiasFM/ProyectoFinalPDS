# Sistema de adquisición y procesamiento digital de señales ECG

## Universidad Nacional de Piura (UNP)

| Información | Detalle |
|---|---|
| Universidad | Universidad Nacional de Piura |
| Curso | Procesamiento Digital de Señales |
| Docente | Roosebelt Yonatan Carmen Aguirre |
| Integrante 1 | Flores Mogollón Mattias |
| Integrante 2 | Briceño Palacios Ariana Edelmira |
| Integrante 3 | Granadino Chinchay Jimmy Gabriel |
| Integrante 4 | Rinza Yajahuanca Gian |

---

## 1. Descripción general del proyecto

El presente proyecto consiste en el diseño e implementación de un sistema de adquisición, procesamiento digital y visualización de señales electrocardiográficas (ECG), utilizando el microcontrolador STM32G474RE.

El sistema integra tres etapas principales:

1. **Acondicionamiento analógico:** adaptación y amplificación de la señal ECG mediante un circuito analógico diseñado para obtener una señal adecuada para el ADC.
2. **Adquisición y procesamiento digital:** utilización del STM32G474RE para adquirir, filtrar y analizar la señal ECG en tiempo real.
3. **Visualización y análisis:** transmisión de los datos hacia una computadora mediante comunicación UART, utilizando Python y Flask para su visualización y MATLAB para la evaluación de los resultados.

### Características principales

- Adquisición de señales mediante ADC de 12 bits.
- Frecuencia de muestreo de 250 Hz.
- Procesamiento digital en tiempo real mediante STM32.
- Filtrado digital IIR mediante secciones biquad.
- Análisis espectral mediante FFT.
- Ventana Hann para el análisis de frecuencia.
- Detección de picos R.
- Estimación de frecuencia cardíaca en latidos por minuto (BPM).
- Comunicación serial UART a 921600 baudios.
- Visualización de la señal ECG mediante una aplicación web.
- Comparación de filtros digitales FIR e IIR mediante MATLAB.
- Evaluación de SNR, atenuación, retardo y costo computacional.

## 2. Hardware de acondicionamiento de la señal ECG

El circuito de acondicionamiento analógico tiene como finalidad recibir la señal electrocardiográfica proveniente de los electrodos, amplificarla, reducir las interferencias y adaptar su nivel de tensión al rango de entrada del convertidor analógico-digital del STM32.

### 2.1. Etapas del circuito

**Entrada diferencial mediante electrodos**

Se utilizan los electrodos LA, RA y RL para obtener la señal electrocardiográfica. Las entradas LA y RA permiten captar la diferencia de potencial, mientras que RL participa en el circuito de realimentación de pierna derecha.

**Amplificador instrumental**

Se implementa una topología de amplificador instrumental de tres amplificadores operacionales TL082, equivalente funcional al esquema de un amplificador instrumental como el AD620.

La etapa permite amplificar la diferencia de potencial entre las entradas y reducir la influencia de las señales de modo común.

**Circuito DRL (Driven Right Leg)**

Se incorpora un circuito de pierna derecha activa para reducir las interferencias de modo común presentes en la adquisición de la señal ECG.

**Fuente de alimentación dual**

Se utiliza el circuito integrado ICL7660 para obtener una alimentación simétrica aproximada de +5 V y -5 V para las etapas analógicas.

**Protección de entrada**

Se utilizan diodos BAT54 para proporcionar protección frente a posibles variaciones de tensión en las entradas del circuito.

**Filtrado analógico**

Se incorporan etapas de filtrado pasa-altos, pasa-bajos y rechazo de banda para reducir componentes no deseadas antes de la conversión analógico-digital.

**Desplazamiento de nivel DC**

Se incorpora un nivel de referencia aproximado de 1.65 V para adaptar la señal acondicionada al rango de entrada del ADC del microcontrolador.

### 2.2. Ganancia del circuito

La ganancia total configurada del circuito de acondicionamiento es:

- Ganancia total: 558.98 V/V.
- Ganancia expresada en decibelios: 54.95 dB.

La ganancia permite amplificar la señal ECG de baja amplitud para facilitar su adquisición y posterior procesamiento digital.

### 2.3. Conexión con el microcontrolador

La salida del circuito de acondicionamiento se conecta al pin PB1 del STM32G474RE, correspondiente a ADC3, canal 1.

La señal se encuentra desplazada aproximadamente a 1.65 V para mantenerla dentro del rango de conversión del ADC, considerando una referencia de 3.3 V.

## 3. Firmware del STM32G474RE

El firmware se desarrolla en lenguaje C mediante STM32CubeIDE y las bibliotecas HAL correspondientes a la familia STM32G4.

### 3.1. Configuración de adquisición

| Parámetro | Configuración |
|---|---|
| Microcontrolador | STM32G474RE |
| Placa | NUCLEO-G474RE |
| Convertidor | ADC3 |
| Canal ADC | Canal 1 |
| Pin de entrada | PB1 |
| Resolución | 12 bits |
| Referencia ADC | 3.3 V |
| Frecuencia de muestreo | 250 Hz |
| Temporizador | TIM6 |
| Disparo de conversión | TIM6 TRGO |
| Comunicación | UART |
| Velocidad UART | 921600 baudios |

El temporizador TIM6 genera el evento TRGO que controla el inicio periódico de las conversiones del ADC, permitiendo mantener una frecuencia de muestreo de 250 Hz.

Las muestras adquiridas se almacenan mediante un buffer circular para facilitar el procesamiento continuo de la señal.

### 3.2. Procesamiento digital

El firmware implementa las siguientes operaciones:

- Adquisición periódica de muestras mediante ADC3.
- Almacenamiento de muestras en un buffer circular.
- Filtrado digital IIR en tiempo real.
- Análisis espectral mediante FFT.
- Aplicación de ventana Hann.
- Detección de picos R.
- Estimación de frecuencia cardíaca en BPM.
- Transmisión de información hacia la computadora mediante UART.

### 3.3. Filtros digitales IIR implementados

Se utilizan filtros IIR mediante secciones de segundo orden (biquad), organizados en una cadena de procesamiento digital.

| Filtro | Frecuencia de corte |
|---|---:|
| Pasa-altos | 0.5 Hz |
| Notch | 60 Hz |
| Pasa-bajos | 40 Hz |

Estos filtros permiten reducir la deriva de la línea base, interferencias eléctricas y componentes de alta frecuencia no deseadas.

### 3.4. Análisis mediante FFT

Se implementa una transformada rápida de Fourier (FFT) de tipo Radix-2 con las siguientes características:

| Parámetro | Valor |
|---|---:|
| Algoritmo | FFT Radix-2 |
| Tamaño | 256 muestras |
| Ventana | Hann |
| Frecuencia de muestreo | 250 Hz |
| Resolución frecuencial | 0.9765625 Hz |

La FFT permite analizar el contenido frecuencial de la señal ECG y observar la distribución de energía en el dominio de la frecuencia.

### 3.5. Detección de picos R y frecuencia cardíaca

El firmware incorpora un algoritmo de detección de picos R para identificar los complejos QRS de la señal electrocardiográfica.

A partir de los intervalos entre picos R consecutivos se estima la frecuencia cardíaca:

\[
BPM=\frac{60}{RR}
\]

Donde:

- BPM: frecuencia cardíaca en latidos por minuto.
- RR: intervalo de tiempo entre dos picos R consecutivos, expresado en segundos.

## 4. Aplicación de computadora: Python y Flask

Se desarrolla una aplicación de computadora que permite recibir, procesar y visualizar la información transmitida por el microcontrolador STM32.

La aplicación utiliza Python como lenguaje principal y Flask como servidor web para implementar una interfaz de monitorización.

### 4.1. Herramientas utilizadas

| Herramienta | Función |
|---|---|
| Python | Lenguaje de programación |
| Flask | Servidor web |
| PySerial | Comunicación serial |
| NumPy | Procesamiento numérico |
| HTML | Estructura de la interfaz |
| CSS | Diseño visual |
| JavaScript | Actualización e interacción de la interfaz |

### 4.2. Funcionalidades

- Recepción de datos provenientes del STM32 mediante UART.
- Lectura de muestras ECG a través del puerto serial.
- Procesamiento y organización de los datos recibidos.
- Visualización de la señal ECG en tiempo real.
- Supervisión del comportamiento de la señal.
- Visualización de información relacionada con la frecuencia cardíaca.

### 4.3. Dependencias de Python

El archivo `requirements.txt`, ubicado dentro de la carpeta `PáginaWEB`, contiene las siguientes bibliotecas:

```txt
flask
pyserial
numpy
```

Para instalar las dependencias se utiliza:

```bash
pip install -r requirements.txt
```

Para ejecutar la aplicación:

```bash
python app.py
```

## 5. Análisis y comparación mediante MATLAB

MATLAB se utiliza como herramienta complementaria para analizar la señal ECG adquirida y evaluar el comportamiento de diferentes alternativas de filtrado digital.

Se emplea MATLAB R2024b junto con Signal Processing Toolbox de la misma versión de MATLAB.

### 5.1. Procesamiento de datos

Los datos ECG se importan desde archivos CSV para realizar el análisis matemático y frecuencial de las señales.

Las operaciones implementadas comprenden:

- Importación de datos ECG desde archivos CSV.
- Cálculo de amplitud pico a pico.
- Cálculo del valor RMS.
- Cálculo del factor de cresta.
- Análisis espectral mediante FFT.
- Determinación del ancho de banda mediante el 95 % y 99 % de energía.
- Diseño y evaluación de filtros digitales.
- Comparación de respuestas en magnitud y fase.

### 5.2. Diseño de filtros IIR

Los filtros IIR se diseñan mediante secciones de segundo orden (SOS), permitiendo implementar estructuras eficientes y estables para el procesamiento de señales.

Se consideran las siguientes etapas:

- Pasa-altos de 0.5 Hz.
- Notch de 60 Hz.
- Pasa-bajos de 40 Hz.

### 5.3. Diseño de filtros FIR

Los filtros FIR se diseñan utilizando ventanas Hamming para evaluar su comportamiento en el procesamiento de la señal ECG.

Se analizan sus características de respuesta en frecuencia, fase y retardo.

### 5.4. Comparación FIR e IIR

Se realiza una comparación entre las alternativas FIR e IIR considerando los siguientes indicadores:

| Indicador | Descripción |
|---|---|
| SNR | Relación señal-ruido |
| Atenuación a 60 Hz | Rechazo de interferencia eléctrica |
| Atenuación a 80 Hz | Rechazo de componentes de alta frecuencia |
| Respuesta en magnitud | Comportamiento de amplitud en frecuencia |
| Respuesta en fase | Comportamiento de fase |
| Retardo | Retraso introducido por el filtro |
| Costo computacional | Recursos necesarios para el procesamiento |

### 5.5. Análisis de frecuencia cardíaca y variabilidad

También se realiza el análisis de los intervalos RR obtenidos mediante la detección de picos R.

Se consideran los siguientes parámetros:

- BPM: frecuencia cardíaca.
- RR: intervalos entre latidos consecutivos.
- SDNN: desviación estándar de los intervalos NN.
- RMSSD: raíz cuadrática media de las diferencias sucesivas de intervalos NN.

### 5.6. Justificación de la arquitectura de filtrado

El procesamiento en tiempo real se implementa en el STM32 mediante filtros IIR biquad, debido a su menor requerimiento computacional y de memoria frente a estructuras FIR de características comparables.

MATLAB se utiliza para diseñar, analizar y comparar las alternativas FIR e IIR, permitiendo estudiar sus características de filtrado y determinar sus ventajas y limitaciones.

De esta manera, el STM32 se encarga de la adquisición y procesamiento en tiempo real, mientras que MATLAB proporciona el entorno de evaluación y comparación de los algoritmos.

## 6. Requerimientos para la reproducibilidad

Para reproducir el proyecto se requieren los componentes de hardware y herramientas de software indicados a continuación.

### 6.1. Hardware

| Componente | Descripción |
|---|---|
| Microcontrolador | STM32G474RE |
| Placa de desarrollo | NUCLEO-G474RE |
| Amplificadores operacionales | TL082 |
| Convertidor de alimentación | ICL7660 |
| Diodos de protección | BAT54 |
| Electrodos | LA, RA y RL |
| Comunicación | USB/UART |
| Computadora | Equipo compatible con las herramientas de desarrollo |

### 6.2. Versiones de software utilizadas

| Herramienta | Versión |
|---|---|
| MATLAB | R2024b |
| Signal Processing Toolbox | Correspondiente a MATLAB R2024b |
| STM32CubeIDE | 2.3.0 |
| STM32CubeMX | 6.9.2 |
| STM32CubeG4 | 2.3.0 |
| Proteus | 8.17 |
| Python | 3.14.7 |
| Visual Studio Code | Última versión instalada |

### 6.3. Parámetros generales de configuración

| Parámetro | Valor |
|---|---:|
| Resolución ADC | 12 bits |
| Referencia ADC | 3.3 V |
| Frecuencia de muestreo | 250 Hz |
| Offset DC | 1.65 V |
| Ganancia total | 558.98 V/V |
| Ganancia en decibelios | 54.95 dB |
| Tamaño FFT | 256 muestras |
| Ventana FFT | Hann |
| Comunicación UART | 921600 baudios |
| Filtro pasa-altos | 0.5 Hz |
| Filtro notch | 60 Hz |
| Filtro pasa-bajos | 40 Hz |

### 6.4. Consideraciones de instalación

Para ejecutar el proyecto se recomienda:

1. Instalar STM32CubeIDE y verificar el soporte para el microcontrolador STM32G474RE.
2. Abrir el proyecto mediante el archivo de configuración `PF_PDS.ioc`.
3. Verificar la configuración del ADC3, TIM6 y UART.
4. Compilar y programar el microcontrolador NUCLEO-G474RE.
5. Instalar Python y las dependencias especificadas en `requirements.txt`.
6. Ejecutar la aplicación web mediante `app.py`.
7. Abrir el script de análisis en MATLAB R2024b.
8. Utilizar Proteus 8.17 para consultar o reproducir la simulación del circuito, según los archivos disponibles.

## 7. Estructura del repositorio

El proyecto se organiza en cuatro directorios principales, correspondientes al análisis MATLAB, firmware STM32, aplicación web y simulación electrónica.

```text
ECG-PDS/
│
├── CódigoMatlab/
│   └── analisis_ecg.m
│
├── CódigosSTM32/
│   ├── Core/
│   │   ├── Inc/
│   │   │   └── dsp_pipeline.h
│   │   │
│   │   ├── Src/
│   │   │   ├── main.c
│   │   │   └── dsp_pipeline.c
│   │   │
│   │   └── Startup/
│   │
│   ├── Drivers/
│   │
│   └── PF_PDS.ioc
│
├── PáginaWEB/
│   ├── app.py
│   ├── requirements.txt
│   │
│   ├── templates/
│   │   └── index.html
│   │
│   └── static/
│       ├── css/
│       └── js/
│
├── SimulaciónProteus/
│   └── circuito_ecg.pdsprj
│
└── README.md
```

Los nombres de los archivos internos representan la organización esperada del proyecto y deben coincidir con los archivos realmente incluidos en el repositorio.

No se deben incluir carpetas temporales o archivos generados automáticamente, como `Debug/`, `Release/` o `.metadata/`, salvo que exista una justificación específica.

## 8. Flujo general de funcionamiento

El funcionamiento del sistema se desarrolla de la siguiente manera:

1. Los electrodos captan la señal electrocardiográfica.
2. El circuito analógico amplifica y acondiciona la señal ECG.
3. La señal acondicionada se desplaza a un nivel DC aproximado de 1.65 V.
4. El ADC3 del STM32 realiza la conversión analógico-digital a 250 Hz.
5. Las muestras adquiridas se almacenan en un buffer circular.
6. El firmware aplica los filtros digitales IIR.
7. Se realiza el análisis espectral mediante FFT.
8. Se detectan los picos R y se estima la frecuencia cardíaca.
9. Los datos se transmiten mediante UART hacia la computadora.
10. Python y Flask reciben y presentan la información en la interfaz web.
11. MATLAB permite realizar el análisis complementario y comparar las alternativas de filtrado FIR e IIR.

## 9. Resultados y objetivos del proyecto

El desarrollo del sistema busca integrar conocimientos de electrónica analógica, microcontroladores y procesamiento digital de señales para implementar una plataforma de adquisición y monitorización electrocardiográfica.

Los principales objetivos alcanzados o evaluados mediante el proyecto son:

- Implementación de una etapa de acondicionamiento analógico ECG.
- Adquisición digital mediante el STM32G474RE.
- Implementación de filtrado IIR en tiempo real.
- Análisis espectral mediante FFT.
- Detección de picos R y estimación de BPM.
- Transmisión de información mediante UART.
- Visualización de señales mediante una aplicación web.
- Comparación de filtros FIR e IIR en MATLAB.
- Evaluación del comportamiento de los algoritmos mediante parámetros de calidad y rendimiento.

---

**Universidad Nacional de Piura**  
**Curso: Procesamiento Digital de Señales**  
**Proyecto: Sistema de adquisición y procesamiento digital de señales ECG**

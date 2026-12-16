# Instalador Automático: Mixxx + Hercules DJControl Instinct P8

Instalador automático en un clic para **Windows 10 / 11** que instala **Mixxx** (alternativa libre y gratuita a VirtualDJ) y deja configurado el mapeo completo para la mesa **Hercules DJControl Instinct P8**.

## Instalación o reparación en una línea (PowerShell)

Sirve tanto para **instalar desde cero** como para **reparar** una instalación previa si la mesa no conecta o falla el sonido. Abre **PowerShell** en Windows, pega esta línea y pulsa **"Sí"** en la ventana que aparece:

```powershell
irm https://raw.githubusercontent.com/sanjurjogon-crypto/hercules-instinct-p8-mixxx-installer/main/instalar.ps1 | iex
```

*(O si prefieres descargar el repositorio completo, descomprime el ZIP y haz doble clic en **`Instalar.bat`**).*

El instalador se encargará automáticamente de:
- Instalar **Mixxx** (mediante `winget`) si aún no lo tienes en el equipo.
- Copiar los archivos del mapeo MIDI (`Hercules DJControl Instinct P8.midi.xml` y `Hercules-DJControl-Instinct-P8-scripts.js`) en `%LOCALAPPDATA%\Mixxx\controllers\`.
- Pre-habilitar el controlador en `mixxx.cfg` (creando copia de seguridad `mixxx.cfg.bak` si ya existía).
- Comprobar si la mesa está conectada por USB y abrir Mixxx listo para usar.

## Controles mapeados

- **Transporte (Deck A y B):** Play/Pause, Cue, Sync, Shift+Play (Stutter), Shift+Cue (Volver al inicio), Shift+Sync (Reset BPM), Load A / Load B.
- **Mezclador:** Faders de volumen, Crossfader, EQ de 3 bandas (Low / Mid / High), PFL (preescucha en auriculares) y botones de ganancia de auriculares (`-` / `+`).
- **Jog Wheels:** Pitch bend en modo normal, Scratch al activar el botón **Scratch**, y ajuste de tempo con **Shift + Jog**.
- **Navegación:** Rueda de navegación (normal y rápida con Shift) y botón para cambiar de panel en la biblioteca.
- **Loops y Filtro:** Perilla de Loop (doblar/dividir), pulsación de Loop (4 beats) y **Shift + Loop** para filtro rápido (*Quick Filter*).
- **8 Pads de rendimiento (4 modos de la mesa):**
  - **Modo Loop:** Beatloops (1, 2, 4, 8) y Loop In/Out/Halve/Double con Shift.
  - **Modo Effect:** Activación de efectos FX1, FX2, FX3 y unidad de efectos por deck.
  - **Modo Sampler:** Disparo de Samplers 1–4 (detener con Shift).
  - **Modo Hotcue:** Hotcues 1–4 (borrar con Shift).

## Audio (4 canales)

Windows 10/11 reconoce la tarjeta de sonido USB de la Hercules DJControl Instinct P8 automáticamente. Si quieres verificar el enrutamiento en **Mixxx > Preferencias > Hardware de sonido**:
- **Principal (Master / Altavoces):** `DJControl Instinct P8` — Canales 1-2
- **Auriculares (PFL):** `DJControl Instinct P8` — Canales 3-4

> *(Opcional)* Si deseas usar el driver ASIO oficial de bajas latencias de Hercules, puedes descargarlo desde la [web oficial de soporte de Hercules](https://support.hercules.com/en/product/djcontrolinstinctp8-en/).

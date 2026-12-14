<div align="center">

# HALO: COMBAT EVOLVED — CHIMERA DEPLOYMENT SUITE

### *"La actualización de Halo que nunca llegó"* / *"The update to Halo PC that never was"*

![Platform](https://img.shields.io/badge/Platform-Windows%207%2F10%2F11-0078D6?style=for-the-badge&logo=windows)
![Halo CE](https://img.shields.io/badge/Halo-PC%20%7C%20Custom%20Edition%20%7C%20Trial-10B981?style=for-the-badge)
![Version](https://img.shields.io/badge/Suite-v5.1-38BDF8?style=for-the-badge)
![License](https://img.shields.io/badge/License-GPL%20v3.0-F59E0B?style=for-the-badge)
![Languages](https://img.shields.io/badge/Languages-Espa%C3%B1ol%20%7C%20English-6366F1?style=for-the-badge)

**Instalador gráfico, actualizador automático, configurador visual y suite de diagnóstico UNSC en 1 clic para [Chimera](https://github.com/SnowyMouse/chimera) en Halo: Combat Evolved.**

**One-click graphical installer, auto-updater, visual configurator, and UNSC diagnostics suite for [Chimera](https://github.com/SnowyMouse/chimera) on Halo: Combat Evolved.**

[Español](#-español) • [English](#-english) • [Descarga / Download](#-instalación-rápida-3-pasos) • [Créditos / Credits](#-créditos--credits)

</div>

> **Nota / Notice:** Proyecto comunitario gratuito y **no oficial**. **Chimera** es desarrollado por **[SnowyMouse & colaboradores](https://github.com/SnowyMouse/chimera)**. Esta suite es una interfaz gráfica de código abierto creada por **SanboxYT (TheSanboxx)** para facilitar su instalación y configuración a toda la comunidad.

---

## 🇪🇸 Español

### ¿Por qué usar Chimera Deployment Suite?
Instalar y configurar Chimera manualmente requiere editar `chimera.ini`, calibrar fuentes para evitar textos cortados en español, aplicar parches de memoria (LAA 4 GB), memorizar comandos de consola y vigilar conflictos con mods antiguos. **Chimera Deployment Suite** automatiza todo en una interfaz moderna estilo HUD UNSC:

| Módulo | Qué incluye |
| :--- | :--- |
| **Auto-detección global** | Ejecuta el archivo desde *Descargas*, *Escritorio* o cualquier carpeta: busca tu Halo PC, Custom Edition o Trial automáticamente en el Registro, accesos directos y discos duros. |
| **Instalación Nube + Offline** | Descarga la última versión oficial directo de GitHub (`SnowyMouse/chimera`) con verificación **SHA-256** y respaldo DNS-over-HTTPS, o instala al instante sin internet usando el paquete `chimera_files\`. |
| **Fuentes calibradas (ES / EN)** | En **Español** aplica `Bahnschrift SemiCondensed Bold` calibrada (`19/19/15/11`) sin textos cortados; en **English** usa la fuente oficial `Interstate-Bold` de Chimera. |
| **Ajustes Pro (`chimera.ini`)** | Editor visual para consola, modo ventana/sin bordes, resolución y Hz (con botón **Detectar monitor** para pantallas >120 Hz), filtrado anisotrópico, RAM buffer, Lua, hotkeys y música del menú. |
| **Comandos (`chimera_init.txt`)** | Configura sin consola: `Widescreen Fix (0–3)`, `FoV`, límite de FPS, `Preset "Sin Molestias"` (`block_all_bullshit`), Aim Assist para mando, contador FPS/timer/coords y **Modo Streamer** (oculta IPs). |
| **Diagnóstico y Utilidades** | Respaldo automático `strings-old.dll`, desinstalación en 1 clic, escáner de conflictos (**HAC2 / Open Sauce / archivos en `controls\`**), **Parcheador LAA (4 GB RAM)** con backup `.bak`, compresor Zstd de mapas (`chimera-compress.exe`) y verificación de **DirectX 9**. |
| **81 Tooltips integrados** | Pasa el mouse sobre cualquier botón, casilla o insignia para leer qué hace exactamente, tanto en Español como en Inglés. |

### 🚀 Instalación rápida (3 pasos)
1. Descarga **`Chimera_Super_Instalador.bat`** (o el paquete **`.zip` Offline**) desde la sección **[Releases](../../releases)**.
2. Haz doble clic en `Chimera_Super_Instalador.bat` (solicitará permisos de Administrador automáticamente para poder instalar en `Program Files`).
3. Elige tu idioma (**Español** o **English**), pulsa **`INSTALAR / ACTUALIZAR CHIMERA`** y luego **`Guardar, Salir e Iniciar Halo`**.

### 🔒 Seguridad y transparencia
- **100% código abierto legible en texto plano**: puedes abrir `Chimera_Super_Instalador.bat` con el Bloc de notas e inspeccionar cada línea antes de ejecutarlo.
- **Binarios intactos**: jamás modifica `strings.dll`; descarga directamente el release oficial de `SnowyMouse/chimera` comprobando su hash **SHA-256**.
- **Reversible**: respalda tu `strings.dll` original como `strings-old.dll` y tu ejecutable como `.bak` antes de aplicar LAA.

---

## 🇺🇸 English

### Why use Chimera Deployment Suite?
Setting up Chimera manually means editing `chimera.ini`, fixing font scaling, patching the executable for LAA (4 GB RAM), typing console commands, and checking for conflicting mods. **Chimera Deployment Suite** handles everything inside a clean Halo UNSC HUD interface:

- **Global Halo Auto-Detection**: Run it from *Downloads*, *Desktop*, or anywhere — it automatically scans Windows Registry, Desktop/Start Menu shortcuts, and hard drives for Halo PC, Custom Edition, and Trial (with an **Auto-detect** button to cycle between multiple installs).
- **Cloud & Offline Deployment**: Downloads the latest official release directly from `SnowyMouse/chimera` with **SHA-256 verification** and resilient DNS-over-HTTPS fallback, or installs offline from a local folder/`.7z`/`.zip`.
- **Visual `chimera.ini` & `chimera_init.txt` Editors**: Configure resolution/refresh rate (with **Detect monitor** for 120Hz+ displays), Widescreen Fix (`0/1/2/3`), FoV, FPS cap, **Block All Bullshit** 1-click preset, **Streamer Mode** (hide IPs), controller Aim Assist, and more.
- **UNSC Diagnostics & Utilities**: Automatic `strings-old.dll` backup & 1-click uninstall, conflict detection (HAC2 / Open Sauce / misplaced files in `controls\`), safe **4 GB LAA Patcher** (with automatic `.bak`), **Zstd Map Compressor** (`chimera-compress.exe`), Retail CE-map check, and **DirectX 9** runtime check.
- **Bilingual UI & 81 Hover Tooltips**: Full **English** and **Español** interface with detailed hover explanations on every option.

### 🚀 Quick Start
1. Download **`Chimera_Super_Instalador.bat`** (or the Offline **`.zip`**) from **[Releases](../../releases)**.
2. Double-click `Chimera_Super_Instalador.bat` (automatically elevates via UAC so `Program Files` installations work without errors).
3. Pick **English** or **Español**, click **`INSTALL / UPDATE CHIMERA`**, then click **`Save, Exit & Launch Halo`**.

---

## 🏆 Créditos / Credits
- **Chimera**: creado por **[SnowyMouse & colaboradores](https://github.com/SnowyMouse/chimera)** bajo licencia **GNU GPL v3.0**.
- **Chimera Deployment Suite (UI & Instalador)**: creado por **SanboxYT (TheSanboxx)**.

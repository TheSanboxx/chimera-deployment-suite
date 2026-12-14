@echo off
setlocal
set "CHIMERA_SRC=%~f0"
set "CHIMERA_DIR=%~dp0"
if "%CHIMERA_DIR:~-1%"=="\" set "CHIMERA_DIR=%CHIMERA_DIR:~0,-1%"
set "CHIMERA_TMP=%TEMP%\chimera_suite_v51.ps1"
powershell -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -Command "$l=[System.IO.File]::ReadAllLines($env:CHIMERA_SRC,[System.Text.Encoding]::UTF8); $i=[Array]::IndexOf($l,'#===POWERSHELL_START==='); [System.IO.File]::WriteAllLines($env:CHIMERA_TMP,$l[($i+1)..($l.Length-1)],(New-Object System.Text.UTF8Encoding($true)))"
start "" powershell -STA -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "%CHIMERA_TMP%" -HaloDir "%CHIMERA_DIR%" -BaseDir "%CHIMERA_DIR%"
exit /b 0
#===POWERSHELL_START===
param(
    [string]$HaloDir = '',
    [string]$BaseDir = ''
)

# Auto-elevacion a Administrador desde el inicio
$isAdmin = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    try {
        $argList = @(
            '-STA', '-NoProfile', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Hidden',
            '-File', "`"$PSCommandPath`"",
            '-HaloDir', "`"$HaloDir`"",
            '-BaseDir', "`"$BaseDir`""
        )
        Start-Process -FilePath 'powershell.exe' -ArgumentList $argList -Verb RunAs -WindowStyle Hidden
        exit 0
    } catch { }
}

Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase
Add-Type -AssemblyName System.Windows.Forms

$ErrorActionPreference = 'Stop'
try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 -bor [Net.SecurityProtocolType]::Tls13
} catch {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
}

$global:RepoOwner    = 'SnowyMouse'
$global:RepoName     = 'chimera'
$global:RepoUrl      = "https://github.com/$global:RepoOwner/$global:RepoName"
$global:ApiLatestUrl = "https://api.github.com/repos/$global:RepoOwner/$global:RepoName/releases/latest"
$global:UserAgent    = 'Chimera-Deployment-Suite/4.0'
$global:CurlExe      = Join-Path $env:WINDIR 'System32\curl.exe'
$global:Utf8NoBom    = New-Object System.Text.UTF8Encoding($false)

$global:UseDoH       = $false
$global:DoHUrl       = $null
$global:IsBusy       = $false
$global:Lang         = 'es'
$global:BaseDir      = if ($BaseDir) { $BaseDir.TrimEnd('\') } else { (Get-Location).Path.TrimEnd('\') }
$global:HaloDir      = if ($HaloDir) { $HaloDir.TrimEnd('\') } else { $global:BaseDir }
$global:Editions     = @()
$global:LastRelease  = $null

# ==============================================================================
# DICCIONARIO COMPLETO DE LOCALIZACION (ES / EN)
# ==============================================================================
$global:Strings = @{
    es = @{
        Motto            = 'La actualización de Halo que nunca llegó'
        Credits          = 'Chimera por SnowyMouse & colaboradores  •  Interfaz creada por SanboxYT (TheSanboxx)'
        TabDeploy        = 'DESPLIEGUE'
        TabConfig        = 'AJUSTES PRO'
        TabTools         = 'DIAGNÓSTICO'
        TabCmds          = 'COMANDOS'
        BtnAutoFind      = 'Auto-buscar'
        SecCmdVisual     = 'VISUAL, CÁMARA Y RENDIMIENTO (CHIMERA_INIT.TXT)'
        SecCmdPlay       = 'JUGABILIDAD, MOLESTIAS Y STREAMING'
        LblWidescreen    = 'Widescreen Fix:'
        LblFov           = 'FoV (ej. auto, 70v):'
        LblThrottle      = 'Límite FPS (0=libre):'
        BtnPresetNoBs    = 'Preset "Sin Molestias"'
        BtnSaveCmds      = 'Guardar comandos (chimera_init.txt)'
        BtnOpenInit      = 'Abrir chimera_init.txt'
        ChkMenuMusic     = 'Silenciar música del menú principal'
        ChkMultiInst     = 'Permitir múltiples ventanas de Halo'
        ChkHotkeys       = 'Activar teclas rápidas (F5, Alt+1..9)'
        ChkMemBench      = 'Mostrar benchmark al cargar mapas'
        LblRes           = 'Resolución / Hz:'
        LblMapSize       = 'Buffer RAM (MiB):'
        BtnAutoMon       = 'Detectar monitor'
        SecAdvTools      = 'UTILIDADES CHIMERA (LAA 4GB, COMPRESOR ZSTD Y DIRECTX 9)'
        BtnPatchLaa      = 'Parchear LAA (4 GB RAM)'
        BtnCompressMap   = 'Comprimir mapa (.map)'
        BtnDx9Help       = 'DirectX 9 (Fuentes)'
        ChkCmdAf         = 'Anisotrópico en objetos (chimera_af)'
        ChkCmdUncapCin   = 'Cinemáticas >30 FPS (uncap_cinematic)'
        ChkCmdModelDet   = 'Máximo detalle LOD (model_detail)'
        ChkCmdLockFpFov  = 'Bloquear FoV del arma (lock_fp_model_fov)'
        ChkCmdNoZoomBlur = 'Quitar desenfoque de zoom (block_zoom_blur)'
        ChkCmdNoLetterbox= 'Quitar barras negras (block_letterbox)'
        ChkCmdSplitHud   = 'HUD pantalla dividida (split_screen_hud)'
        ChkCmdShowFps    = 'Mostrar contador FPS (show_fps)'
        ChkCmdShowTimer  = 'Mostrar temporizador (show_timer)'
        ChkCmdShowCoords = 'Mostrar coordenadas (show_coordinates)'
        ChkCmdNoMouseAcc = 'Quitar aceleración de mouse'
        ChkCmdAimAssist  = 'Aim Assist para mando (aim_assist)'
        ChkCmdNoAutoCenter='Sin autocentrado en vehículos'
        ChkCmdAutoUncrouch='Levantarse al correr (auto_uncrouch)'
        ChkCmdShrinkWeap = 'Encoger armas vacías (shrink_empty_weapons)'
        ChkCmdSpamJoin   = 'Reintentar servidor lleno (spam_to_join)'
        ChkCmdDevmode    = 'Devmode en multijugador (devmode)'
        ChkCmdAllPass    = 'Vehículos multiequipo (allow_all_passengers)'
        ChkCmdNoLoadScr  = 'Quitar pantalla de carga en servidores'
        ChkCmdNoHoldF1   = 'Ocultar aviso Mantén F1'
        ChkCmdNoGtInd    = 'Ocultar indicador de modo de juego'
        ChkCmdNoGtRules  = 'Ocultar reglas de modo de juego'
        ChkCmdNoQuotes   = 'Quitar comillas en botones'
        ChkCmdStreamer   = 'Modo Streamer (ocultar IPs en HUD y chat)'
        AutoFoundLog     = 'Halo encontrado automáticamente en: {0}'
        AutoFoundMulti   = 'Se encontraron {0} instalaciones de Halo. Usando: {1} (pulsa Auto-buscar para alternar).'
        AutoNotFoundLog  = 'No se encontró Halo automáticamente. Usa "Cambiar carpeta..." para seleccionarlo.'
        SecHalo          = '01 // INSTALACIÓN DE HALO DETECTADA'
        BtnChangeDir     = 'Cambiar carpeta...'
        SecSource        = '02 // ORIGEN DE CHIMERA (NUBE O RUTA LOCAL)'
        RbCloud          = 'Nube — Descargar y actualizar desde GitHub oficial (SnowyMouse/chimera)'
        RbLocal          = 'Local / Offline — Instalar desde carpeta o paquete (.7z / .zip):'
        BtnFolder        = 'Carpeta...'
        BtnArchive       = 'Archivo .7z/.zip'
        BtnInstall       = 'INSTALAR / ACTUALIZAR CHIMERA'
        BtnCheckUpd      = 'Buscar actualización'
        BtnChangelog     = 'Ver novedades'
        BtnUninstall     = 'Desinstalar'
        SecConfigFont    = 'IDIOMA Y FUENTE CALIBRADA (CHIMERA.INI)'
        LblFontDesc      = 'Español activo: Bahnschrift SemiCondensed Bold (19/19/15/11) + chimera_language es'
        SecConfigVideo   = 'VIDEO, RENDIMIENTO Y JUGABILIDAD'
        ChkConsole       = 'Activar consola de desarrollador (console=1)'
        ChkOptimal       = 'Ajustes óptimos de Chimera (optimal_defaults=1)'
        ChkBgPlay        = 'Seguir ejecutando en segundo plano (background_playback=1)'
        ChkSkipIntro     = 'Saltar videos de introducción al abrir Halo'
        ChkVsync         = 'Activar VSync (reduce tearing, agrega latencia)'
        ChkWindowed      = 'Modo Ventana (windowed=1)'
        ChkBorderless    = 'Pantalla completa sin bordes (borderless=1)'
        ChkAutoQuery     = 'Cargar lista de servidores automáticamente'
        ChkMapCompat     = 'Lista de compatibilidad de mapas clásicos'
        ChkLua           = 'Permitir scripts Lua embebidos en mapas'
        ChkRamBuf        = 'Cargar mapas en RAM (requiere parche LAA)'
        ChkKeepIni       = 'Al actualizar, conservar mis ajustes previos de chimera.ini'
        LblAf            = 'Filtrado Anisotrópico:'
        BtnSaveIni       = 'Aplicar ajustes a chimera.ini'
        BtnOpenIni       = 'Abrir chimera.ini'
        BtnResetIni      = 'Restaurar de fábrica'
        SecDiag          = 'ESCÁNER DE INTEGRIDAD Y REPARACIÓN UNSC'
        BtnScan          = 'Ejecutar escaneo y reparar errores'
        BtnBackupIni     = 'Respaldar chimera.ini'
        BtnExportDiag    = 'Exportar reporte .txt'
        SecQuickDirs     = 'ACCESOS RÁPIDOS DE HALO'
        BtnOpenHalo      = 'Abrir carpeta Halo'
        BtnOpenMods      = 'Abrir mods\'
        BtnOpenMaps      = 'Abrir maps\'
        BtnSaveExit      = 'Guardar y Salir'
        BtnSaveLaunch    = 'Guardar, Salir e Iniciar Halo'
        HaloNotFound     = 'No se encontró halo.exe ni haloce.exe. Usa "Cambiar carpeta..." para ubicar tu juego.'
        BadgeNoHalo      = 'Halo no detectado'
        BadgeHaloOk      = 'Halo v1.0.10 Compatible'
        BadgeHaloOld     = 'Requiere Parche 1.0.10'
        BadgeChiNone     = 'Chimera: No instalado'
        BadgeChiMiss     = 'Chimera: Faltan archivos'
        BadgeChiVer      = 'Chimera {0}'
        ReadyLog         = 'Suite lista en Español. Fuente calibrada: Bahnschrift SemiCondensed (19/19/15/11).'
        OfflineReady     = 'Paquete offline oficial detectado en "chimera_files\" (v1.0.0r1326 listo sin internet).'
        SavingExit       = 'Configuración guardada correctamente.'
        LaunchingHalo    = 'Iniciando Halo...'
    }
    en = @{
        Motto            = 'The update to Halo PC that never was'
        Credits          = 'Chimera by SnowyMouse & contributors  •  UI created by SanboxYT (TheSanboxx)'
        TabDeploy        = 'DEPLOYMENT'
        TabConfig        = 'PRO SETTINGS'
        TabTools         = 'DIAGNOSTICS'
        TabCmds          = 'COMMANDS'
        BtnAutoFind      = 'Auto-detect'
        SecCmdVisual     = 'VISUAL, CAMERA & PERFORMANCE (CHIMERA_INIT.TXT)'
        SecCmdPlay       = 'GAMEPLAY, ANNOYANCE FILTERS & STREAMING'
        LblWidescreen    = 'Widescreen Fix:'
        LblFov           = 'FoV (e.g. auto, 70v):'
        LblThrottle      = 'FPS Cap (0=uncapped):'
        BtnPresetNoBs    = '"Block All Bullshit" Preset'
        BtnSaveCmds      = 'Save commands (chimera_init.txt)'
        BtnOpenInit      = 'Open chimera_init.txt'
        ChkMenuMusic     = 'Mute main menu music'
        ChkMultiInst     = 'Allow multiple Halo instances'
        ChkHotkeys       = 'Enable Chimera hotkeys (F5, Alt+1..9)'
        ChkMemBench      = 'Show map load benchmark'
        LblRes           = 'Resolution / Hz:'
        LblMapSize       = 'RAM Buffer (MiB):'
        BtnAutoMon       = 'Detect monitor'
        SecAdvTools      = 'CHIMERA UTILITIES (LAA 4GB, ZSTD COMPRESSOR & DIRECTX 9)'
        BtnPatchLaa      = 'Patch LAA (4 GB RAM)'
        BtnCompressMap   = 'Compress map (.map)'
        BtnDx9Help       = 'DirectX 9 (Fonts)'
        ChkCmdAf         = 'Anisotropic on objects (chimera_af)'
        ChkCmdUncapCin   = 'Uncap cutscenes >30 FPS (uncap_cinematic)'
        ChkCmdModelDet   = 'Force max model LOD (model_detail)'
        ChkCmdLockFpFov  = 'Lock weapon FoV (lock_fp_model_fov)'
        ChkCmdNoZoomBlur = 'Disable zoom blur (block_zoom_blur)'
        ChkCmdNoLetterbox= 'Remove cutscene bars (block_letterbox)'
        ChkCmdSplitHud   = 'Split-screen HUD (split_screen_hud)'
        ChkCmdShowFps    = 'Show FPS counter (show_fps)'
        ChkCmdShowTimer  = 'Show map timer (show_timer)'
        ChkCmdShowCoords = 'Show coordinates (show_coordinates)'
        ChkCmdNoMouseAcc = 'Disable mouse acceleration'
        ChkCmdAimAssist  = 'Controller Aim Assist (aim_assist)'
        ChkCmdNoAutoCenter='Disable vehicle auto-center'
        ChkCmdAutoUncrouch='Auto-uncrouch on run (auto_uncrouch)'
        ChkCmdShrinkWeap = 'Shrink empty weapons (shrink_empty_weapons)'
        ChkCmdSpamJoin   = 'Auto-retry full server (spam_to_join)'
        ChkCmdDevmode    = 'Multiplayer devmode (devmode)'
        ChkCmdAllPass    = 'Multi-team vehicles (allow_all_passengers)'
        ChkCmdNoLoadScr  = 'Skip server loading screen'
        ChkCmdNoHoldF1   = 'Hide "Hold F1 for score" banner'
        ChkCmdNoGtInd    = 'Hide gametype indicator'
        ChkCmdNoGtRules  = 'Hide gametype rules popup'
        ChkCmdNoQuotes   = 'Remove button prompt quotes'
        ChkCmdStreamer   = 'Streamer Mode (hide server & chat IPs)'
        AutoFoundLog     = 'Halo automatically detected at: {0}'
        AutoFoundMulti   = 'Found {0} Halo installations. Using: {1} (click Auto-detect to cycle).'
        AutoNotFoundLog  = 'Halo was not found automatically. Use "Change folder..." to locate it.'
        SecHalo          = '01 // DETECTED HALO INSTALLATION'
        BtnChangeDir     = 'Change folder...'
        SecSource        = '02 // CHIMERA SOURCE (CLOUD OR LOCAL PATH)'
        RbCloud          = 'Cloud — Download & update from official GitHub (SnowyMouse/chimera)'
        RbLocal          = 'Local / Offline — Install from folder or archive (.7z / .zip):'
        BtnFolder        = 'Folder...'
        BtnArchive       = 'Archive .7z/.zip'
        BtnInstall       = 'INSTALL / UPDATE CHIMERA'
        BtnCheckUpd      = 'Check updates'
        BtnChangelog     = 'Release notes'
        BtnUninstall     = 'Uninstall'
        SecConfigFont    = 'LANGUAGE & CALIBRATED FONT (CHIMERA.INI)'
        LblFontDesc      = 'English active: Official Chimera Interstate-Bold (20/20/15/11) + chimera_language en'
        SecConfigVideo   = 'VIDEO, PERFORMANCE & GAMEPLAY'
        ChkConsole       = 'Enable developer console (console=1)'
        ChkOptimal       = 'Chimera optimal defaults (optimal_defaults=1)'
        ChkBgPlay        = 'Keep running in background (background_playback=1)'
        ChkSkipIntro     = 'Skip startup intro videos'
        ChkVsync         = 'Enable VSync (reduces tearing, adds input lag)'
        ChkWindowed      = 'Windowed mode (windowed=1)'
        ChkBorderless    = 'Borderless fullscreen (borderless=1)'
        ChkAutoQuery     = 'Auto-query multiplayer server list'
        ChkMapCompat     = 'Enable legacy map compatibility list'
        ChkLua           = 'Load embedded Lua scripts in maps'
        ChkRamBuf        = 'Load maps into RAM (requires LAA patch)'
        ChkKeepIni       = 'Preserve my custom chimera.ini when updating'
        LblAf            = 'Anisotropic Filtering:'
        BtnSaveIni       = 'Apply settings to chimera.ini'
        BtnOpenIni       = 'Open chimera.ini'
        BtnResetIni      = 'Restore defaults'
        SecDiag          = 'UNSC INTEGRITY SCANNER & AUTO-FIX'
        BtnScan          = 'Run full scan & fix common issues'
        BtnBackupIni     = 'Backup chimera.ini'
        BtnExportDiag    = 'Export report .txt'
        SecQuickDirs     = 'HALO QUICK FOLDERS'
        BtnOpenHalo      = 'Open Halo folder'
        BtnOpenMods      = 'Open mods\'
        BtnOpenMaps      = 'Open maps\'
        BtnSaveExit      = 'Save & Exit'
        BtnSaveLaunch    = 'Save, Exit & Launch Halo'
        HaloNotFound     = 'halo.exe or haloce.exe not found. Use "Change folder..." to locate your game.'
        BadgeNoHalo      = 'Halo not detected'
        BadgeHaloOk      = 'Halo v1.0.10 Compatible'
        BadgeHaloOld     = 'Requires 1.0.10 Patch'
        BadgeChiNone     = 'Chimera: Not installed'
        BadgeChiMiss     = 'Chimera: Missing files'
        BadgeChiVer      = 'Chimera {0}'
        ReadyLog         = 'Suite ready in English. Official Chimera font: Interstate-Bold (20/20/15/11).'
        OfflineReady     = 'Official offline bundle detected in "chimera_files\" (v1.0.0r1326 ready offline).'
        SavingExit       = 'Configuration saved successfully.'
        LaunchingHalo    = 'Launching Halo...'
    }
}



# ==============================================================================
# TOOLTIPS DETALLADOS AL PASAR EL MOUSE (ES / EN)
# ==============================================================================
$global:Tips = @{
    es = @{
        BtnSwitchLang  = 'Cambia al instante todo el instalador, la fuente calibrada y el idioma de Chimera entre Español e Inglés.'
        BadgeHalo      = 'Muestra la edición de Halo detectada y si cuenta con el parche 1.0.10 requerido por Chimera.'
        BadgeChimera   = 'Indica la versión de Chimera instalada actualmente y si sus archivos principales están completos.'
        BadgeLAA       = 'Indica si tu ejecutable de Halo tiene el parche Large Address Aware (4 GB de RAM en lugar del límite clásico de 2 GB).'
        BtnBrowseHalo  = 'Selecciona manualmente otra carpeta de Halo si tienes varias instalaciones (Retail, Custom Edition o Trial).'
        RbCloud        = 'Descarga la última versión oficial directamente desde GitHub (SnowyMouse/chimera) con verificación SHA-256 y respaldo DNS automático.'
        RbLocal        = 'Instala Chimera sin conexión a internet usando la carpeta chimera_files incluida o cualquier archivo .7z / .zip local.'
        BtnPickFolder  = 'Elige una carpeta local en tu PC que contenga strings.dll, chimera.ini y la carpeta fonts.'
        BtnPickFile    = 'Selecciona un paquete comprimido .7z o .zip de Chimera descargado previamente.'
        ChkKeepIni     = 'Al actualizar Chimera, mantiene intacto tu chimera.ini actual y guarda la plantilla nueva en chimera.ini.new.'
        BtnInstall     = 'Respalda tu strings.dll original en strings-old.dll, instala o actualiza Chimera, copia las fuentes y aplica tu idioma.'
        BtnCheckUpd    = 'Consulta en vivo la API de GitHub para comprobar si salió una versión más reciente de Chimera.'
        BtnChangelog   = 'Muestra la lista oficial de correcciones y novedades de la última versión publicada en GitHub.'
        BtnUninstall   = 'Desinstala Chimera y restaura tu strings.dll original de Halo desde strings-old.dll.'
        ChkConsole     = 'Activa la consola de comandos dentro del juego (se abre con la tecla ~ / º para escribir comandos chimera_*).'
        ChkOptimal     = 'Habilita el paquete recomendado de Chimera: interpolación fluida, FOV automático, sin aceleración de ratón, FPS hasta 300 y mejoras visuales.'
        ChkBgPlay      = 'Permite que Halo siga ejecutándose y reproduciendo audio/video cuando cambias de ventana con Alt+Tab.'
        ChkSkipIntro   = 'Salta los videos de introducción (Microsoft, Bungie, Gearbox) para entrar al menú principal mucho más rápido.'
        ChkAutoQuery   = 'Carga automáticamente la lista de servidores multijugador apenas abres el menú de Internet.'
        ChkMapCompat   = 'Activa la lista de compatibilidad de Chimera para corregir shaders y errores gráficos en mapas clásicos antiguos.'
        ChkVsync       = 'Sincroniza los FPS con la frecuencia de tu monitor para evitar cortes horizontales (tearing), pero puede añadir algo de latencia.'
        ChkWindowed    = 'Ejecuta Halo dentro de una ventana normal de Windows en lugar de pantalla completa exclusiva.'
        ChkBorderless  = 'Ejecuta Halo en pantalla completa sin bordes para hacer Alt+Tab instantáneo sin parpadeos (activa windowed=1 automáticamente).'
        ChkLua         = 'Permite ejecutar scripts Lua incrustados dentro de mapas personalizados (desactivado por defecto por seguridad).'
        ChkRamBuf      = 'Carga los mapas directamente en la memoria RAM para eliminar tirones al cargar. Requiere que tu ejecutable tenga el parche LAA (4 GB).'
        CmbAf          = 'Controla la nitidez de las texturas del suelo y paredes a distancia. 16x da la mejor calidad sin pérdida de rendimiento en PCs modernos.'
        BtnSaveIni     = 'Guarda ahora mismo todas estas opciones, el idioma y la fuente calibrada en chimera.ini y chimera_init.txt.'
        BtnOpenIni     = 'Abre chimera.ini en el Bloc de notas por si deseas editar parámetros avanzados manualmente.'
        BtnResetIni    = 'Restaura el chimera.ini limpio de fábrica y vuelve a aplicar tu idioma y fuente calibrada.'
        BtnScan        = 'Revisa todos los archivos esenciales de Halo, DirectX 9, conflictos con HAC2/Open Sauce y limpia duplicados mal puestos en controls\.'
        BtnBackupIni   = 'Crea una copia de seguridad fechada de tu chimera.ini actual dentro de la carpeta de Halo.'
        BtnExportDiag  = 'Genera un archivo .txt con el diagnóstico completo de tu Halo y Chimera para revisar o compartir.'
        BtnOpenHalo    = 'Abre la carpeta principal de tu instalación de Halo en el Explorador de Windows.'
        BtnOpenMods    = 'Abre la carpeta mods\ donde puedes colocar mods DLL compatibles con Chimera.'
        BtnOpenMaps    = 'Abre la carpeta maps\ donde se almacenan los mapas de campaña y multijugador.'
        BtnGithub      = 'Abre en tu navegador el repositorio oficial de SnowyMouse/chimera en GitHub.'
        BtnSaveExit    = 'Guarda tus ajustes e idioma en chimera.ini y cierra el instalador.'
        BtnSaveLaunch  = 'Guarda toda tu configuración, cierra el instalador y ejecuta Halo inmediatamente.'
        BtnTabCmds     = 'Configura los comandos oficiales de Chimera (FoV, Widescreen Fix, quitar aceleración de mouse, pantallas de carga, modo streamer, FPS, etc.) sin escribir en consola.'
        ChkMenuMusic   = 'Activa main_menu_music=0 en chimera.ini para silenciar la música del menú principal de Halo.'
        ChkMultiInst   = 'Activa multiple_instances=1 para poder abrir dos o más ventanas de Halo al mismo tiempo (útil para probar servidores locales).'
        ChkHotkeys     = 'Activa [hotkey] enabled=1 en chimera.ini para usar atajos como F5 (chat), Alt+1..9 (marcadores) y Ctrl+1..9 (historial).'
        ChkMemBench    = 'Activa [memory] benchmark=1 para mostrar el tiempo de carga cada vez que entras a un mapa.'
        TxtWidth       = 'Ancho de resolución en píxeles (ej. 1920) o "auto" para usar el tamaño de tu monitor.'
        TxtHeight      = 'Alto de resolución en píxeles (ej. 1080) o "auto" para usar el tamaño de tu monitor.'
        TxtRefresh     = 'Tasa de refresco en Hz (ej. 144, 165, 240). Usa 0 para automático. Chimera soporta más de 120 Hz.'
        TxtMapSize     = 'Tamaño del buffer en RAM (en MiB, por defecto 1024) cuando cargas mapas directamente en memoria.'
        BtnAutoMon     = 'Detecta automáticamente la resolución y frecuencia (Hz) actuales de tu monitor principal y las rellena aquí.'
        CmbWidescreen  = 'chimera_widescreen_fix: corrige el estiramiento del HUD y menús en monitores anchos. 0=Off, 1=HUD completo, 2=HUD centrado 4:3, 3=HUD centrado 16:9.'
        TxtFov         = 'chimera_fov: campo de visión. Usa "auto" para ajuste automático, un número con "v" (ej. 70v) para FoV vertical fijo, o déjalo vacío.'
        TxtThrottleFps = 'chimera_throttle_fps: limita los FPS máximos de Halo (ej. 144 o 60). Pon 0 o déjalo vacío para FPS ilimitados.'
        ChkCmdAf       = 'chimera_af 1: activa filtrado anisotrópico tanto en el mapa como en armas y objetos individuales.'
        ChkCmdUncapCin = 'chimera_uncap_cinematic 1: quita el límite de 30 FPS en las cinemáticas del juego para verlas fluidas.'
        ChkCmdModelDet = 'chimera_model_detail 1: fuerza el nivel máximo de detalle (LOD) en todos los modelos sin romper la criocápsula.'
        ChkCmdLockFpFov= 'chimera_lock_fp_model_fov 1: evita que el modelo del arma en primera persona se estire o encoja al cambiar el FoV.'
        ChkCmdNoZoomBlur='chimera_block_zoom_blur 1: elimina el efecto borroso al apuntar con zoom sin usar modo seguro.'
        ChkCmdNoLetterbox='chimera_block_letterbox 1: elimina las barras negras superior e inferior durante las cinemáticas.'
        ChkCmdSplitHud = 'chimera_split_screen_hud 1: reemplaza el HUD normal por el HUD compacto estilo pantalla dividida de Xbox.'
        ChkCmdShowFps  = 'chimera_show_fps 1: muestra el contador de fotogramas por segundo (FPS) en tiempo real.'
        ChkCmdShowTimer= 'chimera_show_timer 1: muestra el tiempo transcurrido desde que inició el mapa (ideal para speedruns).'
        ChkCmdShowCoords='chimera_show_coordinates 1: muestra tus coordenadas X, Y, Z actuales en pantalla.'
        ChkCmdNoMouseAcc='chimera_block_mouse_acceleration 1: desactiva la aceleración artificial que Halo añade al mouse para apuntar con precisión 1:1.'
        ChkCmdAimAssist= 'chimera_aim_assist 1: repara el Aim Assist roto de Halo PC (solo funciona cuando juegas con mando/sticks analógicos).'
        ChkCmdNoAutoCenter='chimera_block_auto_center 1: desactiva el autocentrado molesto de la cámara al conducir vehículos.'
        ChkCmdAutoUncrouch='chimera_auto_uncrouch 1: te levanta automáticamente si estabas agachado y empiezas a correr a máxima velocidad.'
        ChkCmdShrinkWeap='chimera_shrink_empty_weapons 1: hace más pequeñas las armas sin munición en el suelo para distinguirlas rápido.'
        ChkCmdSpamJoin = 'chimera_spam_to_join 1: reintenta conectarse automáticamente si el servidor al que entras está lleno.'
        ChkCmdDevmode  = 'chimera_devmode 1: habilita comandos de desarrollador sin bloquearte el acceso al multijugador.'
        ChkCmdAllPass  = 'chimera_allow_all_passengers 1: al crear partida, permite que jugadores de distintos equipos suban al mismo vehículo.'
        ChkCmdNoLoadScr= 'chimera_block_loading_screen 1: quita la pantalla de carga al entrar a un servidor para que no te maten a ciegas.'
        ChkCmdNoHoldF1 = 'chimera_block_hold_f1 1: oculta el mensaje "Mantén F1 para ver el marcador" al entrar a servidores.'
        ChkCmdNoGtInd  = 'chimera_block_gametype_indicator 1: oculta el icono del modo de juego (como en Xbox original).'
        ChkCmdNoGtRules= 'chimera_block_gametype_rules 1: oculta el texto de reglas del modo de juego al entrar en Custom Edition.'
        ChkCmdNoQuotes = 'chimera_block_button_quotes 1: quita las comillas en los avisos de botones (ej. Mantén E en vez de Mantén "E").'
        ChkCmdStreamer = 'Modo Streamer (chimera_block_server_ip 1 + chimera_chat_block_ips 1): oculta la IP del servidor en el marcador y bloquea IPs en el chat.'
        BtnPresetNoBs  = 'Equivalente al comando oficial chimera_block_all_bullshit: marca de un clic los 5 bloqueos recomendados (mouse acceleration, loading screen, hold F1, gametype indicator y rules).'
        BtnSaveCmds    = 'Guarda todos estos comandos y tu idioma en chimera_init.txt para que Chimera los ejecute automáticamente cada vez que abras Halo.'
        BtnOpenInit    = 'Abre chimera_init.txt en el Bloc de notas para revisar o añadir comandos manuales extra.'
        BtnPatchLaa    = 'Aplica de forma segura el parche LAA (Large Address Aware, 4 GB de RAM) al ejecutable de Halo haciendo una copia .bak primero. Requerido para cargar mapas en RAM.'
        BtnCompressMap = 'Usa chimera-compress.exe (incluido con Chimera) para comprimir un archivo .map con Zstd y reducir drásticamente su peso en disco.'
        BtnDx9Help     = 'Abre la descarga oficial de Microsoft DirectX 9 End-User Runtime (recomendada en el FAQ de Chimera si no cargan las fuentes personalizadas).'
    }
    en = @{
        BtnSwitchLang  = 'Instantly switches the entire installer, calibrated font, and Chimera language between English and Spanish.'
        BadgeHalo      = 'Shows the detected Halo edition and whether it has the 1.0.10 patch required by Chimera.'
        BadgeChimera   = 'Shows the currently installed Chimera version and whether its core files are intact.'
        BadgeLAA       = 'Indicates whether your Halo executable has the Large Address Aware patch (4 GB RAM instead of the classic 2 GB limit).'
        BtnBrowseHalo  = 'Manually select another Halo installation folder (Retail, Custom Edition, or Trial).'
        RbCloud        = 'Downloads the latest official release directly from GitHub (SnowyMouse/chimera) with SHA-256 verification and automatic DNS fallback.'
        RbLocal        = 'Installs Chimera offline from the bundled chimera_files folder or any local .7z / .zip archive.'
        BtnPickFolder  = 'Browse for a local folder containing strings.dll, chimera.ini, and the fonts directory.'
        BtnPickFile    = 'Browse for a previously downloaded Chimera .7z or .zip archive.'
        ChkKeepIni     = 'Preserves your custom chimera.ini when updating Chimera and saves the new default template as chimera.ini.new.'
        BtnInstall     = 'Backs up your original strings.dll to strings-old.dll, installs/updates Chimera, copies fonts, and applies your language.'
        BtnCheckUpd    = 'Queries the live GitHub API to check if a newer Chimera release is available.'
        BtnChangelog   = 'Displays the official release notes and fixes for the latest GitHub release.'
        BtnUninstall   = 'Removes Chimera and restores your original Halo strings.dll from strings-old.dll.'
        ChkConsole     = 'Enables the in-game developer console (press ~ to run chimera_* commands).'
        ChkOptimal     = 'Enables Chimera recommended defaults: smooth interpolation, auto FOV, no mouse acceleration, 300 FPS cap, and visual fixes.'
        ChkBgPlay      = 'Allows Halo to keep running audio and video while tabbed out with Alt+Tab.'
        ChkSkipIntro   = 'Skips startup intro videos (Microsoft, Bungie, Gearbox) to reach the main menu faster.'
        ChkAutoQuery   = 'Automatically fetches the multiplayer server list as soon as you open the Internet menu.'
        ChkMapCompat   = 'Enables Chimera legacy map compatibility list so older custom maps render properly.'
        ChkVsync       = 'Synchronizes frame rate with your monitor refresh rate to eliminate screen tearing (may add input lag).'
        ChkWindowed    = 'Runs Halo inside a standard Windows window instead of exclusive fullscreen.'
        ChkBorderless  = 'Runs Halo in borderless fullscreen for instant Alt+Tab switching (automatically enables windowed=1).'
        ChkLua         = 'Allows loading Lua scripts embedded inside custom map files (disabled by default for safety).'
        ChkRamBuf      = 'Loads maps directly into RAM to eliminate disk stutter. Requires an LAA-patched (4 GB) Halo executable.'
        CmbAf          = 'Controls texture sharpness at oblique angles. 16x provides the crispest visuals with negligible GPU impact.'
        BtnSaveIni     = 'Immediately saves all checkboxes, language, and font settings to chimera.ini and chimera_init.txt.'
        BtnOpenIni     = 'Opens chimera.ini in Notepad for manual advanced configuration.'
        BtnResetIni    = 'Restores the stock chimera.ini template and reapplies your selected language and font.'
        BtnScan        = 'Checks core Halo files, DirectX 9, HAC2/Open Sauce conflicts, and removes misplaced files in controls\.'
        BtnBackupIni   = 'Creates a timestamped backup copy of your current chimera.ini in the Halo folder.'
        BtnExportDiag  = 'Exports a full .txt diagnostic report of your Halo and Chimera setup.'
        BtnOpenHalo    = 'Opens your main Halo installation folder in Windows Explorer.'
        BtnOpenMods    = 'Opens the mods\ folder where Chimera-compatible DLL mods are placed.'
        BtnOpenMaps    = 'Opens the maps\ folder containing campaign and multiplayer maps.'
        BtnGithub      = 'Opens the official SnowyMouse/chimera repository on GitHub in your browser.'
        BtnSaveExit    = 'Saves your settings and language to chimera.ini and closes the installer.'
        BtnSaveLaunch  = 'Saves all settings, closes the installer, and launches Halo immediately.'
        BtnTabCmds     = 'Configure official Chimera commands (FoV, Widescreen Fix, block mouse acceleration, block loading screens, streamer mode, FPS, etc.) without typing in console.'
        ChkMenuMusic   = 'Sets main_menu_music=0 in chimera.ini to mute the Halo main menu music.'
        ChkMultiInst   = 'Sets multiple_instances=1 so you can run two or more Halo windows at the same time (useful for local hosting tests).'
        ChkHotkeys     = 'Enables [hotkey] enabled=1 in chimera.ini to use shortcuts like F5 (chat), Alt+1..9 (server bookmarks), and Ctrl+1..9 (history).'
        ChkMemBench    = 'Enables [memory] benchmark=1 to show map load times whenever a map loads.'
        TxtWidth       = 'Screen width in pixels (e.g. 1920) or "auto" to match your desktop resolution.'
        TxtHeight      = 'Screen height in pixels (e.g. 1080) or "auto" to match your desktop resolution.'
        TxtRefresh     = 'Monitor refresh rate in Hz (e.g. 144, 165, 240). Set 0 for automatic. Chimera supports >120 Hz.'
        TxtMapSize     = 'RAM buffer size in MiB (default 1024) when loading maps directly into memory.'
        BtnAutoMon     = 'Automatically detects your primary display resolution and refresh rate (Hz) and fills these fields.'
        CmbWidescreen  = 'chimera_widescreen_fix: fixes HUD/menu stretching on widescreen displays. 0=Off, 1=Full HUD, 2=Center 4:3 HUD, 3=Center 16:9 HUD.'
        TxtFov         = 'chimera_fov: field of view. Use "auto", a vertical value with "v" (e.g. 70v), or leave blank for default.'
        TxtThrottleFps = 'chimera_throttle_fps: caps Halo max FPS (e.g. 144 or 60). Set 0 or leave blank for uncapped FPS.'
        ChkCmdAf       = 'chimera_af 1: enables anisotropic filtering on both level geometry and individual objects/weapons.'
        ChkCmdUncapCin = 'chimera_uncap_cinematic 1: uncaps cutscene frame rate above 30 FPS.'
        ChkCmdModelDet = 'chimera_model_detail 1: forces highest model LOD detail while keeping the cryotube safe from the 4K glitch.'
        ChkCmdLockFpFov= 'chimera_lock_fp_model_fov 1: prevents first-person weapon viewmodels from scaling when changing camera FoV.'
        ChkCmdNoZoomBlur='chimera_block_zoom_blur 1: removes the zoom blur effect cleanly without needing safe mode.'
        ChkCmdNoLetterbox='chimera_block_letterbox 1: removes black letterbox bars during cutscenes.'
        ChkCmdSplitHud = 'chimera_split_screen_hud 1: overrides the standard HUD with the compact Xbox split-screen HUD.'
        ChkCmdShowFps  = 'chimera_show_fps 1: displays a real-time FPS counter on screen.'
        ChkCmdShowTimer= 'chimera_show_timer 1: displays elapsed time since the map started.'
        ChkCmdShowCoords='chimera_show_coordinates 1: displays your live X, Y, Z player coordinates.'
        ChkCmdNoMouseAcc='chimera_block_mouse_acceleration 1: removes Halo built-in mouse acceleration for clean 1:1 aiming.'
        ChkCmdAimAssist= 'chimera_aim_assist 1: restores broken Halo PC aim assist (analog controller sticks only).'
        ChkCmdNoAutoCenter='chimera_block_auto_center 1: disables automatic camera centering while driving vehicles.'
        ChkCmdAutoUncrouch='chimera_auto_uncrouch 1: automatically uncrouches when running at full speed on the ground.'
        ChkCmdShrinkWeap='chimera_shrink_empty_weapons 1: shrinks empty weapons on the ground so they are easy to spot.'
        ChkCmdSpamJoin = 'chimera_spam_to_join 1: automatically retries joining when a server is full.'
        ChkCmdDevmode  = 'chimera_devmode 1: enables devmode commands without blocking multiplayer access.'
        ChkCmdAllPass  = 'chimera_allow_all_passengers 1: when hosting, allows players from any team to ride in the same vehicle.'
        ChkCmdNoLoadScr= 'chimera_block_loading_screen 1: removes the blinding loading screen when joining multiplayer servers.'
        ChkCmdNoHoldF1 = 'chimera_block_hold_f1 1: hides the "Hold F1 for score" banner when joining servers.'
        ChkCmdNoGtInd  = 'chimera_block_gametype_indicator 1: hides the gametype indicator (matching original Xbox).'
        ChkCmdNoGtRules= 'chimera_block_gametype_rules 1: hides gametype rules text when joining Custom Edition servers.'
        ChkCmdNoQuotes = 'chimera_block_button_quotes 1: removes quotation marks around key prompts (e.g. Hold E instead of Hold "E").'
        ChkCmdStreamer = 'Streamer Mode (chimera_block_server_ip 1 + chimera_chat_block_ips 1): hides server IP on scoreboard and blocks IPs in custom chat.'
        BtnPresetNoBs  = 'Equivalent to official chimera_block_all_bullshit: enables all 5 recommended annoyance filters in one click.'
        BtnSaveCmds    = 'Saves all selected commands and your language to chimera_init.txt so Chimera runs them automatically on launch.'
        BtnOpenInit    = 'Opens chimera_init.txt in Notepad to review or add extra custom commands.'
        BtnPatchLaa    = 'Safely applies the LAA (Large Address Aware, 4 GB RAM) flag to Halo executable after creating a .bak backup. Required for maps in RAM.'
        BtnCompressMap = 'Uses chimera-compress.exe (bundled with Chimera) to compress a .map file with Zstd and drastically reduce disk size.'
        BtnDx9Help     = 'Opens the official Microsoft DirectX 9 End-User Runtime download page (cited in Chimera FAQ when custom fonts fail to load).'
    }
}

# ==============================================================================
# INTERFAZ WPF (XAML) — HALO: COMBAT EVOLVED UNSC EDITION v4.0
# ==============================================================================
[xml]$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Halo: Combat Evolved — Chimera Deployment Suite"
        Width="900" Height="740"
        WindowStartupLocation="CenterScreen"
        WindowStyle="None"
        AllowsTransparency="True"
        Background="Transparent"
        ResizeMode="NoResize"
        FontFamily="Segoe UI">

    <Window.Resources>
        <Style TargetType="ToolTip">
            <Setter Property="Background" Value="#0A1628"/>
            <Setter Property="Foreground" Value="#E2E8F0"/>
            <Setter Property="BorderBrush" Value="#38BDF8"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="Padding" Value="10,7"/>
            <Setter Property="FontSize" Value="11.5"/>
            <Setter Property="MaxWidth" Value="340"/>
            <Setter Property="HasDropShadow" Value="True"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="ToolTip">
                        <Border Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}"
                                BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="8" Padding="{TemplateBinding Padding}">
                            <TextBlock Text="{TemplateBinding Content}" Foreground="{TemplateBinding Foreground}"
                                       FontSize="{TemplateBinding FontSize}" TextWrapping="Wrap" MaxWidth="320"/>
                        </Border>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style x:Key="PrimaryBtn" TargetType="Button">
            <Setter Property="Foreground" Value="#041019"/>
            <Setter Property="FontWeight" Value="Bold"/>
            <Setter Property="FontSize" Value="12.5"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="bd" CornerRadius="8" Padding="{TemplateBinding Padding}">
                            <Border.Background>
                                <LinearGradientBrush StartPoint="0,0" EndPoint="1,1">
                                    <GradientStop Color="#38BDF8" Offset="0"/>
                                    <GradientStop Color="#2DD4BF" Offset="1"/>
                                </LinearGradientBrush>
                            </Border.Background>
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="bd" Property="Opacity" Value="0.90"/></Trigger>
                            <Trigger Property="IsPressed" Value="True"><Setter TargetName="bd" Property="Opacity" Value="0.78"/></Trigger>
                            <Trigger Property="IsEnabled" Value="False"><Setter TargetName="bd" Property="Opacity" Value="0.40"/></Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style x:Key="LaunchBtn" TargetType="Button">
            <Setter Property="Foreground" Value="#03140D"/>
            <Setter Property="FontWeight" Value="Bold"/>
            <Setter Property="FontSize" Value="12.5"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="bd" CornerRadius="8" Padding="{TemplateBinding Padding}">
                            <Border.Background>
                                <LinearGradientBrush StartPoint="0,0" EndPoint="1,1">
                                    <GradientStop Color="#34D399" Offset="0"/>
                                    <GradientStop Color="#10B981" Offset="1"/>
                                </LinearGradientBrush>
                            </Border.Background>
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="bd" Property="Opacity" Value="0.90"/></Trigger>
                            <Trigger Property="IsPressed" Value="True"><Setter TargetName="bd" Property="Opacity" Value="0.78"/></Trigger>
                            <Trigger Property="IsEnabled" Value="False"><Setter TargetName="bd" Property="Opacity" Value="0.40"/></Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style x:Key="SecondaryBtn" TargetType="Button">
            <Setter Property="Foreground" Value="#E2E8F0"/>
            <Setter Property="FontWeight" Value="SemiBold"/>
            <Setter Property="FontSize" Value="12"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="bd" CornerRadius="8" Background="#122136" BorderBrush="#264269" BorderThickness="1" Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="bd" Property="Background" Value="#1B3252"/>
                                <Setter TargetName="bd" Property="BorderBrush" Value="#38BDF8"/>
                            </Trigger>
                            <Trigger Property="IsPressed" Value="True"><Setter TargetName="bd" Property="Background" Value="#0D192B"/></Trigger>
                            <Trigger Property="IsEnabled" Value="False"><Setter TargetName="bd" Property="Opacity" Value="0.40"/></Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style x:Key="DangerBtn" TargetType="Button">
            <Setter Property="Foreground" Value="#FCA5A5"/>
            <Setter Property="FontWeight" Value="SemiBold"/>
            <Setter Property="FontSize" Value="12"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="bd" CornerRadius="8" Background="#24131B" BorderBrush="#5C2434" BorderThickness="1" Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="bd" Property="Background" Value="#3B1826"/>
                                <Setter TargetName="bd" Property="BorderBrush" Value="#F87171"/>
                                <Setter Property="Foreground" Value="#FFFFFF"/>
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False"><Setter TargetName="bd" Property="Opacity" Value="0.40"/></Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style x:Key="TabBtn" TargetType="Button">
            <Setter Property="Foreground" Value="#94A3B8"/>
            <Setter Property="FontWeight" Value="Bold"/>
            <Setter Property="FontSize" Value="11.5"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="bd" CornerRadius="7" Background="Transparent" BorderBrush="Transparent" BorderThickness="1" Padding="14,7">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="bd" Property="Background" Value="#13243B"/>
                                <Setter Property="Foreground" Value="#E2E8F0"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style x:Key="LangCardBtn" TargetType="Button">
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="bd" CornerRadius="14" Background="#0E1C33" BorderBrush="#24436B" BorderThickness="1.5" Padding="24,22">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="bd" Property="Background" Value="#14294A"/>
                                <Setter TargetName="bd" Property="BorderBrush" Value="#38BDF8"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style x:Key="WinCtrlBtn" TargetType="Button">
            <Setter Property="Width" Value="34"/>
            <Setter Property="Height" Value="28"/>
            <Setter Property="Foreground" Value="#94A3B8"/>
            <Setter Property="FontSize" Value="13"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="bd" CornerRadius="6" Background="Transparent">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="bd" Property="Background" Value="#1E293B"/>
                                <Setter Property="Foreground" Value="#FFFFFF"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style x:Key="ModernInput" TargetType="TextBox">
            <Setter Property="Background" Value="#070E1B"/>
            <Setter Property="Foreground" Value="#E2E8F0"/>
            <Setter Property="BorderBrush" Value="#233856"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="Padding" Value="10,0"/>
            <Setter Property="FontSize" Value="12"/>
            <Setter Property="VerticalContentAlignment" Value="Center"/>
        </Style>

        <Style TargetType="CheckBox">
            <Setter Property="Foreground" Value="#CBD5E1"/>
            <Setter Property="FontSize" Value="12"/>
            <Setter Property="Cursor" Value="Hand"/>
        </Style>
        <Style TargetType="RadioButton">
            <Setter Property="Foreground" Value="#E2E8F0"/>
            <Setter Property="FontSize" Value="12.5"/>
            <Setter Property="Cursor" Value="Hand"/>
        </Style>
    </Window.Resources>

    <Border Margin="12" CornerRadius="16" BorderBrush="#28507D" BorderThickness="1.3">
        <Border.Effect>
            <DropShadowEffect BlurRadius="24" ShadowDepth="4" Opacity="0.72" Color="#000000"/>
        </Border.Effect>
        <Border.Background>
            <LinearGradientBrush StartPoint="0,0" EndPoint="0.4,1">
                <GradientStop Color="#0A1426" Offset="0"/>
                <GradientStop Color="#060B16" Offset="1"/>
            </LinearGradientBrush>
        </Border.Background>

        <Grid>
            <!-- ==================== VISTA PRINCIPAL ==================== -->
            <Grid x:Name="MainView">
                <Grid.RowDefinitions>
                    <RowDefinition Height="92"/>
                    <RowDefinition Height="44"/>
                    <RowDefinition Height="*"/>
                    <RowDefinition Height="128"/>
                    <RowDefinition Height="64"/>
                </Grid.RowDefinitions>

                <!-- HEADER CON LOGO HALO CE + LEMA -->
                <Border x:Name="TitleBar" Grid.Row="0" CornerRadius="15,15,0,0" BorderBrush="#1C3758" BorderThickness="0,0,0,1">
                    <Border.Background>
                        <LinearGradientBrush StartPoint="0,0" EndPoint="1,0">
                            <GradientStop Color="#0D1D36" Offset="0"/>
                            <GradientStop Color="#0A1527" Offset="0.58"/>
                            <GradientStop Color="#0D263C" Offset="1"/>
                        </LinearGradientBrush>
                    </Border.Background>
                    <Grid Margin="20,0,14,0">
                        <Grid.ColumnDefinitions>
                            <ColumnDefinition Width="64"/>
                            <ColumnDefinition Width="*"/>
                            <ColumnDefinition Width="Auto"/>
                        </Grid.ColumnDefinitions>

                        <!-- Emblema Anillo Halo Forerunner -->
                        <Canvas Grid.Column="0" Width="52" Height="52" VerticalAlignment="Center" HorizontalAlignment="Left">
                            <Ellipse Width="48" Height="48" Canvas.Left="2" Canvas.Top="2" Stroke="#38BDF8" StrokeThickness="2.4" Opacity="0.95"/>
                            <Ellipse Width="34" Height="34" Canvas.Left="9" Canvas.Top="9" Stroke="#2DD4BF" StrokeThickness="1.4" StrokeDashArray="5 2"/>
                            <Path Data="M 14,26 A 12,12 0 1 1 38,26" Stroke="#7DD3FC" StrokeThickness="2" Opacity="0.85"/>
                            <Polygon Points="26,12 36,26 26,40 16,26" Fill="#38BDF8" Opacity="0.18" Stroke="#7DD3FC" StrokeThickness="1.2"/>
                            <Ellipse Width="7" Height="7" Canvas.Left="22.5" Canvas.Top="22.5" Fill="#38BDF8"/>
                        </Canvas>

                        <!-- Logo tipografico Halo: Combat Evolved + Lema -->
                        <StackPanel Grid.Column="1" VerticalAlignment="Center">
                            <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
                                <TextBlock Text="H A L O" Foreground="#F8FAFC" FontSize="22" FontWeight="Bold" FontFamily="Bahnschrift SemiCondensed">
                                    <TextBlock.Effect>
                                        <DropShadowEffect Color="#38BDF8" BlurRadius="10" ShadowDepth="0" Opacity="0.55"/>
                                    </TextBlock.Effect>
                                </TextBlock>
                                <TextBlock Text="COMBAT EVOLVED" Foreground="#38BDF8" FontSize="11.5" FontWeight="Bold" VerticalAlignment="Bottom" Margin="8,0,0,4"/>
                                <Border Background="#112A42" BorderBrush="#2B6290" BorderThickness="1" CornerRadius="5" Padding="7,2" Margin="12,0,0,2" VerticalAlignment="Center">
                                    <TextBlock Text="CHIMERA SUITE • ADMIN" Foreground="#7DD3FC" FontSize="9.5" FontWeight="Bold"/>
                                </Border>
                            </StackPanel>
                            <TextBlock x:Name="TxtMotto" Text="La actualización de Halo que nunca llegó" Foreground="#CBD5E1" FontSize="12" FontStyle="Italic" Margin="0,2,0,0"/>
                        </StackPanel>

                        <!-- Switch idioma + Botones ventana -->
                        <StackPanel Grid.Column="2" Orientation="Horizontal" VerticalAlignment="Top" Margin="0,12,0,0">
                            <Button x:Name="BtnSwitchLang" Content="ES / EN" Style="{StaticResource SecondaryBtn}" Height="28" Padding="10,0" Margin="0,0,8,0" FontSize="11"/>
                            <Button x:Name="BtnMin" Content="—" Style="{StaticResource WinCtrlBtn}" Margin="0,0,4,0"/>
                            <Button x:Name="BtnClose" Content="✕" Style="{StaticResource WinCtrlBtn}"/>
                        </StackPanel>
                    </Grid>
                </Border>

                <!-- BARRA DE PESTAÑAS + BADGES DE ESTADO -->
                <Border Grid.Row="1" Background="#0A1323" BorderBrush="#182C47" BorderThickness="0,0,0,1" Padding="20,0">
                    <Grid>
                        <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
                            <Button x:Name="BtnTabDeploy" Content="DESPLIEGUE" Style="{StaticResource TabBtn}" Margin="0,0,4,0"/>
                            <Button x:Name="BtnTabConfig" Content="AJUSTES PRO" Style="{StaticResource TabBtn}" Margin="0,0,4,0"/>
                            <Button x:Name="BtnTabCmds"   Content="COMANDOS" Style="{StaticResource TabBtn}" Margin="0,0,4,0"/>
                            <Button x:Name="BtnTabTools"  Content="DIAGNÓSTICO" Style="{StaticResource TabBtn}"/>
                        </StackPanel>
                        <StackPanel Orientation="Horizontal" HorizontalAlignment="Right" VerticalAlignment="Center">
                            <Border x:Name="BadgeHalo" Background="#0D2B23" BorderBrush="#10B981" BorderThickness="1" CornerRadius="10" Padding="9,2" Margin="0,0,6,0">
                                <TextBlock x:Name="TxtBadgeHalo" Text="Detectando..." Foreground="#34D399" FontSize="10.5" FontWeight="SemiBold"/>
                            </Border>
                            <Border x:Name="BadgeChimera" Background="#0F2740" BorderBrush="#38BDF8" BorderThickness="1" CornerRadius="10" Padding="9,2" Margin="0,0,6,0">
                                <TextBlock x:Name="TxtBadgeChimera" Text="Chimera: ..." Foreground="#7DD3FC" FontSize="10.5" FontWeight="SemiBold"/>
                            </Border>
                            <Border x:Name="BadgeLAA" Background="#1E293B" BorderBrush="#475569" BorderThickness="1" CornerRadius="10" Padding="8,2">
                                <TextBlock x:Name="TxtBadgeLAA" Text="LAA: ?" Foreground="#CBD5E1" FontSize="10.5" FontWeight="SemiBold"/>
                            </Border>
                        </StackPanel>
                    </Grid>
                </Border>

                <!-- CONTENIDO DE PESTAÑAS -->
                <Grid Grid.Row="2" Margin="20,14,20,8">

                    <!-- ========== TAB 1: DESPLIEGUE ========== -->
                    <StackPanel x:Name="PanelDeploy" Visibility="Visible">
                        <Border Background="#0E1A2E" BorderBrush="#1E3454" BorderThickness="1" CornerRadius="10" Padding="15,12" Margin="0,0,0,12">
                            <StackPanel>
                                <TextBlock x:Name="LblSecHalo" Text="01 // INSTALACIÓN DE HALO DETECTADA" Foreground="#38BDF8" FontSize="11" FontWeight="Bold" Margin="0,0,0,8"/>
                                <Grid>
                                    <Grid.ColumnDefinitions>
                                        <ColumnDefinition Width="*"/>
                                        <ColumnDefinition Width="Auto"/>
                                        <ColumnDefinition Width="Auto"/>
                                    </Grid.ColumnDefinitions>
                                    <TextBox x:Name="TxtHaloDir" Grid.Column="0" Style="{StaticResource ModernInput}" IsReadOnly="True" Height="32"/>
                                    <Button x:Name="BtnAutoFind"   Grid.Column="1" Content="Auto-buscar" Style="{StaticResource SecondaryBtn}" Margin="6,0,0,0" Height="32" Padding="12,0"/>
                                    <Button x:Name="BtnBrowseHalo" Grid.Column="2" Content="Cambiar carpeta..." Style="{StaticResource SecondaryBtn}" Margin="6,0,0,0" Height="32" Padding="12,0"/>
                                </Grid>
                                <TextBlock x:Name="TxtHaloDetail" Text="Analizando..." Foreground="#94A3B8" FontSize="11.5" Margin="2,7,0,0"/>
                            </StackPanel>
                        </Border>

                        <Border Background="#0E1A2E" BorderBrush="#1E3454" BorderThickness="1" CornerRadius="10" Padding="15,12" Margin="0,0,0,14">
                            <StackPanel>
                                <TextBlock x:Name="LblSecSource" Text="02 // ORIGEN DE CHIMERA (NUBE O RUTA LOCAL)" Foreground="#38BDF8" FontSize="11" FontWeight="Bold" Margin="0,0,0,8"/>
                                <RadioButton x:Name="RbCloud" Content="Nube — Descargar y actualizar desde GitHub oficial (SnowyMouse/chimera)" IsChecked="True" Margin="0,0,0,7"/>
                                <RadioButton x:Name="RbLocal" Content="Local / Offline — Instalar desde carpeta o paquete (.7z / .zip):" Margin="0,0,0,7"/>
                                <Grid Margin="20,0,0,8">
                                    <Grid.ColumnDefinitions>
                                        <ColumnDefinition Width="*"/>
                                        <ColumnDefinition Width="Auto"/>
                                        <ColumnDefinition Width="Auto"/>
                                    </Grid.ColumnDefinitions>
                                    <TextBox x:Name="TxtLocalPath" Grid.Column="0" Style="{StaticResource ModernInput}" Height="32"/>
                                    <Button x:Name="BtnPickFolder" Grid.Column="1" Content="Carpeta..." Style="{StaticResource SecondaryBtn}" Margin="6,0,0,0" Height="32" Padding="12,0"/>
                                    <Button x:Name="BtnPickFile"   Grid.Column="2" Content="Archivo .7z/.zip" Style="{StaticResource SecondaryBtn}" Margin="6,0,0,0" Height="32" Padding="12,0"/>
                                </Grid>
                                <CheckBox x:Name="ChkKeepIni" Content="Al actualizar, conservar mis ajustes previos de chimera.ini" IsChecked="True"/>
                            </StackPanel>
                        </Border>

                        <Grid>
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="1.6*"/>
                                <ColumnDefinition Width="*"/>
                                <ColumnDefinition Width="*"/>
                                <ColumnDefinition Width="0.85*"/>
                            </Grid.ColumnDefinitions>
                            <Button x:Name="BtnInstall"   Grid.Column="0" Content="INSTALAR / ACTUALIZAR CHIMERA" Style="{StaticResource PrimaryBtn}" Height="42" Padding="14,0" Margin="0,0,8,0"/>
                            <Button x:Name="BtnCheckUpd"  Grid.Column="1" Content="Buscar actualización" Style="{StaticResource SecondaryBtn}" Height="42" Padding="10,0" Margin="0,0,8,0"/>
                            <Button x:Name="BtnChangelog" Grid.Column="2" Content="Ver novedades" Style="{StaticResource SecondaryBtn}" Height="42" Padding="10,0" Margin="0,0,8,0"/>
                            <Button x:Name="BtnUninstall" Grid.Column="3" Content="Desinstalar" Style="{StaticResource DangerBtn}" Height="42" Padding="10,0"/>
                        </Grid>
                    </StackPanel>

                    <!-- ========== TAB 2: AJUSTES PRO (CHIMERA.INI) ========== -->
                    <ScrollViewer x:Name="PanelConfig" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
                        <StackPanel>
                            <Border Background="#0E1A2E" BorderBrush="#1E3454" BorderThickness="1" CornerRadius="10" Padding="14,8" Margin="0,0,0,8">
                                <StackPanel>
                                    <TextBlock x:Name="LblSecConfigFont" Text="IDIOMA Y FUENTE CALIBRADA (CHIMERA.INI)" Foreground="#38BDF8" FontSize="11" FontWeight="Bold" Margin="0,0,0,2"/>
                                    <TextBlock x:Name="TxtFontDesc" Text="Español activo: Bahnschrift SemiCondensed Bold (19/19/15/11) + chimera_language es" Foreground="#34D399" FontSize="11.5"/>
                                </StackPanel>
                            </Border>

                            <Border Background="#0E1A2E" BorderBrush="#1E3454" BorderThickness="1" CornerRadius="10" Padding="14,10" Margin="0,0,0,10">
                                <StackPanel>
                                    <TextBlock x:Name="LblSecConfigVideo" Text="VIDEO, RENDIMIENTO Y JUGABILIDAD" Foreground="#38BDF8" FontSize="11" FontWeight="Bold" Margin="0,0,0,8"/>
                                    <Grid>
                                        <Grid.ColumnDefinitions>
                                            <ColumnDefinition Width="*"/>
                                            <ColumnDefinition Width="*"/>
                                        </Grid.ColumnDefinitions>
                                        <StackPanel Grid.Column="0">
                                            <CheckBox x:Name="ChkConsole"   Content="Activar consola de desarrollador (console=1)" IsChecked="True" Margin="0,0,0,5"/>
                                            <CheckBox x:Name="ChkOptimal"   Content="Ajustes óptimos de Chimera (optimal_defaults=1)" IsChecked="True" Margin="0,0,0,5"/>
                                            <CheckBox x:Name="ChkBgPlay"    Content="Seguir ejecutando en segundo plano" IsChecked="True" Margin="0,0,0,5"/>
                                            <CheckBox x:Name="ChkSkipIntro" Content="Saltar videos de introducción al abrir Halo" IsChecked="True" Margin="0,0,0,5"/>
                                            <CheckBox x:Name="ChkAutoQuery" Content="Cargar lista de servidores automáticamente" IsChecked="True" Margin="0,0,0,5"/>
                                            <CheckBox x:Name="ChkMapCompat" Content="Lista de compatibilidad de mapas clásicos" IsChecked="True" Margin="0,0,0,5"/>
                                            <CheckBox x:Name="ChkMenuMusic" Content="Silenciar música del menú principal" IsChecked="False" Margin="0,0,0,5"/>
                                            <CheckBox x:Name="ChkMultiInst" Content="Permitir múltiples ventanas de Halo" IsChecked="False"/>
                                        </StackPanel>
                                        <StackPanel Grid.Column="1" Margin="14,0,0,0">
                                            <CheckBox x:Name="ChkVsync"      Content="Activar VSync" IsChecked="False" Margin="0,0,0,5"/>
                                            <CheckBox x:Name="ChkWindowed"   Content="Modo Ventana (windowed=1)" IsChecked="False" Margin="0,0,0,5"/>
                                            <CheckBox x:Name="ChkBorderless" Content="Pantalla completa sin bordes (borderless=1)" IsChecked="False" Margin="0,0,0,5"/>
                                            <CheckBox x:Name="ChkLua"        Content="Permitir scripts Lua embebidos en mapas" IsChecked="False" Margin="0,0,0,5"/>
                                            <CheckBox x:Name="ChkRamBuf"     Content="Cargar mapas en RAM (requiere parche LAA)" IsChecked="False" Margin="0,0,0,5"/>
                                            <CheckBox x:Name="ChkMemBench"   Content="Mostrar benchmark al cargar mapas" IsChecked="False" Margin="0,0,0,5"/>
                                            <CheckBox x:Name="ChkHotkeys"    Content="Activar teclas rápidas (F5, Alt+1..9)" IsChecked="False" Margin="0,0,0,6"/>
                                            <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
                                                <TextBlock x:Name="LblAf" Text="Filtrado Anisotrópico:" Foreground="#CBD5E1" FontSize="11.5" VerticalAlignment="Center" Margin="0,0,6,0"/>
                                                <ComboBox x:Name="CmbAf" Width="64" Height="24" Foreground="#0F172A" FontWeight="SemiBold" VerticalContentAlignment="Center" Margin="0,0,10,0">
                                                    <ComboBoxItem Content="16x" IsSelected="True"/>
                                                    <ComboBoxItem Content="8x"/>
                                                    <ComboBoxItem Content="4x"/>
                                                </ComboBox>
                                                <TextBlock x:Name="LblMapSize" Text="Buffer RAM (MiB):" Foreground="#CBD5E1" FontSize="11.5" VerticalAlignment="Center" Margin="0,0,5,0"/>
                                                <TextBox x:Name="TxtMapSize" Text="1024" Style="{StaticResource ModernInput}" Width="56" Height="24" Padding="6,2"/>
                                            </StackPanel>
                                        </StackPanel>
                                    </Grid>
                                    <StackPanel Orientation="Horizontal" Margin="0,8,0,0" VerticalAlignment="Center">
                                        <TextBlock x:Name="LblRes" Text="Resolución / Hz:" Foreground="#CBD5E1" FontSize="11.5" VerticalAlignment="Center" Margin="0,0,8,0"/>
                                        <TextBox x:Name="TxtWidth"   Text="auto" Style="{StaticResource ModernInput}" Width="66" Height="26" Padding="6,3"/>
                                        <TextBlock Text="x" Foreground="#64748B" VerticalAlignment="Center" Margin="5,0"/>
                                        <TextBox x:Name="TxtHeight"  Text="auto" Style="{StaticResource ModernInput}" Width="66" Height="26" Padding="6,3"/>
                                        <TextBlock Text="@" Foreground="#64748B" VerticalAlignment="Center" Margin="6,0"/>
                                        <TextBox x:Name="TxtRefresh" Text="0" Style="{StaticResource ModernInput}" Width="52" Height="26" Padding="6,3"/>
                                        <TextBlock Text="Hz" Foreground="#64748B" VerticalAlignment="Center" Margin="5,0,12,0"/>
                                        <Button x:Name="BtnAutoMon" Content="Detectar monitor" Style="{StaticResource SecondaryBtn}" Height="26" Padding="10,0" FontSize="11"/>
                                    </StackPanel>
                                </StackPanel>
                            </Border>

                            <Grid>
                                <Grid.ColumnDefinitions>
                                    <ColumnDefinition Width="1.5*"/>
                                    <ColumnDefinition Width="*"/>
                                    <ColumnDefinition Width="*"/>
                                </Grid.ColumnDefinitions>
                                <Button x:Name="BtnSaveIni"  Grid.Column="0" Content="Aplicar ajustes a chimera.ini" Style="{StaticResource PrimaryBtn}" Height="36" Padding="12,0" Margin="0,0,8,0"/>
                                <Button x:Name="BtnOpenIni"  Grid.Column="1" Content="Abrir chimera.ini" Style="{StaticResource SecondaryBtn}" Height="36" Padding="12,0" Margin="0,0,8,0"/>
                                <Button x:Name="BtnResetIni" Grid.Column="2" Content="Restaurar de fábrica" Style="{StaticResource DangerBtn}" Height="36" Padding="12,0"/>
                            </Grid>
                        </StackPanel>
                    </ScrollViewer>

                    <!-- ========== TAB 3: COMANDOS (CHIMERA_INIT.TXT) ========== -->
                    <ScrollViewer x:Name="PanelCmds" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
                        <StackPanel>
                            <Border Background="#0E1A2E" BorderBrush="#1E3454" BorderThickness="1" CornerRadius="10" Padding="14,10" Margin="0,0,0,8">
                                <StackPanel>
                                    <TextBlock x:Name="LblSecCmdVisual" Text="VISUAL, CÁMARA Y RENDIMIENTO (CHIMERA_INIT.TXT)" Foreground="#38BDF8" FontSize="11" FontWeight="Bold" Margin="0,0,0,8"/>
                                    <StackPanel Orientation="Horizontal" Margin="0,0,0,8" VerticalAlignment="Center">
                                        <TextBlock x:Name="LblWidescreen" Text="Widescreen Fix:" Foreground="#CBD5E1" FontSize="11.5" VerticalAlignment="Center" Margin="0,0,6,0"/>
                                        <ComboBox x:Name="CmbWidescreen" Width="175" Height="25" Foreground="#0F172A" FontWeight="SemiBold" VerticalContentAlignment="Center" Margin="0,0,14,0">
                                            <ComboBoxItem Content="0 — Off" IsSelected="True"/>
                                            <ComboBoxItem Content="1 — Fullscreen HUD"/>
                                            <ComboBoxItem Content="2 — Center 4:3 HUD"/>
                                            <ComboBoxItem Content="3 — Center 16:9 HUD"/>
                                        </ComboBox>
                                        <TextBlock x:Name="LblFov" Text="FoV (ej. auto, 70v):" Foreground="#CBD5E1" FontSize="11.5" VerticalAlignment="Center" Margin="0,0,6,0"/>
                                        <TextBox x:Name="TxtFov" Text="" Style="{StaticResource ModernInput}" Width="66" Height="25" Padding="6,2" Margin="0,0,14,0"/>
                                        <TextBlock x:Name="LblThrottle" Text="Límite FPS (0=libre):" Foreground="#CBD5E1" FontSize="11.5" VerticalAlignment="Center" Margin="0,0,6,0"/>
                                        <TextBox x:Name="TxtThrottleFps" Text="0" Style="{StaticResource ModernInput}" Width="56" Height="25" Padding="6,2"/>
                                    </StackPanel>
                                    <Grid>
                                        <Grid.ColumnDefinitions>
                                            <ColumnDefinition Width="*"/>
                                            <ColumnDefinition Width="*"/>
                                        </Grid.ColumnDefinitions>
                                        <StackPanel Grid.Column="0">
                                            <CheckBox x:Name="ChkCmdAf"          Content="Anisotrópico en objetos (chimera_af)" Margin="0,0,0,4"/>
                                            <CheckBox x:Name="ChkCmdUncapCin"    Content="Cinemáticas >30 FPS (uncap_cinematic)" Margin="0,0,0,4"/>
                                            <CheckBox x:Name="ChkCmdModelDet"    Content="Máximo detalle LOD (model_detail)" Margin="0,0,0,4"/>
                                            <CheckBox x:Name="ChkCmdLockFpFov"   Content="Bloquear FoV del arma (lock_fp_model_fov)" Margin="0,0,0,4"/>
                                            <CheckBox x:Name="ChkCmdNoZoomBlur"  Content="Quitar desenfoque de zoom (block_zoom_blur)"/>
                                        </StackPanel>
                                        <StackPanel Grid.Column="1" Margin="14,0,0,0">
                                            <CheckBox x:Name="ChkCmdNoLetterbox" Content="Quitar barras negras (block_letterbox)" Margin="0,0,0,4"/>
                                            <CheckBox x:Name="ChkCmdSplitHud"    Content="HUD pantalla dividida (split_screen_hud)" Margin="0,0,0,4"/>
                                            <CheckBox x:Name="ChkCmdShowFps"     Content="Mostrar contador FPS (show_fps)" Margin="0,0,0,4"/>
                                            <CheckBox x:Name="ChkCmdShowTimer"   Content="Mostrar temporizador (show_timer)" Margin="0,0,0,4"/>
                                            <CheckBox x:Name="ChkCmdShowCoords"  Content="Mostrar coordenadas (show_coordinates)"/>
                                        </StackPanel>
                                    </Grid>
                                </StackPanel>
                            </Border>

                            <Border Background="#0E1A2E" BorderBrush="#1E3454" BorderThickness="1" CornerRadius="10" Padding="14,10" Margin="0,0,0,10">
                                <StackPanel>
                                    <TextBlock x:Name="LblSecCmdPlay" Text="JUGABILIDAD, MOLESTIAS Y STREAMING" Foreground="#38BDF8" FontSize="11" FontWeight="Bold" Margin="0,0,0,8"/>
                                    <Grid>
                                        <Grid.ColumnDefinitions>
                                            <ColumnDefinition Width="*"/>
                                            <ColumnDefinition Width="*"/>
                                        </Grid.ColumnDefinitions>
                                        <StackPanel Grid.Column="0">
                                            <CheckBox x:Name="ChkCmdNoMouseAcc"  Content="Quitar aceleración de mouse" Margin="0,0,0,4"/>
                                            <CheckBox x:Name="ChkCmdAimAssist"   Content="Aim Assist para mando (aim_assist)" Margin="0,0,0,4"/>
                                            <CheckBox x:Name="ChkCmdNoAutoCenter" Content="Sin autocentrado en vehículos" Margin="0,0,0,4"/>
                                            <CheckBox x:Name="ChkCmdAutoUncrouch" Content="Levantarse al correr (auto_uncrouch)" Margin="0,0,0,4"/>
                                            <CheckBox x:Name="ChkCmdShrinkWeap"  Content="Encoger armas vacías (shrink_empty_weapons)" Margin="0,0,0,4"/>
                                            <CheckBox x:Name="ChkCmdSpamJoin"    Content="Reintentar servidor lleno (spam_to_join)" Margin="0,0,0,4"/>
                                            <CheckBox x:Name="ChkCmdDevmode"     Content="Devmode en multijugador (devmode)"/>
                                        </StackPanel>
                                        <StackPanel Grid.Column="1" Margin="14,0,0,0">
                                            <CheckBox x:Name="ChkCmdAllPass"     Content="Vehículos multiequipo (allow_all_passengers)" Margin="0,0,0,4"/>
                                            <CheckBox x:Name="ChkCmdNoLoadScr"   Content="Quitar pantalla de carga en servidores" Margin="0,0,0,4"/>
                                            <CheckBox x:Name="ChkCmdNoHoldF1"    Content="Ocultar aviso Mantén F1" Margin="0,0,0,4"/>
                                            <CheckBox x:Name="ChkCmdNoGtInd"     Content="Ocultar indicador de modo de juego" Margin="0,0,0,4"/>
                                            <CheckBox x:Name="ChkCmdNoGtRules"   Content="Ocultar reglas de modo de juego" Margin="0,0,0,4"/>
                                            <CheckBox x:Name="ChkCmdNoQuotes"    Content="Quitar comillas en botones" Margin="0,0,0,4"/>
                                            <CheckBox x:Name="ChkCmdStreamer"    Content="Modo Streamer (ocultar IPs en HUD y chat)"/>
                                        </StackPanel>
                                    </Grid>
                                </StackPanel>
                            </Border>

                            <Grid>
                                <Grid.ColumnDefinitions>
                                    <ColumnDefinition Width="1.2*"/>
                                    <ColumnDefinition Width="1.4*"/>
                                    <ColumnDefinition Width="*"/>
                                </Grid.ColumnDefinitions>
                                <Button x:Name="BtnPresetNoBs" Grid.Column="0" Content="Preset &quot;Sin Molestias&quot;" Style="{StaticResource SecondaryBtn}" Height="36" Padding="10,0" Margin="0,0,8,0"/>
                                <Button x:Name="BtnSaveCmds"   Grid.Column="1" Content="Guardar comandos (chimera_init.txt)" Style="{StaticResource PrimaryBtn}" Height="36" Padding="10,0" Margin="0,0,8,0"/>
                                <Button x:Name="BtnOpenInit"   Grid.Column="2" Content="Abrir chimera_init.txt" Style="{StaticResource SecondaryBtn}" Height="36" Padding="10,0"/>
                            </Grid>
                        </StackPanel>
                    </ScrollViewer>

                    <!-- ========== TAB 3: DIAGNOSTICO Y HERRAMIENTAS ========== -->
                    <StackPanel x:Name="PanelTools" Visibility="Collapsed">
                        <Border Background="#0E1A2E" BorderBrush="#1E3454" BorderThickness="1" CornerRadius="10" Padding="15,14" Margin="0,0,0,12">
                            <StackPanel>
                                <TextBlock x:Name="LblSecDiag" Text="ESCÁNER DE INTEGRIDAD Y REPARACIÓN UNSC" Foreground="#38BDF8" FontSize="11" FontWeight="Bold" Margin="0,0,0,10"/>
                                <Grid>
                                    <Grid.ColumnDefinitions>
                                        <ColumnDefinition Width="1.4*"/>
                                        <ColumnDefinition Width="*"/>
                                        <ColumnDefinition Width="*"/>
                                    </Grid.ColumnDefinitions>
                                    <Button x:Name="BtnScan"       Grid.Column="0" Content="Ejecutar escaneo y reparar errores" Style="{StaticResource PrimaryBtn}" Height="40" Padding="12,0" Margin="0,0,8,0"/>
                                    <Button x:Name="BtnBackupIni"  Grid.Column="1" Content="Respaldar chimera.ini" Style="{StaticResource SecondaryBtn}" Height="40" Padding="12,0" Margin="0,0,8,0"/>
                                    <Button x:Name="BtnExportDiag" Grid.Column="2" Content="Exportar reporte .txt" Style="{StaticResource SecondaryBtn}" Height="40" Padding="12,0"/>
                                </Grid>
                            </StackPanel>
                        </Border>

                        <Border Background="#0E1A2E" BorderBrush="#1E3454" BorderThickness="1" CornerRadius="10" Padding="15,14">
                            <StackPanel>
                                <TextBlock x:Name="LblSecQuickDirs" Text="ACCESOS RÁPIDOS DE HALO" Foreground="#38BDF8" FontSize="11" FontWeight="Bold" Margin="0,0,0,10"/>
                                <Grid>
                                    <Grid.ColumnDefinitions>
                                        <ColumnDefinition Width="*"/>
                                        <ColumnDefinition Width="*"/>
                                        <ColumnDefinition Width="*"/>
                                    </Grid.ColumnDefinitions>
                                    <Button x:Name="BtnOpenHalo" Grid.Column="0" Content="Abrir carpeta Halo" Style="{StaticResource SecondaryBtn}" Height="38" Padding="10,0" Margin="0,0,8,0"/>
                                    <Button x:Name="BtnOpenMods" Grid.Column="1" Content="Abrir mods\" Style="{StaticResource SecondaryBtn}" Height="38" Padding="10,0" Margin="0,0,8,0"/>
                                    <Button x:Name="BtnOpenMaps" Grid.Column="2" Content="Abrir maps\" Style="{StaticResource SecondaryBtn}" Height="36" Padding="10,0"/>
                                </Grid>
                            </StackPanel>
                        </Border>

                        <Border Background="#0E1A2E" BorderBrush="#1E3454" BorderThickness="1" CornerRadius="10" Padding="15,12" Margin="0,12,0,0">
                            <StackPanel>
                                <TextBlock x:Name="LblSecAdvTools" Text="UTILIDADES CHIMERA (LAA 4GB, COMPRESOR ZSTD Y DIRECTX 9)" Foreground="#38BDF8" FontSize="11" FontWeight="Bold" Margin="0,0,0,8"/>
                                <Grid>
                                    <Grid.ColumnDefinitions>
                                        <ColumnDefinition Width="*"/>
                                        <ColumnDefinition Width="*"/>
                                        <ColumnDefinition Width="*"/>
                                    </Grid.ColumnDefinitions>
                                    <Button x:Name="BtnPatchLaa"    Grid.Column="0" Content="Parchear LAA (4 GB RAM)" Style="{StaticResource PrimaryBtn}" Height="36" Padding="10,0" Margin="0,0,8,0"/>
                                    <Button x:Name="BtnCompressMap" Grid.Column="1" Content="Comprimir mapa (.map)" Style="{StaticResource SecondaryBtn}" Height="36" Padding="10,0" Margin="0,0,8,0"/>
                                    <Button x:Name="BtnDx9Help"     Grid.Column="2" Content="DirectX 9 (Fuentes)" Style="{StaticResource SecondaryBtn}" Height="36" Padding="10,0"/>
                                </Grid>
                            </StackPanel>
                        </Border>
                    </StackPanel>
                </Grid>

                <!-- PROGRESO Y CONSOLA TACTICA -->
                <Grid Grid.Row="3" Margin="20,0,20,8">
                    <Grid.RowDefinitions>
                        <RowDefinition Height="12"/>
                        <RowDefinition Height="*"/>
                    </Grid.RowDefinitions>
                    <ProgressBar x:Name="ProgBar" Grid.Row="0" Height="6" Minimum="0" Maximum="100" Value="0"
                                 Background="#112036" Foreground="#38BDF8" BorderThickness="0" VerticalAlignment="Top"/>
                    <Border Grid.Row="1" Background="#050911" BorderBrush="#1A2C47" BorderThickness="1" CornerRadius="8" Padding="6">
                        <RichTextBox x:Name="RtbLog" Background="Transparent" Foreground="#CBD5E1" BorderThickness="0"
                                     IsReadOnly="True" VerticalScrollBarVisibility="Auto" FontFamily="Consolas" FontSize="11">
                            <FlowDocument PagePadding="4"/>
                        </RichTextBox>
                    </Border>
                </Grid>

                <!-- FOOTER: CREDITOS + GUARDAR Y SALIR / INICIAR HALO -->
                <Border Grid.Row="4" Background="#08101E" BorderBrush="#182C47" BorderThickness="0,1,0,0" CornerRadius="0,0,15,15" Padding="20,0">
                    <Grid>
                        <Grid.ColumnDefinitions>
                            <ColumnDefinition Width="*"/>
                            <ColumnDefinition Width="Auto"/>
                        </Grid.ColumnDefinitions>

                        <StackPanel Grid.Column="0" Orientation="Horizontal" VerticalAlignment="Center">
                            <TextBlock x:Name="TxtCredits" Text="Chimera por SnowyMouse &amp; colaboradores  •  Interfaz creada por SanboxYT (TheSanboxx)"
                                       Foreground="#94A3B8" FontSize="10.5" VerticalAlignment="Center"/>
                            <Button x:Name="BtnGithub" Content="GitHub" Style="{StaticResource SecondaryBtn}" Height="24" Padding="8,0" Margin="8,0,0,0" FontSize="10"/>
                        </StackPanel>

                        <StackPanel Grid.Column="1" Orientation="Horizontal" VerticalAlignment="Center">
                            <Button x:Name="BtnSaveExit"   Content="Guardar y Salir" Style="{StaticResource SecondaryBtn}" Height="36" Padding="16,0" Margin="0,0,8,0"/>
                            <Button x:Name="BtnSaveLaunch" Content="Guardar, Salir e Iniciar Halo" Style="{StaticResource LaunchBtn}" Height="36" Padding="18,0"/>
                        </StackPanel>
                    </Grid>
                </Border>
            </Grid>

            <!-- ==================== PANTALLA INICIAL SELECTOR DE IDIOMA ==================== -->
            <Border x:Name="SplashOverlay" CornerRadius="15" Visibility="Visible">
                <Border.Background>
                    <LinearGradientBrush StartPoint="0,0" EndPoint="0.5,1">
                        <GradientStop Color="#FA081121" Offset="0"/>
                        <GradientStop Color="#FA040811" Offset="1"/>
                    </LinearGradientBrush>
                </Border.Background>
                <Grid>
                    <Button x:Name="BtnSplashClose" Content="✕" Style="{StaticResource WinCtrlBtn}" HorizontalAlignment="Right" VerticalAlignment="Top" Margin="0,14,16,0"/>

                    <StackPanel VerticalAlignment="Center" HorizontalAlignment="Center" Width="700">
                        <!-- Logo central Halo CE -->
                        <Canvas Width="72" Height="72" HorizontalAlignment="Center" Margin="0,0,0,12">
                            <Ellipse Width="68" Height="68" Canvas.Left="2" Canvas.Top="2" Stroke="#38BDF8" StrokeThickness="2.8"/>
                            <Ellipse Width="48" Height="48" Canvas.Left="12" Canvas.Top="12" Stroke="#2DD4BF" StrokeThickness="1.6" StrokeDashArray="6 3"/>
                            <Polygon Points="36,16 50,36 36,56 22,36" Fill="#38BDF8" Opacity="0.22" Stroke="#7DD3FC" StrokeThickness="1.4"/>
                            <Ellipse Width="10" Height="10" Canvas.Left="31" Canvas.Top="31" Fill="#38BDF8"/>
                        </Canvas>

                        <TextBlock Text="H A L O" Foreground="#F8FAFC" FontSize="38" FontWeight="Bold" FontFamily="Bahnschrift SemiCondensed" HorizontalAlignment="Center">
                            <TextBlock.Effect>
                                <DropShadowEffect Color="#38BDF8" BlurRadius="16" ShadowDepth="0" Opacity="0.7"/>
                            </TextBlock.Effect>
                        </TextBlock>
                        <TextBlock Text="COMBAT EVOLVED  •  CHIMERA DEPLOYMENT SUITE" Foreground="#38BDF8" FontSize="12.5" FontWeight="Bold" HorizontalAlignment="Center" Margin="0,0,0,14"/>

                        <TextBlock Text="Selecciona tu idioma  /  Select your language" Foreground="#E2E8F0" FontSize="16" FontWeight="SemiBold" HorizontalAlignment="Center" Margin="0,0,0,22"/>

                        <Grid>
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="*"/>
                                <ColumnDefinition Width="20"/>
                                <ColumnDefinition Width="*"/>
                            </Grid.ColumnDefinitions>

                            <Button x:Name="BtnLangEs" Grid.Column="0" Style="{StaticResource LangCardBtn}" Height="165">
                                <StackPanel HorizontalAlignment="Center">
                                    <TextBlock Text="ESPAÑOL" Foreground="#38BDF8" FontSize="22" FontWeight="Bold" HorizontalAlignment="Center"/>
                                    <TextBlock Text="La actualización de Halo que nunca llegó" Foreground="#E2E8F0" FontSize="12" FontStyle="Italic" HorizontalAlignment="Center" Margin="0,8,0,8" TextWrapping="Wrap" TextAlignment="Center"/>
                                    <Border Background="#0D2B23" BorderBrush="#10B981" BorderThickness="1" CornerRadius="6" Padding="8,3" HorizontalAlignment="Center">
                                        <TextBlock Text="Bahnschrift SemiCondensed • chimera_language es" Foreground="#34D399" FontSize="10.5" FontWeight="SemiBold"/>
                                    </Border>
                                </StackPanel>
                            </Button>

                            <Button x:Name="BtnLangEn" Grid.Column="2" Style="{StaticResource LangCardBtn}" Height="165">
                                <StackPanel HorizontalAlignment="Center">
                                    <TextBlock Text="ENGLISH" Foreground="#38BDF8" FontSize="22" FontWeight="Bold" HorizontalAlignment="Center"/>
                                    <TextBlock Text="The update to Halo PC that never was" Foreground="#E2E8F0" FontSize="12" FontStyle="Italic" HorizontalAlignment="Center" Margin="0,8,0,8" TextWrapping="Wrap" TextAlignment="Center"/>
                                    <Border Background="#0F2740" BorderBrush="#38BDF8" BorderThickness="1" CornerRadius="6" Padding="8,3" HorizontalAlignment="Center">
                                        <TextBlock Text="Official Interstate-Bold • chimera_language en" Foreground="#7DD3FC" FontSize="10.5" FontWeight="SemiBold"/>
                                    </Border>
                                </StackPanel>
                            </Button>
                        </Grid>

                        <TextBlock Text="Chimera: SnowyMouse &amp; Contributors  •  UI &amp; Suite: SanboxYT (TheSanboxx)" Foreground="#64748B" FontSize="11" HorizontalAlignment="Center" Margin="0,24,0,0"/>
                    </StackPanel>
                </Grid>
            </Border>
        </Grid>
    </Border>
</Window>
'@

try {
    $reader = New-Object System.Xml.XmlNodeReader $xaml
    $global:window = [Windows.Markup.XamlReader]::Load($reader)
} catch {
    [System.Windows.Forms.MessageBox]::Show($_.Exception.ToString(), 'Error XAML — Chimera Deployment Suite', 'OK', 'Error') | Out-Null
    exit 1
}

# Controles
$global:TitleBar        = $global:window.FindName('TitleBar')
$global:BtnMin          = $global:window.FindName('BtnMin')
$global:BtnClose        = $global:window.FindName('BtnClose')
$global:BtnSplashClose  = $global:window.FindName('BtnSplashClose')
$global:BtnSwitchLang   = $global:window.FindName('BtnSwitchLang')
$global:SplashOverlay   = $global:window.FindName('SplashOverlay')
$global:BtnLangEs       = $global:window.FindName('BtnLangEs')
$global:BtnLangEn       = $global:window.FindName('BtnLangEn')
$global:TxtMotto        = $global:window.FindName('TxtMotto')
$global:TxtCredits      = $global:window.FindName('TxtCredits')
$global:BtnGithub       = $global:window.FindName('BtnGithub')

$global:BtnTabDeploy    = $global:window.FindName('BtnTabDeploy')
$global:BtnTabConfig    = $global:window.FindName('BtnTabConfig')
$global:BtnTabCmds      = $global:window.FindName('BtnTabCmds')
$global:BtnTabTools     = $global:window.FindName('BtnTabTools')
$global:PanelDeploy     = $global:window.FindName('PanelDeploy')
$global:PanelConfig     = $global:window.FindName('PanelConfig')
$global:PanelCmds       = $global:window.FindName('PanelCmds')
$global:PanelTools      = $global:window.FindName('PanelTools')
$global:ChkMenuMusic    = $global:window.FindName('ChkMenuMusic')
$global:ChkMultiInst    = $global:window.FindName('ChkMultiInst')
$global:ChkHotkeys      = $global:window.FindName('ChkHotkeys')
$global:ChkMemBench     = $global:window.FindName('ChkMemBench')
$global:LblMapSize      = $global:window.FindName('LblMapSize')
$global:TxtMapSize      = $global:window.FindName('TxtMapSize')
$global:LblRes          = $global:window.FindName('LblRes')
$global:TxtWidth        = $global:window.FindName('TxtWidth')
$global:TxtHeight       = $global:window.FindName('TxtHeight')
$global:TxtRefresh      = $global:window.FindName('TxtRefresh')
$global:BtnAutoMon      = $global:window.FindName('BtnAutoMon')
$global:LblSecCmdVisual = $global:window.FindName('LblSecCmdVisual')
$global:LblSecCmdPlay   = $global:window.FindName('LblSecCmdPlay')
$global:LblWidescreen   = $global:window.FindName('LblWidescreen')
$global:CmbWidescreen   = $global:window.FindName('CmbWidescreen')
$global:LblFov          = $global:window.FindName('LblFov')
$global:TxtFov          = $global:window.FindName('TxtFov')
$global:LblThrottle     = $global:window.FindName('LblThrottle')
$global:TxtThrottleFps  = $global:window.FindName('TxtThrottleFps')
$global:ChkCmdAf        = $global:window.FindName('ChkCmdAf')
$global:ChkCmdUncapCin  = $global:window.FindName('ChkCmdUncapCin')
$global:ChkCmdModelDet  = $global:window.FindName('ChkCmdModelDet')
$global:ChkCmdLockFpFov = $global:window.FindName('ChkCmdLockFpFov')
$global:ChkCmdNoZoomBlur= $global:window.FindName('ChkCmdNoZoomBlur')
$global:ChkCmdNoLetterbox=$global:window.FindName('ChkCmdNoLetterbox')
$global:ChkCmdSplitHud  = $global:window.FindName('ChkCmdSplitHud')
$global:ChkCmdShowFps   = $global:window.FindName('ChkCmdShowFps')
$global:ChkCmdShowTimer = $global:window.FindName('ChkCmdShowTimer')
$global:ChkCmdShowCoords= $global:window.FindName('ChkCmdShowCoords')
$global:ChkCmdNoMouseAcc= $global:window.FindName('ChkCmdNoMouseAcc')
$global:ChkCmdAimAssist = $global:window.FindName('ChkCmdAimAssist')
$global:ChkCmdNoAutoCenter=$global:window.FindName('ChkCmdNoAutoCenter')
$global:ChkCmdAutoUncrouch=$global:window.FindName('ChkCmdAutoUncrouch')
$global:ChkCmdShrinkWeap= $global:window.FindName('ChkCmdShrinkWeap')
$global:ChkCmdSpamJoin  = $global:window.FindName('ChkCmdSpamJoin')
$global:ChkCmdDevmode   = $global:window.FindName('ChkCmdDevmode')
$global:ChkCmdAllPass   = $global:window.FindName('ChkCmdAllPass')
$global:ChkCmdNoLoadScr = $global:window.FindName('ChkCmdNoLoadScr')
$global:ChkCmdNoHoldF1  = $global:window.FindName('ChkCmdNoHoldF1')
$global:ChkCmdNoGtInd   = $global:window.FindName('ChkCmdNoGtInd')
$global:ChkCmdNoGtRules = $global:window.FindName('ChkCmdNoGtRules')
$global:ChkCmdNoQuotes  = $global:window.FindName('ChkCmdNoQuotes')
$global:ChkCmdStreamer  = $global:window.FindName('ChkCmdStreamer')
$global:BtnPresetNoBs   = $global:window.FindName('BtnPresetNoBs')
$global:BtnSaveCmds     = $global:window.FindName('BtnSaveCmds')
$global:BtnOpenInit     = $global:window.FindName('BtnOpenInit')
$global:LblSecAdvTools  = $global:window.FindName('LblSecAdvTools')
$global:BtnPatchLaa     = $global:window.FindName('BtnPatchLaa')
$global:BtnCompressMap  = $global:window.FindName('BtnCompressMap')
$global:BtnDx9Help      = $global:window.FindName('BtnDx9Help')

$global:BadgeHalo       = $global:window.FindName('BadgeHalo')
$global:TxtBadgeHalo    = $global:window.FindName('TxtBadgeHalo')
$global:BadgeChimera    = $global:window.FindName('BadgeChimera')
$global:TxtBadgeChimera = $global:window.FindName('TxtBadgeChimera')
$global:BadgeLAA        = $global:window.FindName('BadgeLAA')
$global:TxtBadgeLAA     = $global:window.FindName('TxtBadgeLAA')

$global:LblSecHalo      = $global:window.FindName('LblSecHalo')
$global:TxtHaloDir      = $global:window.FindName('TxtHaloDir')
$global:BtnBrowseHalo   = $global:window.FindName('BtnBrowseHalo')
$global:BtnAutoFind     = $global:window.FindName('BtnAutoFind')
$global:TxtHaloDetail   = $global:window.FindName('TxtHaloDetail')
$global:LblSecSource    = $global:window.FindName('LblSecSource')
$global:RbCloud         = $global:window.FindName('RbCloud')
$global:RbLocal         = $global:window.FindName('RbLocal')
$global:TxtLocalPath    = $global:window.FindName('TxtLocalPath')
$global:BtnPickFolder   = $global:window.FindName('BtnPickFolder')
$global:BtnPickFile     = $global:window.FindName('BtnPickFile')
$global:ChkKeepIni      = $global:window.FindName('ChkKeepIni')
$global:BtnInstall      = $global:window.FindName('BtnInstall')
$global:BtnCheckUpd     = $global:window.FindName('BtnCheckUpd')
$global:BtnChangelog    = $global:window.FindName('BtnChangelog')
$global:BtnUninstall    = $global:window.FindName('BtnUninstall')

$global:LblSecConfigFont  = $global:window.FindName('LblSecConfigFont')
$global:TxtFontDesc       = $global:window.FindName('TxtFontDesc')
$global:LblSecConfigVideo = $global:window.FindName('LblSecConfigVideo')
$global:ChkConsole        = $global:window.FindName('ChkConsole')
$global:ChkOptimal        = $global:window.FindName('ChkOptimal')
$global:ChkBgPlay         = $global:window.FindName('ChkBgPlay')
$global:ChkSkipIntro      = $global:window.FindName('ChkSkipIntro')
$global:ChkAutoQuery      = $global:window.FindName('ChkAutoQuery')
$global:ChkMapCompat      = $global:window.FindName('ChkMapCompat')
$global:ChkVsync          = $global:window.FindName('ChkVsync')
$global:ChkWindowed       = $global:window.FindName('ChkWindowed')
$global:ChkBorderless     = $global:window.FindName('ChkBorderless')
$global:ChkLua            = $global:window.FindName('ChkLua')
$global:ChkRamBuf         = $global:window.FindName('ChkRamBuf')
$global:LblAf             = $global:window.FindName('LblAf')
$global:CmbAf             = $global:window.FindName('CmbAf')
$global:BtnSaveIni        = $global:window.FindName('BtnSaveIni')
$global:BtnOpenIni        = $global:window.FindName('BtnOpenIni')
$global:BtnResetIni       = $global:window.FindName('BtnResetIni')

$global:LblSecDiag      = $global:window.FindName('LblSecDiag')
$global:BtnScan         = $global:window.FindName('BtnScan')
$global:BtnBackupIni    = $global:window.FindName('BtnBackupIni')
$global:BtnExportDiag   = $global:window.FindName('BtnExportDiag')
$global:LblSecQuickDirs = $global:window.FindName('LblSecQuickDirs')
$global:BtnOpenHalo     = $global:window.FindName('BtnOpenHalo')
$global:BtnOpenMods     = $global:window.FindName('BtnOpenMods')
$global:BtnOpenMaps     = $global:window.FindName('BtnOpenMaps')

$global:ProgBar         = $global:window.FindName('ProgBar')
$global:RtbLog          = $global:window.FindName('RtbLog')
$global:BtnSaveExit     = $global:window.FindName('BtnSaveExit')
$global:BtnSaveLaunch   = $global:window.FindName('BtnSaveLaunch')

$global:TitleBar.Add_MouseLeftButtonDown({ $global:window.DragMove() })
$global:SplashOverlay.Add_MouseLeftButtonDown({ try { $global:window.DragMove() } catch {} })
$global:BtnMin.Add_Click({ $global:window.WindowState = 'Minimized' })
$global:BtnClose.Add_Click({ if (-not $global:IsBusy) { $global:window.Close() } })
$global:BtnSplashClose.Add_Click({ $global:window.Close() })
$global:BtnGithub.Add_Click({ Start-Process $global:RepoUrl })

# ==============================================================================
# UTILIDADES UI / LOCALIZACION / LOG
# ==============================================================================
function global:Do-UiEvents {
    $global:window.Dispatcher.Invoke([Action]{}, [System.Windows.Threading.DispatcherPriority]::Background)
}

function global:Add-Log ([string]$Tag, [string]$Msg, [string]$HexColor) {
    $ts = (Get-Date).ToString('HH:mm:ss')
    $p = New-Object System.Windows.Documents.Paragraph
    $p.Margin = New-Object System.Windows.Thickness(0, 1, 0, 1)
    $bc = New-Object System.Windows.Media.BrushConverter

    $rTs = New-Object System.Windows.Documents.Run("[$ts] ")
    $rTs.Foreground = $bc.ConvertFromString('#64748B')
    $p.Inlines.Add($rTs)

    $rTag = New-Object System.Windows.Documents.Run("[$Tag] ")
    $rTag.Foreground = $bc.ConvertFromString($HexColor)
    $rTag.FontWeight = 'Bold'
    $p.Inlines.Add($rTag)

    $rMsg = New-Object System.Windows.Documents.Run($Msg)
    $rMsg.Foreground = $bc.ConvertFromString('#E2E8F0')
    $p.Inlines.Add($rMsg)

    $global:RtbLog.Document.Blocks.Add($p)
    $global:RtbLog.ScrollToEnd()
    Do-UiEvents
}

function global:Log-Info ($m) { Add-Log 'INFO'  $m '#38BDF8' }
function global:Log-Ok   ($m) { Add-Log 'OK'    $m '#34D399' }
function global:Log-Warn ($m) { Add-Log 'AVISO' $m '#FBBF24' }
function global:Log-Err  ($m) { Add-Log 'ERROR' $m '#F87171' }

function global:Set-Progress ([int]$Val) {
    $global:ProgBar.Value = [Math]::Max(0, [Math]::Min(100, $Val))
    Do-UiEvents
}

function global:Set-Busy ([bool]$Busy) {
    $global:IsBusy = $Busy
    $en = -not $Busy
    foreach ($b in @($global:BtnInstall, $global:BtnCheckUpd, $global:BtnChangelog, $global:BtnUninstall, $global:BtnBrowseHalo, $global:BtnSaveIni, $global:BtnResetIni, $global:BtnScan, $global:BtnSaveExit, $global:BtnSaveLaunch)) {
        $b.IsEnabled = $en
    }
    Do-UiEvents
}

function global:Set-Badge ($BorderCtrl, $TextCtrl, [string]$Text, [string]$BgHex, [string]$BorderHex, [string]$FgHex) {
    $bc = New-Object System.Windows.Media.BrushConverter
    $BorderCtrl.Background  = $bc.ConvertFromString($BgHex)
    $BorderCtrl.BorderBrush = $bc.ConvertFromString($BorderHex)
    $TextCtrl.Foreground    = $bc.ConvertFromString($FgHex)
    $TextCtrl.Text          = $Text
}

function global:Select-Tab ([string]$TabName) {
    $global:PanelDeploy.Visibility = if ($TabName -eq 'Deploy') { 'Visible' } else { 'Collapsed' }
    $global:PanelConfig.Visibility = if ($TabName -eq 'Config') { 'Visible' } else { 'Collapsed' }
    $global:PanelCmds.Visibility   = if ($TabName -eq 'Cmds')   { 'Visible' } else { 'Collapsed' }
    $global:PanelTools.Visibility  = if ($TabName -eq 'Tools')  { 'Visible' } else { 'Collapsed' }

    $bc = New-Object System.Windows.Media.BrushConverter
    $global:BtnTabDeploy.Foreground = $bc.ConvertFromString($(if ($TabName -eq 'Deploy') { '#38BDF8' } else { '#94A3B8' }))
    $global:BtnTabConfig.Foreground = $bc.ConvertFromString($(if ($TabName -eq 'Config') { '#38BDF8' } else { '#94A3B8' }))
    $global:BtnTabCmds.Foreground   = $bc.ConvertFromString($(if ($TabName -eq 'Cmds')   { '#38BDF8' } else { '#94A3B8' }))
    $global:BtnTabTools.Foreground  = $bc.ConvertFromString($(if ($TabName -eq 'Tools')  { '#38BDF8' } else { '#94A3B8' }))
}

function global:Apply-Tooltips ([string]$LangCode) {
    $map = $global:Tips[$LangCode]
    foreach ($ctrlName in $map.Keys) {
        $ctrl = Get-Variable -Name $ctrlName -Scope Global -ValueOnly -ErrorAction SilentlyContinue
        if ($null -ne $ctrl) {
            $ctrl.ToolTip = $map[$ctrlName]
            [System.Windows.Controls.ToolTipService]::SetInitialShowDelay($ctrl, 250)
            [System.Windows.Controls.ToolTipService]::SetShowDuration($ctrl, 15000)
        }
    }
}

function global:Apply-UiLanguage ([string]$LangCode) {
    $global:Lang = $LangCode
    $global:TxtMotto.Text         = $global:Strings[$global:Lang]['Motto']
    $global:TxtCredits.Text       = $global:Strings[$global:Lang]['Credits']
    $global:BtnTabDeploy.Content  = $global:Strings[$global:Lang]['TabDeploy']
    $global:BtnTabConfig.Content  = $global:Strings[$global:Lang]['TabConfig']
    $global:BtnTabCmds.Content    = $global:Strings[$global:Lang]['TabCmds']
    $global:BtnTabTools.Content   = $global:Strings[$global:Lang]['TabTools']
    $global:ChkMenuMusic.Content  = $global:Strings[$global:Lang]['ChkMenuMusic']
    $global:ChkMultiInst.Content  = $global:Strings[$global:Lang]['ChkMultiInst']
    $global:ChkHotkeys.Content    = $global:Strings[$global:Lang]['ChkHotkeys']
    $global:ChkMemBench.Content   = $global:Strings[$global:Lang]['ChkMemBench']
    $global:LblRes.Text           = $global:Strings[$global:Lang]['LblRes']
    $global:LblMapSize.Text       = $global:Strings[$global:Lang]['LblMapSize']
    $global:BtnAutoMon.Content    = $global:Strings[$global:Lang]['BtnAutoMon']
    $global:LblSecCmdVisual.Text  = $global:Strings[$global:Lang]['SecCmdVisual']
    $global:LblSecCmdPlay.Text    = $global:Strings[$global:Lang]['SecCmdPlay']
    $global:LblWidescreen.Text    = $global:Strings[$global:Lang]['LblWidescreen']
    $global:LblFov.Text           = $global:Strings[$global:Lang]['LblFov']
    $global:LblThrottle.Text      = $global:Strings[$global:Lang]['LblThrottle']
    $global:BtnPresetNoBs.Content = $global:Strings[$global:Lang]['BtnPresetNoBs']
    $global:BtnSaveCmds.Content   = $global:Strings[$global:Lang]['BtnSaveCmds']
    $global:BtnOpenInit.Content   = $global:Strings[$global:Lang]['BtnOpenInit']
    $global:LblSecAdvTools.Text   = $global:Strings[$global:Lang]['SecAdvTools']
    $global:BtnPatchLaa.Content   = $global:Strings[$global:Lang]['BtnPatchLaa']
    $global:BtnCompressMap.Content= $global:Strings[$global:Lang]['BtnCompressMap']
    $global:BtnDx9Help.Content    = $global:Strings[$global:Lang]['BtnDx9Help']
    $global:BtnAutoFind.Content       = $global:Strings[$global:Lang]['BtnAutoFind']
    $global:ChkCmdAf.Content          = $global:Strings[$global:Lang]['ChkCmdAf']
    $global:ChkCmdUncapCin.Content    = $global:Strings[$global:Lang]['ChkCmdUncapCin']
    $global:ChkCmdModelDet.Content    = $global:Strings[$global:Lang]['ChkCmdModelDet']
    $global:ChkCmdLockFpFov.Content   = $global:Strings[$global:Lang]['ChkCmdLockFpFov']
    $global:ChkCmdNoZoomBlur.Content  = $global:Strings[$global:Lang]['ChkCmdNoZoomBlur']
    $global:ChkCmdNoLetterbox.Content = $global:Strings[$global:Lang]['ChkCmdNoLetterbox']
    $global:ChkCmdSplitHud.Content    = $global:Strings[$global:Lang]['ChkCmdSplitHud']
    $global:ChkCmdShowFps.Content     = $global:Strings[$global:Lang]['ChkCmdShowFps']
    $global:ChkCmdShowTimer.Content   = $global:Strings[$global:Lang]['ChkCmdShowTimer']
    $global:ChkCmdShowCoords.Content  = $global:Strings[$global:Lang]['ChkCmdShowCoords']
    $global:ChkCmdNoMouseAcc.Content  = $global:Strings[$global:Lang]['ChkCmdNoMouseAcc']
    $global:ChkCmdAimAssist.Content   = $global:Strings[$global:Lang]['ChkCmdAimAssist']
    $global:ChkCmdNoAutoCenter.Content= $global:Strings[$global:Lang]['ChkCmdNoAutoCenter']
    $global:ChkCmdAutoUncrouch.Content= $global:Strings[$global:Lang]['ChkCmdAutoUncrouch']
    $global:ChkCmdShrinkWeap.Content  = $global:Strings[$global:Lang]['ChkCmdShrinkWeap']
    $global:ChkCmdSpamJoin.Content    = $global:Strings[$global:Lang]['ChkCmdSpamJoin']
    $global:ChkCmdDevmode.Content     = $global:Strings[$global:Lang]['ChkCmdDevmode']
    $global:ChkCmdAllPass.Content     = $global:Strings[$global:Lang]['ChkCmdAllPass']
    $global:ChkCmdNoLoadScr.Content   = $global:Strings[$global:Lang]['ChkCmdNoLoadScr']
    $global:ChkCmdNoHoldF1.Content    = $global:Strings[$global:Lang]['ChkCmdNoHoldF1']
    $global:ChkCmdNoGtInd.Content     = $global:Strings[$global:Lang]['ChkCmdNoGtInd']
    $global:ChkCmdNoGtRules.Content   = $global:Strings[$global:Lang]['ChkCmdNoGtRules']
    $global:ChkCmdNoQuotes.Content    = $global:Strings[$global:Lang]['ChkCmdNoQuotes']
    $global:ChkCmdStreamer.Content    = $global:Strings[$global:Lang]['ChkCmdStreamer']
    $global:LblSecHalo.Text       = $global:Strings[$global:Lang]['SecHalo']
    $global:BtnBrowseHalo.Content = $global:Strings[$global:Lang]['BtnChangeDir']
    $global:LblSecSource.Text     = $global:Strings[$global:Lang]['SecSource']
    $global:RbCloud.Content       = $global:Strings[$global:Lang]['RbCloud']
    $global:RbLocal.Content       = $global:Strings[$global:Lang]['RbLocal']
    $global:BtnPickFolder.Content = $global:Strings[$global:Lang]['BtnFolder']
    $global:BtnPickFile.Content   = $global:Strings[$global:Lang]['BtnArchive']
    $global:BtnInstall.Content    = $global:Strings[$global:Lang]['BtnInstall']
    $global:BtnCheckUpd.Content   = $global:Strings[$global:Lang]['BtnCheckUpd']
    $global:BtnChangelog.Content  = $global:Strings[$global:Lang]['BtnChangelog']
    $global:BtnUninstall.Content  = $global:Strings[$global:Lang]['BtnUninstall']
    $global:LblSecConfigFont.Text = $global:Strings[$global:Lang]['SecConfigFont']
    $global:TxtFontDesc.Text      = $global:Strings[$global:Lang]['LblFontDesc']
    $global:LblSecConfigVideo.Text= $global:Strings[$global:Lang]['SecConfigVideo']
    $global:ChkConsole.Content    = $global:Strings[$global:Lang]['ChkConsole']
    $global:ChkOptimal.Content    = $global:Strings[$global:Lang]['ChkOptimal']
    $global:ChkBgPlay.Content     = $global:Strings[$global:Lang]['ChkBgPlay']
    $global:ChkSkipIntro.Content  = $global:Strings[$global:Lang]['ChkSkipIntro']
    $global:ChkAutoQuery.Content  = $global:Strings[$global:Lang]['ChkAutoQuery']
    $global:ChkMapCompat.Content  = $global:Strings[$global:Lang]['ChkMapCompat']
    $global:ChkVsync.Content      = $global:Strings[$global:Lang]['ChkVsync']
    $global:ChkWindowed.Content   = $global:Strings[$global:Lang]['ChkWindowed']
    $global:ChkBorderless.Content = $global:Strings[$global:Lang]['ChkBorderless']
    $global:ChkLua.Content        = $global:Strings[$global:Lang]['ChkLua']
    $global:ChkRamBuf.Content     = $global:Strings[$global:Lang]['ChkRamBuf']
    $global:ChkKeepIni.Content    = $global:Strings[$global:Lang]['ChkKeepIni']
    $global:LblAf.Text            = $global:Strings[$global:Lang]['LblAf']
    $global:BtnSaveIni.Content    = $global:Strings[$global:Lang]['BtnSaveIni']
    $global:BtnOpenIni.Content    = $global:Strings[$global:Lang]['BtnOpenIni']
    $global:BtnResetIni.Content   = $global:Strings[$global:Lang]['BtnResetIni']
    $global:LblSecDiag.Text       = $global:Strings[$global:Lang]['SecDiag']
    $global:BtnScan.Content       = $global:Strings[$global:Lang]['BtnScan']
    $global:BtnBackupIni.Content  = $global:Strings[$global:Lang]['BtnBackupIni']
    $global:BtnExportDiag.Content = $global:Strings[$global:Lang]['BtnExportDiag']
    $global:LblSecQuickDirs.Text  = $global:Strings[$global:Lang]['SecQuickDirs']
    $global:BtnOpenHalo.Content   = $global:Strings[$global:Lang]['BtnOpenHalo']
    $global:BtnOpenMods.Content   = $global:Strings[$global:Lang]['BtnOpenMods']
    $global:BtnOpenMaps.Content   = $global:Strings[$global:Lang]['BtnOpenMaps']
    $global:BtnSaveExit.Content   = $global:Strings[$global:Lang]['BtnSaveExit']
    $global:BtnSaveLaunch.Content = $global:Strings[$global:Lang]['BtnSaveLaunch']
    $global:BtnSwitchLang.Content = if ($LangCode -eq 'es') { 'ES ⇄ EN' } else { 'EN ⇄ ES' }
    Apply-Tooltips $LangCode
    Refresh-Status
}

# ==============================================================================
# DETECCION HALO, LAA PE-HEADER, INI ENGINE, RED Y EXTRACCION
# ==============================================================================
function global:Get-StateFilePath { return (Join-Path $global:HaloDir '.chimera_updater.json') }

function global:Test-IsLargeAddressAware ([string]$ExePath) {
    try {
        $fs = [System.IO.File]::OpenRead($ExePath)
        $br = New-Object System.IO.BinaryReader($fs)
        $fs.Seek(0x3C, [System.IO.SeekOrigin]::Begin) | Out-Null
        $peOffset = $br.ReadInt32()
        $fs.Seek($peOffset + 22, [System.IO.SeekOrigin]::Begin) | Out-Null
        $chars = $br.ReadUInt16()
        $br.Close(); $fs.Close()
        return (($chars -band 0x0020) -ne 0)
    } catch { return $false }
}

function global:Test-IsChimeraDll ($DllPath) {
    if (-not (Test-Path -LiteralPath $DllPath)) { return $false }
    try {
        $vi = [System.Diagnostics.FileVersionInfo]::GetVersionInfo($DllPath)
        if ("$($vi.ProductName) $($vi.FileDescription) $($vi.Comments)" -match 'Chimera') { return $true }
        if ((Get-Item -LiteralPath $DllPath).Length -gt 600KB) { return $true }
    } catch { }
    return $false
}

function global:Detect-Halo ($Dir) {
    $haloExe   = Join-Path $Dir 'halo.exe'
    $haloceExe = Join-Path $Dir 'haloce.exe'
    $editions  = @()

    if (Test-Path -LiteralPath $haloceExe) {
        $vi = [System.Diagnostics.FileVersionInfo]::GetVersionInfo($haloceExe)
        $ver = if ($vi.FileVersion) { $vi.FileVersion.Trim() } else { '?' }
        $editions += [PSCustomObject]@{ Name='Halo: Custom Edition'; Type='CE'; ExePath=$haloceExe; Version=$ver; Is110=($ver -match '1\.0?0\.10'); IsTrial=$false; LAA=(Test-IsLargeAddressAware $haloceExe) }
    }
    if (Test-Path -LiteralPath $haloExe) {
        $vi = [System.Diagnostics.FileVersionInfo]::GetVersionInfo($haloExe)
        $ver = if ($vi.FileVersion) { $vi.FileVersion.Trim() } else { '?' }
        $mapsDir = Join-Path $Dir 'maps'
        $isTrial = ("$($vi.FileDescription) $($vi.ProductName)" -match 'Trial') -or (
            (Test-Path -LiteralPath (Join-Path $mapsDir 'b30.map')) -and
            (Test-Path -LiteralPath (Join-Path $mapsDir 'bloodgulch.map')) -and
            -not (Test-Path -LiteralPath (Join-Path $mapsDir 'a10.map')) -and
            -not (Test-Path -LiteralPath $haloceExe)
        )
        $editions += [PSCustomObject]@{
            Name=$(if ($isTrial) { 'Halo: Combat Evolved (Trial)' } else { 'Halo: Combat Evolved (PC / Retail)' })
            Type=$(if ($isTrial) { 'TRIAL' } else { 'PC' })
            ExePath=$haloExe; Version=$ver; Is110=($ver -match '1\.0?0\.10'); IsTrial=$isTrial; LAA=(Test-IsLargeAddressAware $haloExe)
        }
    }
    return $editions
}

function global:Get-LocalChimeraState ($Dir) {
    $state = [PSCustomObject]@{ Installed=$false; Version=$null; MissingFiles=@() }
    $sf = Join-Path $Dir '.chimera_updater.json'
    $stringsDll = Join-Path $Dir 'strings.dll'
    $chimeraIni = Join-Path $Dir 'chimera.ini'
    $fontsDir   = Join-Path $Dir 'fonts'

    if (Test-Path -LiteralPath $sf) {
        try {
            $json = Get-Content -LiteralPath $sf -Raw -Encoding UTF8 | ConvertFrom-Json
            $state.Version   = $json.version
            $state.Installed = $true
        } catch { }
    }
    if (-not $state.Installed -and (Test-IsChimeraDll $stringsDll)) {
        $state.Installed = $true
        try { $vi = [System.Diagnostics.FileVersionInfo]::GetVersionInfo($stringsDll); if ($vi.ProductVersion) { $state.Version = $vi.ProductVersion.Trim() } } catch { }
    }
    if ($state.Installed) {
        if (-not (Test-Path -LiteralPath $stringsDll) -or -not (Test-IsChimeraDll $stringsDll)) { $state.MissingFiles += 'strings.dll' }
        if (-not (Test-Path -LiteralPath $chimeraIni)) { $state.MissingFiles += 'chimera.ini' }
        if (-not (Test-Path -LiteralPath $fontsDir) -or ((Get-ChildItem -LiteralPath $fontsDir -File -ErrorAction SilentlyContinue).Count -eq 0)) { $state.MissingFiles += 'fonts\' }
    }
    return $state
}

function global:Set-IniKeyInSection ([string]$Content, [string]$Section, [string]$Key, [string]$Value) {
    $secPattern = "(?ms)(^\[" + [Regex]::Escape($Section) + "\].*?)(?=^\[|\z)"
    return [Regex]::Replace($Content, $secPattern, {
        param($m)
        $block = $m.Value
        $keyPat = "(?m)^;?" + [Regex]::Escape($Key) + "\s*=.*$"
        if ([Regex]::IsMatch($block, $keyPat)) {
            return [Regex]::Replace($block, $keyPat, "$Key=$Value", 1)
        } else {
            return ($block.TrimEnd() + "`r`n$Key=$Value`r`n")
        }
    }, 1)
}

function global:Get-IniKeyInSection ([string]$Content, [string]$Section, [string]$Key, [string]$DefaultVal) {
    $secPattern = "(?ms)(^\[" + [Regex]::Escape($Section) + "\].*?)(?=^\[|\z)"
    $m = [Regex]::Match($Content, $secPattern)
    if ($m.Success) {
        $km = [Regex]::Match($m.Value, "(?m)^" + [Regex]::Escape($Key) + "\s*=\s*(.+)$")
        if ($km.Success) { return $km.Groups[1].Value.Trim() }
    }
    return $DefaultVal
}

function global:Load-IniToUi {
    $iniPath = Join-Path $global:HaloDir 'chimera.ini'
    if (-not (Test-Path -LiteralPath $iniPath)) { return }
    try {
        $c = [System.IO.File]::ReadAllText($iniPath, [System.Text.Encoding]::UTF8)
        $global:ChkConsole.IsChecked    = (Get-IniKeyInSection $c 'halo' 'console' '1') -eq '1'
        $global:ChkOptimal.IsChecked    = (Get-IniKeyInSection $c 'halo' 'optimal_defaults' '1') -eq '1'
        $global:ChkBgPlay.IsChecked     = (Get-IniKeyInSection $c 'halo' 'background_playback' '1') -eq '1'
        $global:ChkSkipIntro.IsChecked  = (Get-IniKeyInSection $c 'halo' 'intro_videos' '0') -ne '1'
        $global:ChkAutoQuery.IsChecked  = (Get-IniKeyInSection $c 'server_list' 'auto_query' '1') -eq '1'
        $global:ChkMapCompat.IsChecked  = (Get-IniKeyInSection $c 'maps' 'map_compatibility_list' '1') -eq '1'
        $global:ChkVsync.IsChecked      = (Get-IniKeyInSection $c 'video_mode' 'vsync' '0') -eq '1'
        $global:ChkWindowed.IsChecked   = (Get-IniKeyInSection $c 'video_mode' 'windowed' '0') -eq '1'
        $global:ChkBorderless.IsChecked = (Get-IniKeyInSection $c 'video_mode' 'borderless' '0') -eq '1'
        $global:ChkLua.IsChecked        = (Get-IniKeyInSection $c 'memory' 'load_embedded_lua' '0') -eq '1'
        $global:ChkRamBuf.IsChecked     = (Get-IniKeyInSection $c 'memory' 'enable_map_memory_buffer' '0') -eq '1'
        $af = Get-IniKeyInSection $c 'video_mode' 'af_level' '16'
        $global:CmbAf.SelectedIndex = if ($af -eq '8') { 1 } elseif ($af -eq '4') { 2 } else { 0 }
        $global:ChkMenuMusic.IsChecked = (Get-IniKeyInSection $c 'halo' 'main_menu_music' '1') -eq '0'
        $global:ChkMultiInst.IsChecked = (Get-IniKeyInSection $c 'halo' 'multiple_instances' '0') -eq '1'
        $global:ChkHotkeys.IsChecked   = (Get-IniKeyInSection $c 'hotkey' 'enabled' '0') -eq '1'
        $global:ChkMemBench.IsChecked  = (Get-IniKeyInSection $c 'memory' 'benchmark' '0') -eq '1'
        $global:TxtMapSize.Text        = Get-IniKeyInSection $c 'memory' 'map_size' '1024'
        $global:TxtWidth.Text          = Get-IniKeyInSection $c 'video_mode' 'width' 'auto'
        $global:TxtHeight.Text         = Get-IniKeyInSection $c 'video_mode' 'height' 'auto'
        $global:TxtRefresh.Text        = Get-IniKeyInSection $c 'video_mode' 'refresh_rate' '0'
    } catch { }
    Load-CommandsFromInit
}

function global:Load-CommandsFromInit {
    $initPath = Join-Path $global:HaloDir 'chimera_init.txt'
    if (-not (Test-Path -LiteralPath $initPath)) { return }
    try {
        $lines = Get-Content -LiteralPath $initPath -ErrorAction SilentlyContinue
        $map = @{}
        foreach ($ln in $lines) {
            $t = $ln.Trim()
            if (-not $t -or $t.StartsWith('//') -or $t.StartsWith(';')) { continue }
            $parts = $t -split '\s+', 2
            if ($parts.Count -ge 2) { $map[$parts[0].ToLower()] = $parts[1].Trim() }
        }
        $ws = if ($map.ContainsKey('chimera_widescreen_fix')) { $map['chimera_widescreen_fix'] } else { '0' }
        $global:CmbWidescreen.SelectedIndex = switch ($ws) { '1' { 1 } '2' { 2 } '3' { 3 } default { 0 } }
        $global:TxtFov.Text = if ($map.ContainsKey('chimera_fov')) { $map['chimera_fov'] } else { '' }
        $global:TxtThrottleFps.Text = if ($map.ContainsKey('chimera_throttle_fps')) { $map['chimera_throttle_fps'] } else { '0' }

        $global:ChkCmdAf.IsChecked          = ($map['chimera_af'] -in @('1','true'))
        $global:ChkCmdUncapCin.IsChecked    = ($map['chimera_uncap_cinematic'] -in @('1','true'))
        $global:ChkCmdModelDet.IsChecked    = ($map['chimera_model_detail'] -in @('1','true'))
        $global:ChkCmdLockFpFov.IsChecked   = ($map['chimera_lock_fp_model_fov'] -in @('1','true'))
        $global:ChkCmdNoZoomBlur.IsChecked  = ($map['chimera_block_zoom_blur'] -in @('1','true'))
        $global:ChkCmdNoLetterbox.IsChecked = ($map['chimera_block_letterbox'] -in @('1','true'))
        $global:ChkCmdSplitHud.IsChecked    = ($map['chimera_split_screen_hud'] -in @('1','true'))
        $global:ChkCmdShowFps.IsChecked     = ($map['chimera_show_fps'] -in @('1','true'))
        $global:ChkCmdShowTimer.IsChecked   = ($map['chimera_show_timer'] -in @('1','true'))
        $global:ChkCmdShowCoords.IsChecked  = ($map['chimera_show_coordinates'] -in @('1','true'))
        $global:ChkCmdNoMouseAcc.IsChecked  = ($map['chimera_block_mouse_acceleration'] -in @('1','true'))
        $global:ChkCmdAimAssist.IsChecked   = ($map['chimera_aim_assist'] -in @('1','true'))
        $global:ChkCmdNoAutoCenter.IsChecked= ($map['chimera_block_auto_center'] -in @('1','true'))
        $global:ChkCmdAutoUncrouch.IsChecked= ($map['chimera_auto_uncrouch'] -in @('1','true'))
        $global:ChkCmdShrinkWeap.IsChecked  = ($map['chimera_shrink_empty_weapons'] -in @('1','true'))
        $global:ChkCmdSpamJoin.IsChecked    = ($map['chimera_spam_to_join'] -in @('1','true'))
        $global:ChkCmdDevmode.IsChecked     = ($map['chimera_devmode'] -in @('1','true'))
        $global:ChkCmdAllPass.IsChecked     = ($map['chimera_allow_all_passengers'] -in @('1','true'))
        $global:ChkCmdNoLoadScr.IsChecked   = ($map['chimera_block_loading_screen'] -in @('1','true'))
        $global:ChkCmdNoHoldF1.IsChecked    = ($map['chimera_block_hold_f1'] -in @('1','true'))
        $global:ChkCmdNoGtInd.IsChecked     = ($map['chimera_block_gametype_indicator'] -in @('1','true'))
        $global:ChkCmdNoGtRules.IsChecked   = ($map['chimera_block_gametype_rules'] -in @('1','true'))
        $global:ChkCmdNoQuotes.IsChecked    = ($map['chimera_block_button_quotes'] -in @('1','true'))
        $global:ChkCmdStreamer.IsChecked    = ($map['chimera_block_server_ip'] -in @('1','true'))
    } catch { }
}

function global:Save-CommandsToInit {
    $initPath = Join-Path $global:HaloDir 'chimera_init.txt'
    $out = New-Object System.Collections.Generic.List[string]
    $out.Add('// Chimera Deployment Suite v5.1 — Auto-generated commands')
    $out.Add("chimera_language $($global:Lang)")
    if ($global:CmbWidescreen.SelectedIndex -gt 0) { $out.Add("chimera_widescreen_fix $($global:CmbWidescreen.SelectedIndex)") }
    $fovVal = $global:TxtFov.Text.Trim()
    if ($fovVal) { $out.Add("chimera_fov $fovVal") }
    $fpsVal = $global:TxtThrottleFps.Text.Trim()
    if ($fpsVal -and $fpsVal -ne '0' -and ($fpsVal -match '^\d+$')) { $out.Add("chimera_throttle_fps $fpsVal") }
    if ($global:ChkCmdAf.IsChecked)          { $out.Add('chimera_af 1') }
    if ($global:ChkCmdUncapCin.IsChecked)    { $out.Add('chimera_uncap_cinematic 1') }
    if ($global:ChkCmdModelDet.IsChecked)    { $out.Add('chimera_model_detail 1') }
    if ($global:ChkCmdLockFpFov.IsChecked)   { $out.Add('chimera_lock_fp_model_fov 1') }
    if ($global:ChkCmdNoZoomBlur.IsChecked)  { $out.Add('chimera_block_zoom_blur 1') }
    if ($global:ChkCmdNoLetterbox.IsChecked) { $out.Add('chimera_block_letterbox 1') }
    if ($global:ChkCmdSplitHud.IsChecked)    { $out.Add('chimera_split_screen_hud 1') }
    if ($global:ChkCmdShowFps.IsChecked)     { $out.Add('chimera_show_fps 1') }
    if ($global:ChkCmdShowTimer.IsChecked)   { $out.Add('chimera_show_timer 1') }
    if ($global:ChkCmdShowCoords.IsChecked)  { $out.Add('chimera_show_coordinates 1') }
    if ($global:ChkCmdNoMouseAcc.IsChecked)  { $out.Add('chimera_block_mouse_acceleration 1') }
    if ($global:ChkCmdAimAssist.IsChecked)   { $out.Add('chimera_aim_assist 1') }
    if ($global:ChkCmdNoAutoCenter.IsChecked){ $out.Add('chimera_block_auto_center 1') }
    if ($global:ChkCmdAutoUncrouch.IsChecked){ $out.Add('chimera_auto_uncrouch 1') }
    if ($global:ChkCmdShrinkWeap.IsChecked)  { $out.Add('chimera_shrink_empty_weapons 1') }
    if ($global:ChkCmdSpamJoin.IsChecked)    { $out.Add('chimera_spam_to_join 1') }
    if ($global:ChkCmdDevmode.IsChecked)     { $out.Add('chimera_devmode 1') }
    if ($global:ChkCmdAllPass.IsChecked)     { $out.Add('chimera_allow_all_passengers 1') }
    if ($global:ChkCmdNoLoadScr.IsChecked)   { $out.Add('chimera_block_loading_screen 1') }
    if ($global:ChkCmdNoHoldF1.IsChecked)    { $out.Add('chimera_block_hold_f1 1') }
    if ($global:ChkCmdNoGtInd.IsChecked)     { $out.Add('chimera_block_gametype_indicator 1') }
    if ($global:ChkCmdNoGtRules.IsChecked)   { $out.Add('chimera_block_gametype_rules 1') }
    if ($global:ChkCmdNoQuotes.IsChecked)    { $out.Add('chimera_block_button_quotes 1') }
    if ($global:ChkCmdStreamer.IsChecked)    { $out.Add('chimera_block_server_ip 1'); $out.Add('chimera_chat_block_ips 1') }
    [System.IO.File]::WriteAllLines($initPath, $out, $global:Utf8NoBom)
}

function global:Save-UiSettingsToIni {
    $iniPath = Join-Path $global:HaloDir 'chimera.ini'
    if (-not (Test-Path -LiteralPath $iniPath)) { return $false }

    $c = [System.IO.File]::ReadAllText($iniPath, [System.Text.Encoding]::UTF8)

    # 1. chimera_init.txt + exec
    Save-CommandsToInit
    $c = Set-IniKeyInSection $c 'halo' 'exec' 'chimera_init.txt'

    # 2. Fuente exacta segun idioma (SOLO Bahnschrift SemiCondensed para ES, Interstate-Bold oficial para EN)
    $c = Set-IniKeyInSection $c 'font_override' 'enabled' '1'
    if ($global:Lang -eq 'es') {
        $c = Set-IniKeyInSection $c 'font_override' 'system_font_family'   'Bahnschrift SemiCondensed'
        $c = Set-IniKeyInSection $c 'font_override' 'system_font_weight'   '700'
        $c = Set-IniKeyInSection $c 'font_override' 'system_font_size'     '19'
        $c = Set-IniKeyInSection $c 'font_override' 'system_font_y_offset' '1'
        $c = Set-IniKeyInSection $c 'font_override' 'large_font_family'    'Bahnschrift SemiCondensed'
        $c = Set-IniKeyInSection $c 'font_override' 'large_font_weight'    '700'
        $c = Set-IniKeyInSection $c 'font_override' 'large_font_size'      '19'
        $c = Set-IniKeyInSection $c 'font_override' 'large_font_offset_y'  '1'
        $c = Set-IniKeyInSection $c 'font_override' 'small_font_family'    'Bahnschrift SemiCondensed'
        $c = Set-IniKeyInSection $c 'font_override' 'small_font_weight'    '700'
        $c = Set-IniKeyInSection $c 'font_override' 'small_font_size'      '15'
        $c = Set-IniKeyInSection $c 'font_override' 'small_font_offset_y'  '3'
        $c = Set-IniKeyInSection $c 'font_override' 'smaller_font_family'  'Bahnschrift SemiCondensed'
        $c = Set-IniKeyInSection $c 'font_override' 'smaller_font_weight'  '700'
        $c = Set-IniKeyInSection $c 'font_override' 'smaller_font_size'    '11'
    } else {
        $c = Set-IniKeyInSection $c 'font_override' 'system_font_family'   'Interstate-Bold'
        $c = Set-IniKeyInSection $c 'font_override' 'system_font_weight'   '400'
        $c = Set-IniKeyInSection $c 'font_override' 'system_font_size'     '20'
        $c = Set-IniKeyInSection $c 'font_override' 'system_font_y_offset' '1'
        $c = Set-IniKeyInSection $c 'font_override' 'large_font_family'    'Interstate-Bold'
        $c = Set-IniKeyInSection $c 'font_override' 'large_font_weight'    '400'
        $c = Set-IniKeyInSection $c 'font_override' 'large_font_size'      '20'
        $c = Set-IniKeyInSection $c 'font_override' 'large_font_offset_y'  '1'
        $c = Set-IniKeyInSection $c 'font_override' 'small_font_family'    'Interstate-Bold'
        $c = Set-IniKeyInSection $c 'font_override' 'small_font_weight'    '400'
        $c = Set-IniKeyInSection $c 'font_override' 'small_font_size'      '15'
        $c = Set-IniKeyInSection $c 'font_override' 'small_font_offset_y'  '3'
        $c = Set-IniKeyInSection $c 'font_override' 'smaller_font_family'  'Interstate-Bold'
        $c = Set-IniKeyInSection $c 'font_override' 'smaller_font_weight'  '400'
        $c = Set-IniKeyInSection $c 'font_override' 'smaller_font_size'    '11'
    }

    # 3. Ajustes Pro
    $c = Set-IniKeyInSection $c 'halo'        'console'                ($(if ($global:ChkConsole.IsChecked) { '1' } else { '0' }))
    $c = Set-IniKeyInSection $c 'halo'        'optimal_defaults'       ($(if ($global:ChkOptimal.IsChecked) { '1' } else { '0' }))
    $c = Set-IniKeyInSection $c 'halo'        'background_playback'    ($(if ($global:ChkBgPlay.IsChecked) { '1' } else { '0' }))
    $c = Set-IniKeyInSection $c 'halo'        'intro_videos'           ($(if ($global:ChkSkipIntro.IsChecked) { '0' } else { '1' }))
    $c = Set-IniKeyInSection $c 'server_list' 'auto_query'             ($(if ($global:ChkAutoQuery.IsChecked) { '1' } else { '0' }))
    $c = Set-IniKeyInSection $c 'maps'        'map_compatibility_list' ($(if ($global:ChkMapCompat.IsChecked) { '1' } else { '0' }))
    $c = Set-IniKeyInSection $c 'video_mode'  'vsync'                  ($(if ($global:ChkVsync.IsChecked) { '1' } else { '0' }))
    $c = Set-IniKeyInSection $c 'video_mode'  'windowed'               ($(if ($global:ChkWindowed.IsChecked -or $global:ChkBorderless.IsChecked) { '1' } else { '0' }))
    $c = Set-IniKeyInSection $c 'video_mode'  'borderless'             ($(if ($global:ChkBorderless.IsChecked) { '1' } else { '0' }))
    $afVal = switch ($global:CmbAf.SelectedIndex) { 1 { '8' } 2 { '4' } default { '16' } }
    $c = Set-IniKeyInSection $c 'video_mode'  'af_level'               $afVal
    $c = Set-IniKeyInSection $c 'memory'      'load_embedded_lua'      ($(if ($global:ChkLua.IsChecked) { '1' } else { '0' }))
    $c = Set-IniKeyInSection $c 'memory'      'enable_map_memory_buffer' ($(if ($global:ChkRamBuf.IsChecked) { '1' } else { '0' }))
    $c = Set-IniKeyInSection $c 'memory'      'benchmark'                ($(if ($global:ChkMemBench.IsChecked) { '1' } else { '0' }))
    $msVal = $global:TxtMapSize.Text.Trim()
    if ($msVal -match '^\d+$') { $c = Set-IniKeyInSection $c 'memory' 'map_size' $msVal }
    $c = Set-IniKeyInSection $c 'halo'        'main_menu_music'          ($(if ($global:ChkMenuMusic.IsChecked) { '0' } else { '1' }))
    $c = Set-IniKeyInSection $c 'halo'        'multiple_instances'       ($(if ($global:ChkMultiInst.IsChecked) { '1' } else { '0' }))
    $c = Set-IniKeyInSection $c 'hotkey'      'enabled'                  ($(if ($global:ChkHotkeys.IsChecked) { '1' } else { '0' }))
    $wVal = $global:TxtWidth.Text.Trim(); if ($wVal) { $c = Set-IniKeyInSection $c 'video_mode' 'width' $wVal }
    $hVal = $global:TxtHeight.Text.Trim(); if ($hVal) { $c = Set-IniKeyInSection $c 'video_mode' 'height' $hVal }
    $rVal = $global:TxtRefresh.Text.Trim(); if ($rVal -match '^\d+$') { $c = Set-IniKeyInSection $c 'video_mode' 'refresh_rate' $rVal }

    [System.IO.File]::WriteAllText($iniPath, $c, $global:Utf8NoBom)
    return $true
}


$global:FoundHaloDirs = @()
$global:FoundHaloIdx  = 0

function global:Find-HaloInstallations {
    $candidates = New-Object System.Collections.Generic.List[string]
    $seen = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)

    $addDir = {
        param([string]$d)
        if (-not $d) { return }
        $d = $d.Trim().Trim('"').TrimEnd('\')
        if (-not $d -or -not (Test-Path -LiteralPath $d -PathType Container)) { return }
        if ((Test-Path -LiteralPath (Join-Path $d 'halo.exe')) -or (Test-Path -LiteralPath (Join-Path $d 'haloce.exe')) -or (Test-Path -LiteralPath (Join-Path $d 'halotrial.exe'))) {
            if ($seen.Add($d)) { $candidates.Add($d) }
        }
    }

    # 1. Carpeta actual del instalador
    & $addDir $global:BaseDir

    # 2. Registro de Windows (Halo PC, Custom Edition, Trial y Uninstall)
    $regKeys = @(
        'HKLM:\SOFTWARE\Microsoft\Microsoft Games\Halo',
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Microsoft Games\Halo',
        'HKLM:\SOFTWARE\Microsoft\Microsoft Games\Halo CE',
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Microsoft Games\Halo CE',
        'HKLM:\SOFTWARE\Microsoft\Microsoft Games\Halo Trial',
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Microsoft Games\Halo Trial'
    )
    foreach ($rk in $regKeys) {
        try {
            if (Test-Path $rk) {
                $props = Get-ItemProperty -Path $rk -ErrorAction SilentlyContinue
                foreach ($pName in @('EXE Path', 'InstallDir', 'InstallLocation', 'Path')) {
                    if ($props.$pName) { & $addDir ([string]$props.$pName) }
                }
            }
        } catch { }
    }
    foreach ($uRoot in @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall', 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall')) {
        try {
            Get-ChildItem -Path $uRoot -ErrorAction SilentlyContinue | ForEach-Object {
                $p = Get-ItemProperty -Path $_.PSPath -ErrorAction SilentlyContinue
                if ($p.DisplayName -match 'Halo') {
                    if ($p.InstallLocation) { & $addDir ([string]$p.InstallLocation) }
                    if ($p.DisplayIcon -and ($p.DisplayIcon -match 'halo')) {
                        $iconPath = ([string]$p.DisplayIcon).Split(',')[0].Trim('"')
                        if ($iconPath) { & $addDir (Split-Path -Parent $iconPath) }
                    }
                }
            }
        } catch { }
    }

    # 3. Accesos directos (.lnk) en Escritorio y Menu Inicio
    try {
        $wsh = New-Object -ComObject WScript.Shell
        $lnkDirs = @(
            [Environment]::GetFolderPath('Desktop'),
            [Environment]::GetFolderPath('CommonDesktopDirectory'),
            [Environment]::GetFolderPath('Programs'),
            [Environment]::GetFolderPath('CommonPrograms')
        ) | Where-Object { $_ -and (Test-Path -LiteralPath $_) }
        foreach ($ld in $lnkDirs) {
            Get-ChildItem -LiteralPath $ld -Filter '*halo*.lnk' -Recurse -ErrorAction SilentlyContinue | ForEach-Object {
                try {
                    $sc = $wsh.CreateShortcut($_.FullName)
                    if ($sc.TargetPath) { & $addDir (Split-Path -Parent $sc.TargetPath) }
                } catch { }
            }
        }
    } catch { }

    # 4. Rutas tipicas en todas las unidades fijas (C:, D:, E:, etc.)
    $relPaths = @(
        'Program Files (x86)\Microsoft Games\Halo',
        'Program Files (x86)\Microsoft Games\Halo Combat Evolved',
        'Program Files (x86)\Microsoft Games\Halo Custom Edition',
        'Program Files (x86)\Microsoft Games\Halo Trial',
        'Program Files\Microsoft Games\Halo',
        'Program Files\Microsoft Games\Halo Combat Evolved',
        'Program Files\Microsoft Games\Halo Custom Edition',
        'Games\Halo', 'Games\Halo Combat Evolved', 'Games\Halo Custom Edition', 'Games\Halo CE',
        'Juegos\Halo', 'Juegos\Halo Combat Evolved', 'Juegos\Halo Custom Edition', 'Juegos\Halo CE',
        'Halo', 'Halo Combat Evolved', 'Halo Custom Edition', 'Halo CE'
    )
    try {
        $drives = [System.IO.DriveInfo]::GetDrives() | Where-Object { $_.DriveType -eq 'Fixed' -and $_.IsReady }
        foreach ($dr in $drives) {
            foreach ($rp in $relPaths) { & $addDir (Join-Path $dr.RootDirectory.FullName $rp) }
        }
    } catch { }

    # 5. Carpetas de usuario (Escritorio, Documentos, Descargas)
    foreach ($uf in @([Environment]::GetFolderPath('Desktop'), [Environment]::GetFolderPath('MyDocuments'), (Join-Path $env:USERPROFILE 'Downloads'))) {
        if ($uf -and (Test-Path -LiteralPath $uf)) {
            Get-ChildItem -LiteralPath $uf -Directory -Filter '*Halo*' -ErrorAction SilentlyContinue | ForEach-Object {
                & $addDir $_.FullName
            }
        }
    }

    $global:FoundHaloDirs = @($candidates)
    return $global:FoundHaloDirs
}

function global:Refresh-Status {
    $global:TxtHaloDir.Text = $global:HaloDir
    $global:Editions = @(Detect-Halo $global:HaloDir)

    if ($global:Editions.Count -eq 0) {
        Set-Badge $global:BadgeHalo $global:TxtBadgeHalo $global:Strings[$global:Lang]['BadgeNoHalo'] '#2B1319' '#F87171' '#FCA5A5'
        Set-Badge $global:BadgeChimera $global:TxtBadgeChimera $global:Strings[$global:Lang]['BadgeChiNone'] '#1E293B' '#475569' '#94A3B8'
        Set-Badge $global:BadgeLAA $global:TxtBadgeLAA 'LAA: --' '#1E293B' '#475569' '#94A3B8'
        $global:TxtHaloDetail.Text = $global:Strings[$global:Lang]['HaloNotFound']
        return
    }

    $allOk = -not ($global:Editions | Where-Object { (-not $_.Is110) -and (-not $_.IsTrial) })
    if ($allOk) {
        Set-Badge $global:BadgeHalo $global:TxtBadgeHalo $global:Strings[$global:Lang]['BadgeHaloOk'] '#0D2B23' '#10B981' '#34D399'
    } else {
        Set-Badge $global:BadgeHalo $global:TxtBadgeHalo $global:Strings[$global:Lang]['BadgeHaloOld'] '#2E210C' '#F59E0B' '#FCD34D'
    }

    $hasLaa = [bool]($global:Editions | Where-Object { $_.LAA })
    if ($hasLaa) {
        Set-Badge $global:BadgeLAA $global:TxtBadgeLAA 'LAA: ON (4GB)' '#0D2B23' '#10B981' '#34D399'
    } else {
        Set-Badge $global:BadgeLAA $global:TxtBadgeLAA 'LAA: OFF (2GB)' '#1E293B' '#475569' '#CBD5E1'
    }

    $parts = foreach ($ed in $global:Editions) { "$($ed.Name) ($($ed.Version))" }
    $global:TxtHaloDetail.Text = ($parts -join '  |  ')

    $cs = Get-LocalChimeraState $global:HaloDir
    if ($cs.Installed) {
        $v = if ($cs.Version) { $cs.Version } else { 'OK' }
        if ($cs.MissingFiles.Count -gt 0) {
            Set-Badge $global:BadgeChimera $global:TxtBadgeChimera $global:Strings[$global:Lang]['BadgeChiMiss'] '#2E210C' '#F59E0B' '#FCD34D'
        } else {
            Set-Badge $global:BadgeChimera $global:TxtBadgeChimera ($global:Strings[$global:Lang]['BadgeChiVer'] -f $v) '#0F2740' '#38BDF8' '#7DD3FC'
        }
    } else {
        Set-Badge $global:BadgeChimera $global:TxtBadgeChimera $global:Strings[$global:Lang]['BadgeChiNone'] '#1E293B' '#475569' '#CBD5E1'
    }
    Load-IniToUi
}

function global:Ensure-HaloClosed {
    $procs = Get-Process -Name 'halo', 'haloce' -ErrorAction SilentlyContinue
    if ($procs) {
        $msg = if ($global:Lang -eq 'es') { "Halo está abierto y bloquea strings.dll.`r`n¿Deseas cerrarlo automáticamente para continuar?" } else { "Halo is currently running and locks strings.dll.`r`nClose Halo automatically to continue?" }
        if ([System.Windows.MessageBox]::Show($msg, 'Halo', 'YesNo', 'Warning') -eq 'Yes') {
            $procs | Stop-Process -Force -ErrorAction SilentlyContinue
            Start-Sleep -Seconds 1
            return $true
        }
        return $false
    }
    return $true
}

function global:Run-HaloIntegrityCheck {
    $report = New-Object System.Collections.Generic.List[string]
    $report.Add("=== CHIMERA UNSC DIAGNOSTIC REPORT ($(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')) ===")
    $report.Add("HaloDir: $($global:HaloDir)")
    if ($global:Editions.Count -eq 0) {
        Log-Err $global:Strings[$global:Lang]['HaloNotFound']
        return $report
    }
    foreach ($ed in $global:Editions) {
        $report.Add("Edition: $($ed.Name) | Version: $($ed.Version) | 1.0.10: $($ed.Is110) | LAA: $($ed.LAA)")
    }

    $missing = @()
    foreach ($f in @('binkw32.dll', 'ogg.dll', 'vorbis.dll', 'vorbisfile.dll')) {
        if (-not (Test-Path -LiteralPath (Join-Path $global:HaloDir $f))) { $missing += $f }
    }
    foreach ($d in @('maps', 'shaders', 'controls')) {
        if (-not (Test-Path -LiteralPath (Join-Path $global:HaloDir $d))) { $missing += "$d\" }
    }
    $reqMaps = @('maps\bitmaps.map', 'maps\sounds.map', 'maps\ui.map')
    if ($global:Editions | Where-Object { $_.Type -eq 'CE' }) { $reqMaps += 'maps\loc.map' }
    foreach ($m in $reqMaps) {
        if (-not (Test-Path -LiteralPath (Join-Path $global:HaloDir $m))) { $missing += $m }
    }

    foreach ($bad in @('controls\strings.dll', 'controls\chimera.ini')) {
        $bp = Join-Path $global:HaloDir $bad
        if (Test-Path -LiteralPath $bp) {
            Remove-Item -LiteralPath $bp -Force -ErrorAction SilentlyContinue
            Log-Ok "Auto-fix: eliminado duplicado mal ubicado '$bad'."
            $report.Add("FIXED: Removed misplaced $bad")
        }
    }

    $modsDir = Join-Path $global:HaloDir 'mods'
    if (-not (Test-Path -LiteralPath $modsDir)) {
        New-Item -ItemType Directory -Path $modsDir -Force | Out-Null
        Log-Info "Carpeta 'mods\' creada."
    }

    foreach ($cp in @('controls\hac.dll', 'mods\hac.dll', 'hac.dll', 'controls\loader.dll', 'mods\loader.dll', 'dinput8.dll', 'mods\opensauce.dll', 'controls\opensauce.dll')) {
        if (Test-Path -LiteralPath (Join-Path $global:HaloDir $cp)) {
            Log-Warn "Conflicto detectado: '$cp' (HAC2/Open Sauce es incompatible con Chimera)."
            $report.Add("CONFLICT: $cp")
        }
    }

    if ($global:Editions | Where-Object { $_.Type -eq 'PC' }) {
        $ceOnRetail = @('maps\custom_bitmaps.map', 'maps\custom_loc.map', 'maps\custom_sounds.map')
        $presentCe = @($ceOnRetail | Where-Object { Test-Path -LiteralPath (Join-Path $global:HaloDir $_) })
        if ($presentCe.Count -eq 3) {
            Log-Ok 'Soporte de mapas Custom Edition en Retail: ACTIVO (custom_bitmaps/loc/sounds.map detectados).'
            $report.Add('CE-ON-RETAIL: Active (3/3 custom_*.map files present)')
        } elseif ($presentCe.Count -gt 0) {
            Log-Warn "Soporte CE en Retail incompleto ($($presentCe.Count)/3). Faltan archivos custom_*.map en maps\."
            $report.Add("CE-ON-RETAIL: Incomplete ($($presentCe.Count)/3)")
        } else {
            Log-Info 'Tip: Para jugar mapas de Custom Edition en Halo PC Retail, copia custom_bitmaps.map, custom_loc.map y custom_sounds.map en maps\.'
        }
    }

    $dxOk = (Test-Path -LiteralPath (Join-Path $env:WINDIR 'System32\d3dx9_43.dll')) -or (Test-Path -LiteralPath (Join-Path $env:WINDIR 'SysWOW64\d3dx9_43.dll'))
    if (-not $dxOk) {
        Log-Warn 'DirectX 9 (d3dx9_43.dll) no detectado.'
        $report.Add('WARNING: Missing DirectX 9 runtime (d3dx9_43.dll)')
    }

    if ($missing.Count -gt 0) {
        Log-Warn ("Faltan archivos base de Halo: " + ($missing -join ', '))
        $report.Add("MISSING HALO FILES: " + ($missing -join ', '))
    } else {
        Log-Ok $(if ($global:Lang -eq 'es') { 'Escaneo completo: todos los archivos esenciales de Halo están íntegros.' } else { 'Full scan complete: all essential Halo files are intact.' })
        $report.Add('HALO CORE FILES: OK')
    }
    return $report
}

function global:Download-FileResilient ($Url, $OutFile) {
    if (-not $global:UseDoH) {
        try {
            Invoke-WebRequest -Uri $Url -OutFile $OutFile -UseBasicParsing -Headers @{ 'User-Agent' = $global:UserAgent } -TimeoutSec 120
            if ((Test-Path -LiteralPath $OutFile) -and ((Get-Item -LiteralPath $OutFile).Length -gt 0)) { return }
        } catch { }
    }
    if (Test-Path -LiteralPath $global:CurlExe) {
        $argsList = @('-fSL', '--connect-timeout', '20', '--max-time', '180', '-A', $global:UserAgent, '-o', $OutFile)
        if ($global:UseDoH -and $global:DoHUrl) { $argsList += @('--doh-url', $global:DoHUrl) }
        $argsList += $Url
        & $global:CurlExe @argsList
        if ($LASTEXITCODE -eq 0 -and (Test-Path -LiteralPath $OutFile) -and ((Get-Item -LiteralPath $OutFile).Length -gt 0)) { return }

        if (-not $global:UseDoH) {
            & $global:CurlExe -fSL --connect-timeout 20 --max-time 180 --doh-url 'https://1.1.1.1/dns-query' -A $global:UserAgent -o $OutFile $Url
            if ($LASTEXITCODE -eq 0 -and (Test-Path -LiteralPath $OutFile) -and ((Get-Item -LiteralPath $OutFile).Length -gt 0)) {
                $global:UseDoH = $true; $global:DoHUrl = 'https://1.1.1.1/dns-query'; return
            }
        }
    }
    throw "Download failed: $Url"
}

function global:Get-LatestRelease {
    Log-Info 'GitHub API: github.com/SnowyMouse/chimera...'
    try {
        $rel = Invoke-RestMethod -Uri $global:ApiLatestUrl -Headers @{ 'User-Agent'=$global:UserAgent; 'Accept'='application/vnd.github+json' } -TimeoutSec 25
        if ($rel -and $rel.tag_name) { $global:LastRelease = $rel; return $rel }
    } catch { }

    if (Test-Path -LiteralPath $global:CurlExe) {
        foreach ($att in @(
            @{ Label='curl.exe'; DoH=$null },
            @{ Label='DoH 1.1.1.1'; DoH='https://1.1.1.1/dns-query' },
            @{ Label='DoH Google'; DoH='https://dns.google/dns-query' }
        )) {
            $argsList = @('-fsSL', '--connect-timeout', '15', '--max-time', '30', '-H', 'Accept: application/vnd.github+json', '-A', $global:UserAgent)
            if ($att.DoH) { $argsList += @('--doh-url', $att.DoH) }
            $argsList += $global:ApiLatestUrl
            $raw = (& $global:CurlExe @argsList 2>$null) -join "`n"
            if ($LASTEXITCODE -eq 0 -and $raw) {
                try {
                    $parsed = $raw | ConvertFrom-Json
                    if ($parsed -and $parsed.tag_name) {
                        if ($att.DoH) { $global:UseDoH = $true; $global:DoHUrl = $att.DoH }
                        $global:LastRelease = $parsed
                        return $parsed
                    }
                } catch { }
            }
        }
    }
    throw $(if ($global:Lang -eq 'es') { 'Sin conexión a GitHub. Usa el modo "Local / Offline" con chimera_files.' } else { 'Unable to reach GitHub. Use "Local / Offline" mode with chimera_files.' })
}

function global:Extract-ArchiveAny ($ArchivePath, $DestDir) {
    if (-not (Test-Path -LiteralPath $DestDir)) { New-Item -ItemType Directory -Path $DestDir -Force | Out-Null }
    if ($ArchivePath -match '\.zip$') { Expand-Archive -LiteralPath $ArchivePath -DestinationPath $DestDir -Force; return }
    $cands = @(
        (Get-Command '7z.exe' -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source -ErrorAction SilentlyContinue),
        (Join-Path $env:ProgramFiles '7-Zip\7z.exe'),
        (Join-Path ${env:ProgramFiles(x86)} '7-Zip\7z.exe')
    ) | Where-Object { $_ -and (Test-Path -LiteralPath $_) }
    if ($cands.Count -gt 0) { & $cands[0] x "$ArchivePath" "-o$DestDir" -y | Out-Null; if ($LASTEXITCODE -eq 0) { return } }
    $tarExe = Join-Path $env:WINDIR 'System32\tar.exe'
    if (Test-Path -LiteralPath $tarExe) {
        & $tarExe -xf "$ArchivePath" -C "$DestDir" 2>$null
        if ($LASTEXITCODE -eq 0 -and ((Get-ChildItem -LiteralPath $DestDir -Recurse -File).Count -gt 0)) { return }
    }
    $temp7zr = Join-Path $env:TEMP 'chimera_7zr.exe'
    if (-not (Test-Path -LiteralPath $temp7zr)) { Download-FileResilient -Url 'https://www.7-zip.org/a/7zr.exe' -OutFile $temp7zr }
    & $temp7zr x "$ArchivePath" "-o$DestDir" -y | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "7z extraction error ($LASTEXITCODE)" }
}

function global:Apply-ChimeraPayload ([string]$PayloadDir, [string]$VersionLabel, [string]$SourceLabel) {
    Set-Progress 70
    $targetStrings = Join-Path $global:HaloDir 'strings.dll'
    $backupStrings = Join-Path $global:HaloDir 'strings-old.dll'
    if ((Test-Path -LiteralPath $targetStrings) -and -not (Test-Path -LiteralPath $backupStrings)) {
        if (-not (Test-IsChimeraDll $targetStrings)) {
            Copy-Item -LiteralPath $targetStrings -Destination $backupStrings -Force
            Log-Ok 'Backup creado: strings-old.dll'
        }
    }

    Copy-Item -LiteralPath (Join-Path $PayloadDir 'strings.dll') -Destination $targetStrings -Force
    Log-Ok "strings.dll ($VersionLabel)"

    $srcFonts = Join-Path $PayloadDir 'fonts'
    $dstFonts = Join-Path $global:HaloDir 'fonts'
    if (Test-Path -LiteralPath $srcFonts) {
        if (-not (Test-Path -LiteralPath $dstFonts)) { New-Item -ItemType Directory -Path $dstFonts -Force | Out-Null }
        Get-ChildItem -LiteralPath $srcFonts -File | ForEach-Object { Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $dstFonts $_.Name) -Force }
    }

    $srcIni = Join-Path $PayloadDir 'chimera.ini'
    $dstIni = Join-Path $global:HaloDir 'chimera.ini'
    if (Test-Path -LiteralPath $srcIni) {
        if (-not (Test-Path -LiteralPath $dstIni) -or (-not $global:ChkKeepIni.IsChecked)) {
            Copy-Item -LiteralPath $srcIni -Destination $dstIni -Force
        } else {
            Copy-Item -LiteralPath $srcIni -Destination (Join-Path $global:HaloDir 'chimera.ini.new') -Force
        }
        [void](Save-UiSettingsToIni)
    }

    $srcDxvk = Join-Path $PayloadDir 'dxvk.conf'
    $dstDxvk = Join-Path $global:HaloDir 'dxvk.conf'
    if ((Test-Path -LiteralPath $srcDxvk) -and -not (Test-Path -LiteralPath $dstDxvk)) { Copy-Item -LiteralPath $srcDxvk -Destination $dstDxvk -Force }
    Get-ChildItem -LiteralPath $PayloadDir -Filter 'chimera-compress*.exe' -File -ErrorAction SilentlyContinue | ForEach-Object {
        Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $global:HaloDir $_.Name) -Force
    }

    $stObj = [PSCustomObject]@{ version=$VersionLabel; source=$SourceLabel; language=$global:Lang; updated_at=(Get-Date).ToString('yyyy-MM-dd HH:mm:ss') }
    [System.IO.File]::WriteAllText((Get-StateFilePath), ($stObj | ConvertTo-Json -Depth 3), $global:Utf8NoBom)
    Set-Progress 100
}

# ==============================================================================
# EVENTOS
# ==============================================================================
$global:BtnLangEs.Add_Click({
    Apply-UiLanguage 'es'
    $global:SplashOverlay.Visibility = 'Collapsed'
    Select-Tab 'Deploy'
    Log-Info $global:Strings[$global:Lang]['ReadyLog']
    if (Test-Path -LiteralPath (Join-Path $global:BaseDir 'chimera_files\strings.dll')) { Log-Ok $global:Strings[$global:Lang]['OfflineReady'] }
    if ($global:HaloDir -ne $global:BaseDir -and $global:Editions.Count -gt 0) { Log-Ok ($global:Strings[$global:Lang]['AutoFoundLog'] -f $global:HaloDir) }
})

$global:BtnLangEn.Add_Click({
    Apply-UiLanguage 'en'
    $global:SplashOverlay.Visibility = 'Collapsed'
    Select-Tab 'Deploy'
    Log-Info $global:Strings[$global:Lang]['ReadyLog']
    if (Test-Path -LiteralPath (Join-Path $global:BaseDir 'chimera_files\strings.dll')) { Log-Ok $global:Strings[$global:Lang]['OfflineReady'] }
    if ($global:HaloDir -ne $global:BaseDir -and $global:Editions.Count -gt 0) { Log-Ok ($global:Strings[$global:Lang]['AutoFoundLog'] -f $global:HaloDir) }
})

$global:BtnSwitchLang.Add_Click({
    $next = if ($global:Lang -eq 'es') { 'en' } else { 'es' }
    Apply-UiLanguage $next
    Log-Info $global:Strings[$global:Lang]['ReadyLog']
})

$global:BtnTabDeploy.Add_Click({ Select-Tab 'Deploy' })
$global:BtnTabConfig.Add_Click({ Load-IniToUi; Select-Tab 'Config' })
$global:BtnTabCmds.Add_Click({ Load-CommandsFromInit; Select-Tab 'Cmds' })
$global:BtnTabTools.Add_Click({ Select-Tab 'Tools' })

$global:BtnAutoMon.Add_Click({
    try {
        $scr = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
        $global:TxtWidth.Text  = [string]$scr.Width
        $global:TxtHeight.Text = [string]$scr.Height
        $hz = 0
        try {
            $vc = Get-CimInstance -ClassName Win32_VideoController -ErrorAction SilentlyContinue | Where-Object { $_.CurrentRefreshRate -gt 0 } | Select-Object -First 1
            if ($vc) { $hz = [int]$vc.CurrentRefreshRate }
        } catch { }
        $global:TxtRefresh.Text = [string]$hz
        Log-Ok "Monitor detectado: $($scr.Width)x$($scr.Height) @ ${hz}Hz"
    } catch { Log-Err $_.Exception.Message }
})

$global:BtnPresetNoBs.Add_Click({
    $global:ChkCmdNoMouseAcc.IsChecked = $true
    $global:ChkCmdNoLoadScr.IsChecked  = $true
    $global:ChkCmdNoHoldF1.IsChecked   = $true
    $global:ChkCmdNoGtInd.IsChecked    = $true
    $global:ChkCmdNoGtRules.IsChecked  = $true
    Log-Ok $(if ($global:Lang -eq 'es') { 'Preset "Sin Molestias" (chimera_block_all_bullshit) marcado. Pulsa Guardar comandos.' } else { '"Block All Bullshit" preset checked. Click Save commands to apply.' })
})

$global:BtnSaveCmds.Add_Click({
    try {
        Save-CommandsToInit
        $iniPath = Join-Path $global:HaloDir 'chimera.ini'
        if (Test-Path -LiteralPath $iniPath) {
            $c = [System.IO.File]::ReadAllText($iniPath, [System.Text.Encoding]::UTF8)
            $c = Set-IniKeyInSection $c 'halo' 'exec' 'chimera_init.txt'
            [System.IO.File]::WriteAllText($iniPath, $c, $global:Utf8NoBom)
        }
        Log-Ok $(if ($global:Lang -eq 'es') { 'Comandos guardados en chimera_init.txt.' } else { 'Commands saved to chimera_init.txt.' })
        Set-Progress 100
    } catch { Log-Err $_.Exception.Message }
})

$global:BtnOpenInit.Add_Click({
    $p = Join-Path $global:HaloDir 'chimera_init.txt'
    if (-not (Test-Path -LiteralPath $p)) { Save-CommandsToInit }
    Start-Process 'notepad.exe' -ArgumentList "`"$p`""
})

$global:BtnPatchLaa.Add_Click({
    try {
        if ($global:Editions.Count -eq 0) { Log-Err $global:Strings[$global:Lang]['HaloNotFound']; return }
        if (-not (Ensure-HaloClosed)) { return }
        foreach ($ed in $global:Editions) {
            if ($ed.LAA) {
                Log-Info "$($ed.Name) ya tiene LAA (4 GB) activado."
                continue
            }
            $exe = $ed.ExePath
            $bak = "$exe.bak"
            if (-not (Test-Path -LiteralPath $bak)) { Copy-Item -LiteralPath $exe -Destination $bak -Force }
            $bytes = [System.IO.File]::ReadAllBytes($exe)
            $peOff = [BitConverter]::ToInt32($bytes, 0x3C)
            $charOff = $peOff + 22
            $chars = [BitConverter]::ToUInt16($bytes, $charOff)
            $newChars = $chars -bor 0x0020
            $nb = [BitConverter]::GetBytes([UInt16]$newChars)
            $bytes[$charOff]     = $nb[0]
            $bytes[$charOff + 1] = $nb[1]
            [System.IO.File]::WriteAllBytes($exe, $bytes)
            Log-Ok "Parche LAA (4 GB) aplicado a $(Split-Path -Leaf $exe) (backup: $(Split-Path -Leaf $bak))."
        }
        Refresh-Status
    } catch { Log-Err $_.Exception.Message }
})

$global:BtnCompressMap.Add_Click({
    try {
        $compExe = Join-Path $global:HaloDir 'chimera-compress.exe'
        if (-not (Test-Path -LiteralPath $compExe)) { $compExe = Join-Path $global:BaseDir 'chimera_files\chimera-compress.exe' }
        if (-not (Test-Path -LiteralPath $compExe)) { Log-Err 'chimera-compress.exe no encontrado. Instala Chimera primero.'; return }
        $ofd = New-Object Microsoft.Win32.OpenFileDialog
        $ofd.InitialDirectory = Join-Path $global:HaloDir 'maps'
        $ofd.Filter = 'Halo Maps (*.map)|*.map'
        if ($ofd.ShowDialog() -eq $true) {
            Set-Busy $true; Set-Progress 40
            $mapFile = $ofd.FileName
            $beforeMB = [Math]::Round((Get-Item -LiteralPath $mapFile).Length / 1MB, 2)
            Log-Info "Comprimiendo $(Split-Path -Leaf $mapFile) ($beforeMB MB) con chimera-compress..."
            $proc = Start-Process -FilePath $compExe -ArgumentList "`"$mapFile`"" -NoNewWindow -Wait -PassThru
            if ($proc.ExitCode -eq 0) {
                $afterMB = [Math]::Round((Get-Item -LiteralPath $mapFile).Length / 1MB, 2)
                Log-Ok "Mapa comprimido: $beforeMB MB -> $afterMB MB."
                Set-Progress 100
            } else {
                Log-Err "chimera-compress finalizó con código $($proc.ExitCode)."
                Set-Progress 0
            }
            Set-Busy $false
        }
    } catch { Log-Err $_.Exception.Message; Set-Busy $false }
})

$global:BtnDx9Help.Add_Click({
    Start-Process 'https://www.microsoft.com/en-us/download/details.aspx?id=35'
})

$global:BtnAutoFind.Add_Click({
    $found = @(Find-HaloInstallations)
    if ($found.Count -eq 0) {
        Log-Warn $global:Strings[$global:Lang]['AutoNotFoundLog']
    } elseif ($found.Count -eq 1) {
        $global:HaloDir = $found[0]
        Refresh-Status
        Log-Ok ($global:Strings[$global:Lang]['AutoFoundLog'] -f $global:HaloDir)
    } else {
        $global:FoundHaloIdx = ($global:FoundHaloIdx + 1) % $found.Count
        $global:HaloDir = $found[$global:FoundHaloIdx]
        Refresh-Status
        Log-Ok ($global:Strings[$global:Lang]['AutoFoundMulti'] -f $found.Count, $global:HaloDir)
    }
})

$global:BtnBrowseHalo.Add_Click({
    $fbd = New-Object System.Windows.Forms.FolderBrowserDialog
    $fbd.SelectedPath = $global:HaloDir
    if ($fbd.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
        $global:HaloDir = $fbd.SelectedPath.TrimEnd('\')
        Refresh-Status
    }
})

$global:BtnPickFolder.Add_Click({
    $fbd = New-Object System.Windows.Forms.FolderBrowserDialog
    if ($fbd.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) { $global:TxtLocalPath.Text = $fbd.SelectedPath; $global:RbLocal.IsChecked = $true }
})

$global:BtnPickFile.Add_Click({
    $ofd = New-Object Microsoft.Win32.OpenFileDialog
    $ofd.Filter = 'Archives (*.7z;*.zip)|*.7z;*.zip|All (*.*)|*.*'
    if ($ofd.ShowDialog() -eq $true) { $global:TxtLocalPath.Text = $ofd.FileName; $global:RbLocal.IsChecked = $true }
})

$global:BtnCheckUpd.Add_Click({
    Set-Busy $true; Set-Progress 20
    try {
        $rel = Get-LatestRelease
        $cs  = Get-LocalChimeraState $global:HaloDir
        Set-Progress 100
        Log-Ok "GitHub Latest: $($rel.tag_name) ($($rel.published_at))"
        if ($cs.Installed -and $cs.Version -eq $rel.tag_name -and $cs.MissingFiles.Count -eq 0) {
            Log-Ok $(if ($global:Lang -eq 'es') { 'Chimera ya está actualizado al día.' } else { 'Chimera is already up to date.' })
        }
    } catch { Log-Err $_.Exception.Message; Set-Progress 0 } finally { Set-Busy $false }
})

$global:BtnChangelog.Add_Click({
    Set-Busy $true
    try {
        $rel = if ($global:LastRelease) { $global:LastRelease } else { Get-LatestRelease }
        $body = if ($rel.body) { $rel.body } else { 'No release notes.' }
        [System.Windows.MessageBox]::Show("Chimera $($rel.tag_name)`r`n`r`n$body", "Changelog — $($rel.tag_name)", 'OK', 'Information') | Out-Null
    } catch { Log-Err $_.Exception.Message } finally { Set-Busy $false }
})

$global:BtnInstall.Add_Click({
    Set-Busy $true; Set-Progress 5
    $tempRoot = $null
    try {
        Refresh-Status
        if ($global:Editions.Count -eq 0) { Log-Err $global:Strings[$global:Lang]['HaloNotFound']; return }
        if (-not (Ensure-HaloClosed)) { return }
        Set-Progress 15
        [void](Run-HaloIntegrityCheck)

        if ($global:RbLocal.IsChecked) {
            $srcPath = $global:TxtLocalPath.Text.Trim()
            if (-not $srcPath -or -not (Test-Path -LiteralPath $srcPath)) { throw 'Selecciona una carpeta o archivo .7z/.zip válido.' }
            if (Test-Path -LiteralPath $srcPath -PathType Container) {
                $dll = Get-ChildItem -LiteralPath $srcPath -Filter 'strings.dll' -Recurse -File | Select-Object -First 1
                if (-not $dll) { throw "strings.dll not found." }
                $payloadDir = $dll.Directory.FullName
            } else {
                $tempRoot = Join-Path $env:TEMP ('chimera_loc_' + [Guid]::NewGuid().ToString('N'))
                Extract-ArchiveAny -ArchivePath $srcPath -DestDir $tempRoot
                $dll = Get-ChildItem -LiteralPath $tempRoot -Filter 'strings.dll' -Recurse -File | Select-Object -First 1
                if (-not $dll) { throw "strings.dll not found in archive." }
                $payloadDir = $dll.Directory.FullName
            }
            $verLabel = if (Test-Path -LiteralPath (Join-Path $payloadDir 'VERSION.txt')) { (Get-Content -LiteralPath (Join-Path $payloadDir 'VERSION.txt') -Raw).Trim() } else { 'Local' }
            Apply-ChimeraPayload -PayloadDir $payloadDir -VersionLabel $verLabel -SourceLabel 'Local'
            Log-Ok "Chimera $verLabel instalado y calibrado ($($global:Lang.ToUpper()))."
        } else {
            $rel = Get-LatestRelease
            $isXP = ([System.Environment]::OSVersion.Version.Major -lt 6)
            $assets = $rel.assets | Where-Object { $_.name -match '\.7z$' }
            $asset = if ($isXP) { $assets | Where-Object { $_.name -match 'windowsxp' } | Select-Object -First 1 } else { $assets | Where-Object { $_.name -notmatch 'windowsxp' } | Select-Object -First 1 }
            if (-not $asset) { $asset = $assets | Select-Object -First 1 }
            $tempRoot = Join-Path $env:TEMP ('chimera_dl_' + [Guid]::NewGuid().ToString('N'))
            New-Item -ItemType Directory -Path $tempRoot -Force | Out-Null
            $archivePath = Join-Path $tempRoot $asset.name
            $extractDir  = Join-Path $tempRoot 'extracted'

            Set-Progress 30
            Log-Info "Descargando $($asset.name)..."
            Download-FileResilient -Url $asset.browser_download_url -OutFile $archivePath
            if ($asset.digest -and $asset.digest -match '^sha256:([0-9a-fA-F]{64})$') {
                if ((Get-FileHash -LiteralPath $archivePath -Algorithm SHA256).Hash.ToLower() -ne $Matches[1].ToLower()) { throw 'SHA-256 mismatch!' }
                Log-Ok 'SHA-256 OK.'
            }
            Set-Progress 55
            Extract-ArchiveAny -ArchivePath $archivePath -DestDir $extractDir
            $dll = Get-ChildItem -LiteralPath $extractDir -Filter 'strings.dll' -Recurse -File | Select-Object -First 1
            Apply-ChimeraPayload -PayloadDir $dll.Directory.FullName -VersionLabel $rel.tag_name -SourceLabel 'GitHub'
            Log-Ok "Chimera $($rel.tag_name) instalado y calibrado ($($global:Lang.ToUpper()))."
        }
        Refresh-Status
    } catch { Log-Err $_.Exception.Message; Set-Progress 0 } finally {
        if ($tempRoot -and (Test-Path -LiteralPath $tempRoot)) { Remove-Item -LiteralPath $tempRoot -Recurse -Force -ErrorAction SilentlyContinue }
        Set-Busy $false
    }
})

$global:BtnUninstall.Add_Click({
    Set-Busy $true
    try {
        if (-not (Ensure-HaloClosed)) { return }
        $backup = Join-Path $global:HaloDir 'strings-old.dll'
        if (-not (Test-Path -LiteralPath $backup)) { Log-Err 'strings-old.dll not found.'; return }
        Copy-Item -LiteralPath $backup -Destination (Join-Path $global:HaloDir 'strings.dll') -Force
        Remove-Item -LiteralPath $backup -Force
        if (Test-Path -LiteralPath (Get-StateFilePath)) { Remove-Item -LiteralPath (Get-StateFilePath) -Force }
        Log-Ok 'Chimera desinstalado y strings.dll original restaurado.'
        Refresh-Status
    } catch { Log-Err $_.Exception.Message } finally { Set-Busy $false }
})

$global:BtnSaveIni.Add_Click({
    if (Save-UiSettingsToIni) { Log-Ok $global:Strings[$global:Lang]['SavingExit']; Set-Progress 100 } else { Log-Err 'chimera.ini not found.' }
})

$global:BtnOpenIni.Add_Click({
    $p = Join-Path $global:HaloDir 'chimera.ini'
    if (Test-Path -LiteralPath $p) { Start-Process 'notepad.exe' -ArgumentList "`"$p`"" } else { Log-Err 'chimera.ini not found.' }
})

$global:BtnResetIni.Add_Click({
    $src = Join-Path $global:BaseDir 'chimera_files\chimera.ini'
    if (-not (Test-Path -LiteralPath $src)) { $src = Join-Path $global:HaloDir 'chimera.ini.new' }
    if (Test-Path -LiteralPath $src) {
        Copy-Item -LiteralPath $src -Destination (Join-Path $global:HaloDir 'chimera.ini') -Force
        [void](Save-UiSettingsToIni)
        Load-IniToUi
        Log-Ok 'chimera.ini restaurado y calibrado.'
    } else { Log-Warn 'No se encontró plantilla chimera.ini original.' }
})

$global:BtnScan.Add_Click({
    Set-Busy $true; Set-Progress 30
    try { Refresh-Status; [void](Run-HaloIntegrityCheck); Set-Progress 100 } finally { Set-Busy $false }
})

$global:BtnBackupIni.Add_Click({
    $p = Join-Path $global:HaloDir 'chimera.ini'
    if (Test-Path -LiteralPath $p) {
        $dst = Join-Path $global:HaloDir ("chimera_backup_" + (Get-Date -Format 'yyyyMMdd_HHmmss') + ".ini")
        Copy-Item -LiteralPath $p -Destination $dst -Force
        Log-Ok "Respaldo creado: $(Split-Path -Leaf $dst)"
    } else { Log-Warn 'chimera.ini not found.' }
})

$global:BtnExportDiag.Add_Click({
    $rep = Run-HaloIntegrityCheck
    $out = Join-Path $global:HaloDir ("chimera_diagnostico_" + (Get-Date -Format 'yyyyMMdd_HHmmss') + ".txt")
    [System.IO.File]::WriteAllLines($out, $rep, $global:Utf8NoBom)
    Log-Ok "Reporte exportado: $(Split-Path -Leaf $out)"
})

$global:BtnOpenHalo.Add_Click({ if (Test-Path -LiteralPath $global:HaloDir) { Start-Process 'explorer.exe' "`"$($global:HaloDir)`"" } })
$global:BtnOpenMods.Add_Click({ $d = Join-Path $global:HaloDir 'mods'; if (-not (Test-Path -LiteralPath $d)) { New-Item -ItemType Directory -Path $d -Force | Out-Null }; Start-Process 'explorer.exe' "`"$d`"" })
$global:BtnOpenMaps.Add_Click({ $d = Join-Path $global:HaloDir 'maps'; if (Test-Path -LiteralPath $d) { Start-Process 'explorer.exe' "`"$d`"" } })

# BOTONES FINALES: GUARDAR Y SALIR / GUARDAR, SALIR E INICIAR HALO
$global:BtnSaveExit.Add_Click({
    try { [void](Save-UiSettingsToIni) } catch { }
    $global:window.Close()
})

$global:BtnSaveLaunch.Add_Click({
    try { [void](Save-UiSettingsToIni) } catch { }
    $exe = $null
    if ($global:Editions.Count -gt 0) {
        $exe = $global:Editions[0].ExePath
    } elseif (Test-Path -LiteralPath (Join-Path $global:HaloDir 'haloce.exe')) {
        $exe = Join-Path $global:HaloDir 'haloce.exe'
    } elseif (Test-Path -LiteralPath (Join-Path $global:HaloDir 'halo.exe')) {
        $exe = Join-Path $global:HaloDir 'halo.exe'
    }
    if ($exe -and (Test-Path -LiteralPath $exe)) {
        Start-Process -FilePath $exe -WorkingDirectory $global:HaloDir
        $global:window.Close()
    } else {
        Log-Err $global:Strings[$global:Lang]['HaloNotFound']
    }
})

# Autodetectar paquete offline (si existe chimera_files junto al .bat, usarlo por defecto; si no, Nube)
$bundledDir = Join-Path $global:BaseDir 'chimera_files'
if (Test-Path -LiteralPath (Join-Path $bundledDir 'strings.dll')) {
    $global:TxtLocalPath.Text = $bundledDir
    $global:RbLocal.IsChecked = $true
} else {
    $global:RbCloud.IsChecked = $true
}

# Autodetectar instalacion de Halo si se ejecuto fuera de la carpeta del juego
if ((@(Detect-Halo $global:HaloDir)).Count -eq 0) {
    $autoFound = @(Find-HaloInstallations)
    if ($autoFound.Count -gt 0) {
        $global:HaloDir = $autoFound[0]
        $global:FoundHaloIdx = 0
    }
}

try {
    [void]$global:window.ShowDialog()
} catch {
    [System.Windows.Forms.MessageBox]::Show($_.Exception.ToString(), 'Error — Chimera Deployment Suite', 'OK', 'Error') | Out-Null
}

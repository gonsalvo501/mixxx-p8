param(
    [switch]$AutoYes
)

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

function Show-ConfirmDialog {
    param([string]$Message, [string]$Title)
    try {
        Add-Type -AssemblyName System.Windows.Forms -ErrorAction Stop
        $owner = New-Object System.Windows.Forms.Form -Property @{ TopMost = $true }
        try {
            $result = [System.Windows.Forms.MessageBox]::Show(
                $owner,
                $Message,
                $Title,
                [System.Windows.Forms.MessageBoxButtons]::YesNo,
                [System.Windows.Forms.MessageBoxIcon]::Question
            )
            return ($result -eq [System.Windows.Forms.DialogResult]::Yes)
        } finally {
            $owner.Dispose()
        }
    } catch {
        $ans = Read-Host "$Message [S/N]"
        return ($ans -match '^(s|si|sí|y|yes)$')
    }
}

function Show-InfoDialog {
    param([string]$Message, [string]$Title)
    Write-Host "`n$Message" -ForegroundColor Green
    try {
        Add-Type -AssemblyName System.Windows.Forms -ErrorAction Stop
        $owner = New-Object System.Windows.Forms.Form -Property @{ TopMost = $true }
        try {
            [System.Windows.Forms.MessageBox]::Show(
                $owner,
                $Message,
                $Title,
                [System.Windows.Forms.MessageBoxButtons]::OK,
                [System.Windows.Forms.MessageBoxIcon]::Information
            ) | Out-Null
        } finally {
            $owner.Dispose()
        }
    } catch { }
}

function Show-ErrorDialog {
    param([string]$Message, [string]$Title)
    Write-Host "`nERROR: $Message" -ForegroundColor Red
    try {
        Add-Type -AssemblyName System.Windows.Forms -ErrorAction Stop
        $owner = New-Object System.Windows.Forms.Form -Property @{ TopMost = $true }
        try {
            [System.Windows.Forms.MessageBox]::Show(
                $owner,
                $Message,
                $Title,
                [System.Windows.Forms.MessageBoxButtons]::OK,
                [System.Windows.Forms.MessageBoxIcon]::Error
            ) | Out-Null
        } finally {
            $owner.Dispose()
        }
    } catch { }
}

function Get-ConnectedMidiInNames {
    try {
        if (-not ([System.Management.Automation.PSTypeName]'WinMM.MidiHelper').Type) {
            Add-Type -TypeDefinition @"
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;

namespace WinMM {
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    public struct MIDIINCAPS {
        public ushort wMid;
        public ushort wPid;
        public uint vDriverVersion;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)]
        public string szPname;
        public uint dwSupport;
    }

    public static class MidiHelper {
        [DllImport("winmm.dll")]
        private static extern uint midiInGetNumDevs();

        [DllImport("winmm.dll", CharSet = CharSet.Unicode)]
        private static extern uint midiInGetDevCaps(UIntPtr uDeviceID, out MIDIINCAPS lpMidiInCaps, uint cbMidiInCaps);

        public static string[] GetMidiInDeviceNames() {
            var list = new List<string>();
            uint count = midiInGetNumDevs();
            uint size = (uint)Marshal.SizeOf(typeof(MIDIINCAPS));
            for (uint i = 0; i < count; i++) {
                MIDIINCAPS caps;
                if (midiInGetDevCaps((UIntPtr)i, out caps, size) == 0 && !string.IsNullOrEmpty(caps.szPname)) {
                    list.Add(caps.szPname);
                }
            }
            return list.ToArray();
        }
    }
}
"@ -ErrorAction Stop
        }
        return [WinMM.MidiHelper]::GetMidiInDeviceNames()
    } catch {
        return @()
    }
}

function Set-MixxxCfgSection {
    param(
        [string]$CfgPath,
        [hashtable]$Sections
    )

    if (Test-Path $CfgPath) {
        Copy-Item -Path $CfgPath -Destination "$CfgPath.bak" -Force
        $lines = Get-Content -Path $CfgPath -Encoding UTF8
    } else {
        $lines = @()
    }

    $result = New-Object System.Collections.Generic.List[string]
    $currentSection = $null
    $seenSections = @{}
    $writtenKeys = @{}

    foreach ($line in $lines) {
        if ($line -match '^\[(.+)\]\s*$') {
            if ($currentSection -and $Sections.ContainsKey($currentSection)) {
                foreach ($k in $Sections[$currentSection].Keys) {
                    if (-not $writtenKeys[$currentSection].ContainsKey($k)) {
                        $result.Add("$k $($Sections[$currentSection][$k])")
                        $writtenKeys[$currentSection][$k] = $true
                    }
                }
            }
            $currentSection = $matches[1]
            if ($Sections.ContainsKey($currentSection)) {
                $seenSections[$currentSection] = $true
                if (-not $writtenKeys.ContainsKey($currentSection)) {
                    $writtenKeys[$currentSection] = @{}
                }
            }
            $result.Add($line)
        } elseif ($currentSection -and $Sections.ContainsKey($currentSection) -and $line -match '^([^\s=]+)(?:\s+|=)(.*)$') {
            $keyName = $matches[1].Trim()
            if ($Sections[$currentSection].ContainsKey($keyName)) {
                $result.Add("$keyName $($Sections[$currentSection][$keyName])")
                $writtenKeys[$currentSection][$keyName] = $true
            } else {
                $result.Add($line)
            }
        } else {
            $result.Add($line)
        }
    }

    if ($currentSection -and $Sections.ContainsKey($currentSection)) {
        foreach ($k in $Sections[$currentSection].Keys) {
            if (-not $writtenKeys[$currentSection].ContainsKey($k)) {
                $result.Add("$k $($Sections[$currentSection][$k])")
                $writtenKeys[$currentSection][$k] = $true
            }
        }
    }

    foreach ($sec in $Sections.Keys) {
        if (-not $seenSections.ContainsKey($sec)) {
            if ($result.Count -gt 0 -and $result[$result.Count - 1] -ne "") {
                $result.Add("")
            }
            $result.Add("[$sec]")
            foreach ($k in $Sections[$sec].Keys) {
                $result.Add("$k $($Sections[$sec][$k])")
            }
        }
    }

    $result | Set-Content -Path $CfgPath -Encoding UTF8
}

Write-Host "==================================================================" -ForegroundColor Cyan
Write-Host " Instalador / Reparador: Mixxx + Hercules DJControl Instinct P8" -ForegroundColor Cyan
Write-Host "==================================================================" -ForegroundColor Cyan

if (-not $AutoYes) {
    $confirmed = Show-ConfirmDialog `
        -Title "Instalar o Reparar - Hercules DJControl Instinct P8" `
        -Message "¿Deseas instalar o reparar automáticamente Mixxx, el mapeo MIDI y el sonido WASAPI para tu Hercules DJControl Instinct P8?"
    if (-not $confirmed) {
        Write-Host "Operación cancelada por el usuario." -ForegroundColor Yellow
        exit 0
    }
}

$winget = Get-Command winget -ErrorAction SilentlyContinue

# 1. Cerrar Mixxx si está abierto
$mixxxProc = Get-Process -Name "mixxx" -ErrorAction SilentlyContinue
if ($mixxxProc) {
    Write-Host "[1/6] Cerrando Mixxx para aplicar la configuración..." -ForegroundColor Yellow
    $mixxxProc | Stop-Process -Force
    Start-Sleep -Seconds 2
} else {
    Write-Host "[1/6] Procesos de Mixxx en ejecución... OK (cerrado)" -ForegroundColor Gray
}

# 2. Comprobar / Instalar Visual C++ Redistributable x64 (requerido por Mixxx)
Write-Host "[2/6] Comprobando Microsoft Visual C++ Redistributable (x64)..." -ForegroundColor Cyan
$vcInstalled = (Test-Path "$env:SystemRoot\System32\vcruntime140.dll") -and (Test-Path "$env:SystemRoot\System32\msvcp140.dll")
if ($vcInstalled) {
    Write-Host "  -> [OK] Visual C++ Redistributable x64 ya instalado." -ForegroundColor Green
} else {
    Write-Host "  -> No detectado. Instalando Visual C++ Redistributable x64..." -ForegroundColor Yellow
    $vcDone = $false
    if ($winget) {
        & winget install --id Microsoft.VCRedist.2015+.x64 --exact --accept-package-agreements --accept-source-agreements --disable-interactivity --silent
        if ($LASTEXITCODE -eq 0) { $vcDone = $true }
    }
    if (-not $vcDone) {
        $vcExe = Join-Path $env:TEMP "vc_redist.x64.exe"
        Invoke-WebRequest -Uri "https://aka.ms/vs/17/release/vc_redist.x64.exe" -OutFile $vcExe -UseBasicParsing -TimeoutSec 60
        $p = Start-Process -FilePath $vcExe -ArgumentList "/install /quiet /norestart" -Wait -PassThru
        Remove-Item $vcExe -Force -ErrorAction SilentlyContinue
        if ($p.ExitCode -ne 0 -and $p.ExitCode -ne 3010) {
            Show-ErrorDialog -Title "Error en Visual C++" -Message "No se pudo instalar Visual C++ Redistributable x64 (código $($p.ExitCode))."
            exit 1
        }
    }
    Write-Host "  -> [INSTALADO] Visual C++ Redistributable x64." -ForegroundColor Green
}

# 3. Comprobar / Instalar Mixxx (winget o descarga directa MSI)
Write-Host "[3/6] Comprobando instalación de Mixxx..." -ForegroundColor Cyan
$mixxxPaths = @(
    "$env:ProgramFiles\Mixxx\mixxx.exe",
    "${env:ProgramFiles(x86)}\Mixxx\mixxx.exe",
    "$env:LOCALAPPDATA\Programs\Mixxx\mixxx.exe"
)
$mixxxExe = $mixxxPaths | Where-Object { Test-Path $_ } | Select-Object -First 1
$mixxxHealthy = $false
if ($mixxxExe) {
    $mixxxDir = Split-Path -Parent $mixxxExe
    $mixxxHealthy = (Test-Path (Join-Path $mixxxDir "Qt6Core.dll")) -or (Test-Path (Join-Path $mixxxDir "Qt5Core.dll"))
}

if ($mixxxExe -and $mixxxHealthy) {
    Write-Host "  -> [OK] Mixxx ya instalado e íntegro en: $mixxxExe" -ForegroundColor Green
} else {
    if ($mixxxExe -and -not $mixxxHealthy) {
        Write-Host "  -> Instalación de Mixxx incompleta detectada. Reparando..." -ForegroundColor Yellow
    } else {
        Write-Host "  -> Mixxx no está instalado. Instalando automáticamente..." -ForegroundColor Yellow
    }
    $mixxxDone = $false
    if ($winget) {
        & winget install --id Mixxx.Mixxx --exact --accept-package-agreements --accept-source-agreements --disable-interactivity --silent
        if ($LASTEXITCODE -eq 0) { $mixxxDone = $true }
    }
    if (-not $mixxxDone) {
        Write-Host "  -> Usando descarga directa oficial de Mixxx (MSI)..." -ForegroundColor Yellow
        $msiPath = Join-Path $env:TEMP "mixxx-2.5.6-win64.msi"
        Invoke-WebRequest -Uri "https://downloads.mixxx.org/releases/2.5.6/mixxx-2.5.6-win64.msi" -OutFile $msiPath -UseBasicParsing -TimeoutSec 180
        $p = Start-Process -FilePath "msiexec.exe" -ArgumentList "/i `"$msiPath`" /qn /norestart" -Wait -PassThru
        Remove-Item $msiPath -Force -ErrorAction SilentlyContinue
        if ($p.ExitCode -ne 0 -and $p.ExitCode -ne 3010) {
            Show-ErrorDialog -Title "Error al instalar Mixxx" -Message "No se pudo instalar Mixxx (código $($p.ExitCode)). Descárgalo desde https://mixxx.org/download/"
            Start-Process "https://mixxx.org/download/"
            exit 1
        }
    }
    $mixxxExe = $mixxxPaths | Where-Object { Test-Path $_ } | Select-Object -First 1
    if (-not $mixxxExe) {
        Show-ErrorDialog -Title "Mixxx no encontrado" -Message "La instalación terminó pero no se encontró mixxx.exe."
        exit 1
    }
    Write-Host "  -> [INSTALADO] Mixxx en: $mixxxExe" -ForegroundColor Green
}

# 4. Instalar y verificar mapeo MIDI en %LOCALAPPDATA%\Mixxx\controllers
Write-Host "[4/6] Instalando y validando mapeo MIDI de Hercules DJControl Instinct P8..." -ForegroundColor Cyan
$scriptDir = if ($PSScriptRoot) { $PSScriptRoot } elseif ($MyInvocation.MyCommand.Path) { Split-Path -Parent $MyInvocation.MyCommand.Path } else { "" }
$sourceControllers = if ($scriptDir) { Join-Path $scriptDir "controllers" } else { "" }
$mixxxUserDir = Join-Path $env:LOCALAPPDATA "Mixxx"
$targetControllers = Join-Path $mixxxUserDir "controllers"
$rawBaseUrl = "https://raw.githubusercontent.com/sanjurjogon-crypto/hercules-instinct-p8-mixxx-installer/main/controllers"

if (-not (Test-Path $targetControllers)) {
    New-Item -ItemType Directory -Path $targetControllers -Force | Out-Null
}

$mappingFiles = @(
    "Hercules DJControl Instinct P8.midi.xml",
    "Hercules-DJControl-Instinct-P8-scripts.js"
)

foreach ($file in $mappingFiles) {
    $dst = Join-Path $targetControllers $file
    $src = if ($sourceControllers) { Join-Path $sourceControllers $file } else { "" }
    if ($src -and (Test-Path $src)) {
        Copy-Item -Path $src -Destination $dst -Force
        Write-Host "  -> [COPIADO] $file" -ForegroundColor Green
    } else {
        $url = "$rawBaseUrl/$([Uri]::EscapeDataString($file))"
        Invoke-WebRequest -Uri $url -OutFile $dst -UseBasicParsing -TimeoutSec 30
        Write-Host "  -> [DESCARGADO] $file" -ForegroundColor Green
    }

    if (-not (Test-Path $dst) -or (Get-Item $dst).Length -eq 0) {
        Show-ErrorDialog -Title "Error en mapeo" -Message "El archivo $file está vacío o no se pudo guardar en $dst."
        exit 1
    }
}

$xmlDst = Join-Path $targetControllers "Hercules DJControl Instinct P8.midi.xml"
try {
    [xml]$xmlCheck = Get-Content $xmlDst -Encoding UTF8
    $controlCount = $xmlCheck.MixxxControllerPreset.controller.controls.control.Count
    Write-Host "  -> [OK] Mapeo XML verificado ($controlCount controles)." -ForegroundColor Green
} catch {
    Show-ErrorDialog -Title "XML inválido" -Message "El archivo de mapeo MIDI descargado está dañado: $_"
    exit 1
}

# 5. Pre-configurar mixxx.cfg ([Controller] y [ControllerPreset] con formato Mixxx 'Clave Valor')
Write-Host "[5/6] Configurando mixxx.cfg ([Controller] y [ControllerPreset])..." -ForegroundColor Cyan
$mixxxCfgPath = Join-Path $mixxxUserDir "mixxx.cfg"
$xmlForwardPath = $xmlDst -replace '\\', '/'

$midiNames = Get-ConnectedMidiInNames
$detectedMidi = $midiNames | Where-Object { $_ -match "Instinct" -or $_ -match "Hercules" }

$candidateDeviceNames = @(
    "DJControl Instinct P8",
    "Hercules DJControl Instinct P8",
    "DJControl Instinct P8 MIDI",
    "DJ Control Instinct P8"
)
if ($detectedMidi) {
    $candidateDeviceNames = @($detectedMidi) + $candidateDeviceNames | Select-Object -Unique
    Write-Host "  -> [OK] Puerto MIDI detectado en Windows: $($detectedMidi -join ', ')" -ForegroundColor Green
}

$controllerSection = @{}
$presetSection = @{}
foreach ($devName in $candidateDeviceNames) {
    $sanitized = $devName.Replace(" ", "_").Replace("/", "_").Replace("\", "_")
    $controllerSection[$sanitized] = "1"
    $presetSection[$sanitized] = $xmlForwardPath
}

Set-MixxxCfgSection -CfgPath $mixxxCfgPath -Sections @{
    "Controller" = $controllerSection
    "ControllerPreset" = $presetSection
}
Write-Host "  -> [OK] Controlador y mapeo asignados automáticamente en mixxx.cfg" -ForegroundColor Green

# 6. Configurar audio (WASAPI 20 ms, evitando DirectSound a 5 ms que causa cortes)
Write-Host "[6/6] Configurando hardware de sonido (WASAPI)..." -ForegroundColor Cyan
$soundConfigPath = Join-Path $mixxxUserDir "soundconfig.xml"
if (Test-Path $soundConfigPath) {
    Copy-Item -Path $soundConfigPath -Destination "$soundConfigPath.bak" -Force
}

$p8Endpoint = Get-PnpDevice -Class AudioEndpoint -Status OK -ErrorAction SilentlyContinue | Where-Object {
    $_.InstanceId -match '\{0\.0\.0\.' -and ($_.FriendlyName -match "Instinct P8" -or $_.FriendlyName -match "DJControl Instinct")
} | Select-Object -First 1

$p8Sound = if ($p8Endpoint) {
    $p8Endpoint.FriendlyName
} else {
    $sd = Get-CimInstance Win32_SoundDevice -ErrorAction SilentlyContinue | Where-Object {
        $_.Name -match "Instinct P8" -or $_.Name -match "DJControl Instinct"
    } | Select-Object -First 1
    if ($sd) { $sd.Name } else { $null }
}

$p8Pnp = Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue | Where-Object {
    $_.FriendlyName -match "Instinct P8" -or $_.FriendlyName -match "DJControl Instinct"
}

if ($p8Sound) {
    $audioNameXml = [System.Security.SecurityElement]::Escape($p8Sound)
    $soundXml = @"
<!DOCTYPE SoundManagerConfig>
<SoundManagerConfig api="Windows WASAPI" deck_count="4" force_network_clock="0" latency="20" samplerate="44100" sync_buffers="2">
 <SoundDevice name="$audioNameXml">
  <output channel="0" channel_count="2" index="0" type="Master"/>
  <output channel="2" channel_count="2" index="0" type="Headphones"/>
 </SoundDevice>
</SoundManagerConfig>
"@
    $soundXml | Set-Content -Path $soundConfigPath -Encoding UTF8
    Write-Host "  -> [OK] Audio WASAPI 4 canales configurado para: $p8Sound (Master 1-2 / Auriculares 3-4)" -ForegroundColor Green
    $audioMsg = "Audio configurado automáticamente en WASAPI (4 canales) para '$p8Sound'."
} else {
    $soundXml = @"
<!DOCTYPE SoundManagerConfig>
<SoundManagerConfig api="Windows WASAPI" deck_count="4" force_network_clock="0" latency="20" samplerate="44100" sync_buffers="2">
</SoundManagerConfig>
"@
    $soundXml | Set-Content -Path $soundConfigPath -Encoding UTF8
    Write-Host "  -> [AVISO] La mesa no está conectada por USB ahora mismo. Se dejó WASAPI (20 ms) activado." -ForegroundColor Yellow
    $audioMsg = "Mesa no conectada ahora. Conéctala por USB y en Mixxx > Preferencias > Hardware de sonido elige 'Windows WASAPI' y 'DJControl Instinct P8' (Canales 1-2 Master, 3-4 Auriculares)."
}

$deviceMsg = if ($p8Pnp -or $detectedMidi) {
    "Mesa detectada por USB: $((@($p8Pnp.FriendlyName) + @($detectedMidi) | Where-Object { $_ } | Select-Object -Unique) -join ', ')"
} else {
    "Mesa no detectada por USB ahora (conéctala antes o al abrir Mixxx)."
}

# Iniciar Mixxx sin volcar logs internos en la consola de PowerShell
if ($mixxxExe -and (Test-Path $mixxxExe)) {
    Write-Host "`nIniciando Mixxx..." -ForegroundColor Cyan
    Start-Process -FilePath $mixxxExe -RedirectStandardOutput "NUL" -RedirectStandardError "NUL"
}

Show-InfoDialog `
    -Title "Instalación / Reparación completada" `
    -Message "¡Todo listo y reparado!`n`n- Visual C++ Redistributable x64: OK`n- Mixxx: OK`n- Mapeo Hercules DJControl Instinct P8: OK ($controlCount controles)`n- [Controller] + [ControllerPreset] en mixxx.cfg: OK (reparado)`n- $deviceMsg`n- $audioMsg"

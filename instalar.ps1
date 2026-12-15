param(
    [switch]$AutoYes
)

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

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

Write-Host "============================================================" -ForegroundColor Cyan
Write-Host " Instalador Automático: Mixxx + Hercules DJControl Instinct P8" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan

if (-not $AutoYes) {
    $confirmed = Show-ConfirmDialog `
        -Title "Instalador Hercules DJControl Instinct P8" `
        -Message "¿Deseas instalar y configurar automáticamente Mixxx con los controladores y el mapeo para tu Hercules DJControl Instinct P8?"
    if (-not $confirmed) {
        Write-Host "Instalación cancelada por el usuario." -ForegroundColor Yellow
        exit 0
    }
}

# 1. Cerrar Mixxx si está abierto para evitar sobrescribir configuración
$mixxxProc = Get-Process -Name "mixxx" -ErrorAction SilentlyContinue
if ($mixxxProc) {
    Write-Host "[1/5] Cerrando Mixxx para aplicar la configuración..." -ForegroundColor Yellow
    $mixxxProc | Stop-Process -Force
    Start-Sleep -Seconds 2
} else {
    Write-Host "[1/5] Verificando procesos en ejecución... OK" -ForegroundColor Gray
}

# 2. Comprobar / Instalar Mixxx
Write-Host "[2/5] Verificando instalación de Mixxx..." -ForegroundColor Cyan
$mixxxPaths = @(
    "$env:ProgramFiles\Mixxx\mixxx.exe",
    "${env:ProgramFiles(x86)}\Mixxx\mixxx.exe",
    "$env:LOCALAPPDATA\Programs\Mixxx\mixxx.exe"
)
$mixxxExe = $mixxxPaths | Where-Object { Test-Path $_ } | Select-Object -First 1

if (-not $mixxxExe) {
    Write-Host "Mixxx no está instalado. Instalando automáticamente con winget..." -ForegroundColor Yellow
    $winget = Get-Command winget -ErrorAction SilentlyContinue
    if ($winget) {
        & winget install --id Mixxx.Mixxx --exact --accept-package-agreements --accept-source-agreements --disable-interactivity --silent
        if ($LASTEXITCODE -ne 0) {
            Show-ErrorDialog -Title "Error al instalar Mixxx" -Message "No se pudo instalar Mixxx automáticamente con winget (código $LASTEXITCODE). Descárgalo manualmente desde https://mixxx.org/download/ y vuelve a ejecutar este instalador."
            Start-Process "https://mixxx.org/download/"
            exit 1
        }
        $mixxxExe = $mixxxPaths | Where-Object { Test-Path $_ } | Select-Object -First 1
    } else {
        Show-ErrorDialog -Title "winget no disponible" -Message "Mixxx no está instalado y winget no está disponible en este equipo. Se abrirá la página oficial de descarga; instálalo y vuelve a ejecutar este instalador."
        Start-Process "https://mixxx.org/download/"
        exit 1
    }
} else {
    Write-Host "Mixxx ya está instalado en: $mixxxExe" -ForegroundColor Green
}

# 3. Instalar archivos del mapeo MIDI en %LOCALAPPDATA%\Mixxx\controllers
Write-Host "[3/5] Instalando mapeo MIDI de Hercules DJControl Instinct P8..." -ForegroundColor Cyan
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
        Write-Host "  -> Copiado: $file" -ForegroundColor Green
    } else {
        $url = "$rawBaseUrl/$([Uri]::EscapeDataString($file))"
        Invoke-WebRequest -Uri $url -OutFile $dst -UseBasicParsing -TimeoutSec 30
        Write-Host "  -> Descargado desde GitHub: $file" -ForegroundColor Green
    }
}

# 4. Pre-configurar mixxx.cfg para habilitar el controlador automáticamente
Write-Host "[4/5] Configurando Mixxx (mixxx.cfg)..." -ForegroundColor Cyan
$mixxxCfgPath = Join-Path $mixxxUserDir "mixxx.cfg"
if (Test-Path $mixxxCfgPath) {
    Copy-Item -Path $mixxxCfgPath -Destination "$mixxxCfgPath.bak" -Force
    $cfgLines = Get-Content -Path $mixxxCfgPath -Encoding UTF8
} else {
    $cfgLines = @()
}

$controllerKeys = @{
    "DJControl_Instinct_P8" = "1"
    "Hercules_DJControl_Instinct_P8" = "1"
}

$newLines = New-Object System.Collections.Generic.List[string]
$inControllerSection = $false
$foundControllerSection = $false
$keysWritten = @{}

foreach ($line in $cfgLines) {
    if ($line -match '^\[(.+)\]\s*$') {
        if ($inControllerSection) {
            foreach ($k in $controllerKeys.Keys) {
                if (-not $keysWritten.ContainsKey($k)) {
                    $newLines.Add("$k=$($controllerKeys[$k])")
                    $keysWritten[$k] = $true
                }
            }
        }
        $inControllerSection = ($matches[1] -eq "Controller")
        if ($inControllerSection) { $foundControllerSection = $true }
        $newLines.Add($line)
    } elseif ($inControllerSection -and $line -match '^([^=]+)=') {
        $keyName = $matches[1].Trim()
        if ($controllerKeys.ContainsKey($keyName)) {
            $newLines.Add("$keyName=$($controllerKeys[$keyName])")
            $keysWritten[$keyName] = $true
        } else {
            $newLines.Add($line)
        }
    } else {
        $newLines.Add($line)
    }
}

if ($inControllerSection) {
    foreach ($k in $controllerKeys.Keys) {
        if (-not $keysWritten.ContainsKey($k)) {
            $newLines.Add("$k=$($controllerKeys[$k])")
            $keysWritten[$k] = $true
        }
    }
}

if (-not $foundControllerSection) {
    if ($newLines.Count -gt 0) { $newLines.Add("") }
    $newLines.Add("[Controller]")
    foreach ($k in $controllerKeys.Keys) {
        $newLines.Add("$k=$($controllerKeys[$k])")
    }
}

$newLines | Set-Content -Path $mixxxCfgPath -Encoding UTF8
Write-Host "  -> Controlador pre-habilitado en mixxx.cfg" -ForegroundColor Green

# 5. Verificar si la mesa Hercules está conectada en Windows
Write-Host "[5/5] Comprobando dispositivo USB Hercules DJControl Instinct P8..." -ForegroundColor Cyan
$p8Device = Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue | Where-Object {
    $_.FriendlyName -match "Instinct P8" -or $_.FriendlyName -match "DJControl Instinct"
}

if ($p8Device) {
    Write-Host "  -> ¡Mesa detectada en Windows!: $($p8Device.FriendlyName -join ', ')" -ForegroundColor Green
} else {
    Write-Host "  -> La mesa no está conectada en este momento (Windows 10/11 la reconocerá automáticamente al conectarla por USB)." -ForegroundColor Yellow
}

# Iniciar Mixxx sin volcar logs internos en la consola de PowerShell
if ($mixxxExe -and (Test-Path $mixxxExe)) {
    Write-Host "`nIniciando Mixxx..." -ForegroundColor Cyan
    Start-Process -FilePath $mixxxExe -RedirectStandardOutput "NUL" -RedirectStandardError "NUL"
}

Show-InfoDialog `
    -Title "Instalación completada" `
    -Message "¡Todo listo! Mixxx y el mapeo de Hercules DJControl Instinct P8 se han instalado y configurado correctamente.`n`nSi aún no lo hiciste, conecta tu mesa por USB. En Preferencias > Hardware de sonido de Mixxx selecciona 'DJControl Instinct P8' (Canales 1-2 Master y 3-4 Auriculares)."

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

Write-Host "==================================================================" -ForegroundColor Cyan
Write-Host " Instalador Automático: Mixxx + Hercules DJControl Instinct P8" -ForegroundColor Cyan
Write-Host "==================================================================" -ForegroundColor Cyan

if (-not $AutoYes) {
    $confirmed = Show-ConfirmDialog `
        -Title "Instalador Hercules DJControl Instinct P8" `
        -Message "¿Deseas comprobar e instalar automáticamente todo lo necesario (dependencias, Mixxx, mapeo MIDI y configuración) para tu Hercules DJControl Instinct P8?"
    if (-not $confirmed) {
        Write-Host "Instalación cancelada por el usuario." -ForegroundColor Yellow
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

if ($mixxxExe) {
    Write-Host "  -> [OK] Mixxx ya instalado en: $mixxxExe" -ForegroundColor Green
} else {
    Write-Host "  -> Mixxx no está instalado. Instalando automáticamente..." -ForegroundColor Yellow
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

try {
    [xml]$xmlCheck = Get-Content (Join-Path $targetControllers "Hercules DJControl Instinct P8.midi.xml") -Encoding UTF8
    $controlCount = $xmlCheck.MixxxControllerPreset.controller.controls.control.Count
    Write-Host "  -> [OK] Mapeo XML verificado ($controlCount controles)." -ForegroundColor Green
} catch {
    Show-ErrorDialog -Title "XML inválido" -Message "El archivo de mapeo MIDI descargado está dañado: $_"
    exit 1
}

# 5. Pre-configurar mixxx.cfg para habilitar el controlador automáticamente
Write-Host "[5/6] Configurando mixxx.cfg..." -ForegroundColor Cyan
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
Write-Host "  -> [OK] Controlador pre-habilitado en mixxx.cfg" -ForegroundColor Green

# 6. Comprobar mesa USB y drivers Hercules
Write-Host "[6/6] Comprobando mesa USB y controladores de audio..." -ForegroundColor Cyan
$p8Device = Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue | Where-Object {
    $_.FriendlyName -match "Instinct P8" -or $_.FriendlyName -match "DJControl Instinct"
}
$herculesDriver = Get-CimInstance Win32_PnPSignedDriver -ErrorAction SilentlyContinue | Where-Object {
    $_.Manufacturer -match "Guillemot|Hercules" -or $_.DeviceName -match "Instinct P8"
}

$deviceMsg = if ($p8Device) {
    Write-Host "  -> [OK] Mesa detectada: $($p8Device.FriendlyName -join ', ')" -ForegroundColor Green
    "Mesa detectada por USB: $($p8Device.FriendlyName -join ', ')"
} else {
    Write-Host "  -> [AVISO] Mesa no conectada ahora (conéctala por USB al abrir Mixxx)." -ForegroundColor Yellow
    "Mesa no conectada ahora (conéctala por USB cuando quieras usarla)."
}

if ($herculesDriver) {
    Write-Host "  -> [OK] Driver Hercules/USB Audio detectado." -ForegroundColor Green
} else {
    Write-Host "  -> [INFO] Usando driver nativo USB Audio/MIDI de Windows 10/11 (funcional sin descargas extra)." -ForegroundColor Gray
}

# Iniciar Mixxx sin volcar logs internos en la consola de PowerShell
if ($mixxxExe -and (Test-Path $mixxxExe)) {
    Write-Host "`nIniciando Mixxx..." -ForegroundColor Cyan
    Start-Process -FilePath $mixxxExe -RedirectStandardOutput "NUL" -RedirectStandardError "NUL"
}

Show-InfoDialog `
    -Title "Instalación completada" `
    -Message "¡Todo listo!`n`n- Visual C++ Redistributable x64: OK`n- Mixxx: OK`n- Mapeo Hercules DJControl Instinct P8: OK ($controlCount controles)`n- $deviceMsg`n`nEn Mixxx > Preferencias > Hardware de sonido selecciona 'DJControl Instinct P8' (Canales 1-2 Master y 3-4 Auriculares)."

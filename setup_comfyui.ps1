# =============================================================================
# ComfyUI Video Generation Setup - RTX 4060 Laptop 8GB (Windows)
# Run this script from an elevated PowerShell window (Run as Administrator)
# Usage: .\setup_comfyui.ps1
# =============================================================================

$ErrorActionPreference = "Stop"

# --- Config -------------------------------------------------------------------
# Installing OUTSIDE OneDrive to avoid syncing 10s of GBs of model files
$INSTALL_ROOT = "C:\AI\ComfyUI"
$COMFYUI_REPO  = "https://github.com/comfyanonymous/ComfyUI.git"
$MANAGER_REPO  = "https://github.com/ltdrdata/ComfyUI-Manager.git"
$WAN_NODES     = "https://github.com/kijai/ComfyUI-WanVideoWrapper.git"
$LTX_NODES     = "https://github.com/Lightricks/ComfyUI-LTXVideo.git"
$VIDHELPER     = "https://github.com/Kosinkadink/ComfyUI-VideoHelperSuite.git"
$GGUF_NODES    = "https://github.com/city96/ComfyUI-GGUF.git"

Write-Host "`n========================================================" -ForegroundColor Cyan
Write-Host "  ComfyUI Video Setup - RTX 4060 Laptop 8GB"          -ForegroundColor Cyan
Write-Host "========================================================`n" -ForegroundColor Cyan

# =============================================================================
# STEP 1 - Prerequisites check
# =============================================================================
Write-Host "[1/6] Checking prerequisites..." -ForegroundColor Yellow

# Python
try {
    $pyVersion = python --version 2>&1
    if ($pyVersion -match "Python (3\.(10|11))") {
        Write-Host "  OK  Python: $pyVersion" -ForegroundColor Green
    } else {
        Write-Warning "  Python $pyVersion found - recommend 3.10 or 3.11 for best compatibility."
        Write-Warning "  Download: https://www.python.org/downloads/release/python-31011/"
    }
} catch {
    Write-Error "  Python not found. Install Python 3.10 or 3.11 from python.org and re-run."
}

# Git
try {
    $gitVersion = git --version 2>&1
    Write-Host "  OK  Git: $gitVersion" -ForegroundColor Green
} catch {
    Write-Error "  Git not found. Install from https://git-scm.com/download/win and re-run."
}

# CUDA / NVIDIA driver
try {
    $nvidiaSmi = nvidia-smi --query-gpu=name,memory.total,driver_version --format=csv,noheader 2>&1
    Write-Host "  OK  GPU: $nvidiaSmi" -ForegroundColor Green
} catch {
    Write-Warning "  nvidia-smi not found - ensure NVIDIA drivers are installed."
    Write-Warning "  Download: https://www.nvidia.com/drivers"
}

# 7-Zip (optional but useful)
$sevenZip = Get-Command "7z" -ErrorAction SilentlyContinue
if ($sevenZip) {
    Write-Host "  OK  7-Zip found" -ForegroundColor Green
} else {
    Write-Host "  NOTE 7-Zip not in PATH (optional). Get it at https://www.7-zip.org/" -ForegroundColor Gray
}

# ffmpeg (needed for video export)
$ffmpegCheck = Get-Command "ffmpeg" -ErrorAction SilentlyContinue
if ($ffmpegCheck) {
    Write-Host "  OK  ffmpeg found" -ForegroundColor Green
} else {
    Write-Host "  MISSING ffmpeg - video export will fail without it." -ForegroundColor Red
    Write-Host "          Install via winget: winget install Gyan.FFmpeg" -ForegroundColor Yellow
    $installFfmpeg = Read-Host "  Install ffmpeg now via winget? [y/N]"
    if ($installFfmpeg -eq "y") {
        winget install Gyan.FFmpeg --accept-source-agreements --accept-package-agreements
    }
}

# =============================================================================
# STEP 2 - Clone ComfyUI
# =============================================================================
Write-Host "`n[2/6] Installing ComfyUI to $INSTALL_ROOT..." -ForegroundColor Yellow

if (Test-Path "$INSTALL_ROOT\.git") {
    Write-Host "  ComfyUI already cloned - pulling latest..." -ForegroundColor Gray
    Push-Location $INSTALL_ROOT
    git pull
    Pop-Location
} else {
    New-Item -ItemType Directory -Force -Path (Split-Path $INSTALL_ROOT) | Out-Null
    git clone $COMFYUI_REPO $INSTALL_ROOT
    Write-Host "  Cloned ComfyUI to $INSTALL_ROOT" -ForegroundColor Green
}

# Create Python venv inside ComfyUI
Push-Location $INSTALL_ROOT
if (-not (Test-Path "venv\Scripts\activate.ps1")) {
    Write-Host "  Creating Python virtual environment..." -ForegroundColor Gray
    python -m venv venv
}

# Activate venv and install dependencies
Write-Host "  Installing PyTorch (CUDA 12.1) + ComfyUI deps..." -ForegroundColor Gray
& "venv\Scripts\python.exe" -m pip install --upgrade pip | Out-Null
& "venv\Scripts\pip.exe" install torch torchvision torchaudio `
    --index-url https://download.pytorch.org/whl/cu121 --quiet
& "venv\Scripts\pip.exe" install -r requirements.txt --quiet
# Pin kornia to 0.7.3 - newer versions break ComfyUI-LTXVideo (missing 'pad' import)
& "venv\Scripts\pip.exe" install "kornia==0.7.3" --quiet
Write-Host "  PyTorch + base deps installed" -ForegroundColor Green
Pop-Location

# =============================================================================
# STEP 3 - Install custom nodes
# =============================================================================
Write-Host "`n[3/6] Installing custom nodes..." -ForegroundColor Yellow

$customNodesDir = "$INSTALL_ROOT\custom_nodes"
New-Item -ItemType Directory -Force -Path $customNodesDir | Out-Null

function Install-CustomNode {
    param([string]$repo, [string]$label)
    $folderName = ($repo -split "/")[-1] -replace "\.git$", ""
    $dest = "$customNodesDir\$folderName"
    if (Test-Path "$dest\.git") {
        Write-Host "  Already installed: $label - pulling latest..." -ForegroundColor Gray
        Push-Location $dest; git pull; Pop-Location
    } else {
        Write-Host "  Cloning $label..." -ForegroundColor Gray
        git clone $repo $dest
    }
    # Install node-specific requirements if present
    if (Test-Path "$dest\requirements.txt") {
        & "$INSTALL_ROOT\venv\Scripts\pip.exe" install -r "$dest\requirements.txt" --quiet
    }
    Write-Host "  OK  $label" -ForegroundColor Green
}

Install-CustomNode $MANAGER_REPO  "ComfyUI-Manager"
Install-CustomNode $WAN_NODES     "ComfyUI-WanVideoWrapper (Wan 2.1)"
Install-CustomNode $LTX_NODES     "ComfyUI-LTXVideo"
Install-CustomNode $VIDHELPER     "ComfyUI-VideoHelperSuite"
Install-CustomNode $GGUF_NODES    "ComfyUI-GGUF (GGUF model support)"

# =============================================================================
# STEP 4 - Create model directories
# =============================================================================
Write-Host "`n[4/6] Creating model directory structure..." -ForegroundColor Yellow

$modelDirs = @(
    "$INSTALL_ROOT\models\checkpoints",
    "$INSTALL_ROOT\models\vae",
    "$INSTALL_ROOT\models\clip",
    "$INSTALL_ROOT\models\unet",
    "$INSTALL_ROOT\models\diffusion_models",
    "$INSTALL_ROOT\models\text_encoders",
    "$INSTALL_ROOT\models\loras",
    "$INSTALL_ROOT\models\upscale_models",
    "$INSTALL_ROOT\output",
    "$INSTALL_ROOT\input"
)
foreach ($dir in $modelDirs) {
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
}
Write-Host "  Directory structure created" -ForegroundColor Green

# =============================================================================
# STEP 5 - Copy workflow files from this workspace
# =============================================================================
Write-Host "`n[5/5] Copying workflow files..." -ForegroundColor Yellow

$workflowSrc = "$PSScriptRoot\workflows"
$workflowDst = "$INSTALL_ROOT\user\default\workflows"
New-Item -ItemType Directory -Force -Path $workflowDst | Out-Null

if (Test-Path $workflowSrc) {
    Copy-Item "$workflowSrc\*.json" -Destination $workflowDst -Force
    Write-Host "  Workflows copied to $workflowDst" -ForegroundColor Green
} else {
    Write-Host "  No workflows folder found in script directory - skipping" -ForegroundColor Gray
}

# =============================================================================
# Summary
# =============================================================================
Write-Host "`n========================================================" -ForegroundColor Cyan
Write-Host "  Setup complete!" -ForegroundColor Green
Write-Host "========================================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "  Next step: run .\download_models_auto.ps1 to fetch all models" -ForegroundColor White
Write-Host "  Then:      .\start_comfyui.ps1 to launch the UI"      -ForegroundColor White
Write-Host ""
Write-Host "  ComfyUI installed at: $INSTALL_ROOT" -ForegroundColor Gray
Write-Host "  Open browser at:      http://127.0.0.1:8188" -ForegroundColor Gray
Write-Host ""


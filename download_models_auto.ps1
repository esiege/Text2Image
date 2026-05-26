# =============================================================================
# Unattended model downloader - runs with no prompts
# Downloads: LTX Video 0.9.7 + Wan 2.1 T2V 1.3B + T5 encoder + upscaler
# Total: ~12 GB  |  Run after setup_comfyui.ps1 completes
# =============================================================================

$ErrorActionPreference = "Stop"
$INSTALL_ROOT = "C:\AI\ComfyUI"

$env:PATH = [System.Environment]::GetEnvironmentVariable("PATH","Machine") + ";" +
            [System.Environment]::GetEnvironmentVariable("PATH","User")

if (-not (Test-Path "$INSTALL_ROOT\main.py")) {
    Write-Error "ComfyUI not found at $INSTALL_ROOT - run setup_comfyui.ps1 first."
    exit 1
}

# Use the venv pip/python for hf_hub install
$PIP = "$INSTALL_ROOT\venv\Scripts\pip.exe"
$PYTHON = "$INSTALL_ROOT\venv\Scripts\python.exe"

Write-Host ""
Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host "  Model Downloader (unattended) - RTX 4060 Laptop 8GB"    -ForegroundColor Cyan
Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host ""

# Install huggingface_hub into the venv for reliable large-file downloads
Write-Host "[prep] Installing huggingface_hub..." -ForegroundColor Yellow
& $PIP install huggingface_hub --quiet
Write-Host "  OK" -ForegroundColor Green

# ---------------------------------------------------------------------------
# Download helper via hf_hub cache (handles resume, retries, redirects)
# Downloads to HF cache first, then copies to exact destination path
# ---------------------------------------------------------------------------
function Download-HF {
    param(
        [string]$Repo,
        [string]$RepoType = "model",
        [string]$Filename,
        [string]$Dest,
        [string]$Label
    )
    if (Test-Path $Dest) {
        $size = [math]::Round((Get-Item $Dest).Length / 1GB, 2)
        Write-Host "  SKIP  $Label (exists, $size GB)" -ForegroundColor Gray
        return
    }
    New-Item -ItemType Directory -Force -Path (Split-Path $Dest) | Out-Null
    Write-Host "  GET   $Label ..." -ForegroundColor Yellow
    & $PYTHON -c @"
import os, shutil, time
from huggingface_hub import hf_hub_download

os.environ['HF_HUB_DOWNLOAD_TIMEOUT'] = '30'

for attempt in range(20):
    try:
        tmp = hf_hub_download(
            repo_id='$Repo',
            filename='$Filename',
            repo_type='$RepoType'
        )
        shutil.copy2(tmp, r'$Dest')
        print('done')
        break
    except Exception as e:
        print(f'Attempt {attempt+1}/20 failed: {e}', flush=True)
        if attempt < 19:
            time.sleep(5)
else:
    raise RuntimeError('All 20 download attempts failed')
"@
    if ($LASTEXITCODE -ne 0) { Write-Warning "  WARN: download may have failed for $Label" }
    else {
        $size = [math]::Round((Get-Item $Dest).Length / 1GB, 2)
        Write-Host "  OK    $Label ($size GB)" -ForegroundColor Green
    }
}

# ---------------------------------------------------------------------------
# LTX Video 0.9.8 distilled FP8  (~3.1 GB)
# "distilled" = 4-8 steps, 3-4x faster than non-distilled
# FP8 = smallest VRAM footprint, ~5 GB peak on 8GB card
# ---------------------------------------------------------------------------
Write-Host ""
Write-Host "[1/5] LTX Video 0.9.8 distilled-fp8" -ForegroundColor Cyan

Download-HF `
    -Repo     "Lightricks/LTX-Video" `
    -Filename "ltxv-2b-0.9.8-distilled-fp8.safetensors" `
    -Dest     "$INSTALL_ROOT\models\checkpoints\ltxv-2b-0.9.8-distilled-fp8.safetensors" `
    -Label    "LTX Video 0.9.8 distilled FP8"

# LTX VAE
Download-HF `
    -Repo     "Lightricks/LTX-Video" `
    -Filename "vae/diffusion_pytorch_model.safetensors" `
    -Dest     "$INSTALL_ROOT\models\vae\ltx-video-vae.safetensors" `
    -Label    "LTX Video VAE"

# T5-XXL text encoder GGUF Q8 for LTX (~4.5 GB)
Write-Host ""
Write-Host "[2/5] T5-XXL encoder Q8 (for LTX Video)" -ForegroundColor Cyan

Download-HF `
    -Repo     "city96/t5-v1_1-xxl-encoder-gguf" `
    -Filename "t5-v1_1-xxl-encoder-Q8_0.gguf" `
    -Dest     "$INSTALL_ROOT\models\text_encoders\t5-v1_1-xxl-encoder-Q8_0.gguf" `
    -Label    "T5-XXL Q8 encoder"

# ---------------------------------------------------------------------------
# UMT5-XXL encoder Q8 for Wan (~4.5 GB)
# NOTE: Wan uses UMT5, not standard T5 - they are different models
# ---------------------------------------------------------------------------
Write-Host ""
Write-Host "[3/5] UMT5-XXL encoder Q8 (for Wan)" -ForegroundColor Cyan

Download-HF `
    -Repo     "city96/umt5-xxl-encoder-gguf" `
    -Filename "umt5-xxl-encoder-Q8_0.gguf" `
    -Dest     "$INSTALL_ROOT\models\text_encoders\umt5-xxl-encoder-Q8_0.gguf" `
    -Label    "UMT5-XXL Q8 encoder (Wan)"

# ---------------------------------------------------------------------------
# Wan 2.1 T2V 1.3B GGUF Q8  (~1.5 GB)
# ---------------------------------------------------------------------------
Write-Host ""
Write-Host "[4/5] Wan 2.1 T2V 1.3B" -ForegroundColor Cyan

Download-HF `
    -Repo     "samuelchristlie/Wan2.1-T2V-1.3B-GGUF" `
    -Filename "Wan2.1-T2V-1.3B-Q8_0.gguf" `
    -Dest     "$INSTALL_ROOT\models\diffusion_models\Wan2.1-T2V-1.3B-Q8_0.gguf" `
    -Label    "Wan 2.1 T2V 1.3B Q8"

Download-HF `
    -Repo     "Wan-AI/Wan2.1-T2V-1.3B" `
    -Filename "Wan2.1_VAE.pth" `
    -Dest     "$INSTALL_ROOT\models\vae\Wan2.1_VAE.pth" `
    -Label    "Wan 2.1 VAE"

# ---------------------------------------------------------------------------
# 4x-UltraSharp upscaler  (~67 MB)
# ---------------------------------------------------------------------------
Write-Host ""
Write-Host "[5/5] 4x-UltraSharp upscaler" -ForegroundColor Cyan

Download-HF `
    -Repo     "Phips/4xUltrasharpV2" `
    -Filename "4x-UltraSharp.pth" `
    -Dest     "$INSTALL_ROOT\models\upscale_models\4x-UltraSharp.pth" `
    -Label    "4x-UltraSharp ESRGAN"

# ---------------------------------------------------------------------------
# Verify
# ---------------------------------------------------------------------------
Write-Host ""
Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host "  Download summary" -ForegroundColor Cyan
Write-Host "==========================================================" -ForegroundColor Cyan

$expected = @(
    "$INSTALL_ROOT\models\checkpoints\ltxv-2b-0.9.8-distilled-fp8.safetensors",
    "$INSTALL_ROOT\models\vae\ltx-video-vae.safetensors",
    "$INSTALL_ROOT\models\text_encoders\t5-v1_1-xxl-encoder-Q8_0.gguf",
    "$INSTALL_ROOT\models\text_encoders\umt5-xxl-encoder-Q8_0.gguf",
    "$INSTALL_ROOT\models\diffusion_models\Wan2.1-T2V-1.3B-Q8_0.gguf",
    "$INSTALL_ROOT\models\vae\Wan2.1_VAE.pth",
    "$INSTALL_ROOT\models\upscale_models\4x-UltraSharp.pth"
)

$allOk = $true
foreach ($f in $expected) {
    if (Test-Path $f) {
        $sz = [math]::Round((Get-Item $f).Length / 1MB)
        Write-Host ("  OK    {0,-55} {1,6} MB" -f (Split-Path $f -Leaf), $sz) -ForegroundColor Green
    } else {
        Write-Host "  MISS  $(Split-Path $f -Leaf)" -ForegroundColor Red
        $allOk = $false
    }
}

Write-Host ""
if ($allOk) {
    Write-Host "  All models present. Ready to launch!" -ForegroundColor Green
    Write-Host ""
    Write-Host "  Run: .\start_comfyui.ps1" -ForegroundColor White
    Write-Host "  Then open: http://127.0.0.1:8188" -ForegroundColor Cyan
} else {
    Write-Host "  Some models missing - re-run this script to resume." -ForegroundColor Yellow
}
Write-Host ""

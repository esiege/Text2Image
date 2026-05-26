# =============================================================================
# Model Downloader — Sized for RTX 4060 Laptop 8GB VRAM
# Run AFTER setup_comfyui.ps1
#
# VRAM budget breakdown:
#   LTX Video 0.9.7  (T5 + VAE + UNet)  ~6.5 GB  ← primary, best quality/speed
#   Wan 2.1 T2V 1.3B GGUF Q8_0          ~1.5 GB  ← fast, great for shorts
#   Wan 2.1 T2V 14B  GGUF Q2_K          ~4.0 GB  ← optional, slower, needs offload
# =============================================================================

$ErrorActionPreference = "Stop"
$INSTALL_ROOT = "C:\AI\ComfyUI"

# Prefer HuggingFace CLI if available, else fall back to curl/wget
function Get-HfCli {
    return (Get-Command "huggingface-cli" -ErrorAction SilentlyContinue) -ne $null
}

function Download-File {
    param(
        [string]$Url,
        [string]$Dest,
        [string]$Label
    )
    if (Test-Path $Dest) {
        $size = (Get-Item $Dest).Length / 1GB
        Write-Host "  SKIP  $Label (already exists, $([math]::Round($size,2)) GB)" -ForegroundColor Gray
        return
    }
    Write-Host "  Downloading $Label..." -ForegroundColor Yellow
    Write-Host "    -> $Dest" -ForegroundColor Gray
    $tmpDest = "$Dest.tmp"
    try {
        # Use BITS for large files (resumable)
        Import-Module BitsTransfer -ErrorAction SilentlyContinue
        Start-BitsTransfer -Source $Url -Destination $tmpDest -DisplayName $Label
        Move-Item $tmpDest $Dest
        $size = (Get-Item $Dest).Length / 1GB
        Write-Host "  OK    $Label ($([math]::Round($size,2)) GB)" -ForegroundColor Green
    } catch {
        # Fallback to Invoke-WebRequest for smaller files
        Write-Host "  BITS failed, using WebRequest (no resume)..." -ForegroundColor Gray
        Invoke-WebRequest -Uri $Url -OutFile $Dest -UseBasicParsing
        Write-Host "  OK    $Label" -ForegroundColor Green
    }
}

Write-Host "`n========================================================" -ForegroundColor Cyan
Write-Host "  Model Downloader — RTX 4060 Laptop 8GB"              -ForegroundColor Cyan
Write-Host "========================================================`n" -ForegroundColor Cyan

# =============================================================================
# Menu
# =============================================================================
Write-Host "Select models to download:" -ForegroundColor White
Write-Host "  [1] LTX Video 0.9.8 distilled FP8 — RECOMMENDED (8 GB total, fits in 8GB)" -ForegroundColor Green
Write-Host "  [2] Wan 2.1 T2V 1.3B GGUF Q8 — Fast shorts (1.5 GB)" -ForegroundColor Green
Write-Host "  [3] Wan 2.1 T2V 14B GGUF Q2_K — Slow but higher detail (4 GB, needs offload)" -ForegroundColor Yellow
Write-Host "  [4] All recommended (1 + 2)" -ForegroundColor Cyan
Write-Host "  [5] All including 14B (1 + 2 + 3)" -ForegroundColor Gray
Write-Host ""
$choice = Read-Host "Enter choice [1-5]"

$downloadLTX  = $choice -in @("1","4","5")
$downloadWan1B = $choice -in @("2","4","5")
$downloadWan14B = $choice -in @("3","5")

# =============================================================================
# LTX Video 0.9.8 distilled FP8 models
# "distilled" = fewer steps needed (4-8 vs 20+), 3-4x faster
# FP8 = smallest VRAM footprint, ~5 GB peak on 8GB card
# =============================================================================
if ($downloadLTX) {
    Write-Host "`n--- LTX Video 0.9.8 distilled FP8 ---" -ForegroundColor Cyan

    # Main checkpoint (diffusion model only - VAE and text encoder are separate)
    Download-File `
        -Url  "https://huggingface.co/Lightricks/LTX-Video/resolve/main/ltxv-2b-0.9.8-distilled-fp8.safetensors" `
        -Dest "$INSTALL_ROOT\models\checkpoints\ltxv-2b-0.9.8-distilled-fp8.safetensors" `
        -Label "LTX Video 0.9.8 distilled FP8 (3.1 GB)"

    # VAE
    Download-File `
        -Url  "https://huggingface.co/Lightricks/LTX-Video/resolve/main/vae/diffusion_pytorch_model.safetensors" `
        -Dest "$INSTALL_ROOT\models\vae\ltx-video-vae.safetensors" `
        -Label "LTX Video VAE"

    # Text encoder — T5-XXL GGUF Q8 (used by LTX Video)
    Download-File `
        -Url  "https://huggingface.co/city96/t5-v1_1-xxl-encoder-gguf/resolve/main/t5-v1_1-xxl-encoder-Q8_0.gguf" `
        -Dest "$INSTALL_ROOT\models\text_encoders\t5-v1_1-xxl-encoder-Q8_0.gguf" `
        -Label "T5-XXL GGUF Q8 text encoder (4.5 GB)"

    Write-Host ""
    Write-Host "  LTX Video workflow: load ltx_video_t2v.json in ComfyUI" -ForegroundColor White
}

# =============================================================================
# Wan 2.1 T2V 1.3B GGUF
# =============================================================================
if ($downloadWan1B) {
    Write-Host "`n--- Wan 2.1 T2V 1.3B (GGUF Q8) ---" -ForegroundColor Cyan

    # Main model
    Download-File `
        -Url  "https://huggingface.co/samuelchristlie/Wan2.1-T2V-1.3B-GGUF/resolve/main/Wan2.1-T2V-1.3B-Q8_0.gguf" `
        -Dest "$INSTALL_ROOT\models\diffusion_models\Wan2.1-T2V-1.3B-Q8_0.gguf" `
        -Label "Wan 2.1 T2V 1.3B Q8 (1.4 GB)"

    # UMT5-XXL text encoder for Wan (NOTE: Wan uses UMT5, NOT standard T5 - different model)
    Download-File `
        -Url  "https://huggingface.co/city96/umt5-xxl-encoder-gguf/resolve/main/umt5-xxl-encoder-Q8_0.gguf" `
        -Dest "$INSTALL_ROOT\models\text_encoders\umt5-xxl-encoder-Q8_0.gguf" `
        -Label "UMT5-XXL GGUF Q8 text encoder for Wan (4.5 GB)"

    # Wan VAE
    Download-File `
        -Url  "https://huggingface.co/Wan-AI/Wan2.1-T2V-1.3B/resolve/main/Wan2.1_VAE.pth" `
        -Dest "$INSTALL_ROOT\models\vae\Wan2.1_VAE.pth" `
        -Label "Wan 2.1 VAE (420 MB)"

    Write-Host ""
    Write-Host "  Wan 1.3B workflow: load wan_t2v_1b.json in ComfyUI" -ForegroundColor White
}

# =============================================================================
# Wan 2.1 T2V 14B GGUF Q2_K (optional — slow on 8GB, needs CPU offload)
# =============================================================================
if ($downloadWan14B) {
    Write-Host "`n--- Wan 2.1 T2V 14B GGUF Q2_K (OPTIONAL / SLOW) ---" -ForegroundColor Yellow
    Write-Host "  WARNING: This model requires CPU offload on 8GB VRAM." -ForegroundColor Red
    Write-Host "  Expect ~3-8 min/second of video. For testing only." -ForegroundColor Red
    Write-Host ""
    $confirm = Read-Host "  Continue? [y/N]"
    if ($confirm -eq "y") {
        Download-File `
            -Url  "https://huggingface.co/city96/Wan2.1-T2V-14B-gguf/resolve/main/Wan2.1-T2V-14B-Q2_K.gguf" `
            -Dest "$INSTALL_ROOT\models\diffusion_models\Wan2.1-T2V-14B-Q2_K.gguf" `
            -Label "Wan 2.1 T2V 14B Q2_K (4.1 GB)"

        # Wan VAE (shared with 1.3B)
        if (-not (Test-Path "$INSTALL_ROOT\models\vae\Wan2.1_VAE.pth")) {
            Download-File `
                -Url  "https://huggingface.co/Wan-AI/Wan2.1-T2V-1.3B/resolve/main/Wan2.1_VAE.pth" `
                -Dest "$INSTALL_ROOT\models\vae\Wan2.1_VAE.pth" `
                -Label "Wan 2.1 VAE (420 MB)"
        }
    }
}

# =============================================================================
# Optional: ESRGAN upscaler for post-processing
# =============================================================================
Write-Host "`n--- Optional: 4x upscaler for post-processing ---" -ForegroundColor Cyan
$upscale = Read-Host "Download 4x-UltraSharp upscaler? (~67 MB) [y/N]"
if ($upscale -eq "y") {
    Download-File `
        -Url  "https://huggingface.co/Kim2091/4x-UltraSharp/resolve/main/4x-UltraSharp.pth" `
        -Dest "$INSTALL_ROOT\models\upscale_models\4x-UltraSharp.pth" `
        -Label "4x-UltraSharp ESRGAN"
}

# =============================================================================
# Summary
# =============================================================================
Write-Host "`n========================================================" -ForegroundColor Cyan
Write-Host "  Download complete!" -ForegroundColor Green
Write-Host "========================================================`n" -ForegroundColor Cyan

Write-Host "  Run .\start_comfyui.ps1 to launch, then open:" -ForegroundColor White
Write-Host "  http://127.0.0.1:8188" -ForegroundColor Cyan
Write-Host ""
Write-Host "  Load a workflow via ComfyUI > Load > select a .json from:" -ForegroundColor Gray
Write-Host "  $INSTALL_ROOT\user\default\workflows\" -ForegroundColor Gray
Write-Host ""
Write-Host "  CivitAI workflows: https://civitai.com/models?tag=video" -ForegroundColor Gray
Write-Host "  Wan workflows:     https://civitai.com/search/models?query=wanvideo" -ForegroundColor Gray
Write-Host "  LTX workflows:     https://civitai.com/search/models?query=ltxvideo" -ForegroundColor Gray

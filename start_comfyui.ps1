# =============================================================================
# Start ComfyUI - RTX 4060 Laptop 8GB (optimized launch flags)
# =============================================================================

$INSTALL_ROOT = "C:\AI\ComfyUI"

if (-not (Test-Path "$INSTALL_ROOT\main.py")) {
    Write-Error "ComfyUI not found at $INSTALL_ROOT - run setup_comfyui.ps1 first."
    exit 1
}

Push-Location $INSTALL_ROOT

Write-Host "Starting ComfyUI..." -ForegroundColor Cyan
Write-Host "Open browser at: http://127.0.0.1:8188" -ForegroundColor Green
Write-Host "(Press Ctrl+C to stop)" -ForegroundColor Gray
Write-Host ""

# Launch flags explained:
#   --fp8_e4m3fn-unet        : store UNet in fp8 - saves ~2GB vs fp16, negligible quality loss
#   --fp8_e4m3fn-text-enc    : T5 text encoder in fp8 - saves ~2GB
#   --lowvram                : aggressive VRAM offload to RAM between ops
#   --use-pytorch-cross-attention : avoids flash-attn install requirement
#   --preview-method latent2rgb  : cheap previews during sampling

& "venv\Scripts\python.exe" main.py `
    --fp8_e4m3fn-unet `
    --fp8_e4m3fn-text-enc `
    --lowvram `
    --use-pytorch-cross-attention `
    --preview-method latent2rgb `
    --output-directory "$INSTALL_ROOT\output" `
    --listen 127.0.0.1 `
    --port 8188

Pop-Location

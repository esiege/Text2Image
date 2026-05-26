# Local AI Video Generation — ComfyUI Setup

Local text-to-video pipeline using ComfyUI on Windows. Tuned for an **RTX 4060 Laptop 8GB** but works on any NVIDIA GPU with 8 GB+ VRAM.

## What's included

| Workflow | Model | VRAM | Speed | Quality |
|---|---|---|---|---|
| `ltx_video_t2v.json` | LTX Video 0.9.8 distilled FP8 | ~5 GB | Fast (4-8 steps) | Great |
| `wan_t2v_1b.json` | Wan 2.1 T2V 1.3B GGUF Q8 | ~3.5 GB | Fast | Good |

ComfyUI is installed to `C:\AI\ComfyUI` (outside OneDrive to avoid syncing large model files).

---

## Prerequisites

Install these before running the setup script:

| Tool | Version | Link |
|---|---|---|
| Python | **3.11.x** | https://www.python.org/downloads/release/python-31113/ |
| Git | Any recent | https://git-scm.com/download/win |
| NVIDIA Driver | 555+ (CUDA 12.x) | https://www.nvidia.com/drivers |
| FFmpeg | Any | `winget install Gyan.FFmpeg` |

> **Python note:** Use exactly 3.11. Use the installer, tick "Add to PATH", and do **not** install from the Microsoft Store (the Store version blocks scripts).

---

## Setup (one-time)

```powershell
# 1. Clone this repo
git clone <your-repo-url>
cd Text2Image

# 2. Install ComfyUI and all custom nodes (run as Administrator)
.\setup_comfyui.ps1

# 3. Download all models (~14 GB total, resumable)
.\download_models_auto.ps1

# 4. Launch
.\start_comfyui.ps1
```

Then open **http://127.0.0.1:8188** in your browser.

---

## Scripts

| Script | Purpose |
|---|---|
| `setup_comfyui.ps1` | One-time install: ComfyUI, venv, PyTorch, custom nodes, workflows |
| `download_models_auto.ps1` | Download all models unattended (~14 GB). Resumable. |
| `download_models.ps1` | Interactive model downloader — choose which models to get |
| `start_comfyui.ps1` | Launch ComfyUI with 8GB-optimized flags |

### What `setup_comfyui.ps1` installs

- **ComfyUI** (latest) at `C:\AI\ComfyUI`
- **PyTorch 2.5.1+cu121** (CUDA 12.1 build)
- **kornia 0.7.3** (pinned — newer versions break ComfyUI-LTXVideo)
- Custom nodes:
  - [ComfyUI-Manager](https://github.com/ltdrdata/ComfyUI-Manager)
  - [ComfyUI-WanVideoWrapper](https://github.com/kijai/ComfyUI-WanVideoWrapper)
  - [ComfyUI-LTXVideo](https://github.com/Lightricks/ComfyUI-LTXVideo)
  - [ComfyUI-VideoHelperSuite](https://github.com/Kosinkadink/ComfyUI-VideoHelperSuite)
  - [ComfyUI-GGUF](https://github.com/city96/ComfyUI-GGUF) — loads `.gguf` text encoders

### What `download_models_auto.ps1` downloads

| File | Destination | Size |
|---|---|---|
| `ltxv-2b-0.9.8-distilled-fp8.safetensors` | `models/checkpoints/` | ~3.1 GB |
| `ltx-video-vae.safetensors` | `models/vae/` | ~300 MB |
| `t5-v1_1-xxl-encoder-Q8_0.gguf` | `models/text_encoders/` | ~4.5 GB |
| `umt5-xxl-encoder-Q8_0.gguf` | `models/text_encoders/` | ~4.5 GB |
| `Wan2.1-T2V-1.3B-Q8_0.gguf` | `models/diffusion_models/` | ~1.4 GB |
| `Wan2.1_VAE.pth` | `models/vae/` | ~420 MB |
| `4x-UltraSharp.pth` *(optional)* | `models/upscale_models/` | ~67 MB |

---

## Launch flags (start_comfyui.ps1)

| Flag | Why |
|---|---|
| `--fp8_e4m3fn-unet` | Stores UNet weights in FP8 — saves ~2 GB VRAM vs FP16 |
| `--fp8_e4m3fn-text-enc` | T5 encoder in FP8 — saves another ~2 GB |
| `--lowvram` | Aggressively offloads layers to RAM between ops |
| `--use-pytorch-cross-attention` | Avoids needing flash-attn installed |
| `--preview-method latent2rgb` | Fast latent previews during sampling |

---

## Workflows

### LTX Video 0.9.8 — `ltx_video_t2v.json`

Text-to-video using the LTX 0.9.8 distilled model. 97 frames (~4s) at 768×512.

**Nodes used:**
- `CheckpointLoaderSimple` → loads diffusion model from `checkpoints/`
- `CLIPLoaderGGUF` (ComfyUI-GGUF) → T5-XXL text encoder, type `ltxv`
- `VAELoader` → LTX VAE
- `EmptyLTXVLatentVideo`, `LTXVScheduler`, `CFGGuider`, `SamplerCustomAdvanced`
- `VAEDecodeTiled` → `VHS_VideoCombine`

**Tips:**
- CFG 2.5–4.0 (very sensitive to high values)
- 20 steps works well; distilled model also runs at 4–8 steps
- Be descriptive in prompts — LTX follows them closely

### Wan 2.1 T2V 1.3B — `wan_t2v_1b.json`

Text-to-video using Wan 2.1 1.3B GGUF. 81 frames (~5s) at 832×480.

**Nodes used:**
- `WanVideoModelLoader` (ComfyUI-WanVideoWrapper) → from `diffusion_models/`
- `CLIPLoaderGGUF` (ComfyUI-GGUF) → UMT5-XXL encoder, type `wan`
- `WanVideoVAELoader`, `WanVideoTextEmbedBridge`, `WanVideoEmptyEmbeds`
- `WanVideoSampler` → `WanVideoDecode` → `VHS_VideoCombine`

**Tips:**
- CFG 6.0, shift 5.0, 25 steps
- `unipc` scheduler recommended for Wan
- Negative prompt has a big effect on quality

---

## Troubleshooting

**`Cannot import name 'pad' from kornia.geometry.transform.pyramid`**
→ Run: `C:\AI\ComfyUI\venv\Scripts\pip.exe install "kornia==0.7.3"`

**`CLIPLoaderGGUF` / UMT5 not showing in dropdown**
→ Make sure ComfyUI-GGUF is installed. Files go in `models/text_encoders/`.

**VRAM OOM during sampling**
→ Ensure `--lowvram` is in `start_comfyui.ps1`. Reduce frame count or resolution.

**`extra_model_paths.yaml` crashing ComfyUI on startup**
→ Delete `C:\AI\ComfyUI\extra_model_paths.yaml` (the setup script no longer creates it).

# Quick Start Guide

## Prerequisites

- Python 3.8+
- CUDA-capable GPU
- Conda (recommended)

## Installation Steps

### 1. Clone Repository

```bash
git clone <repository-url>
cd 3dgs
```

### 2. Install Core Dependencies

```bash
pip install -r requirements.txt
```

### 3. Install 3D Gaussian Splatting

```bash
# Clone 3DGS repository
git clone https://github.com/graphdeco-inria/gaussian-splatting.git
cd gaussian-splatting

# Follow their installation instructions
# Typically involves:
# - Installing CUDA dependencies
# - Compiling C++ extensions
# - Setting up conda environment
```

### 4. Install Nerfstudio (for COLMAP)

```bash
conda create -n nerfstudio python=3.10
conda activate nerfstudio
pip install nerfstudio
```

### 5. (Optional) Install Upscaling Tools

**For RealBasicVSR:**
```bash
git clone https://github.com/ckkelvinchan/RealBasicVSR.git
cd RealBasicVSR
pip install -r requirements.txt
# Download checkpoint to checkpoints/ directory
```

**For SwinIR:**
```bash
git clone https://github.com/JingyunLiang/SwinIR.git
cd SwinIR
pip install -r requirements.txt
# Download checkpoint to model_zoo/swinir/
```

**For SDX4:**
```bash
# Already included in requirements.txt
pip install diffusers transformers accelerate
```

## Update Script Paths

Edit the pipeline scripts to match your setup:

```bash
# In scripts/run_pipeline_*.sh
GAUSSIAN_SPLATTING_DIR="/path/to/gaussian-splatting"
CONVERT_TRANSFORMS_SCRIPT="/path/to/3dgs/convert_transforms.py"
```

## Running Your First Scene

### Example: Using RealBasicVSR Pipeline

1. **Prepare your scene:**
```bash
mkdir -p my_scene/images
# Copy your images to my_scene/images/
```

2. **Navigate to scene directory:**
```bash
cd my_scene
```

3. **Run the pipeline:**
```bash
/path/to/3dgs/scripts/run_pipeline_realbasicvsr.sh
```

4. **Wait for completion** (typically 30-60 minutes for training)

5. **Check results:**
```bash
ls /path/to/output/my_scene/
```

### Example: Processing Mip-NeRF 360 Scene

1. **Navigate to scene:**
```bash
cd /path/to/nerf_llff/360_v2/bicycle
```

2. **Run pipeline:**
```bash
/path/to/3dgs/scripts/run_800_training_all.sh
```

## Troubleshooting

### Script can't find 3DGS
- Update `GAUSSIAN_SPLATTING_DIR` in the script
- Ensure 3DGS is properly installed

### COLMAP fails
- Check that nerfstudio is installed
- Verify `ns-process-data` is in PATH
- Check image format and paths

### Environment not found
- Activate the required conda environment before running
- Or update environment names in scripts

### Out of memory
- Reduce image resolution
- Process fewer images at once

## Next Steps

- Read [README.md](README.md) for detailed documentation
- Check [SCRIPTS_OVERVIEW.md](SCRIPTS_OVERVIEW.md) for script details
- Review pipeline outputs and metrics


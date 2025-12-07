# Configuration Guide

This guide explains how to configure the scripts for your system.

## Quick Setup

### Option 1: Environment Variables (Recommended)

Set these before running scripts:

```bash
export GAUSSIAN_SPLATTING_DIR="/path/to/gaussian-splatting"
export REALBASICVSR_BASE_DIR="/path/to/RealBasicVSR"  # If using RealBasicVSR
export SWINIR_BASE_DIR="/path/to/SwinIR"  # If using SwinIR
export OUTPUT_BASE_DIR="./output"  # Optional, defaults provided in scripts
```

### Option 2: Edit Scripts Directly

Edit the configuration section in each script (around line 20-30):

```bash
# In scripts/run_pipeline_*.sh
GAUSSIAN_SPLATTING_DIR="${GAUSSIAN_SPLATTING_DIR:-/path/to/gaussian-splatting}"
# Change /path/to/gaussian-splatting to your actual path
```

## Required Paths

### All Scripts Need:

1. **GAUSSIAN_SPLATTING_DIR**
   - Path to your 3D Gaussian Splatting repository
   - Example: `/home/user/gaussian-splatting`
   - Must contain `train.py` and `render.py`

2. **CONVERT_TRANSFORMS_SCRIPT**
   - Automatically detected from repository structure
   - Should be: `<repo-root>/convert_transforms.py`
   - No configuration needed if repository structure is maintained

### Script-Specific Paths:

#### RealBasicVSR Pipeline (`run_pipeline_realbasicvsr.sh`)
- **REALBASICVSR_BASE_DIR**: Path to RealBasicVSR repository
- **OUTPUT_BASE_DIR**: Where to save results (default: `./output/realbasicvsr_output`)

#### SwinIR Pipeline (`run_pipeline_swinir.sh`)
- **SWINIR_BASE_DIR**: Path to SwinIR repository
- **OUTPUT_BASE_DIR**: Where to save results (default: `./output/swinir_output`)

#### SDX4 Pipeline (`run_pipeline.sh`)
- **OUTPUT_BASE_DIR**: Where to save results (default: `./output/sdx4_output`)

#### 360_v2 Pipeline (`run_800_training_all.sh`)
- **OUTPUT_BASE_DIR**: Where to save results (default: `./output/600_dow_output`)

## Verification

After configuration, verify paths are correct:

```bash
# Check if 3DGS is found
ls $GAUSSIAN_SPLATTING_DIR/train.py

# Check if convert_transforms.py is found
ls $(dirname $(dirname $(readlink -f scripts/run_pipeline.sh)))/convert_transforms.py

# Check upscaling tools (if using)
ls $REALBASICVSR_BASE_DIR  # For RealBasicVSR
ls $SWINIR_BASE_DIR  # For SwinIR
```

## Example Setup Script

Create a `setup_paths.sh` file:

```bash
#!/bin/bash
# Source this file before running scripts: source setup_paths.sh

export GAUSSIAN_SPLATTING_DIR="/home/user/gaussian-splatting"
export REALBASICVSR_BASE_DIR="/home/user/RealBasicVSR"
export SWINIR_BASE_DIR="/home/user/SwinIR"
export OUTPUT_BASE_DIR="./output"

echo "✅ Paths configured"
```

Then use it:
```bash
source setup_paths.sh
cd your_scene
../scripts/run_pipeline_realbasicvsr.sh
```

## Troubleshooting

### "convert_transforms.py not found"
- The script auto-detects this from repository structure
- Ensure you cloned the full repository
- Or set `CONVERT_TRANSFORMS_SCRIPT` environment variable

### "train.py not found"
- Set `GAUSSIAN_SPLATTING_DIR` to your 3DGS repository path
- Verify the path contains `train.py`

### "Upscaling tool not found"
- Set the appropriate `*_BASE_DIR` environment variable
- Or edit the script directly

### Output directory issues
- Scripts default to `./output/` subdirectories
- Set `OUTPUT_BASE_DIR` to use a custom location
- Ensure you have write permissions


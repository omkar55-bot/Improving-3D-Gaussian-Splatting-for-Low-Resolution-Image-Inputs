# Setup Instructions

## 1. Configure Paths

### Option A: Using Environment Variables (Recommended)

Create a `config.sh` file in the `scripts/` directory:

```bash
cd scripts
cp config.sh.example config.sh
# Edit config.sh with your paths
```

Then source it before running scripts:
```bash
source scripts/config.sh
./scripts/run_pipeline_realbasicvsr.sh
```

### Option B: Edit Scripts Directly

Update these variables in each pipeline script:

- `GAUSSIAN_SPLATTING_DIR` - Path to 3DGS repository
- `CONVERT_TRANSFORMS_SCRIPT` - Path to convert_transforms.py
- `OUTPUT_BASE_DIR` - Where to save outputs
- Upscaling tool paths (if using)

## 2. Set Up External Dependencies

### 3D Gaussian Splatting

```bash
git clone https://github.com/graphdeco-inria/gaussian-splatting.git
cd gaussian-splatting
# Follow their installation instructions
```

Update `GAUSSIAN_SPLATTING_DIR` in config.sh or scripts.

### Nerfstudio (for COLMAP)

```bash
conda create -n nerfstudio python=3.10
conda activate nerfstudio
pip install nerfstudio
```

### Upscaling Tools (Optional)

Choose one or more:

**RealBasicVSR:**
```bash
git clone https://github.com/ckkelvinchan/RealBasicVSR.git
cd RealBasicVSR
pip install -r requirements.txt
# Download checkpoint
```

**SwinIR:**
```bash
git clone https://github.com/JingyunLiang/SwinIR.git
cd SwinIR
pip install -r requirements.txt
# Download checkpoint
```

## 3. Test Installation

Run a quick test:

```bash
# Test convert_transforms.py
python convert_transforms.py --help

# Test scale.py
python -c "from scripts.scale import rescale_intrinsics; print('OK')"
```

## 4. Prepare Your First Scene

```bash
mkdir -p my_test_scene/images
# Copy a few test images to my_test_scene/images/
cd my_test_scene
```

## 5. Run Your First Pipeline

```bash
# Make sure paths are configured
source ../scripts/config.sh  # if using config.sh

# Run pipeline
../scripts/run_800_training_all.sh
```

## Troubleshooting

### Scripts can't find dependencies
- Check that all paths in config.sh are correct
- Verify external tools are installed
- Ensure conda environments are set up

### Permission denied
```bash
chmod +x scripts/*.sh
```

### Path issues
- Use absolute paths in config.sh
- Or use `$(cd ... && pwd)` for relative paths


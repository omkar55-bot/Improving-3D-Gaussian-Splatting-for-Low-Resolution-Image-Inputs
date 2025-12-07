# 3D Gaussian Splatting with Image Upscaling Pipeline

This repository contains scripts for processing images with various upscaling methods (RealBasicVSR, SwinIR, SDX4) and training 3D Gaussian Splatting (3DGS) models with improved camera poses obtained from high-resolution COLMAP processing.

> 📖 **Project Blog Post**: For detailed methodology, experiments, and results, see our [project blog](https://rajolu-vinay77.github.io/3DGS-Project-Blog/)

## Overview

The pipeline improves 3DGS training quality by:
1. **Upscaling images** using state-of-the-art super-resolution methods
2. **Running COLMAP** on upscaled images to get more accurate camera poses
3. **Converting and downscaling** camera intrinsics to match original image resolution
4. **Training 3DGS** with original resolution images but improved camera poses

## Methods

### Supported Upscaling Methods

1. **RealBasicVSR** - Video super-resolution model for temporal consistency
2. **SwinIR** - Image restoration transformer for single-image super-resolution
3. **SDX4** - Stable Diffusion X4 upscaling pipeline

### Pipeline Workflow

```
Original Images (e.g., 100x75)
    ↓
[Upscale] → High-res Images (e.g., 400x300)
    ↓
[COLMAP] → Camera Poses (high-res)
    ↓
[Convert] → 3DGS Format Transforms
    ↓
[Downscale Intrinsics] → Camera Poses (low-res)
    ↓
[Replace Images] → Processed Images from COLMAP
    ↓
[Train 3DGS] → Final Model
```

## Installation

### Prerequisites

- Python 3.8+
- CUDA-capable GPU
- Conda (recommended)

### 1. Clone the Repository

```bash
git clone <repository-url>
cd 3dgs
```

### 2. Install Dependencies

#### Core Dependencies

```bash
pip install pillow numpy
```

#### For 3D Gaussian Splatting

Follow the installation instructions from the [official 3DGS repository](https://github.com/graphdeco-inria/gaussian-splatting).

#### For COLMAP Processing (Nerfstudio)

```bash
# Install nerfstudio (includes COLMAP)
pip install nerfstudio

# Or use conda
conda create -n nerfstudio python=3.10
conda activate nerfstudio
pip install nerfstudio
```

**Getting transforms.json from images:**

After installing nerfstudio, you can process images to get `transforms.json` using:

```bash
ns-process-data images --data {DATA_PATH} --output-dir {PROCESSED_DATA_DIR}
```

This command will:
- Run COLMAP on the images in `{DATA_PATH}`
- Generate `transforms.json` in `{PROCESSED_DATA_DIR}/transforms.json`
- Create processed images in `{PROCESSED_DATA_DIR}/images_4/`

**Example:**
```bash
ns-process-data images --data ./my_scene/images --output-dir ./my_scene/output_colmap
```

The generated `transforms.json` will be in nerfstudio format and can be converted to 3DGS format using `convert_transforms.py`.

#### For RealBasicVSR

```bash
# Clone RealBasicVSR repository
git clone https://github.com/ckkelvinchan/RealBasicVSR.git
cd RealBasicVSR

# Install dependencies
pip install -r requirements.txt

# Download checkpoint
# Place RealBasicVSR_x4.pth in checkpoints/ directory
```

#### For SwinIR

```bash
# Clone SwinIR repository
git clone https://github.com/JingyunLiang/SwinIR.git
cd SwinIR

# Install dependencies
pip install torch torchvision
pip install -r requirements.txt

# Download checkpoint
# Place model_zoo/swinir/003_realSR_BSRGAN_DFOWMFC_s64w8_SwinIR-L_x4_GAN.pth
```

#### For SDX4 (Stable Diffusion Upscaling)

```bash
pip install diffusers transformers accelerate
```

### 3. Environment Setup

Create conda environments for different components:

```bash
# For 3DGS training
conda create -n gaussian_splatting python=3.10
conda activate gaussian_splatting
# Install 3DGS dependencies

# For COLMAP/nerfstudio
conda create -n nerfstudio python=3.10
conda activate nerfstudio
pip install nerfstudio

# For upscaling (choose one based on method)
# RealBasicVSR, SwinIR, or SDX4 environment
```

## Data Preparation

### Dataset Structure

Organize your dataset in the following structure:

```
nerf_llff/
└── 360_v2/  # or your dataset name
    ├── scene1/
    │   └── images/
    │       ├── img001.jpg
    │       ├── img002.jpg
    │       └── ...
    ├── scene2/
    │   └── images/
    └── ...
```

### Supported Datasets

- **Mip-NeRF 360**: Download from [official website](https://jonbarron.info/mipnerf360/)
- **LLFF**: Download from [official repository](https://github.com/Fyusion/LLFF)
- Custom datasets with COLMAP-compatible structure

## Usage

### Quick Start

1. **Navigate to your scene directory:**
```bash
cd /path/to/your/scene
```

2. **Run the appropriate pipeline script:**

For **RealBasicVSR**:
```bash
/path/to/3dgs/scripts/run_pipeline_realbasicvsr.sh
```

For **SwinIR**:
```bash
/path/to/3dgs/scripts/run_pipeline_swinir.sh
```

For **SDX4**:
```bash
/path/to/3dgs/scripts/run_pipeline.sh
```

For **Mip-NeRF 360 scenes** (600x400 images):
```bash
cd /path/to/nerf_llff/360_v2/scene_name
/path/to/3dgs/scripts/run_800_training_all.sh
```

### Pipeline Scripts

#### 1. `run_pipeline_realbasicvsr.sh`

Complete pipeline using RealBasicVSR for upscaling.

**Requirements:**
- RealBasicVSR installed and configured
- `realbasicvsr` conda environment (or modify script)

**Steps:**
1. Upscales images (e.g., 100x75 → 400x300)
2. Runs COLMAP on upscaled images
3. Converts transforms.json to 3DGS format
4. Downscales camera intrinsics
5. Replaces images with processed images
6. Trains 3DGS
7. Renders and calculates metrics

#### 2. `run_pipeline_swinir.sh`

Complete pipeline using SwinIR for upscaling.

**Requirements:**
- SwinIR installed and configured
- `swinir` conda environment (or modify script)

#### 3. `run_pipeline.sh`

Complete pipeline using SDX4 (Stable Diffusion) for upscaling.

**Requirements:**
- diffusers library installed
- `sdx4` conda environment (or modify script)

#### 4. `run_800_training_all.sh`

Pipeline for processing Mip-NeRF 360 scenes (600x400 images).

**Requirements:**
- Images already at target resolution (no upscaling needed)
- Runs COLMAP, converts transforms, replaces images, and trains

### Utility Scripts

#### `convert_transforms.py`

Converts nerfstudio/COLMAP format transforms.json to 3DGS format.

```bash
python convert_transforms.py <input_transforms.json> <output_transforms.json>
```

**Example:**
```bash
python convert_transforms.py output_colmap/transforms.json transforms_upscaled.json
```

#### `scale.py`

Downscales camera intrinsics in transforms.json to a target resolution.

**Usage in scripts:**
```python
from scale import rescale_intrinsics

scaled_data = rescale_intrinsics(data, new_width=100, new_height=75)
```

#### `aggregate_metrics.py`

Aggregates metrics from multiple scene outputs.

```bash
python aggregate_metrics.py --output_dirs /path/to/output1 /path/to/output2
```

## Configuration

### Quick Configuration

**Option 1: Environment Variables (Recommended)**

```bash
export GAUSSIAN_SPLATTING_DIR="/path/to/gaussian-splatting"
export REALBASICVSR_BASE_DIR="/path/to/RealBasicVSR"  # If using
export SWINIR_BASE_DIR="/path/to/SwinIR"  # If using
export OUTPUT_BASE_DIR="./output"  # Optional
```

**Option 2: Edit Scripts**

Edit the configuration section in each script (around line 20-30):

```bash
# In scripts/run_pipeline_*.sh
GAUSSIAN_SPLATTING_DIR="${GAUSSIAN_SPLATTING_DIR:-/path/to/gaussian-splatting}"
# Change the default path after the :- operator
```

### Required Paths

All scripts need:
- `GAUSSIAN_SPLATTING_DIR`: Path to 3DGS repository
- `CONVERT_TRANSFORMS_SCRIPT`: Auto-detected from repo structure (no config needed)

Script-specific paths:
- `REALBASICVSR_BASE_DIR`: For RealBasicVSR pipeline
- `SWINIR_BASE_DIR`: For SwinIR pipeline
- `OUTPUT_BASE_DIR`: Output directory (defaults provided)

See [CONFIGURATION.md](CONFIGURATION.md) for detailed configuration instructions.

## Output Structure

After running a pipeline, you'll get:

```
output_dir/
└── scene_name/
    ├── cameras.json
    ├── cfg_args
    ├── input.ply
    ├── point_cloud/
    ├── test/
    │   └── ours_30000/
    │       └── renders/
    ├── train/
    │   └── ours_30000/
    │       └── renders/
    └── results.json
```

## Troubleshooting

### Common Issues

1. **COLMAP fails:**
   - Ensure images are properly formatted
   - Check that COLMAP is installed correctly
   - Verify image paths are correct

2. **Environment not found:**
   - Update conda environment names in scripts
   - Or activate the environment before running

3. **Out of memory:**
   - Reduce image resolution
   - Use smaller batch sizes in training

4. **Transforms conversion fails:**
   - Verify input transforms.json format
   - Check that all required fields are present

## Citation

If you use this code, please cite:

- **This Project**: [Project Blog Post](https://rajolu-vinay77.github.io/3DGS-Project-Blog/) - Omkar Mayekar & Vinay Rajolu, Clemson University, CPSC 8810 Fall 2025
- 3D Gaussian Splatting: [Paper](https://repo-sam.inria.fr/fungraph/3d-gaussian-splatting/)
- RealBasicVSR: [Paper](https://arxiv.org/abs/2111.12704)
- SwinIR: [Paper](https://arxiv.org/abs/2108.10257)
- SDX4 (Stable Diffusion X4): [Hugging Face Model](https://huggingface.co/asoderznik/sdx4-upscaler)
- Nerfstudio: [Repository](https://github.com/nerfstudio-project/nerfstudio)

## License

Please check individual component licenses:
- 3D Gaussian Splatting: [License](https://github.com/graphdeco-inria/gaussian-splatting/blob/main/LICENSE.md)
- RealBasicVSR: Check original repository
- SwinIR: Check original repository

## Contributing

Contributions are welcome! Please open an issue or submit a pull request.

## Acknowledgments

- 3D Gaussian Splatting team
- RealBasicVSR authors
- SwinIR authors
- Nerfstudio team


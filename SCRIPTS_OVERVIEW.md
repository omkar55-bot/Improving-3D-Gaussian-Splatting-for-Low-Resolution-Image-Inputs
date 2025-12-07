# Scripts Overview

This document provides an overview of all scripts in this repository.

## Pipeline Scripts

### Main Pipeline Scripts

These scripts run the complete pipeline from upscaling to 3DGS training.

#### `scripts/run_pipeline_realbasicvsr.sh`
- **Purpose**: Complete pipeline using RealBasicVSR for image upscaling
- **Input**: Scene directory with `images/` folder (e.g., 100x75 images)
- **Output**: Trained 3DGS model with improved camera poses
- **Steps**:
  1. Upscale images using RealBasicVSR
  2. Run COLMAP on upscaled images
  3. Convert transforms.json to 3DGS format
  4. Downscale camera intrinsics
  5. Replace images with processed images
  6. Train 3DGS
  7. Render and calculate metrics

#### `scripts/run_pipeline_swinir.sh`
- **Purpose**: Complete pipeline using SwinIR for image upscaling
- **Similar workflow to RealBasicVSR pipeline**

#### `scripts/run_pipeline.sh`
- **Purpose**: Complete pipeline using SDX4 (Stable Diffusion) for upscaling
- **Similar workflow to other pipelines**

#### `scripts/run_800_training_all.sh`
- **Purpose**: Pipeline for Mip-NeRF 360 scenes (600x400 images, no upscaling)
- **Input**: Scene directory with 600x400 images
- **Workflow**:
  1. Run COLMAP on images
  2. Replace images with processed images from COLMAP
  3. Convert transforms.json to 3DGS format
  4. Downscale camera intrinsics to detected resolution
  5. Train 3DGS
  6. Render and calculate metrics

## Utility Scripts

### `convert_transforms.py`
- **Purpose**: Convert nerfstudio/COLMAP format transforms.json to 3DGS format
- **Usage**: `python convert_transforms.py <input> <output>`
- **Key Features**:
  - Removes file extensions from file paths
  - Calculates camera angles from focal lengths
  - Converts format structure

### `scripts/scale.py`
- **Purpose**: Rescale camera intrinsics to target resolution
- **Function**: `rescale_intrinsics(data, new_width, new_height)`
- **Used by**: All pipeline scripts for downscaling intrinsics

### `scripts/aggregate_metrics.py`
- **Purpose**: Aggregate metrics from multiple scene outputs
- **Usage**: `python aggregate_metrics.py --output_dirs <dir1> <dir2> ...`
- **Output**: Creates `aggregated_metrics.json` in each output directory

## Script Dependencies

```
convert_transforms.py
    └── (standalone, no dependencies)

scale.py
    └── (imported by pipeline scripts)

Pipeline Scripts
    ├── convert_transforms.py
    ├── scale.py
    ├── ns-process-data (from nerfstudio)
    └── 3DGS train.py and render.py
```

## Configuration

All pipeline scripts detect:
- Scene name from current directory
- Conda environments automatically
- Image dimensions from first image

Modify these variables in scripts:
- `OUTPUT_BASE_DIR`: Where to save outputs
- `GAUSSIAN_SPLATTING_DIR`: Path to 3DGS repository
- `CONVERT_TRANSFORMS_SCRIPT`: Path to convert_transforms.py
- Upscaling tool paths (RealBasicVSR, SwinIR, etc.)

## Running Scripts

All scripts should be run from **inside the scene directory**:

```bash
cd /path/to/scene
/path/to/scripts/run_pipeline_*.sh
```

The scripts will:
- Detect the scene name from the current directory
- Process images in the current directory
- Save outputs to the configured output directory


# Repository Structure

## Recommended Directory Layout

```
3dgs/
├── README.md                    # Main documentation
├── SCRIPTS_OVERVIEW.md          # Scripts documentation
├── REPOSITORY_STRUCTURE.md      # This file
├── requirements.txt             # Python dependencies
├── .gitignore                   # Git ignore rules
│
├── convert_transforms.py        # Transform conversion utility
│
└── scripts/                     # Pipeline scripts directory
    ├── run_pipeline.sh          # SDX4 pipeline
    ├── run_pipeline_realbasicvsr.sh  # RealBasicVSR pipeline
    ├── run_pipeline_swinir.sh   # SwinIR pipeline
    ├── run_800_training_all.sh  # Mip-NeRF 360 pipeline
    ├── scale.py                 # Camera intrinsics scaling
    └── aggregate_metrics.py     # Metrics aggregation
```

## Files to Include

### Essential Scripts
- ✅ `convert_transforms.py` - Transform conversion
- ✅ `scripts/scale.py` - Intrinsics scaling
- ✅ `scripts/run_pipeline.sh` - SDX4 pipeline
- ✅ `scripts/run_pipeline_realbasicvsr.sh` - RealBasicVSR pipeline
- ✅ `scripts/run_pipeline_swinir.sh` - SwinIR pipeline
- ✅ `scripts/run_800_training_all.sh` - 360_v2 pipeline
- ✅ `scripts/aggregate_metrics.py` - Metrics aggregation

### Documentation
- ✅ `README.md` - Main documentation
- ✅ `SCRIPTS_OVERVIEW.md` - Scripts overview
- ✅ `REPOSITORY_STRUCTURE.md` - This file

### Configuration
- ✅ `requirements.txt` - Python dependencies
- ✅ `.gitignore` - Git ignore rules

## Files to Exclude

- ❌ Scene data (images, point clouds, etc.)
- ❌ Output directories
- ❌ COLMAP databases
- ❌ Checkpoints and model files
- ❌ Temporary files
- ❌ Test data
- ❌ Cache files

## External Dependencies (Not Included)

These should be installed separately:

1. **3D Gaussian Splatting**
   - Clone from: https://github.com/graphdeco-inria/gaussian-splatting
   - Follow their installation instructions

2. **RealBasicVSR** (if using)
   - Clone from: https://github.com/ckkelvinchan/RealBasicVSR
   - Install dependencies and download checkpoints

3. **SwinIR** (if using)
   - Clone from: https://github.com/JingyunLiang/SwinIR
   - Install dependencies and download checkpoints

4. **Nerfstudio** (for COLMAP)
   - Install via: `pip install nerfstudio`

## Setup Checklist

Before using the scripts:

- [ ] Clone 3D Gaussian Splatting repository
- [ ] Install 3DGS dependencies
- [ ] Install nerfstudio (for COLMAP)
- [ ] (Optional) Clone and setup RealBasicVSR
- [ ] (Optional) Clone and setup SwinIR
- [ ] (Optional) Setup SDX4 environment
- [ ] Update paths in pipeline scripts:
  - [ ] `GAUSSIAN_SPLATTING_DIR`
  - [ ] `CONVERT_TRANSFORMS_SCRIPT`
  - [ ] Upscaling tool paths (if using)
- [ ] Prepare your dataset
- [ ] Test with a small scene first


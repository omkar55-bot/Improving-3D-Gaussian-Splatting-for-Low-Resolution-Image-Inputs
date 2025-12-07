# Files to Include in Repository

## ✅ Essential Files

### Root Directory
- [x] `README.md` - Main documentation
- [x] `requirements.txt` - Python dependencies
- [x] `.gitignore` - Git ignore rules
- [x] `convert_transforms.py` - Transform conversion utility

### Documentation
- [x] `SCRIPTS_OVERVIEW.md` - Scripts documentation
- [x] `REPOSITORY_STRUCTURE.md` - Repository structure guide
- [x] `QUICK_START.md` - Quick start guide
- [x] `FILES_TO_INCLUDE.md` - This file

### Scripts Directory (`scripts/`)
- [x] `scale.py` - Camera intrinsics scaling function
- [x] `run_pipeline.sh` - SDX4 pipeline script
- [x] `run_pipeline_realbasicvsr.sh` - RealBasicVSR pipeline script
- [x] `run_pipeline_swinir.sh` - SwinIR pipeline script
- [x] `run_800_training_all.sh` - Mip-NeRF 360 pipeline script
- [x] `aggregate_metrics.py` - Metrics aggregation script

## 📋 Copy Checklist

Before creating the repository, ensure you copy:

```bash
# From /home/deepcv/3dgs/
cp convert_transforms.py <repo-root>/

# From /home/deepcv/3dgs/100/
cp scale.py <repo-root>/scripts/
cp run_pipeline.sh <repo-root>/scripts/
cp run_pipeline_realbasicvsr.sh <repo-root>/scripts/
cp run_pipeline_swinir.sh <repo-root>/scripts/
cp run_800_training_all.sh <repo-root>/scripts/
cp aggregate_metrics.py <repo-root>/scripts/

# Documentation (already created in repo-root)
# README.md, requirements.txt, .gitignore, etc.
```

## ⚠️ Important Notes

1. **Update paths in scripts** before committing:
   - `GAUSSIAN_SPLATTING_DIR` - Update to relative or configurable path
   - `CONVERT_TRANSFORMS_SCRIPT` - Update to use script location
   - Upscaling tool paths - Make configurable or document requirements

2. **Remove hardcoded paths**:
   - Replace absolute paths with relative paths where possible
   - Or make them configurable via environment variables

3. **Test scripts** after copying:
   - Ensure all imports work
   - Verify paths are correct
   - Test with a small scene

## 🚫 Do NOT Include

- Scene data (images, point clouds)
- Output directories
- COLMAP databases (*.db, *.db-shm, *.db-wal)
- Checkpoints and model files (*.pth, *.ckpt)
- Temporary files
- Cache directories
- Test data
- __pycache__ directories

## 📝 Before First Commit

1. Review all scripts for hardcoded paths
2. Update paths to be relative or configurable
3. Test with a small scene
4. Verify all documentation is accurate
5. Check that .gitignore is comprehensive
6. Ensure requirements.txt is complete


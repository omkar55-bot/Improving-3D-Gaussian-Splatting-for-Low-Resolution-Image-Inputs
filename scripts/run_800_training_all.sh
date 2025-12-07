#!/bin/bash

# Complete Pipeline: COLMAP -> Convert -> Replace Images -> Downscale -> 3DGS Training
# ==============================================================================
# This script:
# 1. Runs ns-process-data on scene images (run from inside scene directory)
# 2. Replaces images with processed images from COLMAP output (images_4)
# 3. Converts transforms.json to 3DGS format
# 4. Downscales camera intrinsics to resolution of images_4
# 5. Trains 3DGS with processed images and downscaled poses
# 6. Renders test and train views with --eval flag
# 7. Calculates metrics
#
# CONFIGURATION:
# Before running, set these environment variables or edit the paths below:
#   export GAUSSIAN_SPLATTING_DIR="/path/to/gaussian-splatting"
#   export OUTPUT_BASE_DIR="/path/to/output"  (optional, defaults to ./output/600_dow_output)
#
# USAGE:
#   1. Navigate to your scene directory: cd /path/to/your/scene
#   2. Run the script: /path/to/scripts/run_800_training_all.sh

set -e  # Exit on error

# Save original directory
ORIGINAL_DIR=$(pwd)

# ==============================================================================
# CONFIGURATION
# ==============================================================================
# These paths can be set via environment variables or edited below.
# For new users: Update the paths below to match your system setup.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# Path to 3D Gaussian Splatting repository
# Set via: export GAUSSIAN_SPLATTING_DIR="/path/to/gaussian-splatting"
GAUSSIAN_SPLATTING_DIR="${GAUSSIAN_SPLATTING_DIR:-/path/to/gaussian-splatting}"

# Path to convert_transforms.py (automatically detected from repo structure)
CONVERT_TRANSFORMS_SCRIPT="${CONVERT_TRANSFORMS_SCRIPT:-$REPO_ROOT/convert_transforms.py}"

# Output directory for results
# Set via: export OUTPUT_BASE_DIR="/path/to/output"
OUTPUT_BASE_DIR="${OUTPUT_BASE_DIR:-./output/600_dow_output}"

# Determine scene name from current directory
# The script should be run from inside a scene directory
CURRENT_DIR="$(pwd)"
SCENE_NAME=$(basename "$CURRENT_DIR")

if [ -z "$SCENE_NAME" ] || [ "$SCENE_NAME" = "." ] || [ "$SCENE_NAME" = ".." ]; then
    echo "❌ Error: Could not determine scene name from current directory"
    echo "   Please run this script from inside a scene directory"
    echo "   Example:"
    echo "     cd /path/to/your/scene"
    echo "     $SCRIPT_DIR/run_800_training_all.sh"
    exit 1
fi

OUTPUT_DIR="$OUTPUT_BASE_DIR/$SCENE_NAME"

# Check for required scripts
if [ ! -f "$GAUSSIAN_SPLATTING_DIR/train.py" ]; then
    echo "❌ Error: train.py not found at $GAUSSIAN_SPLATTING_DIR/train.py"
    echo "   Please set GAUSSIAN_SPLATTING_DIR environment variable or update the script"
    exit 1
fi

if [ ! -f "$CONVERT_TRANSFORMS_SCRIPT" ]; then
    echo "❌ Error: convert_transforms.py not found at $CONVERT_TRANSFORMS_SCRIPT"
    echo "   Please set CONVERT_TRANSFORMS_SCRIPT environment variable or update the script"
    echo "   Expected location: $REPO_ROOT/convert_transforms.py"
    exit 1
fi

if [ ! -f "$SCRIPT_DIR/scale.py" ]; then
    echo "❌ Error: scale.py not found at $SCRIPT_DIR/scale.py"
    exit 1
fi

# Check for nerfstudio environment (for ns-process-data)
NS_PROCESS_CMD="ns-process-data"
if [ "${CONDA_DEFAULT_ENV}" = "nerfstudio" ]; then
    NS_PROCESS_CMD="ns-process-data"
    echo "✅ Using current environment (nerfstudio) for COLMAP operations"
elif conda env list | grep -q "^nerfstudio "; then
    NS_PROCESS_CMD="conda run -n nerfstudio ns-process-data"
    NS_VERSION=$(conda run -n nerfstudio python --version 2>/dev/null | awk '{print $2}')
    echo "✅ Found nerfstudio environment (Python $NS_VERSION) - will use for COLMAP"
else
    echo "⚠️  nerfstudio environment not found, will try current environment for COLMAP"
    # Check if ns-process-data is available in current environment
    if ! command -v ns-process-data &> /dev/null; then
        echo "❌ Error: ns-process-data not found. Please activate nerfstudio environment"
        exit 1
    fi
fi

# Detect gaussian_splatting environment
GS_PYTHON="python"  # Default fallback
GS_ENV_NAME=""

# First check if we're already in the gaussian_splatting environment
if [ "${CONDA_DEFAULT_ENV}" = "gaussian_splatting" ] || [ "${CONDA_DEFAULT_ENV}" = "gaussian_splattting" ]; then
    GS_PYTHON="python"
    GS_ENV_NAME="${CONDA_DEFAULT_ENV}"
    echo "✅ Using current environment (${CONDA_DEFAULT_ENV}) for 3DGS"
elif conda env list | grep -qE "^(gaussian_splatting|gaussian_splattting) "; then
    # Environment exists but we're not in it
    if conda env list | grep -q "^gaussian_splatting "; then
        GS_ENV_NAME="gaussian_splatting"
    elif conda env list | grep -q "^gaussian_splattting "; then
        GS_ENV_NAME="gaussian_splattting"
    fi
    
    if [ -n "$GS_ENV_NAME" ]; then
        GS_PYTHON="conda run -n $GS_ENV_NAME python"
        GS_VERSION=$(conda run -n "$GS_ENV_NAME" python --version 2>/dev/null | awk '{print $2}')
        echo "✅ Found $GS_ENV_NAME environment (Python $GS_VERSION) - will use for 3DGS"
    fi
else
    echo "⚠️  gaussian_splatting environment not found, will try current environment for 3DGS"
    # GS_PYTHON already defaults to "python"
fi

echo ""
echo "=================================================="
echo "🚀 Starting Complete Pipeline"
echo "=================================================="
echo ""
echo "Scene: $SCENE_NAME"
echo "Working directory: $(pwd)"
echo "Output directory: $OUTPUT_DIR"
echo ""
echo "Steps:"
echo "  1. Run COLMAP with ns-process-data"
echo "  2. Replace images with processed images from COLMAP output"
echo "  3. Convert transforms.json to 3DGS format"
echo "  4. Downscale camera intrinsics to detected resolution"
echo "  5. Train 3DGS with processed images and downscaled poses"
echo "  6. Render test and train views"
echo "  7. Calculate metrics"
echo ""

# Check if we're in the right directory
if [ ! -d "images" ]; then
    echo "❌ Error: 'images' directory not found in current directory"
    echo "Please run this script from a directory containing an 'images' folder"
    exit 1
fi

# Count images
IMAGE_COUNT=$(find "images" -type f \( -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.png" \) | wc -l)
if [ $IMAGE_COUNT -eq 0 ]; then
    echo "❌ No images found in 'images' directory"
    exit 1
fi

echo "📸 Found $IMAGE_COUNT images"
echo ""

# Create output directory
mkdir -p "$OUTPUT_BASE_DIR"
mkdir -p "$OUTPUT_DIR"
    
# ============================================================================
# STEP 1: Run COLMAP using ns-process-data
# ============================================================================
echo "=================================================="
echo "STEP 1: RUNNING COLMAP WITH NS-PROCESS-DATA"
echo "=================================================="
echo ""

COLMAP_OUTPUT_DIR="output_colmap"
SCENE_IMAGES_DIR="images"

if [ -d "$COLMAP_OUTPUT_DIR" ] && [ -f "$COLMAP_OUTPUT_DIR/transforms.json" ]; then
    echo "⏭️  COLMAP output already exists, skipping..."
else
    echo "Running: $NS_PROCESS_CMD images --data $SCENE_IMAGES_DIR --output-dir $COLMAP_OUTPUT_DIR"
    
    if $NS_PROCESS_CMD images \
        --data "$SCENE_IMAGES_DIR" \
        --output-dir "$COLMAP_OUTPUT_DIR"; then
        echo "✅ COLMAP completed successfully"
    else
        echo "❌ COLMAP failed"
        exit 1
    fi
fi

NS_TRANSFORMS="$COLMAP_OUTPUT_DIR/transforms.json"
if [ ! -f "$NS_TRANSFORMS" ]; then
    echo "❌ Error: transforms.json not found at $NS_TRANSFORMS"
    exit 1
fi

echo ""

# ============================================================================
# STEP 2: Replace images with processed images from COLMAP output
# ============================================================================
echo "=================================================="
echo "STEP 2: REPLACING IMAGES WITH PROCESSED IMAGES"
echo "=================================================="
echo ""

PROCESSED_IMAGES_DIR="$COLMAP_OUTPUT_DIR/images_4"

if [ ! -d "$PROCESSED_IMAGES_DIR" ]; then
    echo "❌ Error: Processed images directory not found: $PROCESSED_IMAGES_DIR"
    exit 1
fi

PROCESSED_IMAGE_COUNT=$(find "$PROCESSED_IMAGES_DIR" -type f \( -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.png" \) | wc -l)
if [ $PROCESSED_IMAGE_COUNT -eq 0 ]; then
    echo "❌ Error: No processed images found in $PROCESSED_IMAGES_DIR"
    exit 1
fi

echo "Found $PROCESSED_IMAGE_COUNT processed images"

# Backup original images directory
ORIGINAL_IMAGES_BACKUP="${SCENE_IMAGES_DIR}_backup"
if [ -d "$SCENE_IMAGES_DIR" ] && [ ! -d "$ORIGINAL_IMAGES_BACKUP" ]; then
    echo "Creating backup of original images..."
    cp -r "$SCENE_IMAGES_DIR" "$ORIGINAL_IMAGES_BACKUP"
fi

# Remove original images directory
if [ -d "$SCENE_IMAGES_DIR" ]; then
    rm -rf "$SCENE_IMAGES_DIR"
fi

# Copy processed images to original images directory
if cp -r "$PROCESSED_IMAGES_DIR" "$SCENE_IMAGES_DIR"; then
    echo "✅ Images replaced successfully"
else
    echo "❌ Error: Failed to copy processed images"
    # Try to restore backup if it exists
    if [ -d "$ORIGINAL_IMAGES_BACKUP" ]; then
        echo "Attempting to restore backup..."
        rm -rf "$SCENE_IMAGES_DIR"
        cp -r "$ORIGINAL_IMAGES_BACKUP" "$SCENE_IMAGES_DIR"
    fi
    exit 1
fi

echo ""

# ============================================================================
# STEP 3: Convert transforms.json to 3DGS format
# ============================================================================
echo "=================================================="
echo "STEP 3: CONVERTING TRANSFORMS TO 3DGS FORMAT"
echo "=================================================="
echo ""

UPSCALED_TRANSFORMS="transforms_upscaled.json"

if [ -f "$UPSCALED_TRANSFORMS" ]; then
    echo "⏭️  Converted transforms already exist, skipping..."
else
    echo "Converting: $NS_TRANSFORMS -> $UPSCALED_TRANSFORMS"
    
    if python3 "$CONVERT_TRANSFORMS_SCRIPT" "$NS_TRANSFORMS" "$UPSCALED_TRANSFORMS"; then
        echo "✅ Conversion completed successfully"
    else
        echo "❌ Conversion failed"
        exit 1
    fi
fi

if [ ! -f "$UPSCALED_TRANSFORMS" ]; then
    echo "❌ Error: Converted transforms not found at $UPSCALED_TRANSFORMS"
    exit 1
fi

echo ""

# ============================================================================
# STEP 4: Detect resolution from replaced images and downscale camera intrinsics
# ============================================================================
echo "=================================================="
echo "STEP 4: DETECTING RESOLUTION AND DOWNSCALING CAMERA INTRINSICS"
echo "=================================================="
echo ""

# Get image dimensions from replaced images (images_4)
FIRST_IMAGE=$(find "$SCENE_IMAGES_DIR" -type f \( -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.png" \) | head -1)
if [ -z "$FIRST_IMAGE" ]; then
    echo "❌ Error: Could not find any images after replacement"
    exit 1
fi

TARGET_WIDTH=$(python3 -c "from PIL import Image; img = Image.open('$FIRST_IMAGE'); print(img.width)" 2>/dev/null)
TARGET_HEIGHT=$(python3 -c "from PIL import Image; img = Image.open('$FIRST_IMAGE'); print(img.height)" 2>/dev/null)

if [ -z "$TARGET_WIDTH" ] || [ -z "$TARGET_HEIGHT" ]; then
    echo "❌ Error: Could not determine image dimensions from replaced images"
    exit 1
fi

echo "📐 Detected image dimensions: ${TARGET_WIDTH}x${TARGET_HEIGHT}"
echo ""

FINAL_TRANSFORMS="transforms_scaled.json"
    
    if [ -f "$FINAL_TRANSFORMS" ]; then
        echo "  ⏭️  Scaled transforms already exist, skipping..."
    else
        echo "  Downscaling camera intrinsics to ${TARGET_WIDTH}x${TARGET_HEIGHT}"
        
        python3 << EOF
import json
import sys
import os

# Get target dimensions from bash variables (from replaced images)
TARGET_WIDTH = $TARGET_WIDTH
TARGET_HEIGHT = $TARGET_HEIGHT

# Add script directory to path
sys.path.insert(0, '$SCRIPT_DIR')
from scale import rescale_intrinsics

# Load upscaled transforms (3DGS format)
with open('$UPSCALED_TRANSFORMS', 'r') as f:
    data = json.load(f)

# Rescale intrinsics to target resolution (resolution of images_4)
scaled_data = rescale_intrinsics(data, new_width=TARGET_WIDTH, new_height=TARGET_HEIGHT)

# Update file paths to point to original images (without extension, as 3DGS expects)
for frame in scaled_data.get('frames', []):
    if 'file_path' in frame:
        # Extract filename without extension
        filename = os.path.basename(frame['file_path'])
        filename_no_ext = os.path.splitext(filename)[0]
        frame['file_path'] = f"images/{filename_no_ext}"

# Save scaled transforms
with open('$FINAL_TRANSFORMS', 'w') as f:
    json.dump(scaled_data, f, indent=2)

print(f"✅ Scaled camera intrinsics to {TARGET_WIDTH}x{TARGET_HEIGHT}")
EOF
        
        if [ $? -ne 0 ] || [ ! -f "$FINAL_TRANSFORMS" ]; then
            echo "❌ Error: Failed to scale camera intrinsics"
            exit 1
        fi
        
        echo "✅ Camera intrinsics downscaled successfully"
    fi
    
    # Copy transforms_scaled.json to transforms_train.json, transforms_test.json, transforms_val.json
    cp "$FINAL_TRANSFORMS" "transforms_train.json"
    cp "$FINAL_TRANSFORMS" "transforms_test.json"
    cp "$FINAL_TRANSFORMS" "transforms_val.json"
    echo "✅ Created transforms_train.json, transforms_test.json, transforms_val.json"
    
    echo ""
    
    # ============================================================================
    # STEP 5: Train 3DGS
    # ============================================================================
    echo "=================================================="
    echo "STEP 5: TRAINING 3DGS"
    echo "=================================================="
    echo "Using: $GS_PYTHON"
    echo "Scene: $SCENE_NAME"
    echo "Source: $(pwd)"
    echo "Output: $OUTPUT_DIR"
    echo ""
    echo "🎯 Starting 3DGS training..."
    echo "   This may take a while (typically 30-60 minutes)..."
    echo ""
    
    # Change to gaussian-splatting directory for training
    cd "$GAUSSIAN_SPLATTING_DIR"
    
    if $GS_PYTHON train.py \
        -s "$ORIGINAL_DIR" \
        -m "$OUTPUT_DIR" \
        --iterations 30000 \
        --eval; then
        echo "✅ Training completed successfully"
    else
        TRAIN_EXIT_CODE=$?
        echo "❌ Training failed (exit code: $TRAIN_EXIT_CODE)"
        cd "$ORIGINAL_DIR"
        exit 1
    fi
    
    echo ""
    
    # ============================================================================
    # STEP 6: Render images
    # ============================================================================
    echo "=================================================="
    echo "STEP 6: RENDERING IMAGES"
    echo "=================================================="
    echo "Using: $GS_PYTHON"
    echo "Model: $OUTPUT_DIR"
    echo "Source: $ORIGINAL_DIR"
    echo ""
    
    # Make sure we're in the gaussian-splatting directory for rendering
    cd "$GAUSSIAN_SPLATTING_DIR"
    
    echo "🎯 Starting rendering with --eval flag..."
    echo ""
    
    if $GS_PYTHON render.py \
        -m "$OUTPUT_DIR" \
        -s "$ORIGINAL_DIR" \
        --eval; then
        echo "✅ Rendering completed successfully"
        echo "   Rendered test images: $OUTPUT_DIR/test/ours_30000/renders/"
        echo "   Rendered train images: $OUTPUT_DIR/train/ours_30000/renders/"
    else
        RENDER_EXIT_CODE=$?
        echo "⚠️  Rendering failed (exit code: $RENDER_EXIT_CODE)"
        echo "   You can render manually later with:"
        echo "   cd $GAUSSIAN_SPLATTING_DIR && $GS_PYTHON render.py -m $OUTPUT_DIR -s $ORIGINAL_DIR --eval"
    fi
    
    echo ""
    
    # ============================================================================
    # STEP 7: Calculate metrics
    # ============================================================================
    echo "=================================================="
    echo "STEP 7: CALCULATING METRICS"
    echo "=================================================="
    echo ""
    
    if $GS_PYTHON metrics.py -m "$OUTPUT_DIR"; then
        echo "✅ Metrics calculated successfully"
    else
        METRICS_EXIT_CODE=$?
        echo "⚠️  Metrics calculation failed (exit code: $METRICS_EXIT_CODE)"
    fi
    
    # Return to original directory
    cd "$ORIGINAL_DIR"
    
    echo ""
    echo "=================================================="
    echo "🎉 PIPELINE COMPLETED SUCCESSFULLY!"
    echo "=================================================="
    echo ""
    echo "📋 Results:"
    echo "  ✅ COLMAP output: $COLMAP_OUTPUT_DIR/"
    echo "  ✅ Converted transforms: $UPSCALED_TRANSFORMS"
    echo "  ✅ Scaled transforms: $FINAL_TRANSFORMS"
    echo "  ✅ 3DGS model: $OUTPUT_DIR/"
    echo ""
    echo "📁 You can now:"
    echo "  - View rendered images in: $OUTPUT_DIR/test/ours_30000/renders/"
    echo "  - Re-render if needed: cd $GAUSSIAN_SPLATTING_DIR && $GS_PYTHON render.py -m $OUTPUT_DIR -s $ORIGINAL_DIR --eval"
    echo ""


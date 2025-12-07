#!/bin/bash

# Complete Pipeline: Upscale with SwinIR -> COLMAP -> Downscale Intrinsics -> 3DGS Training
# ==============================================================================
# This script:
# 1. Uses swinir environment to upscale 100x75 images
# 2. Runs ns-process-data on upscaled images to get camera poses
# 3. Converts transforms.json to 3DGS format
# 4. Downscales camera intrinsics from high-res to low-res (100x75)
# 5. Replaces original images with processed images from COLMAP output
# 6. Uses downscaled camera poses and processed images with 3DGS to generate output
# 7. Renders test and train views
#
# CONFIGURATION:
# Before running, set these environment variables or edit the paths below:
#   export GAUSSIAN_SPLATTING_DIR="/path/to/gaussian-splatting"
#   export SWINIR_BASE_DIR="/path/to/SwinIR"
#   export OUTPUT_BASE_DIR="/path/to/output"  (optional, defaults to ./output/swinir_output)
#
# USAGE:
#   1. Navigate to your scene directory: cd /path/to/your/scene
#   2. Run the script: /path/to/scripts/run_pipeline_swinir.sh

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
OUTPUT_BASE_DIR="${OUTPUT_BASE_DIR:-./output/swinir_output}"

# SwinIR configuration
# Set via: export SWINIR_BASE_DIR="/path/to/SwinIR"
SWINIR_BASE_DIR="${SWINIR_BASE_DIR:-/path/to/SwinIR}"

# Local directories (relative to scene directory)
ORIGINAL_IMAGES_DIR="images"
UPSCALED_DIR="upscaled"
UPSCALED_IMAGES_DIR="$UPSCALED_DIR/images"
SWINIR_SCRIPT="main_test_swinir.py"
SWINIR_MODEL="model_zoo/swinir/003_realSR_BSRGAN_DFOWMFC_s64w8_SwinIR-L_x4_GAN.pth"
SWINIR_TASK="real_sr"
SWINIR_SCALE="4"
SWINIR_LARGE_MODEL="--large_model"

# Determine scene name from current directory
# The script should be run from inside a scene directory
CURRENT_DIR="$(pwd)"
SCENE_NAME=$(basename "$CURRENT_DIR")

if [ -z "$SCENE_NAME" ] || [ "$SCENE_NAME" = "." ] || [ "$SCENE_NAME" = ".." ]; then
    echo "❌ Error: Could not determine scene name from current directory"
    echo "   Please run this script from inside a scene directory"
    echo "   Example:"
    echo "     cd /path/to/your/scene"
    echo "     $SCRIPT_DIR/run_pipeline_swinir.sh"
    exit 1
fi

OUTPUT_DIR="$OUTPUT_BASE_DIR/$SCENE_NAME"

# Check if we're in the right directory
if [ ! -d "$ORIGINAL_IMAGES_DIR" ]; then
    echo "❌ Error: 'images' directory not found in current directory"
    echo "Please run this script from a directory containing an 'images' folder"
    exit 1
fi

# Count images
IMAGE_COUNT=$(find "$ORIGINAL_IMAGES_DIR" -type f \( -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.png" -o -iname "*.bmp" \) | wc -l)
if [ $IMAGE_COUNT -eq 0 ]; then
    echo "❌ No images found in '$ORIGINAL_IMAGES_DIR' directory"
    exit 1
fi

echo "📸 Found $IMAGE_COUNT images in '$ORIGINAL_IMAGES_DIR' directory"

# Get original image dimensions (assuming all images have same dimensions)
FIRST_IMAGE=$(find "$ORIGINAL_IMAGES_DIR" -type f \( -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.png" \) | head -1)
if [ -n "$FIRST_IMAGE" ]; then
    ORIGINAL_DIMS=$(python3 -c "from PIL import Image; img = Image.open('$FIRST_IMAGE'); print(f'{img.width}x{img.height}')" 2>/dev/null || echo "unknown")
    echo "📐 Original image dimensions: $ORIGINAL_DIMS"
else
    echo "⚠️  Could not determine original image dimensions"
fi

# Check required scripts (they should be in SCRIPT_DIR, not current directory)
echo ""
echo "🔍 Checking required scripts..."
REQUIRED_SCRIPTS=("scale.py")
for script in "${REQUIRED_SCRIPTS[@]}"; do
    if [ ! -f "$SCRIPT_DIR/$script" ]; then
        echo "❌ Error: $script not found in $SCRIPT_DIR"
        exit 1
    fi
done

# Check for convert_transforms.py
if [ ! -f "$CONVERT_TRANSFORMS_SCRIPT" ]; then
    echo "❌ Error: convert_transforms.py not found at $CONVERT_TRANSFORMS_SCRIPT"
    echo "   Please set CONVERT_TRANSFORMS_SCRIPT environment variable or update the script"
    echo "   Expected location: $REPO_ROOT/convert_transforms.py"
    exit 1
fi

echo "✅ All required scripts found"

# Check for gaussian-splatting train.py
if [ ! -f "$GAUSSIAN_SPLATTING_DIR/train.py" ]; then
    echo "⚠️  Warning: train.py not found at $GAUSSIAN_SPLATTING_DIR/train.py"
    echo "   3DGS training step will be skipped"
    echo "   To fix: Set GAUSSIAN_SPLATTING_DIR environment variable or update the script"
    SKIP_3DGS=true
else
    SKIP_3DGS=false
    echo "✅ Found 3DGS train.py"
fi

# Detect conda environments
echo ""
echo "🔍 Detecting conda environments..."

# Check for swinir environment (for upscaling)
SWINIR_PYTHON="python"
if [ "${CONDA_DEFAULT_ENV}" = "swinir" ]; then
    SWINIR_PYTHON="python"
    echo "✅ Using current environment (swinir) for upscaling"
elif conda env list | grep -q "^swinir "; then
    SWINIR_PYTHON="conda run -n swinir python"
    SWINIR_VERSION=$(conda run -n swinir python --version 2>/dev/null | awk '{print $2}')
    echo "✅ Found swinir environment (Python $SWINIR_VERSION) - will use for upscaling"
else
    echo "⚠️  swinir environment not found, using current Python"
    # Check if current environment has required packages
    if ! python -c "import torch" 2>/dev/null; then
        echo "❌ Current environment missing required packages (torch)"
        echo "   Please activate swinir environment or install dependencies"
        exit 1
    fi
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

# Check for gaussian_splatting environment (for 3DGS training)
GS_PYTHON="python"  # Default fallback
GS_ENV_NAME=""

# First check if we're already in the gaussian_splatting environment
if [ "${CONDA_DEFAULT_ENV}" = "gaussian_splatting" ] || [ "${CONDA_DEFAULT_ENV}" = "gaussian_splattting" ]; then
    GS_PYTHON="python"
    GS_ENV_NAME="${CONDA_DEFAULT_ENV}"
    echo "✅ Using current environment (${CONDA_DEFAULT_ENV}) for 3DGS training"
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
        echo "✅ Found $GS_ENV_NAME environment (Python $GS_VERSION) - will use for 3DGS training"
    fi
else
    echo "⚠️  gaussian_splatting environment not found, will try current environment for 3DGS"
    # GS_PYTHON already defaults to "python"
fi

echo ""
echo "=================================================="
echo "🚀 Starting Complete Pipeline (SwinIR)"
echo "=================================================="
echo ""
echo "Scene: $SCENE_NAME"
echo "Working directory: $(pwd)"
echo "Output directory: $OUTPUT_DIR"
echo ""
echo "Steps:"
echo "  1. Upscale images using SwinIR (swinir env)"
echo "  2. Run COLMAP on upscaled images using ns-process-data"
echo "  3. Convert transforms.json to 3DGS format"
echo "  4. Downscale camera intrinsics to original resolution"
echo "  5. Replace original images with processed images from COLMAP output"
echo "  6. Train 3DGS with processed images and downscaled poses"
echo "  7. Render test and train views"
echo ""

# ============================================================================
# STEP 1: Upscale images using SwinIR
# ============================================================================
echo "=================================================="
echo "STEP 1: UPSCALING IMAGES (100x75 -> 400x300)"
echo "=================================================="
echo "Using: $SWINIR_PYTHON (swinir environment)"

if [ -d "$UPSCALED_DIR" ] && [ "$(ls -A $UPSCALED_DIR/images 2>/dev/null)" ]; then
    echo "⚠️  Upscaled images already exist in $UPSCALED_DIR"
    read -p "   Overwrite? (y/N): " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        echo "⏭️  Skipping upscaling step"
        SKIP_UPSCALE=true
    else
        SKIP_UPSCALE=false
    fi
else
    SKIP_UPSCALE=false
fi

if [ "$SKIP_UPSCALE" = false ]; then
    # Check if SwinIR directory exists
    if [ ! -d "$SWINIR_BASE_DIR" ]; then
        echo "❌ Error: SwinIR base directory not found: $SWINIR_BASE_DIR"
        echo "   Please set SWINIR_BASE_DIR environment variable or update the script"
        exit 1
    fi
    
    # Check for SwinIR script
    if [ ! -f "$SWINIR_BASE_DIR/$SWINIR_SCRIPT" ]; then
        echo "❌ Error: SwinIR script not found: $SWINIR_BASE_DIR/$SWINIR_SCRIPT"
        exit 1
    fi
    
    # Check for SwinIR model
    if [ ! -f "$SWINIR_BASE_DIR/$SWINIR_MODEL" ]; then
        echo "❌ Error: SwinIR model not found: $SWINIR_BASE_DIR/$SWINIR_MODEL"
        exit 1
    fi
    
    # Create upscaled directory structure (clean it first if it exists)
    if [ -d "$UPSCALED_IMAGES_DIR" ]; then
        echo "   Cleaning existing upscaled images directory..."
        rm -rf "$UPSCALED_IMAGES_DIR"/*
    fi
    mkdir -p "$UPSCALED_IMAGES_DIR"
    
    echo "Running SwinIR upscaling..."
    echo "   Input: $ORIGINAL_DIR/$ORIGINAL_IMAGES_DIR"
    echo "   Output: $ORIGINAL_DIR/$UPSCALED_IMAGES_DIR"
    echo "   Model: $SWINIR_BASE_DIR/$SWINIR_MODEL"
    echo "   Scale: ${SWINIR_SCALE}x"
    
    # Change to SwinIR directory to run inference
    cd "$SWINIR_BASE_DIR"
    
    # Run SwinIR inference
    # Format: python main_test_swinir.py --task real_sr --scale 4 --large_model --model_path <model> --folder_lq <input_dir>
    # SwinIR outputs to a results folder, so we need to handle that
    echo "Command: $SWINIR_PYTHON $SWINIR_SCRIPT --task $SWINIR_TASK --scale $SWINIR_SCALE $SWINIR_LARGE_MODEL --model_path $SWINIR_MODEL --folder_lq $ORIGINAL_DIR/$ORIGINAL_IMAGES_DIR"
    
    $SWINIR_PYTHON "$SWINIR_SCRIPT" \
        --task "$SWINIR_TASK" \
        --scale "$SWINIR_SCALE" \
        $SWINIR_LARGE_MODEL \
        --model_path "$SWINIR_MODEL" \
        --folder_lq "$ORIGINAL_DIR/$ORIGINAL_IMAGES_DIR"
    
    UPSCALE_EXIT_CODE=$?
    
    # SwinIR outputs to results/swinir_<task>_x<scale>_<model_type>/
    # For real_sr with scale 4 and large model, it's: results/swinir_real_sr_x4_large/
    SWINIR_OUTPUT_DIR="$SWINIR_BASE_DIR/results/swinir_${SWINIR_TASK}_x${SWINIR_SCALE}_large"
    
    # If the expected directory doesn't exist, try to find the most recent results directory
    if [ ! -d "$SWINIR_OUTPUT_DIR" ]; then
        echo "   Looking for SwinIR output directory..."
        # Find the most recently modified directory in results/
        SWINIR_OUTPUT_DIR=$(find "$SWINIR_BASE_DIR/results" -maxdepth 1 -type d -name "swinir_*" -printf '%T@ %p\n' 2>/dev/null | sort -rn | head -1 | cut -d' ' -f2-)
        if [ -z "$SWINIR_OUTPUT_DIR" ] || [ ! -d "$SWINIR_OUTPUT_DIR" ]; then
            # Try alternative: look for any directory containing SwinIR output files
            SWINIR_OUTPUT_DIR=$(find "$SWINIR_BASE_DIR/results" -type f -name "*_SwinIR.png" -printf '%h\n' 2>/dev/null | head -1)
        fi
    fi
    
    if [ $UPSCALE_EXIT_CODE -eq 0 ] && [ -d "$SWINIR_OUTPUT_DIR" ]; then
        echo "   Found SwinIR output directory: $SWINIR_OUTPUT_DIR"
        echo "   Copying SwinIR results to upscaled directory..."
        
        # Get list of original image filenames (without extensions) to match against
        ORIGINAL_IMAGE_NAMES=$(find "$ORIGINAL_DIR/$ORIGINAL_IMAGES_DIR" -type f \( -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.png" \) -exec basename {} \; | sed 's/\.[^.]*$//' | sort)
        ORIGINAL_COUNT=$(echo "$ORIGINAL_IMAGE_NAMES" | wc -l)
        echo "   Found $ORIGINAL_COUNT original images to match"
        
        # Copy only images that match the original scene images
        # Use process substitution to avoid subshell issues with variable counting
        COPIED_COUNT=0
        while IFS= read -r src_file; do
            # Get the base filename without _SwinIR suffix and extension
            filename=$(basename "$src_file")
            base_name=$(echo "$filename" | sed 's/_SwinIR\././' | sed 's/\.[^.]*$//')
            
            # Check if this image matches one of our original images
            if echo "$ORIGINAL_IMAGE_NAMES" | grep -q "^${base_name}$"; then
                # Remove _SwinIR suffix and extension, then add back extension
                new_filename=$(echo "$filename" | sed 's/_SwinIR\././')
                cp "$src_file" "$ORIGINAL_DIR/$UPSCALED_IMAGES_DIR/$new_filename"
                COPIED_COUNT=$((COPIED_COUNT + 1))
            fi
        done < <(find "$SWINIR_OUTPUT_DIR" -type f \( -iname "*_SwinIR.png" -o -iname "*_SwinIR.jpg" -o -iname "*_SwinIR.jpeg" \))
        
        # Also check for files without _SwinIR suffix (fallback)
        while IFS= read -r src_file; do
            filename=$(basename "$src_file")
            base_name=$(echo "$filename" | sed 's/\.[^.]*$//')
            
            # Check if this image matches one of our original images
            if echo "$ORIGINAL_IMAGE_NAMES" | grep -q "^${base_name}$"; then
                cp "$src_file" "$ORIGINAL_DIR/$UPSCALED_IMAGES_DIR/$filename"
                COPIED_COUNT=$((COPIED_COUNT + 1))
            fi
        done < <(find "$SWINIR_OUTPUT_DIR" -type f \( -iname "*.png" -o -iname "*.jpg" -o -iname "*.jpeg" \) ! -iname "*_SwinIR.*")
        
        if [ $COPIED_COUNT -eq 0 ]; then
            echo "   ⚠️  Warning: No matching images found. Trying to copy all images..."
            # Fallback: copy all images if no matches found (might be first run)
            while IFS= read -r src_file; do
                filename=$(basename "$src_file")
                new_filename=$(echo "$filename" | sed 's/_SwinIR\././')
                cp "$src_file" "$ORIGINAL_DIR/$UPSCALED_IMAGES_DIR/$new_filename"
            done < <(find "$SWINIR_OUTPUT_DIR" -type f \( -iname "*_SwinIR.png" -o -iname "*_SwinIR.jpg" -o -iname "*_SwinIR.jpeg" \))
        else
            echo "   Copied $COPIED_COUNT matching images from SwinIR output"
        fi
        
        echo "   ✅ Copied upscaled images"
    else
        echo "   ⚠️  Warning: SwinIR output directory not found: $SWINIR_OUTPUT_DIR"
        echo "   Checking for output files in results directory..."
        # Try to find any output files
        OUTPUT_FILES=$(find "$SWINIR_BASE_DIR/results" -type f \( -iname "*_SwinIR.png" -o -iname "*_SwinIR.jpg" \) 2>/dev/null | wc -l)
        if [ "$OUTPUT_FILES" -gt 0 ]; then
            echo "   Found $OUTPUT_FILES output files, but directory structure is unexpected"
            echo "   Please check: $SWINIR_BASE_DIR/results/"
        fi
    fi
    
    # Return to original directory
    cd "$ORIGINAL_DIR"
    
    if [ $UPSCALE_EXIT_CODE -ne 0 ]; then
        echo "❌ SwinIR upscaling failed"
        exit 1
    fi
    
    # Verify upscaling actually succeeded by checking if upscaled images exist
    if [ ! -d "$UPSCALED_IMAGES_DIR" ] || [ -z "$(ls -A $UPSCALED_IMAGES_DIR 2>/dev/null)" ]; then
        echo "❌ Upscaling failed - upscaled images directory is empty or missing"
        exit 1
    fi
    
    UPSCALED_COUNT=$(find "$UPSCALED_IMAGES_DIR" -type f \( -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.png" \) | wc -l)
    if [ $UPSCALED_COUNT -eq 0 ]; then
        echo "❌ Upscaling failed - no upscaled images found"
        exit 1
    fi
    
    echo "✅ Upscaling completed successfully ($UPSCALED_COUNT images upscaled)"
else
    echo "✅ Using existing upscaled images"
fi

# ============================================================================
# STEP 2: Run COLMAP on upscaled images using ns-process-data
# ============================================================================
echo ""
echo "=================================================="
echo "STEP 2: RUNNING COLMAP ON UPSCALED IMAGES"
echo "=================================================="

if [ ! -d "$UPSCALED_IMAGES_DIR" ]; then
    echo "❌ Error: Upscaled images directory not found: $UPSCALED_IMAGES_DIR"
    exit 1
fi

UPSCALED_IMAGES_PATH="$ORIGINAL_DIR/$UPSCALED_IMAGES_DIR"
COLMAP_OUTPUT_DIR="$ORIGINAL_DIR/$UPSCALED_DIR/output_colmap"

# Verify upscaled images directory exists
if [ ! -d "$UPSCALED_IMAGES_PATH" ]; then
    echo "❌ Error: Upscaled images directory not found: $UPSCALED_IMAGES_PATH"
    exit 1
fi

echo "Running ns-process-data on upscaled images..."
echo "Using: $NS_PROCESS_CMD (nerfstudio environment)"
echo "Command: $NS_PROCESS_CMD images --data $UPSCALED_IMAGES_PATH --output-dir $COLMAP_OUTPUT_DIR"
echo "Upscaled images path: $UPSCALED_IMAGES_PATH"
echo "Output directory: $COLMAP_OUTPUT_DIR"

# Run ns-process-data from current directory
cd "$ORIGINAL_DIR"

$NS_PROCESS_CMD images \
    --data "$UPSCALED_IMAGES_PATH" \
    --output-dir "$COLMAP_OUTPUT_DIR"

if [ $? -ne 0 ]; then
    echo "❌ COLMAP processing failed"
    exit 1
fi

# Check if transforms.json was generated
NS_TRANSFORMS="$COLMAP_OUTPUT_DIR/transforms.json"
if [ ! -f "$NS_TRANSFORMS" ]; then
    echo "❌ Error: transforms.json not generated at $NS_TRANSFORMS"
    exit 1
fi

echo "✅ COLMAP completed successfully"
echo "   Generated: $NS_TRANSFORMS"

# ============================================================================
# STEP 3: Convert transforms.json to 3DGS format
# ============================================================================
echo ""
echo "=================================================="
echo "STEP 3: CONVERTING TRANSFORMS TO 3DGS FORMAT"
echo "=================================================="

UPSCALED_TRANSFORMS="$ORIGINAL_DIR/$UPSCALED_DIR/transforms_upscaled.json"

echo "Converting nerfstudio format to 3DGS format..."
echo "   Input: $NS_TRANSFORMS"
echo "   Output: $UPSCALED_TRANSFORMS"

python3 "$CONVERT_TRANSFORMS_SCRIPT" "$NS_TRANSFORMS" "$UPSCALED_TRANSFORMS"

if [ $? -ne 0 ] || [ ! -f "$UPSCALED_TRANSFORMS" ]; then
    echo "❌ Error: Failed to convert transforms.json"
    exit 1
fi

echo "✅ Conversion completed successfully"
echo "   Converted: transforms_upscaled.json"

# ============================================================================
# STEP 4: Downscale camera intrinsics to original resolution
# ============================================================================
echo ""
echo "=================================================="
echo "STEP 4: DOWNSCALING CAMERA INTRINSICS"
echo "=================================================="

# Verify that the converted 3DGS format transforms file exists
if [ ! -f "$UPSCALED_TRANSFORMS" ]; then
    echo "❌ Error: Converted 3DGS format transforms not found: $UPSCALED_TRANSFORMS"
    echo "   Make sure STEP 3 (conversion) completed successfully"
    exit 1
fi

echo "Using converted 3DGS format transforms: $UPSCALED_TRANSFORMS"

# Get original image dimensions from first image
ORIGINAL_WIDTH=$(python3 -c "from PIL import Image; img = Image.open('$FIRST_IMAGE'); print(img.width)" 2>/dev/null)
ORIGINAL_HEIGHT=$(python3 -c "from PIL import Image; img = Image.open('$FIRST_IMAGE'); print(img.height)" 2>/dev/null)

if [ -z "$ORIGINAL_WIDTH" ] || [ -z "$ORIGINAL_HEIGHT" ]; then
    echo "❌ Error: Could not determine original image dimensions"
    exit 1
fi

echo "Downscaling from upscaled resolution to ${ORIGINAL_WIDTH}x${ORIGINAL_HEIGHT}"

# Use scale.py to downscale intrinsics
FINAL_TRANSFORMS="transforms_scaled.json"

# Use Python to call scale.py's rescale_intrinsics function with correct dimensions
# Note: Using the converted 3DGS format transforms_upscaled.json (not nerfstudio format)
python3 << EOF
import json
import sys
import os

# Get original dimensions from bash variables
ORIGINAL_WIDTH = $ORIGINAL_WIDTH
ORIGINAL_HEIGHT = $ORIGINAL_HEIGHT

# Add script directory to path
sys.path.insert(0, '$SCRIPT_DIR')
from scale import rescale_intrinsics

# Load upscaled transforms (3DGS format, converted from nerfstudio format)
with open('$UPSCALED_TRANSFORMS', 'r') as f:
    data = json.load(f)

# Rescale intrinsics to original resolution
scaled_data = rescale_intrinsics(data, new_width=ORIGINAL_WIDTH, new_height=ORIGINAL_HEIGHT)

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

print(f"✅ Scaled camera intrinsics from upscaled resolution to {ORIGINAL_WIDTH}x{ORIGINAL_HEIGHT}")
print(f"   Saved to: $FINAL_TRANSFORMS")
EOF

if [ $? -ne 0 ] || [ ! -f "$FINAL_TRANSFORMS" ]; then
    echo "❌ Error: Failed to scale camera intrinsics"
    exit 1
fi

echo "✅ Camera intrinsics downscaled successfully"
echo "   Output: $FINAL_TRANSFORMS"

# ============================================================================
# STEP 5: Replace original images with processed images from COLMAP output
# ============================================================================
echo ""
echo "=================================================="
echo "STEP 5: REPLACING IMAGES WITH PROCESSED IMAGES"
echo "=================================================="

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

echo "Found $PROCESSED_IMAGE_COUNT processed images in $PROCESSED_IMAGES_DIR"
echo "Replacing original images in $ORIGINAL_IMAGES_DIR with processed images..."

# Backup original images directory (optional, but safer)
ORIGINAL_IMAGES_BACKUP="${ORIGINAL_IMAGES_DIR}_backup"
if [ -d "$ORIGINAL_IMAGES_DIR" ] && [ ! -d "$ORIGINAL_IMAGES_BACKUP" ]; then
    echo "Creating backup of original images..."
    cp -r "$ORIGINAL_IMAGES_DIR" "$ORIGINAL_IMAGES_BACKUP"
    echo "✅ Backup created: $ORIGINAL_IMAGES_BACKUP"
fi

# Remove original images directory
if [ -d "$ORIGINAL_IMAGES_DIR" ]; then
    rm -rf "$ORIGINAL_IMAGES_DIR"
fi

# Copy processed images to original images directory
cp -r "$PROCESSED_IMAGES_DIR" "$ORIGINAL_IMAGES_DIR"

if [ $? -ne 0 ]; then
    echo "❌ Error: Failed to copy processed images"
    # Try to restore backup if it exists
    if [ -d "$ORIGINAL_IMAGES_BACKUP" ]; then
        echo "Attempting to restore backup..."
        rm -rf "$ORIGINAL_IMAGES_DIR"
        cp -r "$ORIGINAL_IMAGES_BACKUP" "$ORIGINAL_IMAGES_DIR"
    fi
    exit 1
fi

# Verify the replacement was successful
NEW_IMAGE_COUNT=$(find "$ORIGINAL_IMAGES_DIR" -type f \( -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.png" \) | wc -l)
if [ $NEW_IMAGE_COUNT -eq 0 ]; then
    echo "❌ Error: No images found after replacement"
    exit 1
fi

echo "✅ Images replaced successfully"
echo "   Original images directory now contains $NEW_IMAGE_COUNT processed images"
if [ -d "$ORIGINAL_IMAGES_BACKUP" ]; then
    echo "   Original images backed up to: $ORIGINAL_IMAGES_BACKUP"
fi

# ============================================================================
# STEP 6: Train 3DGS with processed images and downscaled poses
# ============================================================================
if [ "$SKIP_3DGS" = true ]; then
    echo ""
    echo "⏭️  Skipping 3DGS training (train.py not found)"
else
    echo ""
    echo "=================================================="
    echo "STEP 6: TRAINING 3DGS WITH PROCESSED IMAGES"
    echo "=================================================="
    echo "Using: $GS_PYTHON"
    echo "Scene: $SCENE_NAME"
    echo "Source: $(pwd) (with original $ORIGINAL_IMAGES_DIR and $FINAL_TRANSFORMS)"
    echo "Output: $OUTPUT_DIR"
    
    # Create output base directory and scene-specific directory
    mkdir -p "$OUTPUT_BASE_DIR"
    mkdir -p "$OUTPUT_DIR"
    
    # Copy transforms_scaled.json to transforms_train.json, transforms_test.json, transforms_val.json
    # (3DGS expects these specific filenames)
    cp "$FINAL_TRANSFORMS" "transforms_train.json"
    cp "$FINAL_TRANSFORMS" "transforms_test.json"
    cp "$FINAL_TRANSFORMS" "transforms_val.json"
    echo "✅ Created transforms_train.json, transforms_test.json, transforms_val.json"
    
    # Change to gaussian-splatting directory for training
    cd "$GAUSSIAN_SPLATTING_DIR"
    
    echo ""
    echo "🎯 Starting 3DGS training..."
    echo "   This may take a while (typically 30-60 minutes)..."
    echo ""
    
    $GS_PYTHON train.py \
        -s "$ORIGINAL_DIR" \
        -m "$OUTPUT_DIR" \
        --iterations 30000 \
        --eval
    
    if [ $? -ne 0 ]; then
        echo "❌ 3DGS training failed"
        cd "$ORIGINAL_DIR"
        exit 1
    fi
    
    echo "✅ 3DGS training completed successfully"
    echo "   Model saved to: $OUTPUT_DIR"
    
    # ============================================================================
    # STEP 7: Render images after training
    # ============================================================================
    echo ""
    echo "=================================================="
    echo "STEP 7: RENDERING IMAGES"
    echo "=================================================="
    echo "Using: $GS_PYTHON"
    echo "Model: $OUTPUT_DIR"
    echo "Source: $ORIGINAL_DIR"
    echo ""
    
    # Make sure we're in the gaussian-splatting directory for rendering
    cd "$GAUSSIAN_SPLATTING_DIR"
    
    echo "🎯 Starting rendering..."
    echo "   Rendering test and train views with --eval flag..."
    
    $GS_PYTHON render.py \
        -m "$OUTPUT_DIR" \
        -s "$ORIGINAL_DIR" \
        --eval
    
    RENDER_EXIT_CODE=$?
    
    # Return to original directory
    cd "$ORIGINAL_DIR"
    
    if [ $RENDER_EXIT_CODE -ne 0 ]; then
        echo "⚠️  Rendering failed, but training was successful"
        echo "   You can render manually later with:"
        echo "   cd $GAUSSIAN_SPLATTING_DIR && $GS_PYTHON render.py -m $OUTPUT_DIR -s $ORIGINAL_DIR --eval"
    else
        echo "✅ Rendering completed successfully"
        echo "   Rendered test images: $OUTPUT_DIR/test/ours_30000/renders/"
        echo "   Rendered train images: $OUTPUT_DIR/train/ours_30000/renders/"
    fi
    
    # Cleanup: Delete upscaled images and intermediate files after successful training
    echo ""
    echo "🧹 Cleaning up intermediate files..."
    if [ -d "$UPSCALED_DIR" ]; then
        echo "   Removing upscaled images directory: $UPSCALED_DIR"
        rm -rf "$UPSCALED_DIR"
        echo "   ✅ Removed upscaled images"
    fi
    if [ -f "$UPSCALED_TRANSFORMS" ]; then
        echo "   Removing upscaled transforms: $UPSCALED_TRANSFORMS"
        rm -f "$UPSCALED_TRANSFORMS"
        echo "   ✅ Removed upscaled transforms"
    fi
    if [ -d "$COLMAP_OUTPUT_DIR" ]; then
        echo "   Removing COLMAP output directory: $COLMAP_OUTPUT_DIR"
        rm -rf "$COLMAP_OUTPUT_DIR"
        echo "   ✅ Removed COLMAP output"
    fi
    echo "✅ Cleanup completed"
fi

# ============================================================================
# Summary
# ============================================================================
echo ""
echo "=================================================="
echo "🎉 PIPELINE COMPLETED SUCCESSFULLY!"
echo "=================================================="
echo ""
echo "📋 Results:"
echo "  ✅ Upscaled images: $UPSCALED_DIR/images/"
echo "  ✅ High-res camera poses: (converted and downscaled)"
echo "  ✅ Low-res camera poses: $FINAL_TRANSFORMS"
if [ "$SKIP_3DGS" = false ]; then
    echo "  ✅ 3DGS model: $OUTPUT_DIR/"
fi
echo ""
echo "📁 You can now:"
echo "  - Use $FINAL_TRANSFORMS with original $ORIGINAL_IMAGES_DIR for 3DGS"
if [ "$SKIP_3DGS" = false ]; then
    echo "  - View rendered images in: $OUTPUT_DIR/test/ours_30000/renders/"
    echo "  - Re-render if needed: cd $GAUSSIAN_SPLATTING_DIR && $GS_PYTHON render.py -m $OUTPUT_DIR -s $ORIGINAL_DIR --eval"
fi
echo ""


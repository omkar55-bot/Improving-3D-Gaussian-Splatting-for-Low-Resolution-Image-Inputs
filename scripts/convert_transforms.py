#!/usr/bin/env python3
"""
Convert transforms.json from nerfstudio/colmap format to 3DGS format.
"""

import json
import os
import sys
import math

def calculate_camera_angle(fl, dimension):
    """Calculate camera angle from focal length and dimension."""
    return 2 * math.atan(dimension / (2 * fl))

def convert_transforms(input_path, output_path):
    """
    Convert transforms.json from nerfstudio format to 3DGS format.
    
    Args:
        input_path: Path to nerfstudio transforms.json
        output_path: Path to save 3DGS format transforms.json
    """
    # Read input file
    with open(input_path, 'r') as f:
        data = json.load(f)
    
    # Extract camera parameters
    w = data['w']
    h = data['h']
    fl_x = data['fl_x']
    fl_y = data['fl_y']
    cx = data['cx']
    cy = data['cy']
    
    # Get distortion parameters (with defaults)
    k1 = data.get('k1', 0.0)
    k2 = data.get('k2', 0.0)
    p1 = data.get('p1', 0.0)
    p2 = data.get('p2', 0.0)
    
    # Calculate camera angles
    camera_angle_x = calculate_camera_angle(fl_x, w)
    camera_angle_y = calculate_camera_angle(fl_y, h)
    
    # Convert frames
    converted_frames = []
    for frame in data['frames']:
        # Remove file extension from file_path
        file_path = frame['file_path']
        if '.' in os.path.basename(file_path):
            # Remove extension but keep directory structure
            base_name = os.path.splitext(os.path.basename(file_path))[0]
            dir_path = os.path.dirname(file_path)
            if dir_path:
                file_path = f"{dir_path}/{base_name}"
            else:
                file_path = base_name
        
        # Create converted frame
        converted_frame = {
            'file_path': file_path,
            'transform_matrix': frame['transform_matrix']
        }
        
        # Add sharpness if present, otherwise skip (3DGS can work without it)
        if 'sharpness' in frame:
            converted_frame['sharpness'] = frame['sharpness']
        
        converted_frames.append(converted_frame)
    
    # Create output structure
    output_data = {
        'camera_angle_x': camera_angle_x,
        'camera_angle_y': camera_angle_y,
        'fl_x': fl_x,
        'fl_y': fl_y,
        'k1': k1,
        'k2': k2,
        'p1': p1,
        'p2': p2,
        'cx': cx,
        'cy': cy,
        'w': w,
        'h': h,
        'frames': converted_frames
    }
    
    # Write output file
    with open(output_path, 'w') as f:
        json.dump(output_data, f, indent=2)
    
    print(f"✅ Converted {len(converted_frames)} frames")
    print(f"   Input: {input_path}")
    print(f"   Output: {output_path}")
    print(f"   Resolution: {w}x{h}")
    print(f"   Camera angles: x={camera_angle_x:.6f}, y={camera_angle_y:.6f}")

if __name__ == "__main__":
    if len(sys.argv) < 3:
        print("Usage: python convert_transforms.py <input_transforms.json> <output_transforms.json>")
        print("Example: python convert_transforms.py transforms.json transforms_test.json")
        sys.exit(1)
    
    input_path = sys.argv[1]
    output_path = sys.argv[2]
    
    if not os.path.exists(input_path):
        print(f"❌ Error: Input file not found: {input_path}")
        sys.exit(1)
    
    convert_transforms(input_path, output_path)


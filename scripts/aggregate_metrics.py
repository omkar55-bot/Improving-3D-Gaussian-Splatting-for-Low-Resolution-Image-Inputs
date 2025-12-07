#!/usr/bin/env python3

"""
Aggregate metrics from all scenes in output directories.
Calculates average PSNR, SSIM, and LPIPS for each output directory.
"""

import json
import os
from pathlib import Path
from collections import defaultdict
import argparse

def load_scene_metrics(scene_dir):
    """Load metrics from a scene's results.json file."""
    results_file = os.path.join(scene_dir, "results.json")
    
    if not os.path.exists(results_file):
        return None
    
    try:
        with open(results_file, 'r') as f:
            data = json.load(f)
        
        # Extract metrics from the first method (usually "ours_30000")
        # Handle different possible structures
        if isinstance(data, dict):
            # Find the method key (could be "ours_30000", "ours_7000", etc.)
            method_key = None
            for key in data.keys():
                if isinstance(data[key], dict) and "PSNR" in data[key]:
                    method_key = key
                    break
            
            if method_key and method_key in data:
                metrics = data[method_key]
                if "PSNR" in metrics and "SSIM" in metrics and "LPIPS" in metrics:
                    return {
                        "PSNR": float(metrics["PSNR"]),
                        "SSIM": float(metrics["SSIM"]),
                        "LPIPS": float(metrics["LPIPS"]),
                        "method": method_key
                    }
    
    except Exception as e:
        print(f"  ⚠️  Warning: Could not load metrics from {results_file}: {e}")
    
    return None

def aggregate_metrics_for_directory(output_dir):
    """Aggregate metrics for all scenes in an output directory."""
    output_path = Path(output_dir)
    
    if not output_path.exists():
        print(f"❌ Directory not found: {output_dir}")
        return None
    
    print(f"\n📊 Processing: {output_dir}")
    print("=" * 60)
    
    # Find all scene directories
    scene_dirs = [d for d in output_path.iterdir() if d.is_dir()]
    
    if not scene_dirs:
        print(f"  ⚠️  No scene directories found")
        return None
    
    print(f"  Found {len(scene_dirs)} scene(s)")
    
    # Collect metrics from all scenes
    all_metrics = []
    scene_metrics_dict = {}
    
    for scene_dir in sorted(scene_dirs):
        scene_name = scene_dir.name
        metrics = load_scene_metrics(scene_dir)
        
        if metrics:
            all_metrics.append(metrics)
            scene_metrics_dict[scene_name] = {
                "PSNR": metrics["PSNR"],
                "SSIM": metrics["SSIM"],
                "LPIPS": metrics["LPIPS"],
                "method": metrics["method"]
            }
            print(f"  ✅ {scene_name}: PSNR={metrics['PSNR']:.4f}, SSIM={metrics['SSIM']:.4f}, LPIPS={metrics['LPIPS']:.4f}")
        else:
            print(f"  ⚠️  {scene_name}: No metrics found or invalid format")
    
    if not all_metrics:
        print(f"  ❌ No valid metrics found in any scene")
        return None
    
    # Calculate averages
    avg_psnr = sum(m["PSNR"] for m in all_metrics) / len(all_metrics)
    avg_ssim = sum(m["SSIM"] for m in all_metrics) / len(all_metrics)
    avg_lpips = sum(m["LPIPS"] for m in all_metrics) / len(all_metrics)
    
    # Create output structure
    output_data = {
        "output_directory": str(output_dir),
        "total_scenes": len(all_metrics),
        "scenes_processed": list(scene_metrics_dict.keys()),
        "average_metrics": {
            "PSNR": round(avg_psnr, 6),
            "SSIM": round(avg_ssim, 6),
            "LPIPS": round(avg_lpips, 6)
        },
        "per_scene_metrics": scene_metrics_dict
    }
    
    # Save to JSON file in the output directory
    output_file = output_path / "aggregated_metrics.json"
    with open(output_file, 'w') as f:
        json.dump(output_data, f, indent=2)
    
    print(f"\n  📈 Average Metrics:")
    print(f"     PSNR:  {avg_psnr:.6f}")
    print(f"     SSIM:  {avg_ssim:.6f}")
    print(f"     LPIPS: {avg_lpips:.6f}")
    print(f"\n  💾 Saved to: {output_file}")
    
    return output_data

def main():
    parser = argparse.ArgumentParser(description="Aggregate metrics from all scenes in output directories")
    parser.add_argument(
        '--output_dirs',
        nargs='+',
        default=[],
        help="List of output directories to process. If not provided, will look for common output directories."
    )
    args = parser.parse_args()
    
    # Strip whitespace from paths
    output_dirs = [d.strip() for d in args.output_dirs]
    
    # If no directories provided, use empty list (user must specify)
    if not output_dirs:
        print("=" * 60)
        print("📊 Aggregating Metrics from All Scenes")
        print("=" * 60)
        print("\n⚠️  No output directories specified.")
        print("   Usage: python aggregate_metrics.py --output_dirs <dir1> <dir2> ...")
        print("   Example: python aggregate_metrics.py --output_dirs ./output/scene1 ./output/scene2")
        return
    
    print("=" * 60)
    print("📊 Aggregating Metrics from All Scenes")
    print("=" * 60)
    
    all_results = {}
    
    for output_dir in output_dirs:
        result = aggregate_metrics_for_directory(output_dir)
        if result:
            all_results[output_dir] = result
    
    # Print summary
    print("\n" + "=" * 60)
    print("📋 Summary")
    print("=" * 60)
    
    for output_dir, result in all_results.items():
        avg = result["average_metrics"]
        print(f"\n{os.path.basename(output_dir)}:")
        print(f"  Scenes: {result['total_scenes']}")
        print(f"  Average PSNR:  {avg['PSNR']:.6f}")
        print(f"  Average SSIM:  {avg['SSIM']:.6f}")
        print(f"  Average LPIPS: {avg['LPIPS']:.6f}")
    
    print("\n✅ Aggregation complete!")
    print(f"   Results saved in each output directory as 'aggregated_metrics.json'")

if __name__ == "__main__":
    main()



import json
import argparse

def rescale_intrinsics(data, new_width=200, new_height=200):
    original_width = data["w"]
    original_height = data["h"]

    scale_x = new_width / original_width
    scale_y = new_height / original_height

    # Rescale focal lengths and principal points
    data["fl_x"] *= scale_x
    data["fl_y"] *= scale_y
    data["cx"] *= scale_x
    data["cy"] *= scale_y

    # Update image resolution
    data["w"] = new_width
    data["h"] = new_height

    # Recalculate field of view angles
    import math
    if "camera_angle_x" in data:
        data["camera_angle_x"] = 2 * math.atan(new_width / (2 * data["fl_x"]))
    if "camera_angle_y" in data:
        data["camera_angle_y"] = 2 * math.atan(new_height / (2 * data["fl_y"]))

    return data

def main(input_path, output_path):
    with open(input_path, "r") as f:
        data = json.load(f)

    updated_data = rescale_intrinsics(data, new_width=200, new_height=200)

    with open(output_path, "w") as f:
        json.dump(updated_data, f, indent=4)

    print(f"✅ Scaled transforms.json saved to: {output_path}")

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Scale camera intrinsics in transforms.json from 800x600 to 200x150.")
    parser.add_argument("--input", required=True, help="Path to input transforms.json")
    parser.add_argument("--output", required=True, help="Path to output scaled transforms.json")
    args = parser.parse_args()

    main(args.input, args.output)


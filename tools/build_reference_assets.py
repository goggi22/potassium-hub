"""Extract the reference fonts and render the marble shader into portable assets.

Requires numpy, Pillow, and fontTools only while building; shipped assets have no
Python dependency. Run from any directory:

    python tools/build_reference_assets.py
    python tools/build_reference_assets.py --check
    python tools/build_reference_assets.py --reference-dir PATH --imgui-assets PATH

The atlas has 64 frames at 8 fps, stored left to right in four columns and
sixteen rows. Each 558x50 frame has one pixel of extruded padding on all sides.
Use ImageRectSize=(558, 50) and ImageRectOffset=(1+(i%4)*560, 1+(i//4)*52).
"""

from __future__ import annotations

import argparse
import hashlib
from io import BytesIO
import json
import math
from pathlib import Path
import re

import numpy as np
from PIL import Image
from fontTools.ttLib import TTFont


ROOT = Path(__file__).resolve().parents[1]
WIDTH, HEIGHT = 558, 50
FRAME_COUNT, COLUMNS, ROWS, PADDING = 64, 4, 16, 1
DURATION_SECONDS = 8
CELL_WIDTH, CELL_HEIGHT = WIDTH + 2 * PADDING, HEIGHT + 2 * PADDING
GRAY_SHA256 = "2b35bac62c97f9000c7e341ff3b1158879cae0f25949741f53549572e502ee96"
FONTS = (
    ("Regular", "inter-regular.ttf", "Regular", 400, "Inter-LICENSE.txt"),
    ("Medium", "inter-medium.ttf", "Medium", 500, "Inter-LICENSE.txt"),
    ("Semibold", "inter-semibold.ttf", "SemiBold", 600, "Inter-LICENSE.txt"),
    ("Icons", "lucide.ttf", "Regular", 400, "LUCIDE-LICENSE.txt"),
)


def sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def require(condition: bool, message: str) -> None:
    if not condition:
        raise ValueError(message)


def smoothstep(low: float, high: float, value: np.ndarray) -> np.ndarray:
    t = np.clip((value - low) / (high - low), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def bilinear_clamp(image: np.ndarray, x: np.ndarray, y: np.ndarray) -> np.ndarray:
    """Sample at source-pixel coordinates; texel (0, 0) is centered at (0.5, 0.5)."""
    x = np.clip(x - 0.5, 0.0, WIDTH - 1.0)
    y = np.clip(y - 0.5, 0.0, HEIGHT - 1.0)
    x0, y0 = np.floor(x).astype(np.intp), np.floor(y).astype(np.intp)
    x1, y1 = np.minimum(x0 + 1, WIDTH - 1), np.minimum(y0 + 1, HEIGHT - 1)
    fx, fy = x - x0, y - y0
    top = image[y0, x0] * (1.0 - fx) + image[y0, x1] * fx
    bottom = image[y1, x0] * (1.0 - fx) + image[y1, x1] * fx
    return top * (1.0 - fy) + bottom * fy


def render_marble(gray: np.ndarray, phase: float) -> np.ndarray:
    """Evaluate marble.hlsl at source resolution with float64 CPU arithmetic."""
    py, px = np.mgrid[0:HEIGHT, 0:WIDTH].astype(np.float64) + 0.5
    border_x, border_y = np.minimum(px, WIDTH - px), np.minimum(py, HEIGHT - py)
    interior = smoothstep(0.0, 16.0, border_x) * smoothstep(0.0, 6.0, border_y)
    a = px * 0.014 + py * 0.052
    b = px * -0.010 + py * 0.041 + 0.65
    drift = 3.30 * (np.sin(a + phase) - np.sin(a))
    drift += 0.85 * (np.sin(b - 2.0 * phase) - np.sin(b))
    ripple = 1.40 * (np.sin(b + phase) - np.sin(b))
    ripple += 0.45 * (np.cos(a - 2.0 * phase) - np.cos(a))
    sample_x = np.clip(px + interior * (0.914 * drift + 0.407 * ripple), 0.0, WIDTH)
    sample_y = np.clip(py + interior * (-0.407 * drift + 0.914 * ripple), 0.0, HEIGHT)
    source = gray.astype(np.float64) / 255.0
    base = bilinear_clamp(source, sample_x, sample_y)
    slope = bilinear_clamp(source, sample_x + 0.407, sample_y + 0.914)
    slope -= bilinear_clamp(source, sample_x - 0.407, sample_y - 0.914)
    lamp = px * 0.023 + py * 0.047

    def highlight(angle: np.ndarray) -> np.ndarray:
        light = 0.5 + 0.5 * np.cos(angle)
        return light * light * light * light

    glint = highlight(lamp - phase) - highlight(lamp)
    shimmer = smoothstep(0.10, 0.50, base)
    shimmer *= 0.10 * base * glint + 0.14 * slope * math.sin(phase)
    value = np.rint(np.clip(base + interior * shimmer, 0.0, 1.0) * 255.0).astype(np.uint8)
    rgba = np.full((HEIGHT, WIDTH, 4), 255, dtype=np.uint8)
    rgba[:, :, :3] = value[:, :, None]
    return rgba


def png_bytes(rgba: np.ndarray) -> bytes:
    stream = BytesIO()
    Image.fromarray(rgba).save(stream, format="PNG", compress_level=9)
    return stream.getvalue()


def difference(first: np.ndarray, second: np.ndarray) -> dict:
    delta = np.abs(first[:, :, 0].astype(np.int16) - second[:, :, 0].astype(np.int16))
    return {
        "changed_pixels": int(np.count_nonzero(delta)),
        "max_channel_difference": int(delta.max()),
        "mean_absolute_channel_difference": round(float(delta.mean()), 8),
    }


def extract_fonts(header: str, reference_ui: str) -> tuple[dict, dict, dict, dict]:
    arrays = dict(re.findall(
        r"inline const unsigned char (\w+)\[\]\s*=\s*\{(.*?)\};", header, re.S
    ))
    icon_namespace = re.search(r"namespace icon\s*\{(.*?)\}", reference_ui, re.S)
    require(icon_namespace is not None, "Missing ReferenceUI::icon namespace")
    symbols = re.findall(r'(\w+)\s*=\s*"\\u([0-9a-fA-F]{4})"', icon_namespace[1])
    require(len(symbols) == 16, "Expected all 16 reference icon symbols")
    outputs, metadata, icons, families = {}, {}, {}, {}
    for symbol, filename, face_name, weight, license_name in FONTS:
        require(symbol in arrays, f"Missing MenuFonts::{symbol}")
        data = bytes(int(value, 16) for value in re.findall(r"0x([0-9a-fA-F]{2})", arrays[symbol]))
        with TTFont(BytesIO(data), checkChecksums=2) as font:
            cmap = font.getBestCmap()
            require(cmap is not None, f"Missing Unicode cmap in {filename}")
            require(font["OS/2"].usWeightClass == weight, f"Unexpected weight in {filename}")
            is_icon = symbol == "Icons"
            family = "lucide" if is_icon else "Inter"
            if is_icon:
                for name, hex_codepoint in symbols:
                    codepoint = int(hex_codepoint, 16)
                    require(codepoint in cmap, f"Missing {name} (U+{codepoint:04X}) in Lucide")
                    icons[name] = {
                        "codepoint": codepoint,
                        "unicode": f"U+{codepoint:04X}",
                        "glyph_name": cmap[codepoint],
                        "glyph_id": font.getGlyphID(cmap[codepoint]),
                    }
            else:
                require(all(cp in cmap for cp in range(32, 127)), f"Missing ASCII in {filename}")
            metadata[filename] = {
                "kind": "font",
                "family": family,
                "embedded_family": font["name"].getDebugName(1),
                "embedded_subfamily": font["name"].getDebugName(2),
                "postscript_name": font["name"].getDebugName(6),
                "weight": weight,
                "style": "normal",
                "glyph_count": int(font["maxp"].numGlyphs),
                "mapped_codepoints": len(cmap),
                "license": license_name,
                "source_array": f"MenuFonts::{symbol}",
            }
            families.setdefault(family, {"name": family, "faces": []})["faces"].append({
                "name": face_name, "weight": weight, "style": "normal", "file": filename,
            })
        outputs[filename] = data
    return outputs, metadata, icons, families


def build(reference_dir: Path, imgui_assets: Path) -> tuple[dict, dict]:
    inputs = {
        "fonts_header": reference_dir / "menu_fonts.hpp",
        "reference_ui": reference_dir / "reference_ui.hpp",
        "marble_header": reference_dir / "menu_marble_data.hpp",
        "adapted_shader": reference_dir / "menu_marble.cpp",
        "marble_pgm": imgui_assets / "source" / "marble.pgm",
        "original_shader": imgui_assets / "shaders" / "marble.hlsl",
    }
    raw = {name: path.read_bytes() for name, path in inputs.items()}
    original_shader = raw["original_shader"].decode("utf-8").replace("\r\n", "\n").strip()
    shader_match = re.search(r'R"hlsl\((.*?)\)hlsl"', raw["adapted_shader"].decode("utf-8"), re.S)
    require(shader_match is not None, "Missing embedded adapted shader")
    adapted_shader = shader_match[1].replace("\r\n", "\n").strip()
    require(original_shader == adapted_shader, "Original and adapted marble shader equations differ")
    with Image.open(BytesIO(raw["marble_pgm"])) as image:
        require(image.mode == "L" and image.size == (WIDTH, HEIGHT), "Expected original 558x50 grayscale PGM")
        gray = np.array(image)
        original_rgba = np.array(image.convert("RGBA"))
    require(sha256(gray.tobytes()) == GRAY_SHA256, "Source marble grayscale fingerprint differs")
    embedded_words = re.search(
        r"Pixels\[Width\s*\*\s*Height\]\s*=\s*\{(.*?)\};",
        raw["marble_header"].decode("utf-8"), re.S,
    )
    require(embedded_words is not None, "Missing embedded marble RGBA pixels")
    embedded_rgba = np.array(
        [int(value, 16) for value in re.findall(r"0x([0-9a-fA-F]{8})u", embedded_words[1])],
        dtype="<u4",
    ).view(np.uint8).reshape(HEIGHT, WIDTH, 4)
    require(np.array_equal(original_rgba, embedded_rgba), "PGM and adapted embedded texture differ")

    outputs, metadata, icons, families = extract_fonts(
        raw["fonts_header"].decode("utf-8"), raw["reference_ui"].decode("utf-8")
    )
    for license_name in ("Inter-LICENSE.txt", "LUCIDE-LICENSE.txt"):
        outputs[license_name] = (reference_dir / "menu_licenses" / license_name).read_bytes()
        metadata[license_name] = {"kind": "license"}
    outputs["marble.hlsl"] = raw["original_shader"]
    metadata["marble.hlsl"] = {"kind": "shader_reference", "matches_adapted_shader": True}

    frames = [render_marble(gray, math.tau * index / FRAME_COUNT) for index in range(FRAME_COUNT)]
    require(np.array_equal(frames[0], original_rgba), "Rendered phase zero differs from the original PGM")
    loop_endpoint = render_marble(gray, math.tau)
    require(np.array_equal(loop_endpoint, frames[0]), "Full-turn loop endpoint differs from frame zero")
    require(len({sha256(frame.tobytes()) for frame in frames}) == FRAME_COUNT, "Repeated animation frames")
    require(all(np.all(frame[:, :, 3] == 255) for frame in frames), "Marble must remain opaque")

    atlas = np.empty((CELL_HEIGHT * ROWS, CELL_WIDTH * COLUMNS, 4), dtype=np.uint8)
    frame_records = []
    for index, frame in enumerate(frames):
        cell_x, cell_y = index % COLUMNS * CELL_WIDTH, index // COLUMNS * CELL_HEIGHT
        padded = np.pad(frame, ((PADDING, PADDING), (PADDING, PADDING), (0, 0)), mode="edge")
        atlas[cell_y:cell_y + CELL_HEIGHT, cell_x:cell_x + CELL_WIDTH] = padded
        frame_records.append({
            "index": index,
            "time_seconds": index * DURATION_SECONDS / FRAME_COUNT,
            "phase_radians": math.tau * index / FRAME_COUNT,
            "rect": {"x": cell_x + PADDING, "y": cell_y + PADDING, "width": WIDTH, "height": HEIGHT},
            "rgba_sha256": sha256(frame.tobytes()),
        })
    require(max(atlas.shape[:2]) <= 4096, "Atlas exceeds the 4096-pixel texture limit")
    outputs["marble.png"], outputs["marble-loop.png"] = png_bytes(original_rgba), png_bytes(atlas)
    for filename, pixels in (("marble.png", original_rgba), ("marble-loop.png", atlas)):
        with Image.open(BytesIO(outputs[filename])) as image:
            require(image.mode == "RGBA" and np.array_equal(np.array(image), pixels), f"PNG roundtrip failed: {filename}")
        metadata[filename] = {
            "kind": "image", "width": pixels.shape[1], "height": pixels.shape[0],
            "mode": "RGBA", "rgba_sha256": sha256(pixels.tobytes()),
        }
    for frame_record, expected in zip(frame_records, frames):
        rect = frame_record["rect"]
        actual = atlas[rect["y"]:rect["y"] + HEIGHT, rect["x"]:rect["x"] + WIDTH]
        require(np.array_equal(actual, expected), f"Atlas frame {frame_record['index']} differs")
    for filename, data in outputs.items():
        metadata[filename].update({"bytes": len(data), "sha256": sha256(data)})

    consecutive = [difference(frames[index], frames[(index + 1) % FRAME_COUNT]) for index in range(FRAME_COUNT)]
    verification = {
        "source_grayscale_sha256": GRAY_SHA256,
        "source_matches_adapted_embedded_rgba": True,
        "frame_zero_matches_original_rgba": True,
        "full_turn_endpoint_matches_frame_zero": True,
        "all_frame_rectangles_verified": True,
        "all_frames_opaque": True,
        "unique_frames": FRAME_COUNT,
        "quarter_turn_vs_zero": difference(frames[0], frames[16]),
        "half_turn_vs_zero": difference(frames[0], frames[32]),
        "last_frame_vs_zero": consecutive[-1],
        "consecutive_frame_mean_difference_range": [
            min(item["mean_absolute_channel_difference"] for item in consecutive),
            max(item["mean_absolute_channel_difference"] for item in consecutive),
        ],
        "original_and_adapted_shader_match": True,
        "png_roundtrips_verified": True,
    }
    manifest = {
        "schema_version": 1,
        "generator": "tools/build_reference_assets.py",
        "source_sha256": {name: sha256(data) for name, data in raw.items()},
        "assets": metadata,
        "font_families": families,
        "icons": icons,
        "marble": {
            "static": "marble.png", "animation": "marble-loop.png", "fallback": "marble.png",
            "frame_count": FRAME_COUNT, "duration_seconds": DURATION_SECONDS,
            "frames_per_second": FRAME_COUNT / DURATION_SECONDS,
            "columns": COLUMNS, "rows": ROWS, "layout": "row-major", "frame_index_base": 0,
            "frame_width": WIDTH, "frame_height": HEIGHT,
            "padding_pixels": PADDING, "padding_mode": "edge extrusion",
            "cell_width": CELL_WIDTH, "cell_height": CELL_HEIGHT,
            "atlas_width": atlas.shape[1], "atlas_height": atlas.shape[0],
            "image_rect_size": [WIDTH, HEIGHT],
            "image_rect_offset": "[1 + (i % 4) * 560, 1 + floor(i / 4) * 52]",
            "frame_at_seconds": "floor((seconds % 8) * 8)",
            "sampling": {
                "filter": "bilinear", "address_mode": "clamp", "texel_centers": True,
                "cpu_precision": "float64", "output": "RGBA8 UNORM, rounded to nearest",
                "tangent": [0.914, -0.407], "normal": [0.407, 0.914],
                "note": "Same shader equations; nonzero phases are CPU samples, not captured GPU pixels.",
            },
            "frames": frame_records,
        },
        "runtime": {
            "image": "Load with getcustomasset into ImageLabel.Image; update ImageRectOffset for each frame.",
            "font": "For each font_families face, replace file with assetId=getcustomasset(fontPath), JSONEncode the family, write the JSON, then call Font.new(getcustomasset(jsonPath), Enum.FontWeight[weightName], Enum.FontStyle.Normal).",
            "font_weight_names": {"400": "Regular", "500": "Medium", "600": "SemiBold"},
            "icon": "Use utf8.char(icons[name].codepoint) with the lucide font family; glyph IDs are metadata only.",
        },
        "verification": verification,
    }
    outputs["manifest.json"] = (json.dumps(manifest, indent=2, ensure_ascii=True) + "\n").encode("utf-8")
    return outputs, manifest


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--reference-dir", type=Path, default=ROOT.parent / "blockpost_internal")
    parser.add_argument(
        "--imgui-assets", type=Path,
        default=Path.home() / "Downloads" / "exDesktop" / "Cum" / "Imgui" / "assets",
    )
    parser.add_argument("--output", type=Path, default=ROOT / "assets" / "reference")
    parser.add_argument("--check", action="store_true", help="Verify generated files without writing")
    args = parser.parse_args()
    outputs, manifest = build(args.reference_dir, args.imgui_assets)
    if args.check:
        different = [name for name, data in outputs.items()
                     if not (args.output / name).is_file() or (args.output / name).read_bytes() != data]
        if different:
            parser.exit(1, "Reference assets differ: " + ", ".join(different) + "\n")
    else:
        args.output.mkdir(parents=True, exist_ok=True)
        for name, data in outputs.items():
            destination = args.output / name
            if not destination.is_file() or destination.read_bytes() != data:
                destination.write_bytes(data)
    verb = "Verified" if args.check else "Generated"
    print(f"{verb} {len(outputs)} files in {args.output}")
    print(f"Marble: {WIDTH}x{HEIGHT}, {FRAME_COUNT} frames / {DURATION_SECONDS}s, "
          f"{COLUMNS}x{ROWS} atlas {CELL_WIDTH * COLUMNS}x{CELL_HEIGHT * ROWS}, {PADDING}px padding")
    print(json.dumps(manifest["verification"], indent=2))
    print("Lucide: " + ", ".join(
        f"{name}={icon['unicode']} (glyph {icon['glyph_id']})"
        for name, icon in manifest["icons"].items()
    ))


if __name__ == "__main__":
    main()

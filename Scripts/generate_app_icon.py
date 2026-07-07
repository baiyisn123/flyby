#!/usr/bin/env python3
from __future__ import annotations

import argparse
import json
import math
import struct
import zlib
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
ASSET_ROOT = ROOT / "Sources/FlyByApp/Resources/Assets.xcassets"
APP_ICON_ROOT = ASSET_ROOT / "AppIcon.appiconset"
BASE_SIZE = 1024
OUTPUT_SIZES = [16, 32, 64, 128, 256, 512, 1024]

Color = tuple[int, int, int, int]
PixelBuffer = list[list[Color]]


def clamp(value: float, lower: float = 0.0, upper: float = 1.0) -> float:
    return min(upper, max(lower, value))


def mix(a: float, b: float, t: float) -> float:
    return a + (b - a) * t


def mix_color(a: Color, b: Color, t: float) -> Color:
    return (
        round(mix(a[0], b[0], t)),
        round(mix(a[1], b[1], t)),
        round(mix(a[2], b[2], t)),
        round(mix(a[3], b[3], t)),
    )


def blend(dst: Color, src: Color, alpha: float = 1.0) -> Color:
    src_alpha = (src[3] / 255.0) * alpha
    dst_alpha = dst[3] / 255.0
    out_alpha = src_alpha + dst_alpha * (1.0 - src_alpha)
    if out_alpha <= 0:
        return (0, 0, 0, 0)

    red = (src[0] * src_alpha + dst[0] * dst_alpha * (1.0 - src_alpha)) / out_alpha
    green = (src[1] * src_alpha + dst[1] * dst_alpha * (1.0 - src_alpha)) / out_alpha
    blue = (src[2] * src_alpha + dst[2] * dst_alpha * (1.0 - src_alpha)) / out_alpha
    return (round(red), round(green), round(blue), round(out_alpha * 255.0))


def rounded_rect_alpha(x: float, y: float, size: int, radius: float) -> float:
    half = size / 2.0
    px = abs(x - half) - (half - radius)
    py = abs(y - half) - (half - radius)
    outside_x = max(px, 0.0)
    outside_y = max(py, 0.0)
    outside = math.hypot(outside_x, outside_y) - radius
    inside = min(max(px, py), 0.0) + outside
    return clamp(0.5 - inside / 3.0)


def background_color(x: float, y: float, size: int) -> Color:
    nx = x / size
    ny = y / size
    # Smooth diagonal sky gradient: bright blue (top-left) to deep indigo (bottom-right).
    t = clamp(nx * 0.35 + ny * 0.75)
    color = mix_color((96, 143, 247, 255), (44, 62, 140, 255), t)
    # Soft sheen near the top-left for a premium, dimensional feel.
    highlight = clamp(1.0 - math.hypot(nx - 0.30, ny - 0.24) / 0.85)
    color = mix_color(color, (190, 213, 255, 255), highlight * 0.20)
    return color


def put_pixel(pixels: PixelBuffer, x: int, y: int, color: Color, alpha: float = 1.0) -> None:
    size = len(pixels)
    if x < 0 or y < 0 or x >= size or y >= size:
        return
    pixels[y][x] = blend(pixels[y][x], color, alpha)


def draw_segment(
    pixels: PixelBuffer,
    start: tuple[float, float],
    end: tuple[float, float],
    width: float,
    color: Color,
    alpha: float = 1.0,
) -> None:
    size = len(pixels)
    min_x = max(0, math.floor(min(start[0], end[0]) - width - 3))
    max_x = min(size - 1, math.ceil(max(start[0], end[0]) + width + 3))
    min_y = max(0, math.floor(min(start[1], end[1]) - width - 3))
    max_y = min(size - 1, math.ceil(max(start[1], end[1]) + width + 3))
    vx = end[0] - start[0]
    vy = end[1] - start[1]
    length_sq = vx * vx + vy * vy
    if length_sq == 0:
        return

    for y in range(min_y, max_y + 1):
        for x in range(min_x, max_x + 1):
            wx = x + 0.5 - start[0]
            wy = y + 0.5 - start[1]
            t = clamp((wx * vx + wy * vy) / length_sq)
            px = start[0] + vx * t
            py = start[1] + vy * t
            distance = math.hypot(x + 0.5 - px, y + 0.5 - py)
            edge = clamp((width / 2.0 + 1.2 - distance) / 2.4)
            if edge > 0:
                fade = alpha * edge * (0.32 + 0.68 * t)
                put_pixel(pixels, x, y, color, fade)


def point_in_polygon(x: float, y: float, points: list[tuple[float, float]]) -> bool:
    inside = False
    previous_x, previous_y = points[-1]
    for current_x, current_y in points:
        crosses = (current_y > y) != (previous_y > y)
        if crosses:
            slope_x = (previous_x - current_x) * (y - current_y) / (previous_y - current_y) + current_x
            if x < slope_x:
                inside = not inside
        previous_x, previous_y = current_x, current_y
    return inside


def draw_polygon(pixels: PixelBuffer, points: list[tuple[float, float]], color: Color, alpha: float = 1.0) -> None:
    size = len(pixels)
    min_x = max(0, math.floor(min(point[0] for point in points)) - 2)
    max_x = min(size - 1, math.ceil(max(point[0] for point in points)) + 2)
    min_y = max(0, math.floor(min(point[1] for point in points)) - 2)
    max_y = min(size - 1, math.ceil(max(point[1] for point in points)) + 2)

    for y in range(min_y, max_y + 1):
        for x in range(min_x, max_x + 1):
            coverage = 0.0
            for offset_x, offset_y in ((0.25, 0.25), (0.75, 0.25), (0.25, 0.75), (0.75, 0.75)):
                if point_in_polygon(x + offset_x, y + offset_y, points):
                    coverage += 0.25
            if coverage > 0:
                put_pixel(pixels, x, y, color, alpha * coverage)


def draw_capsule(
    pixels: PixelBuffer,
    start: tuple[float, float],
    end: tuple[float, float],
    width: float,
    color: Color,
    alpha: float = 1.0,
) -> None:
    draw_segment(pixels, start, end, width, color, alpha)


def draw_circle(pixels: PixelBuffer, center: tuple[float, float], radius: float, color: Color, alpha: float = 1.0) -> None:
    size = len(pixels)
    min_x = max(0, math.floor(center[0] - radius - 2))
    max_x = min(size - 1, math.ceil(center[0] + radius + 2))
    min_y = max(0, math.floor(center[1] - radius - 2))
    max_y = min(size - 1, math.ceil(center[1] + radius + 2))
    for y in range(min_y, max_y + 1):
        for x in range(min_x, max_x + 1):
            distance = math.hypot(x + 0.5 - center[0], y + 0.5 - center[1])
            edge = clamp((radius + 1.0 - distance) / 2.0)
            if edge > 0:
                put_pixel(pixels, x, y, color, alpha * edge)


def rotated_point(
    origin: tuple[float, float],
    forward: tuple[float, float],
    right: tuple[float, float],
    local_x: float,
    local_y: float,
) -> tuple[float, float]:
    return (
        origin[0] + forward[0] * local_x + right[0] * local_y,
        origin[1] + forward[1] * local_x + right[1] * local_y,
    )


def draw_icon_base() -> PixelBuffer:
    pixels: PixelBuffer = [[(0, 0, 0, 0) for _ in range(BASE_SIZE)] for _ in range(BASE_SIZE)]
    radius = BASE_SIZE * 0.225

    for y in range(BASE_SIZE):
        for x in range(BASE_SIZE):
            alpha = rounded_rect_alpha(x + 0.5, y + 0.5, BASE_SIZE, radius)
            if alpha <= 0:
                continue
            color = background_color(x + 0.5, y + 0.5, BASE_SIZE)
            put_pixel(pixels, x, y, color, alpha)

    # A paper plane climbing toward the upper right.
    origin = (500.0, 512.0)
    forward = (0.8, -0.6)
    right = (-forward[1], forward[0])

    nose = rotated_point(origin, forward, right, 236, 0)
    wing_left = rotated_point(origin, forward, right, -204, -224)
    wing_right = rotated_point(origin, forward, right, -204, 224)
    notch = rotated_point(origin, forward, right, -64, 0)

    # Soft drop shadow, offset down-right so the plane reads as floating.
    def shadowed(point: tuple[float, float]) -> tuple[float, float]:
        return (point[0] + 26.0, point[1] + 34.0)

    draw_polygon(pixels, [shadowed(nose), shadowed(wing_left), shadowed(notch)], (8, 16, 44, 255), 0.16)
    draw_polygon(pixels, [shadowed(nose), shadowed(wing_right), shadowed(notch)], (8, 16, 44, 255), 0.16)

    # Brand-green motion trail behind the tail, fading away from the plane.
    trail_near = rotated_point(origin, forward, right, -150, 0)
    trail_mid = rotated_point(origin, forward, right, -300, 0)
    trail_far = rotated_point(origin, forward, right, -450, 0)
    draw_segment(pixels, trail_mid, trail_near, 30, (122, 233, 178, 255), 0.55)
    draw_segment(pixels, trail_far, trail_mid, 20, (122, 233, 178, 255), 0.30)

    # Two folded facets share the nose-to-notch crease: a bright upper wing and a
    # slightly shaded lower wing, so the plane reads as a folded sheet of paper.
    draw_polygon(pixels, [nose, wing_left, notch], (249, 251, 255, 255), 1.0)
    draw_polygon(pixels, [nose, wing_right, notch], (203, 216, 238, 255), 1.0)

    return pixels


def downsample(pixels: PixelBuffer, target_size: int) -> PixelBuffer:
    if target_size == BASE_SIZE:
        return pixels

    scale = BASE_SIZE // target_size
    result: PixelBuffer = [[(0, 0, 0, 0) for _ in range(target_size)] for _ in range(target_size)]
    divisor = scale * scale

    for y in range(target_size):
        for x in range(target_size):
            red = green = blue = alpha = 0
            for sy in range(scale):
                for sx in range(scale):
                    pixel = pixels[y * scale + sy][x * scale + sx]
                    red += pixel[0]
                    green += pixel[1]
                    blue += pixel[2]
                    alpha += pixel[3]
            result[y][x] = (
                round(red / divisor),
                round(green / divisor),
                round(blue / divisor),
                round(alpha / divisor),
            )
    return result


def png_chunk(kind: bytes, payload: bytes) -> bytes:
    return struct.pack(">I", len(payload)) + kind + payload + struct.pack(">I", zlib.crc32(kind + payload) & 0xFFFFFFFF)


def png_bytes(pixels: PixelBuffer) -> bytes:
    size = len(pixels)
    raw_rows = []
    for row in pixels:
        raw_rows.append(b"\x00" + b"".join(bytes(pixel) for pixel in row))
    payload = b"".join(raw_rows)
    data = b"\x89PNG\r\n\x1a\n"
    data += png_chunk(b"IHDR", struct.pack(">IIBBBBB", size, size, 8, 6, 0, 0, 0))
    data += png_chunk(b"IDAT", zlib.compress(payload, 9))
    data += png_chunk(b"IEND", b"")
    return data


def json_bytes(payload: object) -> bytes:
    return (json.dumps(payload, indent=2) + "\n").encode("utf-8")


def app_icon_entries() -> list[tuple[str, str, str]]:
    return [
        ("16x16", "1x", "flyby-app-icon-16.png"),
        ("16x16", "2x", "flyby-app-icon-32.png"),
        ("32x32", "1x", "flyby-app-icon-32.png"),
        ("32x32", "2x", "flyby-app-icon-64.png"),
        ("128x128", "1x", "flyby-app-icon-128.png"),
        ("128x128", "2x", "flyby-app-icon-256.png"),
        ("256x256", "1x", "flyby-app-icon-256.png"),
        ("256x256", "2x", "flyby-app-icon-512.png"),
        ("512x512", "1x", "flyby-app-icon-512.png"),
        ("512x512", "2x", "flyby-app-icon-1024.png"),
    ]


def asset_catalog_contents() -> dict[str, object]:
    return {"info": {"author": "xcode", "version": 1}}


def app_icon_contents() -> dict[str, object]:
    return {
        "images": [
            {
                "filename": filename,
                "idiom": "mac",
                "scale": scale,
                "size": size,
            }
            for size, scale, filename in app_icon_entries()
        ],
        "info": {
            "author": "xcode",
            "version": 1,
        },
    }


def expected_files() -> dict[Path, bytes]:
    files: dict[Path, bytes] = {
        ASSET_ROOT / "Contents.json": json_bytes(asset_catalog_contents()),
        APP_ICON_ROOT / "Contents.json": json_bytes(app_icon_contents()),
    }
    base = draw_icon_base()
    for size in OUTPUT_SIZES:
        icon = downsample(base, size)
        files[APP_ICON_ROOT / f"flyby-app-icon-{size}.png"] = png_bytes(icon)
    return files


def write_expected_files(files: dict[Path, bytes]) -> None:
    for path, data in files.items():
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data)


def stale_files(files: dict[Path, bytes]) -> list[str]:
    stale = []
    for path, expected in files.items():
        if not path.exists():
            stale.append(f"missing {path.relative_to(ROOT)}")
            continue
        if path.read_bytes() != expected:
            stale.append(f"stale {path.relative_to(ROOT)}")
    return stale


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Generate or verify FlyBy's macOS AppIcon asset catalog."
    )
    parser.add_argument(
        "--check",
        action="store_true",
        help="verify the generated AppIcon asset catalog is already up to date",
    )
    return parser.parse_args()


def main() -> int:
    args = parse_args()
    files = expected_files()
    if args.check:
        stale = stale_files(files)
        if stale:
            print("App icon asset catalog is stale:")
            for item in stale:
                print(f"- {item}")
            print("Run Scripts/generate_app_icon.py to refresh it.")
            return 1
        print("App icon asset catalog is up to date.")
        return 0

    write_expected_files(files)
    print(f"Generated {APP_ICON_ROOT.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

#!/usr/bin/env python3
"""Measure FlyBy panel screenshots against concept references.

The script intentionally uses screenshot-space regions instead of UI source
geometry: the owner supplies real menu screenshots, and this keeps the same
measurement ruler reusable across manual iterations.
"""

from __future__ import annotations

import argparse
import json
import math
from dataclasses import dataclass
from pathlib import Path
from typing import Iterable

from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFont, ImageStat


Rect = tuple[float, float, float, float]


REGIONS: dict[str, dict[str, Rect]] = {
    "history": {
        "header_bg": (0.55, 0.055, 0.74, 0.105),
        "body_bg_top": (0.08, 0.155, 0.92, 0.195),
        "body_bg_mid": (0.08, 0.520, 0.92, 0.560),
        "today_card_fill": (0.20, 0.265, 0.80, 0.470),
        "today_card_edge": (0.08, 0.205, 0.92, 0.235),
        "milestone_card_fill": (0.18, 0.620, 0.82, 0.720),
        "clear_button_fill": (0.20, 0.795, 0.80, 0.840),
        "bottom_bar_bg": (0.12, 0.900, 0.88, 0.960),
    },
    "timer": {
        "header_bg": (0.55, 0.055, 0.74, 0.105),
        "hero_sky": (0.14, 0.160, 0.86, 0.250),
        "hero_warm_horizon": (0.14, 0.285, 0.86, 0.335),
        "body_bg": (0.10, 0.360, 0.90, 0.430),
        "timer_digits": (0.32, 0.425, 0.68, 0.505),
        "primary_button": (0.12, 0.735, 0.88, 0.800),
        "bottom_bar_bg": (0.12, 0.900, 0.88, 0.960),
    },
    "connect": {
        "header_bg": (0.55, 0.055, 0.74, 0.105),
        "body_bg_top": (0.10, 0.155, 0.90, 0.215),
        "codex_card_fill": (0.20, 0.270, 0.80, 0.360),
        "claude_card_fill": (0.20, 0.430, 0.80, 0.525),
        "secondary_button": (0.28, 0.585, 0.72, 0.635),
        "bottom_bar_bg": (0.12, 0.900, 0.88, 0.960),
    },
}


@dataclass(frozen=True)
class PanelPair:
    name: str
    actual: Path
    concept: Path
    actual_bounds_override: tuple[int, int, int, int] | None = None
    concept_bounds_override: tuple[int, int, int, int] | None = None


@dataclass(frozen=True)
class ElementBox:
    identifier: int
    name: str
    x: float
    y: float
    width: float
    height: float
    color: str


HISTORY_ELEMENTS: tuple[ElementBox, ...] = (
    ElementBox(0, "arrow", 195, 0, 29, 15, "red"),
    ElementBox(1, "panel", 0, 11.7, 420, 668, "blue"),
    ElementBox(2, "header divider", 0, 75.8, 420, 1, "green"),
    ElementBox(3, "brand icon", 27.9, 29.5, 31.2, 31.8, "orange"),
    ElementBox(4, "FlyBy", 70.7, 34.5, 70, 27, "purple"),
    ElementBox(5, "status dot", 143.8, 41.8, 8.5, 8.5, "red"),
    ElementBox(6, "status text", 154.3, 36.8, 46, 21, "green"),
    ElementBox(7, "gear", 316.9, 32.3, 27.9, 27.9, "green"),
    ElementBox(8, "power", 365.4, 32.9, 25.6, 26.2, "orange"),
    ElementBox(9, "today title", 26.2, 99.7, 54, 25, "purple"),
    ElementBox(10, "recent card", 25.6, 130.3, 368.7, 235.6, "red"),
    ElementBox(11, "row1 icon", 41, 153, 45, 45, "blue"),
    ElementBox(12, "row1 title", 101.4, 150.8, 248, 24, "green"),
    ElementBox(13, "row1 meta", 101.4, 180.2, 130, 19, "orange"),
    ElementBox(14, "row1 time", 342, 162.1, 40, 19, "purple"),
    ElementBox(15, "row1 divider", 40.7, 212.8, 338.7, 1, "red"),
    ElementBox(16, "row2 icon", 40.5, 228.8, 45, 45, "blue"),
    ElementBox(17, "row2 title", 101.9, 226.4, 82, 24, "green"),
    ElementBox(18, "row2 meta", 101.9, 256.2, 136, 19, "orange"),
    ElementBox(19, "row2 time", 342, 241.2, 40, 19, "purple"),
    ElementBox(20, "row2 divider", 40.7, 289.1, 338.7, 1, "red"),
    ElementBox(21, "row3 icon", 40.7, 304.8, 45, 45, "blue"),
    ElementBox(22, "row3 title", 101.9, 302.1, 82, 24, "green"),
    ElementBox(23, "row3 meta", 101.9, 332, 136, 19, "orange"),
    ElementBox(24, "row3 time", 342, 318.1, 40, 19, "purple"),
    ElementBox(25, "recent card bottom", 25.6, 365.0, 368.7, 1, "red"),
    ElementBox(26, "milestone title", 26.2, 383.2, 84, 25, "blue"),
    ElementBox(27, "milestone card", 25.6, 421.7, 368.7, 87.4, "green"),
    ElementBox(28, "flag", 57.5, 452.35, 24, 27.3, "orange"),
    ElementBox(29, "303", 116.4, 438, 50, 31, "purple"),
    ElementBox(30, "flights label", 115.6, 471.8, 64, 20, "red"),
    ElementBox(31, "milestone divider", 209.4, 436.2, 1, 60.7, "blue"),
    ElementBox(32, "flame", 243.6, 452.3, 24, 29, "green"),
    ElementBox(33, "streak value", 299.6, 438, 26, 31, "orange"),
    ElementBox(34, "streak label", 299.8, 471.8, 76, 20, "purple"),
    ElementBox(35, "clear button", 25.6, 539.2, 368.7, 42.9, "red"),
    ElementBox(36, "footer divider", 0, 602.7, 420, 1, "blue"),
    ElementBox(37, "timer icon", 59, 618.3, 27.3, 27.3, "green"),
    ElementBox(38, "timer label", 57.4, 647.3, 31, 18, "orange"),
    ElementBox(39, "hooks icon", 194.4, 618.3, 27.9, 27.9, "purple"),
    ElementBox(40, "hooks label", 192.2, 647.3, 31, 18, "red"),
    ElementBox(41, "history icon", 328.6, 617.7, 28, 28, "blue"),
    ElementBox(42, "history label", 327, 647.8, 31, 18, "green"),
)


ELEMENT_BOXES: dict[str, tuple[ElementBox, ...]] = {
    "history": HISTORY_ELEMENTS,
}


ELEMENT_COLORS: dict[str, tuple[int, int, int]] = {
    "red": (255, 47, 57),
    "blue": (0, 137, 255),
    "green": (40, 205, 120),
    "orange": (255, 149, 0),
    "purple": (191, 64, 255),
}


def srgb_channel_to_linear(value: float) -> float:
    value = value / 255.0
    if value <= 0.04045:
        return value / 12.92
    return ((value + 0.055) / 1.055) ** 2.4


def rgb_to_lab(rgb: tuple[float, float, float]) -> tuple[float, float, float]:
    r = srgb_channel_to_linear(rgb[0])
    g = srgb_channel_to_linear(rgb[1])
    b = srgb_channel_to_linear(rgb[2])

    x = (r * 0.4124564 + g * 0.3575761 + b * 0.1804375) / 0.95047
    y = (r * 0.2126729 + g * 0.7151522 + b * 0.0721750) / 1.00000
    z = (r * 0.0193339 + g * 0.1191920 + b * 0.9503041) / 1.08883

    def pivot(value: float) -> float:
        if value > 0.008856:
            return value ** (1.0 / 3.0)
        return (7.787 * value) + (16.0 / 116.0)

    fx = pivot(x)
    fy = pivot(y)
    fz = pivot(z)
    return ((116.0 * fy) - 16.0, 500.0 * (fx - fy), 200.0 * (fy - fz))


def delta_e(actual_rgb: tuple[float, float, float], concept_rgb: tuple[float, float, float]) -> float:
    actual_lab = rgb_to_lab(actual_rgb)
    concept_lab = rgb_to_lab(concept_rgb)
    return math.sqrt(sum((actual_lab[index] - concept_lab[index]) ** 2 for index in range(3)))


def composite_to_rgb(image: Image.Image) -> Image.Image:
    if image.mode == "RGBA":
        background = Image.new("RGBA", image.size, (255, 255, 255, 255))
        return Image.alpha_composite(background, image).convert("RGB")
    return image.convert("RGB")


def open_rgb(path: Path) -> Image.Image:
    return composite_to_rgb(Image.open(path))


def panel_bounds(image: Image.Image) -> tuple[int, int, int, int]:
    if image.mode == "RGBA":
        alpha_mask = image.getchannel("A").point(lambda value: 255 if value > 10 else 0)
        bounds = alpha_mask.getbbox()
        if bounds is not None:
            return bounds

    bright_mask = image.convert("L").point(lambda value: 255 if value > 130 else 0)
    bounds = bright_mask.getbbox()
    if bounds is None:
        return (0, 0, image.width, image.height)
    return bounds


def resolve_panel_bounds(
    image: Image.Image,
    override: tuple[int, int, int, int] | None,
) -> tuple[int, int, int, int]:
    if override is not None:
        return override
    return panel_bounds(image)


def scale_rect(rect: Rect, bounds: tuple[int, int, int, int]) -> tuple[int, int, int, int]:
    left, top, right, bottom = bounds
    width = right - left
    height = bottom - top
    x0, y0, x1, y1 = rect
    return (
        max(0, min(right, left + round(x0 * width))),
        max(0, min(bottom, top + round(y0 * height))),
        max(0, min(right, left + round(x1 * width))),
        max(0, min(bottom, top + round(y1 * height))),
    )


def sample_region(image: Image.Image, rect: Rect, bounds: tuple[int, int, int, int]) -> dict[str, object]:
    crop = image.crop(scale_rect(rect, bounds))
    mean = tuple(ImageStat.Stat(crop).mean[:3])
    luminance = (0.2126 * mean[0]) + (0.7152 * mean[1]) + (0.0722 * mean[2])
    return {
        "rgb": [round(value, 1) for value in mean],
        "luminance": round(luminance, 1),
        "r_minus_b": round(mean[0] - mean[2], 1),
    }


def measure_pair(pair: PanelPair) -> dict[str, object]:
    actual_source = Image.open(pair.actual)
    concept_source = Image.open(pair.concept)
    actual = composite_to_rgb(actual_source)
    concept = composite_to_rgb(concept_source)
    actual_bounds = resolve_panel_bounds(actual_source, pair.actual_bounds_override)
    concept_bounds = resolve_panel_bounds(concept_source, pair.concept_bounds_override)
    regions = REGIONS[pair.name]
    rows: list[dict[str, object]] = []

    for region_name, rect in regions.items():
        actual_sample = sample_region(actual, rect, actual_bounds)
        concept_sample = sample_region(concept, rect, concept_bounds)
        actual_rgb = tuple(float(value) for value in actual_sample["rgb"])
        concept_rgb = tuple(float(value) for value in concept_sample["rgb"])
        rows.append(
            {
                "panel": pair.name,
                "region": region_name,
                "actual": actual_sample,
                "concept": concept_sample,
                "delta_rgb": [
                    round(actual_rgb[index] - concept_rgb[index], 1)
                    for index in range(3)
                ],
                "delta_luminance": round(
                    float(actual_sample["luminance"]) - float(concept_sample["luminance"]),
                    1,
                ),
                "delta_r_minus_b": round(
                    float(actual_sample["r_minus_b"]) - float(concept_sample["r_minus_b"]),
                    1,
                ),
                "delta_e": round(delta_e(actual_rgb, concept_rgb), 2),
            }
        )

    return {
        "panel": pair.name,
        "actual": str(pair.actual),
        "concept": str(pair.concept),
        "actual_panel_bounds": actual_bounds,
        "concept_panel_bounds": concept_bounds,
        "regions": rows,
    }


def draw_regions(image: Image.Image, panel_name: str) -> Image.Image:
    rendered = image.copy()
    draw = ImageDraw.Draw(rendered)
    font = ImageFont.load_default()
    bounds = panel_bounds(rendered)
    for index, (name, rect) in enumerate(REGIONS[panel_name].items()):
        box = scale_rect(rect, bounds)
        color = (244, 137, 38) if index % 2 == 0 else (99, 102, 241)
        draw.rectangle(box, outline=color, width=2)
        draw.text((box[0] + 4, box[1] + 3), name, fill=color, font=font)
    return rendered


def title_strip(label: str, size: tuple[int, int]) -> Image.Image:
    width, height = size
    strip = Image.new("RGB", (width, height), (250, 247, 243))
    draw = ImageDraw.Draw(strip)
    draw.text((12, 9), label, fill=(42, 39, 36), font=ImageFont.load_default())
    return strip


def stack_with_title(label: str, image: Image.Image) -> Image.Image:
    title = title_strip(label, (image.width, 30))
    result = Image.new("RGB", (image.width, image.height + title.height), (250, 247, 243))
    result.paste(title, (0, 0))
    result.paste(image, (0, title.height))
    return result


def make_contact_sheet(pair: PanelPair, output_dir: Path) -> Path:
    actual_source = Image.open(pair.actual)
    concept_source = Image.open(pair.concept)
    actual_full = composite_to_rgb(actual_source)
    concept_full = composite_to_rgb(concept_source)
    actual = actual_full.crop(resolve_panel_bounds(actual_source, pair.actual_bounds_override))
    concept = concept_full.crop(resolve_panel_bounds(concept_source, pair.concept_bounds_override)).resize(actual.size, Image.Resampling.LANCZOS)
    diff = ImageChops.difference(actual, concept)
    diff = ImageEnhance.Contrast(diff).enhance(4.0)
    diff = ImageEnhance.Brightness(diff).enhance(2.0)

    panels = [
        stack_with_title("actual + sampled regions", draw_regions(actual, pair.name)),
        stack_with_title("concept + sampled regions", draw_regions(concept, pair.name)),
        stack_with_title("enhanced absolute diff", diff),
    ]
    gutter = 14
    width = sum(panel.width for panel in panels) + gutter * (len(panels) - 1)
    height = max(panel.height for panel in panels)
    sheet = Image.new("RGB", (width, height), (250, 247, 243))
    x = 0
    for panel in panels:
        sheet.paste(panel, (x, 0))
        x += panel.width + gutter

    output_path = output_dir / f"{pair.name}-comparison.png"
    sheet.save(output_path)
    return output_path


def resize_to_width(image: Image.Image, target_width: int) -> Image.Image:
    if image.width == target_width:
        return image.copy()
    target_height = round(image.height * (target_width / image.width))
    return image.resize((target_width, target_height), Image.Resampling.LANCZOS)


def canvas_for(image: Image.Image, size: tuple[int, int]) -> Image.Image:
    canvas = Image.new("RGB", size, (250, 247, 243))
    canvas.paste(image, (0, 0))
    return canvas


def normalized_region_box(rect: Rect, size: tuple[int, int]) -> tuple[int, int, int, int]:
    width, height = size
    x0, y0, x1, y1 = rect
    return (
        max(0, min(width, round(x0 * width))),
        max(0, min(height, round(y0 * height))),
        max(0, min(width, round(x1 * width))),
        max(0, min(height, round(y1 * height))),
    )


def element_box(element: ElementBox, canvas_size: tuple[int, int]) -> tuple[int, int, int, int]:
    width, height = canvas_size
    x0 = max(0, min(width - 1, round(element.x)))
    y0 = max(0, min(height - 1, round(element.y)))
    x1 = max(x0 + 1, min(width, round(element.x + element.width)))
    y1 = max(y0 + 1, min(height, round(element.y + element.height)))
    return (x0, y0, x1, y1)


def draw_element_boxes(image: Image.Image, panel_name: str, title: str) -> Image.Image:
    rendered = image.copy()
    draw = ImageDraw.Draw(rendered)
    font = ImageFont.load_default()
    draw.rectangle((0, 0, min(rendered.width, 420), 18), fill=(250, 247, 243))
    draw.text((6, 4), title, fill=(45, 42, 38), font=font)

    for element in ELEMENT_BOXES.get(panel_name, ()):
        box = element_box(element, rendered.size)
        color = ELEMENT_COLORS[element.color]
        stroke_width = 2 if element.width > 2 and element.height > 2 else 3
        draw.rectangle(box, outline=color, width=stroke_width)
        label_x = max(0, min(rendered.width - 12, box[0]))
        label_y = max(18, box[1] - 10)
        draw.text((label_x, label_y), str(element.identifier), fill=color, font=font)
    return rendered


def element_delta_rows(
    actual: Image.Image,
    concept: Image.Image,
    panel_name: str,
) -> list[dict[str, object]]:
    rows: list[dict[str, object]] = []
    for element in ELEMENT_BOXES.get(panel_name, ()):
        box = element_box(element, actual.size)
        actual_crop = actual.crop(box)
        concept_crop = concept.crop(box)
        diff = ImageChops.difference(actual_crop, concept_crop)
        stats = ImageStat.Stat(diff)
        mean_abs_rgb_delta = sum(stats.mean[:3]) / 3
        rms_rgb_delta = math.sqrt(sum(value * value for value in stats.rms[:3]) / 3)
        rows.append(
            {
                "id": element.identifier,
                "name": element.name,
                "figma_box": [
                    round(element.x, 2),
                    round(element.y, 2),
                    round(element.width, 2),
                    round(element.height, 2),
                ],
                "actual_box": box,
                "concept_box": box,
                "mean_abs_rgb_delta": round(mean_abs_rgb_delta, 2),
                "rms_rgb_delta": round(rms_rgb_delta, 2),
            }
        )
    return rows


def make_element_sheet(
    panel_name: str,
    concept_overlay: Image.Image,
    actual_overlay: Image.Image,
    blend_overlay: Image.Image,
    diff_overlay: Image.Image,
    output_dir: Path,
) -> Path:
    panels = [concept_overlay, actual_overlay, blend_overlay, diff_overlay]
    gutter = 16
    width = sum(panel.width for panel in panels) + gutter * (len(panels) - 1)
    height = max(panel.height for panel in panels)
    sheet = Image.new("RGB", (width, height), (250, 247, 243))
    x = 0
    for panel in panels:
        sheet.paste(panel, (x, 0))
        x += panel.width + gutter

    output_path = output_dir / f"{panel_name}-element-comparison-sheet.png"
    sheet.save(output_path)
    return output_path


def region_delta_rows(
    actual: Image.Image,
    concept: Image.Image,
    panel_name: str,
) -> list[dict[str, object]]:
    rows: list[dict[str, object]] = []
    for region_name, rect in REGIONS[panel_name].items():
        actual_box = normalized_region_box(rect, actual.size)
        concept_box = normalized_region_box(rect, concept.size)
        actual_sample = sample_region(actual, rect, (0, 0, actual.width, actual.height))
        concept_sample = sample_region(concept, rect, (0, 0, concept.width, concept.height))
        actual_rgb = tuple(float(value) for value in actual_sample["rgb"])
        concept_rgb = tuple(float(value) for value in concept_sample["rgb"])
        rows.append(
            {
                "name": region_name,
                "normalized_rect": [round(value, 4) for value in rect],
                "actual_box": actual_box,
                "concept_box": concept_box,
                "box_delta": [
                    actual_box[index] - concept_box[index]
                    for index in range(4)
                ],
                "actual": actual_sample,
                "concept": concept_sample,
                "delta_rgb": [
                    round(actual_rgb[index] - concept_rgb[index], 1)
                    for index in range(3)
                ],
                "delta_e": round(delta_e(actual_rgb, concept_rgb), 2),
            }
        )
    return rows


def make_overlay_artifacts(pair: PanelPair, output_dir: Path, target_width: int) -> dict[str, object]:
    actual_source = Image.open(pair.actual)
    concept_source = Image.open(pair.concept)
    actual_full = composite_to_rgb(actual_source)
    concept_full = composite_to_rgb(concept_source)
    actual_bounds = resolve_panel_bounds(actual_source, pair.actual_bounds_override)
    concept_bounds = resolve_panel_bounds(concept_source, pair.concept_bounds_override)
    actual_crop = actual_full.crop(actual_bounds)
    concept_crop = concept_full.crop(concept_bounds)
    actual_normalized = resize_to_width(actual_crop, target_width)
    concept_normalized = resize_to_width(concept_crop, target_width)
    canvas_size = (
        target_width,
        max(actual_normalized.height, concept_normalized.height),
    )
    actual_canvas = canvas_for(actual_normalized, canvas_size)
    concept_canvas = canvas_for(concept_normalized, canvas_size)
    blend = Image.blend(concept_canvas, actual_canvas, 0.50)
    diff = ImageChops.difference(actual_canvas, concept_canvas)
    diff = ImageEnhance.Contrast(diff).enhance(4.0)
    diff = ImageEnhance.Brightness(diff).enhance(2.0)
    element_blend = Image.blend(concept_canvas, actual_canvas, 0.50)
    element_diff = diff.copy()

    actual_crop_path = output_dir / f"{pair.name}-actual-crop.png"
    concept_crop_path = output_dir / f"{pair.name}-concept-crop.png"
    blend_path = output_dir / f"{pair.name}-figma-app-blend.png"
    diff_path = output_dir / f"{pair.name}-figma-app-diff.png"
    actual_overlay_path = output_dir / f"{pair.name}-actual-overlay.png"
    concept_overlay_path = output_dir / f"{pair.name}-concept-overlay.png"
    actual_element_overlay_path = output_dir / f"{pair.name}-app-element-overlay.png"
    concept_element_overlay_path = output_dir / f"{pair.name}-figma-element-overlay.png"
    element_blend_path = output_dir / f"{pair.name}-figma-app-element-blend.png"
    element_diff_path = output_dir / f"{pair.name}-figma-app-element-diff.png"

    actual_normalized.save(actual_crop_path)
    concept_normalized.save(concept_crop_path)
    blend.save(blend_path)
    diff.save(diff_path)
    draw_regions(actual_normalized, pair.name).save(actual_overlay_path)
    draw_regions(concept_normalized, pair.name).save(concept_overlay_path)
    actual_element_overlay = draw_element_boxes(actual_canvas, pair.name, "APP actual with Figma element boxes")
    concept_element_overlay = draw_element_boxes(concept_canvas, pair.name, "FIGMA concept with Figma element boxes")
    element_blend_overlay = draw_element_boxes(element_blend, pair.name, "50/50 blend with Figma element boxes")
    element_diff_overlay = draw_element_boxes(element_diff, pair.name, "enhanced diff with Figma element boxes")
    actual_element_overlay.save(actual_element_overlay_path)
    concept_element_overlay.save(concept_element_overlay_path)
    element_blend_overlay.save(element_blend_path)
    element_diff_overlay.save(element_diff_path)
    element_sheet_path = make_element_sheet(
        pair.name,
        concept_element_overlay,
        actual_element_overlay,
        element_blend_overlay,
        element_diff_overlay,
        output_dir,
    )

    return {
        "target_width": target_width,
        "actual_panel_bounds": actual_bounds,
        "concept_panel_bounds": concept_bounds,
        "actual_panel_size": [actual_bounds[2] - actual_bounds[0], actual_bounds[3] - actual_bounds[1]],
        "concept_panel_size": [concept_bounds[2] - concept_bounds[0], concept_bounds[3] - concept_bounds[1]],
        "actual_normalized_size": list(actual_normalized.size),
        "concept_normalized_size": list(concept_normalized.size),
        "width_delta": actual_normalized.width - concept_normalized.width,
        "height_delta": actual_normalized.height - concept_normalized.height,
        "paths": {
            "actual_crop": str(actual_crop_path),
            "concept_crop": str(concept_crop_path),
            "actual_overlay": str(actual_overlay_path),
            "concept_overlay": str(concept_overlay_path),
            "blend": str(blend_path),
            "diff": str(diff_path),
            "actual_element_overlay": str(actual_element_overlay_path),
            "concept_element_overlay": str(concept_element_overlay_path),
            "element_blend": str(element_blend_path),
            "element_diff": str(element_diff_path),
            "element_sheet": str(element_sheet_path),
        },
        "regions": region_delta_rows(actual_normalized, concept_normalized, pair.name),
        "elements": element_delta_rows(actual_canvas, concept_canvas, pair.name),
    }


def markdown_rgb(sample: dict[str, object]) -> str:
    rgb = sample["rgb"]
    return f"{rgb[0]}, {rgb[1]}, {rgb[2]}"


def write_report(
    results: list[dict[str, object]],
    contact_sheets: dict[str, Path],
    overlay_artifacts: dict[str, dict[str, object]],
    output_dir: Path,
) -> Path:
    report_path = output_dir / "visual-calibration-report.md"
    lines = [
        "# FlyBy Panel Visual Calibration",
        "",
        "Positive `actual - concept` values mean the implementation is brighter, warmer, or redder than the concept in that sampled region.",
        "",
    ]

    for result in results:
        panel = str(result["panel"])
        lines.extend(
            [
                f"## {panel.title()}",
                "",
                f"- Actual: `{result['actual']}`",
                f"- Concept: `{result['concept']}`",
                f"- Contact sheet: `{contact_sheets[panel]}`",
                f"- Blend overlay: `{overlay_artifacts[panel]['paths']['blend']}`",
                f"- Enhanced diff: `{overlay_artifacts[panel]['paths']['diff']}`",
                f"- App element overlay: `{overlay_artifacts[panel]['paths']['actual_element_overlay']}`",
                f"- Concept element overlay: `{overlay_artifacts[panel]['paths']['concept_element_overlay']}`",
                f"- Element blend: `{overlay_artifacts[panel]['paths']['element_blend']}`",
                f"- Element diff: `{overlay_artifacts[panel]['paths']['element_diff']}`",
                f"- Element comparison sheet: `{overlay_artifacts[panel]['paths']['element_sheet']}`",
                f"- Actual normalized size: `{overlay_artifacts[panel]['actual_normalized_size']}`",
                f"- Concept normalized size: `{overlay_artifacts[panel]['concept_normalized_size']}`",
                f"- Panel height delta: `{overlay_artifacts[panel]['height_delta']}`",
                "",
                "| Region | Actual RGB | Concept RGB | ΔRGB | ΔLum | Δ(R-B) | ΔE |",
                "| --- | ---: | ---: | ---: | ---: | ---: | ---: |",
            ]
        )
        for row in result["regions"]:
            delta_rgb = row["delta_rgb"]
            lines.append(
                "| {region} | {actual_rgb} | {concept_rgb} | {delta_rgb} | {delta_lum} | {delta_rb} | {delta_e} |".format(
                    region=row["region"],
                    actual_rgb=markdown_rgb(row["actual"]),
                    concept_rgb=markdown_rgb(row["concept"]),
                    delta_rgb=f"{delta_rgb[0]}, {delta_rgb[1]}, {delta_rgb[2]}",
                    delta_lum=row["delta_luminance"],
                    delta_rb=row["delta_r_minus_b"],
                    delta_e=row["delta_e"],
                )
            )
        lines.append("")

        element_rows = sorted(
            overlay_artifacts[panel]["elements"],
            key=lambda row: row["mean_abs_rgb_delta"],
            reverse=True,
        )
        if element_rows:
            lines.extend(
                [
                    "### Element Deltas",
                    "",
                    "| id | Element | Figma box x,y,w,h | Mean ΔRGB | RMS ΔRGB |",
                    "| ---: | --- | ---: | ---: | ---: |",
                ]
            )
            for row in element_rows[:20]:
                lines.append(
                    "| {id} | {name} | {box} | {mean} | {rms} |".format(
                        id=row["id"],
                        name=row["name"],
                        box=row["figma_box"],
                        mean=row["mean_abs_rgb_delta"],
                        rms=row["rms_rgb_delta"],
                    )
                )
            lines.append("")

    report_path.write_text("\n".join(lines), encoding="utf-8")
    return report_path


def write_json(
    results: list[dict[str, object]],
    contact_sheets: dict[str, Path],
    overlay_artifacts: dict[str, dict[str, object]],
    output_dir: Path,
) -> Path:
    json_path = output_dir / "visual-calibration.json"
    payload = {
        "regions": REGIONS,
        "results": results,
        "contact_sheets": {name: str(path) for name, path in contact_sheets.items()},
        "overlay_artifacts": overlay_artifacts,
    }
    json_path.write_text(json.dumps(payload, ensure_ascii=False, indent=2), encoding="utf-8")
    return json_path


def parse_bounds(value: str | None) -> tuple[int, int, int, int] | None:
    if value is None:
        return None
    parts = [int(part.strip()) for part in value.split(",")]
    if len(parts) != 4:
        raise SystemExit("Panel bounds must use x,y,width,height format.")
    x, y, width, height = parts
    if width <= 0 or height <= 0:
        raise SystemExit("Panel bounds width and height must be positive.")
    return (x, y, x + width, y + height)


def existing_pair(
    name: str,
    actual: str | None,
    concept: str | None,
    actual_bounds: str | None,
    concept_bounds: str | None,
) -> PanelPair | None:
    if actual is None and concept is None:
        return None
    if actual is None or concept is None:
        raise SystemExit(f"Both --actual-{name} and --concept-{name} are required when measuring {name}.")
    actual_path = Path(actual).expanduser()
    concept_path = Path(concept).expanduser()
    if not actual_path.is_file():
        raise SystemExit(f"Missing actual {name} screenshot: {actual_path}")
    if not concept_path.is_file():
        raise SystemExit(f"Missing concept {name} screenshot: {concept_path}")
    return PanelPair(
        name=name,
        actual=actual_path,
        concept=concept_path,
        actual_bounds_override=parse_bounds(actual_bounds),
        concept_bounds_override=parse_bounds(concept_bounds),
    )


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--actual-history", required=True, help="Current History screenshot.")
    parser.add_argument("--concept-history", required=True, help="Concept History reference.")
    parser.add_argument("--actual-history-bounds", help="Optional current History panel bounds as x,y,width,height.")
    parser.add_argument("--concept-history-bounds", help="Optional concept History panel bounds as x,y,width,height.")
    parser.add_argument("--actual-timer", help="Current Timer screenshot.")
    parser.add_argument("--concept-timer", help="Concept Timer reference.")
    parser.add_argument("--actual-timer-bounds", help="Optional current Timer panel bounds as x,y,width,height.")
    parser.add_argument("--concept-timer-bounds", help="Optional concept Timer panel bounds as x,y,width,height.")
    parser.add_argument("--actual-connect", help="Current Connect screenshot.")
    parser.add_argument("--concept-connect", help="Concept Connect reference.")
    parser.add_argument("--actual-connect-bounds", help="Optional current Connect panel bounds as x,y,width,height.")
    parser.add_argument("--concept-connect-bounds", help="Optional concept Connect panel bounds as x,y,width,height.")
    parser.add_argument(
        "--output-dir",
        default="/private/tmp/flyby-visual-calibration",
        help="Directory for the Markdown report, JSON, and comparison images.",
    )
    parser.add_argument(
        "--target-width",
        type=int,
        default=420,
        help="Panel width used for normalized crop, blend, and diff artifacts.",
    )
    return parser.parse_args()


def collect_pairs(args: argparse.Namespace) -> list[PanelPair]:
    pairs: list[PanelPair] = []
    for pair in (
        existing_pair("history", args.actual_history, args.concept_history, args.actual_history_bounds, args.concept_history_bounds),
        existing_pair("timer", args.actual_timer, args.concept_timer, args.actual_timer_bounds, args.concept_timer_bounds),
        existing_pair("connect", args.actual_connect, args.concept_connect, args.actual_connect_bounds, args.concept_connect_bounds),
    ):
        if pair is not None:
            pairs.append(pair)
    return pairs


def main() -> int:
    args = parse_args()
    output_dir = Path(args.output_dir).expanduser()
    output_dir.mkdir(parents=True, exist_ok=True)
    pairs = collect_pairs(args)

    results = [measure_pair(pair) for pair in pairs]
    contact_sheets = {pair.name: make_contact_sheet(pair, output_dir) for pair in pairs}
    overlay_artifacts = {
        pair.name: make_overlay_artifacts(pair, output_dir, args.target_width)
        for pair in pairs
    }
    report_path = write_report(results, contact_sheets, overlay_artifacts, output_dir)
    json_path = write_json(results, contact_sheets, overlay_artifacts, output_dir)

    print(f"Wrote {report_path}")
    print(f"Wrote {json_path}")
    for path in contact_sheets.values():
        print(f"Wrote {path}")
    for artifacts in overlay_artifacts.values():
        for path in artifacts["paths"].values():
            print(f"Wrote {path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

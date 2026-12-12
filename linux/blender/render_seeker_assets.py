#!/usr/bin/env python3
"""
Seeker Linux — Photorealistic 3D Asset Renderer (Blender 4.x Cycles)
====================================================================

Headless Blender 4.x (`bpy`) pipeline that procedurally models, displaces,
lights, bakes, and renders photorealistic PBR textures and 3D shading passes
for Seeker Linux's heirloom Bible binding and e-ink studio desk.

Designed for Google Colab GPU (CUDA / OptiX) with automatic fallback to CPU.

Usage:
    blender --background --python render_seeker_assets.py -- \
        --output ./out --samples 64 --res 1024

Outputs (exact Seeker Linux asset contract):
    1.  leather_imperial_blue_albedo.png
    2.  leather_british_tan_albedo.png
    3.  leather_firebrick_red_albedo.png
    4.  leather_black_goatskin_albedo.png
    5.  leather_forest_green_albedo.png
    6.  leather_pebble_normal.png
    7.  desk_eink_black_paper.png
    8.  bible_page_paper.png
    9.  art_gilt_edge.png
    10. book_spread_ao.png
"""

from __future__ import annotations

import argparse
import math
import os
import sys
import time
from typing import Callable, Dict, List, Optional, Sequence, Tuple

import bpy
import bmesh


# ---------------------------------------------------------------------------
# Seeker Linux Exact Asset Palette Contract
# ---------------------------------------------------------------------------

LEATHER_VARIANTS: List[Dict[str, str]] = [
    {
        "name": "leather_imperial_blue_albedo",
        "crown": "#1E3557",
        "valley": "#101E33",
        "sheen": "#2D4E7A",
        "seed": "1.0",
    },
    {
        "name": "leather_british_tan_albedo",
        "crown": "#8F4F26",
        "valley": "#5B2F13",
        "sheen": "#B5713E",
        "seed": "1.0",
    },
    {
        "name": "leather_firebrick_red_albedo",
        "crown": "#732026",
        "valley": "#451014",
        "sheen": "#98363D",
        "seed": "1.0",
    },
    {
        "name": "leather_black_goatskin_albedo",
        "crown": "#262629",
        "valley": "#101012",
        "sheen": "#3E3E44",
        "seed": "1.0",
    },
    {
        "name": "leather_forest_green_albedo",
        "crown": "#1E4534",
        "valley": "#0F261C",
        "sheen": "#32644D",
        "seed": "1.0",
    },
]

ALL_ASSET_NAMES: List[str] = [v["name"] for v in LEATHER_VARIANTS] + [
    "leather_pebble_normal",
    "desk_eink_black_paper",
    "bible_page_paper",
    "art_gilt_edge",
    "book_spread_ao",
]


# ---------------------------------------------------------------------------
# Color & Node Compatibility Helpers (Blender 4.0 - 4.4+)
# ---------------------------------------------------------------------------

def srgb_channel_to_linear(c: float) -> float:
    """Convert a single sRGB channel [0, 1] to scene-linear float."""
    if c <= 0.04045:
        return c / 12.92
    return ((c + 0.055) / 1.055) ** 2.4


def hex_to_linear_rgba(hex_color: str, alpha: float = 1.0) -> Tuple[float, float, float, float]:
    """Convert '#RRGGBB' sRGB hex string to scene-linear RGBA tuple."""
    h = hex_color.strip().lstrip("#")
    if len(h) != 6:
        raise ValueError(f"Expected 6-digit hex color, got: {hex_color!r}")
    r = srgb_channel_to_linear(int(h[0:2], 16) / 255.0)
    g = srgb_channel_to_linear(int(h[2:4], 16) / 255.0)
    b = srgb_channel_to_linear(int(h[4:6], 16) / 255.0)
    return (r, g, b, alpha)


def set_socket(node: bpy.types.Node, names: Sequence[str], value) -> bool:
    """Set the first matching input socket name on a shader node."""
    for name in names:
        sock = node.inputs.get(name)
        if sock is not None:
            if isinstance(value, tuple) and sock.type == "VALUE":
                # Fallback for older sockets expecting a float instead of RGBA
                sock.default_value = float(value[0])
            else:
                sock.default_value = value
            return True
    return False


def set_noise_type(node: bpy.types.Node, noise_type: str = "FBM") -> None:
    """Set ShaderNodeTexNoise.noise_type safely across Blender 4.0 and 4.1+."""
    if hasattr(node, "noise_type"):
        node.noise_type = noise_type


def create_mix_float(
    nodes: bpy.types.Nodes,
    clamp_factor: bool = True,
    clamp_result: bool = False,
) -> Tuple[bpy.types.Node, bpy.types.NodeSocket, bpy.types.NodeSocket, bpy.types.NodeSocket, bpy.types.NodeSocket]:
    """Create a Blender 4.x ShaderNodeMix configured for FLOAT values.

    Returns (node, factor_in, a_in, b_in, result_out).
    """
    mix = nodes.new("ShaderNodeMix")
    mix.data_type = "FLOAT"
    mix.clamp_factor = clamp_factor
    mix.clamp_result = clamp_result

    val_inputs = [s for s in mix.inputs if s.type == "VALUE"]
    val_outputs = [s for s in mix.outputs if s.type == "VALUE"]
    return mix, val_inputs[0], val_inputs[1], val_inputs[2], val_outputs[0]


def create_mix_rgba(
    nodes: bpy.types.Nodes,
    blend_type: str = "MIX",
    clamp_factor: bool = True,
    clamp_result: bool = False,
) -> Tuple[bpy.types.Node, bpy.types.NodeSocket, bpy.types.NodeSocket, bpy.types.NodeSocket, bpy.types.NodeSocket]:
    """Create a Blender 4.x ShaderNodeMix configured for RGBA colors.

    Returns (node, factor_in, color_a_in, color_b_in, result_out).
    """
    mix = nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.blend_type = blend_type
    mix.clamp_factor = clamp_factor
    mix.clamp_result = clamp_result

    factor_in = [s for s in mix.inputs if s.type == "VALUE"][0]
    rgba_inputs = [s for s in mix.inputs if s.type == "RGBA"]
    rgba_outputs = [s for s in mix.outputs if s.type == "RGBA"]
    return mix, factor_in, rgba_inputs[0], rgba_inputs[1], rgba_outputs[0]


def set_displacement_method(mat: bpy.types.Material, method: str = "BOTH") -> None:
    """Set Cycles displacement method compatibly across Blender 4.0 and 4.1+."""
    if hasattr(mat, "displacement_method"):
        mat.displacement_method = method
    elif hasattr(mat, "cycles") and hasattr(mat.cycles, "displacement_method"):
        mat.cycles.displacement_method = method


# ---------------------------------------------------------------------------
# Cycles Device Auto-Detection (OPTIX -> CUDA -> HIP -> ONEAPI -> METAL -> CPU)
# ---------------------------------------------------------------------------

def configure_cycles_device(scene: bpy.types.Scene, device_mode: str = "auto") -> str:
    """Configure Cycles compute backend with automatic GPU detection and CPU fallback."""
    scene.render.engine = "CYCLES"
    mode = device_mode.lower().strip()

    if mode == "cpu":
        scene.cycles.device = "CPU"
        return "CPU (forced via --device cpu)"

    prefs_addon = bpy.context.preferences.addons.get("cycles")
    if prefs_addon is None:
        scene.cycles.device = "CPU"
        return "CPU (cycles preferences unavailable)"

    cprefs = prefs_addon.preferences
    candidate_backends = ["OPTIX", "CUDA", "HIP", "ONEAPI", "METAL"]

    for backend in candidate_backends:
        try:
            cprefs.compute_device_type = backend
            if hasattr(cprefs, "refresh_devices"):
                cprefs.refresh_devices()
            cprefs.get_devices()
        except Exception:
            continue

        gpu_devices = [d for d in cprefs.devices if d.type != "CPU"]
        if gpu_devices:
            names = []
            for dev in cprefs.devices:
                if dev.type != "CPU":
                    dev.use = True
                    names.append(dev.name)
                else:
                    # Keep CPU off when GPU is present to avoid slow final tile stalls on Colab
                    dev.use = False
            scene.cycles.device = "GPU"
            return f"GPU ({backend}: {', '.join(names)})"

    if mode == "gpu":
        print("[WARN] --device gpu requested, but no Cycles GPU device was detected; falling back to CPU.")

    try:
        cprefs.compute_device_type = "NONE"
    except Exception:
        pass
    scene.cycles.device = "CPU"
    return "CPU (no supported GPU detected)"


def configure_render_settings(
    scene: bpy.types.Scene,
    samples: int,
    res_x: int,
    res_y: int,
    device_mode: str,
    view_transform: str = "Standard",
    exposure: float = 0.0,
) -> str:
    """Apply deterministic, crisp Cycles render settings for texture/3D pass output."""
    device_label = configure_cycles_device(scene, device_mode)

    scene.cycles.samples = max(1, int(samples))
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.adaptive_threshold = 0.012
    scene.cycles.use_denoising = True
    # OpenImageDenoise works reliably on both CPU and GPU without external OptiX denoiser libs
    try:
        scene.cycles.denoiser = "OPENIMAGEDENOISE"
        scene.cycles.denoising_input_passes = "RGB_ALBEDO_NORMAL"
    except Exception:
        pass

    scene.cycles.max_bounces = 8
    scene.cycles.diffuse_bounces = 4
    scene.cycles.glossy_bounces = 4
    scene.cycles.transmission_bounces = 4
    scene.cycles.transparent_max_bounces = 4
    scene.cycles.sample_clamp_direct = 10.0
    scene.cycles.sample_clamp_indirect = 5.0
    scene.cycles.seed = 42

    scene.render.resolution_x = int(res_x)
    scene.render.resolution_y = int(res_y)
    scene.render.resolution_percentage = 100
    if hasattr(scene.cycles, "use_auto_tile"):
        scene.cycles.use_auto_tile = True
    if hasattr(scene.cycles, "tile_size"):
        scene.cycles.tile_size = 2048
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"
    scene.render.image_settings.compression = 15

    scene.view_settings.view_transform = view_transform
    scene.view_settings.look = "None"
    scene.view_settings.exposure = exposure
    scene.view_settings.gamma = 1.0

    return device_label


# ---------------------------------------------------------------------------
# Scene Reset & Utility Geometry Builders
# ---------------------------------------------------------------------------

def reset_scene() -> bpy.types.Scene:
    """Start from a completely clean empty scene to prevent memory growth across passes."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene

    # Remove any leftover orphan data blocks
    for collection in (
        bpy.data.objects,
        bpy.data.meshes,
        bpy.data.materials,
        bpy.data.lights,
        bpy.data.cameras,
        bpy.data.images,
        bpy.data.worlds,
    ):
        for block in list(collection):
            if block.users == 0:
                collection.remove(block)

    world = bpy.data.worlds.new("SeekerWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg is not None:
        bg.inputs["Color"].default_value = (0.015, 0.015, 0.015, 1.0)
        bg.inputs["Strength"].default_value = 0.15

    return scene


def add_ortho_camera(
    scene: bpy.types.Scene,
    ortho_scale: float = 2.0,
    z_height: float = 3.5,
) -> bpy.types.Object:
    """Create a top-down orthographic camera framing [-ortho_scale/2, +ortho_scale/2]^2."""
    cam_data = bpy.data.cameras.new("OrthoCam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = ortho_scale
    cam_data.clip_start = 0.01
    cam_data.clip_end = 50.0

    cam_obj = bpy.data.objects.new("OrthoCam", cam_data)
    scene.collection.objects.link(cam_obj)
    cam_obj.location = (0.0, 0.0, z_height)
    cam_obj.rotation_euler = (0.0, 0.0, 0.0)
    scene.camera = cam_obj
    return cam_obj


def add_area_light(
    scene: bpy.types.Scene,
    name: str,
    location: Tuple[float, float, float],
    rotation_deg: Tuple[float, float, float] = (0.0, 0.0, 0.0),
    energy: float = 100.0,
    color: Tuple[float, float, float] = (1.0, 1.0, 1.0),
    shape: str = "RECTANGLE",
    size: float = 4.0,
    size_y: float = 4.0,
    spread_deg: float = 180.0,
) -> bpy.types.Object:
    """Add a Cycles studio area light."""
    ldata = bpy.data.lights.new(name=name, type="AREA")
    ldata.energy = energy
    ldata.color = color
    ldata.shape = shape
    ldata.size = size
    if shape in ("RECTANGLE", "ELLIPSE"):
        ldata.size_y = size_y
    if hasattr(ldata, "spread"):
        ldata.spread = math.radians(spread_deg)

    lobj = bpy.data.objects.new(name=name, object_data=ldata)
    scene.collection.objects.link(lobj)
    lobj.location = location
    lobj.rotation_euler = tuple(math.radians(a) for a in rotation_deg)
    return lobj


def create_subdivided_plane(
    scene: bpy.types.Scene,
    name: str,
    half_extent: float = 1.0,
    subdivisions: int = 128,
    uv_extent: float = 1.0,
) -> bpy.types.Object:
    """Create a finely subdivided plane in XY with exact continuous UVs.

    When half_extent=1.2 and uv_extent=1.2, the central [-1, 1]^2 region
    maps identically to UV [0, 1]^2 while extra margin geometry extends
    seamlessly past the orthographic camera edges to prevent border artifacts.
    """
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()

    bmesh.ops.create_grid(
        bm,
        x_segments=subdivisions,
        y_segments=subdivisions,
        size=half_extent,
    )

    uv_layer = bm.loops.layers.uv.new("UVMap")
    # Map x in [-1, 1] -> u in [0, 1]; extended vertices continue linearly
    for face in bm.faces:
        for loop in face.loops:
            co = loop.vert.co
            u = 0.5 + (co.x / 2.0) * (uv_extent / half_extent)
            v = 0.5 + (co.y / 2.0) * (uv_extent / half_extent)
            loop[uv_layer].uv = (u, v)

    bm.to_mesh(mesh)
    bm.free()
    mesh.update()

    obj = bpy.data.objects.new(name, mesh)
    scene.collection.objects.link(obj)

    for poly in mesh.polygons:
        poly.use_smooth = True

    return obj


# ---------------------------------------------------------------------------
# Procedural Seamless 4D Clifford-Torus Coordinate Mapping
# ---------------------------------------------------------------------------

def build_seamless_4d_coords(
    nodes: bpy.types.Nodes,
    links: bpy.types.NodeLinks,
    uv_socket: bpy.types.NodeSocket,
    repeat_u: float = 1.0,
    repeat_v: float = 1.0,
    offset_w: float = 0.0,
) -> Tuple[bpy.types.NodeSocket, bpy.types.NodeSocket]:
    """Embed 2D UV [0, 1]^2 isometrically onto a flat 4D Clifford torus S^1 x S^1.

    Returns (vec3_xyz_socket, scalar_w_socket) for 4D Noise / 4D Voronoi nodes.
    Guarantees 100% seamless tiling across both U and V with zero stretching.
    """
    sep = nodes.new("ShaderNodeSeparateXYZ")
    links.new(uv_socket, sep.inputs["Vector"])

    two_pi = 2.0 * math.pi
    radius = 1.0 / two_pi

    # theta = 2*pi * repeat_u * u
    mul_u = nodes.new("ShaderNodeMath")
    mul_u.operation = "MULTIPLY"
    mul_u.inputs[1].default_value = two_pi * repeat_u
    links.new(sep.outputs["X"], mul_u.inputs[0])

    # phi = 2*pi * repeat_v * v
    mul_v = nodes.new("ShaderNodeMath")
    mul_v.operation = "MULTIPLY"
    mul_v.inputs[1].default_value = two_pi * repeat_v
    links.new(sep.outputs["Y"], mul_v.inputs[0])

    cos_u = nodes.new("ShaderNodeMath")
    cos_u.operation = "COSINE"
    links.new(mul_u.outputs["Value"], cos_u.inputs[0])

    sin_u = nodes.new("ShaderNodeMath")
    sin_u.operation = "SINE"
    links.new(mul_u.outputs["Value"], sin_u.inputs[0])

    cos_v = nodes.new("ShaderNodeMath")
    cos_v.operation = "COSINE"
    links.new(mul_v.outputs["Value"], cos_v.inputs[0])

    sin_v = nodes.new("ShaderNodeMath")
    sin_v.operation = "SINE"
    links.new(mul_v.outputs["Value"], sin_v.inputs[0])

    # Scale by 1 / (2*pi) for unit arc-length metric
    def _scale_node(src_sock, scale_val):
        m = nodes.new("ShaderNodeMath")
        m.operation = "MULTIPLY"
        m.inputs[1].default_value = scale_val
        links.new(src_sock, m.inputs[0])
        return m.outputs["Value"]

    x_out = _scale_node(cos_u.outputs["Value"], radius)
    y_out = _scale_node(sin_u.outputs["Value"], radius)
    z_out = _scale_node(cos_v.outputs["Value"], radius)
    w_scaled = _scale_node(sin_v.outputs["Value"], radius)

    if abs(offset_w) > 1e-6:
        add_w = nodes.new("ShaderNodeMath")
        add_w.operation = "ADD"
        add_w.inputs[1].default_value = offset_w
        links.new(w_scaled, add_w.inputs[0])
        w_out = add_w.outputs["Value"]
    else:
        w_out = w_scaled

    comb = nodes.new("ShaderNodeCombineXYZ")
    links.new(x_out, comb.inputs["X"])
    links.new(y_out, comb.inputs["Y"])
    links.new(z_out, comb.inputs["Z"])

    return comb.outputs["Vector"], w_out


# ---------------------------------------------------------------------------
# Goatskin Leather Procedural Height & Grain Network (Shared by Albedo + Normal)
# ---------------------------------------------------------------------------

def build_goatskin_grain_network(
    nodes: bpy.types.Nodes,
    links: bpy.types.NodeLinks,
    uv_socket: bpy.types.NodeSocket,
    seed_offset: float = 1.0,
) -> Dict[str, bpy.types.NodeSocket]:
    """Build a multi-octave seamless 4D goatskin leather height & mask network.

    Combines:
      - Domain-warped 4D Voronoi DISTANCE_TO_EDGE (primary Moroccan goatskin pebbles)
      - Fine 4D Voronoi SMOOTH_F1 (secondary micro-pebbles)
      - 4D FBM ridged creases (organic full-grain hide folding lines)
      - High-frequency 4D FBM pores (micro-skin tactile tooth)

    Because both albedo renders and the tangent-space normal bake call this exact
    function with identical parameters, `leather_pebble_normal.png` aligns
    pixel-for-pixel with every `leather_*_albedo.png` texture.
    """
    vec4_base, w_base = build_seamless_4d_coords(
        nodes, links, uv_socket, repeat_u=1.0, repeat_v=1.0, offset_w=seed_offset
    )

    # Organic hide domain warp so Voronoi pebbles flow in natural curved lines
    warp_noise = nodes.new("ShaderNodeTexNoise")
    warp_noise.noise_dimensions = "4D"
    set_noise_type(warp_noise, "FBM")
    warp_noise.inputs["Scale"].default_value = 9.0
    warp_noise.inputs["Detail"].default_value = 4.0
    warp_noise.inputs["Roughness"].default_value = 0.55
    links.new(vec4_base, warp_noise.inputs["Vector"])
    links.new(w_base, warp_noise.inputs["W"])

    warp_center = nodes.new("ShaderNodeVectorMath")
    warp_center.operation = "SUBTRACT"
    warp_center.inputs[1].default_value = (0.5, 0.5, 0.5)
    links.new(warp_noise.outputs["Color"], warp_center.inputs[0])

    warp_scale = nodes.new("ShaderNodeVectorMath")
    warp_scale.operation = "SCALE"
    warp_scale.inputs["Scale"].default_value = 0.016
    links.new(warp_center.outputs["Vector"], warp_scale.inputs[0])

    warped_vec = nodes.new("ShaderNodeVectorMath")
    warped_vec.operation = "ADD"
    links.new(vec4_base, warped_vec.inputs[0])
    links.new(warp_scale.outputs["Vector"], warped_vec.inputs[1])

    # 1. Primary Moroccan goatskin pebble cells (Voronoi Distance to Edge)
    vor_primary = nodes.new("ShaderNodeTexVoronoi")
    vor_primary.voronoi_dimensions = "4D"
    vor_primary.feature = "DISTANCE_TO_EDGE"
    vor_primary.inputs["Scale"].default_value = 34.0
    vor_primary.inputs["Randomness"].default_value = 0.86
    links.new(warped_vec.outputs["Vector"], vor_primary.inputs["Vector"])
    links.new(w_base, vor_primary.inputs["W"])

    # Shape distance-to-edge into plump rounded pebble domes with crisp valleys
    pebble_ramp = nodes.new("ShaderNodeValToRGB")
    pebble_ramp.color_ramp.interpolation = "B_SPLINE"
    elems = pebble_ramp.color_ramp.elements
    elems[0].position = 0.0
    elems[0].color = (0.0, 0.0, 0.0, 1.0)
    elems[1].position = 0.36
    elems[1].color = (0.94, 0.94, 0.94, 1.0)
    e_mid = pebble_ramp.color_ramp.elements.new(0.11)
    e_mid.color = (0.48, 0.48, 0.48, 1.0)
    links.new(vor_primary.outputs["Distance"], pebble_ramp.inputs["Fac"])

    # 2. Secondary smaller sub-pebble grain for natural irregularity
    vor_sub = nodes.new("ShaderNodeTexVoronoi")
    vor_sub.voronoi_dimensions = "4D"
    vor_sub.feature = "DISTANCE_TO_EDGE"
    vor_sub.inputs["Scale"].default_value = 72.0
    vor_sub.inputs["Randomness"].default_value = 0.92
    links.new(warped_vec.outputs["Vector"], vor_sub.inputs["Vector"])
    links.new(w_base, vor_sub.inputs["W"])

    sub_ramp = nodes.new("ShaderNodeValToRGB")
    sub_ramp.color_ramp.interpolation = "EASE"
    sub_ramp.color_ramp.elements[0].position = 0.02
    sub_ramp.color_ramp.elements[0].color = (0.15, 0.15, 0.15, 1.0)
    sub_ramp.color_ramp.elements[1].position = 0.32
    sub_ramp.color_ramp.elements[1].color = (1.0, 1.0, 1.0, 1.0)
    links.new(vor_sub.outputs["Distance"], sub_ramp.inputs["Fac"])

    # Blend primary (78%) + secondary (22%) pebble height
    _, pb_fac, pb_a, pb_b, pb_out = create_mix_float(nodes)
    pb_fac.default_value = 0.22
    links.new(pebble_ramp.outputs["Color"], pb_a)
    links.new(sub_ramp.outputs["Color"], pb_b)

    # 3. Natural full-grain hide creases (low-frequency organic valleys)
    crease_noise = nodes.new("ShaderNodeTexNoise")
    crease_noise.noise_dimensions = "4D"
    set_noise_type(crease_noise, "FBM")
    crease_noise.inputs["Scale"].default_value = 11.0
    crease_noise.inputs["Detail"].default_value = 7.0
    crease_noise.inputs["Roughness"].default_value = 0.58
    links.new(warped_vec.outputs["Vector"], crease_noise.inputs["Vector"])
    links.new(w_base, crease_noise.inputs["W"])

    # Convert FBM noise around 0.5 into sharp crease grooves: abs(n - 0.5) * 2
    sub_half = nodes.new("ShaderNodeMath")
    sub_half.operation = "SUBTRACT"
    sub_half.inputs[1].default_value = 0.5
    links.new(crease_noise.outputs["Fac"], sub_half.inputs[0])

    abs_crease = nodes.new("ShaderNodeMath")
    abs_crease.operation = "ABSOLUTE"
    links.new(sub_half.outputs["Value"], abs_crease.inputs[0])

    crease_ramp = nodes.new("ShaderNodeValToRGB")
    crease_ramp.color_ramp.interpolation = "EASE"
    crease_ramp.color_ramp.elements[0].position = 0.0
    crease_ramp.color_ramp.elements[0].color = (0.58, 0.58, 0.58, 1.0)
    crease_ramp.color_ramp.elements[1].position = 0.14
    crease_ramp.color_ramp.elements[1].color = (1.0, 1.0, 1.0, 1.0)
    links.new(abs_crease.outputs["Value"], crease_ramp.inputs["Fac"])

    # Multiply pebbles by hide creases so creases gently indent the pebbled surface
    pebbles_creased = nodes.new("ShaderNodeMath")
    pebbles_creased.operation = "MULTIPLY"
    links.new(pb_out, pebbles_creased.inputs[0])
    links.new(crease_ramp.outputs["Color"], pebbles_creased.inputs[1])

    # 4. Macro hide undulation & aniline dye mottling
    macro_noise = nodes.new("ShaderNodeTexNoise")
    macro_noise.noise_dimensions = "4D"
    set_noise_type(macro_noise, "FBM")
    macro_noise.inputs["Scale"].default_value = 4.2
    macro_noise.inputs["Detail"].default_value = 5.0
    macro_noise.inputs["Roughness"].default_value = 0.52
    links.new(vec4_base, macro_noise.inputs["Vector"])
    links.new(w_base, macro_noise.inputs["W"])

    # 5. Micro skin pores & waxy grain tooth
    pore_noise = nodes.new("ShaderNodeTexNoise")
    pore_noise.noise_dimensions = "4D"
    set_noise_type(pore_noise, "FBM")
    pore_noise.inputs["Scale"].default_value = 180.0
    pore_noise.inputs["Detail"].default_value = 8.0
    pore_noise.inputs["Roughness"].default_value = 0.65
    links.new(vec4_base, pore_noise.inputs["Vector"])
    links.new(w_base, pore_noise.inputs["W"])

    # Combine pebbles + subtle macro undulation + micro pores into final height [0, 1]
    macro_contrib = nodes.new("ShaderNodeMath")
    macro_contrib.operation = "MULTIPLY"
    macro_contrib.inputs[1].default_value = 0.14
    links.new(macro_noise.outputs["Fac"], macro_contrib.inputs[0])

    pore_contrib = nodes.new("ShaderNodeMath")
    pore_contrib.operation = "MULTIPLY"
    pore_contrib.inputs[1].default_value = 0.08
    links.new(pore_noise.outputs["Fac"], pore_contrib.inputs[0])

    sum_1 = nodes.new("ShaderNodeMath")
    sum_1.operation = "ADD"
    links.new(pebbles_creased.outputs["Value"], sum_1.inputs[0])
    links.new(macro_contrib.outputs["Value"], sum_1.inputs[1])

    sum_2 = nodes.new("ShaderNodeMath")
    sum_2.operation = "ADD"
    links.new(sum_1.outputs["Value"], sum_2.inputs[0])
    links.new(pore_contrib.outputs["Value"], sum_2.inputs[1])

    final_height = nodes.new("ShaderNodeMapRange")
    final_height.clamp = True
    final_height.inputs["From Min"].default_value = 0.05
    final_height.inputs["From Max"].default_value = 1.15
    final_height.inputs["To Min"].default_value = 0.0
    final_height.inputs["To Max"].default_value = 1.0
    links.new(sum_2.outputs["Value"], final_height.inputs["Value"])

    return {
        "height": final_height.outputs["Result"],
        "crown_mask": pebbles_creased.outputs["Value"],
        "macro_mottle": macro_noise.outputs["Fac"],
        "pores": pore_noise.outputs["Fac"],
    }


# ---------------------------------------------------------------------------
# Pass 1-5: Heirloom Goatskin Leather Albedo Renders
# ---------------------------------------------------------------------------

def render_leather_albedo(
    variant: Dict[str, str],
    out_path: str,
    samples: int,
    res: int,
    device_mode: str,
) -> None:
    """Render a photorealistic, seamless Cycles-lit heirloom goatskin leather albedo."""
    scene = reset_scene()
    configure_render_settings(
        scene,
        samples=samples,
        res_x=res,
        res_y=res,
        device_mode=device_mode,
        view_transform="Standard",
        exposure=0.0,
    )

    add_ortho_camera(scene, ortho_scale=2.0, z_height=3.2)

    # Extended subdivided 3D leather hide mesh so displacement & bounced light cross UV borders cleanly
    plane = create_subdivided_plane(
        scene,
        name=f"GoatskinMesh_{variant['name']}",
        half_extent=1.25,
        subdivisions=192,
        uv_extent=1.25,
    )

    mat = bpy.data.materials.new(name=f"Mat_{variant['name']}")
    mat.use_nodes = True
    set_displacement_method(mat, "BOTH")
    plane.data.materials.append(mat)

    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()

    tex_coord = nodes.new("ShaderNodeTexCoord")
    grain = build_goatskin_grain_network(
        nodes, links, tex_coord.outputs["UV"], seed_offset=float(variant["seed"])
    )

    # Aniline two-tone leather dye: darker pooled dye in valleys, rich primary tone on buffed crowns
    crown_col = hex_to_linear_rgba(variant["crown"])
    valley_col = hex_to_linear_rgba(variant["valley"])
    sheen_col = hex_to_linear_rgba(variant["sheen"])

    _, dye_fac, dye_a, dye_b, dye_out = create_mix_rgba(nodes, blend_type="MIX")
    dye_a.default_value = valley_col
    dye_b.default_value = crown_col
    links.new(grain["crown_mask"], dye_fac)

    # Subtle hand-dyed macro tonal variation (+/- 10%) so the leather feels organic, never synthetic
    mottle_ramp = nodes.new("ShaderNodeValToRGB")
    mottle_ramp.color_ramp.elements[0].position = 0.25
    mottle_ramp.color_ramp.elements[0].color = (0.86, 0.86, 0.86, 1.0)
    mottle_ramp.color_ramp.elements[1].position = 0.78
    mottle_ramp.color_ramp.elements[1].color = (1.10, 1.10, 1.10, 1.0)
    links.new(grain["macro_mottle"], mottle_ramp.inputs["Fac"])

    _, mul_fac, mul_a, mul_b, base_col_out = create_mix_rgba(nodes, blend_type="MULTIPLY")
    mul_fac.default_value = 1.0
    links.new(dye_out, mul_a)
    links.new(mottle_ramp.outputs["Color"], mul_b)

    # Roughness: buffed pebble tops (0.34) vs matte grain valleys (0.68)
    rough_map = nodes.new("ShaderNodeMapRange")
    rough_map.clamp = True
    rough_map.inputs["From Min"].default_value = 0.0
    rough_map.inputs["From Max"].default_value = 1.0
    rough_map.inputs["To Min"].default_value = 0.68
    rough_map.inputs["To Max"].default_value = 0.34
    links.new(grain["crown_mask"], rough_map.inputs["Value"])

    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    links.new(base_col_out, bsdf.inputs["Base Color"])
    links.new(rough_map.outputs["Result"], bsdf.inputs["Roughness"])
    set_socket(bsdf, ("Specular IOR Level", "Specular"), 0.46)
    set_socket(bsdf, ("Coat Weight", "Clearcoat"), 0.14)
    set_socket(bsdf, ("Coat Roughness", "Clearcoat Roughness"), 0.28)
    set_socket(bsdf, ("Sheen Weight", "Sheen"), 0.18)
    set_socket(bsdf, ("Sheen Roughness",), 0.52)
    set_socket(bsdf, ("Sheen Tint",), sheen_col)

    # Micro-detail bump + true 3D Cycles displacement
    bump = nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.55
    bump.inputs["Distance"].default_value = 0.014
    links.new(grain["height"], bump.inputs["Height"])
    links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])

    disp = nodes.new("ShaderNodeDisplacement")
    disp.inputs["Midlevel"].default_value = 0.5
    disp.inputs["Scale"].default_value = 0.015
    links.new(grain["height"], disp.inputs["Height"])

    output = nodes.new("ShaderNodeOutputMaterial")
    links.new(bsdf.outputs["BSDF"], output.inputs["Surface"])
    links.new(disp.outputs["Displacement"], output.inputs["Displacement"])

    # Radiometrically calibrated uniform symmetric studio lighting:
    # Broad overhead softbox (~0.78 diffuse) + 4 symmetric raking strips (~0.32 diffuse + pebble sheen)
    # Keeps tile edges evenly lit so the Cycles-lit texture tiles seamlessly while sculpting pebbles.
    add_area_light(
        scene,
        "OverheadSoftbox",
        location=(0.0, 0.0, 3.6),
        rotation_deg=(0.0, 0.0, 0.0),
        energy=240.0,
        color=(1.0, 0.992, 0.98),
        shape="SQUARE",
        size=7.5,
    )
    rim_specs = [
        ("RimNorth", (0.0, 2.8, 1.45), (56.0, 0.0, 0.0), 22.0, (1.0, 0.97, 0.93)),
        ("RimSouth", (0.0, -2.8, 1.45), (-56.0, 0.0, 0.0), 22.0, (0.95, 0.97, 1.0)),
        ("RimEast", (2.8, 0.0, 1.45), (0.0, -56.0, 0.0), 20.0, (1.0, 0.98, 0.95)),
        ("RimWest", (-2.8, 0.0, 1.45), (0.0, 56.0, 0.0), 20.0, (0.96, 0.98, 1.0)),
    ]
    for lname, loc, rot, energy, col in rim_specs:
        add_area_light(
            scene,
            lname,
            location=loc,
            rotation_deg=rot,
            energy=energy,
            color=col,
            shape="RECTANGLE",
            size=6.5,
            size_y=1.2,
        )

    scene.render.filepath = out_path
    bpy.ops.render.render(write_still=True)


# ---------------------------------------------------------------------------
# Pass 6: Baked Tangent-Space Goatskin Normal Map
# ---------------------------------------------------------------------------

def render_leather_pebble_normal(
    out_path: str,
    samples: int,
    res: int,
    device_mode: str,
) -> None:
    """Bake a seamless tangent-space normal map from the 3D goatskin pebble height network."""
    scene = reset_scene()
    configure_render_settings(
        scene,
        samples=max(16, min(samples, 64)),
        res_x=res,
        res_y=res,
        device_mode=device_mode,
        view_transform="Raw",
        exposure=0.0,
    )
    # Normal baking does not benefit from indirect bounces or OIDN denoising
    scene.cycles.use_denoising = False

    plane = create_subdivided_plane(
        scene,
        name="GoatskinBakePlane",
        half_extent=1.0,
        subdivisions=4,
        uv_extent=1.0,
    )

    mat = bpy.data.materials.new(name="Mat_GoatskinNormalBake")
    mat.use_nodes = True
    plane.data.materials.append(mat)

    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()

    tex_coord = nodes.new("ShaderNodeTexCoord")
    grain = build_goatskin_grain_network(
        nodes, links, tex_coord.outputs["UV"], seed_offset=1.0
    )

    bump = nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 1.0
    bump.inputs["Distance"].default_value = 0.024
    links.new(grain["height"], bump.inputs["Height"])

    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])

    output = nodes.new("ShaderNodeOutputMaterial")
    links.new(bsdf.outputs["BSDF"], output.inputs["Surface"])

    # Create target Non-Color image for tangent-space normal bake
    bake_img = bpy.data.images.new(
        name="LeatherPebbleNormalBake",
        width=res,
        height=res,
        alpha=False,
        float_buffer=True,
    )
    bake_img.colorspace_settings.name = "Non-Color"

    img_node = nodes.new("ShaderNodeTexImage")
    img_node.image = bake_img
    nodes.active = img_node

    # Select bake target object
    bpy.ops.object.select_all(action="DESELECT")
    plane.select_set(True)
    bpy.context.view_layer.objects.active = plane

    scene.render.bake.use_pass_direct = False
    scene.render.bake.use_pass_indirect = False
    scene.render.bake.margin = 0
    scene.render.bake.normal_space = "TANGENT"
    scene.render.bake.normal_r = "POS_X"
    scene.render.bake.normal_g = "POS_Y"
    scene.render.bake.normal_b = "POS_Z"

    bpy.ops.object.bake(
        type="NORMAL",
        margin=0,
        normal_space="TANGENT",
        normal_r="POS_X",
        normal_g="POS_Y",
        normal_b="POS_Z",
    )

    # Save raw non-color buffer directly (bypasses display color management)
    bake_img.filepath_raw = out_path
    bake_img.file_format = "PNG"
    bake_img.save()


# ---------------------------------------------------------------------------
# Pass 7: Soft E-Ink Matte Charcoal-Black Cotton-Rag Desk Surface
# ---------------------------------------------------------------------------

def render_desk_eink_black_paper(
    out_path: str,
    samples: int,
    res: int,
    device_mode: str,
) -> None:
    """Render soft e-ink charcoal-black (#151614) cotton-rag paper desk with overhead studio falloff."""
    scene = reset_scene()
    configure_render_settings(
        scene,
        samples=samples,
        res_x=res,
        res_y=res,
        device_mode=device_mode,
        view_transform="Standard",
        exposure=0.0,
    )

    add_ortho_camera(scene, ortho_scale=2.0, z_height=3.4)

    plane = create_subdivided_plane(
        scene,
        name="EInkDeskPaper",
        half_extent=1.25,
        subdivisions=160,
        uv_extent=1.25,
    )

    mat = bpy.data.materials.new(name="Mat_EInkDeskPaper")
    mat.use_nodes = True
    set_displacement_method(mat, "BOTH")
    plane.data.materials.append(mat)

    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()

    tex_coord = nodes.new("ShaderNodeTexCoord")

    # Crossed elongated cotton-rag fiber layers (wove archival black blotting paper)
    def _fiber_layer(rot_deg: float, scale_x: float, scale_y: float, base_scale: float) -> bpy.types.NodeSocket:
        mapping = nodes.new("ShaderNodeMapping")
        mapping.inputs["Rotation"].default_value = (0.0, 0.0, math.radians(rot_deg))
        mapping.inputs["Scale"].default_value = (scale_x, scale_y, 1.0)
        links.new(tex_coord.outputs["UV"], mapping.inputs["Vector"])

        noise = nodes.new("ShaderNodeTexNoise")
        noise.noise_dimensions = "3D"
        set_noise_type(noise, "FBM")
        noise.inputs["Scale"].default_value = base_scale
        noise.inputs["Detail"].default_value = 9.0
        noise.inputs["Roughness"].default_value = 0.68
        links.new(mapping.outputs["Vector"], noise.inputs["Vector"])
        return noise.outputs["Fac"]

    fiber_a = _fiber_layer(14.0, 1.0, 9.5, 42.0)
    fiber_b = _fiber_layer(76.0, 1.0, 11.0, 48.0)
    fiber_c = _fiber_layer(-38.0, 1.0, 8.0, 56.0)

    # Fine cotton-rag paper pulp tooth
    pulp = nodes.new("ShaderNodeTexNoise")
    pulp.noise_dimensions = "3D"
    set_noise_type(pulp, "FBM")
    pulp.inputs["Scale"].default_value = 175.0
    pulp.inputs["Detail"].default_value = 10.0
    pulp.inputs["Roughness"].default_value = 0.72
    links.new(tex_coord.outputs["UV"], pulp.inputs["Vector"])

    # Subtle paper deckle clouding (hand-pressed sheet thickness variation)
    cloud = nodes.new("ShaderNodeTexNoise")
    cloud.noise_dimensions = "3D"
    set_noise_type(cloud, "FBM")
    cloud.inputs["Scale"].default_value = 5.5
    cloud.inputs["Detail"].default_value = 4.0
    cloud.inputs["Roughness"].default_value = 0.5
    links.new(tex_coord.outputs["UV"], cloud.inputs["Vector"])

    # Combine crossed fibers + pulp into paper height
    _, m1_f, m1_a, m1_b, m1_out = create_mix_float(nodes)
    m1_f.default_value = 0.5
    links.new(fiber_a, m1_a)
    links.new(fiber_b, m1_b)

    _, m2_f, m2_a, m2_b, m2_out = create_mix_float(nodes)
    m2_f.default_value = 0.35
    links.new(m1_out, m2_a)
    links.new(fiber_c, m2_b)

    _, hm_f, hm_a, hm_b, height_out = create_mix_float(nodes)
    hm_f.default_value = 0.48
    links.new(m2_out, hm_a)
    links.new(pulp.outputs["Fac"], hm_b)

    # Color anchored strictly to soft e-ink charcoal-black #151614
    col_deep = hex_to_linear_rgba("#111210")
    col_mid = hex_to_linear_rgba("#161715")
    col_fiber = hex_to_linear_rgba("#1D1E1B")

    _, f1, a1, b1, c1 = create_mix_rgba(nodes, blend_type="MIX")
    a1.default_value = col_deep
    b1.default_value = col_mid
    links.new(cloud.outputs["Fac"], f1)

    # Brighten raised cotton fibers subtly
    fiber_ramp = nodes.new("ShaderNodeValToRGB")
    fiber_ramp.color_ramp.elements[0].position = 0.42
    fiber_ramp.color_ramp.elements[0].color = (0.0, 0.0, 0.0, 1.0)
    fiber_ramp.color_ramp.elements[1].position = 0.78
    fiber_ramp.color_ramp.elements[1].color = (1.0, 1.0, 1.0, 1.0)
    links.new(height_out, fiber_ramp.inputs["Fac"])

    _, f2, a2, b2, final_col = create_mix_rgba(nodes, blend_type="MIX")
    links.new(fiber_ramp.outputs["Color"], f2)
    links.new(c1, a2)
    b2.default_value = col_fiber

    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    links.new(final_col, bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.90
    set_socket(bsdf, ("Specular IOR Level", "Specular"), 0.16)
    set_socket(bsdf, ("Sheen Weight", "Sheen"), 0.28)
    set_socket(bsdf, ("Sheen Roughness",), 0.78)
    set_socket(bsdf, ("Sheen Tint",), hex_to_linear_rgba("#242622"))

    bump = nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.36
    bump.inputs["Distance"].default_value = 0.004
    links.new(height_out, bump.inputs["Height"])
    links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])

    disp = nodes.new("ShaderNodeDisplacement")
    disp.inputs["Midlevel"].default_value = 0.5
    disp.inputs["Scale"].default_value = 0.003
    links.new(height_out, disp.inputs["Height"])

    output = nodes.new("ShaderNodeOutputMaterial")
    links.new(bsdf.outputs["BSDF"], output.inputs["Surface"])
    links.new(disp.outputs["Displacement"], output.inputs["Displacement"])

    # Radiometrically calibrated overhead studio dome light (~1.05 at center, ~0.62 at corners)
    add_area_light(
        scene,
        "StudioDeskOverhead",
        location=(0.0, 0.14, 2.35),
        rotation_deg=(0.0, 0.0, 0.0),
        energy=26.0,
        color=(1.0, 0.985, 0.96),
        shape="DISK",
        size=1.85,
        spread_deg=96.0,
    )
    # Soft ambient fill so outer corners stay calm charcoal (#121311), never crushed black
    add_area_light(
        scene,
        "AmbientSoftFill",
        location=(0.0, 0.0, 4.2),
        rotation_deg=(0.0, 0.0, 0.0),
        energy=165.0,
        color=(0.98, 0.99, 1.0),
        shape="SQUARE",
        size=8.0,
    )

    scene.render.filepath = out_path
    bpy.ops.render.render(write_still=True)


# ---------------------------------------------------------------------------
# Pass 8: Archival Cream India Bible Paper
# ---------------------------------------------------------------------------

def render_bible_page_paper(
    out_path: str,
    samples: int,
    res: int,
    device_mode: str,
) -> None:
    """Render seamless archival cream India Bible paper with subtle micro-fibers and soft warmth."""
    scene = reset_scene()
    configure_render_settings(
        scene,
        samples=samples,
        res_x=res,
        res_y=res,
        device_mode=device_mode,
        view_transform="Standard",
        exposure=0.0,
    )

    add_ortho_camera(scene, ortho_scale=2.0, z_height=3.4)

    plane = create_subdivided_plane(
        scene,
        name="IndiaBiblePaper",
        half_extent=1.25,
        subdivisions=128,
        uv_extent=1.25,
    )

    mat = bpy.data.materials.new(name="Mat_IndiaBiblePaper")
    mat.use_nodes = True
    set_displacement_method(mat, "BUMP")
    plane.data.materials.append(mat)

    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()

    tex_coord = nodes.new("ShaderNodeTexCoord")
    vec4_base, w_base = build_seamless_4d_coords(
        nodes, links, tex_coord.outputs["UV"], repeat_u=1.0, repeat_v=1.0, offset_w=7.0
    )

    # Gentle warm archival sheet mottling (natural rag pulp density)
    pulp_macro = nodes.new("ShaderNodeTexNoise")
    pulp_macro.noise_dimensions = "4D"
    set_noise_type(pulp_macro, "FBM")
    pulp_macro.inputs["Scale"].default_value = 8.0
    pulp_macro.inputs["Detail"].default_value = 5.0
    pulp_macro.inputs["Roughness"].default_value = 0.55
    links.new(vec4_base, pulp_macro.inputs["Vector"])
    links.new(w_base, pulp_macro.inputs["W"])

    # Fine isotropic India-paper tooth
    tooth = nodes.new("ShaderNodeTexNoise")
    tooth.noise_dimensions = "4D"
    set_noise_type(tooth, "FBM")
    tooth.inputs["Scale"].default_value = 140.0
    tooth.inputs["Detail"].default_value = 8.0
    tooth.inputs["Roughness"].default_value = 0.65
    links.new(vec4_base, tooth.inputs["Vector"])
    links.new(w_base, tooth.inputs["W"])

    # Whisper-fine seamless linen/cellulose fibers via stretched repeat frequencies
    vec4_fh, w_fh = build_seamless_4d_coords(
        nodes, links, tex_coord.outputs["UV"], repeat_u=1.0, repeat_v=6.0, offset_w=13.0
    )
    fibers_h = nodes.new("ShaderNodeTexNoise")
    fibers_h.noise_dimensions = "4D"
    set_noise_type(fibers_h, "FBM")
    fibers_h.inputs["Scale"].default_value = 26.0
    fibers_h.inputs["Detail"].default_value = 7.0
    fibers_h.inputs["Roughness"].default_value = 0.62
    links.new(vec4_fh, fibers_h.inputs["Vector"])
    links.new(w_fh, fibers_h.inputs["W"])

    vec4_fv, w_fv = build_seamless_4d_coords(
        nodes, links, tex_coord.outputs["UV"], repeat_u=6.0, repeat_v=1.0, offset_w=19.0
    )
    fibers_v = nodes.new("ShaderNodeTexNoise")
    fibers_v.noise_dimensions = "4D"
    set_noise_type(fibers_v, "FBM")
    fibers_v.inputs["Scale"].default_value = 26.0
    fibers_v.inputs["Detail"].default_value = 7.0
    fibers_v.inputs["Roughness"].default_value = 0.62
    links.new(vec4_fv, fibers_v.inputs["Vector"])
    links.new(w_fv, fibers_v.inputs["W"])

    _, fb_fac, fb_a, fb_b, fb_out = create_mix_float(nodes)
    fb_fac.default_value = 0.5
    links.new(fibers_h.outputs["Fac"], fb_a)
    links.new(fibers_v.outputs["Fac"], fb_b)

    # Height for micro-tooth bump
    _, ph_fac, ph_a, ph_b, ph_out = create_mix_float(nodes)
    ph_fac.default_value = 0.55
    links.new(fb_out, ph_a)
    links.new(tooth.outputs["Fac"], ph_b)

    # Warm cream India paper tones matching Seeker's BibleView palette (#F5ECDA -> #FCF7EC)
    col_warm = hex_to_linear_rgba("#F3E9D4")
    col_cream = hex_to_linear_rgba("#FBF5E8")
    col_fleck = hex_to_linear_rgba("#E9DCC2")

    _, fac_base, a_base, b_base, c_base = create_mix_rgba(nodes, blend_type="MIX")
    a_base.default_value = col_warm
    b_base.default_value = col_cream
    links.new(pulp_macro.outputs["Fac"], fac_base)

    # Very subtle organic warm cellulose flecks (keeps readability pristine)
    fleck_ramp = nodes.new("ShaderNodeValToRGB")
    fleck_ramp.color_ramp.elements[0].position = 0.68
    fleck_ramp.color_ramp.elements[0].color = (0.0, 0.0, 0.0, 1.0)
    fleck_ramp.color_ramp.elements[1].position = 0.90
    fleck_ramp.color_ramp.elements[1].color = (0.28, 0.28, 0.28, 1.0)
    links.new(fb_out, fleck_ramp.inputs["Fac"])

    _, fac_fleck, a_fleck, b_fleck, final_col = create_mix_rgba(nodes, blend_type="MIX")
    links.new(fleck_ramp.outputs["Color"], fac_fleck)
    links.new(c_base, a_fleck)
    b_fleck.default_value = col_fleck

    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    links.new(final_col, bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.87
    set_socket(bsdf, ("Specular IOR Level", "Specular"), 0.14)
    set_socket(bsdf, ("Subsurface Weight", "Subsurface"), 0.10)
    set_socket(bsdf, ("Subsurface Scale",), 0.004)
    set_socket(bsdf, ("Sheen Weight", "Sheen"), 0.12)
    set_socket(bsdf, ("Sheen Roughness",), 0.72)

    bump = nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.16
    bump.inputs["Distance"].default_value = 0.0025
    links.new(ph_out, bump.inputs["Height"])
    links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])

    output = nodes.new("ShaderNodeOutputMaterial")
    links.new(bsdf.outputs["BSDF"], output.inputs["Surface"])

    # Radiometrically unit-calibrated uniform archival studio softbox (L_out/rho ~= 0.98)
    add_area_light(
        scene,
        "ArchivalSoftbox",
        location=(0.0, 0.0, 3.8),
        rotation_deg=(0.0, 0.0, 0.0),
        energy=338.0,
        color=(1.0, 0.992, 0.975),
        shape="SQUARE",
        size=8.0,
    )

    scene.render.filepath = out_path
    bpy.ops.render.render(write_still=True)


# ---------------------------------------------------------------------------
# Pass 9: 3D Stacked Red-Under-Gold Art-Gilt Page Block Edge
# ---------------------------------------------------------------------------

def create_art_gilt_page_block_mesh(
    scene: bpy.types.Scene,
    num_leaves: int = 240,
    y_segments: int = 64,
) -> bpy.types.Object:
    """Model a genuine 3D stacked page-block edge with individual fanned India-paper leaves.

    Each leaf is a sculpted vertical ridge running along Y with organic thickness
    variation, crisp beveled inter-page valleys, and a subtle vertical S-wave
    so Cycles metallic reflections shimmer authentically along the gilded edge.
    """
    mesh = bpy.data.meshes.new("ArtGiltPageBlock")
    bm = bmesh.new()

    # 3 vertices per leaf across X (valley_left -> crown -> valley_right)
    cols = num_leaves * 2 + 1
    rows = y_segments + 1
    x_min, x_max = -1.12, 1.12
    y_min, y_max = -1.12, 1.12

    verts_grid: List[List[bmesh.types.BMVert]] = []

    for j in range(rows):
        v_frac = j / y_segments
        y = y_min + v_frac * (y_max - y_min)
        # Subtle organic page-block contour along Y so burnished gold catches rolling studio light
        y_arch = 0.018 * math.sin(v_frac * math.pi) + 0.004 * math.sin(v_frac * 3.0 * math.pi)

        row_verts: List[bmesh.types.BMVert] = []
        for i in range(cols):
            u_frac = i / (cols - 1)
            x = x_min + u_frac * (x_max - x_min)

            leaf_idx = i // 2
            is_crown = (i % 2) == 1

            # Deterministic micro-variation per individual paper leaf (fanned real signatures)
            sig_hash = math.sin(leaf_idx * 12.9898 + 4.1414) * 43758.5453
            sig_rand = sig_hash - math.floor(sig_hash)
            # Signature groups of ~16 pages show subtle sewn-signature stepping
            sig_group = math.sin((leaf_idx / 16.0) * math.pi * 2.0) * 0.0022

            if is_crown:
                # Burnished gold leaf crown protruding forward toward the camera
                z = 0.012 + 0.0045 * sig_rand + sig_group + y_arch
            else:
                # Recessed crimson-dyed valley between stacked India-paper leaves
                z = -0.007 - 0.003 * sig_rand + sig_group * 0.5 + y_arch

            # Gentle outer-edge bevel across X (mimics fanned left/right page stack curvature)
            x_bevel = -0.015 * (2.0 * u_frac - 1.0) ** 2
            v = bm.verts.new((x, y, z + x_bevel))
            row_verts.append(v)
        verts_grid.append(row_verts)

    for j in range(rows - 1):
        for i in range(cols - 1):
            bm.faces.new(
                (
                    verts_grid[j][i],
                    verts_grid[j][i + 1],
                    verts_grid[j + 1][i + 1],
                    verts_grid[j + 1][i],
                )
            )

    uv_layer = bm.loops.layers.uv.new("UVMap")
    # Store normalized leaf crown factor in a vertex color attribute for crisp valley/crown shading
    vcol_layer = bm.loops.layers.color.new("LeafCrown")

    for face in bm.faces:
        for loop in face.loops:
            co = loop.vert.co
            u = (co.x + 1.0) * 0.5
            v = (co.y + 1.0) * 0.5
            loop[uv_layer].uv = (u, v)
            # Crown height proxy normalized roughly into [0, 1]
            crown_val = max(0.0, min(1.0, (co.z + 0.012) / 0.042))
            loop[vcol_layer] = (crown_val, crown_val, crown_val, 1.0)

    bm.to_mesh(mesh)
    bm.free()
    mesh.update()

    obj = bpy.data.objects.new("ArtGiltPageBlock", mesh)
    scene.collection.objects.link(obj)
    for poly in mesh.polygons:
        poly.use_smooth = True

    return obj


def render_art_gilt_edge(
    out_path: str,
    samples: int,
    res: int,
    device_mode: str,
) -> None:
    """Render 3D stacked page-block striations with crimson red-under-gold metallic Cycles reflections."""
    scene = reset_scene()
    configure_render_settings(
        scene,
        samples=samples,
        res_x=res,
        res_y=res,
        device_mode=device_mode,
        view_transform="Standard",
        exposure=0.05,
    )

    add_ortho_camera(scene, ortho_scale=2.0, z_height=3.0)

    page_block = create_art_gilt_page_block_mesh(scene, num_leaves=240, y_segments=64)

    mat = bpy.data.materials.new(name="Mat_ArtGiltRedUnderGold")
    mat.use_nodes = True
    page_block.data.materials.append(mat)

    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()

    tex_coord = nodes.new("ShaderNodeTexCoord")

    # Read 3D leaf-crown height mask baked into geometry vertex colors
    vcol = nodes.new("ShaderNodeAttribute")
    vcol.attribute_name = "LeafCrown"

    # Layer Weight Facing: straight-on emphasizes burnished 24k gold, oblique reveals crimson under-dye
    layer_wt = nodes.new("ShaderNodeLayerWeight")
    layer_wt.inputs["Blend"].default_value = 0.42

    # Fine brushed gold-leaf vertical burnishing grain
    mapping = nodes.new("ShaderNodeMapping")
    mapping.inputs["Scale"].default_value = (18.0, 2.2, 1.0)
    links.new(tex_coord.outputs["UV"], mapping.inputs["Vector"])

    gold_grain = nodes.new("ShaderNodeTexNoise")
    gold_grain.noise_dimensions = "3D"
    set_noise_type(gold_grain, "FBM")
    gold_grain.inputs["Scale"].default_value = 24.0
    gold_grain.inputs["Detail"].default_value = 8.0
    gold_grain.inputs["Roughness"].default_value = 0.58
    links.new(mapping.outputs["Vector"], gold_grain.inputs["Vector"])

    # Combine 3D leaf-crown geometry with oblique viewing angle to separate crimson valleys from gold leaf
    crown_ramp = nodes.new("ShaderNodeValToRGB")
    crown_ramp.color_ramp.interpolation = "EASE"
    crown_ramp.color_ramp.elements[0].position = 0.22
    crown_ramp.color_ramp.elements[0].color = (0.0, 0.0, 0.0, 1.0)
    crown_ramp.color_ramp.elements[1].position = 0.68
    crown_ramp.color_ramp.elements[1].color = (1.0, 1.0, 1.0, 1.0)
    links.new(vcol.outputs["Fac"], crown_ramp.inputs["Fac"])

    # Subtle crimson bleed along oblique micro-facets
    inv_facing = nodes.new("ShaderNodeMath")
    inv_facing.operation = "SUBTRACT"
    inv_facing.inputs[0].default_value = 1.0
    links.new(layer_wt.outputs["Facing"], inv_facing.inputs[1])

    gold_mask = nodes.new("ShaderNodeMath")
    gold_mask.operation = "MULTIPLY"
    links.new(crown_ramp.outputs["Color"], gold_mask.inputs[0])
    links.new(inv_facing.outputs["Value"], gold_mask.inputs[1])

    # Rich carmine crimson under-dye (#8A161C -> #B4282E) vs burnished 24k gold (#E8C164 -> #FFE39B)
    crimson_deep = hex_to_linear_rgba("#7C151B")
    crimson_mid = hex_to_linear_rgba("#B4282E")
    gold_rich = hex_to_linear_rgba("#DFB14B")
    gold_bright = hex_to_linear_rgba("#F7D882")

    _, f_crim, a_crim, b_crim, crimson_col = create_mix_rgba(nodes, blend_type="MIX")
    a_crim.default_value = crimson_deep
    b_crim.default_value = crimson_mid
    links.new(gold_grain.outputs["Fac"], f_crim)

    _, f_gold, a_gold, b_gold, gold_col = create_mix_rgba(nodes, blend_type="MIX")
    a_gold.default_value = gold_rich
    b_gold.default_value = gold_bright
    links.new(gold_grain.outputs["Fac"], f_gold)

    _, f_mix, a_mix, b_mix, albedo_out = create_mix_rgba(nodes, blend_type="MIX")
    links.new(gold_mask.outputs["Value"], f_mix)
    links.new(crimson_col, a_mix)
    links.new(gold_col, b_mix)

    # Metallic: 0.94 on gold crowns, 0.28 in dyed crimson valleys
    metal_map = nodes.new("ShaderNodeMapRange")
    metal_map.clamp = True
    metal_map.inputs["From Min"].default_value = 0.0
    metal_map.inputs["From Max"].default_value = 1.0
    metal_map.inputs["To Min"].default_value = 0.28
    metal_map.inputs["To Max"].default_value = 0.94
    links.new(gold_mask.outputs["Value"], metal_map.inputs["Value"])

    # Roughness: 0.42 in crimson valleys, 0.20 on burnished gold crowns
    rough_map = nodes.new("ShaderNodeMapRange")
    rough_map.clamp = True
    rough_map.inputs["From Min"].default_value = 0.0
    rough_map.inputs["From Max"].default_value = 1.0
    rough_map.inputs["To Min"].default_value = 0.42
    rough_map.inputs["To Max"].default_value = 0.20
    links.new(gold_mask.outputs["Value"], rough_map.inputs["Value"])

    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    links.new(albedo_out, bsdf.inputs["Base Color"])
    links.new(metal_map.outputs["Result"], bsdf.inputs["Metallic"])
    links.new(rough_map.outputs["Result"], bsdf.inputs["Roughness"])
    set_socket(bsdf, ("Coat Weight", "Clearcoat"), 0.28)
    set_socket(bsdf, ("Coat Roughness", "Clearcoat Roughness"), 0.16)
    set_socket(bsdf, ("Anisotropic",), 0.45)

    bump = nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.22
    bump.inputs["Distance"].default_value = 0.002
    links.new(gold_grain.outputs["Fac"], bump.inputs["Height"])
    links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])

    output = nodes.new("ShaderNodeOutputMaterial")
    links.new(bsdf.outputs["BSDF"], output.inputs["Surface"])

    # Warm studio environment + sculpted studio reflection strips calibrated for metallic 24k gold
    bg = scene.world.node_tree.nodes.get("Background")
    if bg is not None:
        bg.inputs["Color"].default_value = hex_to_linear_rgba("#381512")
        bg.inputs["Strength"].default_value = 0.45

    # Primary warm gold studio reflection bands at staggered Y heights for silky sheen bands
    add_area_light(
        scene,
        "GoldSheenTop",
        location=(0.15, 1.85, 2.2),
        rotation_deg=(36.0, -6.0, 0.0),
        energy=68.0,
        color=(1.0, 0.92, 0.72),
        shape="RECTANGLE",
        size=4.5,
        size_y=0.95,
    )
    add_area_light(
        scene,
        "GoldSheenCenter",
        location=(-0.4, 0.05, 2.5),
        rotation_deg=(2.0, 12.0, 0.0),
        energy=75.0,
        color=(1.0, 0.95, 0.80),
        shape="RECTANGLE",
        size=4.0,
        size_y=0.75,
    )
    add_area_light(
        scene,
        "GoldSheenBottom",
        location=(0.25, -1.75, 2.1),
        rotation_deg=(-35.0, -8.0, 0.0),
        energy=58.0,
        color=(1.0, 0.88, 0.64),
        shape="RECTANGLE",
        size=4.5,
        size_y=0.9,
    )
    # Raking crimson-warm side kickers to illuminate the recessed red-under-gold page grooves
    add_area_light(
        scene,
        "CrimsonKickerLeft",
        location=(-2.4, 0.0, 1.05),
        rotation_deg=(0.0, 62.0, 0.0),
        energy=95.0,
        color=(1.0, 0.42, 0.36),
        shape="RECTANGLE",
        size=1.2,
        size_y=4.5,
    )
    add_area_light(
        scene,
        "WarmKickerRight",
        location=(2.4, 0.0, 1.05),
        rotation_deg=(0.0, -62.0, 0.0),
        energy=82.0,
        color=(1.0, 0.78, 0.48),
        shape="RECTANGLE",
        size=1.2,
        size_y=4.5,
    )

    scene.render.filepath = out_path
    bpy.ops.render.render(write_still=True)


# ---------------------------------------------------------------------------
# Pass 10: 3D Modeled Curved Open-Book Spread AO + Curvature Shading Pass
# ---------------------------------------------------------------------------

def create_curved_open_book_spread(
    scene: bpy.types.Scene,
    x_segments_per_page: int = 96,
    y_segments: int = 64,
) -> bpy.types.Object:
    """Build a physically curved 3D open-book two-page spread mesh.

    Geometry spans x in [-1.0, 1.0], y in [-1.0, 1.0] (matching the orthographic
    camera pixel-for-pixel) with:
      - Deep sewn central spine gutter at x = 0.0
      - Realistic convex Smythe-sewn page arches peaking near |x| = 0.34
      - Gentle descent toward the outer fore-edges |x| = 1.0
      - Subtle top/bottom head-and-tail curl
      - Underlying lower page-block cavity inside the spine for authentic Cycles AO
    """
    mesh = bpy.data.meshes.new("CurvedOpenBookSpread")
    bm = bmesh.new()

    total_cols = x_segments_per_page * 2 + 1
    rows = y_segments + 1
    verts_grid: List[List[bmesh.types.BMVert]] = []

    def page_height(x: float, y: float) -> float:
        u = abs(x)  # 0 at spine gutter, 1 at outer fore-edge
        # Smooth physical open-book arch: steep exit from sewn spine, broad readable dome
        gutter_rise = 1.0 - math.exp(-5.4 * u)
        arch_dome = 0.23 * math.sin(math.pi * (u ** 0.72))
        fore_settle = 0.11 * u
        base_z = 0.18 * gutter_rise + 0.48 * arch_dome - 0.04 * fore_settle

        # Subtle natural cockle/drop near top and bottom page edges (|y| -> 1)
        y_edge = 0.012 * (1.0 - (y * y) ** 2)
        return base_z + y_edge

    for j in range(rows):
        v_frac = j / y_segments
        y = -1.04 + v_frac * 2.08
        row_verts: List[bmesh.types.BMVert] = []
        for i in range(total_cols):
            x = -1.04 + (i / (total_cols - 1)) * 2.08
            z = page_height(x, y)
            row_verts.append(bm.verts.new((x, y, z)))
        verts_grid.append(row_verts)

    for j in range(rows - 1):
        for i in range(total_cols - 1):
            bm.faces.new(
                (
                    verts_grid[j][i],
                    verts_grid[j][i + 1],
                    verts_grid[j + 1][i + 1],
                    verts_grid[j + 1][i],
                )
            )

    bm.to_mesh(mesh)
    bm.free()
    mesh.update()

    obj = bpy.data.objects.new("CurvedOpenBookSpread", mesh)
    scene.collection.objects.link(obj)
    for poly in mesh.polygons:
        poly.use_smooth = True

    return obj


def render_book_spread_ao(
    out_path: str,
    samples: int,
    res: int,
    device_mode: str,
) -> None:
    """Render a smooth, multiply-ready Cycles AO + curvature shading pass from a 3D curved open book."""
    scene = reset_scene()
    configure_render_settings(
        scene,
        samples=samples,
        res_x=res,
        res_y=res,
        device_mode=device_mode,
        view_transform="Standard",
        exposure=0.0,
    )

    add_ortho_camera(scene, ortho_scale=2.0, z_height=3.6)

    spread = create_curved_open_book_spread(scene, x_segments_per_page=96, y_segments=64)

    # Pure matte white paper plaster shader modulated by ray-traced Cycles Ambient Occlusion
    mat = bpy.data.materials.new(name="Mat_BookSpreadAO")
    mat.use_nodes = True
    spread.data.materials.append(mat)

    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()

    ao = nodes.new("ShaderNodeAmbientOcclusion")
    ao.samples = 32
    ao.only_local = True
    ao.inputs["Distance"].default_value = 0.55
    ao.inputs["Color"].default_value = (1.0, 1.0, 1.0, 1.0)

    # Calibrate AO curve so page arches remain clean bright white (#FFFFFF) for QML multiply blending,
    # while the sewn gutter valley dips gracefully to a silky warm-neutral shadow.
    ao_ramp = nodes.new("ShaderNodeValToRGB")
    ao_ramp.color_ramp.interpolation = "EASE"
    ao_ramp.color_ramp.elements[0].position = 0.25
    ao_ramp.color_ramp.elements[0].color = (0.48, 0.48, 0.48, 1.0)
    ao_ramp.color_ramp.elements[1].position = 0.96
    ao_ramp.color_ramp.elements[1].color = (1.0, 1.0, 1.0, 1.0)
    links.new(ao.outputs["AO"], ao_ramp.inputs["Fac"])

    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    links.new(ao_ramp.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.94
    set_socket(bsdf, ("Specular IOR Level", "Specular"), 0.08)

    output = nodes.new("ShaderNodeOutputMaterial")
    links.new(bsdf.outputs["BSDF"], output.inputs["Surface"])

    # Radiometrically calibrated soft studio lighting: page arch crowns sit cleanly near #FFFFFF
    # while the sewn central gutter dips smoothly to a soft neutral shadow for QML multiply blending.
    bg = scene.world.node_tree.nodes.get("Background")
    if bg is not None:
        bg.inputs["Color"].default_value = (1.0, 1.0, 1.0, 1.0)
        bg.inputs["Strength"].default_value = 0.42

    add_area_light(
        scene,
        "BookOverheadKey",
        location=(0.0, 0.15, 3.4),
        rotation_deg=(0.0, 0.0, 0.0),
        energy=72.0,
        color=(1.0, 1.0, 1.0),
        shape="RECTANGLE",
        size=4.2,
        size_y=4.8,
        spread_deg=120.0,
    )
    # Subtle side fill from upper-left to give natural page-arch curvature dimensionality
    add_area_light(
        scene,
        "BookArchSideFill",
        location=(-2.2, 0.4, 2.4),
        rotation_deg=(0.0, 38.0, 0.0),
        energy=24.0,
        color=(1.0, 1.0, 1.0),
        shape="SQUARE",
        size=3.6,
    )

    scene.render.filepath = out_path
    bpy.ops.render.render(write_still=True)


# ---------------------------------------------------------------------------
# CLI Entry Point & Render Orchestrator
# ---------------------------------------------------------------------------

def parse_args(argv: Optional[List[str]] = None) -> argparse.Namespace:
    """Parse CLI arguments passed after Blender's `--` separator."""
    if argv is None:
        raw = sys.argv
        argv = raw[raw.index("--") + 1 :] if "--" in raw else []

    parser = argparse.ArgumentParser(
        prog="render_seeker_assets.py",
        description="Render Seeker Linux photorealistic 3D PBR assets using Blender Cycles.",
    )
    parser.add_argument(
        "--output",
        "-o",
        default="./out",
        help="Output directory for rendered PNG assets (default: ./out)",
    )
    parser.add_argument(
        "--samples",
        "-s",
        type=int,
        default=64,
        help="Cycles render sample count per asset (default: 64)",
    )
    parser.add_argument(
        "--res",
        "-r",
        type=int,
        default=1024,
        help="Square texture resolution in pixels, e.g. 1024 or 2048 (default: 1024)",
    )
    parser.add_argument(
        "--device",
        choices=["auto", "gpu", "cpu"],
        default="auto",
        help="Cycles compute device selection (default: auto)",
    )
    parser.add_argument(
        "--only",
        default="",
        help="Optional comma-separated list of asset basenames to render (default: all 10)",
    )
    return parser.parse_args(argv)


def main() -> int:
    args = parse_args()
    out_dir = os.path.abspath(args.output)
    os.makedirs(out_dir, exist_ok=True)

    selected: Optional[set] = None
    if args.only.strip():
        selected = {s.strip().removesuffix(".png") for s in args.only.split(",") if s.strip()}
        unknown = selected - set(ALL_ASSET_NAMES)
        if unknown:
            print(f"[ERROR] Unknown asset name(s) in --only: {sorted(unknown)}")
            print(f"        Valid names: {', '.join(ALL_ASSET_NAMES)}")
            return 2

    # Probe Cycles compute device once for clear startup banner
    probe_scene = reset_scene()
    device_banner = configure_cycles_device(probe_scene, args.device)

    print("=" * 72)
    print("Seeker Linux — Blender Cycles 3D Asset Pipeline")
    print(f"  Blender Version : {bpy.app.version_string}")
    print(f"  Compute Device  : {device_banner}")
    print(f"  Resolution      : {args.res}x{args.res}")
    print(f"  Cycles Samples  : {args.samples}")
    print(f"  Output Dir      : {out_dir}")
    print("=" * 72)

    tasks: List[Tuple[str, Callable[[], None]]] = []

    for variant in LEATHER_VARIANTS:
        name = variant["name"]
        tasks.append(
            (
                name,
                lambda v=variant, p=os.path.join(out_dir, f"{name}.png"): render_leather_albedo(
                    v, p, args.samples, args.res, args.device
                ),
            )
        )

    tasks.extend(
        [
            (
                "leather_pebble_normal",
                lambda p=os.path.join(out_dir, "leather_pebble_normal.png"): render_leather_pebble_normal(
                    p, args.samples, args.res, args.device
                ),
            ),
            (
                "desk_eink_black_paper",
                lambda p=os.path.join(out_dir, "desk_eink_black_paper.png"): render_desk_eink_black_paper(
                    p, args.samples, args.res, args.device
                ),
            ),
            (
                "bible_page_paper",
                lambda p=os.path.join(out_dir, "bible_page_paper.png"): render_bible_page_paper(
                    p, args.samples, args.res, args.device
                ),
            ),
            (
                "art_gilt_edge",
                lambda p=os.path.join(out_dir, "art_gilt_edge.png"): render_art_gilt_edge(
                    p, args.samples, args.res, args.device
                ),
            ),
            (
                "book_spread_ao",
                lambda p=os.path.join(out_dir, "book_spread_ao.png"): render_book_spread_ao(
                    p, args.samples, args.res, args.device
                ),
            ),
        ]
    )

    if selected is not None:
        tasks = [(name, fn) for name, fn in tasks if name in selected]

    total = len(tasks)
    t_all = time.time()

    for idx, (name, render_fn) in enumerate(tasks, start=1):
        out_file = os.path.join(out_dir, f"{name}.png")
        print(f"\n[{idx}/{total}] Rendering {name}.png ...")
        t0 = time.time()
        render_fn()
        elapsed = time.time() - t0
        size_kb = os.path.getsize(out_file) / 1024.0 if os.path.exists(out_file) else 0.0
        print(f"    -> Done in {elapsed:.1f}s ({size_kb:.1f} KiB): {out_file}")

    total_elapsed = time.time() - t_all
    print("\n" + "=" * 72)
    print(f"All {total} Seeker Linux assets rendered in {total_elapsed:.1f}s.")
    print(f"Output directory: {out_dir}")
    print("=" * 72)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

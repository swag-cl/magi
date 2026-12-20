# SPDX-FileCopyrightText: 2026 Sofía Amaro
# SPDX-License-Identifier: GPL-2.0-or-later
"""Blender scene for the Magi wallpaper: a soft torus knot in misty lilac.

Run through Blender (tools/generate-wallpapers.py does this for every size):
    blender -b -P tools/wallpaper/scene.py -- --variant light --size 3840x2160 --output knot.png

The knot is rendered on a transparent background; the backdrop, glow and grain
are added afterwards by tools/generate-wallpapers.py.
"""

import argparse
import math
import sys

import bpy
from mathutils import Vector

# Lighting ramps from fully shaded to fully lit, and the color the knot fades to
# with distance, in sRGB (0–255).
VARIANTS = {
    "light": {
        "ramp": [(0.0, (84, 56, 176)), (0.35, (134, 104, 224)), (0.7, (190, 164, 248)), (1.0, (244, 236, 255))],
        "fog": (200, 190, 246),
    },
    "dark": {
        "ramp": [(0.0, (8, 4, 22)), (0.3, (40, 20, 104)), (0.6, (104, 62, 206)),
                 (0.85, (172, 132, 244)), (1.0, (228, 204, 255))],
        "fog": (34, 24, 104),
    },
}
TARGET = (0.6, 0, 0.2)


def srgb_to_linear(c):
    c = c / 255
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def linear(color):
    return (*[srgb_to_linear(c) for c in color], 1)


def ramp_material(variant):
    """Shade by how much light each point gets, mapped through a color ramp, and
    fade towards the fog color with distance from the camera."""
    mat = bpy.data.materials.new("knot")
    mat.use_nodes = True
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    nodes.clear()
    diffuse = nodes.new("ShaderNodeBsdfDiffuse")
    to_rgb = nodes.new("ShaderNodeShaderToRGB")
    brightness = nodes.new("ShaderNodeRGBToBW")
    # A little extra light on the rims, as on soft translucent material.
    weight = nodes.new("ShaderNodeLayerWeight")
    weight.inputs["Blend"].default_value = 0.3
    rim = nodes.new("ShaderNodeMath")
    rim.operation = "MULTIPLY_ADD"
    rim.inputs[1].default_value = 0.12
    ramp = nodes.new("ShaderNodeValToRGB")
    elements = ramp.color_ramp.elements
    while len(elements) > 1:
        elements.remove(elements[-1])
    for index, (position, color) in enumerate(variant["ramp"]):
        element = elements[0] if index == 0 else elements.new(position)
        element.position = position
        element.color = linear(color)
    ramp.color_ramp.interpolation = "B_SPLINE"
    camera = nodes.new("ShaderNodeCameraData")
    distance = nodes.new("ShaderNodeMapRange")
    distance.inputs["From Min"].default_value = 8
    distance.inputs["From Max"].default_value = 20
    distance.inputs["To Max"].default_value = 0.8
    fog = nodes.new("ShaderNodeMix")
    fog.data_type = "RGBA"
    fog.inputs["B"].default_value = linear(variant["fog"])
    emission = nodes.new("ShaderNodeEmission")
    output = nodes.new("ShaderNodeOutputMaterial")
    links.new(diffuse.outputs[0], to_rgb.inputs[0])
    links.new(to_rgb.outputs["Color"], brightness.inputs[0])
    links.new(weight.outputs["Fresnel"], rim.inputs[0])
    links.new(brightness.outputs[0], rim.inputs[2])
    links.new(rim.outputs[0], ramp.inputs[0])
    links.new(camera.outputs["View Distance"], distance.inputs["Value"])
    links.new(distance.outputs[0], fog.inputs["Factor"])
    links.new(ramp.outputs[0], fog.inputs["A"])
    links.new(fog.outputs["Result"], emission.inputs[0])
    links.new(emission.outputs[0], output.inputs[0])
    return mat


def torus_knot(material, p=2, q=3, points=800):
    curve = bpy.data.curves.new("knot", "CURVE")
    curve.dimensions = "3D"
    curve.bevel_depth = 0.55
    curve.bevel_resolution = 10
    spline = curve.splines.new("POLY")
    spline.points.add(points - 1)
    for i in range(points):
        t = 2 * math.pi * i / points
        r = 2.6 + 1.1 * math.cos(q * t)
        spline.points[i].co = (r * math.cos(p * t), r * math.sin(p * t), 1.3 * math.sin(q * t), 1)
    spline.use_cyclic_u = True
    knot = bpy.data.objects.new("knot", curve)
    bpy.context.scene.collection.objects.link(knot)
    knot.data.materials.append(material)
    knot.location = (1.6, 1.0, 0.0)
    knot.rotation_euler = (1.0, 0.3, 0.4)
    knot.scale = (1.25, 1.25, 1.25)
    return knot


def look_at(obj, target):
    obj.rotation_euler = (Vector(target) - obj.location).to_track_quat("-Z", "Y").to_euler()


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    parser = argparse.ArgumentParser()
    parser.add_argument("--variant", choices=VARIANTS, default="light")
    parser.add_argument("--size", default="1920x1080")
    parser.add_argument("--samples", type=int, default=128)
    parser.add_argument("--output", required=True)
    args = parser.parse_args(argv)
    width, height = (int(x) for x in args.size.split("x"))

    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.eevee.taa_render_samples = args.samples
    scene.eevee.shadow_ray_count = 4
    scene.eevee.shadow_step_count = 16
    scene.eevee.use_bokeh_jittered = True
    scene.render.resolution_x, scene.render.resolution_y = width, height
    scene.render.film_transparent = True
    scene.render.image_settings.color_mode = "RGBA"
    scene.view_settings.view_transform = "Standard"
    scene.world = bpy.data.worlds.new("world")
    scene.world.color = (0.02, 0.02, 0.03)

    torus_knot(ramp_material(VARIANTS[args.variant]))

    key = bpy.data.lights.new("key", "AREA")
    key.energy = 1500
    key.size = 7
    key.use_shadow_jitter = True
    key.shadow_maximum_resolution = 0.0002
    key_obj = bpy.data.objects.new("key", key)
    key_obj.location = (-5, -7, 8)
    look_at(key_obj, TARGET)
    scene.collection.objects.link(key_obj)

    # Wide screens keep the framing; taller ones show more above and below.
    camera = bpy.data.cameras.new("camera")
    camera.sensor_fit = "HORIZONTAL"
    camera.lens = 45
    camera.dof.use_dof = True
    camera.dof.aperture_fstop = 2.4
    camera_obj = bpy.data.objects.new("camera", camera)
    camera_obj.location = (0, -12, 1.0)
    look_at(camera_obj, TARGET)
    camera.dof.focus_distance = (Vector(TARGET) - camera_obj.location).length
    scene.collection.objects.link(camera_obj)
    scene.camera = camera_obj

    scene.render.filepath = args.output
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    main()

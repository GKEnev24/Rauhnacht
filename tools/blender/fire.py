"""Burning gas, simulated and filmed: 64 pictures of a torch flame and of a wood fire that run in a loop.

blender -b -P tools/blender/fire.py -- torch|pyre      then      python tools/make_fx.py
"""
import math
import sys
from pathlib import Path

import bpy
import numpy as np

ROOT = Path(__file__).resolve().parents[2]
WHAT = "pyre" if "pyre" in sys.argv else "torch"
TMP = ROOT / ".tools" / "tmp" / f"fire2_{WHAT}"
TMP.mkdir(parents=True, exist_ok=True)
LEAD, COUNT = 45, 80
RES = 150

bpy.ops.wm.read_homefile(use_empty=True)
s = bpy.context.scene
s.frame_start, s.frame_end = 1, LEAD + COUNT
s.render.fps = 30

bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, 1))
dom = bpy.context.object
dom.scale = (1, 1, 2)
bpy.ops.object.transform_apply(scale=True)
m = dom.modifiers.new("Fluid", "FLUID")
m.fluid_type = "DOMAIN"
d = m.domain_settings
d.domain_type = "GAS"
d.resolution_max = RES
d.use_adaptive_domain = False
d.cache_directory = str(TMP / "cache")
d.cache_type = "ALL"
d.cache_frame_start, d.cache_frame_end = 1, LEAD + COUNT
d.burning_rate = .95 if WHAT == "torch" else .72
d.flame_smoke = 0.1
d.flame_vorticity = .55
d.flame_max_temp = 2.6
d.flame_ignition = 1.4
d.vorticity = .22
d.time_scale = .62 if WHAT == "torch" else .75
d.beta = 1.1
d.use_dissolve_smoke = True
d.dissolve_speed = 8
for side in ("front", "back", "left", "right", "top", "bottom"):
    setattr(d, f"use_collision_border_{side}", False)

spots = [(0, 0, .10, .095)] if WHAT == "torch" else [(0, 0, .08, .13), (.15, .06, .06, .09), (-.14, .08, .06, .09), (.03, -.15, .06, .08), (-.08, -.10, .07, .07)]
tex = bpy.data.textures.new("n", "CLOUDS")
tex.noise_scale = .10
for i, (x, y, z, r) in enumerate(spots):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=12, radius=r, location=(x, y, z))
    o = bpy.context.object
    q = o.modifiers.new("Fluid", "FLUID")
    q.fluid_type = "FLOW"
    f = q.flow_settings
    f.flow_type, f.flow_behavior = "FIRE", "INFLOW"
    f.fuel_amount = 1.0 if WHAT == "torch" else .9
    f.use_texture = True
    f.noise_texture = tex
    f.texture_map_type = "AUTO"
    f.texture_size = .22
    f.texture_offset = 0
    f.keyframe_insert("texture_offset", frame=1)
    f.texture_offset = 5.0
    f.keyframe_insert("texture_offset", frame=LEAD + COUNT)
    o.hide_render = True
    # The source wanders a little, so the flame licks
    for k in range(1, LEAD + COUNT, 7):
        o.location = (x + .018 * math.sin(k * .37 + i * 2), y + .018 * math.cos(k * .29 + i), z)
        o.keyframe_insert("location", frame=k)

mat = bpy.data.materials.new("fire")
mat.use_nodes = True
t = mat.node_tree
t.nodes.clear()
out, vol, at = t.nodes.new("ShaderNodeOutputMaterial"), t.nodes.new("ShaderNodeEmission"), t.nodes.new("ShaderNodeAttribute")
at.attribute_name = "flame"
mul = t.nodes.new("ShaderNodeMath")
mul.operation = "MULTIPLY"
mul.inputs[1].default_value = 5.5
t.links.new(at.outputs["Fac"], mul.inputs[0])
t.links.new(mul.outputs[0], vol.inputs[1])
t.links.new(vol.outputs[0], out.inputs["Volume"])
dom.data.materials.append(mat)

bpy.context.view_layer.objects.active = dom
dom.select_set(True)
with bpy.context.temp_override(object=dom, active_object=dom):
    bpy.ops.fluid.bake_all()
print("FIRE baked", WHAT)

cam = bpy.data.cameras.new("c")
cam.type, cam.ortho_scale = "ORTHO", 2.0
c = bpy.data.objects.new("c", cam)
s.collection.objects.link(c)
c.location, c.rotation_euler = (0, -5, 1), (math.pi / 2, 0, 0)
s.camera = c
s.render.engine = "CYCLES"
p = bpy.context.preferences.addons["cycles"].preferences
p.compute_device_type = "OPTIX"
p.get_devices()
for q in p.devices:
    q.use = True
s.cycles.device = "GPU"
s.cycles.samples = 12
s.cycles.use_denoising = False
s.world = bpy.data.worlds.new("w")
s.world.use_nodes = True
s.world.node_tree.nodes["Background"].inputs[1].default_value = 0
s.render.resolution_x, s.render.resolution_y = 256, 512
s.view_settings.view_transform = "Raw"
s.render.image_settings.file_format = "PNG"
s.render.image_settings.color_mode = "BW"
s.render.image_settings.color_depth = "16"
s.frame_start = LEAD + 1
s.render.filepath = str(TMP / "f_")
bpy.ops.render.render(animation=True)
print("FIRE filmed", WHAT)

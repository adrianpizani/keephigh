"""Exporta el kayak y sus animaciones a game/assets/craft/craft.glb.

Con el archivo guardado, desde la raíz del repo:
    blender -b game/assets/craft/craft_v2.blend -P tools/export_craft.py
O dentro de Blender: abrir este archivo en el editor de texto y ejecutarlo.

Se exporta cada acción que tenga una pista NLA en Kayakista. El sufijo «-loop»
hace que Godot la importe en bucle, sin el sufijo en el nombre.
"""
import os

import bpy
from io_scene_gltf2.blender.exp import gltf2_blender_gather_animation_sampler_keyframes as keyframes

rig = bpy.data.objects["Kayakista"]
anim = rig.animation_data
target = os.path.join(os.path.dirname(bpy.data.filepath), "craft.glb")
actions = [s.action for t in anim.nla_tracks for s in t.strips if s.action]
if not actions:
    raise SystemExit("Kayakista no tiene pistas NLA: no hay animaciones para exportar.")

# Una acción que no mueve un control heredaría la pose de otra: avisar.
channels = {a.name: {(f.data_path, f.array_index) for f in a.fcurves} for a in actions}
every = set().union(*channels.values())
for name, own in channels.items():
    if every - own:
        print("AVISO:", name, "no tiene claves en", sorted(every - own))

view_layer = bpy.context.view_layer
previous = anim.action
frame = bpy.context.scene.frame_current
active, mode = view_layer.objects.active, bpy.context.mode
mutes = [t.mute for t in anim.nla_tracks]
# El exportador descarta el giro de un hueso que queda quieto en toda la acción, y en
# Godot ese hueso toma la pose de otra. Una pose sostenida necesita todos sus huesos.
is_constant = keyframes.fcurve_is_constant
keyframes.fcurve_is_constant = lambda keys: False
try:
    for track in anim.nla_tracks:
        track.mute = True  # Cada acción se muestrea sola, sin mezclarse.
    anim.action = None
    bpy.ops.export_scene.gltf(
        filepath=target,
        export_format="GLB",
        export_apply=True,
        export_animations=True,
        export_nla_strips=True,
        export_force_sampling=True,
        export_frame_range=False,
        export_cameras=False,
        export_lights=False,
    )
finally:
    keyframes.fcurve_is_constant = is_constant
    anim.action = previous
    for track, mute in zip(anim.nla_tracks, mutes):
        track.mute = mute
    bpy.context.scene.frame_set(frame)
    view_layer.objects.active = active
    if mode == "POSE" and bpy.context.mode != "POSE":
        bpy.ops.object.mode_set(mode="POSE")
print("Exportado:", target, "·", ", ".join(a.name for a in actions))

"""
prep_static.py — เตรียมโมเดล GLB แบบ "ของนิ่ง" (พร็อพล็อบบี้ เช่น ต้นคริสต์มาส/ซานต้า) ให้พร้อม Import 3D เข้า Roblox
  - ลบลูกบอล Icosphere ที่ติดมา · ถอดโครงกระดูก (ล็อกท่าปัจจุบันลงเนื้อ) · ต่อจุดซ้อน · ลดเหลือ <target> สามเหลี่ยม
  - ย่อเท็กซ์เจอร์เหลือ <tex> px · ฐานโมเดลวางที่ Z=0 กึ่งกลาง XY
รัน: blender -b --factory-startup --python blender/prep_static.py -- <in.glb> <out.glb> <target_tris> <tex>
"""
import sys

import bpy

args = sys.argv[sys.argv.index("--") + 1:]
SRC, OUT, TARGET, TEX = args[0], args[1], int(args[2]), int(args[3])

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
for o in list(bpy.context.scene.objects):
    if o.type == "MESH" and o.name.startswith("Icosphere"):
        bpy.data.objects.remove(o, do_unlink=True)

meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
for m in meshes:
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = m
    m.select_set(True)
    for mod in list(m.modifiers):
        bpy.ops.object.modifier_apply(modifier=mod.name)  # ล็อกท่ากระดูกลงเนื้อ
    mw = m.matrix_world.copy()
    m.parent = None
    m.matrix_world = mw
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    m.vertex_groups.clear()
for o in list(bpy.context.scene.objects):
    if o.type != "MESH":
        bpy.data.objects.remove(o, do_unlink=True)

# รวมเป็นเมชเดียว
bpy.ops.object.select_all(action="DESELECT")
for m in meshes:
    m.select_set(True)
bpy.context.view_layer.objects.active = meshes[0]
if len(meshes) > 1:
    bpy.ops.object.join()
mesh = bpy.context.view_layer.objects.active


def tri_count():
    me = mesh.data
    me.calc_loop_triangles()
    return len(me.loop_triangles)


bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.mesh.remove_doubles(threshold=0.00001 * max(mesh.dimensions), use_sharp_edge_from_normals=False)
bpy.ops.object.mode_set(mode="OBJECT")
tris = tri_count()
if tris > TARGET:
    mod = mesh.modifiers.new("Decimate", "DECIMATE")
    mod.use_collapse_triangulate = True
    mod.ratio = TARGET / tris
    bpy.ops.object.modifier_apply(modifier="Decimate")
print("TRIS", tris, "->", tri_count())
for img in bpy.data.images:
    if img.size[0] > TEX:
        img.scale(TEX, TEX)

# ฐานที่ Z=0 กึ่งกลาง XY
vs = [mesh.matrix_world @ v.co for v in mesh.data.vertices]
cx = (min(v.x for v in vs) + max(v.x for v in vs)) / 2
cy = (min(v.y for v in vs) + max(v.y for v in vs)) / 2
z0 = min(v.z for v in vs)
mesh.location.x -= cx
mesh.location.y -= cy
mesh.location.z -= z0
bpy.ops.object.transform_apply(location=True, rotation=False, scale=False)
d = mesh.dimensions
print("SIZE", round(d.x, 3), round(d.y, 3), round(d.z, 3))

bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", use_selection=False, export_animations=False, export_skins=False,
                          export_image_format="JPEG", export_jpeg_quality=88)
print("OUT", OUT)

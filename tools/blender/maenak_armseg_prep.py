"""แม่นาค: ท่อนแขนสำหรับต่อเป็นขด (ผู้ใช้ 2026-12-13: ขดเป็นท่อขาวเหมือนขอนไม้ อยากให้เนื้อ/ลายเดียวกับมือ)

  รัน:  D:\\blender-5.2.4\\blender.exe -b --factory-startup --python tools/blender/maenak_armseg_prep.py -- <skin_tile.png> <out_dir>
  - skin_tile.png = ผืนผิวแขนตัดจาก MaeNakHand_Color.png (x 352..870, y 706..780 ของรูป 1024) สะท้อน 2x2 ให้ต่อกันไร้รอย
    (ลองตัดท่อนจากเนื้อแขนของมือตรงๆ แล้ว: รอยต่อ UV ของ Hy3D เป็นปื้นเทาเข้มทั่วท่อน -> ใช้ผืนผิวพันท่อกระบอกแทน)
  - ท่อกระบอก 24 ด้าน ยาว 2 เส้นผ่านศูนย์กลาง 1 แกนยาวตาม X (ตรงกับท่อน Cylinder ใน client/MaeNakFX ที่ตั้ง Size เอง)
    UV: u = ตามความยาว 0..1 (ขอบซ้าย-ขวาของรูปเหมือนกัน: ต่อท่อนถัดไปไร้รอย) v = รอบท่อ 0..1 · ปิดหัวท้าย
  ออก: <out_dir>/upload/MaeNakArmSeg.glb (ฝังรูปสีแล้ว อัปโหลดผ่าน Open Cloud ได้เลย)
"""

import math
import os
import sys

import bmesh
import bpy

argv = sys.argv[sys.argv.index("--") + 1 :]
TEX, OUT = argv[0], argv[1]
UPLOAD = os.path.join(OUT, "upload")
os.makedirs(UPLOAD, exist_ok=True)

SIDES = 24

bpy.ops.wm.read_factory_settings(use_empty=True)
me = bpy.data.meshes.new("MaeNakArmSeg")
obj = bpy.data.objects.new("MaeNakArmSeg", me)
bpy.context.scene.collection.objects.link(obj)
bm = bmesh.new()
uv = bm.loops.layers.uv.new("UVMap")
# วงแหวน 2 วง (x = -0.5 / +0.5) + จุดซ้ำที่รอยต่อ v=1 ให้ UV ไม่วนกลับ
rings = []
for x in (-1.0, 1.0):  # ยาว 2 กว้าง 1: ดูจาก MeshPart.Size หลังนำเข้าได้ว่าแกนยาวอยู่แกนไหน
    ring = []
    for i in range(SIDES):
        a = 2 * math.pi * i / SIDES
        ring.append(bm.verts.new((x, 0.5 * math.cos(a), 0.5 * math.sin(a))))
    rings.append(ring)
for i in range(SIDES):
    j = (i + 1) % SIDES
    f = bm.faces.new((rings[0][i], rings[1][i], rings[1][j], rings[0][j]))
    v0, v1 = i / SIDES, (i + 1) / SIDES
    for loop, (u, v) in zip(f.loops, ((0, v0), (1, v0), (1, v1), (0, v1))):
        loop[uv].uv = (v, u)  # ลองแล้ว: (u, v) ลายผิววิ่งรอบท่อเป็นวงเหมือนลายไม้ -> สลับให้ลายวิ่งตามความยาวแขน
# ฝาปิด (UV จุดเดียวกลางรูป: ไม่ค่อยเห็น อยู่ในข้อต่อ)
for k, ring in enumerate(rings):
    f = bm.faces.new(ring if k == 1 else list(reversed(ring)))
    for loop in f.loops:
        loop[uv].uv = (0.02 if k == 0 else 0.98, 0.5)
bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
bm.to_mesh(me)
bm.free()
for p in me.polygons:
    p.use_smooth = len(p.vertices) == 4

img = bpy.data.images.load(TEX)
img.pack()
mat = bpy.data.materials.new("MaeNakArmSeg_Color")
mat.use_nodes = True
bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
bsdf.inputs["Roughness"].default_value = 0.9
t = mat.node_tree.nodes.new("ShaderNodeTexImage")
t.image = img
mat.node_tree.links.new(t.outputs[0], bsdf.inputs[0])
me.materials.append(mat)
bpy.context.view_layer.objects.active = obj
obj.select_set(True)
bpy.ops.export_scene.gltf(
    filepath=os.path.join(UPLOAD, "MaeNakArmSeg.glb"),
    export_format="GLB",
    use_selection=True,
    export_yup=True,
    export_image_format="JPEG",
    export_image_quality=90,
)
print(f"DONE|tris={sum(len(p.vertices) - 2 for p in me.polygons)}")

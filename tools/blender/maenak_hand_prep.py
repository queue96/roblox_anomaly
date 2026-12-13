"""แม่นาค: มือ/แขนท่อนล่างของแขนยาว (Hy3D 00018 = แขนทั้งท่อน ไหล่ -X ถึงมือ +X) -> ชิ้นมือที่ปลายขดในเกม

  รัน:  D:\\blender-5.2.4\\blender.exe -b --factory-startup --python tools/blender/maenak_hand_prep.py -- <arm_simplified.glb> <out_dir>
  (ลดโพลีก่อนด้วย gltfpack: C:\\tools\\bin\\gltfpack.exe -i <hy3d.glb> -o <arm_simplified.glb> -si 0.03 -noq)
  - กฎข้อ 0: ปลายนิ้ว/ซอกนิ้ว/รอยด่างสีแดง (ดูเหมือนเลือด) + รอยตัดไหล่สีเนื้อแดง -> เปลี่ยนเป็นสีผิวซีด
    ตัดทิ้งช่วงต้นแขน/ไหล่ (ไม่มีรอยตัดแขนในไฟล์ที่อัปโหลด) เหลือแขนท่อนล่าง + มือ
  - จุด origin = ปลายท่อนที่ตัด (ต่อกับปลายขด Part ในเกม) · มือชี้ -Y ของ Blender (= -Z/LookVector ใน Roblox)
  - รัศมีแขนตรงรอยตัด = CUT_RADIUS studs (ให้พอดีท่อน Part ที่ข้อมือ client/MaeNakFX)
  ออก: <out_dir>/upload/MaeNakHand.fbx + MaeNakHand_Color.png · <out_dir>/previews/hand_*.png
"""

import math
import os
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1 :]
SRC, OUT = argv[0], argv[1]
UPLOAD = os.path.join(OUT, "upload")
PREV = os.path.join(OUT, "previews")
os.makedirs(UPLOAD, exist_ok=True)
os.makedirs(PREV, exist_ok=True)

CUT_FRAC = 0.62  # ตัดที่ 62% ของความยาวจากไหล่ (เก็บแขนท่อนล่าง + มือ)
CUT_RADIUS = 0.24

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
for o in bpy.context.scene.objects:
    o.select_set(o in meshes)
bpy.context.view_layer.objects.active = meshes[0]
if len(meshes) > 1:
    bpy.ops.object.join()
obj = bpy.context.view_layer.objects.active
bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
for o in list(bpy.context.scene.objects):
    if o.type != "MESH":
        bpy.data.objects.remove(o)

xs = [v.co.x for v in obj.data.vertices]
x0, x1 = min(xs), max(xs)
cut = x0 + (x1 - x0) * CUT_FRAC
print(f"ARM_X|{x0:.3f}..{x1:.3f}|cut={cut:.3f}")

# ---------------------------------------------------------------- ตัดต้นแขนทิ้ง (เก็บฝั่งมือ +X)
bm = bmesh.new()
bm.from_mesh(obj.data)
geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
bmesh.ops.bisect_plane(bm, geom=geom, plane_co=(cut, 0, 0), plane_no=(1, 0, 0), clear_inner=True)
bm.to_mesh(obj.data)
bm.free()
# รัศมีตรงรอยตัด
ring = [v.co for v in obj.data.vertices if abs(v.co.x - cut) < 0.004]
cy = sum(p.y for p in ring) / max(1, len(ring))
cz = sum(p.z for p in ring) / max(1, len(ring))
r0 = sum(math.hypot(p.y - cy, p.z - cz) for p in ring) / max(1, len(ring))
print(f"CUT_RING|verts={len(ring)}|radius={r0:.4f}")

# origin = กลางรอยตัด · หมุนให้มือ (+X) ชี้ -Y · สเกลให้รัศมีรอยตัด = CUT_RADIUS
for v in obj.data.vertices:
    v.co -= Vector((cut, cy, cz))
s = CUT_RADIUS / max(r0, 1e-4)
obj.rotation_mode = "XYZ"  # glTF ตั้งเป็น QUATERNION: ไม่งั้น rotation_euler ไม่มีผล
obj.rotation_euler = (0, 0, math.radians(-90))
obj.scale = (s, s, s)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
ys = [v.co.y for v in obj.data.vertices]
print(f"HAND_LEN|{-min(ys):.3f} studs|scale={s:.3f}")

# ---------------------------------------------------------------- texture: แดง/ชมพูจัด -> ผิวซีด
img = None
for slot in obj.material_slots:
    if slot.material and slot.material.use_nodes:
        for n in slot.material.node_tree.nodes:
            if n.type == "TEX_IMAGE" and n.image:
                img = n.image
                break
if img:
    w, h = img.size
    px = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)
    r, g, b = px[..., 0], px[..., 1], px[..., 2]
    mx = np.max(px[..., :3], axis=-1)
    mn = np.min(px[..., :3], axis=-1)
    sat = (mx - mn) / (mx + 1e-6)
    hue_red = (r >= g) & (r >= b) & (((g - b) / (mx - mn + 1e-6)) < 0.55)  # แดง/ชมพู/แดงอมน้ำตาล
    bad = hue_red & (sat > 0.28) & (r / (g + 0.03) > 1.3)
    lum = r * 0.3 + g * 0.59 + b * 0.11
    skin = np.array([0.78, 0.74, 0.64], dtype=np.float32)  # ผิวซีดอมเทา (เข้ากับสีแขนเดิม)
    repl = skin[None, None, :] * np.clip(0.55 + lum[..., None] * 0.7, 0.4, 1.05)
    px[..., :3] = np.where(bad[..., None], repl, px[..., :3])
    print(f"TEXTURE_FIX|red_px={int(bad.sum())}|of={bad.size}")
    img.pixels[:] = px.ravel()
    img.scale(1024, 1024)
    img.filepath_raw = os.path.join(UPLOAD, "MaeNakHand_Color.png")
    img.file_format = "PNG"
    img.save()
    img.filepath = img.filepath_raw
    img.reload()

bpy.ops.object.shade_smooth()
obj.name = "MaeNakHand"
obj.data.name = "MaeNakHand"
tris = sum(len(p.vertices) - 2 for p in obj.data.polygons)

for o in bpy.context.scene.objects:
    o.select_set(o == obj)
bpy.ops.export_scene.fbx(
    filepath=os.path.join(UPLOAD, "MaeNakHand.fbx"),
    use_selection=True,
    apply_scale_options="FBX_SCALE_NONE",
    axis_forward="-Z",
    axis_up="Y",
    bake_space_transform=True,
    object_types={"MESH"},
    mesh_smooth_type="FACE",
    path_mode="STRIP",
    embed_textures=False,
    use_mesh_modifiers=True,
)
pts = [obj.matrix_world @ Vector(c) for c in obj.bound_box]
size = Vector((max(p.x for p in pts) - min(p.x for p in pts), max(p.y for p in pts) - min(p.y for p in pts), max(p.z for p in pts) - min(p.z for p in pts)))
print(f"DONE|tris={tris}|size={tuple(round(v, 3) for v in size)}")

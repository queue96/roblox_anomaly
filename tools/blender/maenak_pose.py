"""แม่นาค: จัดท่าโมเดล Hy3D จาก T-pose (กางแขน) เป็นท่าอุ้มแนบอก (แขนลงมาไขว้ด้านหน้า เหมือนอุ้มห่อผ้าที่มองไม่เห็น)

  รัน:  D:\\blender-5.2.4\\blender.exe -b --factory-startup --python tools/blender/maenak_pose.py -- <MaeNak.fbx> <MaeNak_Color.png> <out_dir>
  (ต่อจาก maenak_prep.py: อ่าน upload/MaeNak.fbx แล้วเขียนทับไฟล์เดิมเป็นท่าใหม่ + previews/pose_*.png)
  ไม่ใช้กระดูกจริง: คำนวณ skinning เองบนจุดยอด (แขนอยู่แนวแกน X ใน T-pose: น้ำหนักตามระยะ |x| ไม่ต้องพึ่ง heat weighting
  ที่ล้มบ่อยกับ mesh Hy3D) · ข้อต่อวัดจากการตัดแนว mesh (2026-12-13, สูง 5.9):
    แกนแขน z ~4.62 y ~0.05 · ไหล่ |x| ~0.72 · ศอก ~1.55 · ข้อมือ ~2.2 · ปลายนิ้ว 2.95
  ไม่มีห่อผ้า/ตุ๊กตาเด็ก (กฎข้อ 0: ห้ามมีภาพเด็ก) แขนไขว้อุ้มความว่างเปล่า
"""

import math
import os
import sys

import bpy
import numpy as np
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1 :]
FBX, TEX, OUT = argv[0], argv[1], argv[2]
PREV = os.path.join(OUT, "previews")
os.makedirs(PREV, exist_ok=True)

ARM_Z, ARM_Y = 4.62, 0.05
SHOULDER_X, ELBOW_X = 0.72, 1.55
UPPER_DOWN = 72  # องศา แขนท่อนบนลงจากแนวนอน
UPPER_FWD = 14  # องศา ศอกมาข้างหน้า
FORE_FWD = -88  # องศา หมุนแขนท่อนล่าง (ที่ห้อยลงตามท่อนบน) รอบแกน X ที่ศอก: ชี้ไปข้างหน้า (-Y) เกือบแนวนอน
FORE_IN = 42  # องศา หมุนเข้าหาแนวกลางตัว (ไขว้กันหน้าท้อง)

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=FBX)
obj = next(o for o in bpy.context.scene.objects if o.type == "MESH")
for o in list(bpy.context.scene.objects):
    if o != obj:
        bpy.data.objects.remove(o)
bpy.context.view_layer.objects.active = obj
obj.select_set(True)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
obj.name = "MaeNak"
obj.data.name = "MaeNak"

img = bpy.data.images.load(TEX)
mat = bpy.data.materials.new("MaeNak_Color")
mat.use_nodes = True
bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
tex.image = img
mat.node_tree.links.new(tex.outputs[0], bsdf.inputs[0])
obj.data.materials.clear()
obj.data.materials.append(mat)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def rot_about(axis, deg, pivot):
    """เมทริกซ์ 4x4 หมุนรอบแกน (x/y/z) ผ่านจุด pivot"""
    a = math.radians(deg)
    c, s = math.cos(a), math.sin(a)
    if axis == "x":
        r = np.array([[1, 0, 0], [0, c, -s], [0, s, c]])
    elif axis == "y":
        r = np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
    else:  # z
        r = np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])
    m = np.eye(4)
    m[:3, :3] = r
    p = np.array(pivot)
    m[:3, 3] = p - r @ p
    return m


me = obj.data
co = np.empty(len(me.vertices) * 3)
me.vertices.foreach_get("co", co)
co = co.reshape(-1, 3)
x, y, z = co[:, 0], co[:, 1], co[:, 2]
ax = np.abs(x)
# อยู่ในแนวแขน (ตัด drape ผ้าสไบ/ลำตัวที่ต่ำกว่าแขนออก)
band = smooth(4.18, 4.32, z) * (1 - smooth(5.02, 5.12, z))
w_arm = smooth(SHOULDER_X - 0.1, SHOULDER_X + 0.14, ax) * band
w_fore = smooth(ELBOW_X - 0.15, ELBOW_X + 0.15, ax)
out = co.copy()
hom = np.c_[co, np.ones(len(co))]
for side in (1, -1):
    ps = (side * SHOULDER_X, ARM_Y, ARM_Z)
    pe = (side * ELBOW_X, ARM_Y, ARM_Z)
    m_up = rot_about("z", -side * UPPER_FWD, ps) @ rot_about("y", side * UPPER_DOWN, ps)
    pe_w = tuple((m_up @ np.array([*pe, 1.0]))[:3])  # ศอกหลังหมุนท่อนบน (แขนท่อนล่างห้อยลงตาม)
    m_fo = rot_about("z", -side * FORE_IN, pe_w) @ rot_about("x", FORE_FWD, pe_w) @ m_up
    sel = (np.sign(x) == side) & (w_arm > 0)
    vu = (hom[sel] @ m_up.T)[:, :3]
    vf = (hom[sel] @ m_fo.T)[:, :3]
    wf = w_fore[sel][:, None]
    wa = w_arm[sel][:, None]
    out[sel] = (1 - wa) * co[sel] + wa * ((1 - wf) * vu + wf * vf)
    print(f"POSE|side={side:+d}|verts={int(sel.sum())}")
me.vertices.foreach_set("co", out.ravel())
me.update()
bpy.ops.object.shade_smooth()

# เท้ายังอยู่ z=0 กลางตัว x=y=0 (แขนไม่ยื่นเกินลำตัวมาก)
pts = [obj.matrix_world @ Vector(c) for c in obj.bound_box]
mn = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
mx = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
print(f"POSED_BBOX|min={tuple(round(v, 2) for v in mn)}|max={tuple(round(v, 2) for v in mx)}")

bpy.ops.export_scene.fbx(
    filepath=FBX,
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

# ---------------------------------------------------------------- previews
scn = bpy.context.scene
for eng in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE"):
    try:
        scn.render.engine = eng
        break
    except TypeError:
        continue
scn.render.resolution_x = scn.render.resolution_y = 768
world = bpy.data.worlds.new("W")
world.use_nodes = True
bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
bg.inputs[0].default_value = (0.42, 0.44, 0.48, 1)
bg.inputs[1].default_value = 1.2
scn.world = world
for rot, energy in (((math.radians(50), 0, math.radians(30)), 3.5), ((math.radians(60), 0, math.radians(200)), 1.5)):
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    sun.data.energy = energy
    sun.rotation_euler = rot
    scn.collection.objects.link(sun)
cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
scn.collection.objects.link(cam)
scn.camera = cam


def shot(name, loc, at, lens=50):
    cam.location = loc
    cam.rotation_euler = (Vector(at) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = lens
    scn.render.filepath = os.path.join(PREV, name)
    bpy.ops.render.render(write_still=True)


H = 5.9
shot("pose_front.png", (0, -H * 2.2, H * 0.55), (0, 0, H * 0.5))
shot("pose_side.png", (H * 2.2, -0.5, H * 0.55), (0, 0, H * 0.5))
shot("pose_34.png", (H * 1.5, -H * 1.6, H * 0.7), (0, 0, H * 0.6))
shot("pose_back.png", (0, H * 2.2, H * 0.55), (0, 0, H * 0.5))
print("DONE")

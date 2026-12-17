"""แม่นาค v2 (Hy3D_textured_00026, 2026-12-17): ล้างสี + จัดท่าอุ้ม ต่อจาก maenak_prep.py

  รัน:  D:\\blender-5.2.4\\blender.exe -b --factory-startup --python tools/blender/maenak_v2.py -- <out_dir>
        (<out_dir> = assets/models/MaeNak/v2 ที่ maenak_prep.py เขียน upload/MaeNak.fbx + previews/texture_full.png ไว้แล้ว)
  ลำดับ:  gltfpack -si 0.048 -> maenak_prep.py (ลดโพลี/สเกล/ส่งออก FBX ท่าเดิม) -> สคริปต์นี้

  สี (ผู้ใช้ 2026-12-17: "ถ้าจะแก้สีชุดทำให้เป็นสีม่วงแทน สีดำไม่เอา") แยกตามตำแหน่งบนตัวของแต่ละสามเหลี่ยมใน UV:
    ผ้า (สไบ/ผ้าถุง)  -> ย้อมทั้งชุดเป็นม่วง (สไบม่วงสด ผ้าถุงม่วงเข้ม คงลายผ้า) แทนการทำเป็นดำแบบ maenak_prep
    หัว              -> คราบแดงรอบปาก/แก้ม ล้างเป็นผิวซีด ในปากแดงจัดเป็นเกือบดำ (กฎข้อ 0: ห้ามดูเหมือนเลือด)
    แขน/มือ          -> คราบแดงเป็นสีผิวซีด
  ท่า: ตัวนี้ยืนแขนลงเฉียง (ไม่ใช่ T-pose แบบตัวแรก) -> หมุนแขนขึ้นเป็นแนวนอนก่อน (วัดแนวแขนจาก mesh)
       แล้วใช้มุมชุดเดียวกับ maenak_pose.py (แขนลงมาไขว้อุ้มด้านหน้า ไม่มีห่อผ้า/ตุ๊กตาเด็ก)
  เขียน: upload/MaeNak.fbx (ทับ) + upload/MaeNak_Color.png + upload/MaeNak.glb (ฝังรูป: Open Cloud อัปโหลด .glb) + previews/v2_*.png
"""

import math
import os
import sys

import bpy
import numpy as np
from mathutils import Vector

ARGS = sys.argv[sys.argv.index("--") + 1 :]
OUT = ARGS[0]
# สีชุด: --tint H,S,V (H องศา · S = ตัวคูณความสดของผ้าเดิม · V = ตัวคูณความสว่าง) · ค่าเริ่ม = สีที่ผู้ใช้เลือก
# --preview NAME = เรนเดอร์ previews/tint_NAME_*.png อย่างเดียว ไม่เขียนทับไฟล์ใน upload/ (ไว้เทียบหลายสี)
TINT = (22.0, 0.42, 0.42)  # น้ำตาลหม่นเข้ม (ผู้ใช้เลือก 2026-12-17 จาก 8 แบบ · ม่วงสดรอบแรก (282,0.82,0.9) "ดูลกไปเลย")
PREVIEW_ONLY = None
for i, a in enumerate(ARGS):
    if a == "--tint":
        TINT = tuple(float(v) for v in ARGS[i + 1].split(","))
    elif a == "--preview":
        PREVIEW_ONLY = ARGS[i + 1]
UPLOAD = os.path.join(OUT, "upload")
PREV = os.path.join(OUT, "previews")
SRC_FBX = os.path.join(OUT, "work", "MaeNak_apose.fbx")  # สำเนาท่าเดิมจาก maenak_prep (รันซ้ำได้ ไม่จัดท่าซ้อน)
FBX = os.path.join(UPLOAD, "MaeNak.fbx")
SRC_TEX = os.path.join(PREV, "texture_full.png")

TEX_WORK = 2048  # ทำงานที่ 2048 แล้วย่อเหลือ 1024 ตอนเซฟ
TEX_OUT = 1024
HEAD_Z = 4.98  # เหนือนี้ (และ |x| < 0.5) = หัว/คอ

# มุมท่าอุ้ม (ชุดเดียวกับ maenak_pose.py)
UPPER_DOWN = 72
UPPER_FWD = 14
FORE_FWD = -88
FORE_IN = 42
UPPER_LEN = 0.74  # ไหล่ -> ศอก (วัดจาก mesh 2026-12-17)
WRIST_LEN = 1.36  # ไหล่ -> ข้อมือ

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=SRC_FBX)
obj = next(o for o in bpy.context.scene.objects if o.type == "MESH")
for o in list(bpy.context.scene.objects):
    if o != obj:
        bpy.data.objects.remove(o)
bpy.context.view_layer.objects.active = obj
obj.select_set(True)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
obj.name = "MaeNak"
obj.data.name = "MaeNak"
me = obj.data

co = np.empty(len(me.vertices) * 3)
me.vertices.foreach_get("co", co)
co = co.reshape(-1, 3)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def rot_about(axis, deg, pivot):
    a = math.radians(deg)
    c, s = math.cos(a), math.sin(a)
    if axis == "x":
        r = np.array([[1, 0, 0], [0, c, -s], [0, s, c]])
    elif axis == "y":
        r = np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
    else:
        r = np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])
    m = np.eye(4)
    m[:3, :3] = r
    p = np.array(pivot, dtype=float)
    m[:3, 3] = p - r @ p
    return m


def apply(m, pts):
    return (np.c_[pts, np.ones(len(pts))] @ m.T)[:, :3]


# ---------------------------------------------------------------- แนวแขนแต่ละข้าง (PCA ช่วงต้นแขน-แขนท่อนล่างที่พ้นลำตัว)
ARMS = {}
for side in (1, -1):
    sx = side * co[:, 0]
    sel = (sx > 0.95) & (sx < 1.35) & (co[:, 2] > 3.3) & (co[:, 2] < 4.4)
    pts = co[sel]
    c = pts.mean(axis=0)
    _, _, vt = np.linalg.svd(pts - c)
    d = vt[0]
    if d[0] * side < 0:
        d = -d
    # จุดไหล่ = จุดบนแนวแขนที่ |x| = 0.72
    t = (side * 0.72 - c[0]) / d[0]
    S = c + d * t
    down = math.degrees(math.atan2(-d[2], abs(d[0])))
    # หมุนแขนไปเป็นแนวนอนตรงด้านข้าง (ท่า T) แบบ 3 มิติ: แขนตัวนี้ลงเฉียงและยื่นไปข้างหน้าด้วย (d.y ~ -0.2)
    #   (รอบแรกหมุนแค่รอบแกน y: ปลายแขนเยื้องหน้า หลุดแถบเลือกจุด แขนขยับครึ่งเดียวยืดเป็นริ้ว)
    e = np.array([side, 0.0, 0.0])
    v = np.cross(d, e)
    sn, cs = np.linalg.norm(v), float(d @ e)
    K = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    R3 = np.eye(3) + K + K @ K * ((1 - cs) / (sn * sn))
    R_a = np.eye(4)
    R_a[:3, :3] = R3
    R_a[:3, 3] = S - R3 @ S
    ARMS[side] = (S, R_a)
    print(f"ARM|side={side:+d}|shoulder={tuple(round(v, 3) for v in S)}|down={down:.1f}|dir={tuple(round(v, 3) for v in d)}")


def arm_weights(pts, side):
    """น้ำหนักแขน (0..1) + น้ำหนักแขนท่อนล่าง จากพิกัดท่า T"""
    S, R_a = ARMS[side]
    tp = apply(R_a, pts)
    ax = side * (tp[:, 0] - S[0])  # ระยะตามแนวแขนจากไหล่
    dz = np.abs(tp[:, 2] - S[2])
    dy = np.abs(tp[:, 1] - S[1])
    hand = smooth(WRIST_LEN - 0.12, WRIST_LEN + 0.05, ax)
    lim_z = 0.27 + 0.3 * hand
    lim_y = 0.34 + 0.5 * hand
    w = smooth(-0.1, 0.14, ax) * (1 - smooth(lim_z - 0.06, lim_z + 0.04, dz)) * (1 - smooth(lim_y - 0.06, lim_y + 0.04, dy))
    w = w * (np.sign(pts[:, 0]) == side)
    wf = smooth(UPPER_LEN - 0.15, UPPER_LEN + 0.15, ax)
    return w, wf, tp


# ---------------------------------------------------------------- สี: ภาพพื้นที่ (ผ้า 0 / หัว 1 / ผิวแขน 2) บน UV
src = bpy.data.images.load(SRC_TEX)
src.scale(TEX_WORK, TEX_WORK)
W = TEX_WORK
px = np.array(src.pixels[:], dtype=np.float32).reshape(W, W, 4)

region = np.full((W, W), -1, dtype=np.int8)
uv = me.uv_layers.active.data
me.calc_loop_triangles()
tri_loops = np.empty(len(me.loop_triangles) * 3, dtype=np.int64)
me.loop_triangles.foreach_get("loops", tri_loops)
tri_loops = tri_loops.reshape(-1, 3)
tri_verts = np.empty(len(me.loop_triangles) * 3, dtype=np.int64)
me.loop_triangles.foreach_get("vertices", tri_verts)
tri_verts = tri_verts.reshape(-1, 3)
uvs = np.empty(len(uv) * 2)
uv.foreach_get("uv", uvs)
uvs = uvs.reshape(-1, 2)
cent = co[tri_verts].mean(axis=1)
treg = np.zeros(len(cent), dtype=np.int8)
treg[(cent[:, 2] > HEAD_Z) & (np.abs(cent[:, 0]) < 0.5)] = 1
for side in (1, -1):
    w, _, _ = arm_weights(cent, side)
    treg[(w > 0.3) & (treg == 0)] = 2
print(f"REGIONS|cloth={int((treg == 0).sum())}|head={int((treg == 1).sum())}|arm={int((treg == 2).sum())}")

for i in range(len(tri_loops)):
    p = uvs[tri_loops[i]] * W
    x0, y0 = np.floor(p.min(axis=0)).astype(int)
    x1, y1 = np.ceil(p.max(axis=0)).astype(int)
    x0, y0 = max(x0, 0), max(y0, 0)
    x1, y1 = min(x1, W - 1), min(y1, W - 1)
    if x1 < x0 or y1 < y0:
        continue
    gx, gy = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
    a, b, c = p
    den = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
    if abs(den) < 1e-12:
        continue
    l1 = ((b[1] - c[1]) * (gx - c[0]) + (c[0] - b[0]) * (gy - c[1])) / den
    l2 = ((c[1] - a[1]) * (gx - c[0]) + (a[0] - c[0]) * (gy - c[1])) / den
    inside = (l1 >= -0.02) & (l2 >= -0.02) & (1 - l1 - l2 >= -0.02)
    sub = region[y0 : y1 + 1, x0 : x1 + 1]
    sub[inside] = treg[i]
# เติมขอบ (gutter) รอบเกาะ UV 6 px ด้วยพื้นที่ข้างเคียง ที่เหลือนับเป็นผ้า
for _ in range(6):
    empty = region < 0
    if not empty.any():
        break
    for sh in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        nb = np.roll(region, sh, axis=(0, 1))
        fill = empty & (nb >= 0)
        region[fill] = nb[fill]
        empty = region < 0
region[region < 0] = 0

rgb = px[..., :3]
r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
mx = rgb.max(axis=-1)
mn = rgb.min(axis=-1)
lum = r * 0.3 + g * 0.59 + b * 0.11
ratio = r / (g + 0.02)
hue = np.where(mx == r, ((g - b) / (mx - mn + 1e-9)) % 6, 3.0) * 60  # สนใจเฉพาะโทนแดง-น้ำตาล (mx == r)
warm = (mx == r) & ((hue < 50) | (hue > 320))
sat = np.where(mx > 0, (mx - mn) / (mx + 1e-9), 0)

# ผ้า: ย้อมทั้งชุดเป็นม่วง (สไบแดง -> ม่วงสด · ผ้าถุงน้ำตาล/คราบสนิม -> ม่วงเข้ม คงลายผ้า)
#   รอบแรกเปลี่ยนเฉพาะแดงจัด: ผ้าถุงด่างม่วงสลับน้ำตาล + คราบส้มยังเหลือ · ผิวที่โผล่ (หลัง/เอว) R/G ~1.2-1.35 ไม่โดน
w_cloth = smooth(1.35, 1.75, ratio) * warm * smooth(0.12, 0.28, sat) * (region == 0)
# สีผ้าใหม่ = HSV(TINT.H, ความสดเดิม x TINT.S, ความสว่างเดิม x TINT.V) คงลายผ้า/เงาเดิม
s_new = np.clip(sat * TINT[1], 0, 0.85)
v_new = np.clip(mx * TINT[2], 0, 1)
h6 = (TINT[0] % 360) / 60.0
k = lambda n: (n + h6) % 6
chan = lambda n: v_new - v_new * s_new * np.clip(np.minimum(k(n), 4 - k(n)), 0, 1)
purple = np.stack([chan(5), chan(3), chan(1)], axis=-1)  # ชื่อตัวแปรเดิม: สีผ้าที่ย้อมแล้ว (ไม่ได้ม่วงเสมอ)
out = rgb * (1 - w_cloth[..., None]) + purple * w_cloth[..., None]

pale = np.clip(lum * 1.05, 0, 1)[..., None] * np.array([1.0, 0.95, 0.9], dtype=np.float32)
dark = np.clip(lum * 0.35, 0, 1)[..., None] * np.array([1.0, 0.85, 0.75], dtype=np.float32)
# หัว: คราบแดง -> ผิวซีด · แดงจัดมาก (ในปาก) -> เกือบดำ (รอบแรก 2.4-3.0 ด่างดำลามรอบปาก)
w_head = smooth(1.35, 1.8, ratio) * warm * (region == 1)  # ผิวหน้าซีด R/G ~1.1 · คราบน้ำตาลรอบตา/ปาก ~1.5 (รอบสองเริ่ม 1.55 ยังเหลือคราบ)
w_dark = smooth(2.9, 3.5, ratio) * warm * (region == 1)
out = out * (1 - w_head[..., None]) + pale * w_head[..., None]
out = out * (1 - w_dark[..., None]) + dark * w_dark[..., None]
# แขน/มือ: ผ้าแดงจัดที่ติดมาในแถบแขน (สไบคลุมไหล่ / ชายผ้าข้างสะโพกตรงมือในท่าเดิม) -> ม่วง · คราบแดงบนผิว -> ผิวซีด
#   (รอบแรกล้างทั้งหมดเป็นผิว: สไบบนไหล่กลายเป็นเทา)
w_armcloth = smooth(2.5, 3.1, ratio) * warm * smooth(0.45, 0.6, sat) * (region == 2)
w_skin = smooth(1.55, 2.1, ratio) * warm * (region == 2) * (1 - w_armcloth)
out = out * (1 - w_armcloth[..., None]) + purple * w_armcloth[..., None]
out = out * (1 - w_skin[..., None]) + pale * w_skin[..., None]
print(f"TEXTURE_FIX|cloth={float((w_cloth > 0.5).mean()):.3f}|head={float((w_head > 0.5).mean()):.4f}|armcloth={float((w_armcloth > 0.5).mean()):.4f}|skin={float((w_skin > 0.5).mean()):.4f}")

px[..., :3] = out
tex = bpy.data.images.new("MaeNak_Color", W, W)
tex.pixels[:] = px.ravel()
tex.scale(TEX_OUT, TEX_OUT)
tex.filepath_raw = os.path.join(UPLOAD if not PREVIEW_ONLY else PREV, "MaeNak_Color.png" if not PREVIEW_ONLY else f"tint_{PREVIEW_ONLY}_color.png")
tex.file_format = "PNG"
tex.save()
# ภาพพื้นที่ไว้ตรวจ
regimg = bpy.data.images.new("Regions", W, W)
cols = np.array([[0.5, 0.2, 0.6, 1], [0.9, 0.8, 0.3, 1], [0.3, 0.8, 0.9, 1]], dtype=np.float32)
regimg.pixels[:] = cols[region].ravel()
regimg.scale(512, 512)
regimg.filepath_raw = os.path.join(PREV, "v2_regions.png")
regimg.file_format = "PNG"
regimg.save()

mat = bpy.data.materials.new("MaeNak_Color")
mat.use_nodes = True
bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
tn = mat.node_tree.nodes.new("ShaderNodeTexImage")
tn.image = tex
mat.node_tree.links.new(tn.outputs[0], bsdf.inputs[0])
if "Roughness" in bsdf.inputs:
    bsdf.inputs["Roughness"].default_value = 0.85
me.materials.clear()
me.materials.append(mat)

# ---------------------------------------------------------------- ท่าอุ้ม
outp = co.copy()
for side in (1, -1):
    S, R_a = ARMS[side]
    w, wf, tp = arm_weights(co, side)
    sel = w > 0
    pe = S + np.array([side * UPPER_LEN, 0, 0])
    m_up = rot_about("z", -side * UPPER_FWD, S) @ rot_about("y", side * UPPER_DOWN, S)
    pe_w = apply(m_up, pe[None])[0]
    m_fo = rot_about("z", -side * FORE_IN, pe_w) @ rot_about("x", FORE_FWD, pe_w) @ m_up
    vu = apply(m_up, tp[sel])
    vf = apply(m_fo, tp[sel])
    ws = w[sel][:, None]
    wfs = wf[sel][:, None]
    outp[sel] = (1 - ws) * co[sel] + ws * ((1 - wfs) * vu + wfs * vf)
    print(f"POSE|side={side:+d}|verts={int(sel.sum())}")
me.vertices.foreach_set("co", outp.ravel())
me.update()
bpy.ops.object.shade_smooth()

pts = [obj.matrix_world @ Vector(c) for c in obj.bound_box]
bmn = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
bmx = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
print(f"POSED_BBOX|min={tuple(round(v, 2) for v in bmn)}|max={tuple(round(v, 2) for v in bmx)}")

# ---------------------------------------------------------------- export
if not PREVIEW_ONLY:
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
    bpy.ops.export_scene.gltf(filepath=os.path.join(UPLOAD, "MaeNak.glb"), export_format="GLB", use_selection=True)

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
if PREVIEW_ONLY:
    shot(f"tint_{PREVIEW_ONLY}_front.png", (0, -H * 2.2, H * 0.55), (0, 0, H * 0.5))
    shot(f"tint_{PREVIEW_ONLY}_34.png", (H * 1.5, -H * 1.6, H * 0.7), (0, 0, H * 0.6))
else:
    shot("v2_front.png", (0, -H * 2.2, H * 0.55), (0, 0, H * 0.5))
    shot("v2_side.png", (H * 2.2, -0.5, H * 0.55), (0, 0, H * 0.5))
    shot("v2_34.png", (H * 1.5, -H * 1.6, H * 0.7), (0, 0, H * 0.6))
    shot("v2_back.png", (0, H * 2.2, H * 0.55), (0, 0, H * 0.5))
    shot("v2_face.png", (0, -H * 0.7, H * 0.88), (0, 0, H * 0.86), lens=60)
tris = sum(len(p.vertices) - 2 for p in me.polygons)
print(f"DONE|tris={tris}")

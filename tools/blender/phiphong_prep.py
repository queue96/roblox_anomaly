"""ผีโพง (PhiPhong): เตรียมโมเดล Hy3D ที่ลดโพลีด้วย gltfpack แล้ว (PhiPhong_low.glb)
  1) จัดสเกลให้สูง HEIGHT_STUDS (5.2 studs ยืนตรง -> พอหมอบคลาน 4 ขาจะสูง ~3.0-3.4 studs) เท้าติด z=0 หน้าหัน -Y
  2) ทำความสะอาด texture (กฎข้อ 0: ลบสีแดง/อมแดงบริเวณปาก แก้ม คอ มือ ให้เป็นโทนผิวซีดหม่น/โคลนคล้ำ ปลอดภัย 100%)
     ย่อเหลือ 1024x1024 -> upload/PhiPhong_Color.png + PhiPhong_clean.blend
  3) วัดหน้าตัดข้อต่อจริง (เท้า เข่า สะโพก เอว อก ไหล่ ศอก ข้อมือ คอ หัว จมูก) พิมพ์ออก stdout เพื่อวางกระดูกให้แม่น

  รัน:
    C:\\tools\\blender\\blender.exe -b --factory-startup --python tools/blender/phiphong_prep.py
"""

import math
import os

import bpy
import numpy as np
from mathutils import Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "assets", "models", "PhiPhong")
SRC = os.path.join(OUT, "PhiPhong_low.glb")
PREV = os.path.join(OUT, "previews")
UPLOAD = os.path.join(OUT, "upload")
os.makedirs(PREV, exist_ok=True)
os.makedirs(UPLOAD, exist_ok=True)

HEIGHT_STUDS = 5.2

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
for o in bpy.context.scene.objects:
    o.select_set(False)
for o in meshes:
    o.select_set(True)
bpy.context.view_layer.objects.active = meshes[0]
if len(meshes) > 1:
    bpy.ops.object.join()
obj = bpy.context.view_layer.objects.active
bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
for o in list(bpy.context.scene.objects):
    if o.type != "MESH":
        bpy.data.objects.remove(o)


def bbox(o):
    pts = [o.matrix_world @ Vector(c) for c in o.bound_box]
    mn = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    mx = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    return mn, mx


mn, mx = bbox(obj)
h = mx.z - mn.z
s = HEIGHT_STUDS / h
obj.scale = (s, s, s)
bpy.ops.object.transform_apply(scale=True)
mn, mx = bbox(obj)
obj.location -= Vector(((mn.x + mx.x) / 2, (mn.y + mx.y) / 2, mn.z))
bpy.ops.object.transform_apply(location=True)

bpy.ops.object.shade_smooth()
obj.name = "PhiPhong"
obj.data.name = "PhiPhong"

# ---------------------------------------------------------------- texture cleanup (Rule 0: zero blood/red smudges)
img = None
for slot in obj.material_slots:
    if slot.material and slot.material.use_nodes:
        for n in slot.material.node_tree.nodes:
            if n.type == "TEX_IMAGE" and n.image:
                img = n.image
                break


def rgb_to_hsv(a):
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    mx_c = np.max(a[..., :3], axis=-1)
    mn_c = np.min(a[..., :3], axis=-1)
    d = mx_c - mn_c + 1e-9
    hue = np.where(mx_c == r, ((g - b) / d) % 6, np.where(mx_c == g, (b - r) / d + 2, (r - g) / d + 4)) * 60
    sat = np.where(mx_c > 0, (mx_c - mn_c) / (mx_c + 1e-9), 0)
    return hue, sat, mx_c


tex_out = os.path.join(UPLOAD, "PhiPhong_Color.png")
if img:
    w, hgt = img.size
    print(f"TEXTURE_SRC|{img.name}|{w}x{hgt}")
    px = np.array(img.pixels[:], dtype=np.float32).reshape(hgt, w, 4)
    H_, S_, V_ = rgb_to_hsv(px)
    # ตรวจจับสีแดง/น้ำตาลอมแดงเข้ม (คราบรอบปาก แก้ม คอ ปลายนิ้ว) -> เปลี่ยนเป็นโทนซีดหม่น/โคลนเข้ม
    ratio = px[..., 0] / (px[..., 1] + 0.025)
    strong_red = (ratio > 1.75) & (px[..., 0] > 0.09) & ((H_ < 26) | (H_ > 325))
    mild_red = (ratio > 1.45) & (S_ > 0.32) & (px[..., 0] > 0.12) & ((H_ < 24) | (H_ > 335))
    lum = (px[..., 0] * 0.3 + px[..., 1] * 0.59 + px[..., 2] * 0.11)[..., None]
    # สีผิวซีดเปื้อนโคลน / เงาคล้ำอมเทา-น้ำตาล (ไม่มีโทนแดง)
    mud_dark = np.clip(lum * 0.52, 0, 1) * np.array([0.82, 0.80, 0.72], dtype=np.float32)
    pale_mud = np.clip(lum * 0.92, 0, 1) * np.array([0.92, 0.90, 0.80], dtype=np.float32)
    px[..., :3] = np.where(mild_red[..., None], px[..., :3] * 0.35 + pale_mud * 0.65, px[..., :3])
    px[..., :3] = np.where(strong_red[..., None], mud_dark, px[..., :3])
    print(f"TEXTURE_FIX|strong_red={int(strong_red.sum())}|mild_red={int(mild_red.sum())}")
    img.pixels[:] = px.ravel()
    img.scale(1024, 1024)
    img.filepath_raw = tex_out
    img.file_format = "PNG"
    img.save()
    # reload clean image and assign single clean Principled material
    clean_img = bpy.data.images.load(tex_out)
    mat = bpy.data.materials.new("PhiPhong_Color")
    mat.use_nodes = True
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Roughness"].default_value = 0.85
    tex_node = mat.node_tree.nodes.new("ShaderNodeTexImage")
    tex_node.image = clean_img
    mat.node_tree.links.new(tex_node.outputs["Color"], bsdf.inputs["Base Color"])
    obj.data.materials.clear()
    obj.data.materials.append(mat)

# Save clean .blend for phiphong_rig.py
blend_path = os.path.join(OUT, "PhiPhong_clean.blend")
bpy.ops.wm.save_as_mainfile(filepath=blend_path)

# ---------------------------------------------------------------- measure mesh cross-sections for accurate rigging
V = np.array([tuple(v.co) for v in obj.data.vertices], dtype=np.float32)
X, Y, Z = V[:, 0], V[:, 1], V[:, 2]
tris = sum(len(p.vertices) - 2 for p in obj.data.polygons)
mn, mx = bbox(obj)
print(f"CLEAN_STATS|verts={len(V)}|tris={tris}|min={tuple(round(v, 3) for v in mn)}|max={tuple(round(v, 3) for v in mx)}")

# 1) Measure legs L (+X) and R (-X) at various heights from Z=0.05 to Z=2.7
print("--- LEGS (Z -> mean X, Y for +X and -X) ---")
for z in np.linspace(0.08, 2.6, 15):
    sL = V[(np.abs(Z - z) < 0.06) & (X > 0.02) & (X < 0.9)]
    sR = V[(np.abs(Z - z) < 0.06) & (X < -0.02) & (X > -0.9)]
    mid_gap = V[(np.abs(Z - z) < 0.06) & (np.abs(X) < 0.06)]
    lx = f"{sL[:,0].mean():.3f},{sL[:,1].mean():.3f}" if len(sL) else "none"
    rx = f"{sR[:,0].mean():.3f},{sR[:,1].mean():.3f}" if len(sR) else "none"
    print(f"  Z={z:.2f}: L=({lx}) R=({rx}) midVerts={len(mid_gap)}")

# 2) Measure torso & head (|X| < 0.55) from Z=2.2 to Z=5.15
print("--- TORSO/HEAD (|X|<0.55, Z -> mean Y, minY, maxY, widthX) ---")
for z in np.linspace(2.2, 5.15, 16):
    s = V[(np.abs(Z - z) < 0.06) & (np.abs(X) < 0.55)]
    if len(s):
        print(f"  Z={z:.2f}: yMean={s[:,1].mean():.3f} yRange=[{s[:,1].min():.3f}..{s[:,1].max():.3f}] xRange=[{s[:,0].min():.3f}..{s[:,0].max():.3f}] n={len(s)}")

# 3) Measure arms (+X side, X from 0.55 to maxX)
print("--- ARM L (+X, X -> mean Y, mean Z, zRange) ---")
for x in np.linspace(0.55, float(X.max()) - 0.05, 10):
    s = V[(np.abs(X - x) < 0.07) & (Z > 1.8) & (Z < 4.5)]
    if len(s):
        print(f"  X={x:.2f}: yMean={s[:,1].mean():.3f} zMean={s[:,2].mean():.3f} zRange=[{s[:,2].min():.3f}..{s[:,2].max():.3f}] n={len(s)}")

print("--- ARM R (-X, X -> mean Y, mean Z, zRange) ---")
for x in np.linspace(-0.55, float(X.min()) + 0.05, 10):
    s = V[(np.abs(X - x) < 0.07) & (Z > 1.8) & (Z < 4.5)]
    if len(s):
        print(f"  X={x:.2f}: yMean={s[:,1].mean():.3f} zMean={s[:,2].mean():.3f} zRange=[{s[:,2].min():.3f}..{s[:,2].max():.3f}] n={len(s)}")

# 4) Find nose tip (frontmost vertex on face Z in 4.45..4.85, |X| < 0.12)
face = V[(Z > 4.45) & (Z < 4.85) & (np.abs(X) < 0.12)]
if len(face):
    nose = face[np.argmin(face[:, 1])]
    print(f"NOSE_TIP|x={nose[0]:.3f}|y={nose[1]:.3f}|z={nose[2]:.3f}")

# ---------------------------------------------------------------- render cleaned previews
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

cam = bpy.data.objects.new("PrevCam", bpy.data.cameras.new("PrevCam"))
scn.collection.objects.link(cam)
scn.camera = cam


def render(name, cam_loc, look_at, lens=50):
    cam.location = cam_loc
    cam.rotation_euler = (Vector(look_at) - Vector(cam_loc)).to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = lens
    scn.render.filepath = os.path.join(PREV, name)
    bpy.ops.render.render(write_still=True)


H = HEIGHT_STUDS
mid = (0, 0, H * 0.5)
D = H * 2.35
render("clean_front.png", (0, -D, H * 0.52), mid)
render("clean_side.png", (D, 0, H * 0.52), mid)
render("clean_back.png", (0, D, H * 0.52), mid)
render("clean_face.png", (0, -H * 0.65, H * 0.87), (0, 0, H * 0.86), lens=60)
print("PREP_DONE")

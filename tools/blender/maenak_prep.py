"""แม่นาค (ผีใหญ่ 2026-12-13): เตรียมโมเดล Hy3D (ComfyUI) ให้พร้อม Import ใน Roblox Studio

  รัน:  D:\\blender-5.2.4\\blender.exe -b --factory-startup --python tools/blender/maenak_prep.py -- <in.glb> <out_dir> [--render-only]
  - ตรวจภาพ: previews/textured_{front,side,back,face}.png + texture.png (ดูว่ามีเลือด/บาดแผลไหม ก่อนอัปโหลด: CLAUDE.md ข้อ 0)
  - ทำโมเดล: ลดโพลีเหลือ ~TARGET_TRIS, สูง HEIGHT_STUDS, เท้าอยู่ที่จุด origin, หน้าหัน -Y ของ Blender (= -Z ใน Roblox หลัง export)
             ย่อ texture เหลือ 1024 -> upload/MaeNak.fbx + upload/MaeNak_Color.png
"""

import math
import os
import sys

import bpy
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1 :]
SRC, OUT = argv[0], argv[1]
RENDER_ONLY = "--render-only" in argv
PREV = os.path.join(OUT, "previews")
UPLOAD = os.path.join(OUT, "upload")
os.makedirs(PREV, exist_ok=True)
os.makedirs(UPLOAD, exist_ok=True)

TARGET_TRIS = 12000
HEIGHT_STUDS = 5.9  # เท่าร่างชั่วคราว ghost_mae_nak (5.96) ผู้เล่น ~5
# Roblox FBX import: 1 Blender unit (m) = 1 stud เมื่อ export scale 1 + Apply Unit (ใช้แบบเดียวกับสคริปต์อื่นใน tools/blender)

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
# ล้าง parent/empty ที่ glTF ใส่มา แล้ว apply transform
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
print(f"SRC_BBOX|min={tuple(round(v, 3) for v in mn)}|max={tuple(round(v, 3) for v in mx)}")
# สเกลให้สูง HEIGHT_STUDS, เท้าที่ z=0, กลางตัวที่ x=y=0
h = mx.z - mn.z
s = HEIGHT_STUDS / h
obj.scale = (s, s, s)
bpy.ops.object.transform_apply(scale=True)
mn, mx = bbox(obj)
obj.location -= Vector(((mn.x + mx.x) / 2, (mn.y + mx.y) / 2, mn.z))
bpy.ops.object.transform_apply(location=True)

# ---------------------------------------------------------------- texture
img = None
for slot in obj.material_slots:
    if slot.material and slot.material.use_nodes:
        for n in slot.material.node_tree.nodes:
            if n.type == "TEX_IMAGE" and n.image:
                img = n.image
                break
if img:
    print(f"TEXTURE|{img.name}|{img.size[0]}x{img.size[1]}")
    img.filepath_raw = os.path.join(PREV, "texture_full.png")
    img.file_format = "PNG"
    img.save()


# ---------------------------------------------------------------- renders (มีสี)
def render(name, cam_loc, look_at, lens=50):
    scn = bpy.context.scene
    cam = bpy.data.objects.get("PrevCam")
    if not cam:
        cam = bpy.data.objects.new("PrevCam", bpy.data.cameras.new("PrevCam"))
        scn.collection.objects.link(cam)
    cam.location = cam_loc
    d = Vector(look_at) - Vector(cam_loc)
    cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = lens
    scn.camera = cam
    scn.render.filepath = os.path.join(PREV, name)
    bpy.ops.render.render(write_still=True)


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

H = HEIGHT_STUDS
mid = (0, 0, H * 0.5)
D = H * 2.4
# หน้า glTF -> Blender: หน้าโมเดล Hy3D มักหัน +Y หรือ -Y ไม่แน่ เรนเดอร์ 4 ด้านแล้วดูเอง
render("textured_negY.png", (0, -D, H * 0.55), mid)
render("textured_posY.png", (0, D, H * 0.55), mid)
render("textured_posX.png", (D, 0, H * 0.55), mid)
render("textured_negX.png", (-D, 0, H * 0.55), mid)
head = (0, 0, H * 0.86)
render("face_negY.png", (0, -H * 0.7, H * 0.88), head, lens=60)
render("face_posY.png", (0, H * 0.7, H * 0.88), head, lens=60)

tris = sum(len(p.vertices) - 2 for p in obj.data.polygons)
mn, mx = bbox(obj)
print(f"PREP_STATS|tris={tris}|size={tuple(round(v, 2) for v in (mx - mn))}")
if RENDER_ONLY:
    sys.exit(0)

# ---------------------------------------------------------------- ทำความสะอาด texture (CLAUDE.md ข้อ 0: ห้ามมีสีเลือด)
#   สีแดงสด (ในปาก รอบปาก รอยด่างที่หน้า คราบบนผ้า) -> น้ำตาลเข้มอมดำ · รอยม่วงที่แขนด้านหลัง (artifact ของ Hy3D) -> สีผิว
import numpy as np


def rgb_to_hsv(a):
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    mx = np.max(a[..., :3], axis=-1)
    mn = np.min(a[..., :3], axis=-1)
    d = mx - mn + 1e-9
    h = np.where(mx == r, ((g - b) / d) % 6, np.where(mx == g, (b - r) / d + 2, (r - g) / d + 4)) * 60
    s = np.where(mx > 0, (mx - mn) / (mx + 1e-9), 0)
    return h, s, mx


if img:
    w, hgt = img.size
    px = np.array(img.pixels[:], dtype=np.float32).reshape(hgt, w, 4)
    H_, S_, V_ = rgb_to_hsv(px)
    # แดงจัดจริงๆ (เลือด/ในปาก) ไม่ใช่ผิวน้ำตาลแดง: R มากกว่า G หลายเท่า (ผิว ~1.5 เท่า / ปากแดง ~4 เท่า)
    ratio = px[..., 0] / (px[..., 1] + 0.02)
    red = (ratio > 2.2) & (px[..., 0] > 0.12) & ((H_ < 30) | (H_ > 320))
    purple = (H_ > 250) & (H_ < 320) & (S_ > 0.25)
    skin = np.array([0.20, 0.13, 0.08], dtype=np.float32)  # น้ำตาลผิวไหม้แดด
    lum = (px[..., 0] * 0.3 + px[..., 1] * 0.59 + px[..., 2] * 0.11)[..., None]
    dark = np.clip(lum * 0.35, 0, 1) * np.array([1.0, 0.85, 0.75], dtype=np.float32)  # ปาก/รอยแดง -> เกือบดำอมน้ำตาล
    px[..., :3] = np.where(red[..., None], dark, px[..., :3])
    px[..., :3] = np.where(purple[..., None], skin * (0.6 + lum), px[..., :3])
    print(f"TEXTURE_FIX|red_px={int(red.sum())}|purple_px={int(purple.sum())}")
    img.pixels[:] = px.ravel()
    img.scale(1024, 1024)
    img.filepath_raw = os.path.join(UPLOAD, "MaeNak_Color.png")
    img.file_format = "PNG"
    img.save()
    img.filepath = img.filepath_raw

# ---------------------------------------------------------------- ลดโพลี
tris0 = sum(len(p.vertices) - 2 for p in obj.data.polygons)
#   ลดโพลีจริงด้วย gltfpack ก่อนเข้า Blender (รักษาตะเข็บ UV · Decimate ของ Blender ทำ UV ข้ามตะเข็บ = รูขาวทั้งตัว)
#   C:	oolsin\gltfpack.exe -i <hy3d.glb> -o <simplified.glb> -si 0.048 -noq
if tris0 > TARGET_TRIS * 1.3:
    print(f"WARN|tris {tris0} > budget: run gltfpack -si first")
bpy.ops.object.shade_smooth()
obj.name = "MaeNak"
obj.data.name = "MaeNak"
tris = sum(len(p.vertices) - 2 for p in obj.data.polygons)

# ---------------------------------------------------------------- ตำแหน่งตา (ยิงเส้นจากกล้องหน้าผ่านจุดตาในภาพ face_negY ลงบนผิว)
#   พิกัดในภาพ 768x768 ที่ดูจาก face_negY.png: ตาซ้ายจอ ~(330, 285) ขวาจอ ~(450, 285)
cam = bpy.data.objects["PrevCam"]
cam.location = (0, -H * 0.7, H * 0.88)
cam.rotation_euler = (Vector((0, 0, H * 0.86)) - cam.location).to_track_quat("-Z", "Y").to_euler()
cam.data.lens = 60
bpy.context.view_layer.update()
deps = bpy.context.evaluated_depsgraph_get()


def ray_px(x, y):
    sw = cam.data.sensor_width
    dx = (x / 768 - 0.5) * sw / cam.data.lens
    dy = (0.5 - y / 768) * sw / cam.data.lens
    d = cam.matrix_world.to_3x3() @ Vector((dx, dy, -1)).normalized()
    hit, loc, *_ = bpy.context.scene.ray_cast(deps, cam.matrix_world.translation, d)
    return loc if hit else None


eyes = [ray_px(330, 285), ray_px(450, 285)]
for i, e in enumerate(eyes):
    if e:
        # กรอบอ้างอิงของ Luau: right = +X Blender, up = +Z, forward (ทิศที่หน้าหัน) = -Y
        print(f"EYE{i}|right={e.x:.3f}|up={e.z:.3f}|fwd={-e.y:.3f}")

# ---------------------------------------------------------------- export
for o in bpy.context.scene.objects:
    o.select_set(o == obj)
bpy.ops.export_scene.fbx(
    filepath=os.path.join(UPLOAD, "MaeNak.fbx"),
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
render("clean_front.png", (0, -D, H * 0.55), mid)
render("clean_face.png", (0, -H * 0.7, H * 0.88), head, lens=60)
render("clean_back.png", (0, D, H * 0.55), mid)
mn, mx = bbox(obj)
print(f"DONE|tris={tris}|size={tuple(round(v, 2) for v in (mx - mn))}")

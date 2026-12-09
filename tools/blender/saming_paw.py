# tools/blender/saming_paw.py
# ตัดขาหน้าซ้ายของเสือสมิงจาก assets/models/Saming/upload/Saming.fbx
# ปั้นกรงเล็บเสือจริง (สั้น-หนา-งุ้ม + เท็กซ์เจอร์เขากระดูกหม่นหยาบ PBR) ให้กลืนกับโทนโมเดลต้นฉบับ 100%
#
# พิกัดปลายทางใน Roblox (glTF +Y up, +Z = ปลายนิ้ว/เล็บยื่นไปข้างหน้า, -Z = ท่อนแขน, 0 = กลางอุ้งเท้า)

import math
import os
import bpy
import bmesh
import numpy as np
from mathutils import Vector, Matrix, Euler

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "assets", "models", "Saming"))
UP = os.path.join(ROOT, "upload")
PREV = os.path.join(ROOT, "previews")
os.makedirs(UP, exist_ok=True)
os.makedirs(PREV, exist_ok=True)

FBX_IN = os.path.join(UP, "Saming.fbx")
GLB_OUT = os.path.join(UP, "SamingPaw.glb")

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.fbx(filepath=FBX_IN)

mesh_obj = next(o for o in bpy.data.objects if o.type == "MESH")
arm_obj = next(o for o in bpy.data.objects if o.type == "ARMATURE")

# 1) จัดท่าขาหน้าซ้ายให้เหยียดยื่นและงุ้มอุ้งเท้าเตรียมตะปบ
bpy.context.view_layer.objects.active = arm_obj
bpy.ops.object.mode_set(mode="POSE")
pb_lower = arm_obj.pose.bones["FrontLower.L"]
pb_paw = arm_obj.pose.bones["FrontPaw.L"]
pb_lower.rotation_mode = "XYZ"
pb_paw.rotation_mode = "XYZ"
pb_lower.rotation_euler = Euler((math.radians(-10), 0, 0), "XYZ")
pb_paw.rotation_euler = Euler((math.radians(-30), 0, 0), "XYZ")
bpy.context.view_layer.update()
bpy.ops.object.mode_set(mode="OBJECT")

# 2) Bake ท่าลง mesh และถอด Armature
bpy.context.view_layer.objects.active = mesh_obj
mesh_obj.select_set(True)
for mod in list(mesh_obj.modifiers):
    if mod.type == "ARMATURE":
        bpy.ops.object.modifier_apply(modifier=mod.name)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

arm_mw = arm_obj.matrix_world
paw_head = arm_mw @ arm_obj.pose.bones["FrontPaw.L"].head
paw_tail = arm_mw @ arm_obj.pose.bones["FrontPaw.L"].tail
upper_head = arm_mw @ arm_obj.pose.bones["FrontUpper.L"].head

# 3) คัดเฉพาะขาหน้าซ้าย
leg_vgs = {
    mesh_obj.vertex_groups[n].index
    for n in ("FrontUpper.L", "FrontLower.L", "FrontPaw.L")
    if n in mesh_obj.vertex_groups
}
me = mesh_obj.data
keep_verts = {
    v.index for v in me.vertices if sum(g.weight for g in v.groups if g.group in leg_vgs) >= 0.45
}

bm = bmesh.new()
bm.from_mesh(me)
bm.verts.ensure_lookup_table()
bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.index not in keep_verts], context="VERTS")

# เก็บเฉพาะชิ้นหลักที่ติดกัน
bm.verts.ensure_lookup_table()
visited = set()
components = []
for v in bm.verts:
    if v in visited:
        continue
    stack, comp = [v], []
    visited.add(v)
    while stack:
        cur = stack.pop()
        comp.append(cur)
        for e in cur.link_edges:
            o = e.other_vert(cur)
            if o not in visited:
                visited.add(o)
                stack.append(o)
    components.append(comp)
components.sort(key=len, reverse=True)
if len(components) > 1:
    bmesh.ops.delete(bm, geom=[v for c in components[1:] for v in c], context="VERTS")

bm.normal_update()
bm.to_mesh(me)
bm.free()

bpy.data.objects.remove(arm_obj, do_unlink=True)
mesh_obj.vertex_groups.clear()

# 4) จัดแกน: แขนชี้ไปทาง -Y (ใน glTF/Roblox = +Z ยื่นไปข้างหน้า), หลังมือ +Z (Roblox +Y)
arm_vec = (paw_head - upper_head).normalized()
orig_back = Vector((0, -1, 0))
orig_right = arm_vec.cross(orig_back).normalized()
orig_up = orig_right.cross(arm_vec).normalized()
src_m = Matrix((
    (-orig_right.x, -arm_vec.x, orig_up.x),
    (-orig_right.y, -arm_vec.y, orig_up.y),
    (-orig_right.z, -arm_vec.z, orig_up.z),
))
rot_m = src_m.inverted().to_4x4()
paw_center = paw_head.lerp(paw_tail, 0.45)
for v in me.vertices:
    v.co = rot_m @ (v.co - paw_center)

# สเกลให้ขนาดตรงกับเกม (อุ้งเท้ากว้าง ~1.32)
co = np.array([tuple(v.co) for v in me.vertices], dtype=np.float32)
paw_slice = co[co[:, 1] < 0.35]
paw_width = float(paw_slice[:, 0].max() - paw_slice[:, 0].min()) if len(paw_slice) else 0.5
scale_f = 1.32 / max(paw_width, 0.1)
for v in me.vertices:
    v.co *= scale_f

co = np.array([tuple(v.co) for v in me.vertices], dtype=np.float32)
y_min = float(co[:, 1].min())
paw_pts = co[co[:, 1] < y_min + 1.1]
cx = float((paw_pts[:, 0].min() + paw_pts[:, 0].max()) / 2)
cz = float((paw_pts[:, 2].min() + paw_pts[:, 2].max()) / 2)
shift = Vector((-cx, -(y_min + 0.92), -cz))
for v in me.vertices:
    v.co += shift

# 5) ตัดโคนแขนให้เรียบมนสะอาด (ไม่เหลือแผ่นหน้าอกยื่น)
bm_cut = bmesh.new()
bm_cut.from_mesh(me)
bm_cut.verts.ensure_lookup_table()
bmesh.ops.bisect_plane(
    bm_cut,
    geom=list(bm_cut.verts) + list(bm_cut.edges) + list(bm_cut.faces),
    plane_co=Vector((0.0, 2.35, 0.0)),
    plane_no=Vector((0.0, 1.0, 0.0)),
    clear_outer=True,
    clear_inner=False,
)
bm_cut.verts.ensure_lookup_table()
boundary = [e for e in bm_cut.edges if len(e.link_faces) == 1]
if boundary:
    res = bmesh.ops.contextual_create(bm_cut, geom=boundary)
    cap_faces = [f for f in res.get("faces", []) if isinstance(f, bmesh.types.BMFace)]
    if cap_faces:
        res_poke = bmesh.ops.poke(bm_cut, faces=cap_faces)
        for v in res_poke.get("verts", []):
            v.co.y += 0.22
bm_cut.normal_update()
bm_cut.to_mesh(me)
bm_cut.free()

co = np.array([tuple(v.co) for v in me.vertices], dtype=np.float32)

# 6) Material ขนเสือ PBR เดียวกับ Saming ต้นฉบับ 100%
mat_fur = bpy.data.materials.new("SamingFur")
mat_fur.use_nodes = True
nt = mat_fur.node_tree
nt.nodes.clear()
out_n = nt.nodes.new("ShaderNodeOutputMaterial")
bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
bsdf.inputs["Metallic"].default_value = 0.0
nt.links.new(bsdf.outputs["BSDF"], out_n.inputs["Surface"])

def add_tex(fname, colorspace="sRGB"):
    path = os.path.join(UP, fname)
    if not os.path.exists(path):
        return None
    img = bpy.data.images.load(path)
    img.colorspace_settings.name = colorspace
    img.pack()
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = img
    return tex

t_col = add_tex("Saming_Color.png", "sRGB")
if t_col:
    nt.links.new(t_col.outputs["Color"], bsdf.inputs["Base Color"])
t_rough = add_tex("Saming_Roughness.png", "Non-Color")
if t_rough:
    nt.links.new(t_rough.outputs["Color"], bsdf.inputs["Roughness"])
t_norm = add_tex("Saming_Normal.png", "Non-Color")
if t_norm:
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(t_norm.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])

mesh_obj.data.materials.clear()
mesh_obj.data.materials.append(mat_fur)
mesh_obj.name = "PawArm"

# 7) สร้างเท็กซ์เจอร์กรงเล็บเขากระดูกหม่นหยาบ (256x256 PNG) ฝังลง GLB ให้กลืนกับโทนดาร์กสยองของ Saming
#    U = รอบเส้นรอบวง (ลายเส้นเคราตินตามยาว), V = โคน (0: น้ำตาลดำเปื้อนดิน) -> กลาง (สีเขากระดูกหม่น) -> ปลาย (1: เข้มสึก)
W_IMG, H_IMG = 256, 256
rng = np.random.default_rng(42)
u_grid = np.linspace(0, 1, W_IMG)[None, :]
v_grid = np.linspace(0, 1, H_IMG)[:, None]
# ลายเส้นตามยาวของเล็บ (keratin ridges) + ความหม่นเปื้อนโคลน/ดิน
striations = 0.5 + 0.5 * np.sin(u_grid * 2 * math.pi * 14 + rng.normal(0, 0.3, (1, W_IMG)))
fine_noise = rng.normal(0, 0.04, (H_IMG, W_IMG))
# ไล่สีจากโคนดำน้ำตาล -> กลางสีเขาสกปรกหม่น -> ปลายเข้มคม (ไม่มีสีแดง/เลือด)
root_c = np.array([0.045, 0.036, 0.028])
mid_c  = np.array([0.195, 0.162, 0.122])
tip_c  = np.array([0.095, 0.080, 0.062])
t1 = np.clip(v_grid / 0.55, 0, 1)
t2 = np.clip((v_grid - 0.55) / 0.45, 0, 1)
col_v = root_c * (1 - t1[..., None]) + mid_c * t1[..., None]
col_v = col_v * (1 - t2[..., None]) + tip_c * t2[..., None]
mod = 0.86 + 0.22 * striations[..., None] + fine_noise[..., None]
rgba = np.ones((H_IMG, W_IMG, 4), dtype=np.float32)
rgba[:, :, :3] = np.clip(col_v * mod, 0.02, 0.45)

claw_img = bpy.data.images.new("SamingClaw_Color", width=W_IMG, height=H_IMG, alpha=False)
claw_img.pixels.foreach_set(rgba.ravel())
claw_img.pack()

rough_arr = np.clip(0.72 - 0.22 * v_grid + 0.08 * (1 - striations) + fine_noise, 0.35, 0.92)
r_rgba = np.ones((H_IMG, W_IMG, 4), dtype=np.float32)
r_rgba[:, :, 0] = rough_arr
r_rgba[:, :, 1] = rough_arr
r_rgba[:, :, 2] = rough_arr
claw_rough = bpy.data.images.new("SamingClaw_Roughness", width=W_IMG, height=H_IMG, alpha=False)
claw_rough.colorspace_settings.name = "Non-Color"
claw_rough.pixels.foreach_set(r_rgba.ravel())
claw_rough.pack()

mat_claw = bpy.data.materials.new("SamingClaw")
mat_claw.use_nodes = True
cnt = mat_claw.node_tree
cnt.nodes.clear()
cout = cnt.nodes.new("ShaderNodeOutputMaterial")
cbsdf = cnt.nodes.new("ShaderNodeBsdfPrincipled")
cbsdf.inputs["Metallic"].default_value = 0.0
cnt.links.new(cbsdf.outputs["BSDF"], cout.inputs["Surface"])
tc = cnt.nodes.new("ShaderNodeTexImage")
tc.image = claw_img
cnt.links.new(tc.outputs["Color"], cbsdf.inputs["Base Color"])
tr = cnt.nodes.new("ShaderNodeTexImage")
tr.image = claw_rough
cnt.links.new(tr.outputs["Color"], cbsdf.inputs["Roughness"])

# 8) ปั้นกรงเล็บเสือเบงกอลสมส่วน (สั้น หนา งุ้มคม ออกมาจากซอกนิ้วจริง ไม่ยาวเกินจริง) + UV ครบ
bm_claws = bmesh.new()
uv_layer = bm_claws.loops.layers.uv.new("UVMap")

def build_claw(bm_c, base_pos: Vector, yaw_deg: float, length: float, thick: float, curl_deg: float):
    rings = 8
    sides = 8
    rot_yaw = Matrix.Rotation(math.radians(yaw_deg), 3, "Z")
    ring_verts = []
    for r in range(rings):
        v_uv = r / (rings - 1)
        ang = math.radians(curl_deg) * (v_uv ** 1.25)
        y_off = -length * (v_uv * math.cos(ang * 0.55))
        z_off = -length * (0.56 * (v_uv ** 1.7))
        rad_x = thick * (1.0 - 0.88 * (v_uv ** 1.15))
        rad_z = thick * 1.55 * (1.0 - 0.90 * (v_uv ** 1.15))
        center = Vector((0.0, y_off, z_off))
        pitch = math.radians(curl_deg * 0.95) * v_uv
        rot_p = Matrix.Rotation(pitch, 3, "X")
        ring = []
        for s in range(sides):
            a = s / sides * 2.0 * math.pi
            lx = math.cos(a) * rad_x
            lz = math.sin(a) * rad_z
            if math.sin(a) < 0:
                lx *= 0.62
            local_pt = center + (rot_p @ Vector((lx, 0.0, lz)))
            ring.append(bm_c.verts.new(base_pos + (rot_yaw @ local_pt)))
        ring_verts.append(ring)

    for r in range(rings - 1):
        v0 = r / (rings - 1)
        v1 = (r + 1) / (rings - 1)
        for s in range(sides):
            s2 = (s + 1) % sides
            u0 = s / sides
            u1 = (s + 1) / sides
            f = bm_c.faces.new((ring_verts[r][s], ring_verts[r][s2], ring_verts[r + 1][s2], ring_verts[r + 1][s]))
            uvs = ((u0, v0), (u1, v0), (u1, v1), (u0, v1))
            for loop, uv in zip(f.loops, uvs):
                loop[uv_layer].uv = uv

    tip_pt = base_pos + (rot_yaw @ Vector((0.0, -length * 1.03 * math.cos(math.radians(curl_deg) * 0.55), -length * 0.64)))
    tip_v = bm_c.verts.new(tip_pt)
    for s in range(sides):
        s2 = (s + 1) % sides
        f = bm_c.faces.new((ring_verts[-1][s], ring_verts[-1][s2], tip_v))
        for loop in f.loops:
            loop[uv_layer].uv = (s / sides, 1.0)
    f_cap = bm_c.faces.new(list(reversed(ring_verts[0])))
    for loop in f_cap.loops:
        loop[uv_layer].uv = (0.5, 0.0)

# กรงเล็บเสือสมส่วน (สั้นลงและงุ้มลงมากขึ้นให้เหมือนเล็บเสือเบงกอลจริงที่กำลังกางตะปบ)
claw_specs = [
    (-0.43, -14.0, 0.31, 0.064, 70.0),
    (-0.15,  -4.0, 0.37, 0.072, 74.0),
    ( 0.15,   5.0, 0.37, 0.072, 74.0),
    ( 0.44,  15.0, 0.30, 0.062, 70.0),
]
for tx, yaw, clen, cthick, curl in claw_specs:
    band = co[(np.abs(co[:, 0] - tx) < 0.16) & (co[:, 1] < -0.2)]
    if len(band):
        fp = band[np.argmin(band[:, 1])]
        base = Vector((tx, float(fp[1]) + 0.10, float(fp[2]) - 0.05))
    else:
        base = Vector((tx, -0.80, -0.08))
    build_claw(bm_claws, base, yaw, clen, cthick, curl)

bm_claws.normal_update()
claw_mesh = bpy.data.meshes.new("PawClaws")
bm_claws.to_mesh(claw_mesh)
bm_claws.free()
claw_mesh.materials.append(mat_claw)
claw_obj = bpy.data.objects.new("PawClaws", claw_mesh)
bpy.context.collection.objects.link(claw_obj)

for o in (mesh_obj, claw_obj):
    for poly in o.data.polygons:
        poly.use_smooth = True

bpy.ops.object.select_all(action="DESELECT")
mesh_obj.select_set(True)
claw_obj.select_set(True)
bpy.context.view_layer.objects.active = mesh_obj

tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in (mesh_obj, claw_obj))
print(f"[saming_paw] FINAL MESHES: tris={tris} armDims={tuple(round(v,2) for v in mesh_obj.dimensions)}")

bpy.ops.export_scene.gltf(
    filepath=GLB_OUT,
    export_format="GLB",
    use_selection=True,
    export_yup=True,
    export_materials="EXPORT",
    export_normals=True,
    export_texcoords=True,
)
print("[saming_paw] exported:", GLB_OUT)

# เรนเดอร์พรีวิว 3/4 ชัดๆ ด้วย EEVEE
scene = bpy.context.scene
scene.render.engine = "BLENDER_EEVEE_NEXT"
scene.world = bpy.data.worlds.new("PrevWorld")
scene.world.use_nodes = True
bg = scene.world.node_tree.nodes.get("Background")
if bg:
    bg.inputs["Color"].default_value = (0.12, 0.14, 0.17, 1.0)
    bg.inputs["Strength"].default_value = 0.85
light_data = bpy.data.lights.new("KeyLight", type="SUN")
light_data.energy = 3.0
light_obj = bpy.data.objects.new("KeyLight", light_data)
light_obj.rotation_euler = Euler((math.radians(48), math.radians(18), math.radians(-35)), "XYZ")
scene.collection.objects.link(light_obj)
fill_data = bpy.data.lights.new("FillLight", type="AREA")
fill_data.energy = 110.0
fill_data.size = 4.0
fill_obj = bpy.data.objects.new("FillLight", fill_data)
fill_obj.location = Vector((-3.5, -3.5, 2.2))
fill_obj.rotation_euler = (Vector((0, 0.6, 0)) - fill_obj.location).to_track_quat("-Z", "Y").to_euler()
scene.collection.objects.link(fill_obj)

cam_data = bpy.data.cameras.new("PrevCam")
cam_data.lens = 52
cam_obj = bpy.data.objects.new("PrevCam", cam_data)
scene.collection.objects.link(cam_obj)
scene.camera = cam_obj
target = Vector((0.0, 0.65, -0.05))
cam_obj.location = Vector((2.9, -3.1, 1.9))
cam_obj.rotation_euler = (target - cam_obj.location).to_track_quat("-Z", "Y").to_euler()
scene.render.resolution_x = 768
scene.render.resolution_y = 768
tex_png = os.path.join(PREV, "SamingPaw_textured.png")
scene.render.filepath = tex_png
bpy.ops.render.render(write_still=True)
print("[saming_paw] textured preview:", tex_png)

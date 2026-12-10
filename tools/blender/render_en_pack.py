# Render 6 NEW 16:9 real 3D in-game covers + 2 NEW 1:1 textless real 3D icons in Blender Cycles
# Matches the exact dark warm-amber + crimson horror tone of render_game_covers.py & grade_covers.py
# STRICT ROBLOX SAFETY: zero blood, zero gore, zero organs/Krasue entrails, zero logos!
import bpy, os, math
import numpy as np
from mathutils import Vector, Euler

ROOT = r"c:\xampp\htdocs\roblox_anomaly\assets\models"
RAW_DIR = r"c:\xampp\htdocs\roblox_anomaly\assets\thumbnails\en_raw"
CLEAN_COVERS_DIR = r"c:\xampp\htdocs\roblox_anomaly\assets\thumbnails\en_covers_notext"
ICONS_DIR = r"c:\xampp\htdocs\roblox_anomaly\assets\thumbnails\en_icons"
for d in (RAW_DIR, CLEAN_COVERS_DIR, ICONS_DIR):
    os.makedirs(d, exist_ok=True)

TEX_INDEX = {}
for dirpath, _, filenames in os.walk(ROOT):
    for fn in filenames:
        if fn.lower().endswith((".png", ".jpg", ".jpeg")):
            TEX_INDEX.setdefault(fn.lower(), os.path.join(dirpath, fn))


def append_objects(blend_rel, obj_names, target_coll, offset=(0, 0, 0), rot_z_deg=0.0, scale=1.0, skip_names=None):
    path = os.path.join(ROOT, blend_rel)
    if not os.path.exists(path):
        print("WARN missing:", path)
        return [], None
    skip = set(skip_names or ()) | {"Sun", "sun", "Light", "Camera", "cam", "Cam", "PrevCam", "Ground", "Fill", "_cam", "_cam.001", "_cam.002"}
    with bpy.data.libraries.load(path, link=False) as (df, dt):
        if obj_names is None:
            dt.objects = [n for n in df.objects if n not in skip]
        else:
            avail = set(df.objects)
            dt.objects = [n for n in obj_names if n in avail]

    loaded = []
    parent_empty = bpy.data.objects.new("Grp_" + os.path.basename(blend_rel), None)
    target_coll.objects.link(parent_empty)

    for obj in dt.objects:
        if obj is None:
            continue
        target_coll.objects.link(obj)
        loaded.append(obj)

    for obj in loaded:
        if obj.parent not in loaded:
            obj.parent = parent_empty

    parent_empty.location = Vector(offset)
    parent_empty.rotation_euler = Euler((0, 0, math.radians(rot_z_deg)))
    parent_empty.scale = (scale, scale, scale)

    for img in bpy.data.images:
        if img.filepath:
            raw_p = bpy.path.abspath(img.filepath)
            if not os.path.exists(raw_p):
                base = os.path.basename(raw_p.replace("\\", "/")).lower()
                if base in TEX_INDEX:
                    img.filepath = TEX_INDEX[base]
                    img.reload()
    return loaded, parent_empty


def add_light(coll, kind, loc, color, energy, size=0.35, target=None, spot_size_deg=70, spot_blend=0.5):
    ld = bpy.data.lights.new(kind + "_L", kind)
    ld.color = color
    ld.energy = energy
    if kind in ("POINT", "SPOT", "AREA"):
        ld.shadow_soft_size = size
    if kind == "SPOT":
        ld.spot_size = math.radians(spot_size_deg)
        ld.spot_blend = spot_blend
    obj = bpy.data.objects.new(kind, ld)
    obj.location = Vector(loc)
    if target is not None:
        direction = Vector(target) - obj.location
        obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    coll.objects.link(obj)
    return obj


def add_glowing_eyes(coll, head_pos, yaw_deg=0.0, sep=0.032, fwd=0.095, r=0.013, strength=18.0):
    em = bpy.data.materials.new("EyeGlowMat")
    em.use_nodes = True
    bs = em.node_tree.nodes.get("Principled BSDF")
    if bs:
        bs.inputs["Base Color"].default_value = (1.0, 0.98, 0.94, 1.0)
        if "Emission Color" in bs.inputs:
            bs.inputs["Emission Color"].default_value = (1.0, 0.95, 0.88, 1.0)
            bs.inputs["Emission Strength"].default_value = strength
    rad = math.radians(yaw_deg)
    # Character faces -Y at yaw=0, right is +X
    right = Vector((math.cos(rad), math.sin(rad), 0.0))
    forward = Vector((math.sin(rad), -math.cos(rad), 0.0))
    out = []
    for sx in (-1, 1):
        bpy.ops.mesh.primitive_uv_sphere_add(radius=r, segments=14, ring_count=10)
        e = bpy.context.active_object
        for c in list(e.users_collection):
            c.objects.unlink(e)
        coll.objects.link(e)
        e.data.materials.append(em)
        e.location = Vector(head_pos) + right * (sx * sep) + forward * fwd
        out.append(e)
    return out


def lower_tpose_arms(objs, deg_down=72.0):
    """Lower T-pose arms down naturally along body sides."""
    for o in objs:
        if o.type == "ARMATURE":
            for side, sign in (("L", -1.0), ("R", 1.0)):
                pb = o.pose.bones.get("upper_arm." + side)
                if pb:
                    pb.rotation_mode = "XYZ"
                    pb.rotation_euler = (0.08, 0.0, sign * math.radians(deg_down))


def grade_image(src_path, dst_path, grain_amp=0.042, vig_power=1.28, is_icon=False):
    img = bpy.data.images.load(src_path)
    w, h = img.size[0], img.size[1]
    arr = np.array(img.pixels[:], dtype=np.float32).reshape((h, w, 4))
    rgb = arr[:, :, :3]

    if is_icon:
        rgb = np.clip(rgb, 0.0, 1.0) ** 0.90
        rgb = np.clip((rgb - 0.38) * 1.15 + 0.42, 0.0, 1.0)
        rgb[:, :, 0] *= 1.04
        rgb[:, :, 1] *= 0.98
        rgb[:, :, 2] *= 0.95
        y = np.linspace(-1.0, 1.0, h)[:, None]
        x = np.linspace(-1.0, 1.0, w)[None, :]
        r2 = (x * 1.0) ** 2 + (y * 1.05) ** 2
        vig = np.clip(1.0 - 0.30 * (r2 ** 1.3), 0.30, 1.0)[:, :, None]
        rgb = rgb * vig
        np.random.seed(2026)
        mono_noise = np.random.normal(0.0, 0.020, (h, w, 1)).astype(np.float32)
        weight = np.clip(1.0 - rgb * 0.5, 0.3, 0.9)
        rgb = np.clip(rgb + mono_noise * weight, 0.0, 1.0)
    else:
        # Exact grade_covers.py horror tone
        rgb = np.clip((rgb - 0.5) * 1.18 + 0.47, 0.0, 1.0)
        rgb[:, :, 0] *= 1.05
        rgb[:, :, 1] *= 0.96
        rgb[:, :, 2] *= 0.92
        y = np.linspace(-1.0, 1.0, h)[:, None]
        x = np.linspace(-1.0, 1.0, w)[None, :]
        r2 = (x * 1.05) ** 2 + (y * 1.15) ** 2
        vig = np.clip(1.0 - 0.58 * (r2 ** vig_power), 0.08, 1.0)[:, :, None]
        bot = np.clip((y + 1.0) / 0.42, 0.25, 1.0)[:, :, None]
        vig = vig * (0.35 + 0.65 * bot)
        rgb = rgb * vig
        np.random.seed(2026)
        mono_noise = np.random.normal(0.0, grain_amp, (h, w, 1)).astype(np.float32)
        col_noise = np.random.normal(0.0, grain_amp * 0.35, (h, w, 3)).astype(np.float32)
        weight = np.clip(1.1 - rgb * 0.6, 0.3, 1.0)
        rgb = np.clip(rgb + (mono_noise + col_noise) * weight, 0.0, 1.0)

    arr[:, :, :3] = rgb
    arr[:, :, 3] = 1.0
    out_img = bpy.data.images.new("Out_" + os.path.basename(dst_path), width=w, height=h, alpha=True)
    out_img.pixels[:] = arr.ravel().tolist()
    out_img.filepath_raw = dst_path
    out_img.file_format = "PNG"
    out_img.save()
    bpy.data.images.remove(img)
    bpy.data.images.remove(out_img)
    print("GRADED:", dst_path)


# Open base scene: pump_props.blend
bpy.ops.wm.open_mainfile(filepath=os.path.join(ROOT, "pump_props.blend"))
scn = bpy.context.scene

concept = bpy.data.collections.get("ConceptLayout")
for c in bpy.data.collections:
    c.hide_render = (c != concept)

HIDE_OLD = {
    "CounterTable.001", "ShackShelf.001",
    "GasPump.001", "GlassTube.001", "FuelLiquid.001", "HandCrank.001", "Nozzle.001",
    "Comp_Moon", "Comp_NeonLight", "Comp_PoleLamp", "Comp_Incense", "Comp_PumpGlow",
    "Light", "PK_Sun",
}
for o in bpy.data.objects:
    if o.name in HIDE_OLD or o.type == "LIGHT":
        o.hide_render = True
        o.hide_viewport = True

stage = bpy.data.collections.new("EnPackStage")
scn.collection.children.link(stage)

# Base shack props (exact positions from render_game_covers.py)
append_objects("ShackInteriorV2/shack_interior_v2.blend", ["CounterTable", "CounterTable_Clutter", "MoneyTin", "MoneyTin_Lid", "IceBox", "IceBox_Lid", "SodaCrate"], stage, offset=(0.56, 2.24, 0.22))
append_objects("RadioV2/radio_v2.blend", ["Radio", "RadioAntenna", "RadioDial", "RadioDialNeedle"], stage, offset=(-0.55, 2.15, 1.29), rot_z_deg=15.0)
append_objects("ShackShelfV2/shack_shelf_v2.blend", ["ShackShelf", "ShelfGoods_Lower", "ShelfGoods_Upper"], stage, offset=(-1.12, 3.42, 0.22))

p1_objs, _ = append_objects("GasPumpV3/gas_pump_v3.blend", ["GasPump", "GlassTube", "FuelLiquid", "HandCrank", "Nozzle"], stage, offset=(-2.95, -2.85, 0.0))
p2_objs, _ = append_objects("GasPumpV3/gas_pump_v3.blend", ["GasPump", "GlassTube", "FuelLiquid", "HandCrank", "Nozzle"], stage, offset=(-1.70, -2.85, 0.0))
for idx, grp in enumerate([p1_objs, p2_objs]):
    for o in grp:
        if "FuelLiquid" in o.name and o.data and o.data.materials:
            mat = o.data.materials[0].copy()
            o.data.materials[0] = mat
            if mat.use_nodes:
                for n in mat.node_tree.nodes:
                    if n.type == "BSDF_PRINCIPLED":
                        col = (0.92, 0.38, 0.10, 1.0) if idx == 0 else (0.28, 0.78, 0.32, 1.0)
                        n.inputs["Base Color"].default_value = col
                        if "Emission Color" in n.inputs:
                            n.inputs["Emission Color"].default_value = col
                            n.inputs["Emission Strength"].default_value = 0.65

cg = bpy.data.objects.get("Comp_Ground")
if cg and cg.data and cg.data.materials:
    gm = cg.data.materials[0]
    if gm.use_nodes:
        for n in gm.node_tree.nodes:
            if n.type == "BSDF_PRINCIPLED":
                n.inputs["Base Color"].default_value = (0.04, 0.032, 0.025, 1.0)
                n.inputs["Roughness"].default_value = 0.92

world = bpy.data.worlds.new("EnPackWorld")
scn.world = world
world.use_nodes = True
nt = world.node_tree
nt.nodes.clear()
w_out = nt.nodes.new("ShaderNodeOutputWorld")
w_bg = nt.nodes.new("ShaderNodeBackground")
w_bg.inputs[0].default_value = (0.005, 0.003, 0.004, 1.0)
w_bg.inputs[1].default_value = 0.09
nt.links.new(w_bg.outputs[0], w_out.inputs["Surface"])

scn.render.engine = "CYCLES"
scn.cycles.samples = 48
scn.cycles.use_denoising = True
try:
    prefs = bpy.context.preferences.addons["cycles"].preferences
    prefs.compute_device_type = "CUDA"
    prefs.get_devices()
    for d in prefs.devices:
        d.use = True
    scn.cycles.device = "GPU"
except Exception:
    pass

scn.view_settings.view_transform = "AgX" if "AgX" in [v.identifier for v in bpy.types.ColorManagedViewSettings.bl_rna.properties["view_transform"].enum_items] else "Filmic"
try:
    scn.view_settings.look = "AgX - High Contrast"
except Exception:
    pass

cam_data = bpy.data.cameras.new("PackCam")
cam_data.dof.use_dof = True
cam_obj = bpy.data.objects.new("PackCam", cam_data)
stage.objects.link(cam_obj)
scn.camera = cam_obj


def clear_dyn(objs):
    for o in objs:
        if o is None:
            continue
        try:
            bpy.data.objects.remove(o, do_unlink=True)
        except Exception:
            pass


def shoot(raw_name, out_path, w, h, cam_loc, cam_target, lens, fstop, focus_dist, exposure, roll_deg=0.0, is_icon=False, grain=0.042):
    only = os.environ.get("ONLY_LIST")
    if only and not any(k in raw_name for k in only.split(",")):
        return
    scn.render.resolution_x = w
    scn.render.resolution_y = h
    scn.view_settings.exposure = exposure
    cam_obj.location = Vector(cam_loc)
    cam_data.lens = lens
    cam_data.dof.aperture_fstop = fstop
    cam_data.dof.focus_distance = focus_dist
    direction = Vector(cam_target) - cam_obj.location
    quat = direction.to_track_quat("-Z", "Y")
    eul = quat.to_euler()
    eul.rotate_axis("Z", math.radians(roll_deg))
    cam_obj.rotation_euler = eul
    raw_path = os.path.join(RAW_DIR, raw_name)
    scn.render.filepath = raw_path
    bpy.ops.render.render(write_still=True)
    grade_image(raw_path, out_path, grain_amp=grain, is_icon=is_icon)


# ==============================================================================
# COVER 5: Nang Tani (TaniV3) outside dark shack & glowing fuel pump
# ==============================================================================
dyn = []
objs, par = append_objects("TaniV3/TaniV3_rigged.blend", ["HumanRig", "Body"], stage, offset=(-0.95, -2.55, 0.0), rot_z_deg=-15.0, scale=1.0)
lower_tpose_arms(objs, 74.0)
dyn.extend(objs); dyn.append(par)
dyn.extend(add_glowing_eyes(stage, (-0.95, -2.55, 1.54), yaw_deg=-15.0, sep=0.030, fwd=0.085, r=0.012, strength=20.0))
dyn.append(add_light(stage, "SPOT", (-2.1, -4.8, 2.3), (1.0, 0.42, 0.18), 55.0, size=0.35, target=(-0.95, -2.55, 1.35), spot_size_deg=60))
dyn.append(add_light(stage, "POINT", (-0.1, -1.6, 1.9), (1.0, 0.10, 0.08), 45.0, size=0.3))
dyn.append(add_light(stage, "POINT", (-2.95, -2.85, 1.5), (1.0, 0.48, 0.16), 38.0, size=0.35))
dyn.append(add_light(stage, "POINT", (0.5, 1.8, 2.4), (1.0, 0.52, 0.22), 24.0, size=0.45))

shoot(
    "raw_en_05_tani_shack.png",
    os.path.join(CLEAN_COVERS_DIR, "en_05_tani_shack.png"),
    1920, 1080,
    cam_loc=(-1.75, -5.25, 1.38),
    cam_target=(-1.35, -2.45, 1.32),
    lens=38, fstop=2.0, focus_dist=2.75, exposure=0.85, roll_deg=-1.5,
)
clear_dyn(dyn)


# ==============================================================================
# COVER 6: Spirit House (spirit_house_v2) + 3 Glowing Incense Sticks + Tani beside it
# ==============================================================================
dyn = []
objs, par = append_objects("spirit_house_v2.blend", ["SpiritHouseOnStilts", "LeafTray", "SweetCake", "Wrapped"], stage, offset=(2.6, -2.6, 0.0), rot_z_deg=-32.0, scale=0.82)
dyn.extend(objs); dyn.append(par)
objs2, par2 = append_objects("incense_pot.blend", ["IncensePot"], stage, offset=(1.65, -3.75, 1.05), rot_z_deg=0.0, scale=1.7)
dyn.extend(objs2); dyn.append(par2)

em_tip = bpy.data.materials.new("IncenseTipGlow")
em_tip.use_nodes = True
bs = em_tip.node_tree.nodes.get("Principled BSDF")
if bs:
    bs.inputs["Base Color"].default_value = (1.0, 0.38, 0.06, 1.0)
    if "Emission Color" in bs.inputs:
        bs.inputs["Emission Color"].default_value = (1.0, 0.35, 0.05, 1.0)
        bs.inputs["Emission Strength"].default_value = 40.0
mat_stick = bpy.data.materials.new("IncenseStickMat")
mat_stick.use_nodes = True
bs2 = mat_stick.node_tree.nodes.get("Principled BSDF")
if bs2:
    bs2.inputs["Base Color"].default_value = (0.45, 0.32, 0.18, 1.0)
for sx, tilt in ((-0.05, 0.12), (0.0, 0.0), (0.05, -0.12)):
    bpy.ops.mesh.primitive_cylinder_add(radius=0.006, depth=0.36, location=(1.65 + sx, -3.75, 1.30))
    st = bpy.context.active_object
    st.rotation_euler = (0.0, tilt, 0.0)
    st.data.materials.append(mat_stick)
    for c in list(st.users_collection): c.objects.unlink(st)
    stage.objects.link(st); dyn.append(st)
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.011, location=(1.65 + sx + math.sin(tilt) * 0.18, -3.75, 1.48))
    tp = bpy.context.active_object
    tp.data.materials.append(em_tip)
    for c in list(tp.users_collection): c.objects.unlink(tp)
    stage.objects.link(tp); dyn.append(tp)

# Ghost Tani standing eerily beside the Spirit House in warm red rim light
objs3, par3 = append_objects("TaniV3/TaniV3_rigged.blend", ["HumanRig", "Body"], stage, offset=(3.55, -2.05, 0.0), rot_z_deg=22.0, scale=1.02)
lower_tpose_arms(objs3, 76.0)
dyn.extend(objs3); dyn.append(par3)

dyn.append(add_light(stage, "POINT", (1.65, -3.85, 1.55), (1.0, 0.42, 0.12), 18.0, size=0.14))
dyn.append(add_light(stage, "SPOT", (0.4, -5.2, 2.7), (1.0, 0.48, 0.22), 72.0, size=0.40, target=(2.6, -2.5, 1.55), spot_size_deg=70))
dyn.append(add_light(stage, "POINT", (3.9, -1.2, 2.0), (1.0, 0.12, 0.08), 55.0, size=0.35))
dyn.append(add_light(stage, "POINT", (3.2, -3.0, 1.6), (1.0, 0.35, 0.18), 22.0, size=0.3))

shoot(
    "raw_en_06_shrine_incense.png",
    os.path.join(CLEAN_COVERS_DIR, "en_06_shrine_incense.png"),
    1920, 1080,
    cam_loc=(0.85, -4.95, 1.52),
    cam_target=(2.65, -2.55, 1.55),
    lens=34, fstop=2.4, focus_dist=2.4, exposure=0.88,
)
clear_dyn(dyn)


# ==============================================================================
# COVER 7: CustomerBikeV2 + Rider parked beside glowing GasPumpV3 + Glowing-Eyed Pop lurking behind
# ==============================================================================
dyn = []
objs, par = append_objects("CustomerBikeV2/customer_bike_v2.blend", None, stage, offset=(-2.05, -4.45, 0.0), rot_z_deg=70.0, scale=1.32)
dyn.extend(objs); dyn.append(par)
objs2, par2 = append_objects("pop.blend", ["HumanRig", "Pop", "Pop_Blouse", "Pop_Sin", "Pop_Hair", "Pop_Eyes", "Pop_Fangs", "Pop_Tongue"], stage, offset=(-0.55, -3.65, 0.0), rot_z_deg=18.0, scale=1.05)
for o in objs2:
    if o.name == "Pop_Eyes" and o.data and o.data.materials:
        em = bpy.data.materials.new("PopEyeGlowC7")
        em.use_nodes = True
        bs = em.node_tree.nodes.get("Principled BSDF")
        if bs:
            bs.inputs["Base Color"].default_value = (1.0, 0.98, 0.92, 1.0)
            if "Emission Color" in bs.inputs:
                bs.inputs["Emission Color"].default_value = (1.0, 0.92, 0.82, 1.0)
                bs.inputs["Emission Strength"].default_value = 26.0
        o.data.materials[0] = em
    elif o.type == "ARMATURE":
        hb = o.pose.bones.get("head")
        if hb:
            hb.rotation_mode = "XYZ"
            hb.rotation_euler = (0.06, 0.18, -0.05)
dyn.extend(objs2); dyn.append(par2)

dyn.append(add_light(stage, "POINT", (-2.95, -2.85, 1.60), (1.0, 0.48, 0.16), 55.0, size=0.35))
dyn.append(add_light(stage, "SPOT", (-0.6, -7.2, 2.7), (1.0, 0.44, 0.22), 95.0, size=0.45, target=(-1.6, -4.2, 1.25), spot_size_deg=72))
dyn.append(add_light(stage, "POINT", (-0.2, -2.5, 1.9), (1.0, 0.10, 0.08), 52.0, size=0.35))
dyn.append(add_light(stage, "POINT", (0.5, 1.8, 2.4), (1.0, 0.52, 0.24), 30.0, size=0.45))

shoot(
    "raw_en_07_moto_guest.png",
    os.path.join(CLEAN_COVERS_DIR, "en_07_moto_guest.png"),
    1920, 1080,
    cam_loc=(-2.15, -7.85, 1.48),
    cam_target=(-1.55, -3.95, 1.32),
    lens=34, fstop=2.5, focus_dist=3.8, exposure=0.88, roll_deg=-1.5,
)
clear_dyn(dyn)


# ==============================================================================
# COVER 8: Thai PickupV2 parked outside shack with Ghost Shroud praying in bed (clear of top rail!)
# ==============================================================================
dyn = []
objs, par = append_objects("PickupV2/pickup_v2.blend", None, stage, offset=(0.45, -5.20, 0.0), rot_z_deg=85.0, scale=0.92)
dyn.extend(objs); dyn.append(par)
objs2, par2 = append_objects("human_ghosts/ghost_shroud.blend", None, stage, offset=(-1.35, -5.05, 0.88), rot_z_deg=-65.0, scale=0.96)
lower_tpose_arms(objs2, 78.0)
dyn.extend(objs2); dyn.append(par2)
dyn.extend(add_glowing_eyes(stage, (-1.35, -5.05, 2.44), yaw_deg=-65.0, sep=0.030, fwd=0.088, r=0.012, strength=22.0))

dyn.append(add_light(stage, "SPOT", (-3.8, -6.2, 2.9), (1.0, 0.45, 0.22), 95.0, size=0.45, target=(-1.2, -5.0, 1.75), spot_size_deg=65))
dyn.append(add_light(stage, "POINT", (-0.5, -4.4, 2.6), (1.0, 0.12, 0.08), 58.0, size=0.4))
dyn.append(add_light(stage, "POINT", (-2.95, -2.85, 1.6), (1.0, 0.48, 0.16), 45.0, size=0.4))

shoot(
    "raw_en_08_pickup_shroud.png",
    os.path.join(CLEAN_COVERS_DIR, "en_08_pickup_shroud.png"),
    1920, 1080,
    cam_loc=(-4.25, -6.75, 1.72),
    cam_target=(-1.15, -5.05, 1.88),
    lens=38, fstop=2.2, focus_dist=3.5, exposure=0.88,
)
clear_dyn(dyn)


# ==============================================================================
# COVER 9: Shallow-DOF GasPumpV3 foreground + Pop glowing eyes lurking behind
# ==============================================================================
dyn = []
objs, par = append_objects("pop.blend", ["HumanRig", "Pop", "Pop_Blouse", "Pop_Sin", "Pop_Hair", "Pop_Eyes", "Pop_Fangs", "Pop_Tongue"], stage, offset=(-2.15, -1.65, 0.0), rot_z_deg=12.0, scale=1.05)
for o in objs:
    if o.name == "Pop_Eyes" and o.data and o.data.materials:
        em = bpy.data.materials.new("PopEyeGlowC9")
        em.use_nodes = True
        bs = em.node_tree.nodes.get("Principled BSDF")
        if bs:
            bs.inputs["Base Color"].default_value = (1.0, 0.98, 0.92, 1.0)
            if "Emission Color" in bs.inputs:
                bs.inputs["Emission Color"].default_value = (1.0, 0.92, 0.82, 1.0)
                bs.inputs["Emission Strength"].default_value = 26.0
        o.data.materials[0] = em
    elif o.type == "ARMATURE":
        hb = o.pose.bones.get("head")
        if hb:
            hb.rotation_mode = "XYZ"
            hb.rotation_euler = (0.08, 0.20, -0.06)
dyn.extend(objs); dyn.append(par)

dyn.append(add_light(stage, "POINT", (-2.95, -3.20, 1.48), (1.0, 0.48, 0.15), 42.0, size=0.3))
dyn.append(add_light(stage, "SPOT", (-1.5, -4.4, 2.1), (1.0, 0.34, 0.18), 55.0, size=0.35, target=(-2.25, -1.8, 1.35), spot_size_deg=60))
dyn.append(add_light(stage, "POINT", (-1.8, -0.8, 1.9), (1.0, 0.10, 0.10), 42.0, size=0.3))
dyn.append(add_light(stage, "POINT", (0.5, 1.8, 2.3), (1.0, 0.55, 0.25), 25.0, size=0.45))

shoot(
    "raw_en_09_pump_lurker.png",
    os.path.join(CLEAN_COVERS_DIR, "en_09_pump_lurker.png"),
    1920, 1080,
    cam_loc=(-3.45, -4.55, 1.38),
    cam_target=(-2.45, -2.15, 1.32),
    lens=40, fstop=2.0, focus_dist=1.85, exposure=0.82, roll_deg=-2.0,
)
clear_dyn(dyn)


# ==============================================================================
# COVER 10: Towering Giant PretV2 standing clearly in front-right of the glowing gas pumps!
# ==============================================================================
dyn = []
objs, par = append_objects("PretV2/PretV2_rigged.blend", ["HumanRig", "Body"], stage, offset=(-0.55, -3.10, 0.0), rot_z_deg=22.0, scale=1.25)
lower_tpose_arms(objs, 66.0)
dyn.extend(objs); dyn.append(par)

dyn.append(add_light(stage, "POINT", (-2.95, -2.85, 1.65), (1.0, 0.48, 0.14), 55.0, size=0.4))
dyn.append(add_light(stage, "POINT", (-1.70, -2.85, 1.65), (0.35, 0.85, 0.38), 32.0, size=0.4))
dyn.append(add_light(stage, "SPOT", (1.2, -1.0, 5.2), (1.0, 0.10, 0.08), 420.0, size=0.7, target=(-0.55, -3.10, 3.6), spot_size_deg=72))
dyn.append(add_light(stage, "SPOT", (-2.2, -7.2, 3.2), (1.0, 0.36, 0.18), 160.0, size=0.5, target=(-0.55, -3.10, 3.8), spot_size_deg=68))

shoot(
    "raw_en_10_pret_giant.png",
    os.path.join(CLEAN_COVERS_DIR, "en_10_pret_giant.png"),
    1920, 1080,
    cam_loc=(-3.4, -8.5, 1.25),
    cam_target=(-1.1, -3.0, 2.95),
    lens=26, fstop=3.2, focus_dist=5.8, exposure=0.95, roll_deg=-2.0,
)
clear_dyn(dyn)


# ==============================================================================
# NEW ICON 4 (1:1 NO TEXT): TaniV3 Close-Up (razor sharp face!) + GasPumpV3 glowing behind
# ==============================================================================
dyn = []
objs, par = append_objects("TaniV3/TaniV3_rigged.blend", ["HumanRig", "Body"], stage, offset=(-2.08, -3.55, 0.0), rot_z_deg=8.0, scale=1.0)
lower_tpose_arms(objs, 74.0)
for o in objs:
    if o.type == "ARMATURE":
        hb = o.pose.bones.get("head")
        if hb:
            hb.rotation_mode = "XYZ"
            hb.rotation_euler = (0.04, 0.14, -0.04)
dyn.extend(objs); dyn.append(par)

dyn.append(add_light(stage, "SPOT", (-1.40, -4.70, 1.85), (1.0, 0.38, 0.20), 62.0, size=0.32, target=(-2.08, -3.55, 1.48), spot_size_deg=55))
dyn.append(add_light(stage, "POINT", (-1.50, -3.00, 1.65), (1.0, 0.10, 0.12), 34.0, size=0.25))
dyn.append(add_light(stage, "POINT", (-2.95, -3.10, 1.45), (1.0, 0.48, 0.16), 38.0, size=0.3))
dyn.append(add_light(stage, "POINT", (0.4, 1.6, 2.3), (1.0, 0.55, 0.25), 32.0, size=0.4))

shoot(
    "raw_icon_04_tani_pump.png",
    os.path.join(ICONS_DIR, "icon_04_tani_pump.png"),
    1024, 1024,
    cam_loc=(-1.92, -4.65, 1.48),
    cam_target=(-2.18, -3.55, 1.44),
    lens=45, fstop=2.8, focus_dist=1.08, exposure=0.88, roll_deg=-2.0, is_icon=True,
)
clear_dyn(dyn)


# ==============================================================================
# NEW ICON 5 (1:1 NO TEXT): Crimson-backlit Thai Dancer Silhouette (Chada Crown + Hand)
# ==============================================================================
dyn = []
objs, par = append_objects(
    "human_ghosts/ghost_dancer.blend",
    [
        "HumanRig", "Body", "Cloth_ghost_dancer", "Cloth_ghost_dancer_sin",
        "Cloth_ghost_dancer_sabai", "Cloth_ghost_dancer_crown", "Cloth_ghost_dancer_flowers",
        "Cloth_ghost_dancer_collar", "Cloth_ghost_dancer_armlets", "Cloth_ghost_dancer_bracelets",
        "Cloth_ghost_dancer_pendant", "Cloth_ghost_dancer_belt",
    ],
    stage,
    offset=(-0.45, -1.65, 0.0),
    rot_z_deg=180.0,
    scale=1.0,
)
for o in objs:
    if o.type == "ARMATURE":
        ua = o.pose.bones.get("upper_arm.R")
        fa = o.pose.bones.get("forearm.R")
        hd = o.pose.bones.get("hand.R")
        if ua and fa and hd:
            ua.rotation_mode = "XYZ"; fa.rotation_mode = "XYZ"; hd.rotation_mode = "XYZ"
            ua.rotation_euler = (0.45, 0.25, -0.75)
            fa.rotation_euler = (1.25, -0.25, 0.35)
            hd.rotation_euler = (-0.35, 0.0, 0.25)
dyn.extend(objs); dyn.append(par)

dyn.append(add_light(stage, "POINT", (-0.45, -0.65, 1.95), (1.0, 0.08, 0.06), 95.0, size=0.35))
dyn.append(add_light(stage, "SPOT", (0.6, -1.0, 2.2), (1.0, 0.14, 0.08), 75.0, size=0.35, target=(-0.45, -1.65, 1.55), spot_size_deg=65))
dyn.append(add_light(stage, "POINT", (0.5, 1.9, 2.2), (1.0, 0.45, 0.18), 32.0, size=0.45))

shoot(
    "raw_icon_05_dancer_red.png",
    os.path.join(ICONS_DIR, "icon_05_dancer_red.png"),
    1024, 1024,
    cam_loc=(-0.45, -2.95, 1.50),
    cam_target=(-0.45, -1.65, 1.56),
    lens=46, fstop=1.8, focus_dist=1.30, exposure=0.82, is_icon=True,
)
clear_dyn(dyn)


# ==============================================================================
# DANCER V2 (NEW MODEL!): Load DancerV2_dance.blend with its real dancer_dance action!
# ==============================================================================
def load_dancer_v2(offset, rot_z_deg=0.0, frame=60):
    path = os.path.join(ROOT, "DancerV2/DancerV2_dance.blend")
    with bpy.data.libraries.load(path, link=False) as (df, dt):
        dt.objects = [n for n in ("HumanRig", "Body") if n in df.objects]
        dt.actions = [n for n in ("dancer_dance",) if n in df.actions]
    loaded = []
    par = bpy.data.objects.new("Grp_DancerV2", None)
    stage.objects.link(par)
    rig = None
    for obj in dt.objects:
        if obj is None:
            continue
        stage.objects.link(obj)
        loaded.append(obj)
        if obj.type == "ARMATURE":
            rig = obj
    for obj in loaded:
        if obj.parent not in loaded:
            obj.parent = par
    par.location = Vector(offset)
    par.rotation_euler = Euler((0, 0, math.radians(rot_z_deg)))
    if rig and dt.actions and dt.actions[0]:
        act = dt.actions[0]
        if not rig.animation_data:
            rig.animation_data_create()
        rig.animation_data.action = act
        # Blender 5.x layered action slot binding
        if hasattr(rig.animation_data, "action_slot") and hasattr(act, "slots") and len(act.slots) > 0:
            rig.animation_data.action_slot = act.slots[0]
    scn.frame_set(frame)
    bpy.context.view_layer.update()
    for img in bpy.data.images:
        if img.filepath:
            raw_p = bpy.path.abspath(img.filepath)
            if not os.path.exists(raw_p):
                base = os.path.basename(raw_p.replace("\\", "/")).lower()
                if base in TEX_INDEX:
                    img.filepath = TEX_INDEX[base]
                    img.reload()
    loaded.append(par)
    return loaded


# COVER 11: Brand-New DancerV2 Front/3-Quarter Pose beside Glowing Fuel Pump & Dark Shack
dyn = load_dancer_v2(offset=(-1.10, -2.55, 0.0), rot_z_deg=-12.0, frame=75)
dyn.append(add_light(stage, "SPOT", (-2.2, -5.0, 2.3), (1.0, 0.44, 0.20), 68.0, size=0.35, target=(-1.10, -2.55, 1.45), spot_size_deg=60))
dyn.append(add_light(stage, "POINT", (-0.1, -1.6, 2.0), (1.0, 0.10, 0.08), 58.0, size=0.35))
dyn.append(add_light(stage, "POINT", (-2.95, -2.85, 1.55), (1.0, 0.48, 0.16), 44.0, size=0.35))
dyn.append(add_light(stage, "POINT", (0.5, 1.8, 2.4), (1.0, 0.52, 0.22), 28.0, size=0.45))
shoot(
    "raw_en_11_dancer_v2_front.png",
    os.path.join(CLEAN_COVERS_DIR, "en_11_dancer_v2_front.png"),
    1920, 1080,
    cam_loc=(-1.75, -5.35, 1.42),
    cam_target=(-1.35, -2.50, 1.38),
    lens=38, fstop=2.2, focus_dist=2.85, exposure=0.88, roll_deg=-1.5,
)
clear_dyn(dyn)


# COVER 12: Brand-New DancerV2 Dramatic Crimson-Red Backlit Silhouette (Upgraded Cover #3!)
dyn = load_dancer_v2(offset=(-0.45, -1.55, 0.0), rot_z_deg=180.0, frame=75)
dyn.append(add_light(stage, "POINT", (-0.45, -0.55, 2.05), (1.0, 0.08, 0.06), 115.0, size=0.35))
dyn.append(add_light(stage, "SPOT", (0.75, -0.95, 2.25), (1.0, 0.14, 0.08), 85.0, size=0.35, target=(-0.45, -1.55, 1.58), spot_size_deg=65))
dyn.append(add_light(stage, "POINT", (0.5, 1.9, 2.2), (1.0, 0.46, 0.18), 34.0, size=0.45))
shoot(
    "raw_en_12_dancer_v2_red.png",
    os.path.join(CLEAN_COVERS_DIR, "en_12_dancer_v2_red.png"),
    1920, 1080,
    cam_loc=(-0.45, -3.15, 1.48),
    cam_target=(-0.45, -1.55, 1.54),
    lens=40, fstop=1.8, focus_dist=1.60, exposure=0.85,
)
clear_dyn(dyn)


# ICON 6 (1:1 NO TEXT): Brand-New DancerV2 Portrait Close-Up + Glowing Amber GasPumpV3
dyn = load_dancer_v2(offset=(-2.05, -3.55, 0.0), rot_z_deg=10.0, frame=75)
dyn.append(add_light(stage, "SPOT", (-1.35, -4.75, 1.95), (1.0, 0.42, 0.22), 72.0, size=0.35, target=(-2.05, -3.55, 1.54), spot_size_deg=55))
dyn.append(add_light(stage, "POINT", (-1.45, -2.95, 1.85), (1.0, 0.10, 0.10), 42.0, size=0.25))
dyn.append(add_light(stage, "POINT", (-2.95, -3.10, 1.50), (1.0, 0.48, 0.16), 42.0, size=0.3))
dyn.append(add_light(stage, "POINT", (0.4, 1.6, 2.3), (1.0, 0.55, 0.25), 32.0, size=0.4))
shoot(
    "raw_icon_06_dancer_v2_front.png",
    os.path.join(ICONS_DIR, "icon_06_dancer_v2_front.png"),
    1024, 1024,
    cam_loc=(-1.90, -4.78, 1.52),
    cam_target=(-2.16, -3.55, 1.52),
    lens=44, fstop=2.8, focus_dist=1.22, exposure=0.90, roll_deg=-1.5, is_icon=True,
)
clear_dyn(dyn)


# ICON 7 (1:1 NO TEXT): Brand-New DancerV2 Crimson Backlit Silhouette (Square Icon!)
dyn = load_dancer_v2(offset=(-0.45, -1.65, 0.0), rot_z_deg=180.0, frame=75)
dyn.append(add_light(stage, "POINT", (-0.45, -0.65, 2.05), (1.0, 0.08, 0.06), 115.0, size=0.35))
dyn.append(add_light(stage, "SPOT", (0.65, -1.00, 2.25), (1.0, 0.14, 0.08), 85.0, size=0.35, target=(-0.45, -1.65, 1.58), spot_size_deg=65))
dyn.append(add_light(stage, "POINT", (0.5, 1.9, 2.2), (1.0, 0.46, 0.18), 32.0, size=0.45))
shoot(
    "raw_icon_07_dancer_v2_red.png",
    os.path.join(ICONS_DIR, "icon_07_dancer_v2_red.png"),
    1024, 1024,
    cam_loc=(-0.45, -3.05, 1.50),
    cam_target=(-0.45, -1.65, 1.58),
    lens=44, fstop=2.2, focus_dist=1.40, exposure=0.86, is_icon=True,
)
clear_dyn(dyn)
print("EN_PACK_ALL_DONE")

# Render 5 native 9:16 (1080x1920) vertical real-3D shots for TikTok Photo Carousel
# 100% real in-game Blender models (NO AI generation) + Roblox account safety compliant
import bpy, os, math
import numpy as np
from mathutils import Vector, Euler

ROOT = r"c:\xampp\htdocs\roblox_anomaly\assets\models"
OUT_ROOT = r"c:\xampp\htdocs\roblox_anomaly\assets\thumbnails\tiktok_9x16"
RAW_DIR = os.path.join(OUT_ROOT, "raw")
CLEAN_DIR = os.path.join(OUT_ROOT, "clean")
for d in (RAW_DIR, CLEAN_DIR):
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


def add_glowing_eyes(coll, head_pos, yaw_deg=0.0, sep=0.032, fwd=0.095, r=0.013, strength=20.0):
    em = bpy.data.materials.new("EyeGlowMat")
    em.use_nodes = True
    bs = em.node_tree.nodes.get("Principled BSDF")
    if bs:
        bs.inputs["Base Color"].default_value = (1.0, 0.98, 0.94, 1.0)
        if "Emission Color" in bs.inputs:
            bs.inputs["Emission Color"].default_value = (1.0, 0.95, 0.88, 1.0)
            bs.inputs["Emission Strength"].default_value = strength
    rad = math.radians(yaw_deg)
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
    for o in objs:
        if o.type == "ARMATURE":
            for side, sign in (("L", -1.0), ("R", 1.0)):
                pb = o.pose.bones.get("upper_arm." + side)
                if pb:
                    pb.rotation_mode = "XYZ"
                    pb.rotation_euler = (0.08, 0.0, sign * math.radians(deg_down))


def grade_vertical(src_path, dst_path, grain_amp=0.034):
    img = bpy.data.images.load(src_path)
    w, h = img.size[0], img.size[1]
    arr = np.array(img.pixels[:], dtype=np.float32).reshape((h, w, 4))
    rgb = arr[:, :, :3]

    # Slightly brighter & punchier for mobile TikTok OLED screens while preserving horror amber-red mood
    rgb = np.clip(rgb, 0.0, 1.0) ** 0.92
    rgb = np.clip((rgb - 0.46) * 1.16 + 0.47, 0.0, 1.0)
    rgb[:, :, 0] *= 1.05
    rgb[:, :, 1] *= 0.96
    rgb[:, :, 2] *= 0.92

    # Smooth vertical vignette (darker top & bottom bands for TikTok UI / captions readability)
    y = np.linspace(-1.0, 1.0, h)[:, None]
    x = np.linspace(-1.0, 1.0, w)[None, :]
    r2 = (x * 0.95) ** 2 + (y * 1.05) ** 2
    vig = np.clip(1.0 - 0.44 * (r2 ** 1.35), 0.14, 1.0)[:, :, None]
    # Note: numpy row 0 in Blender pixels is bottom of image, row h-1 is top
    bot_fade = np.clip((y + 1.0) / 0.38, 0.30, 1.0)[:, :, None]
    top_fade = np.clip((1.0 - y) / 0.38, 0.36, 1.0)[:, :, None]
    rgb = rgb * vig * (0.45 + 0.55 * bot_fade) * (0.52 + 0.48 * top_fade)

    np.random.seed(2026)
    mono_noise = np.random.normal(0.0, grain_amp, (h, w, 1)).astype(np.float32)
    col_noise = np.random.normal(0.0, grain_amp * 0.30, (h, w, 3)).astype(np.float32)
    weight = np.clip(1.05 - rgb * 0.55, 0.30, 0.95)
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
    print("GRADED_9X16:", dst_path)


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

stage = bpy.data.collections.new("TikTokStage")
scn.collection.children.link(stage)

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
                        col = (0.94, 0.40, 0.10, 1.0) if idx == 0 else (0.28, 0.78, 0.34, 1.0)
                        n.inputs["Base Color"].default_value = col
                        if "Emission Color" in n.inputs:
                            n.inputs["Emission Color"].default_value = col
                            n.inputs["Emission Strength"].default_value = 0.72

cg = bpy.data.objects.get("Comp_Ground")
if cg and cg.data and cg.data.materials:
    gm = cg.data.materials[0]
    if gm.use_nodes:
        for n in gm.node_tree.nodes:
            if n.type == "BSDF_PRINCIPLED":
                n.inputs["Base Color"].default_value = (0.04, 0.032, 0.025, 1.0)
                n.inputs["Roughness"].default_value = 0.92

world = bpy.data.worlds.new("TikTokWorld")
scn.world = world
world.use_nodes = True
nt = world.node_tree
nt.nodes.clear()
w_out = nt.nodes.new("ShaderNodeOutputWorld")
w_bg = nt.nodes.new("ShaderNodeBackground")
w_bg.inputs[0].default_value = (0.006, 0.003, 0.004, 1.0)
w_bg.inputs[1].default_value = 0.10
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

cam_data = bpy.data.cameras.new("TikTokCam")
cam_data.sensor_fit = "HORIZONTAL"
cam_data.sensor_width = 24.0
cam_data.dof.use_dof = True
cam_obj = bpy.data.objects.new("TikTokCam", cam_data)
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


def shoot_9x16(name, cam_loc, cam_target, lens, fstop, focus_dist, exposure, roll_deg=0.0):
    only = os.environ.get("ONLY_SLIDE")
    if only and only not in name:
        return
    scn.render.resolution_x = 1080
    scn.render.resolution_y = 1920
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
    raw_path = os.path.join(RAW_DIR, "raw_" + name)
    dst_path = os.path.join(CLEAN_DIR, name)
    scn.render.filepath = raw_path
    bpy.ops.render.render(write_still=True)
    grade_vertical(raw_path, dst_path)


def load_dancer_v2(offset, rot_z_deg=0.0, frame=75):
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


# ==============================================================================
# SLIDE 1: Glowing GasPumpV3 + Pop Lurker tilting head with glowing eyes
# ==============================================================================
dyn = []
objs, par = append_objects("pop.blend", ["HumanRig", "Pop", "Pop_Blouse", "Pop_Sin", "Pop_Hair", "Pop_Eyes", "Pop_Fangs", "Pop_Tongue"], stage, offset=(-2.02, -2.05, 0.0), rot_z_deg=14.0, scale=1.05)
for o in objs:
    if o.name == "Pop_Eyes" and o.data and o.data.materials:
        em = bpy.data.materials.new("PopEyeGlowTT1")
        em.use_nodes = True
        bs = em.node_tree.nodes.get("Principled BSDF")
        if bs:
            bs.inputs["Base Color"].default_value = (1.0, 0.98, 0.92, 1.0)
            if "Emission Color" in bs.inputs:
                bs.inputs["Emission Color"].default_value = (1.0, 0.92, 0.82, 1.0)
                bs.inputs["Emission Strength"].default_value = 28.0
        o.data.materials[0] = em
    elif o.type == "ARMATURE":
        hb = o.pose.bones.get("head")
        if hb:
            hb.rotation_mode = "XYZ"
            hb.rotation_euler = (0.08, 0.24, -0.06)
dyn.extend(objs); dyn.append(par)

dyn.append(add_light(stage, "POINT", (-2.95, -3.15, 1.55), (1.0, 0.48, 0.15), 48.0, size=0.30))
dyn.append(add_light(stage, "SPOT", (-1.4, -4.5, 2.15), (1.0, 0.36, 0.20), 68.0, size=0.35, target=(-2.05, -2.05, 1.42), spot_size_deg=60))
dyn.append(add_light(stage, "POINT", (-1.5, -1.0, 2.0), (1.0, 0.10, 0.08), 52.0, size=0.32))
dyn.append(add_light(stage, "POINT", (0.5, 1.8, 2.4), (1.0, 0.55, 0.24), 28.0, size=0.45))

shoot_9x16(
    "tt_01_pump_pop.png",
    cam_loc=(-2.95, -5.05, 1.44),
    cam_target=(-2.35, -2.35, 1.38),
    lens=30, fstop=2.2, focus_dist=2.75, exposure=0.92, roll_deg=-1.8,
)
clear_dyn(dyn)


# ==============================================================================
# SLIDE 2: Spirit House + 3 Glowing Incense Sticks + TaniV3 lurking beside
# ==============================================================================
dyn = []
objs, par = append_objects("spirit_house_v2.blend", ["SpiritHouseOnStilts", "LeafTray", "SweetCake", "Wrapped"], stage, offset=(2.55, -2.55, 0.0), rot_z_deg=-28.0, scale=0.84)
dyn.extend(objs); dyn.append(par)
objs2, par2 = append_objects("incense_pot.blend", ["IncensePot"], stage, offset=(2.05, -3.65, 1.02), rot_z_deg=0.0, scale=1.7)
dyn.extend(objs2); dyn.append(par2)

em_tip = bpy.data.materials.new("IncenseTipGlowTT")
em_tip.use_nodes = True
bs = em_tip.node_tree.nodes.get("Principled BSDF")
if bs:
    bs.inputs["Base Color"].default_value = (1.0, 0.38, 0.06, 1.0)
    if "Emission Color" in bs.inputs:
        bs.inputs["Emission Color"].default_value = (1.0, 0.35, 0.05, 1.0)
        bs.inputs["Emission Strength"].default_value = 45.0
mat_stick = bpy.data.materials.new("IncenseStickMatTT")
mat_stick.use_nodes = True
bs2 = mat_stick.node_tree.nodes.get("Principled BSDF")
if bs2:
    bs2.inputs["Base Color"].default_value = (0.45, 0.32, 0.18, 1.0)
for sx, tilt in ((-0.05, 0.12), (0.0, 0.0), (0.05, -0.12)):
    bpy.ops.mesh.primitive_cylinder_add(radius=0.006, depth=0.36, location=(2.05 + sx, -3.65, 1.27))
    st = bpy.context.active_object
    st.rotation_euler = (0.0, tilt, 0.0)
    st.data.materials.append(mat_stick)
    for c in list(st.users_collection): c.objects.unlink(st)
    stage.objects.link(st); dyn.append(st)
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.011, location=(2.05 + sx + math.sin(tilt) * 0.18, -3.65, 1.45))
    tp = bpy.context.active_object
    tp.data.materials.append(em_tip)
    for c in list(tp.users_collection): c.objects.unlink(tp)
    stage.objects.link(tp); dyn.append(tp)

objs3, par3 = append_objects("TaniV3/TaniV3_rigged.blend", ["HumanRig", "Body"], stage, offset=(3.18, -2.00, 0.0), rot_z_deg=18.0, scale=1.02)
lower_tpose_arms(objs3, 76.0)
dyn.extend(objs3); dyn.append(par3)
dyn.extend(add_glowing_eyes(stage, (3.18, -2.00, 1.56), yaw_deg=18.0, sep=0.030, fwd=0.088, r=0.012, strength=22.0))

dyn.append(add_light(stage, "POINT", (2.05, -3.75, 1.55), (1.0, 0.42, 0.12), 22.0, size=0.14))
dyn.append(add_light(stage, "SPOT", (1.2, -5.6, 2.7), (1.0, 0.48, 0.22), 82.0, size=0.40, target=(2.6, -2.4, 1.55), spot_size_deg=70))
dyn.append(add_light(stage, "POINT", (3.6, -1.2, 2.0), (1.0, 0.12, 0.08), 64.0, size=0.35))
dyn.append(add_light(stage, "POINT", (3.0, -3.0, 1.6), (1.0, 0.35, 0.18), 26.0, size=0.3))

shoot_9x16(
    "tt_02_shrine_tani.png",
    cam_loc=(1.75, -5.55, 1.50),
    cam_target=(2.68, -2.45, 1.46),
    lens=28, fstop=2.4, focus_dist=3.0, exposure=0.92, roll_deg=1.2,
)
clear_dyn(dyn)


# ==============================================================================
# SLIDE 3: PickupV2 at night + Ghost Shroud standing eerily in truck bed
# ==============================================================================
dyn = []
objs, par = append_objects("PickupV2/pickup_v2.blend", None, stage, offset=(0.35, -5.15, 0.0), rot_z_deg=82.0, scale=0.92)
dyn.extend(objs); dyn.append(par)
objs2, par2 = append_objects("human_ghosts/ghost_shroud.blend", None, stage, offset=(-1.35, -5.00, 0.88), rot_z_deg=-62.0, scale=0.98)
lower_tpose_arms(objs2, 78.0)
dyn.extend(objs2); dyn.append(par2)
dyn.extend(add_glowing_eyes(stage, (-1.35, -5.00, 2.46), yaw_deg=-62.0, sep=0.030, fwd=0.088, r=0.012, strength=24.0))

dyn.append(add_light(stage, "SPOT", (-3.8, -6.5, 3.0), (1.0, 0.46, 0.22), 110.0, size=0.45, target=(-1.25, -5.0, 1.85), spot_size_deg=65))
dyn.append(add_light(stage, "POINT", (-0.5, -4.3, 2.7), (1.0, 0.12, 0.08), 68.0, size=0.4))
dyn.append(add_light(stage, "POINT", (-2.95, -2.85, 1.6), (1.0, 0.48, 0.16), 52.0, size=0.4))

shoot_9x16(
    "tt_03_pickup_shroud.png",
    cam_loc=(-4.25, -7.25, 1.65),
    cam_target=(-1.28, -5.00, 1.78),
    lens=28, fstop=2.4, focus_dist=3.7, exposure=0.94, roll_deg=-1.5,
)
clear_dyn(dyn)


# ==============================================================================
# SLIDE 4: Brand-New DancerV2 in dancer_dance Pose UNOBSTRUCTED beside Glowing Fuel Pump
# ==============================================================================
dyn = load_dancer_v2(offset=(-2.30, -3.55, 0.0), rot_z_deg=6.0, frame=75)
dyn.append(add_light(stage, "SPOT", (-1.55, -5.65, 2.35), (1.0, 0.44, 0.22), 86.0, size=0.35, target=(-2.30, -3.55, 1.48), spot_size_deg=58))
dyn.append(add_light(stage, "POINT", (-1.45, -2.80, 2.05), (1.0, 0.10, 0.08), 64.0, size=0.35))
dyn.append(add_light(stage, "POINT", (-2.95, -2.85, 1.55), (1.0, 0.48, 0.16), 48.0, size=0.35))
dyn.append(add_light(stage, "POINT", (-1.70, -2.85, 1.55), (0.35, 0.85, 0.38), 32.0, size=0.35))
dyn.append(add_light(stage, "POINT", (0.5, 1.8, 2.4), (1.0, 0.52, 0.22), 30.0, size=0.45))

shoot_9x16(
    "tt_04_dancer_v2.png",
    cam_loc=(-2.22, -6.15, 1.44),
    cam_target=(-2.30, -3.55, 1.38),
    lens=32, fstop=2.4, focus_dist=2.60, exposure=0.92, roll_deg=-1.2,
)
clear_dyn(dyn)


# ==============================================================================
# SLIDE 5: Towering Giant PretV2 looming over the Gas Shack (BUILT FOR 9:16!)
# ==============================================================================
dyn = []
objs, par = append_objects("PretV2/PretV2_rigged.blend", ["HumanRig", "Body"], stage, offset=(-0.95, -2.90, 0.0), rot_z_deg=20.0, scale=1.28)
lower_tpose_arms(objs, 66.0)
dyn.extend(objs); dyn.append(par)

dyn.append(add_light(stage, "POINT", (-2.95, -2.85, 1.65), (1.0, 0.48, 0.14), 60.0, size=0.4))
dyn.append(add_light(stage, "POINT", (-1.70, -2.85, 1.65), (0.35, 0.85, 0.38), 36.0, size=0.4))
dyn.append(add_light(stage, "SPOT", (1.2, -1.0, 5.5), (1.0, 0.10, 0.08), 460.0, size=0.7, target=(-0.95, -2.90, 3.6), spot_size_deg=72))
dyn.append(add_light(stage, "SPOT", (-2.4, -7.8, 3.4), (1.0, 0.36, 0.18), 185.0, size=0.5, target=(-0.95, -2.90, 3.8), spot_size_deg=68))

shoot_9x16(
    "tt_05_pret_giant.png",
    cam_loc=(-3.45, -8.85, 1.15),
    cam_target=(-1.55, -2.90, 2.75),
    lens=24, fstop=3.2, focus_dist=6.1, exposure=0.98, roll_deg=-1.8,
)
clear_dyn(dyn)

print("TIKTOK_9X16_RENDER_DONE")

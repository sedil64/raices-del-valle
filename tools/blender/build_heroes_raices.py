"""
Pipeline Blender -> Godot 4 para Raíces del Valle:
- Base Masculina (hero_hombre.glb): Héroe de Sky Explorer (hero_rigged.glb, 9.6k tris,
  textura 2K hand-painted, rig Mixamo 34 huesos + 20 animaciones + alias de granja).
- Base Femenina (hero_mujer.glb): Chica estilizada de Tripo (decimada de 918k -> ~11.5k tris,
  conservando sus mapas 2K BaseColor/Normal/RM, acoplada al MISMO esqueleto Mixamo y
  compartiendo TODAS las animaciones de granja y movimiento).
- Máscaras de personalización UV (hero_hombre_mask.png y hero_mujer_mask.png) generadas
  automáticamente combinando posición 3D + tono HSV original para cambiar color de piel,
  pelo, ojos, ropa y botas en Godot 4 sin perder el sombreado hand-painted.
- Renderiza 2 capturas de verificación en Cycles (pose animada + prueba de recolor).
"""

import math
import os
import bpy
import bmesh
import numpy as np
from mathutils import Vector, Matrix

SKY_HERO_GLB = "/home/dilan/Documentos/godot/sky-explorer/assets/models/hero_rigged.glb"
TRIPO_GIRL_GLB = "/home/dilan/Documentos/godot/blender/stylized 3d character model.glb"

RAICES_BASE_DIR = "/home/dilan/Documentos/godot/raices-del-valle/assets/personajes/base"
OUT_MALE_GLB = os.path.join(RAICES_BASE_DIR, "hero_hombre.glb")
OUT_FEMALE_GLB = os.path.join(RAICES_BASE_DIR, "hero_mujer.glb")
OUT_MALE_MASK = os.path.join(RAICES_BASE_DIR, "hero_hombre_mask.png")
OUT_FEMALE_MASK = os.path.join(RAICES_BASE_DIR, "hero_mujer_mask.png")

OUT_MASTER_BLEND = "/home/dilan/Documentos/godot/blender/raices_heroes_master.blend"
PREVIEW_DIR = "/home/dilan/.gemini/antigravity/brain/b20d55ad-5bba-4735-ac12-f65071cc509f"

TARGET_HEIGHT = 1.40
GIRL_TARGET_TRIS = 11500
MASK_RES = 1024

# IDs de zona guardados en el canal R de la máscara (valor = ID / 8.0)
ZONE_FIXED = 0
ZONE_PIEL = 1
ZONE_PELO = 2
ZONE_OJOS = 3
ZONE_ROPA1 = 4
ZONE_ROPA2 = 5
ZONE_CALZADO = 6
ZONE_SCLERA = 7


# ---------------------------------------------------------------------------
# Utilidades generales Blender 3.6 - 5.x
# ---------------------------------------------------------------------------

def ensure_nodes(datablock):
    if bpy.app.version < (5, 0, 0) and hasattr(datablock, "use_nodes"):
        datablock.use_nodes = True


def set_smooth_shading(mesh):
    for p in mesh.polygons:
        p.use_smooth = True


def rgb_to_hsv_np(rgb):
    """Convierte array (..., 3) float [0..1] de RGB a HSV [0..1]."""
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    maxc = np.maximum(np.maximum(r, g), b)
    minc = np.minimum(np.minimum(r, g), b)
    v = maxc
    deltac = maxc - minc
    s = np.where(maxc > 1e-6, deltac / np.maximum(maxc, 1e-6), 0.0)
    rc = (maxc - r) / np.maximum(deltac, 1e-6)
    gc = (maxc - g) / np.maximum(deltac, 1e-6)
    bc = (maxc - b) / np.maximum(deltac, 1e-6)
    h = np.where(
        deltac < 1e-6,
        0.0,
        np.where(
            r == maxc,
            bc - gc,
            np.where(g == maxc, 2.0 + rc - bc, 4.0 + gc - rc),
        ),
    )
    h = (h / 6.0) % 1.0
    return np.stack([h, s, v], axis=-1)


def hsv_to_rgb_np(hsv):
    h, s, v = hsv[..., 0] * 6.0, hsv[..., 1], hsv[..., 2]
    i = np.floor(h).astype(np.int32) % 6
    f = h - np.floor(h)
    p = v * (1.0 - s)
    q = v * (1.0 - f * s)
    t = v * (1.0 - (1.0 - f) * s)
    r = np.choose(i, [v, q, p, p, t, v])
    g = np.choose(i, [t, v, v, q, p, p])
    b = np.choose(i, [p, p, t, v, v, q])
    return np.stack([r, g, b], axis=-1)


def get_basecolor_image(mesh_obj):
    for mat in mesh_obj.data.materials:
        if mat and mat.node_tree:
            for node in mat.node_tree.nodes:
                if node.type == "TEX_IMAGE" and node.image:
                    # Buscar textura conectada a Base Color
                    for out in node.outputs:
                        for link in out.links:
                            if link.to_socket.name == "Base Color":
                                return node.image
            # Fallback: primera TEX_IMAGE
            for node in mat.node_tree.nodes:
                if node.type == "TEX_IMAGE" and node.image:
                    return node.image
    return None


def image_to_numpy_resized(img, target_size):
    """Lee una imagen de Blender en float32 (H, W, 4) redimensionada por muestreo limpio."""
    w, h = img.size[0], img.size[1]
    buf = np.empty(w * h * 4, dtype=np.float32)
    img.pixels.foreach_get(buf)
    arr = buf.reshape((h, w, 4))
    if w == target_size and h == target_size:
        return arr
    # Redimensionar limpio por muestreo bilineal/stride
    yi = np.linspace(0, h - 1, target_size).astype(np.int32)
    xi = np.linspace(0, w - 1, target_size).astype(np.int32)
    return arr[np.ix_(yi, xi)]


def save_mask_png(zone_ids_2d: np.ndarray, filepath: str):
    """Guarda máscara de zonas (H, W) uint8 [0..6] como PNG (R = id / 8.0, G/B = visual debug, A = 1)."""
    os.makedirs(os.path.dirname(filepath), exist_ok=True)
    h, w = zone_ids_2d.shape
    rgba = np.zeros((h, w, 4), dtype=np.float32)
    # R = ID exacto codificado en pasos de 1/8 (0.0, 0.125, 0.25, 0.375, 0.5, 0.625, 0.75)
    rgba[..., 0] = zone_ids_2d.astype(np.float32) / 8.0
    # G y B guardan copia del ID para depuración visual fácil
    rgba[..., 1] = rgba[..., 0]
    rgba[..., 2] = rgba[..., 0]
    rgba[..., 3] = 1.0

    name = "_TmpMask_" + os.path.basename(filepath)
    if name in bpy.data.images:
        bpy.data.images.remove(bpy.data.images[name])
    img = bpy.data.images.new(name, width=w, height=h, alpha=False)
    img.colorspace_settings.name = "Non-Color"
    img.pixels.foreach_set(rgba.ravel())
    img.filepath_raw = filepath
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)
    print(f"Máscara guardada: {filepath}")


# ---------------------------------------------------------------------------
# Hornear mapa de posición 3D normalizada en UV (Cycles EMIT 1 sample, < 1 seg)
# ---------------------------------------------------------------------------

def bake_world_pos_uv(mesh_obj, res=MASK_RES):
    """
    Hornea la posición 3D en espacio mundial (X en [-1..1] -> [0..1], Y en [-1..1] -> [0..1],
    Z en [0..1.6] -> [0..1]) al mapa UV de mesh_obj usando Cycles EMIT (1 sample).
    """
    scene = bpy.context.scene
    prev_engine = scene.render.engine
    prev_samples = scene.cycles.samples if hasattr(scene, "cycles") else 16

    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 1
    if hasattr(scene.cycles, "use_denoising"):
        scene.cycles.use_denoising = False

    # Crear copia temporal sin armature en posición mundial real para hornear limpio
    deps = bpy.context.evaluated_depsgraph_get()
    ev = mesh_obj.evaluated_get(deps)
    tmp_mesh = bpy.data.meshes.new("_TmpPosBakeMesh")
    tmp_eval_me = ev.to_mesh()
    tmp_mesh.from_pydata(
        [mesh_obj.matrix_world @ v.co for v in tmp_eval_me.vertices],
        [],
        [list(p.vertices) for p in tmp_eval_me.polygons],
    )
    # Copiar UV
    if tmp_eval_me.uv_layers:
        src_uv = tmp_eval_me.uv_layers.active.data
        dst_uv = tmp_mesh.uv_layers.new(name="UVMap").data
        for i in range(len(dst_uv)):
            dst_uv[i].uv = src_uv[i].uv
    ev.to_mesh_clear()

    tmp_obj = bpy.data.objects.new("_TmpPosBakeObj", tmp_mesh)
    scene.collection.objects.link(tmp_obj)

    bake_img = bpy.data.images.new("_TmpPosBakeImg", width=res, height=res, alpha=False, float_buffer=True)
    bake_img.colorspace_settings.name = "Non-Color"

    mat = bpy.data.materials.new("_TmpPosBakeMat")
    ensure_nodes(mat)
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    emit = nt.nodes.new("ShaderNodeEmission")
    geom = nt.nodes.new("ShaderNodeNewGeometry")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    comb = nt.nodes.new("ShaderNodeCombineXYZ")
    tex_node = nt.nodes.new("ShaderNodeTexImage")
    tex_node.image = bake_img

    # Normalizar X: (x+1)/2, Y: (y+1)/2, Z: z/1.6
    def map_lin(inp, add_v, mul_v):
        n1 = nt.nodes.new("ShaderNodeMath")
        n1.operation = "ADD"
        n1.inputs[1].default_value = add_v
        nt.links.new(inp, n1.inputs[0])
        n2 = nt.nodes.new("ShaderNodeMath")
        n2.operation = "MULTIPLY"
        n2.inputs[1].default_value = mul_v
        nt.links.new(n1.outputs[0], n2.inputs[0])
        return n2.outputs[0]

    nt.links.new(geom.outputs["Position"], sep.inputs["Vector"])
    nt.links.new(map_lin(sep.outputs["X"], 1.0, 0.5), comb.inputs["X"])
    nt.links.new(map_lin(sep.outputs["Y"], 1.0, 0.5), comb.inputs["Y"])
    nt.links.new(map_lin(sep.outputs["Z"], 0.0, 1.0 / 1.6), comb.inputs["Z"])
    nt.links.new(comb.outputs["Vector"], emit.inputs["Color"])
    nt.links.new(emit.outputs["Emission"], out.inputs["Surface"])

    # Seleccionar tex_node como destino del bake
    for n in nt.nodes:
        n.select = False
    tex_node.select = True
    nt.nodes.active = tex_node
    tmp_obj.data.materials.append(mat)

    bpy.ops.object.select_all(action="DESELECT")
    tmp_obj.select_set(True)
    bpy.context.view_layer.objects.active = tmp_obj
    bpy.ops.object.bake(type="EMIT", margin=10, use_clear=True)

    buf = np.empty(res * res * 4, dtype=np.float32)
    bake_img.pixels.foreach_get(buf)
    pos_rgba = buf.reshape((res, res, 4))
    pos = np.empty((res, res, 3), dtype=np.float32)
    pos[..., 0] = pos_rgba[..., 0] * 2.0 - 1.0
    pos[..., 1] = pos_rgba[..., 1] * 2.0 - 1.0
    pos[..., 2] = pos_rgba[..., 2] * 1.6

    bpy.data.objects.remove(tmp_obj, do_unlink=True)
    bpy.data.meshes.remove(tmp_mesh)
    bpy.data.materials.remove(mat)
    bpy.data.images.remove(bake_img)

    scene.render.engine = prev_engine
    if hasattr(scene, "cycles"):
        scene.cycles.samples = prev_samples
    return pos


def classify_male_zones(pos, rgb):
    """Clasifica zonas UV del héroe de Sky Explorer (normalizado a H=1.40 m)."""
    hsv = rgb_to_hsv_np(rgb)
    H, S, V = hsv[..., 0], hsv[..., 1], hsv[..., 2]
    X, Y, Z = pos[..., 0], pos[..., 1], pos[..., 2]
    zones = np.zeros(X.shape, dtype=np.uint8)

    # 1. Calzado (botas marrones Z < 0.30, excluyendo suela/puntera muy clara si queremos, o toda la bota)
    is_boot = (Z < 0.31) & (Z > 0.002)
    zones[is_boot] = ZONE_CALZADO

    # 2. Pantalón (Ropa2): Z entre 0.28 y 0.68, azul oscuro/gris azulado
    is_pants = (Z >= 0.28) & (Z <= 0.68) & (V < 0.50) & (S > 0.12)
    zones[is_pants] = ZONE_ROPA2

    # 3. Pañuelo amarillo al cuello -> también Ropa2 (acento de color!)
    is_scarf = (Z >= 0.80) & (Z <= 1.02) & (H >= 0.06) & (H <= 0.16) & (S > 0.32) & (V > 0.45)
    zones[is_scarf] = ZONE_ROPA2

    # 4. Camisa azul (Ropa1): Z entre 0.62 y 0.99, tono azulado
    is_shirt = (Z >= 0.62) & (Z <= 0.99) & (H >= 0.50) & (H <= 0.72) & (S > 0.20)
    zones[is_shirt] = ZONE_ROPA1

    # 5. Piel (cara, cuello, brazos/manos descubiertos: cálido durazno)
    is_skin_hue = ((H <= 0.11) | (H >= 0.94)) & (S >= 0.10) & (S <= 0.52) & (V >= 0.45)
    is_skin_region = ((Z >= 0.96) & (Z <= 1.24) & (Y < 0.04)) | ((Z >= 0.78) & (Z <= 0.98) & (np.abs(X) > 0.28))
    zones[is_skin_hue & is_skin_region] = ZONE_PIEL

    # 6. Cabello plateado/blanco (Z >= 1.02, baja saturación y luminoso, excluyendo goggles cyan/café)
    is_goggles_lens = (Z >= 1.18) & (H >= 0.42) & (H <= 0.58) & (S > 0.25)
    is_goggles_strap = (Z >= 1.15) & (H >= 0.04) & (H <= 0.14) & (S > 0.22)
    is_hair = (Z >= 1.02) & (S < 0.18) & (V > 0.30) & (~is_goggles_lens) & (~is_goggles_strap) & (zones != ZONE_PIEL)
    # Caja ocular ajustada exactamente a los ojos (sin tocar las puntas del flequillo)
    in_eye_box = (Z >= 1.055) & (Z <= 1.128) & (np.abs(X) < 0.115) & (Y < -0.065)
    zones[is_hair & (~in_eye_box)] = ZONE_PELO

    # 7. Ojos (iris + esclerótica blanca para parpadeo limpio en Godot 4)
    is_sclera = in_eye_box & (V > 0.62) & (S < 0.22) & (zones != ZONE_PIEL)
    zones[is_sclera] = ZONE_SCLERA
    is_iris = in_eye_box & (V >= 0.08) & (V <= 0.62) & (S < 0.35) & (zones != ZONE_PIEL)
    zones[is_iris] = ZONE_OJOS

    return zones


def classify_female_zones(pos, rgb):
    """Clasifica zonas UV de la chica estilizada de Tripo (normalizada a H=1.40 m)."""
    hsv = rgb_to_hsv_np(rgb)
    H, S, V = hsv[..., 0], hsv[..., 1], hsv[..., 2]
    X, Y, Z = pos[..., 0], pos[..., 1], pos[..., 2]
    zones = np.zeros(X.shape, dtype=np.uint8)

    # 1. Calzado (botas amarillas/mostaza Z < 0.27)
    is_boot = (Z < 0.27) & (Z > 0.002) & (H >= 0.04) & (H <= 0.18) & (S > 0.26)
    zones[is_boot] = ZONE_CALZADO

    # 2. Falda verde oliva (Ropa2: Z en 0.42..0.64, cubre sombras y bordes de la falda)
    is_skirt = (Z >= 0.42) & (Z <= 0.64) & (H >= 0.08) & (H <= 0.46) & (S > 0.10) & (V > 0.08)
    zones[is_skirt] = ZONE_ROPA2

    # 3. Chamarra/Hoodie rojo-coral (Ropa1: Z en 0.56..1.14, incluyendo interior de capucha)
    is_jacket = (Z >= 0.56) & (Z <= 1.14) & ((H <= 0.09) | (H >= 0.90)) & (S > 0.22) & (V > 0.14)
    zones[is_jacket] = ZONE_ROPA1

    # 4. Cabello verde-azulado oscuro (Pelo: Z >= 0.88, tono teal/petróleo)
    is_hair = (Z >= 0.88) & (Z <= 1.32) & (H >= 0.38) & (H <= 0.64) & (S > 0.12) & (V < 0.60)
    zones[is_hair] = ZONE_PELO

    # 5. Piel (rostro, cuello, manos en extremos de brazos, rodillas descubiertas)
    is_skin_hue = ((H <= 0.11) | (H >= 0.93)) & (S >= 0.08) & (S <= 0.58) & (V >= 0.38)
    is_face_neck = (Z >= 0.96) & (Z <= 1.24) & (Y < 0.05) & (np.abs(X) < 0.16)
    is_hands = (Z >= 0.85) & (Z <= 1.05) & (np.abs(X) > 0.38)
    is_knees = (Z >= 0.25) & (Z <= 0.44) & (Y < -0.02)
    zones[is_skin_hue & (is_face_neck | is_hands | is_knees)] = ZONE_PIEL

    # 6. Ojos grandes castaños (esclerótica blanca + iris dentro de la región ocular frontal)
    in_eye_box = (Z >= 1.06) & (Z <= 1.175) & (np.abs(X) < 0.115) & (Y < -0.055)
    is_sclera = in_eye_box & (V > 0.60) & (S < 0.22) & (zones != ZONE_PIEL)
    zones[is_sclera] = ZONE_SCLERA
    is_iris = in_eye_box & (V >= 0.05) & (V <= 0.60) & (S >= 0.14) & ((H <= 0.14) | (H >= 0.92))
    zones[is_iris] = ZONE_OJOS

    return zones


# ---------------------------------------------------------------------------
# 1. Preparación del Chico (Sky Explorer Hero) + Alias de acciones de granja
# ---------------------------------------------------------------------------

def ensure_farm_actions(arm_obj):
    """Asegura acciones idle/walk/run + swing/water/plant/hurt/wave y las registra en NLA."""
    alias_map = {
        "swing": "slash_in",
        "water": "cast",
        "plant": "slash_out",
        "wave": "win",
        "hurt": "fall",
    }
    for target_name, src_name in alias_map.items():
        if target_name not in bpy.data.actions and src_name in bpy.data.actions:
            act = bpy.data.actions[src_name].copy()
            act.name = target_name
            act.use_fake_user = True

    # Garantizar NLA tracks para que glTF exporte TODAS las animaciones requeridas
    keep_actions = [
        "idle", "walk", "run", "jump", "fall", "land", "win",
        "swing", "water", "plant", "wave", "hurt",
    ]
    if arm_obj.animation_data is None:
        arm_obj.animation_data_create()
    # Limpiar tracks previos duplicados
    for tr in list(arm_obj.animation_data.nla_tracks):
        arm_obj.animation_data.nla_tracks.remove(tr)

    for act_name in keep_actions:
        if act_name in bpy.data.actions:
            act = bpy.data.actions[act_name]
            tr = arm_obj.animation_data.nla_tracks.new()
            tr.name = act_name
            start_f = int(act.frame_range[0])
            tr.strips.new(act_name, start_f, act)

    if "idle" in bpy.data.actions:
        arm_obj.animation_data.action = bpy.data.actions["idle"]


def prepare_male_hero():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=SKY_HERO_GLB)

    for o in list(bpy.data.objects):
        if o.name == "Icosphere":
            bpy.data.objects.remove(o, do_unlink=True)

    arm = [o for o in bpy.data.objects if o.type == "ARMATURE"][0]
    mesh_obj = [o for o in bpy.data.objects if o.type == "MESH"][0]
    arm.name = "Armature_Hero"
    mesh_obj.name = "Hero_Hombre"

    # Medir altura real en REST y escalar limpio a 1.40 m
    arm.data.pose_position = "REST"
    bpy.context.view_layer.update()
    deps = bpy.context.evaluated_depsgraph_get()
    ev = mesh_obj.evaluated_get(deps)
    me = ev.to_mesh()
    zs = [(mesh_obj.matrix_world @ v.co).z for v in me.vertices]
    ev.to_mesh_clear()
    cur_h = max(zs) - min(zs)
    factor = TARGET_HEIGHT / cur_h
    arm.scale = (arm.scale.x * factor, arm.scale.y * factor, arm.scale.z * factor)
    bpy.context.view_layer.update()

    # Hornear máscara de zonas UV (1024x1024) en pose REST
    pos_map = bake_world_pos_uv(mesh_obj, res=MASK_RES)
    base_img = get_basecolor_image(mesh_obj)
    rgb_map = image_to_numpy_resized(base_img, MASK_RES)[..., :3]
    zones = classify_male_zones(pos_map, rgb_map)
    save_mask_png(zones, OUT_MALE_MASK)

    # Añadir alias de animaciones de granja y volver a POSE
    ensure_farm_actions(arm)
    arm.data.pose_position = "POSE"
    bpy.context.view_layer.update()

    # Exportar hero_hombre.glb listo para Raíces del Valle
    os.makedirs(RAICES_BASE_DIR, exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    arm.select_set(True)
    mesh_obj.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.export_scene.gltf(
        filepath=OUT_MALE_GLB,
        export_format="GLB",
        use_selection=True,
        export_animations=True,
        export_nla_strips=True,
        export_skins=True,
        export_yup=True,
    )
    print(f"Exportado Chico: {OUT_MALE_GLB}")
    return arm, mesh_obj


# ---------------------------------------------------------------------------
# 2. Preparación de la Chica (Tripo 918k -> 11.5k tris + mismo Rig Mixamo + animaciones)
# ---------------------------------------------------------------------------

def measure_girl_landmarks(girl_obj):
    """Mide exactamente hombros, brazos, caderas, rodillas, tobillos y cuello de la chica."""
    verts = [girl_obj.matrix_world @ v.co for v in girl_obj.data.vertices]

    def slice_stats(z0, z1, x_lo=-9.0, x_hi=9.0):
        pts = [p for p in verts if z0 <= p.z <= z1 and x_lo <= p.x <= x_hi]
        if not pts:
            return Vector((0.0, 0.0, 0.5 * (z0 + z1)))
        return Vector((
            sum(p.x for p in pts) / len(pts),
            sum(p.y for p in pts) / len(pts),
            sum(p.z for p in pts) / len(pts),
        ))

    # Brazo izquierdo (+X): medir centro Z/Y de los vértices del brazo en X=[0.24..0.52]
    arm_pts = [p for p in verts if p.x > 0.24 and p.z > 0.70]
    arm_z = sum(p.z for p in arm_pts) / len(arm_pts)
    arm_y = sum(p.y for p in arm_pts) / len(arm_pts)
    arm_max_x = max(p.x for p in arm_pts)

    # Pierna izquierda (+X): medir centro X/Y en muslo (0.40), rodilla (0.32), tobillo (0.14)
    leg_hip = slice_stats(0.50, 0.62, 0.01, 0.25)
    leg_knee = slice_stats(0.30, 0.38, 0.01, 0.25)
    leg_ankle = slice_stats(0.11, 0.17, 0.01, 0.25)
    foot_pts = [p for p in verts if p.z < 0.06 and p.x > 0.01]
    foot_front_y = min(p.y for p in foot_pts) if foot_pts else -0.14

    # Cuello (donde X es más estrecho entre Z=0.92 y 1.08)
    best_neck_z = 0.99
    min_w = 99.0
    for iz in range(92, 108):
        z = iz * 0.01
        xs = [abs(p.x) for p in verts if abs(p.z - z) < 0.012 and abs(p.x) < 0.20]
        if xs:
            w = max(xs)
            if w < min_w:
                min_w = w
                best_neck_z = z

    print(
        f"GIRL_LANDMARKS: arm_z={arm_z:.3f}, arm_y={arm_y:.3f}, arm_max_x={arm_max_x:.3f}, "
        f"neck_z={best_neck_z:.3f}, leg_x={leg_knee.x:.3f}, foot_front_y={foot_front_y:.3f}"
    )
    return {
        "arm_z": arm_z,
        "arm_y": arm_y,
        "arm_max_x": arm_max_x,
        "neck_z": best_neck_z,
        "leg_x": leg_knee.x,
        "leg_y": leg_knee.y,
        "ankle_y": leg_ankle.y,
        "foot_front_y": foot_front_y,
    }


def fit_mixamo_armature_to_girl(arm_obj, lm):
    """
    Ajusta suavemente los huesos Mixamo (en espacio local del Armature, teniendo en cuenta
    su escala 87.5) para que encajen al milímetro dentro de la silueta de la chica,
    conservando la jerarquía y ejes Mixamo para que las 20 animaciones funcionen perfecto.
    """
    arm_obj.data.pose_position = "REST"
    bpy.context.view_layer.update()
    inv_mat = arm_obj.matrix_world.inverted()

    bpy.ops.object.select_all(action="DESELECT")
    arm_obj.select_set(True)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm_obj.data.edit_bones

    def w2l(vec):
        return inv_mat @ Vector(vec)

    def set_bone_w(name, head_w=None, tail_w=None):
        if name not in eb:
            return
        b = eb[name]
        if head_w is not None:
            b.head = w2l(head_w)
        if tail_w is not None:
            b.tail = w2l(tail_w)

    az = lm["arm_z"]
    ay = lm["arm_y"]
    ax_max = lm["arm_max_x"]
    nz = lm["neck_z"]
    lx = max(0.068, lm["leg_x"])
    ly = lm["leg_y"]
    anky = lm["ankle_y"]
    fy = lm["foot_front_y"]

    # Columna y cabeza
    set_bone_w("mixamorig_Hips", (0.0, ly, 0.62), (0.0, ly, 0.72))
    set_bone_w("mixamorig_Spine", (0.0, ly, 0.72), (0.0, ly, 0.80))
    set_bone_w("mixamorig_Spine1", (0.0, ly, 0.80), (0.0, ly, 0.88))
    set_bone_w("mixamorig_Spine2", (0.0, ly, 0.88), (0.0, ly, nz - 0.02))
    set_bone_w("mixamorig_Neck", (0.0, ly, nz - 0.02), (0.0, ly, nz + 0.04))
    set_bone_w("mixamorig_Head", (0.0, ly, nz + 0.04), (0.0, ly, 1.34))
    set_bone_w("mixamorig_HeadTop_End", (0.0, ly, 1.34), (0.0, ly, 1.40))

    # Brazos y manos simétricos (Left = +X, Right = -X)
    sh_x = 0.045
    arm_x = 0.135
    elbow_x = 0.275
    wrist_x = min(0.455, ax_max - 0.115)
    hand_end_x = min(0.525, ax_max - 0.035)
    for side, sign in (("Left", 1.0), ("Right", -1.0)):
        set_bone_w(f"mixamorig_{side}Shoulder", (sh_x * sign, ay, az), (arm_x * sign, ay, az))
        set_bone_w(f"mixamorig_{side}Arm", (arm_x * sign, ay, az), (elbow_x * sign, ay, az))
        set_bone_w(f"mixamorig_{side}ForeArm", (elbow_x * sign, ay, az), (wrist_x * sign, ay, az))
        set_bone_w(f"mixamorig_{side}Hand", (wrist_x * sign, ay, az), (hand_end_x * sign, ay, az))

        # Ajustar dedos si existen para que queden dentro de la palma
        for finger in ("Thumb", "Index", "Middle", "Ring", "Pinky"):
            for seg in ("1", "2", "3", "4"):
                bname = f"mixamorig_{side}Hand{finger}{seg}"
                if bname in eb:
                    b = eb[bname]
                    # Acercar proporcionalmente a la muñeca real
                    bh = arm_obj.matrix_world @ b.head
                    bt = arm_obj.matrix_world @ b.tail
                    shift = Vector(((wrist_x * sign) - (0.445 * sign), ay - 0.007, az - 0.922))
                    b.head = w2l(bh + shift)
                    b.tail = w2l(bt + shift)

        # Piernas y pies
        set_bone_w(f"mixamorig_{side}UpLeg", (lx * sign, ly, 0.59), (lx * sign, ly, 0.34))
        set_bone_w(f"mixamorig_{side}Leg", (lx * sign, ly, 0.34), (lx * sign, anky, 0.12))
        set_bone_w(f"mixamorig_{side}Foot", (lx * sign, anky, 0.12), (lx * sign, fy + 0.05, 0.03))
        set_bone_w(f"mixamorig_{side}ToeBase", (lx * sign, fy + 0.05, 0.03), (lx * sign, fy, 0.02))
        set_bone_w(f"mixamorig_{side}Toe_End", (lx * sign, fy, 0.02), (lx * sign, fy - 0.03, 0.02))

    bpy.ops.object.mode_set(mode="OBJECT")
    bpy.context.view_layer.update()


def prepare_female_hero(male_arm_template):
    """Importa a la chica de Tripo, decima 918k -> 11.5k tris, la riggea y exporta."""
    # Clonar la armadura del chico (mismo rig Mixamo + todas las animaciones)
    arm_f = male_arm_template.copy()
    arm_f.data = male_arm_template.data.copy()
    arm_f.name = "Armature_Hero_Mujer"
    bpy.context.scene.collection.objects.link(arm_f)

    # Importar GLB de la chica
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=TRIPO_GIRL_GLB)
    after = set(bpy.data.objects)
    new_objs = list(after - before)
    mesh_objs = [o for o in new_objs if o.type == "MESH"]
    empties = [o for o in new_objs if o.type != "MESH"]

    bpy.ops.object.select_all(action="DESELECT")
    for o in mesh_objs:
        mw = o.matrix_world.copy()
        o.parent = None
        o.matrix_world = mw
        o.select_set(True)
    bpy.context.view_layer.objects.active = mesh_objs[0]
    if len(mesh_objs) > 1:
        bpy.ops.object.join()
    girl_obj = bpy.context.active_object
    girl_obj.name = "Hero_Mujer"
    for e in empties:
        bpy.data.objects.remove(e, do_unlink=True)

    girl_obj.rotation_mode = "XYZ"
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    # Normalizar a 1.40 m sobre Z=0 centrado en X=0, Y=0
    verts = [v.co for v in girl_obj.data.vertices]
    min_z = min(v.z for v in verts)
    max_z = max(v.z for v in verts)
    scale = TARGET_HEIGHT / (max_z - min_z)
    cx = 0.5 * (min(v.x for v in verts) + max(v.x for v in verts))
    # Centrar Y por torso
    torso_ys = [v.y for v in verts if 0.55 <= (v.z - min_z) * scale <= 1.00 and abs(v.x - cx) * scale < 0.18]
    cy = 0.5 * (min(torso_ys) + max(torso_ys))
    for v in girl_obj.data.vertices:
        v.co = Vector(((v.co.x - cx) * scale, (v.co.y - cy) * scale, (v.co.z - min_z) * scale))
    girl_obj.data.update()

    # 1. Soldar costuras UV abiertas ANTES de decimar (evita grietas y fragmentos al animar)
    bm_clean = bmesh.new()
    bm_clean.from_mesh(girl_obj.data)
    bmesh.ops.remove_doubles(bm_clean, verts=bm_clean.verts, dist=0.0005)
    bmesh.ops.recalc_face_normals(bm_clean, faces=bm_clean.faces)
    bm_clean.to_mesh(girl_obj.data)
    bm_clean.free()
    girl_obj.data.validate(verbose=False)

    # 2. Decimate limpio de ~918k tris -> ~16,000 tris conservando UVs 2K intactos
    girl_obj.data.calc_loop_triangles()
    cur_tris = len(girl_obj.data.loop_triangles)
    target_f = 16000
    ratio = max(0.005, min(1.0, target_f / float(cur_tris)))
    dec = girl_obj.modifiers.new(name="DecimateGame", type="DECIMATE")
    dec.decimate_type = "COLLAPSE"
    dec.ratio = ratio
    bpy.ops.object.select_all(action="DESELECT")
    girl_obj.select_set(True)
    bpy.context.view_layer.objects.active = girl_obj
    bpy.ops.object.modifier_apply(modifier="DecimateGame")

    # 3. Eliminar islas diminutas flotantes (< 25 caras) y recalcular normales
    bm_post = bmesh.new()
    bm_post.from_mesh(girl_obj.data)
    bmesh.ops.remove_doubles(bm_post, verts=bm_post.verts, dist=0.0004)
    visited = set()
    tiny_faces = []
    for f in bm_post.faces:
        if f in visited:
            continue
        comp = []
        stack = [f]
        visited.add(f)
        while stack:
            cur = stack.pop()
            comp.append(cur)
            for e in cur.edges:
                for lf in e.link_faces:
                    if lf not in visited:
                        visited.add(lf)
                        stack.append(lf)
        if len(comp) < 25:
            tiny_faces.extend(comp)
    if tiny_faces:
        bmesh.ops.delete(bm_post, geom=tiny_faces, context="FACES")
    bmesh.ops.recalc_face_normals(bm_post, faces=bm_post.faces)
    bm_post.to_mesh(girl_obj.data)
    bm_post.free()
    girl_obj.data.validate(verbose=False)
    set_smooth_shading(girl_obj.data)

    girl_obj.data.calc_loop_triangles()
    print(f"Hero_Mujer optimizada y soldada: {cur_tris} -> {len(girl_obj.data.loop_triangles)} tris (descartadas {len(tiny_faces)} caras sueltas)")

    # Hornear máscara de zonas UV (1024x1024)
    pos_map = bake_world_pos_uv(girl_obj, res=MASK_RES)
    base_img = get_basecolor_image(girl_obj)
    rgb_map = image_to_numpy_resized(base_img, MASK_RES)[..., :3]
    zones = classify_female_zones(pos_map, rgb_map)
    save_mask_png(zones, OUT_FEMALE_MASK)

    # Ajustar huesos Mixamo a las articulaciones reales de la chica y vincular con Automatic Weights
    lm = measure_girl_landmarks(girl_obj)
    fit_mixamo_armature_to_girl(arm_f, lm)

    bpy.ops.object.select_all(action="DESELECT")
    girl_obj.select_set(True)
    arm_f.select_set(True)
    bpy.context.view_layer.objects.active = arm_f
    bpy.ops.object.parent_set(type="ARMATURE_AUTO")

    # Garantizar que NINGÚN vértice quede sin peso (ej. puntas de pelo o correas de mochila)
    deform_bones = [
        (b.name, arm_f.matrix_world @ b.head_local, arm_f.matrix_world @ b.tail_local)
        for b in arm_f.data.bones
        if b.use_deform
    ]
    fixed_unweighted = 0
    for v in girl_obj.data.vertices:
        total_w = sum(g.weight for g in v.groups)
        if total_w < 0.01:
            p = girl_obj.matrix_world @ v.co
            best_b = None
            best_d = 1e9
            for bname, bh, bt in deform_bones:
                ab = bt - bh
                ab_len2 = ab.length_squared
                t = 0.0 if ab_len2 < 1e-8 else max(0.0, min(1.0, (p - bh).dot(ab) / ab_len2))
                closest = bh + ab * t
                d = (p - closest).length
                if d < best_d:
                    best_d = d
                    best_b = bname
            if best_b:
                vg = girl_obj.vertex_groups.get(best_b) or girl_obj.vertex_groups.new(name=best_b)
                vg.add([v.index], 1.0, "REPLACE")
                fixed_unweighted += 1
    if fixed_unweighted:
        print(f"Hero_Mujer: asignado hueso más cercano a {fixed_unweighted} vértices sin peso.")

    # Registrar las mismas animaciones en NLA y activar POSE
    ensure_farm_actions(arm_f)
    arm_f.data.pose_position = "POSE"
    bpy.context.view_layer.update()

    # Exportar hero_mujer.glb listo para Raíces del Valle
    bpy.ops.object.select_all(action="DESELECT")
    arm_f.select_set(True)
    girl_obj.select_set(True)
    bpy.context.view_layer.objects.active = arm_f
    bpy.ops.export_scene.gltf(
        filepath=OUT_FEMALE_GLB,
        export_format="GLB",
        use_selection=True,
        export_animations=True,
        export_nla_strips=True,
        export_skins=True,
        export_yup=True,
    )
    print(f"Exportada Chica: {OUT_FEMALE_GLB}")
    return arm_f, girl_obj


# ---------------------------------------------------------------------------
# 3. Renders de verificación en Cycles (Pose animada + Prueba de Recolor)
# ---------------------------------------------------------------------------

def apply_recolor_preview_texture(mesh_obj, mask_path, zone_colors, name_tag):
    """Aplica la misma lógica HSV que el shader de Godot para previsualizar el recolor en Blender."""
    base_img = get_basecolor_image(mesh_obj)
    w, h = base_img.size[0], base_img.size[1]
    buf = np.empty(w * h * 4, dtype=np.float32)
    base_img.pixels.foreach_get(buf)
    rgba = buf.reshape((h, w, 4)).copy()

    mask_img = bpy.data.images.load(mask_path, check_existing=False)
    mask_arr = image_to_numpy_resized(mask_img, w)[..., 0]
    bpy.data.images.remove(mask_img)
    z_ids = np.round(mask_arr * 8.0).astype(np.int32)

    orig_hsv = rgb_to_hsv_np(rgba[..., :3])

    for z_id, (target_rgb, strength_s, val_bias) in zone_colors.items():
        m = z_ids == z_id
        if not np.any(m):
            continue
        t_hsv = rgb_to_hsv_np(np.array(target_rgb, dtype=np.float32))
        nh = np.full(orig_hsv[m, 0].shape, t_hsv[0], dtype=np.float32)
        ns = np.clip(orig_hsv[m, 1] * (1.0 - strength_s) + t_hsv[1] * strength_s, 0.0, 1.0)
        # Conservar el sombreado hand-painted original modulando suavemente el brillo
        nv = np.clip(orig_hsv[m, 2] * (1.0 - val_bias) + (orig_hsv[m, 2] * (0.45 + 0.95 * t_hsv[2])) * val_bias, 0.0, 1.0)
        rgba[m, :3] = hsv_to_rgb_np(np.stack([nh, ns, nv], axis=-1))

    out_img = bpy.data.images.new(f"_Recolor_{name_tag}", width=w, height=h, alpha=True)
    out_img.pixels.foreach_set(np.clip(rgba, 0.0, 1.0).ravel())

    mat_copy = mesh_obj.data.materials[0].copy()
    for node in mat_copy.node_tree.nodes:
        if node.type == "TEX_IMAGE" and node.image == base_img:
            node.image = out_img
    mesh_obj.data.materials[0] = mat_copy


def render_verification_previews(arm_m, mesh_m, arm_f, mesh_f):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 32
    if hasattr(scene.cycles, "use_denoising"):
        scene.cycles.use_denoising = True
    scene.render.resolution_x = 1280
    scene.render.resolution_y = 720
    scene.render.image_settings.file_format = "PNG"
    try:
        scene.view_settings.view_transform = "AgX"
        scene.view_settings.look = "AgX - Medium High Contrast"
    except Exception:
        pass

    if scene.world is None:
        scene.world = bpy.data.worlds.new("StudioWorld")
    ensure_nodes(scene.world)
    bg = scene.world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.76, 0.74, 0.70, 1.0)
        bg.inputs[1].default_value = 0.55

    bpy.ops.mesh.primitive_plane_add(size=14.0, location=(0.0, 0.0, -0.002))
    floor = bpy.context.active_object
    mat_fl = bpy.data.materials.new("_FloorMat")
    ensure_nodes(mat_fl)
    bsdf = mat_fl.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = (0.76, 0.74, 0.69, 1.0)
        bsdf.inputs["Roughness"].default_value = 0.88
    floor.data.materials.append(mat_fl)

    for name, loc, energy, color in (
        ("_Key", (2.0, -2.8, 2.7), 240.0, (1.0, 0.96, 0.90)),
        ("_Fill", (-2.4, -1.8, 1.8), 90.0, (0.88, 0.94, 1.0)),
        ("_Rim", (0.0, 2.4, 2.3), 130.0, (1.0, 0.98, 0.92)),
    ):
        ld = bpy.data.lights.new(name, "AREA")
        ld.energy = energy
        ld.color = color
        ld.size = 2.2
        lo = bpy.data.objects.new(name, ld)
        scene.collection.objects.link(lo)
        lo.location = Vector(loc)
        lo.rotation_euler = (Vector((0.0, 0.0, 0.72)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()

    cam_d = bpy.data.cameras.new("_CamPrev")
    cam_d.lens = 48.0
    cam_o = bpy.data.objects.new("_CamPrev", cam_d)
    scene.collection.objects.link(cam_o)
    cam_loc = Vector((0.35, -3.70, 0.92))
    cam_o.location = cam_loc
    cam_o.rotation_euler = (Vector((0.0, 0.0, 0.70)) - cam_loc).to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam_o

    # --- CAPTURA 1: Ambos en pose animada 'idle' lado a lado (colores originales) ---
    arm_m.location.x = -0.52
    arm_f.location.x = 0.52
    if "idle" in bpy.data.actions:
        arm_m.animation_data.action = bpy.data.actions["idle"]
        arm_f.animation_data.action = bpy.data.actions["idle"]
    scene.frame_set(10)
    bpy.context.view_layer.update()
    scene.render.filepath = os.path.join(PREVIEW_DIR, "raices_heroes_posed.png")
    bpy.ops.render.render(write_still=True)

    # --- CAPTURA 2: Personalización de colores (pelo, ojos, ropa, botas) en pose 'walk' ---
    if "walk" in bpy.data.actions:
        arm_m.animation_data.action = bpy.data.actions["walk"]
        arm_f.animation_data.action = bpy.data.actions["walk"]
    scene.frame_set(8)
    bpy.context.view_layer.update()

    apply_recolor_preview_texture(
        mesh_m,
        OUT_MALE_MASK,
        {
            ZONE_PELO: ((0.38, 0.22, 0.12), 0.92, 0.70),    # Pelo castaño granjero
            ZONE_OJOS: ((0.18, 0.62, 0.28), 0.95, 0.40),    # Ojos verde esmeralda
            ZONE_ROPA1: ((0.24, 0.52, 0.30), 0.85, 0.35),   # Camisa verde bosque
            ZONE_ROPA2: ((0.76, 0.24, 0.18), 0.70, 0.20),   # Pañuelo / pantalón cálido
        },
        "MaleVar",
    )
    apply_recolor_preview_texture(
        mesh_f,
        OUT_FEMALE_MASK,
        {
            ZONE_PELO: ((0.68, 0.34, 0.14), 0.92, 0.55),    # Pelo pelirrojo/miel
            ZONE_OJOS: ((0.20, 0.50, 0.82), 0.95, 0.45),    # Ojos azul cielo
            ZONE_ROPA1: ((0.26, 0.48, 0.76), 0.88, 0.35),   # Chamarra azul mezclilla
            ZONE_ROPA2: ((0.58, 0.36, 0.22), 0.85, 0.35),   # Falda café tierra
            ZONE_CALZADO: ((0.42, 0.22, 0.14), 0.85, 0.55), # Botas cuero café
        },
        "FemaleVar",
    )
    scene.render.filepath = os.path.join(PREVIEW_DIR, "raices_heroes_recolor.png")
    bpy.ops.render.render(write_still=True)
    print("Renders de verificación completados.")


def main():
    arm_m, mesh_m = prepare_male_hero()
    arm_f, mesh_f = prepare_female_hero(arm_m)

    # Guardar archivo maestro .blend limpio antes de añadir luces/cámaras temporales
    arm_m.location.x = -0.55
    arm_f.location.x = 0.55
    bpy.ops.wm.save_as_mainfile(filepath=OUT_MASTER_BLEND)
    print(f"Master .blend guardado en: {OUT_MASTER_BLEND}")

    render_verification_previews(arm_m, mesh_m, arm_f, mesh_f)


if __name__ == "__main__":
    main()

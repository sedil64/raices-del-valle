"""
Generador en Blender de la Casa Inicial estilizada para Raíces del Valle
Estilo: Harvest Moon / Story of Seasons (cabaña acogedora con entramado de madera,
cimiento de piedra, tejado de tejas de terracota con buhardilla, porche cubierto,
chimenea de piedra, ventanas con contraventanas y jardineras con flores, farol,
pila de leña, barril y piedras de camino).

Salidas:
- /home/dilan/Documentos/godot/raices-del-valle/assets/edificios/casa_inicial.glb
- /home/dilan/Documentos/godot/blender/casa_inicial.blend
- Capturas de verificación (día y atardecer) en el directorio de artefactos.
"""

import math
import os
import random
import bpy
import bmesh
import numpy as np
from mathutils import Vector, Matrix

OUT_DIR = "/home/dilan/Documentos/godot/raices-del-valle/assets/edificios"
TEX_DIR = os.path.join(OUT_DIR, "texturas")
OUT_GLB = os.path.join(OUT_DIR, "casa_inicial.glb")
OUT_BLEND = "/home/dilan/Documentos/godot/blender/casa_inicial.blend"
PREVIEW_DIR = "/home/dilan/.gemini/antigravity/brain/b20d55ad-5bba-4735-ac12-f65071cc509f"


# ---------------------------------------------------------------------------
# Utilidades Blender 3.6 - 5.x y generación de texturas estilizadas hand-painted
# ---------------------------------------------------------------------------

def ensure_nodes(datablock):
    if bpy.app.version < (5, 0, 0) and hasattr(datablock, "use_nodes"):
        datablock.use_nodes = True


def save_np_png(arr_rgb: np.ndarray, filepath: str, img_name: str):
    os.makedirs(os.path.dirname(filepath), exist_ok=True)
    h, w, c = arr_rgb.shape
    if c == 3:
        rgba = np.concatenate([arr_rgb, np.ones((h, w, 1), dtype=np.float32)], axis=-1)
    else:
        rgba = arr_rgb
    if img_name in bpy.data.images:
        bpy.data.images.remove(bpy.data.images[img_name])
    img = bpy.data.images.new(img_name, width=w, height=h, alpha=False)
    buf = np.ascontiguousarray(np.clip(rgba, 0.0, 1.0), dtype=np.float32).ravel()
    img.pixels.foreach_set(buf)
    img.filepath_raw = filepath
    img.file_format = "PNG"
    img.save()
    return filepath


def value_noise_2d(h, w, cells_y, cells_x, seed=1):
    rng = np.random.default_rng(seed)
    grid = rng.random((cells_y + 1, cells_x + 1), dtype=np.float32)
    grid[-1, :] = grid[0, :]
    grid[:, -1] = grid[:, 0]
    ys = np.linspace(0, cells_y, h, endpoint=False, dtype=np.float32)
    xs = np.linspace(0, cells_x, w, endpoint=False, dtype=np.float32)
    yi = np.floor(ys).astype(np.int32)
    xi = np.floor(xs).astype(np.int32)
    yf = (ys - yi)[:, None]
    xf = (xs - xi)[None, :]
    sy = yf * yf * (3.0 - 2.0 * yf)
    sx = xf * xf * (3.0 - 2.0 * xf)
    v00 = grid[yi[:, None], xi[None, :]]
    v10 = grid[yi[:, None], (xi + 1)[None, :]]
    v01 = grid[(yi + 1)[:, None], xi[None, :]]
    v11 = grid[(yi + 1)[:, None], (xi + 1)[None, :]]
    return (v00 * (1 - sx) + v10 * sx) * (1 - sy) + (v01 * (1 - sx) + v11 * sx) * sy


def generate_cottage_textures():
    """Genera 4 texturas tileables suaves estilo hand-painted para la cabaña."""
    os.makedirs(TEX_DIR, exist_ok=True)
    res = 512

    # 1. Estuco crema cálido con pinceladas suaves
    n1 = value_noise_2d(res, res, 8, 8, seed=11)
    n2 = value_noise_2d(res, res, 24, 24, seed=12)
    n3 = value_noise_2d(res, res, 64, 64, seed=13)
    stucco = 0.55 * n1 + 0.30 * n2 + 0.15 * n3
    base_stucco = np.array([0.92, 0.85, 0.72], dtype=np.float32)
    warm_shade = np.array([0.80, 0.71, 0.57], dtype=np.float32)
    stucco_rgb = warm_shade + (base_stucco - warm_shade) * stucco[..., None]
    p_stucco = save_np_png(stucco_rgb, os.path.join(TEX_DIR, "casa_estuco.png"), "Tex_Casa_Estuco")

    # 2. Madera cálida con veta suave y tablones
    w1 = value_noise_2d(res, res, 4, 32, seed=21)
    w2 = value_noise_2d(res, res, 12, 96, seed=22)
    grain = 0.65 * w1 + 0.35 * w2
    # Líneas sutiles de tablones (6 tablas horizontales)
    ys = np.linspace(0.0, 6.0, res, endpoint=False, dtype=np.float32)[:, None]
    plank_seam = np.minimum(ys % 1.0, 1.0 - (ys % 1.0))
    seam_mask = np.clip(plank_seam / 0.04, 0.0, 1.0)
    wood_dark = np.array([0.36, 0.22, 0.12], dtype=np.float32)
    wood_light = np.array([0.56, 0.37, 0.21], dtype=np.float32)
    wood_rgb = (wood_dark + (wood_light - wood_dark) * grain[..., None]) * (0.68 + 0.32 * seam_mask[..., None])
    p_wood = save_np_png(wood_rgb, os.path.join(TEX_DIR, "casa_madera.png"), "Tex_Casa_Madera")

    # 3. Tejas de terracota estilizadas en escamas con variación cálida por teja
    rows, cols = 8, 8
    y_idx = np.linspace(0.0, rows, res, endpoint=False, dtype=np.float32)[:, None]
    x_idx = np.linspace(0.0, cols, res, endpoint=False, dtype=np.float32)[None, :]
    row_i = np.floor(y_idx).astype(np.int32)
    x_shift = (x_idx + (row_i % 2) * 0.5) % cols
    col_i = np.floor(x_shift).astype(np.int32)
    u = x_shift % 1.0
    v = y_idx % 1.0

    # Variación de tono por teja individual
    rng = np.random.default_rng(33)
    tile_tone = rng.uniform(0.84, 1.12, size=(rows, cols)).astype(np.float32)
    tone_map = tile_tone[row_i % rows, col_i % cols]
    # Sombra suave bajo cada hilera y entre tejas
    edge_x = np.clip(np.minimum(u, 1.0 - u) / 0.07, 0.0, 1.0)
    shade_v = 0.72 + 0.32 * v
    shingle_n = value_noise_2d(res, res, 32, 32, seed=34)
    terra_base = np.array([0.74, 0.30, 0.19], dtype=np.float32)
    terra_rgb = terra_base * (tone_map * shade_v * (0.76 + 0.24 * edge_x) * (0.90 + 0.18 * shingle_n))[..., None]
    p_roof = save_np_png(terra_rgb, os.path.join(TEX_DIR, "casa_tejas.png"), "Tex_Casa_Tejas")

    # 4. Piedra rústica cálida
    s1 = value_noise_2d(res, res, 10, 10, seed=41)
    s2 = value_noise_2d(res, res, 32, 32, seed=42)
    stone_v = 0.60 * s1 + 0.40 * s2
    st_dark = np.array([0.44, 0.41, 0.38], dtype=np.float32)
    st_light = np.array([0.66, 0.62, 0.56], dtype=np.float32)
    stone_rgb = st_dark + (st_light - st_dark) * stone_v[..., None]
    p_stone = save_np_png(stone_rgb, os.path.join(TEX_DIR, "casa_piedra.png"), "Tex_Casa_Piedra")

    return p_stucco, p_wood, p_roof, p_stone


def make_textured_material(name, tex_path, tint=(1.0, 1.0, 1.0), roughness=0.85, metallic=0.0):
    mat = bpy.data.materials.new(name=name)
    ensure_nodes(mat)
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    tex = nt.nodes.new("ShaderNodeTexImage")
    img = bpy.data.images.load(tex_path, check_existing=True)
    img.pack()
    tex.image = img

    bsdf.inputs["Roughness"].default_value = roughness
    if "Metallic" in bsdf.inputs:
        bsdf.inputs["Metallic"].default_value = metallic

    if tint != (1.0, 1.0, 1.0):
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.blend_type = "MULTIPLY"
        mix.inputs[0].default_value = 1.0
        mix.inputs[7].default_value = (tint[0], tint[1], tint[2], 1.0)
        nt.links.new(tex.outputs["Color"], mix.inputs[6])
        nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])
    else:
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])

    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def make_solid_material(name, rgba, roughness=0.75, metallic=0.0, emission_rgba=None, emission_strength=0.0):
    mat = bpy.data.materials.new(name=name)
    ensure_nodes(mat)
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = rgba
        bsdf.inputs["Roughness"].default_value = roughness
        if "Metallic" in bsdf.inputs:
            bsdf.inputs["Metallic"].default_value = metallic
        if emission_rgba is not None and "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = emission_rgba
            bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


# ---------------------------------------------------------------------------
# Helpers de geometría con UVs limpios por proyección cúbica automática
# ---------------------------------------------------------------------------

def assign_box_uvs(bm, scale=0.65):
    uv_layer = bm.loops.layers.uv.verify()
    for f in bm.faces:
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in f.loops:
            co = loop.vert.co
            if az >= ax and az >= ay:
                u, v = co.x * scale, co.y * scale
            elif ax >= ay:
                u, v = co.y * scale, co.z * scale
            else:
                u, v = co.x * scale, co.z * scale
            loop[uv_layer].uv = (u, v)


def add_box(bm, center, size, rot_euler=(0.0, 0.0, 0.0), mat_idx=0, bevel=0.0):
    mat_rot = Matrix.Identity(4)
    if rot_euler != (0.0, 0.0, 0.0):
        mat_rot = (
            Matrix.Rotation(rot_euler[2], 4, "Z")
            @ Matrix.Rotation(rot_euler[1], 4, "Y")
            @ Matrix.Rotation(rot_euler[0], 4, "X")
        )
    mat_scale = Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    mat_xf = Matrix.Translation(Vector(center)) @ mat_rot @ mat_scale
    res = bmesh.ops.create_cube(bm, size=1.0, matrix=mat_xf)
    verts = res["verts"]
    faces = list({f for v in verts for f in v.link_faces})
    for f in faces:
        f.material_index = mat_idx
    if bevel > 0.0:
        edges = list({e for f in faces for e in f.edges})
        bmesh.ops.bevel(bm, geom=edges, offset=bevel, segments=1, affect="EDGES", clamp_overlap=True)
    return verts


def add_cylinder(bm, center, radius_bottom, radius_top, depth, segments=12, rot_euler=(0.0, 0.0, 0.0), mat_idx=0):
    mat_rot = (
        Matrix.Rotation(rot_euler[2], 4, "Z")
        @ Matrix.Rotation(rot_euler[1], 4, "Y")
        @ Matrix.Rotation(rot_euler[0], 4, "X")
    )
    mat_xf = Matrix.Translation(Vector(center)) @ mat_rot
    res = bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=segments,
        radius1=radius_bottom,
        radius2=radius_top,
        depth=depth,
        matrix=mat_xf,
    )
    verts = res["verts"]
    for v in verts:
        for f in v.link_faces:
            f.material_index = mat_idx
    return verts


def add_gable_prism(bm, cx, cy, z_base, width, depth, ridge_h, mat_idx=0):
    """Triángulo prismático a dos aguas (hastiales en ±X, caída hacia frente -Y y fondo +Y)."""
    hx = width * 0.5
    hy = depth * 0.5
    # 6 vértices: frente abajo, atrás abajo, cumbrera arriba (en -hx y +hx)
    v_fl = bm.verts.new(Vector((cx - hx, cy - hy, z_base)))
    v_bl = bm.verts.new(Vector((cx - hx, cy + hy, z_base)))
    v_tl = bm.verts.new(Vector((cx - hx, cy, z_base + ridge_h)))

    v_fr = bm.verts.new(Vector((cx + hx, cy - hy, z_base)))
    v_br = bm.verts.new(Vector((cx + hx, cy + hy, z_base)))
    v_tr = bm.verts.new(Vector((cx + hx, cy, z_base + ridge_h)))

    faces = [
        bm.faces.new((v_fl, v_bl, v_tl)),
        bm.faces.new((v_fr, v_tr, v_br)),
        bm.faces.new((v_fl, v_tl, v_tr, v_fr)),
        bm.faces.new((v_bl, v_br, v_tr, v_tl)),
        bm.faces.new((v_fl, v_fr, v_br, v_bl)),
    ]
    for f in faces:
        f.material_index = mat_idx
    return faces


def add_pitched_roof_with_shingles(bm, cx, cy, z_eave, width, depth, ridge_h, mat_roof, mat_trim, mat_wood_dark, num_rows=6):
    """Tejado a dos aguas con voladizo, hileras escalonadas de tejas, cumbrera y vigas."""
    half_d = depth * 0.5
    slope_len = math.hypot(half_d, ridge_h)
    pitch = math.atan2(ridge_h, half_d)

    # 1. Estructura base del tejado (dos faldones gruesos)
    for side in (-1.0, 1.0):  # -1 = frente (-Y), +1 = atrás (+Y)
        mid_y = cy + side * (half_d * 0.5)
        mid_z = z_eave + ridge_h * 0.5
        ang_x = -side * pitch
        add_box(bm, (cx, mid_y, mid_z), (width, slope_len + 0.16, 0.16), rot_euler=(ang_x, 0.0, 0.0), mat_idx=mat_roof)

        # Hileras de tejas superpuestas estilizadas (dan silueta rica y sombras reales!)
        for r in range(num_rows):
            t0 = (r + 0.45) / num_rows
            sy = cy + side * half_d * (1.0 - t0)
            sz = z_eave + ridge_h * t0 + 0.095
            row_depth = (slope_len / num_rows) * 1.18
            # Pequeña inclinación extra para efecto teja escalonada
            add_box(
                bm,
                (cx, sy, sz),
                (width + 0.04, row_depth, 0.055),
                rot_euler=(ang_x * 0.88, 0.0, 0.0),
                mat_idx=mat_roof,
            )

        # Viguetas de madera bajo el alero frontal y trasero
        n_rafters = 7
        for i in range(n_rafters):
            rx = cx - (width * 0.46) + (width * 0.92) * (i / (n_rafters - 1))
            ry = cy + side * (half_d - 0.12)
            rz = z_eave + 0.02
            add_box(bm, (rx, ry, rz), (0.09, 0.42, 0.10), rot_euler=(ang_x, 0.0, 0.0), mat_idx=mat_wood_dark)

    # 2. Cumbrera (tejas redondeadas arriba) y tapacanes laterales (fascia)
    add_cylinder(
        bm,
        (cx, cy, z_eave + ridge_h + 0.12),
        0.13,
        0.13,
        width + 0.14,
        segments=10,
        rot_euler=(0.0, math.radians(90.0), 0.0),
        mat_idx=mat_trim,
    )
    for x_side in (-1.0, 1.0):
        ex = cx + x_side * (width * 0.5 + 0.02)
        for side in (-1.0, 1.0):
            mid_y = cy + side * (half_d * 0.5)
            mid_z = z_eave + ridge_h * 0.5 + 0.04
            add_box(
                bm,
                (ex, mid_y, mid_z),
                (0.09, slope_len + 0.22, 0.20),
                rot_euler=(-side * pitch, 0.0, 0.0),
                mat_idx=mat_wood_dark,
            )


def add_window_assembly(bm, center, rot_z, mat_frame, mat_shutter, mat_glass, mat_wood, mat_leaf, flower_mats, with_flowerbox=True):
    """Ventana completa con marco, cruceta, cristal brillante, contraventanas y jardinera."""
    rot = Matrix.Rotation(rot_z, 4, "Z")
    c = Vector(center)

    def place_box(local_pos, size, mat_idx, local_rot=(0.0, 0.0, 0.0)):
        wp = c + (rot @ Vector(local_pos))
        add_box(bm, wp, size, rot_euler=(local_rot[0], local_rot[1], local_rot[2] + rot_z), mat_idx=mat_idx)

    # Marco exterior + alféizar (sin caras coplanares para evitar Z-fighting)
    place_box((0.0, -0.046, 0.44), (0.98, 0.115, 0.09), mat_frame)  # Dintel
    place_box((0.0, -0.064, -0.44), (1.04, 0.16, 0.09), mat_frame)  # Alféizar
    place_box((-0.42, -0.040, 0.0), (0.09, 0.105, 0.80), mat_frame) # Jamba izq
    place_box((0.42, -0.040, 0.0), (0.09, 0.105, 0.80), mat_frame)  # Jamba der

    # Cruceta interior (ligero desfase en profundidad entre barra vertical y horizontal)
    place_box((0.0, -0.046, 0.0), (0.055, 0.055, 0.80), mat_frame)
    place_box((0.0, -0.052, 0.04), (0.76, 0.050, 0.055), mat_frame)

    # Cristal (material separado Mat_WindowGlass para iluminarlo de noche!)
    place_box((0.0, -0.022, 0.0), (0.78, 0.03, 0.80), mat_glass)

    # Contraventanas abiertas de madera verde salvia
    for sx in (-1.0, 1.0):
        place_box((sx * 0.64, -0.06, 0.0), (0.34, 0.05, 0.84), mat_shutter)
        # Listones decorativos en contraventana
        for lz in (-0.24, 0.0, 0.24):
            place_box((sx * 0.64, -0.09, lz), (0.30, 0.02, 0.04), mat_frame)

    # Jardinera con tierra, hojitas y florecillas de colores
    if with_flowerbox:
        place_box((0.0, -0.17, -0.58), (0.96, 0.24, 0.20), mat_wood)
        place_box((0.0, -0.17, -0.47), (0.86, 0.18, 0.05), mat_frame)
        rng = random.Random(int((c.x * 13 + c.y * 7) * 100))
        for i in range(6):
            fx = -0.34 + 0.68 * (i / 5.0) + rng.uniform(-0.03, 0.03)
            fy = -0.17 + rng.uniform(-0.05, 0.05)
            # Hojitas verdes
            wp_l = c + (rot @ Vector((fx, fy, -0.41)))
            add_box(bm, wp_l, (0.14, 0.12, 0.09), rot_euler=(0.0, 0.0, rot_z + rng.uniform(-0.5, 0.5)), mat_idx=mat_leaf)
            # Flor de color cálido
            wp_f = c + (rot @ Vector((fx, fy - 0.01, -0.33)))
            f_mat = flower_mats[i % len(flower_mats)]
            add_cylinder(bm, wp_f, 0.055, 0.035, 0.06, segments=7, mat_idx=f_mat)


# ---------------------------------------------------------------------------
# Construcción completa de la Casa Inicial
# ---------------------------------------------------------------------------

def build_cottage():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    p_stucco, p_wood, p_roof, p_stone = generate_cottage_textures()

    # Lista ordenada de materiales (índices exactos)
    mats = [
        make_textured_material("Mat_Stucco", p_stucco, roughness=0.90),                          # 0: Estuco crema
        make_textured_material("Mat_WoodDark", p_wood, tint=(0.62, 0.52, 0.45), roughness=0.82), # 1: Vigas madera oscura
        make_textured_material("Mat_WoodWarm", p_wood, tint=(1.05, 0.92, 0.78), roughness=0.78), # 2: Madera cálida (porche/puerta)
        make_textured_material("Mat_RoofShingles", p_roof, roughness=0.82),                      # 3: Tejas terracota
        make_solid_material("Mat_RoofTrim", (0.58, 0.22, 0.14, 1.0), roughness=0.78),            # 4: Cumbrera terracota
        make_textured_material("Mat_Stone", p_stone, roughness=0.92),                            # 5: Piedra cimiento/chimenea
        make_solid_material("Mat_ShutterSage", (0.34, 0.50, 0.36, 1.0), roughness=0.82),         # 6: Contraventanas salvia
        make_solid_material(                                                                     # 7: Cristal ventana (iluminable en Godot!)
            "Mat_WindowGlass",
            (0.45, 0.66, 0.78, 1.0),
            roughness=0.18,
            metallic=0.1,
            emission_rgba=(1.0, 0.78, 0.38, 1.0),
            emission_strength=0.12,
        ),
        make_solid_material("Mat_MetalIron", (0.18, 0.18, 0.20, 1.0), roughness=0.45, metallic=0.75),  # 8: Hierro forjado
        make_solid_material("Mat_Brass", (0.88, 0.70, 0.26, 1.0), roughness=0.30, metallic=0.85),      # 9: Latón pomo
        make_solid_material(                                                                           # 10: Cristal farol cálido
            "Mat_LanternGlow",
            (1.0, 0.88, 0.55, 1.0),
            roughness=0.20,
            emission_rgba=(1.0, 0.74, 0.30, 1.0),
            emission_strength=2.5,
        ),
        make_solid_material("Mat_LeafGreen", (0.24, 0.50, 0.22, 1.0), roughness=0.85),           # 11: Hojas maceteros
        make_solid_material("Mat_FlowerPink", (0.92, 0.42, 0.50, 1.0), roughness=0.75),          # 12: Flor rosa
        make_solid_material("Mat_FlowerGold", (0.96, 0.78, 0.24, 1.0), roughness=0.75),          # 13: Flor dorada
        make_solid_material("Mat_FlowerLavender", (0.64, 0.48, 0.86, 1.0), roughness=0.75),      # 14: Flor lavanda
    ]

    M_STUCCO, M_WOOD_D, M_WOOD_W, M_ROOF, M_RTRIM, M_STONE = 0, 1, 2, 3, 4, 5
    M_SHUTTER, M_GLASS, M_IRON, M_BRASS, M_LANTERN = 6, 7, 8, 9, 10
    M_LEAF = 11
    FLOWER_MATS = (12, 13, 14)

    bm = bmesh.new()

    # Dimensiones de la casa (frente mirando a -Y -> +Z en Godot)
    W, D, H_WALL = 5.40, 3.80, 2.55
    Z_STONE = 0.52

    # 1. Cimiento de piedra rústica + bloques individuales salientes para silueta orgánica
    add_box(bm, (0.0, 0.0, Z_STONE * 0.5), (W + 0.14, D + 0.14, Z_STONE), mat_idx=M_STONE)
    rng = random.Random(42)
    # Piedras salientes en las 4 esquinas y frente
    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            for layer in range(2):
                add_box(
                    bm,
                    (sx * (W * 0.5 + 0.05), sy * (D * 0.5 + 0.05), 0.14 + layer * 0.24),
                    (0.32 + rng.uniform(-0.03, 0.04), 0.30 + rng.uniform(-0.03, 0.04), 0.22),
                    mat_idx=M_STONE,
                )
    for i in range(9):
        px = -W * 0.44 + (W * 0.88) * (i / 8.0)
        if abs(px) < 1.15:
            continue
        add_box(bm, (px, -D * 0.5 - 0.07, 0.22 + rng.uniform(-0.05, 0.06)), (0.42, 0.10, 0.26), mat_idx=M_STONE)

    # 2. Cuerpo principal de estuco + hastiales triangulares (techo a dos aguas)
    add_box(bm, (0.0, 0.0, Z_STONE + (H_WALL - Z_STONE) * 0.5), (W, D, H_WALL - Z_STONE), mat_idx=M_STUCCO)
    RIDGE_H = 1.85
    add_gable_prism(bm, 0.0, 0.0, H_WALL, W, D, RIDGE_H, mat_idx=M_STUCCO)

    # 3. Entramado de madera (timber framing: esquinas, vigas horizontales y puntales)
    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            add_box(bm, (sx * (W * 0.5 + 0.01), sy * (D * 0.5 + 0.01), Z_STONE + (H_WALL - Z_STONE) * 0.5), (0.18, 0.18, H_WALL - Z_STONE + 0.08), mat_idx=M_WOOD_D)
        # Vigas en hastiales laterales (±X)
        gx = sx * (W * 0.5 + 0.02)
        add_box(bm, (gx, 0.0, H_WALL), (0.14, D + 0.14, 0.16), mat_idx=M_WOOD_D)
        add_box(bm, (gx, 0.0, H_WALL + RIDGE_H * 0.5), (0.12, 0.16, RIDGE_H), mat_idx=M_WOOD_D)
        add_box(bm, (gx, 0.0, H_WALL + RIDGE_H * 0.48), (0.12, D * 0.52, 0.12), mat_idx=M_WOOD_D)
        # Tirantes diagonales en fachada lateral
        for sy in (-1.0, 1.0):
            add_box(bm, (gx, sy * 1.15, H_WALL - 0.45), (0.11, 0.95, 0.11), rot_euler=(sy * math.radians(42.0), 0.0, 0.0), mat_idx=M_WOOD_D)

    # Vigas horizontales superior e inferior en frente y espalda
    for sy in (-1.0, 1.0):
        fy = sy * (D * 0.5 + 0.02)
        add_box(bm, (0.0, fy, Z_STONE + 0.05), (W + 0.16, 0.14, 0.12), mat_idx=M_WOOD_D)
        add_box(bm, (0.0, fy, H_WALL - 0.04), (W + 0.16, 0.14, 0.16), mat_idx=M_WOOD_D)

    # 4. Tejado principal a dos aguas con voladizo generoso y 6 hileras de tejas
    add_pitched_roof_with_shingles(
        bm,
        cx=0.0,
        cy=0.0,
        z_eave=H_WALL - 0.12,
        width=W + 0.95,
        depth=D + 1.05,
        ridge_h=RIDGE_H + 0.18,
        mat_roof=M_ROOF,
        mat_trim=M_RTRIM,
        mat_wood_dark=M_WOOD_D,
        num_rows=6,
    )

    # 5. Buhardilla acogedora (dormer window) en el techo frontal sobre el porche
    add_box(bm, (0.0, -1.05, H_WALL + 0.85), (1.35, 1.10, 0.90), mat_idx=M_STUCCO)
    # Tejadillo perpendicular para la buhardilla
    for sx in (-1.0, 1.0):
        add_box(
            bm,
            (sx * 0.46, -1.10, H_WALL + 1.48),
            (0.98, 1.38, 0.11),
            rot_euler=(0.0, sx * math.radians(32.0), 0.0),
            mat_idx=M_ROOF,
        )
    add_cylinder(
        bm,
        (0.0, -1.10, H_WALL + 1.75),
        0.08,
        0.08,
        1.42,
        segments=8,
        rot_euler=(math.radians(90.0), 0.0, 0.0),
        mat_idx=M_RTRIM,
    )
    # Ventana de buhardilla con marco perimetral limpio (cristal visible de día y luminoso de noche)
    dz = H_WALL + 0.88
    add_box(bm, (0.0, -1.622, dz), (0.58, 0.03, 0.54), mat_idx=M_GLASS)
    add_box(bm, (0.0, -1.640, dz + 0.30), (0.74, 0.08, 0.08), mat_idx=M_WOOD_D)
    add_box(bm, (0.0, -1.650, dz - 0.30), (0.78, 0.11, 0.08), mat_idx=M_WOOD_D)
    add_box(bm, (-0.32, -1.634, dz), (0.08, 0.075, 0.54), mat_idx=M_WOOD_D)
    add_box(bm, (0.32, -1.634, dz), (0.08, 0.075, 0.54), mat_idx=M_WOOD_D)
    add_box(bm, (0.0, -1.644, dz), (0.045, 0.045, 0.52), mat_idx=M_WOOD_D)
    add_box(bm, (0.0, -1.650, dz), (0.56, 0.040, 0.045), mat_idx=M_WOOD_D)

    # 6. Chimenea de piedra en el lado derecho del tejado (con sombrerete)
    CH_X, CH_Y = 1.65, 0.45
    add_box(bm, (CH_X, CH_Y, H_WALL + 1.15), (0.76, 0.76, 2.35), mat_idx=M_STONE)
    add_box(bm, (CH_X, CH_Y, H_WALL + 2.38), (0.90, 0.90, 0.16), mat_idx=M_STONE)
    add_box(bm, (CH_X, CH_Y, H_WALL + 2.48), (0.52, 0.52, 0.12), mat_idx=M_IRON)
    # 4 pilares + sombrerete de terracota en la chimenea
    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            add_box(bm, (CH_X + sx * 0.28, CH_Y + sy * 0.28, H_WALL + 2.66), (0.07, 0.07, 0.36), mat_idx=M_IRON)
    add_box(bm, (CH_X, CH_Y, H_WALL + 2.86), (0.92, 0.92, 0.10), mat_idx=M_RTRIM)

    # 7. Porche delantero cubierto (en -Y: de -1.90 a -2.75) + 2 escalones + piedras camino
    PORCH_W, PORCH_Y0, PORCH_Y1 = 2.25, -1.90, -2.72
    PORCH_YC = 0.5 * (PORCH_Y0 + PORCH_Y1)
    # Plataforma de tablones
    add_box(bm, (0.0, PORCH_YC, 0.18), (PORCH_W, abs(PORCH_Y1 - PORCH_Y0) + 0.08, 0.36), mat_idx=M_WOOD_W)
    # 2 escalones acogedores bajando al jardín
    add_box(bm, (0.0, PORCH_Y1 - 0.16, 0.11), (1.35, 0.30, 0.22), mat_idx=M_WOOD_W)
    add_box(bm, (0.0, PORCH_Y1 - 0.38, 0.05), (1.42, 0.24, 0.10), mat_idx=M_STONE)

    # Columnas del porche + ménsulas + barandillas laterales
    for sx in (-1.0, 1.0):
        px = sx * (PORCH_W * 0.44)
        add_box(bm, (px, PORCH_Y1 + 0.10, 1.24), (0.14, 0.14, 1.80), mat_idx=M_WOOD_D)
        add_box(bm, (px, PORCH_Y1 + 0.10, 0.40), (0.20, 0.20, 0.14), mat_idx=M_STONE)
        # Ménsulas diagonales decorativas
        add_box(bm, (px - sx * 0.18, PORCH_Y1 + 0.10, 1.98), (0.42, 0.09, 0.09), rot_euler=(0.0, sx * math.radians(40.0), 0.0), mat_idx=M_WOOD_D)
        # Barandilla lateral del porche
        add_box(bm, (px, PORCH_YC, 0.88), (0.09, abs(PORCH_Y1 - PORCH_Y0), 0.08), mat_idx=M_WOOD_D)
        for bi in range(3):
            by = PORCH_Y0 - 0.18 - bi * 0.22
            add_box(bm, (px, by, 0.62), (0.06, 0.06, 0.50), mat_idx=M_WOOD_W)

    # Tejadillo inclinado del porche con tejas
    add_box(bm, (0.0, PORCH_YC - 0.06, 2.28), (PORCH_W + 0.42, 1.25, 0.12), rot_euler=(math.radians(19.0), 0.0, 0.0), mat_idx=M_ROOF)
    add_box(bm, (0.0, PORCH_Y1 + 0.08, 2.10), (PORCH_W + 0.24, 0.13, 0.14), mat_idx=M_WOOD_D)

    # 8. Puerta principal acogedora con arco superior, herrajes de hierro y pomo de latón
    DOOR_Y = -D * 0.5 - 0.03
    # Marco grueso de puerta
    add_box(bm, (-0.58, DOOR_Y - 0.02, 1.22), (0.12, 0.14, 1.78), mat_idx=M_WOOD_D)
    add_box(bm, (0.58, DOOR_Y - 0.02, 1.22), (0.12, 0.14, 1.78), mat_idx=M_WOOD_D)
    add_box(bm, (0.0, DOOR_Y - 0.02, 2.08), (1.28, 0.16, 0.13), mat_idx=M_WOOD_D)
    # Hoja de puerta de tablones
    add_box(bm, (0.0, DOOR_Y, 1.20), (1.04, 0.09, 1.66), mat_idx=M_WOOD_W)
    # Pequeña ventanita cálida en la puerta + marco
    add_box(bm, (0.0, DOOR_Y - 0.05, 1.56), (0.38, 0.04, 0.42), mat_idx=M_WOOD_D)
    add_box(bm, (0.0, DOOR_Y - 0.06, 1.56), (0.28, 0.03, 0.32), mat_idx=M_GLASS)
    # Herrajes horizontales de hierro + pomo de latón
    add_box(bm, (-0.28, DOOR_Y - 0.055, 1.68), (0.42, 0.025, 0.06), mat_idx=M_IRON)
    add_box(bm, (-0.28, DOOR_Y - 0.055, 0.72), (0.42, 0.025, 0.06), mat_idx=M_IRON)
    add_cylinder(bm, (0.36, DOOR_Y - 0.08, 1.12), 0.045, 0.045, 0.06, segments=10, rot_euler=(math.radians(90.0), 0.0, 0.0), mat_idx=M_BRASS)

    # 9. Farol colgante cálido junto a la columna derecha del porche
    LX, LY, LZ = 0.86, PORCH_Y1 + 0.06, 1.84
    add_box(bm, (LX, LY - 0.10, LZ + 0.18), (0.04, 0.24, 0.04), mat_idx=M_IRON)
    add_box(bm, (LX, LY - 0.20, LZ + 0.10), (0.03, 0.03, 0.14), mat_idx=M_IRON)
    add_cylinder(bm, (LX, LY - 0.20, LZ + 0.02), 0.13, 0.04, 0.08, segments=8, mat_idx=M_IRON)
    add_cylinder(bm, (LX, LY - 0.20, LZ - 0.11), 0.085, 0.095, 0.20, segments=8, mat_idx=M_LANTERN)
    add_cylinder(bm, (LX, LY - 0.20, LZ - 0.22), 0.10, 0.08, 0.05, segments=8, mat_idx=M_IRON)

    # 10. Ventanas frontales con jardineras + ventanas laterales
    add_window_assembly(bm, (-1.85, -D * 0.5, 1.48), 0.0, M_WOOD_D, M_SHUTTER, M_GLASS, M_WOOD_W, M_LEAF, FLOWER_MATS, True)
    add_window_assembly(bm, (1.85, -D * 0.5, 1.48), 0.0, M_WOOD_D, M_SHUTTER, M_GLASS, M_WOOD_W, M_LEAF, FLOWER_MATS, True)
    add_window_assembly(bm, (-W * 0.5, 0.0, 1.48), math.radians(-90.0), M_WOOD_D, M_SHUTTER, M_GLASS, M_WOOD_W, M_LEAF, FLOWER_MATS, True)
    add_window_assembly(bm, (W * 0.5, 0.0, 1.48), math.radians(90.0), M_WOOD_D, M_SHUTTER, M_GLASS, M_WOOD_W, M_LEAF, FLOWER_MATS, False)

    # 11. Detalles acogedores de granja: leñero lateral izquierdo, barril y piedras de camino
    # Pila de troncos en el lateral izquierdo (-X)
    for row in range(3):
        count = 4 - row
        for k in range(count):
            ly = -0.55 + k * 0.22 + row * 0.11
            lz = 0.11 + row * 0.18
            add_cylinder(
                bm,
                (-W * 0.5 - 0.30, ly, lz),
                0.095,
                0.095,
                0.56,
                segments=8,
                rot_euler=(0.0, math.radians(90.0), 0.0),
                mat_idx=M_WOOD_W if (k + row) % 2 == 0 else M_WOOD_D,
            )
    # Tejadillo protector de la leña
    add_box(bm, (-W * 0.5 - 0.32, -0.22, 0.92), (0.76, 1.15, 0.06), rot_euler=(0.0, math.radians(-18.0), 0.0), mat_idx=M_ROOF)

    # Barril rústico junto al lado izquierdo del porche
    BX, BY = -1.62, -2.35
    add_cylinder(bm, (BX, BY, 0.36), 0.26, 0.28, 0.72, segments=12, mat_idx=M_WOOD_W)
    add_cylinder(bm, (BX, BY, 0.16), 0.275, 0.280, 0.05, segments=12, mat_idx=M_IRON)
    add_cylinder(bm, (BX, BY, 0.56), 0.285, 0.285, 0.05, segments=12, mat_idx=M_IRON)

    # Piedras planas de camino saliendo del porche hacia la granja
    for sx, sy, rx, ry in (
        (-0.08, -3.28, 0.34, 0.22),
        (0.22, -3.72, 0.28, 0.20),
        (-0.14, -4.16, 0.32, 0.22),
    ):
        add_cylinder(bm, (sx, sy, 0.025), rx, rx * 0.92, 0.05, segments=9, mat_idx=M_STONE)

    # 12. Finalizar malla, normales y UVs
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    assign_box_uvs(bm, scale=0.55)

    mesh = bpy.data.meshes.new("CasaInicial_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("CasaInicial", mesh)
    bpy.context.scene.collection.objects.link(obj)
    for m in mats:
        obj.data.materials.append(m)

    obj.data.calc_loop_triangles()
    print(f"CasaInicial generada: {len(obj.data.vertices)} verts, {len(obj.data.loop_triangles)} tris")

    # Guardar .blend y exportar .glb
    os.makedirs(OUT_DIR, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=OUT_BLEND)

    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.export_scene.gltf(
        filepath=OUT_GLB,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
    )
    print(f"Exportada CasaInicial: {OUT_GLB}")
    return obj, mats


def render_previews(casa_obj, mats):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 36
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

    # Suelo de pradera
    bpy.ops.mesh.primitive_plane_add(size=30.0, location=(0.0, 0.0, -0.002))
    floor = bpy.context.active_object
    m_fl = make_solid_material("_Pradera", (0.34, 0.53, 0.23, 1.0), roughness=0.95)
    floor.data.materials.append(m_fl)

    # Cámara 3/4 acogedora estilo cámara de juego
    cam_d = bpy.data.cameras.new("_CamCasa")
    cam_d.lens = 42.0
    cam_o = bpy.data.objects.new("_CamCasa", cam_d)
    scene.collection.objects.link(cam_o)
    cam_loc = Vector((-5.8, -11.4, 4.9))
    cam_o.location = cam_loc
    cam_o.rotation_euler = (Vector((0.0, -0.5, 2.0)) - cam_loc).to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam_o

    if scene.world is None:
        scene.world = bpy.data.worlds.new("Sky")
    ensure_nodes(scene.world)
    bg = scene.world.node_tree.nodes.get("Background")

    # Sol
    sun_d = bpy.data.lights.new("_Sun", "SUN")
    sun_o = bpy.data.objects.new("_Sun", sun_d)
    scene.collection.objects.link(sun_o)

    # Luz puntual en el farol del porche
    lan_d = bpy.data.lights.new("_LanternLight", "POINT")
    lan_d.color = (1.0, 0.72, 0.30)
    lan_d.shadow_soft_size = 0.25
    lan_o = bpy.data.objects.new("_LanternLight", lan_d)
    scene.collection.objects.link(lan_o)
    lan_o.location = Vector((0.86, -2.86, 1.72))

    # --- CAPTURA 1: Día soleado ---
    bg.inputs[0].default_value = (0.58, 0.78, 0.96, 1.0)
    bg.inputs[1].default_value = 0.75
    sun_d.color = (1.0, 0.95, 0.86)
    sun_d.energy = 3.2
    sun_o.rotation_euler = (math.radians(48), math.radians(12), math.radians(-34))
    lan_d.energy = 0.0
    scene.render.filepath = os.path.join(PREVIEW_DIR, "casa_inicial_dia.png")
    bpy.ops.render.render(write_still=True)

    # --- CAPTURA 2: Atardecer / Noche acogedora con ventanas y farol encendidos ---
    bg.inputs[0].default_value = (0.08, 0.12, 0.28, 1.0)
    bg.inputs[1].default_value = 0.45
    sun_d.color = (0.55, 0.65, 1.0)
    sun_d.energy = 0.45
    sun_o.rotation_euler = (math.radians(52), math.radians(10), math.radians(25))
    lan_d.energy = 110.0

    # Encender emisión cálida de ventanas y farol
    glass_bsdf = mats[7].node_tree.nodes.get("Principled BSDF")
    if glass_bsdf:
        glass_bsdf.inputs["Base Color"].default_value = (1.0, 0.85, 0.48, 1.0)
        glass_bsdf.inputs["Emission Strength"].default_value = 3.2
    lan_bsdf = mats[10].node_tree.nodes.get("Principled BSDF")
    if lan_bsdf:
        lan_bsdf.inputs["Emission Strength"].default_value = 6.0

    scene.render.filepath = os.path.join(PREVIEW_DIR, "casa_inicial_noche.png")
    bpy.ops.render.render(write_still=True)
    print("Renders de la casa completados.")


def main():
    casa_obj, mats = build_cottage()
    render_previews(casa_obj, mats)


if __name__ == "__main__":
    main()

"""Personajes modulares de Raíces del Valle, modelados por código (chibi, poligonal, sin texturas).

    blender -b --python tools/blender/build_personajes.py -- assets/personajes [nombre ...]

Adaptado del generador de aldeanos de Sky Explorer (tools/blender/build_village_assets.py):
mismo Kit de piezas y mismo estilo, pero pensado para PERSONALIZAR:

* Zonas de color: cada pieza es de color fijo (material "Palette", color por vértice) o de una
  ZONA (materiales "Piel", "Pelo", "Ojos", "Ropa1", "Ropa2", "Calzado"). En las zonas el color
  por vértice es un gris de sombreado (1 = tono base) y Godot multiplica por el color elegido.
* Dos cuerpos (A y B) con el MISMO esqueleto y la cabeza, el cuello y los hombros en el mismo
  sitio: el pelo y los accesorios valen para los dos; la ropa se exporta para cada cuerpo.
* Todo va pesado al 100 % a un hueso (piezas rígidas), así que las piezas sueltas se cuelgan en
  Godot con BoneAttachment3D: cada pieza es un .glb con un objeto por hueso, llamado como el
  hueso y en coordenadas del personaje.

Unidades: metros, +Z arriba, el frente mira a -Y (en Godot, +Z).

Salidas (en la carpeta dada):
    base/cuerpo_a.glb, base/cuerpo_b.glb    cuerpo con ropa básica, esqueleto y animaciones
    pelo/<id>.glb                           peinados (hueso head)
    accesorios/<id>.glb                     sombreros, gafas, etc. (hueso head)
    ropa/<id>_a.glb, ropa/<id>_b.glb        prendas que se ponen encima de la ropa básica
"""
import math
import os
import sys

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

# --- Colores y zonas -------------------------------------------------------------------------

def hexc(h: str) -> tuple:
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4))


EYE_DARK = hexc("23201f")
WHITE = hexc("ffffff")
MOUTH = hexc("8a3b32")
BLUSH = hexc("f0a898")
BRASS = hexc("d8a93a")

# Material por índice. El 0 es la paleta de colores fijos; el resto son zonas personalizables.
MATERIALES = ["Palette", "Piel", "Pelo", "Ojos", "Ropa1", "Ropa2", "Calzado"]
# Color por defecto de cada zona (solo para verlo en Blender o si Godot no aplica apariencia).
ZONA_DEFECTO = {
    "Piel": hexc("efc09b"), "Pelo": hexc("6b4a2f"), "Ojos": hexc("3b6fb6"),
    "Ropa1": hexc("e9dcc0"), "Ropa2": hexc("4f6b8a"), "Calzado": hexc("5a3b26"),
}


class Z:
    """Color de zona con un sombreado (1 = tono base, <1 más oscuro)."""

    def __init__(self, zona: str, tono: float = 1.0):
        assert zona in ZONA_DEFECTO, zona
        self.zona, self.tono = zona, tono


PIEL, PELO, OJOS = Z("Piel"), Z("Pelo"), Z("Ojos")
ROPA1, ROPA2, CALZADO = Z("Ropa1"), Z("Ropa2"), Z("Calzado")


def srgb_to_linear(c):
    def f(x):
        return x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4
    return tuple(f(x) for x in c)


# --- Kit de piezas (del generador de Sky Explorer, con zonas y división por hueso) --------------

class Kit:
    """Junta piezas en bmesh. `bone` marca a qué hueso va lo siguiente que se añada.

    split=False: una sola malla con grupos de vértices (para el cuerpo con esqueleto).
    split=True:  una malla por hueso (para piezas sueltas que se cuelgan con BoneAttachment3D).
    """

    def __init__(self, split: bool = False):
        self.split = split
        self.bone = None
        self._bms: dict = {}
        self.vgroups: dict[str, list[int]] = {}

    def _target(self):
        key = self.bone if self.split else "_"
        if key not in self._bms:
            bm = bmesh.new()
            self._bms[key] = (bm, bm.loops.layers.float_color.new("Col"))
        return self._bms[key]

    def _add(self, tmp: bmesh.types.BMesh, color, matrix: Matrix, smooth: bool):
        bm, col = self._target()
        tmp.transform(matrix)
        me = bpy.data.meshes.new("tmp")
        tmp.to_mesh(me)
        tmp.free()
        v0, n0 = len(bm.verts), len(bm.faces)
        bm.from_mesh(me)
        bpy.data.meshes.remove(me)
        if self.bone and not self.split:
            self.vgroups.setdefault(self.bone, []).extend(range(v0, len(bm.verts)))
        bm.faces.ensure_lookup_table()
        if isinstance(color, Z):
            mat = MATERIALES.index(color.zona)
            rgba = (color.tono, color.tono, color.tono, 1.0)
        else:
            mat = 0
            rgba = (*srgb_to_linear(color), 1.0)
        for f in bm.faces[n0:]:
            f.smooth = smooth
            f.material_index = mat
            for loop in f.loops:
                loop[col] = rgba

    @staticmethod
    def _xf(loc, rot, scale=(1, 1, 1)) -> Matrix:
        return (Matrix.Translation(Vector(loc)) @ Matrix.LocRotScale(None, Euler(rot, "XYZ"), None)
                @ Matrix.Diagonal((*scale, 1.0)))

    def box(self, size, loc, color, rot=(0, 0, 0), bevel=0.0):
        tmp = bmesh.new()
        bmesh.ops.create_cube(tmp, size=1.0)
        tmp.transform(Matrix.Diagonal((*size, 1.0)))
        bevel = min(bevel, min(size) * 0.4)
        if bevel > 0.002:
            bmesh.ops.bevel(tmp, geom=list(tmp.edges), offset=bevel, segments=1, affect="EDGES",
                            profile=0.5, clamp_overlap=True)
        self._add(tmp, color, self._xf(loc, rot), False)

    def cyl(self, r1, r2, h, loc, color, rot=(0, 0, 0), seg=12, smooth=True, caps=True):
        tmp = bmesh.new()
        bmesh.ops.create_cone(tmp, cap_ends=caps, cap_tris=False, segments=seg,
                              radius1=max(r1, 0.0001), radius2=max(r2, 0.0001), depth=h)
        self._add(tmp, color, self._xf(loc, rot), smooth)

    def sphere(self, r, loc, color, scale=(1, 1, 1), rot=(0, 0, 0), seg=14, rings=9, smooth=True):
        tmp = bmesh.new()
        bmesh.ops.create_uvsphere(tmp, u_segments=seg, v_segments=rings, radius=r)
        self._add(tmp, color, self._xf(loc, rot, scale), smooth)

    def torus(self, R, r, loc, color, rot=(0, 0, 0), seg=18, tube=6, arc=1.0, smooth=True, scale=(1, 1, 1)):
        tmp = bmesh.new()
        rings = []
        n = seg if arc >= 1.0 else seg + 1
        for i in range(n):
            a = 2 * math.pi * arc * i / seg
            c = Vector((math.cos(a), math.sin(a), 0.0))
            rings.append([tmp.verts.new(c * (R + r * math.cos(2 * math.pi * j / tube))
                                        + Vector((0, 0, r * math.sin(2 * math.pi * j / tube))))
                          for j in range(tube)])
        for i in range(n if arc >= 1.0 else n - 1):
            a, b2 = rings[i], rings[(i + 1) % n]
            for j in range(tube):
                tmp.faces.new((a[j], a[(j + 1) % tube], b2[(j + 1) % tube], b2[j]))
        self._add(tmp, color, self._xf(loc, rot, scale), smooth)

    def limb(self, p1, p2, r1, r2, color, seg=10):
        p1, p2 = Vector(p1), Vector(p2)
        d = p2 - p1
        q = Vector((0, 0, 1)).rotation_difference(d.normalized())
        tmp = bmesh.new()
        bmesh.ops.create_cone(tmp, cap_ends=True, cap_tris=False, segments=seg,
                              radius1=r1, radius2=r2, depth=d.length)
        self._add(tmp, color, Matrix.Translation((p1 + p2) * 0.5) @ q.to_matrix().to_4x4(), True)

    def finish(self, name: str) -> list:
        """Crea los objetos. Sin split: [objeto]. Con split: un objeto por hueso, llamado como él."""
        objs = []
        for key, (bm, _col) in self._bms.items():
            oname = name if key == "_" else key
            me = bpy.data.meshes.new(oname)
            bm.normal_update()
            bm.to_mesh(me)
            bm.free()
            attrs = me.color_attributes
            if "Col" in attrs:   # el exportador glTF solo saca el atributo de color ACTIVO
                attrs.active_color_name = "Col"
                attrs.render_color_index = list(attrs).index(attrs["Col"])
            ob = bpy.data.objects.new(oname, me)
            bpy.context.scene.collection.objects.link(ob)
            for m in MATERIALES:
                ob.data.materials.append(material(m))
            if key == "_":
                for bname, idx in self.vgroups.items():
                    ob.vertex_groups.new(name=bname).add(idx, 1.0, "REPLACE")
            objs.append(ob)
        return objs


def material(nombre: str) -> bpy.types.Material:
    mat = bpy.data.materials.get(nombre)
    if mat:
        return mat
    mat = bpy.data.materials.new(nombre)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Roughness"].default_value = 0.85
    if nombre == "Palette":
        attr = nt.nodes.new("ShaderNodeVertexColor")
        attr.layer_name = "Col"
        nt.links.new(attr.outputs[0], bsdf.inputs[0])
    else:
        bsdf.inputs[0].default_value = (*srgb_to_linear(ZONA_DEFECTO[nombre]), 1.0)
    return mat


# --- Medidas comunes a los dos cuerpos -----------------------------------------------------------
# Cabeza, cuello y hombros en el mismo sitio en A y B: así pelo y accesorios valen para ambos.

HIP_Z = 0.40
NECK_Z = 0.84
HEAD_C = (0.0, 0.0, 1.10)
HEAD_R = 0.30
SHOULDER = (0.25, 0.0, 0.78)          # izquierdo (+X); el derecho es simétrico
HAND = (0.31, -0.05, 0.50)
HIP_GAP = 0.10

# Lo que cambia entre cuerpos (y que la ropa necesita conocer).
CUERPOS = {
    "a": dict(torso_bot=0.21, torso_top=0.25, cap=0.25, arm_r=0.064, hand_r=0.074,
              leg_r=0.076, hip_r=0.215, foot=0.12, pestanas=False, brow_w=1.0),
    "b": dict(torso_bot=0.19, torso_top=0.21, cap=0.22, arm_r=0.056, hand_r=0.066,
              leg_r=0.068, hip_r=0.225, foot=0.11, pestanas=True, brow_w=0.85),
}


def on_head(x, z, out=1.0):
    """Punto de la superficie frontal de la cabeza (x, z relativos al centro)."""
    c, r = HEAD_C, HEAD_R
    y = -math.sqrt(max(r * r - x * x - z * z, 0.0)) * out
    return (c[0] + x, c[1] + y, c[2] + z)


# --- Cuerpo base ---------------------------------------------------------------------------------

def face(k: Kit, p: dict):
    c, r = HEAD_C, HEAD_R
    for s in (-1, 1):
        ex = s * r * 0.34
        e = on_head(ex, 0.0, 0.92)
        k.sphere(r * 0.2, e, OJOS, scale=(0.78, 0.4, 1.12), seg=12, rings=8)              # iris
        pu = on_head(ex, -r * 0.01, 0.985)
        k.sphere(r * 0.11, pu, EYE_DARK, scale=(0.8, 0.35, 1.1), seg=10, rings=6)          # pupila
        hl = on_head(ex + r * 0.05, r * 0.08, 1.0)
        k.sphere(r * 0.055, (hl[0], hl[1] - r * 0.02, hl[2]), WHITE, seg=6, rings=4)      # brillo
        b = on_head(ex, r * 0.29, 0.99)
        k.box((r * 0.26 * p["brow_w"], r * 0.06, r * 0.05), (b[0], b[1] - 0.005, b[2]),
              Z("Pelo", 0.8), rot=(0, s * 0.18, 0), bevel=0.01)                            # cejas
        if p["pestanas"]:
            la = on_head(ex + s * r * 0.15, r * 0.17, 0.97)
            k.box((r * 0.12, r * 0.05, r * 0.035), (la[0], la[1] - 0.01, la[2]), EYE_DARK,
                  rot=(0, s * -0.5, 0), bevel=0.005)
        k.sphere(r * 0.2, (c[0] + s * r * 0.98, c[1], c[2] - r * 0.02), PIEL,
                 scale=(0.5, 0.8, 1.0), seg=8, rings=6)                                    # orejas
        bl = on_head(s * r * 0.52, -r * 0.22, 0.97)
        k.sphere(r * 0.1, bl, BLUSH, scale=(1.2, 0.3, 0.7), seg=8, rings=5)                # rubor
    n = on_head(0, -r * 0.12, 1.0)
    k.sphere(r * 0.1, (n[0], n[1] - r * 0.03, n[2]), Z("Piel", 0.92), seg=8, rings=6)     # nariz
    m = on_head(0, -r * 0.33, 1.02)
    k.torus(r * 0.12, r * 0.024, (m[0], m[1] - 0.008, m[2] + r * 0.04), MOUTH,
            rot=(-math.pi / 2, 0, 0), arc=0.5, seg=10, tube=5)                             # sonrisa


def build_cuerpo(tipo: str) -> bpy.types.Object:
    p = CUERPOS[tipo]
    k = Kit()
    # Piernas: pantalón (Ropa2) y zapatos (Calzado).
    for s in (-1, 1):
        k.bone = "leg.L" if s > 0 else "leg.R"
        k.limb((s * HIP_GAP, 0, HIP_Z + 0.02), (s * HIP_GAP, 0, 0.1), p["leg_r"], p["leg_r"] * 0.88, ROPA2)
        k.box((p["foot"], p["foot"] * 1.6, 0.1), (s * HIP_GAP, -0.03, 0.055), CALZADO, bevel=0.03)
        k.box((p["foot"] * 1.04, p["foot"] * 1.66, 0.025), (s * HIP_GAP, -0.03, 0.012), Z("Calzado", 0.55), bevel=0.008)
    k.bone = "legs"
    k.cyl(p["hip_r"] * 0.92, p["hip_r"], 0.13, (0, 0, HIP_Z + 0.04), ROPA2, seg=16)      # cadera
    # Torso: camisa (Ropa1) con cuello y cinturón.
    k.bone = "body"
    k.cyl(p["torso_bot"], p["torso_top"], 0.34, (0, 0, 0.62), ROPA1, seg=16)
    k.sphere(p["cap"], (0, 0, 0.79), ROPA1, scale=(1.0, 0.82, 0.36), seg=16, rings=8)
    k.torus(0.13, 0.03, (0, 0, 0.84), Z("Ropa1", 0.82), seg=16, tube=5)                  # cuello
    k.cyl(p["torso_bot"] + 0.012, p["torso_bot"] + 0.012, 0.055, (0, 0, 0.47), Z("Ropa2", 0.6), seg=16)
    k.box((0.07, 0.025, 0.05), (0, -p["torso_bot"] - 0.012, 0.47), BRASS, bevel=0.008)   # hebilla
    k.cyl(0.075, 0.08, 0.08, (0, 0, 0.86), PIEL, seg=10)                                  # cuello (piel)
    # Brazos: manga corta (Ropa1), antebrazo de piel; la mano va en su propio hueso.
    for s in (-1, 1):
        sh = Vector((s * SHOULDER[0], SHOULDER[1], SHOULDER[2]))
        hd = Vector((s * HAND[0], HAND[1], HAND[2]))
        k.bone = "arm.L" if s > 0 else "arm.R"
        k.sphere(p["arm_r"] * 1.45, sh, ROPA1, seg=12, rings=8)
        k.limb(sh, sh.lerp(hd, 0.45), p["arm_r"] * 1.35, p["arm_r"] * 1.25, ROPA1)
        k.limb(sh.lerp(hd, 0.3), hd, p["arm_r"], p["arm_r"] * 0.88, PIEL)
        k.bone = "hand.L" if s > 0 else "hand.R"
        k.sphere(p["hand_r"], hd + Vector((0, 0, -0.03)), PIEL, seg=10, rings=7)
    # Cabeza (sin pelo: el peinado es una pieza aparte).
    k.bone = "head"
    k.sphere(HEAD_R, HEAD_C, PIEL, seg=18, rings=12)
    face(k, p)
    ob = k.finish("cuerpo_%s" % tipo)[0]
    return rig_y_animaciones(ob)


# --- Esqueleto y animaciones ----------------------------------------------------------------------
# Las poses se escriben en ejes del MUNDO (x = cabeceo adelante/atrás, y = alabeo lateral,
# z = giro) y se convierten al espacio de cada hueso, para no depender de cómo apunte el hueso.
# Signos (frente = -Y): rot x NEGATIVA lleva un brazo colgando hacia delante/arriba; rot x
# POSITIVA inclina el cuerpo o la cabeza hacia delante. Para abrir un brazo hacia fuera:
# brazo izquierdo rot y negativa, brazo derecho rot y positiva.

BONES = {
    "legs": ((0, 0, 0), (0, 0, HIP_Z), None),
    "leg.L": ((HIP_GAP, 0, HIP_Z), (HIP_GAP, 0, 0), "legs"),
    "leg.R": ((-HIP_GAP, 0, HIP_Z), (-HIP_GAP, 0, 0), "legs"),
    "body": ((0, 0, HIP_Z), (0, 0, NECK_Z), "legs"),
    "head": ((0, 0, NECK_Z), (0, 0, NECK_Z + 0.6), "body"),
    "arm.L": (SHOULDER, HAND, "body"),
    "arm.R": ((-SHOULDER[0], SHOULDER[1], SHOULDER[2]), (-HAND[0], HAND[1], HAND[2]), "body"),
    "hand.L": (HAND, (HAND[0], HAND[1] - 0.1, HAND[2]), "arm.L"),
    "hand.R": ((-HAND[0], HAND[1], HAND[2]), (-HAND[0], HAND[1] - 0.1, HAND[2]), "arm.R"),
}

FPS = 30


def rig_y_animaciones(mesh: bpy.types.Object) -> bpy.types.Object:
    arm_data = bpy.data.armatures.new(mesh.name + "_rig")
    rig = bpy.data.objects.new(mesh.name + "_rig", arm_data)
    bpy.context.scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    for name, (head, tail, parent) in BONES.items():
        b = arm_data.edit_bones.new(name)
        b.head, b.tail = Vector(head), Vector(tail)
        b.roll = 0.0
        if parent:
            b.parent = arm_data.edit_bones[parent]
            b.use_connect = False
    bpy.ops.object.mode_set(mode="OBJECT")
    mesh.parent = rig
    mesh.modifiers.new("Armature", "ARMATURE").object = rig

    scene = bpy.context.scene
    scene.render.fps = FPS
    rig.animation_data_create()
    rest = {b.name: b.matrix_local.to_3x3() for b in arm_data.bones}
    for pb in rig.pose.bones:
        pb.rotation_mode = "XYZ"

    def key(frame: int, pose: dict):
        for pb in rig.pose.bones:
            p = pose.get(pb.name, {})
            B = rest[pb.name]
            Bi = B.inverted()
            rw = Euler(p.get("rot", (0, 0, 0)), "XYZ").to_matrix()
            pb.rotation_euler = (Bi @ rw @ B).to_euler("XYZ")
            pb.location = Bi @ Vector(p.get("loc", (0, 0, 0)))
            pb.scale = p.get("scale", (1, 1, 1))
            for prop in ("rotation_euler", "location", "scale"):
                pb.keyframe_insert(prop, frame=frame)

    def accion(nombre: str, frames: int):
        act = bpy.data.actions.new(nombre)
        act.use_fake_user = True
        rig.animation_data.action = act
        scene.frame_start, scene.frame_end = 1, frames + 1

    def idle(t: float) -> dict:
        a = t * math.tau
        s, c = math.sin(a), math.cos(a)
        br = 1.0 + 0.022 * s
        return {
            "body": {"scale": (br, 1.0 / (br ** 0.5), br), "rot": (0.02 * c, 0.025 * s, 0)},
            "head": {"rot": (0.03 * math.sin(a - 0.5), -0.03 * s, 0.1 * math.sin(a * 0.5))},
            "arm.L": {"rot": (0.06 * s, -0.05 * c, 0)},
            "arm.R": {"rot": (0.06 * math.sin(a + 0.7), 0.05 * c, 0)},
        }

    # idle: bucle de 72 fotogramas.
    accion("idle", 72)
    for f in range(0, 73, 6):
        key(f + 1, idle(f / 72.0))

    # walk y run: bucles; cada pierna sale con el brazo contrario.
    for nombre, frames, leg, arm, lean, bounce in (("walk", 24, 0.5, 0.45, 0.05, 0.025),
                                                   ("run", 16, 0.85, 0.9, 0.18, 0.05)):
        accion(nombre, frames)
        for f in range(0, frames + 1, 2):
            a = (f / frames) * math.tau
            s, c = math.sin(a), math.cos(a)
            key(f + 1, {
                "legs": {"loc": (0, 0, bounce * abs(c))},
                "body": {"rot": (lean, 0.03 * s, 0.08 * s)},
                "head": {"rot": (-lean * 0.6, 0, -0.06 * s)},
                "leg.L": {"rot": (-leg * s, 0, 0)},
                "leg.R": {"rot": (leg * s, 0, 0)},
                "arm.L": {"rot": (arm * s, -0.08, 0)},
                "arm.R": {"rot": (-arm * s, 0.08, 0)},
            })

    # swing: herramienta a dos manos (azada, hacha, pico) y ataque vertical. 18 fotogramas.
    accion("swing", 18)
    key(1, idle(0.0))
    key(6, {"body": {"rot": (-0.18, 0, 0)}, "head": {"rot": (-0.1, 0, 0)},
            "arm.L": {"rot": (-2.7, 0.15, 0)}, "arm.R": {"rot": (-2.7, -0.15, 0)},
            "leg.L": {"rot": (-0.15, 0, 0)}, "leg.R": {"rot": (0.1, 0, 0)}})
    # Golpe: los brazos bajan por delante y la mano derecha inclina la herramienta hacia el suelo.
    key(9, {"legs": {"loc": (0, 0, -0.03)}, "body": {"rot": (0.32, 0, 0)}, "head": {"rot": (0.15, 0, 0)},
            "arm.L": {"rot": (-0.5, 0.2, 0)}, "arm.R": {"rot": (-0.5, -0.2, 0)}, "hand.R": {"rot": (0.6, 0, 0)},
            "leg.L": {"rot": (-0.3, 0, 0)}, "leg.R": {"rot": (0.15, 0, 0)}})
    key(12, {"legs": {"loc": (0, 0, -0.03)}, "body": {"rot": (0.3, 0, 0)}, "head": {"rot": (0.12, 0, 0)},
             "arm.L": {"rot": (-0.55, 0.2, 0)}, "arm.R": {"rot": (-0.55, -0.2, 0)}, "hand.R": {"rot": (0.6, 0, 0)},
             "leg.L": {"rot": (-0.3, 0, 0)}, "leg.R": {"rot": (0.15, 0, 0)}})
    key(19, idle(0.0))

    # water: regar con la mano derecha. 30 fotogramas.
    accion("water", 30)
    key(1, idle(0.0))
    # La mano compensa el giro del brazo (+1.1) y además inclina la regadera hacia delante.
    regando = {"body": {"rot": (0.12, 0, 0.1)}, "head": {"rot": (0.25, 0, 0)},
               "arm.R": {"rot": (-1.1, 0.1, 0)}, "hand.R": {"rot": (1.6, 0, 0)},
               "arm.L": {"rot": (0.1, -0.15, 0)}}
    key(7, regando)
    r2 = {k: dict(v) for k, v in regando.items()}
    r2["hand.R"] = {"rot": (1.85, 0, 0)}
    key(15, r2)
    key(22, regando)
    key(31, idle(0.0))

    # plant: agacharse y dejar la semilla. 20 fotogramas.
    accion("plant", 20)
    key(1, idle(0.0))
    agachado = {"legs": {"loc": (0, 0, -0.08)}, "body": {"rot": (0.45, 0, 0)}, "head": {"rot": (0.2, 0, 0)},
                "arm.R": {"rot": (-0.9, 0.05, 0)}, "arm.L": {"rot": (-0.3, -0.1, 0)},
                "leg.L": {"rot": (-0.35, 0, 0)}, "leg.R": {"rot": (-0.35, 0, 0)}}
    key(8, agachado)
    key(13, agachado)
    key(21, idle(0.0))

    # slash: ataque horizontal con arma a una mano (derecha). 14 fotogramas.
    accion("slash", 14)
    key(1, idle(0.0))
    key(5, {"body": {"rot": (0, 0, -0.45)}, "arm.R": {"rot": (-1.4, 0.0, -0.9)}, "arm.L": {"rot": (-0.3, -0.3, 0)},
            "leg.L": {"rot": (-0.2, 0, 0)}})
    key(8, {"body": {"rot": (0.1, 0, 0.5)}, "arm.R": {"rot": (-1.5, 0.0, 1.0)}, "arm.L": {"rot": (0.3, -0.2, 0)},
            "leg.L": {"rot": (-0.25, 0, 0)}, "leg.R": {"rot": (0.15, 0, 0)}})
    key(15, idle(0.0))

    # hurt: retroceso al recibir daño. 12 fotogramas.
    accion("hurt", 12)
    key(1, idle(0.0))
    key(4, {"legs": {"loc": (0, 0.04, 0)}, "body": {"rot": (-0.3, 0, 0.1)}, "head": {"rot": (-0.35, 0, 0)},
            "arm.L": {"rot": (-0.4, -0.6, 0)}, "arm.R": {"rot": (-0.4, 0.6, 0)}})
    key(13, idle(0.0))

    # wave: saludo con el brazo izquierdo. 36 fotogramas.
    accion("wave", 36)
    key(1, idle(0.0))
    for f, lado in ((8, 1), (15, -1), (22, 1), (29, -1)):
        key(f, {"body": {"rot": (-0.05, 0, 0)}, "head": {"rot": (-0.06, 0.08 * lado, 0)},
                "arm.L": {"rot": (0, -2.6 - 0.25 * lado, 0)}})
    key(37, idle(0.0))

    rig.animation_data.action = bpy.data.actions["idle"]
    scene.frame_set(1)
    return mesh


# --- Peinados (hueso head, valen para los dos cuerpos) --------------------------------------------

def _casco(k: Kit, alto=0.05, atras=0.05, tono=0.88):
    c, r = HEAD_C, HEAD_R
    k.sphere(r * 1.05, (0, atras, c[2] + alto), Z("Pelo", tono), scale=(1.03, 0.97, 0.93), seg=18, rings=10)


def _flequillo(k: Kit, mechones=((-0.12, 0.17), (0.0, 0.19), (0.12, 0.17)), y=-0.2):
    c = HEAD_C
    for i, (x, z) in enumerate(mechones):
        k.sphere(0.11, (x, y, c[2] + z), Z("Pelo", 1.0 if i % 2 else 0.92),
                 scale=(1.15, 0.55, 0.55), rot=(0.15, x * 1.5, 0), seg=10, rings=7)


def pelo_corto(k: Kit):
    _casco(k)
    _flequillo(k)
    for s in (-1, 1):
        k.sphere(0.07, (s * 0.27, -0.06, HEAD_C[2] - 0.04), Z("Pelo", 0.85), scale=(0.5, 0.8, 1.3), seg=8, rings=6)


def pelo_despeinado(k: Kit):
    _casco(k, alto=0.07)
    c = HEAD_C
    for i, (x, y, rx, ry) in enumerate(((0, -0.05, 0.3, 0), (0.12, 0.0, 0.2, -0.5), (-0.12, 0.02, 0.2, 0.5),
                                         (0.05, 0.14, -0.4, -0.2), (-0.08, 0.12, -0.4, 0.3), (0.16, -0.12, 0.6, -0.6))):
        k.cyl(0.07, 0.0, 0.16, (x, y, c[2] + 0.33), Z("Pelo", 0.95 if i % 2 else 0.85), rot=(rx, ry, 0), seg=6)
    _flequillo(k, ((-0.13, 0.15), (0.02, 0.18), (0.14, 0.14)), y=-0.21)


def pelo_coleta(k: Kit):
    _casco(k, alto=0.04)
    _flequillo(k)
    c = HEAD_C
    k.torus(0.055, 0.02, (0, 0.26, c[2] + 0.12), Z("Ropa1", 0.9), rot=(1.2, 0, 0), seg=12, tube=4)   # gomita
    for i, (y, z, rr) in enumerate(((0.32, 0.10, 0.09), (0.37, 0.0, 0.085), (0.39, -0.11, 0.075), (0.38, -0.21, 0.06))):
        k.sphere(rr, (0, y, c[2] + z), Z("Pelo", 0.9 if i % 2 else 0.84), scale=(1.0, 0.9, 1.3), seg=10, rings=7)


def pelo_mono(k: Kit):
    _casco(k, alto=0.04)
    _flequillo(k, ((-0.13, 0.16), (0.13, 0.16)))
    c = HEAD_C
    k.sphere(0.13, (0, 0.13, c[2] + 0.30), Z("Pelo", 0.92), seg=14, rings=9)
    k.sphere(0.08, (0.03, 0.10, c[2] + 0.38), Z("Pelo", 1.0), seg=10, rings=6)


def pelo_melena(k: Kit):
    _casco(k, alto=0.05, atras=0.04)
    _flequillo(k)
    c = HEAD_C
    k.sphere(0.27, (0, 0.10, c[2] - 0.12), Z("Pelo", 0.84), scale=(1.12, 0.75, 1.15), seg=14, rings=9)   # espalda
    for s in (-1, 1):
        k.sphere(0.12, (s * 0.25, -0.02, c[2] - 0.12), Z("Pelo", 0.88), scale=(0.6, 0.85, 1.6), seg=10, rings=7)


def pelo_trenzas(k: Kit):
    _casco(k, alto=0.04)
    _flequillo(k, ((-0.1, 0.17), (0.1, 0.17)))
    c = HEAD_C
    for s in (-1, 1):
        for i in range(5):
            k.sphere(0.06 - i * 0.004, (s * (0.25 + i * 0.012), 0.02 - i * 0.025, c[2] - 0.12 - i * 0.075),
                     Z("Pelo", 0.92 if i % 2 else 0.84), seg=8, rings=6)
        k.sphere(0.03, (s * 0.31, -0.10, c[2] - 0.5), Z("Ropa1", 0.9), seg=8, rings=5)                      # lazo


PEINADOS = {"corto": pelo_corto, "despeinado": pelo_despeinado, "coleta": pelo_coleta,
            "mono": pelo_mono, "melena": pelo_melena, "trenzas": pelo_trenzas}


# --- Accesorios (hueso head) -----------------------------------------------------------------------

def acc_sombrero_paja(k: Kit):
    c = HEAD_C
    paja, paja_dk, cinta = hexc("e9c77b"), hexc("c9a35a"), hexc("c84336")
    k.cyl(0.46, 0.46, 0.025, (0, 0.03, c[2] + 0.25), paja, rot=(-0.08, 0, 0), seg=20)
    k.torus(0.455, 0.014, (0, 0.03, c[2] + 0.25), paja_dk, rot=(-0.08, 0, 0), seg=24, tube=4)
    k.cyl(0.27, 0.23, 0.17, (0, 0.04, c[2] + 0.34), paja, rot=(-0.08, 0, 0), seg=16)
    k.cyl(0.235, 0.235, 0.02, (0, 0.05, c[2] + 0.42), paja_dk, rot=(-0.08, 0, 0), seg=16)
    k.cyl(0.272, 0.268, 0.05, (0, 0.035, c[2] + 0.29), cinta, rot=(-0.08, 0, 0), seg=16)


def acc_panuelo(k: Kit):
    c = HEAD_C
    tela = hexc("3f8f6a")
    k.torus(0.29, 0.035, (0, 0.03, c[2] + 0.15), tela, rot=(-0.38, 0, 0), seg=20, tube=6)
    k.sphere(0.07, (0.12, 0.29, c[2] + 0.09), tela, scale=(1.0, 1.3, 0.6), seg=8, rings=6)
    for s in (-1, 1):
        k.limb((0.12, 0.31, c[2] + 0.08), (0.12 + s * 0.06, 0.36, c[2] - 0.08), 0.03, 0.012, tela, seg=6)


def acc_gafas(k: Kit):
    marco, vidrio = hexc("3a2c26"), hexc("cfe8f2")
    for s in (-1, 1):
        g = on_head(s * HEAD_R * 0.34, 0.0, 1.12)
        k.torus(0.075, 0.012, g, marco, rot=(math.pi / 2, 0, 0), seg=16, tube=5)
        k.cyl(0.07, 0.07, 0.006, g, vidrio, rot=(math.pi / 2, 0, 0), seg=14)
        k.limb(on_head(s * HEAD_R * 0.68, 0.02, 1.08), (s * HEAD_R * 0.98, 0.04, HEAD_C[2] + 0.02), 0.008, 0.008, marco)
    k.limb(on_head(-0.03, 0.01, 1.14), on_head(0.03, 0.01, 1.14), 0.01, 0.01, marco)


def acc_flor(k: Kit):
    c = HEAD_C
    centro, petalo = hexc("ffd34d"), hexc("f29bc7")
    base = Vector((0.24, -0.08, c[2] + 0.2))
    for i in range(5):
        a = i * math.tau / 5
        k.sphere(0.035, base + Vector((math.cos(a) * 0.04, -0.02, math.sin(a) * 0.04)), petalo,
                 scale=(1.0, 0.5, 1.0), seg=8, rings=5)
    k.sphere(0.025, base + Vector((0, -0.035, 0)), centro, seg=8, rings=5)


ACCESORIOS = {"sombrero_paja": acc_sombrero_paja, "panuelo": acc_panuelo, "gafas": acc_gafas, "flor": acc_flor}


# --- Ropa (encima de la básica; depende del cuerpo) -----------------------------------------------

def ropa_peto(k: Kit, p: dict):
    """Peto vaquero de granjero (Ropa2, como el pantalón) con tirantes y botones."""
    k.bone = "body"
    tb = p["torso_bot"]
    k.box((0.26, 0.04, 0.22), (0, -tb - 0.015, 0.60), ROPA2, rot=(-0.06, 0, 0), bevel=0.015)       # pechera
    k.box((0.13, 0.025, 0.08), (0, -tb - 0.04, 0.62), Z("Ropa2", 0.75), bevel=0.01)                # bolsillo
    for s in (-1, 1):
        k.limb((s * 0.10, -tb - 0.03, 0.70), (s * 0.12, -0.05, 0.83), 0.022, 0.022, ROPA2, seg=6)  # tirantes
        k.limb((s * 0.12, 0.05, 0.83), (s * 0.09, tb + 0.02, 0.55), 0.022, 0.022, ROPA2, seg=6)
        k.sphere(0.02, (s * 0.10, -tb - 0.045, 0.70), BRASS, seg=6, rings=4)                         # botones
    k.cyl(tb + 0.02, tb + 0.022, 0.08, (0, 0, 0.47), ROPA2, seg=16)
    k.bone = "legs"
    k.cyl(p["hip_r"] + 0.008, p["hip_r"] + 0.012, 0.13, (0, 0, HIP_Z + 0.04), ROPA2, seg=16)


def ropa_chaleco(k: Kit, p: dict):
    """Chaleco de aventurero (Ropa2) con bolsa al cinto."""
    k.bone = "body"
    tb, tt = p["torso_bot"], p["torso_top"]
    for s in (-1, 1):
        k.box((0.12, 0.035, 0.32), (s * 0.09, -tb - 0.012, 0.64), ROPA2, rot=(-0.1, 0, s * -0.08), bevel=0.012)
        k.box((0.05, 0.03, 0.10), (s * 0.08, -tb - 0.03, 0.56), Z("Ropa2", 0.7), bevel=0.008)       # bolsillos
    k.box((0.36, 0.04, 0.34), (0, tt * 0.8, 0.64), ROPA2, rot=(0.08, 0, 0), bevel=0.015)           # espalda
    k.box((0.12, 0.08, 0.10), (-tb - 0.02, -0.04, 0.44), hexc("8a5a34"), rot=(0, 0, 0.2), bevel=0.02)   # bolsa
    k.sphere(0.018, (-tb - 0.06, -0.09, 0.46), BRASS, seg=6, rings=4)


def ropa_vestido(k: Kit, p: dict):
    """Vestido (Ropa1, como la camisa) con delantal claro."""
    k.bone = "legs"
    k.cyl(0.33, p["hip_r"] + 0.01, 0.30, (0, 0, 0.32), ROPA1, seg=18)
    k.torus(0.325, 0.016, (0, 0, 0.175), Z("Ropa1", 0.8), seg=22, tube=5)
    k.box((0.24, 0.03, 0.24), (0, -0.27, 0.33), hexc("fdf6ea"), rot=(0.3, 0, 0), bevel=0.014)        # delantal
    k.bone = "body"
    k.cyl(p["torso_bot"] + 0.012, p["torso_bot"] + 0.014, 0.06, (0, 0, 0.48), Z("Ropa1", 0.8), seg=16)   # faja


ROPAS = {"peto": ropa_peto, "chaleco": ropa_chaleco, "vestido": ropa_vestido}


# --- Registro y exportación -----------------------------------------------------------------------

def _pieza(fn, *args):
    def build():
        k = Kit(split=True)
        k.bone = "head"
        fn(k, *args)
        return k.finish("pieza")
    return build


def builders() -> dict:
    b = {}
    for t in CUERPOS:
        b["cuerpo_" + t] = (lambda t=t: [build_cuerpo(t)], "base/cuerpo_%s.glb" % t)
    for n, fn in PEINADOS.items():
        b["pelo_" + n] = (_pieza(fn), "pelo/%s.glb" % n)
    for n, fn in ACCESORIOS.items():
        b["acc_" + n] = (_pieza(fn), "accesorios/%s.glb" % n)
    for n, fn in ROPAS.items():
        for t, p in CUERPOS.items():
            b["ropa_%s_%s" % (n, t)] = (_pieza(fn, p), "ropa/%s_%s.glb" % (n, t))
    return b


def clear_scene():
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob, do_unlink=True)
    for coll in (bpy.data.meshes, bpy.data.armatures, bpy.data.actions):
        for item in list(coll):
            coll.remove(item)


def export(objs: list, path: str):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    rig = objs[0].parent if objs[0].parent and objs[0].parent.type == "ARMATURE" else None
    for ob in objs:
        ob.select_set(True)
    if rig:
        rig.select_set(True)
    bpy.context.view_layer.objects.active = rig or objs[0]
    kwargs = dict(filepath=path, export_format="GLB", use_selection=True,
                  export_apply=(rig is None), export_yup=True, export_vertex_color="ACTIVE")
    if rig:
        kwargs.update(export_animations=True, export_animation_mode="ACTIONS",
                      export_force_sampling=True, export_frame_range=False, export_skins=True)
    else:
        kwargs.update(export_animations=False)
    bpy.ops.export_scene.gltf(**kwargs)
    tris = sum(len(p.vertices) - 2 for ob in objs for p in ob.data.polygons)
    extra = " acciones=%s" % [a.name for a in bpy.data.actions] if rig else ""
    print("guardado %s (%d triángulos)%s" % (path, tris, extra))


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["assets/personajes"]
    out_dir, names = args[0], args[1:]
    todos = builders()
    for n in names or list(todos):
        clear_scene()
        fn, rel = todos[n]
        export(fn(), os.path.join(out_dir, rel))

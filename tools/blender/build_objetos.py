"""Objetos de inventario de Raíces del Valle: modelo para la mano y su icono.

    blender -b --python tools/blender/build_objetos.py -- assets [nombre ...]

Usa el Kit de build_personajes.py (mismo estilo, paleta sin texturas). Por cada objeto:
    assets/objetos/<id>.glb    pieza para la mano derecha: un objeto llamado "hand.R" en coordenadas
                               del personaje, que PersonajeModular cuelga del hueso con BoneAttachment3D
    assets/iconos/<id>.png     icono de 128 px con fondo transparente

Cada objeto se modela en su propio espacio con el AGARRE en el origen y el mango a lo largo de -Y
(hacia delante). Después se coloca en la mano inclinado hacia abajo (INCLINACION).
"""
import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_personajes as bp  # noqa: E402
from build_personajes import Kit, hexc  # noqa: E402

MADERA, MADERA_DK = hexc("a67b4b"), hexc("7a5532")
HIERRO, HIERRO_DK = hexc("9aa0a8"), hexc("5e636b")
COBRE, COBRE_DK = hexc("c98a4b"), hexc("8f5a2c")
TELA, TELA_DK, CUERDA = hexc("d9c08a"), hexc("a88d58"), hexc("8a6a3e")
HOJA, HOJA_DK = hexc("5fae4a"), hexc("3f7f34")
NABO, NABO_HI = hexc("c8cdfa"), hexc("eef0ff")

# Mano derecha del personaje (lado -X) y cuánto se inclina el objeto hacia el suelo al sostenerlo.
MANO_R = Vector((-bp.HAND[0], bp.HAND[1], bp.HAND[2] - 0.03))
INCLINACION = math.radians(35)


def azada(k: Kit):
    k.limb((0, 0.08, 0), (0, -0.62, 0), 0.022, 0.02, MADERA)                     # mango
    k.sphere(0.03, (0, 0.08, 0), MADERA_DK, seg=8, rings=5)                     # pomo
    k.box((0.05, 0.06, 0.05), (0, -0.62, 0), HIERRO_DK, bevel=0.01)             # anilla
    k.box((0.16, 0.025, 0.14), (0, -0.66, -0.07), HIERRO, rot=(0.25, 0, 0), bevel=0.008)   # hoja
    k.box((0.16, 0.012, 0.025), (0, -0.675, -0.14), HIERRO_DK, rot=(0.25, 0, 0))           # filo


def regadera(k: Kit):
    # Se sostiene del asa de arriba; el cuerpo cuelga y el pico mira hacia delante (-Y).
    c = Vector((0, 0, -0.15))
    k.cyl(0.11, 0.1, 0.18, c, COBRE, seg=14)
    k.cyl(0.112, 0.112, 0.02, c + Vector((0, 0, 0.08)), COBRE_DK, seg=14)       # borde
    k.cyl(0.112, 0.112, 0.02, c + Vector((0, 0, -0.08)), COBRE_DK, seg=14)
    k.torus(0.07, 0.014, (0, 0.0, -0.02), COBRE_DK, rot=(0, math.pi / 2, 0), arc=0.5, seg=10, tube=5)  # asa
    k.limb(c + Vector((0, -0.08, -0.03)), (0, -0.28, -0.0), 0.028, 0.016, COBRE)  # pico
    k.cyl(0.035, 0.02, 0.04, (0, -0.30, 0.01), COBRE_DK, rot=(math.radians(-60), 0, 0), seg=10)   # alcachofa


FRESA, FRESA_DK, PEPITA = hexc("e0484f"), hexc("a82e3a"), hexc("f5e08a")
ZANAHORIA, ZANAHORIA_DK = hexc("f0a03a"), hexc("c8741f")


def bolsa_semillas(k: Kit, tela=TELA, marca=hexc("6b4a2f")):
    k.sphere(0.09, (0, -0.02, -0.1), tela, scale=(1.0, 0.85, 1.1), seg=12, rings=8)
    k.cyl(0.045, 0.06, 0.05, (0, -0.02, -0.01), TELA_DK, seg=10)                # cuello fruncido
    k.torus(0.05, 0.012, (0, -0.02, -0.02), CUERDA, seg=12, tube=4)
    for x, z in ((-0.03, -0.08), (0.035, -0.12), (0.0, -0.15)):
        k.sphere(0.014, (x, -0.088, z), marca, scale=(1, 0.5, 1), seg=6, rings=4)   # semillas dibujadas


def nabo_lunar(k: Kit):
    k.sphere(0.075, (0, -0.06, -0.06), NABO, scale=(1.0, 1.0, 0.95), seg=12, rings=8)
    k.cyl(0.03, 0.0, 0.06, (0, -0.06, -0.15), NABO, seg=8)                       # raíz
    k.sphere(0.03, (0.025, -0.115, -0.03), NABO_HI, seg=6, rings=4)              # brillo lunar
    for a in (-0.5, 0.0, 0.5):
        k.sphere(0.03, (math.sin(a) * 0.03, -0.06, 0.04), HOJA if a else HOJA_DK,
                 scale=(0.6, 0.35, 1.8), rot=(0, a, 0), seg=8, rings=5)


def fresa_rocio(k: Kit):
    # Forma de corazón: ancha arriba y en punta abajo.
    k.cyl(0.012, 0.075, 0.15, (0, -0.06, -0.1), FRESA, seg=12)
    k.sphere(0.076, (0, -0.06, -0.04), FRESA, scale=(1.0, 1.0, 0.6), seg=12, rings=8)
    for i in range(7):
        a = i * math.tau / 7 + 0.3
        z = -0.07 - (i % 2) * 0.05
        r = 0.062 if i % 2 == 0 else 0.042
        k.sphere(0.008, (math.sin(a) * r, -0.06 + math.cos(a) * r, z), PEPITA, seg=5, rings=3)
    k.sphere(0.012, (0.035, -0.11, -0.06), hexc("cfefff"), seg=6, rings=4)       # gota de rocío
    for i in range(5):
        a = i * math.tau / 5
        k.sphere(0.024, (math.sin(a) * 0.04, -0.06 + math.cos(a) * 0.04, 0.0), HOJA_DK,
                 scale=(1.4, 1.4, 0.35), seg=6, rings=4)                         # sépalos
    k.cyl(0.008, 0.008, 0.04, (0, -0.06, 0.02), HOJA_DK, seg=6)                  # rabito


def zanahoria_sol(k: Kit):
    k.cyl(0.01, 0.055, 0.22, (0, -0.06, -0.12), ZANAHORIA, seg=10)
    k.sphere(0.055, (0, -0.06, -0.01), ZANAHORIA, scale=(1, 1, 0.4), seg=10, rings=6)
    for z, x in ((-0.07, 1), (-0.12, -1), (-0.17, 1)):
        k.box((0.02, 0.006, 0.004), (x * 0.03, -0.11 + abs(z) * 0.12, z), ZANAHORIA_DK)   # marcas
    for a in (-0.45, 0.0, 0.45):
        k.sphere(0.025, (math.sin(a) * 0.03, -0.06, 0.05), HOJA if a else HOJA_DK,
                 scale=(0.5, 0.3, 2.0), rot=(0, a, 0), seg=8, rings=5)


OBJETOS = {
    "azada": azada, "regadera": regadera,
    "semillas_nabo_lunar": bolsa_semillas, "nabo_lunar": nabo_lunar,
    "semillas_fresa_rocio": lambda k: bolsa_semillas(k, hexc("e8b4b0"), FRESA_DK), "fresa_rocio": fresa_rocio,
    "semillas_zanahoria_sol": lambda k: bolsa_semillas(k, hexc("f0d29a"), ZANAHORIA_DK), "zanahoria_sol": zanahoria_sol,
}
# Objetos que cuelgan sin inclinar (la regadera, las bolsas y los cultivos van rectos).
SIN_INCLINAR = {n for n in OBJETOS if n not in ("azada",)}


def construir(nombre: str) -> bpy.types.Object:
    k = Kit(split=True)
    k.bone = "hand.R"
    OBJETOS[nombre](k)
    return k.finish(nombre)[0]


def render_icono(ob: bpy.types.Object, path: str, tam: int = 128):
    sc = bpy.context.scene
    pts = [ob.matrix_world @ Vector(c) for c in ob.bound_box]
    mn = Vector([min(p[i] for p in pts) for i in range(3)])
    mx = Vector([max(p[i] for p in pts) for i in range(3)])
    ctr, h = (mn + mx) / 2, max(mx - mn)
    cam = bpy.data.objects.new("cam_icono", bpy.data.cameras.new("cam_icono"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = h * 1.25
    d = Vector((1.0, -1.2, 0.8)).normalized() * h * 4
    cam.location = ctr + d
    cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
    sol = bpy.data.objects.new("sol_icono", bpy.data.lights.new("sol_icono", "SUN"))
    sc.collection.objects.link(sol)
    sol.rotation_euler = (math.radians(40), math.radians(15), math.radians(30))
    sol.data.energy = 5.0
    if sc.world is None:
        sc.world = bpy.data.worlds.new("mundo_icono")
    sc.world.use_nodes = True
    bg = next(n for n in sc.world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs[1].default_value = 1.6
    for motor in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE"):
        try:
            sc.render.engine = motor
            break
        except TypeError:
            pass
    sc.render.film_transparent = True
    sc.render.resolution_x = sc.render.resolution_y = tam
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"
    sc.render.filepath = path
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(cam, do_unlink=True)
    bpy.data.objects.remove(sol, do_unlink=True)


def colocar_en_mano(ob: bpy.types.Object, nombre: str):
    inclinacion = 0.0 if nombre in SIN_INCLINAR else INCLINACION
    m = Matrix.Translation(MANO_R) @ Matrix.Rotation(inclinacion, 4, "X")
    ob.data.transform(m)
    ob.data.update()


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["assets"]
    out_dir, nombres = args[0], args[1:] or list(OBJETOS)
    for n in nombres:
        bp.clear_scene()
        ob = construir(n)
        render_icono(ob, os.path.join(out_dir, "iconos", n + ".png"))
        colocar_en_mano(ob, n)
        bp.export([ob], os.path.join(out_dir, "objetos", n + ".glb"))

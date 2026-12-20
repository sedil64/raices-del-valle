@tool
class_name AparienciaPersonaje
extends Resource
## Lo que el jugador elige en el creador de personaje (y lo que define a cada NPC).
## Las piezas vienen de assets/personajes/, generadas con tools/blender/build_personajes.py.

const CUERPOS: Array[StringName] = [&"a", &"b"]
const PEINADOS: Array[StringName] = [&"corto", &"despeinado", &"coleta", &"mono", &"melena", &"trenzas"]
const ROPAS: Array[StringName] = [&"", &"peto", &"chaleco", &"vestido"]
const ACCESORIOS: Array[StringName] = [&"sombrero_paja", &"panuelo", &"gafas", &"flor"]

const TONOS_PIEL: Array[Color] = [
	Color("f8dccb"), Color("f6d3bd"), Color("efc09b"), Color("d99f78"), Color("b07a55"), Color("7a4e34"),
]
const COLORES_PELO: Array[Color] = [
	Color("2b211c"), Color("6b4a2f"), Color("b2702e"), Color("e3c27a"),
	Color("b23a1c"), Color("d9d4cc"), Color("4f7bd1"), Color("9a6ad1"),
]
const COLORES_OJOS: Array[Color] = [Color("3b6fb6"), Color("4e8a4a"), Color("6b4a2f"), Color("8a5fbf")]

@export var nombre := ""
@export_enum("a", "b") var cuerpo: String = "a"
@export var piel := Color("efc09b")
@export var peinado: StringName = &"corto"
@export var pelo := Color("6b4a2f")
@export var ojos := Color("3b6fb6")
## Prenda que va encima de la camisa y el pantalón ("" = solo ropa básica).
@export var ropa: StringName = &""
@export var ropa1 := Color("e9dcc0")
@export var ropa2 := Color("4f6b8a")
@export var calzado := Color("5a3b26")
@export var accesorios: Array[StringName] = []


func color_de_zona(zona: StringName) -> Color:
	match zona:
		&"Piel": return piel
		&"Pelo": return pelo
		&"Ojos": return ojos
		&"Ropa1": return ropa1
		&"Ropa2": return ropa2
		&"Calzado": return calzado
	return Color.WHITE


static func aleatoria(rng: RandomNumberGenerator) -> AparienciaPersonaje:
	var a := AparienciaPersonaje.new()
	a.cuerpo = String(CUERPOS[rng.randi() % CUERPOS.size()])
	a.piel = TONOS_PIEL[rng.randi() % TONOS_PIEL.size()]
	a.peinado = PEINADOS[rng.randi() % PEINADOS.size()]
	a.pelo = COLORES_PELO[rng.randi() % COLORES_PELO.size()]
	a.ojos = COLORES_OJOS[rng.randi() % COLORES_OJOS.size()]
	a.ropa = ROPAS[rng.randi() % ROPAS.size()]
	a.ropa1 = Color.from_hsv(rng.randf(), rng.randf_range(0.1, 0.45), rng.randf_range(0.75, 0.95))
	a.ropa2 = Color.from_hsv(rng.randf(), rng.randf_range(0.3, 0.6), rng.randf_range(0.35, 0.65))
	a.calzado = Color.from_hsv(rng.randf_range(0.03, 0.1), rng.randf_range(0.4, 0.6), rng.randf_range(0.2, 0.4))
	if rng.randf() < 0.5:
		a.accesorios.append(ACCESORIOS[rng.randi() % ACCESORIOS.size()])
	return a

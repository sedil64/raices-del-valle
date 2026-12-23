class_name FarmGrid
extends Node3D
## Cuadrícula de la granja: guarda el estado de cada celda y la dibuja.
## El estado es puro dato (Diccionario), así que guardarlo en el M1 será trivial.

const TAM_CELDA := 1.0
const CULTIVOS := "res://assets/cultivos/%s.glb"
## Cuánto se entierra la raíz de cada cultivo maduro.
const HUNDIR := {&"zanahoria_sol": 0.13, &"nabo_lunar": 0.05}
const ALTO_TIERRA := 0.07  # lo que sobresalen los surcos de tierra.glb

## Zona donde se puede labrar, en celdas.
@export var area := Rect2i(-5, -3, 10, 7)
## Semilla que se planta en el M0 (en el M2 vendrá del inventario).
@export var semilla_actual: CropData

## Vector2i -> { regada: bool, cultivo: CropData | null, etapa: int, dias: int }
var celdas: Dictionary = {}
var _nodos: Dictionary = {}  # Vector2i -> Node3D

var _mat_labrada := _mat(Color(0.42, 0.28, 0.18))
var _mat_regada := _mat(Color(0.23, 0.15, 0.1), 0.55)
var _mat_semilla := _mat(Color(0.8, 0.66, 0.42))


func _ready() -> void:
	add_to_group("guardable")
	TimeManager.nuevo_dia.connect(_on_nuevo_dia)


# --- Coordenadas ---------------------------------------------------------

func celda_desde_pos(pos: Vector3) -> Vector2i:
	var local := to_local(pos)
	return Vector2i(floori(local.x / TAM_CELDA), floori(local.z / TAM_CELDA))


func centro_celda(celda: Vector2i) -> Vector3:
	return to_global(Vector3((celda.x + 0.5) * TAM_CELDA, 0.0, (celda.y + 0.5) * TAM_CELDA))


func es_cultivable(celda: Vector2i) -> bool:
	return area.has_point(celda)


func esta_labrada(celda: Vector2i) -> bool:
	return celdas.has(celda)


func esta_madura(celda: Vector2i) -> bool:
	var c: Dictionary = celdas.get(celda, {})
	return c.get("cultivo") != null and c.etapa >= (c.cultivo as CropData).etapa_madura()


# --- Acciones -------------------------------------------------------------

## Usa una herramienta sobre una celda. Devuelve un mensaje para el HUD ("" si no hay nada que decir).
func usar_herramienta(celda: Vector2i, herramienta: StringName) -> String:
	match herramienta:
		&"azada":
			if not es_cultivable(celda):
				return "Aquí la tierra está demasiado dura."
			if esta_labrada(celda):
				return ""
			celdas[celda] = {"regada": false, "cultivo": null, "etapa": 0, "dias": 0}
		&"semillas":
			var error := puede_sembrar(celda)
			if error == "" and semilla_actual:
				sembrar(celda, semilla_actual)
			return error
		&"regadera":
			if not esta_labrada(celda):
				return ""
			celdas[celda].regada = true
		_:
			return ""
	_actualizar_visual(celda)
	return ""


## "" si se puede sembrar en la celda; si no, el motivo (o " " si no hace falta decir nada).
func puede_sembrar(celda: Vector2i) -> String:
	if not esta_labrada(celda):
		return "Primero hay que labrar."
	if celdas[celda].cultivo != null:
		return " "
	return ""


func sembrar(celda: Vector2i, cultivo: CropData) -> bool:
	if puede_sembrar(celda) != "":
		return false
	celdas[celda].cultivo = cultivo
	celdas[celda].etapa = 0
	celdas[celda].dias = 0
	_actualizar_visual(celda)
	return true


func cultivo_maduro(celda: Vector2i) -> CropData:
	return celdas[celda].cultivo if esta_madura(celda) else null


## Cosecha si está maduro y devuelve el cultivo (null si no había nada que cosechar).
func cosechar(celda: Vector2i) -> CropData:
	if not esta_madura(celda):
		return null
	var c: Dictionary = celdas[celda]
	var cultivo: CropData = c.cultivo
	if cultivo.etapa_rebrote >= 0:
		c.etapa = cultivo.etapa_rebrote
		c.dias = 0
	else:
		c.cultivo = null
		c.etapa = 0
		c.dias = 0
	_actualizar_visual(celda)
	EventBus.cultivo_cosechado.emit(cultivo)
	return cultivo


# --- Paso del día --------------------------------------------------------

func _on_nuevo_dia(_dia: int) -> void:
	for celda in celdas:
		var c: Dictionary = celdas[celda]
		var cultivo: CropData = c.cultivo
		if cultivo != null and c.regada and c.etapa < cultivo.etapa_madura():
			c.dias += 1
			if c.dias >= cultivo.dias_por_etapa[c.etapa]:
				c.etapa += 1
				c.dias = 0
		c.regada = false
		_actualizar_visual(celda)


# --- Guardado ------------------------------------------------------------------

func guardar_estado() -> Dictionary:
	var lista := []
	for celda: Vector2i in celdas:
		var c: Dictionary = celdas[celda]
		var cultivo: CropData = c.cultivo
		lista.append({
			"x": celda.x, "y": celda.y, "regada": c.regada,
			"cultivo": cultivo.resource_path if cultivo else "",
			"etapa": c.etapa, "dias": c.dias,
		})
	return {"celdas": lista}


func cargar_estado(d: Dictionary) -> void:
	for celda in celdas.keys():
		celdas.erase(celda)
		_actualizar_visual(celda)
	for e: Dictionary in d.get("celdas", []):
		var celda := Vector2i(int(e.x), int(e.y))
		var ruta: String = e.get("cultivo", "")
		celdas[celda] = {
			"regada": bool(e.get("regada", false)),
			"cultivo": load(ruta) as CropData if ruta != "" else null,
			"etapa": int(e.get("etapa", 0)),
			"dias": int(e.get("dias", 0)),
		}
		_actualizar_visual(celda)


# --- Visuales --------------------------------------------------------------

func _actualizar_visual(celda: Vector2i) -> void:
	if _nodos.has(celda):
		_nodos[celda].queue_free()
		_nodos.erase(celda)
	if not celdas.has(celda):
		return
	var c: Dictionary = celdas[celda]
	var raiz := Node3D.new()
	add_child(raiz)
	raiz.global_position = centro_celda(celda)
	_nodos[celda] = raiz

	var suelo := _modelo("tierra")
	for m: MeshInstance3D in suelo.find_children("*", "MeshInstance3D", true, false):
		m.material_override = _mat_regada if c.regada else _mat_labrada
	raiz.add_child(suelo)

	var cultivo: CropData = c.cultivo
	if cultivo == null:
		return
	if c.etapa == 0:
		for p: Vector3 in [Vector3(-0.14, 0, 0.1), Vector3(0.13, 0, 0.14), Vector3(0.0, 0, -0.14)]:
			raiz.add_child(_esfera(0.045, _mat_semilla, p + Vector3(0, ALTO_TIERRA, 0)))
		return
	var planta: Node3D
	if c.etapa >= cultivo.etapa_madura():
		if ResourceLoader.exists(CULTIVOS % cultivo.id):
			planta = _modelo(cultivo.id)
		else:  # cultivo sin modelo propio todavía
			planta = _modelo("planta_joven")
			planta.add_child(_esfera(0.16, _mat(cultivo.color_fruto), Vector3(0, 0.12, 0)))
	elif c.etapa == 1:
		planta = _modelo("brote")
		planta.scale = Vector3.ONE * 1.3
	else:
		planta = _modelo("planta_joven")
		planta.scale = Vector3.ONE * (0.9 + 0.2 * (c.etapa - 2))
	planta.position.y = ALTO_TIERRA
	if c.etapa >= cultivo.etapa_madura():
		planta.position.y -= HUNDIR.get(cultivo.id, 0.0)
	# Giro fijo por celda: el huerto no parece copiado y no cambia al regar.
	planta.rotation.y = float(posmod(celda.x * 7 + celda.y * 13, 16)) / 16.0 * TAU
	raiz.add_child(planta)


static func _modelo(nombre: String) -> Node3D:
	return (load(CULTIVOS % nombre) as PackedScene).instantiate()


func _esfera(radio: float, material: Material, pos: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = radio
	s.height = radio * 2.0
	s.radial_segments = 8
	s.rings = 4
	m.mesh = s
	m.position = pos
	m.material_override = material
	return m


static func _mat(color: Color, rugosidad := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rugosidad
	return m

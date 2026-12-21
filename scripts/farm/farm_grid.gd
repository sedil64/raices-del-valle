class_name FarmGrid
extends Node3D
## Cuadrícula de la granja: guarda el estado de cada celda y la dibuja.
## El estado es puro dato (Diccionario), así que guardarlo en el M1 será trivial.

const TAM_CELDA := 1.0

## Zona donde se puede labrar, en celdas.
@export var area := Rect2i(-5, -3, 10, 7)
## Semilla que se planta en el M0 (en el M2 vendrá del inventario).
@export var semilla_actual: CropData

## Vector2i -> { regada: bool, cultivo: CropData | null, etapa: int, dias: int }
var celdas: Dictionary = {}
var _nodos: Dictionary = {}  # Vector2i -> Node3D

var _mat_labrada := _mat(Color(0.36, 0.24, 0.16))
var _mat_regada := _mat(Color(0.2, 0.13, 0.09))
var _mat_semilla := _mat(Color(0.55, 0.42, 0.25))
var _mat_tallo := _mat(Color(0.35, 0.7, 0.3))
var _mat_zona := _mat(Color(0.33, 0.47, 0.22))


func _ready() -> void:
	add_to_group("guardable")
	TimeManager.nuevo_dia.connect(_on_nuevo_dia)
	_dibujar_zona()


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


# --- Visuales (provisionales hasta tener modelos low-poly) ------------------

func _dibujar_zona() -> void:
	var zona := MeshInstance3D.new()
	var plano := PlaneMesh.new()
	plano.size = Vector2(area.size) * TAM_CELDA
	zona.mesh = plano
	zona.material_override = _mat_zona
	zona.position = Vector3(
		(area.position.x + area.size.x * 0.5) * TAM_CELDA, 0.005,
		(area.position.y + area.size.y * 0.5) * TAM_CELDA)
	zona.name = "ZonaCultivable"
	add_child(zona)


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

	var suelo := MeshInstance3D.new()
	var caja := BoxMesh.new()
	caja.size = Vector3(0.94, 0.06, 0.94) * TAM_CELDA
	suelo.mesh = caja
	suelo.position.y = 0.02
	suelo.material_override = _mat_regada if c.regada else _mat_labrada
	raiz.add_child(suelo)

	var cultivo: CropData = c.cultivo
	if cultivo == null:
		return
	var madura: int = cultivo.etapa_madura()
	if c.etapa == 0:
		raiz.add_child(_esfera(0.07, _mat_semilla, 0.08))
		return
	var alto: float = 0.12 + 0.12 * c.etapa
	var tallo := MeshInstance3D.new()
	var cil := CylinderMesh.new()
	cil.top_radius = 0.03
	cil.bottom_radius = 0.05
	cil.height = alto
	cil.radial_segments = 6
	tallo.mesh = cil
	tallo.position.y = 0.05 + alto * 0.5
	tallo.material_override = _mat_tallo
	raiz.add_child(tallo)
	# Hojas: un cono aplanado que crece con la etapa.
	var hojas := MeshInstance3D.new()
	var cono := CylinderMesh.new()
	cono.top_radius = 0.0
	cono.bottom_radius = 0.1 + 0.05 * c.etapa
	cono.height = 0.12
	cono.radial_segments = 5
	hojas.mesh = cono
	hojas.position.y = 0.05 + alto
	hojas.material_override = _mat_tallo
	raiz.add_child(hojas)
	if c.etapa >= madura:
		raiz.add_child(_esfera(0.16, _mat(cultivo.color_fruto), 0.14))


func _esfera(radio: float, material: Material, y: float) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = radio
	s.height = radio * 2.0
	s.radial_segments = 8
	s.rings = 4
	m.mesh = s
	m.position.y = y
	m.material_override = material
	return m


static func _mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	return m

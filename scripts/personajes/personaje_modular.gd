@tool
class_name PersonajeModular
extends Node3D
## Monta un personaje a partir de una AparienciaPersonaje: cuerpo base con esqueleto y
## animaciones, piezas colgadas de los huesos (pelo, ropa, accesorios) y colores por zona.
## Sirve para el protagonista y para los NPCs.

signal accion_terminada(nombre: StringName)

const RUTA := "res://assets/personajes/"
const ZONAS: Array[StringName] = [&"Piel", &"Pelo", &"Ojos", &"Ropa1", &"Ropa2", &"Calzado"]
## Colores fijos: el color va entero en el vértice.
const PALETA := &"Palette"
const BUCLES: Array[StringName] = [&"idle", &"walk", &"run"]

@export var apariencia: AparienciaPersonaje:
	set(v):
		if apariencia and apariencia.changed.is_connected(reconstruir):
			apariencia.changed.disconnect(reconstruir)
		apariencia = v
		if apariencia:
			apariencia.changed.connect(reconstruir)
		if is_node_ready():
			reconstruir()

var esqueleto: Skeleton3D
var animaciones: AnimationPlayer
var _cuerpo: Node3D
var _materiales: Dictionary = {}  # zona -> StandardMaterial3D
var _accion := &""
var _ruta_mano := ""
var _enganches_mano: Array[Node] = []


func _ready() -> void:
	reconstruir()


func reconstruir() -> void:
	if _cuerpo:
		_cuerpo.free()
		_cuerpo = null
	esqueleto = null
	animaciones = null
	if apariencia == null:
		return
	var escena := load(RUTA + "base/cuerpo_%s.glb" % apariencia.cuerpo) as PackedScene
	if escena == null:
		push_error("Falta el cuerpo base: %s" % apariencia.cuerpo)
		return
	_cuerpo = escena.instantiate()
	_cuerpo.name = "Cuerpo"
	add_child(_cuerpo)
	esqueleto = _buscar(_cuerpo, "Skeleton3D") as Skeleton3D
	animaciones = _buscar(_cuerpo, "AnimationPlayer") as AnimationPlayer
	if animaciones:
		animaciones.animation_finished.connect(_on_animacion_terminada)
		for nombre in BUCLES:
			if animaciones.has_animation(nombre):
				animaciones.get_animation(nombre).loop_mode = Animation.LOOP_LINEAR
	_crear_materiales()
	if apariencia.peinado != &"":
		_colgar("pelo/%s.glb" % apariencia.peinado)
	if apariencia.ropa != &"":
		_colgar("ropa/%s_%s.glb" % [apariencia.ropa, apariencia.cuerpo])
	for acc in apariencia.accesorios:
		_colgar("accesorios/%s.glb" % acc)
	_pintar(_cuerpo)
	_enganches_mano.clear()
	if _ruta_mano != "":
		sostener(_ruta_mano)
	reproducir(&"idle")


## Pone un objeto en la mano (ruta a un .glb de assets/objetos/, "" para dejarla vacía).
func sostener(ruta: String) -> void:
	_ruta_mano = ruta
	for e in _enganches_mano:
		if is_instance_valid(e):
			e.queue_free()
	_enganches_mano.clear()
	if ruta == "" or esqueleto == null:
		return
	_enganches_mano = _colgar(ruta)
	for e in _enganches_mano:
		_pintar(e)


# --- Animación --------------------------------------------------------------

## Bucles (idle, walk, run): cambia con un fundido suave.
func reproducir(nombre: StringName, velocidad := 1.0) -> void:
	if animaciones == null or not animaciones.has_animation(nombre) or _accion != &"":
		return
	if animaciones.current_animation != nombre:
		animaciones.play(nombre, 0.15, velocidad)
	else:
		animaciones.speed_scale = velocidad


## Acciones de una vez (swing, water, plant, slash, hurt, wave). Devuelve su duración.
func hacer(nombre: StringName) -> float:
	if animaciones == null or not animaciones.has_animation(nombre):
		return 0.0
	_accion = nombre
	animaciones.speed_scale = 1.0
	animaciones.play(nombre, 0.08)
	return animaciones.get_animation(nombre).length


func ocupado() -> bool:
	return _accion != &""


func _on_animacion_terminada(nombre: StringName) -> void:
	if nombre == _accion:
		_accion = &""
		accion_terminada.emit(nombre)
		reproducir(&"idle")


# --- Montaje ----------------------------------------------------------------

## Cuelga cada malla de la pieza del hueso que lleva su nombre. Devuelve los enganches creados.
## `ruta` es relativa a assets/personajes/ o una ruta res:// completa.
func _colgar(ruta: String) -> Array[Node]:
	var creados: Array[Node] = []
	var escena := load(ruta if ruta.begins_with("res://") else RUTA + ruta) as PackedScene
	if escena == null or esqueleto == null:
		push_warning("Pieza no encontrada: %s" % ruta)
		return creados
	var pieza := escena.instantiate()
	var xf_esqueleto := _transform_relativa(esqueleto, _cuerpo)
	for malla in _mallas(pieza):
		var hueso := _buscar_hueso(_nombre_hueso(malla.name))
		if hueso < 0:
			push_warning("%s: no hay hueso '%s'" % [ruta, malla.name])
			continue
		var enganche := BoneAttachment3D.new()
		enganche.bone_idx = hueso
		esqueleto.add_child(enganche)
		creados.append(enganche)
		var xf_malla := _transform_relativa(malla, pieza)
		var reposo := xf_esqueleto * esqueleto.get_bone_global_rest(hueso)
		malla.owner = null
		malla.get_parent().remove_child(malla)
		enganche.add_child(malla)
		malla.transform = reposo.affine_inverse() * xf_malla
	pieza.free()
	return creados


func _crear_materiales() -> void:
	_materiales.clear()
	for zona in ZONAS:
		var m := StandardMaterial3D.new()
		m.resource_name = zona
		m.vertex_color_use_as_albedo = true  # el vértice trae el sombreado; se multiplica por el color
		m.albedo_color = apariencia.color_de_zona(zona)
		m.roughness = 0.85
		_materiales[zona] = m
	var paleta := StandardMaterial3D.new()
	paleta.resource_name = PALETA
	paleta.vertex_color_use_as_albedo = true
	paleta.roughness = 0.85
	_materiales[PALETA] = paleta


## Cambia los materiales de zona importados por los del color elegido.
func _pintar(raiz: Node) -> void:
	for malla in _mallas(raiz):
		for i in malla.mesh.get_surface_count():
			var mat := malla.mesh.surface_get_material(i)
			if mat and _materiales.has(StringName(mat.resource_name)):
				malla.set_surface_override_material(i, _materiales[StringName(mat.resource_name)])


# --- Utilidades -------------------------------------------------------------

## Godot no admite "." en nombres de nodo y lo cambia por "_" ("hand.R" llega como "hand_R").
func _buscar_hueso(nombre: String) -> int:
	var i := esqueleto.find_bone(nombre)
	var corte := nombre.rfind("_")
	if i < 0 and corte > 0:
		i = esqueleto.find_bone(nombre.left(corte) + "." + nombre.substr(corte + 1))
	return i


static func _nombre_hueso(nombre_nodo: String) -> String:
	# Godot puede añadir sufijos al nombre del nodo al importar ("head2", "head_001").
	var n := nombre_nodo
	while n.length() > 0 and (n[-1].is_valid_int() or n[-1] == "_"):
		n = n.left(-1)
	return n


static func _transform_relativa(nodo: Node3D, raiz: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var n: Node = nodo
	while n and n != raiz:
		if n is Node3D:
			t = (n as Node3D).transform * t
		n = n.get_parent()
	return t


static func _mallas(raiz: Node) -> Array[MeshInstance3D]:
	var res: Array[MeshInstance3D] = []
	if raiz is MeshInstance3D:
		res.append(raiz)
	for hijo in raiz.get_children():
		res.append_array(_mallas(hijo))
	return res


static func _buscar(raiz: Node, clase: String) -> Node:
	if raiz.is_class(clase):
		return raiz
	for hijo in raiz.get_children():
		var r := _buscar(hijo, clase)
		if r:
			return r
	return null

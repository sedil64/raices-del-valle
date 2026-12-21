extends CharacterBody3D
## Jugador del prototipo: se mueve según la cámara, apunta a la celda de delante y usa herramientas.
## El aspecto vive en el nodo "Modelo": cuando llegue el personaje definitivo solo se cambia ese nodo.

const HERRAMIENTAS: Array[StringName] = [&"azada", &"semillas", &"regadera"]
const NOMBRES := {&"azada": "Azada", &"semillas": "Semillas de nabo lunar", &"regadera": "Regadera"}
const ANIMACION := {&"azada": &"swing", &"semillas": &"plant", &"regadera": &"water"}
## Energía que gasta cada uso de herramienta.
const COSTE := {&"azada": 2.0, &"semillas": 0.0, &"regadera": 1.0}

@export var velocidad := 4.0
@export var velocidad_correr := 6.5
@export var alcance := 0.85
@export var granja: FarmGrid
@export var camara_rig: Node3D

var indice_herramienta := 0
var mirando := Vector3.BACK
## Si está bloqueado (diálogos, dormir) no se mueve ni responde a los controles.
var bloqueado := false
var _indicacion := ""

@onready var modelo: Node3D = $Modelo
@onready var personaje: PersonajeModular = $Modelo/Personaje
var _marcador: MeshInstance3D


func _ready() -> void:
	_crear_marcador()
	_anunciar_herramienta.call_deferred()


func _physics_process(delta: float) -> void:
	var entrada := Input.get_vector("mover_izquierda", "mover_derecha", "mover_arriba", "mover_abajo")
	var dir := Vector3(entrada.x, 0.0, entrada.y)
	if camara_rig:
		dir = dir.rotated(Vector3.UP, camara_rig.rotation.y)
	# Mientras dura una acción (cavar, regar...) el personaje no se mueve.
	if personaje.ocupado() or bloqueado:
		dir = Vector3.ZERO
	var corriendo := Input.is_key_pressed(KEY_SHIFT)
	var rapidez := velocidad_correr if corriendo else velocidad
	if dir.length() > 0.05:
		mirando = dir.normalized()
		modelo.rotation.y = lerp_angle(modelo.rotation.y, atan2(mirando.x, mirando.z), 1.0 - exp(-14.0 * delta))
		personaje.reproducir(&"run" if corriendo else &"walk", dir.length())
	else:
		personaje.reproducir(&"idle")
	velocity.x = dir.x * rapidez
	velocity.z = dir.z * rapidez
	velocity.y = 0.0 if is_on_floor() else velocity.y - 20.0 * delta
	move_and_slide()
	_actualizar_marcador()
	_actualizar_indicacion()


func _unhandled_input(evento: InputEvent) -> void:
	if bloqueado:
		return
	if evento.is_action_pressed("usar"):
		_usar()
	elif evento.is_action_pressed("interactuar"):
		var obj := interactuable_cercano()
		if obj:
			obj.interactuar(self)
		else:
			_avisar(granja.interactuar(celda_objetivo()))
	elif evento.is_action_pressed("herramienta_sig"):
		_elegir((indice_herramienta + 1) % HERRAMIENTAS.size())
	elif evento.is_action_pressed("herramienta_ant"):
		_elegir((indice_herramienta - 1 + HERRAMIENTAS.size()) % HERRAMIENTAS.size())
	elif evento.is_action_pressed("dormir_debug"):
		EventBus.dormir_pedido.emit(false)
	else:
		for i in HERRAMIENTAS.size():
			if evento.is_action_pressed("herramienta_%d" % (i + 1)):
				_elegir(i)


func celda_objetivo() -> Vector2i:
	return granja.celda_desde_pos(global_position + mirando * alcance)


## El Interactuable más cercano que esté a su alcance y más o menos delante.
func interactuable_cercano() -> Interactuable:
	var mejor: Interactuable = null
	var mejor_dist := INF
	for n in get_tree().get_nodes_in_group("interactuable"):
		var obj := n as Interactuable
		var hacia := obj.global_position - global_position
		hacia.y = 0.0
		var dist := hacia.length()
		if dist > obj.radio or dist >= mejor_dist:
			continue
		if dist > 0.4 and hacia.normalized().dot(mirando) < 0.2:
			continue
		mejor = obj
		mejor_dist = dist
	return mejor


func herramienta_actual() -> StringName:
	return HERRAMIENTAS[indice_herramienta]


func _usar() -> void:
	if personaje.ocupado():
		return
	var coste: float = COSTE[herramienta_actual()]
	if coste > 0.0 and not EstadoJugador.gastar(coste):
		_avisar("Estás agotado. Deberías irte a dormir.")
		return
	personaje.hacer(ANIMACION[herramienta_actual()])
	_avisar(granja.usar_herramienta(celda_objetivo(), herramienta_actual()))


func _elegir(i: int) -> void:
	indice_herramienta = i
	_anunciar_herramienta()


func _anunciar_herramienta() -> void:
	EventBus.herramienta_cambiada.emit(indice_herramienta, NOMBRES[herramienta_actual()])


func _avisar(texto: String) -> void:
	if texto != "":
		EventBus.mensaje.emit(texto)


func _actualizar_indicacion() -> void:
	var obj := interactuable_cercano() if not bloqueado else null
	var texto := ""
	if obj:
		texto = "E: %s" % obj.texto
	elif granja.esta_madura(celda_objetivo()):
		texto = "E: Cosechar"
	if texto != _indicacion:
		_indicacion = texto
		EventBus.indicacion.emit(texto)


## Coloca al jugador (al despertar o al cargar) mirando hacia `direccion`.
func colocar(pos: Vector3, direccion := Vector3.BACK) -> void:
	global_position = pos
	velocity = Vector3.ZERO
	mirando = direccion.normalized()
	modelo.rotation.y = atan2(mirando.x, mirando.z)


func _crear_marcador() -> void:
	_marcador = MeshInstance3D.new()
	var caja := BoxMesh.new()
	caja.size = Vector3(0.98, 0.02, 0.98)
	_marcador.mesh = caja
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1, 1, 0.7, 0.35)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_marcador.material_override = m
	_marcador.top_level = true
	add_child(_marcador)


func _actualizar_marcador() -> void:
	var celda := celda_objetivo()
	_marcador.global_position = granja.centro_celda(celda) + Vector3(0, 0.07, 0)
	_marcador.visible = granja.es_cultivable(celda) or granja.esta_labrada(celda)

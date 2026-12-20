extends CharacterBody3D
## Jugador del prototipo: se mueve según la cámara, apunta a la celda de delante y usa herramientas.
## El aspecto vive en el nodo "Modelo": cuando llegue el personaje definitivo solo se cambia ese nodo.

const HERRAMIENTAS: Array[StringName] = [&"azada", &"semillas", &"regadera"]
const NOMBRES := {&"azada": "Azada", &"semillas": "Semillas de nabo lunar", &"regadera": "Regadera"}
const ANIMACION := {&"azada": &"swing", &"semillas": &"plant", &"regadera": &"water"}

@export var velocidad := 4.0
@export var velocidad_correr := 6.5
@export var alcance := 0.85
@export var granja: FarmGrid
@export var camara_rig: Node3D

var indice_herramienta := 0
var mirando := Vector3.BACK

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
	if personaje.ocupado():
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


func _unhandled_input(evento: InputEvent) -> void:
	if evento.is_action_pressed("usar"):
		_usar()
	elif evento.is_action_pressed("interactuar"):
		_avisar(granja.interactuar(celda_objetivo()))
	elif evento.is_action_pressed("herramienta_sig"):
		_elegir((indice_herramienta + 1) % HERRAMIENTAS.size())
	elif evento.is_action_pressed("herramienta_ant"):
		_elegir((indice_herramienta - 1 + HERRAMIENTAS.size()) % HERRAMIENTAS.size())
	elif evento.is_action_pressed("dormir_debug"):
		TimeManager.dormir()
	else:
		for i in HERRAMIENTAS.size():
			if evento.is_action_pressed("herramienta_%d" % (i + 1)):
				_elegir(i)


func celda_objetivo() -> Vector2i:
	return granja.celda_desde_pos(global_position + mirando * alcance)


func herramienta_actual() -> StringName:
	return HERRAMIENTAS[indice_herramienta]


func _usar() -> void:
	if personaje.ocupado():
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

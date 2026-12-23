class_name Vecino
extends Interactuable
## Un vecino del pueblo: camina hasta el punto que le toca según su horario y habla con E.

const VELOCIDAD := 1.7
const ALTURA_MALLA := 0.5  # la malla de navegación queda dos celdas por encima del suelo
const DISTANCIA_PASO := 0.9  # si tiene al jugador justo delante, espera

@export var datos: NPCData
## Nodo con los Marker3D de los horarios.
@export var puntos: Node3D

var lugar := ""
## Dentro de su casa: no se ve ni se le puede hablar.
var dentro := false
var _destino: Marker3D
var _llego := true
var _turno := 0
var _saludado_en := ""

var personaje: PersonajeModular
var _agente: NavigationAgent3D
var _colision: CollisionShape3D


func _ready() -> void:
	super()
	add_to_group("vecinos")
	personaje = PersonajeModular.new()
	# Los modelos detallados son los del protagonista; las piezas sueltas dan caras y ropa distintas.
	personaje.usar_modelos_detallados = false
	personaje.apariencia = datos.apariencia
	personaje.scale = Vector3.ONE * datos.escala
	add_child(personaje)
	var cuerpo := AnimatableBody3D.new()
	cuerpo.sync_to_physics = false
	_colision = CollisionShape3D.new()
	var forma := CapsuleShape3D.new()
	forma.radius = 0.28
	forma.height = 1.3
	_colision.shape = forma
	_colision.position.y = 0.65
	cuerpo.add_child(_colision)
	add_child(cuerpo)
	_agente = NavigationAgent3D.new()
	_agente.path_desired_distance = 0.35
	_agente.path_height_offset = ALTURA_MALLA
	_agente.target_desired_distance = 0.3
	add_child(_agente)
	TimeManager.minuto_cambiado.connect(func(_m: int): _revisar_horario())
	TimeManager.nuevo_dia.connect(func(_d: int): colocar_ahora())
	SaveManager.partida_cargada.connect(colocar_ahora)
	colocar_ahora()


func texto_actual() -> String:
	return "Hablar con %s" % datos.nombre


func interactuar(quien: Node) -> void:
	var hacia: Vector3 = quien.global_position - global_position
	personaje.global_rotation.y = atan2(hacia.x, hacia.z)
	personaje.reproducir(&"idle")
	EventBus.dialogo_pedido.emit("%s · %s" % [datos.nombre, datos.oficio], [siguiente_frase()] as Array[String])
	super(quien)


## La primera vez en cada sitio habla de lo que hace allí; después va turnando las demás frases.
func siguiente_frase() -> String:
	var sitio := lugar if _llego else ""
	if sitio != _saludado_en and datos.frases_lugar.has(sitio):
		_saludado_en = sitio
		return datos.frases_lugar[sitio]
	if datos.frases.is_empty():
		return "..."
	_turno += 1
	return datos.frases[(_turno - 1) % datos.frases.size()]


## Aparece directamente donde le toca (al cargar, al amanecer o al cambiar la hora de golpe).
func colocar_ahora() -> void:
	_saludado_en = ""
	_fijar_destino(datos.lugar_a_las(TimeManager.minutos / 60.0))
	if _destino:
		global_position = _destino.global_position
		_llegar()
		personaje.global_rotation.y = _giro_destino()


func _revisar_horario() -> void:
	var nuevo := datos.lugar_a_las(TimeManager.minutos / 60.0)
	if nuevo != lugar:
		_fijar_destino(nuevo)


func _fijar_destino(nombre_punto: String) -> void:
	lugar = nombre_punto
	_destino = puntos.get_node_or_null(nombre_punto) as Marker3D
	if _destino == null:
		push_error("%s: no existe el punto '%s'" % [datos.nombre, nombre_punto])
		return
	_llego = false
	_poner_dentro(false)
	_agente.target_position = _destino.global_position


func _llegar() -> void:
	_llego = true
	_poner_dentro(lugar.begins_with("Puerta"))


func _poner_dentro(si: bool) -> void:
	dentro = si
	visible = not si
	_colision.set_deferred("disabled", si)
	if si:
		remove_from_group("interactuable")
	else:
		add_to_group("interactuable")


func _giro_destino() -> float:
	var z := _destino.global_basis.z
	return atan2(z.x, z.z)


func _physics_process(delta: float) -> void:
	if dentro or _destino == null:
		return
	if TimeManager.pausado:
		personaje.reproducir(&"idle")
		return
	if _llego:
		personaje.reproducir(&"idle")
		personaje.global_rotation.y = lerp_angle(personaje.global_rotation.y, _giro_destino(), 1.0 - exp(-5.0 * delta))
		return
	# La malla de navegación tarda un fotograma en estar lista.
	if NavigationServer3D.map_get_iteration_id(_agente.get_navigation_map()) == 0:
		return
	var hacia := _agente.get_next_path_position() - global_position
	hacia.y = 0.0
	if _agente.is_navigation_finished():
		_llegar()
		return
	var dir := hacia.normalized()
	if _jugador_delante(dir):
		personaje.reproducir(&"idle")
		return
	global_position += dir * minf(VELOCIDAD * delta, hacia.length())
	personaje.global_rotation.y = lerp_angle(personaje.global_rotation.y, atan2(dir.x, dir.z), 1.0 - exp(-8.0 * delta))
	personaje.reproducir(&"walk")


func _jugador_delante(dir: Vector3) -> bool:
	var j := get_tree().get_first_node_in_group("jugador") as Node3D
	if j == null:
		return false
	var hacia := j.global_position - global_position
	return hacia.length() < DISTANCIA_PASO and hacia.normalized().dot(dir) > 0.4

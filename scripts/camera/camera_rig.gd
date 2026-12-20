extends Node3D
## Cámara en tres cuartos que sigue al jugador y gira de 90 en 90 grados (Q / R).

@export var objetivo: Node3D
@export var distancia := 11.0
@export_range(20.0, 80.0) var angulo := 48.0
@export var suavizado := 8.0

var _yaw_objetivo := 0.0

@onready var camara: Camera3D = $Camera3D


func _ready() -> void:
	var rad := deg_to_rad(angulo)
	camara.position = Vector3(0.0, sin(rad) * distancia, cos(rad) * distancia)
	camara.rotation = Vector3(-rad, 0.0, 0.0)
	camara.fov = 40.0
	if objetivo:
		global_position = objetivo.global_position


func _process(delta: float) -> void:
	if objetivo:
		global_position = global_position.lerp(objetivo.global_position, 1.0 - exp(-suavizado * delta))
	rotation.y = lerp_angle(rotation.y, _yaw_objetivo, 1.0 - exp(-10.0 * delta))


func _unhandled_input(evento: InputEvent) -> void:
	if evento.is_action_pressed("girar_cam_izq"):
		_yaw_objetivo += PI / 2.0
	elif evento.is_action_pressed("girar_cam_der"):
		_yaw_objetivo -= PI / 2.0

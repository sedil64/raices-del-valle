class_name GestorZonas
extends Node
## Lleva al jugador de una zona a otra con un fundido. Cada zona es una escena aparte colocada lejos
## de las demás dentro de main.tscn: así la granja sigue viva (cultivos, caja de envío, guardado)
## mientras el jugador está en el pueblo.

@export var jugador: Node3D
@export var hud: CanvasLayer

var viajando := false


func _ready() -> void:
	for p: PortalZona in get_tree().get_nodes_in_group("portal"):
		p.body_entered.connect(func(cuerpo: Node3D): if cuerpo == jugador: viajar(p.destino, p.titulo))


func viajar(destino: StringName, titulo := "") -> void:
	# El jugador bloqueado significa menú abierto o durmiendo.
	if viajando or jugador.bloqueado:
		return
	var llegada: Marker3D = null
	for m in get_tree().get_nodes_in_group("llegada"):
		if m.name == destino:
			llegada = m
	if llegada == null:
		push_error("No existe la llegada '%s'" % destino)
		return
	viajando = true
	jugador.bloqueado = true
	TimeManager.pausado = true
	await hud.fundido(1.0, 0.35)
	jugador.colocar(llegada.global_position, llegada.global_basis.z)
	hud.mostrar_titulo(titulo)
	await get_tree().create_timer(0.5).timeout
	await hud.fundido(0.0, 0.45)
	TimeManager.pausado = false
	jugador.bloqueado = false
	viajando = false

class_name PortalZona
extends Area3D
## Borde de una zona: al pisarlo, GestorZonas lleva al jugador al Marker3D `destino`.

## Nombre de un Marker3D del grupo "llegada". Su +Z es hacia donde mira el jugador al llegar.
@export var destino: StringName
## Lo que se lee durante el fundido.
@export var titulo := ""


func _ready() -> void:
	add_to_group("portal")

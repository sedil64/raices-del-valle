class_name Interactuable
extends Node3D
## Algo con lo que el jugador puede interactuar con E (cama, puerta, cartel, NPC...).
## El jugador busca el más cercano del grupo "interactuable" dentro de `radio` y delante de él.

signal usado(quien: Node)

@export var texto := "Usar"
@export var radio := 1.4


func _ready() -> void:
	add_to_group("interactuable")


func interactuar(quien: Node) -> void:
	usado.emit(quien)


## Texto de la indicación ("E: ..."). Se puede sobrescribir para que cambie según la situación.
func texto_actual() -> String:
	return texto

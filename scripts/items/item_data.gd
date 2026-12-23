class_name ItemData
extends Resource
## Un tipo de objeto de inventario. Cada uno es un .tres en resources/items/ (el nombre del
## archivo debe ser igual al id). Icono y modelo de mano salen de tools/blender/build_objetos.py.

enum Tipo { HERRAMIENTA, SEMILLA, CULTIVO, OTRO }

@export var id: StringName
@export var nombre := ""
@export_multiline var descripcion := ""
@export var tipo: Tipo = Tipo.OTRO
@export var icono: Texture2D
## Pieza .glb para la mano derecha (assets/objetos/<id>.glb). Vacío = no se ve en la mano.
@export_file("*.glb") var modelo_mano := ""
## Cuántos caben en una casilla (1 = no se apila).
@export var max_pila := 99
## Lo que pagan por él en la caja de envío (0 = no se puede vender).
@export var precio_venta := 0
## Lo que cuesta en la tienda (0 = la tienda no lo vende).
@export var precio_compra := 0
## Herramientas: qué hace al usarla (azada, regadera...).
@export var accion: StringName
## Semillas: qué cultivo planta.
@export var cultivo: CropData


func se_puede_vender() -> bool:
	return precio_venta > 0 and tipo != Tipo.HERRAMIENTA

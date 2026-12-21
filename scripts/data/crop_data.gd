class_name CropData
extends Resource
## Datos de un cultivo. Cada cultivo nuevo es un .tres en resources/crops/.

@export var id: StringName
@export var nombre := ""
@export var estaciones: PackedStringArray = ["Primavera"]
## Días regados que pasa en cada etapa antes de madurar. Tamaño = nº de etapas de crecimiento.
@export var dias_por_etapa: PackedInt32Array = [1, 1, 2]
## Si rebrota, al cosecharlo vuelve a esta etapa en vez de desaparecer (-1 = no rebrota).
@export var etapa_rebrote := -1
@export var precio_semilla := 20
@export var precio_venta := 35
@export var color_fruto := Color(0.9, 0.9, 1.0)
## Id del objeto que se obtiene al cosechar (resources/items/<id>.tres).
@export var cosecha: StringName


func etapa_madura() -> int:
	return dias_por_etapa.size()


func dias_hasta_madurar() -> int:
	var total := 0
	for d in dias_por_etapa:
		total += d
	return total

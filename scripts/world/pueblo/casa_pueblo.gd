@tool
class_name CasaPueblo
extends StaticBody3D
## Casa low-poly con entramado de madera y tejado a dos aguas. La fachada mira hacia +Z.
## Se ve en el editor: se puede mover, girar y cambiar de tamaño y colores desde el inspector.
## De noche se encienden las ventanas.

const MADERA := Color(0.36, 0.24, 0.15)
const PIEDRA := Color(0.55, 0.54, 0.52)

@export var ancho := 5.0:
	set(v): ancho = v; _pedir_construir()
@export var fondo := 4.0:
	set(v): fondo = v; _pedir_construir()
@export var alto := 2.4:
	set(v): alto = v; _pedir_construir()
@export var color_pared := Color(0.9, 0.82, 0.68):
	set(v): color_pared = v; _pedir_construir()
@export var color_tejado := Color(0.65, 0.32, 0.25):
	set(v): color_tejado = v; _pedir_construir()
@export var chimenea := true:
	set(v): chimenea = v; _pedir_construir()
## Torre con reloj (marca la hora del juego).
@export var torre := false:
	set(v): torre = v; _pedir_construir()
## Texto del letrero sobre la puerta ("" = sin letrero).
@export var letrero := "":
	set(v): letrero = v; _pedir_construir()

var _raiz: Node3D
var _cristal: StandardMaterial3D
var _aguja_hora: Node3D
var _aguja_minuto: Node3D


func _ready() -> void:
	_construir()
	if not Engine.is_editor_hint():
		TimeManager.minuto_cambiado.connect(_on_minuto)
		_on_minuto(TimeManager.minutos)


func _on_minuto(minutos: int) -> void:
	var h := minutos / 60.0
	# De 18:00 a 23:00 hay luz dentro; después los vecinos duermen.
	_cristal.emission_enabled = h >= 18.0 and h < 23.0
	if _aguja_hora:
		_aguja_hora.rotation.z = -TAU * fmod(h, 12.0) / 12.0
		_aguja_minuto.rotation.z = -TAU * fmod(h, 1.0)


func _pedir_construir() -> void:
	if is_node_ready():
		_construir()


func _construir() -> void:
	if _raiz:
		_raiz.free()
	for c in get_children():
		if c is CollisionShape3D:
			c.free()
	_aguja_hora = null
	_aguja_minuto = null
	_raiz = Node3D.new()
	add_child(_raiz)
	_cristal = StandardMaterial3D.new()
	_cristal.albedo_color = Color(0.45, 0.62, 0.72)
	_cristal.roughness = 0.3
	_cristal.emission = Color(1.0, 0.75, 0.38)
	_cristal.emission_energy_multiplier = 1.6

	var col := CollisionShape3D.new()
	col.shape = Piezas.forma_caja(Vector3(ancho, alto + 1.0, fondo))
	col.position.y = (alto + 1.0) * 0.5
	add_child(col)

	var f := fondo * 0.5
	Piezas.caja(_raiz, Vector3(ancho, alto, fondo), Vector3(0, alto * 0.5, 0), color_pared)
	Piezas.caja(_raiz, Vector3(ancho + 0.16, 0.36, fondo + 0.16), Vector3(0, 0.18, 0), PIEDRA)
	for x in [-ancho * 0.5, ancho * 0.5]:
		for z in [-f, f]:
			Piezas.caja(_raiz, Vector3(0.2, alto, 0.2), Vector3(x, alto * 0.5, z), MADERA)
	for z in [-f, f]:
		Piezas.caja(_raiz, Vector3(ancho + 0.2, 0.18, 0.2), Vector3(0, alto - 0.09, z), MADERA)
	for x in [-ancho * 0.5, ancho * 0.5]:
		Piezas.caja(_raiz, Vector3(0.2, 0.18, fondo), Vector3(x, alto - 0.09, 0), MADERA)
	_tejado(f)
	_fachada(f)
	if torre:
		_torre(f)


func _tejado(f: float) -> void:
	var h := fondo * 0.42
	var hastial := PrismMesh.new()
	hastial.size = Vector3(fondo, h, ancho)
	Piezas.malla(_raiz, hastial, Vector3(0, alto + h * 0.5, 0), Piezas.mat(color_pared), Vector3(0, PI / 2, 0))
	var ang := atan2(h, f)
	var vuelo := 0.45
	var largo := sqrt(h * h + f * f) + vuelo
	for s in [1.0, -1.0]:
		var normal := Vector3(0, cos(ang), s * sin(ang))
		var bajada := Vector3(0, -sin(ang), s * cos(ang))
		var centro := Vector3(0, alto + h * 0.5, s * f * 0.5) + normal * 0.08 + bajada * vuelo * 0.5
		var giro := Vector3(s * ang, 0, 0)
		Piezas.caja(_raiz, Vector3(ancho + 0.8, 0.16, largo), centro, color_tejado, giro)
		# Hileras de tejas: listones un poco más oscuros.
		for i in 4:
			var p: Vector3 = centro + normal * 0.07 + bajada * (largo * ((i + 1) / 4.0 - 0.5) - 0.06)
			Piezas.caja(_raiz, Vector3(ancho + 0.86, 0.1, 0.12), p, color_tejado.darkened(0.16), giro)
	Piezas.caja(_raiz, Vector3(ancho + 0.9, 0.18, 0.26), Vector3(0, alto + h + 0.14, 0), color_tejado.darkened(0.25))
	if chimenea:
		var x := ancho * 0.3
		Piezas.caja(_raiz, Vector3(0.6, h + 0.7, 0.6), Vector3(x, alto + h * 0.5 + 0.5, -f * 0.4), PIEDRA)
		Piezas.caja(_raiz, Vector3(0.76, 0.16, 0.76), Vector3(x, alto + h + 0.85, -f * 0.4), PIEDRA.darkened(0.25))


func _fachada(f: float) -> void:
	var z := f + 0.04
	Piezas.caja(_raiz, Vector3(1.2, 1.9, 0.1), Vector3(0, 0.95, z), MADERA)
	Piezas.caja(_raiz, Vector3(0.96, 1.76, 0.14), Vector3(0, 0.88, z), Color(0.5, 0.33, 0.2))
	Piezas.caja(_raiz, Vector3(0.08, 0.08, 0.1), Vector3(0.34, 0.9, z + 0.1), Color(0.85, 0.7, 0.3))
	Piezas.caja(_raiz, Vector3(1.5, 0.12, 0.5), Vector3(0, 0.06, f + 0.3), PIEDRA.lightened(0.12))
	var flores := [Color("e8707a"), Color("f2c14e"), Color("f4ead5")]
	for s in [-1.0, 1.0]:
		var x: float = s * (ancho * 0.25 + 0.3)
		Piezas.caja(_raiz, Vector3(0.96, 0.96, 0.08), Vector3(x, 1.3, z), MADERA)
		var cristal := BoxMesh.new()
		cristal.size = Vector3(0.8, 0.8, 0.1)
		Piezas.malla(_raiz, cristal, Vector3(x, 1.3, z + 0.01), _cristal)
		Piezas.caja(_raiz, Vector3(0.06, 0.8, 0.12), Vector3(x, 1.3, z + 0.02), MADERA)
		Piezas.caja(_raiz, Vector3(0.8, 0.06, 0.12), Vector3(x, 1.3, z + 0.02), MADERA)
		# Jardinera con flores.
		Piezas.caja(_raiz, Vector3(1.0, 0.2, 0.28), Vector3(x, 0.74, z + 0.14), Color(0.5, 0.33, 0.2))
		for i in 4:
			Piezas.esfera(_raiz, 0.12, Vector3(x - 0.36 + 0.24 * i, 0.9, z + 0.16), Color(0.33, 0.55, 0.28))
			Piezas.esfera(_raiz, 0.07, Vector3(x - 0.36 + 0.24 * i, 1.0, z + 0.2), flores[i % 3])
	if letrero != "":
		var ancho_cartel := 0.5 + letrero.length() * 0.15
		Piezas.caja(_raiz, Vector3(ancho_cartel, 0.42, 0.1), Vector3(0, 2.14, z + 0.12), Color(0.5, 0.33, 0.2))
		var l := Label3D.new()
		l.text = letrero
		l.font_size = 64
		l.outline_size = 12
		l.pixel_size = 0.004
		l.modulate = Color(1, 0.95, 0.8)
		l.position = Vector3(0, 2.14, z + 0.18)
		_raiz.add_child(l)


func _torre(f: float) -> void:
	var z := f - 0.9
	var y := alto + 1.6
	Piezas.caja(_raiz, Vector3(1.7, 3.0, 1.7), Vector3(0, y, z), color_pared)
	for x in [-0.85, 0.85]:
		for dz in [-0.85, 0.85]:
			Piezas.caja(_raiz, Vector3(0.18, 3.0, 0.18), Vector3(x, y, z + dz), MADERA)
	var aguja := Piezas.cilindro(_raiz, 1.6, 0.0, 1.5, Vector3(0, y + 2.25, z), color_tejado, 4)
	aguja.rotation.y = PI / 4
	var esfera := Piezas.cilindro(_raiz, 0.62, 0.62, 0.1, Vector3(0, y + 0.6, z + 0.88), Color(0.95, 0.91, 0.8), 16)
	esfera.rotation.x = PI / 2
	_aguja_hora = _aguja(Vector3(0, y + 0.6, z + 0.96), 0.32, 0.09)
	_aguja_minuto = _aguja(Vector3(0, y + 0.6, z + 0.98), 0.5, 0.05)


func _aguja(pos: Vector3, largo: float, grosor: float) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	_raiz.add_child(n)
	Piezas.caja(n, Vector3(grosor, largo, 0.03), Vector3(0, largo * 0.5, 0), Color(0.15, 0.12, 0.1))
	return n

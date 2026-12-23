extends Node3D
## Pueblo de Ilwen. Las casas, los vecinos y los puntos de su horario están en pueblo.tscn;
## aquí se construye el resto del decorado (plaza, caminos, faroles, estanque, árboles) y se
## hornea la malla de navegación para que los vecinos esquiven los obstáculos.

const LIMITE := Vector2(20, 15)  # mitad del terreno por el que se puede andar
const TIERRA := Color(0.66, 0.54, 0.37)
const PIEDRA := Color(0.62, 0.61, 0.58)
const MADERA := Color(0.42, 0.28, 0.17)
const PLAZA := Vector3(0, 0, 1)
## Caminos de tierra: [desde, hasta, ancho].
const CAMINOS := [
	[Vector2(-26, 2), Vector2(-3, 2), 2.4],
	[Vector2(3, 2), Vector2(12.4, 3.5), 2.0],
	[Vector2(-9, -6.3), Vector2(-3, -1), 1.7],
	[Vector2(0, -7), Vector2(0, -3), 2.0],
	[Vector2(9, -6.3), Vector2(3, -1), 1.7],
	[Vector2(-15.5, -4.4), Vector2(-15.5, 1.5), 1.5],
	[Vector2(-9.2, 6.6), Vector2(-7.5, 2.5), 1.4],
]

@export var semilla_decoracion := 11

var _rng := RandomNumberGenerator.new()
var _luces: Array[OmniLight3D] = []
var _farol: StandardMaterial3D

var _deco := Decorado.new()

@onready var region: NavigationRegion3D = $Region


func _ready() -> void:
	_rng.seed = semilla_decoracion
	_deco.name = "Decorado"
	add_child(_deco)
	_suelo()
	_plaza()
	_fuente()
	_fragua(Vector3(12.8, 0, -5))
	_huerto(Vector3(11.5, 0, 9))
	_estanque(Vector3(-11, 0, 9.5))
	_roble(Vector3(3.5, 0, 11.5))
	for p in [Vector3(-5.2, 0, 4.6), Vector3(5.2, 0, 4.6), Vector3(-4.4, 0, -3.4), Vector3(4.4, 0, -3.4),
			Vector3(-13, 0, 3.8), Vector3(10.6, 0, 1.0)]:
		_farola(p)
	_banco(Vector3(-2.4, 0, 6.4), PI)
	_banco(Vector3(2.4, 0, 6.4), PI)
	_banco(Vector3(3.5, 0, 9.4), 0.0)
	_arboles()
	_deco.terminar()
	_matas()
	region.bake_navigation_mesh(false)
	TimeManager.minuto_cambiado.connect(_on_minuto)
	_on_minuto(TimeManager.minutos)


func _on_minuto(minutos: int) -> void:
	var h := minutos / 60.0
	var encendidas := h >= 18.0 or h < 6.5
	_farol.emission_enabled = encendidas
	for l in _luces:
		l.visible = encendidas


# --- Terreno --------------------------------------------------------------

func _suelo() -> void:
	var cuerpo := Piezas.cuerpo(region, Piezas.forma_caja(Vector3(LIMITE.x * 2, 1, LIMITE.y * 2)), Vector3.ZERO, Vector3(0, -0.5, 0))
	var plano := PlaneMesh.new()
	plano.size = Vector2(100, 90)
	Piezas.malla(cuerpo, plano, Vector3.ZERO, Decorado.material_suelo(CAMINOS))
	for s in [-1.0, 1.0]:
		Piezas.cuerpo(region, Piezas.forma_caja(Vector3(LIMITE.x * 2, 3, 1)), Vector3(0, 1.5, s * LIMITE.y))
		Piezas.cuerpo(region, Piezas.forma_caja(Vector3(1, 3, LIMITE.y * 2)), Vector3(s * LIMITE.x, 1.5, 0))


func _plaza() -> void:
	Piezas.cilindro(self, 5.3, 5.3, 0.03, PLAZA + Vector3(0, 0.03, 0), TIERRA.darkened(0.12), 28)
	# Adoquines en anillos.
	var piezas: Array[Transform3D] = []
	for anillo in 7:
		var r := 1.65 + anillo * 0.56
		var n := int(TAU * r / 0.62)
		for i in n:
			var ang := TAU * (i + 0.5 * (anillo % 2)) / n
			var b := Basis(Vector3.UP, ang + _rng.randf_range(-0.06, 0.06)).scaled(Vector3.ONE * _rng.randf_range(0.9, 1.03))
			piezas.append(Transform3D(b, PLAZA + Vector3(sin(ang) * r, 0.045, cos(ang) * r)))
	var adoquin := BoxMesh.new()
	adoquin.size = Vector3(0.54, 0.05, 0.48)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.95
	adoquin.material = mat
	_repetir(adoquin, piezas, PIEDRA)


## Dibuja muchas copias de una malla de una vez, con el color variando un poco en cada una.
func _repetir(mesh: Mesh, donde: Array[Transform3D], color: Color) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = donde.size()
	for i in donde.size():
		mm.set_instance_transform(i, donde[i])
		mm.set_instance_color(i, color.lightened(_rng.randf_range(0.0, 0.16)))
	var m := MultiMeshInstance3D.new()
	m.multimesh = mm
	add_child(m)


# --- Piezas ---------------------------------------------------------------

## La fuente lleva seca desde la Sequía Gris: en el centro, un Numen de piedra dormido.
func _fuente() -> void:
	var c := Piezas.cuerpo(region, Piezas.forma_cilindro(1.35, 1.6), PLAZA, Vector3(0, 0.8, 0))
	Piezas.cilindro(c, 1.4, 1.3, 0.5, Vector3(0, 0.25, 0), PIEDRA.darkened(0.12), 10)
	Piezas.cilindro(c, 1.12, 1.12, 0.03, Vector3(0, 0.51, 0), Color(0.42, 0.38, 0.33), 10)
	Piezas.cilindro(c, 0.4, 0.3, 0.8, Vector3(0, 0.9, 0), PIEDRA, 8)
	Piezas.esfera(c, 0.42, Vector3(0, 1.55, 0), PIEDRA.lightened(0.1), Vector3(1, 0.9, 1))
	for s in [-1.0, 1.0]:
		Piezas.caja(c, Vector3(0.13, 0.03, 0.04), Vector3(s * 0.16, 1.58, 0.4), Color(0.3, 0.29, 0.28))  # ojos cerrados
		var hoja := Piezas.esfera(c, 0.2, Vector3(s * 0.2, 2.02, 0), Color(0.5, 0.58, 0.4), Vector3(0.45, 1.2, 0.3))
		hoja.rotation.z = -s * 0.5


func _fragua(pos: Vector3) -> void:
	var horno := Piezas.cuerpo(region, Piezas.forma_caja(Vector3(1.5, 2.0, 1.1)), pos + Vector3(1.9, 0, -1.4), Vector3(0, 1, 0))
	Piezas.caja(horno, Vector3(1.5, 1.3, 1.1), Vector3(0, 0.65, 0), PIEDRA.darkened(0.25))
	Piezas.caja(horno, Vector3(0.8, 1.5, 0.7), Vector3(0, 2.0, -0.1), PIEDRA.darkened(0.35))
	var brasa := StandardMaterial3D.new()
	brasa.albedo_color = Color(0.9, 0.35, 0.1)
	brasa.emission_enabled = true
	brasa.emission = Color(1.0, 0.4, 0.1)
	brasa.emission_energy_multiplier = 1.8
	var boca := BoxMesh.new()
	boca.size = Vector3(0.8, 0.5, 0.06)
	Piezas.malla(horno, boca, Vector3(0, 0.7, 0.55), brasa)
	var yunque := Piezas.cuerpo(region, Piezas.forma_caja(Vector3(0.8, 0.9, 0.4)), pos, Vector3(0, 0.45, 0))
	Piezas.cilindro(yunque, 0.3, 0.27, 0.45, Vector3(0, 0.22, 0), MADERA, 8)
	Piezas.caja(yunque, Vector3(0.3, 0.2, 0.22), Vector3(0, 0.52, 0), Color(0.28, 0.29, 0.32))
	Piezas.caja(yunque, Vector3(0.76, 0.18, 0.3), Vector3(0, 0.7, 0), Color(0.36, 0.37, 0.4))


func _huerto(pos: Vector3) -> void:
	var colores := [Color("b98ad6"), Color("8fcf6a"), Color("f2d06b")]
	for i in 3:
		var bancal := Piezas.cuerpo(region, Piezas.forma_caja(Vector3(1.0, 0.4, 3.0)), pos + Vector3(i * 1.9, 0, 0), Vector3(0, 0.2, 0))
		Piezas.caja(bancal, Vector3(1.0, 0.3, 3.0), Vector3(0, 0.15, 0), MADERA)
		Piezas.caja(bancal, Vector3(0.84, 0.05, 2.84), Vector3(0, 0.31, 0), Color(0.33, 0.22, 0.15))
		for j in 6:
			var p := Vector3(_rng.randf_range(-0.12, 0.12), 0.42, -1.2 + j * 0.48)
			Piezas.esfera(bancal, 0.2, p, Color(0.3, 0.52, 0.27))
			Piezas.esfera(bancal, 0.09, p + Vector3(0.05, 0.2, 0.05), colores[i])


func _estanque(pos: Vector3) -> void:
	var c := Piezas.cuerpo(region, Piezas.forma_cilindro(3.1, 1.2), pos, Vector3(0, 0.6, 0))
	Piezas.cilindro(c, 3.2, 3.2, 0.05, Vector3(0, 0.02, 0), TIERRA.darkened(0.25), 18)
	var agua := StandardMaterial3D.new()
	agua.albedo_color = Color(0.3, 0.55, 0.68)
	agua.roughness = 0.15
	var disco := CylinderMesh.new()
	disco.bottom_radius = 2.8
	disco.top_radius = 2.8
	disco.height = 0.05
	disco.radial_segments = 18
	Piezas.malla(c, disco, Vector3(0, 0.04, 0), agua)
	for i in 16:
		var ang := TAU * i / 16.0
		var r := _rng.randf_range(0.2, 0.36)
		Piezas.esfera(c, r, Vector3(sin(ang) * 3.0, 0.05, cos(ang) * 3.0), PIEDRA.darkened(_rng.randf_range(0.0, 0.2)), Vector3(1.2, 0.7, 1))
	for p in [Vector3(-1.1, 0.08, 0.6), Vector3(-0.5, 0.08, 1.3), Vector3(1.3, 0.08, -0.9)]:
		Piezas.cilindro(c, 0.34, 0.34, 0.03, p, Color(0.33, 0.58, 0.32), 9)
	Piezas.esfera(c, 0.12, Vector3(-1.1, 0.17, 0.6), Color("f3b6c8"))


func _roble(pos: Vector3) -> void:
	var c := Piezas.cuerpo(region, Piezas.forma_cilindro(0.6, 3), pos, Vector3(0, 1.5, 0))
	Piezas.cilindro(c, 0.65, 0.4, 2.6, Vector3(0, 1.3, 0), MADERA, 8)
	var verde := Color(0.36, 0.56, 0.27)
	Piezas.esfera(c, 1.7, Vector3(0, 3.4, 0), verde, Vector3(1.1, 0.8, 1.1))
	Piezas.esfera(c, 1.1, Vector3(-1.3, 3.0, 0.5), verde.darkened(0.1), Vector3(1, 0.8, 1))
	Piezas.esfera(c, 1.2, Vector3(1.2, 3.1, -0.2), verde.lightened(0.07), Vector3(1, 0.8, 1))


func _farola(pos: Vector3) -> void:
	if _farol == null:
		_farol = StandardMaterial3D.new()
		_farol.albedo_color = Color(0.95, 0.88, 0.7)
		_farol.emission = Color(1.0, 0.78, 0.42)
		_farol.emission_energy_multiplier = 2.5
	var c := Piezas.cuerpo(region, Piezas.forma_cilindro(0.15, 2.4), pos, Vector3(0, 1.2, 0))
	Piezas.cilindro(c, 0.18, 0.14, 0.25, Vector3(0, 0.12, 0), PIEDRA, 6)
	Piezas.cilindro(c, 0.07, 0.06, 2.1, Vector3(0, 1.15, 0), Color(0.25, 0.2, 0.17), 6)
	var globo := BoxMesh.new()
	globo.size = Vector3(0.26, 0.32, 0.26)
	Piezas.malla(c, globo, Vector3(0, 2.35, 0), _farol).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tapa := Piezas.cilindro(c, 0.28, 0.0, 0.2, Vector3(0, 2.6, 0), Color(0.25, 0.2, 0.17), 4)
	tapa.rotation.y = PI / 4
	var luz := OmniLight3D.new()
	luz.position = Vector3(0, 2.3, 0)
	luz.light_color = Color(1.0, 0.76, 0.45)
	luz.light_energy = 1.6
	luz.omni_range = 6.5
	c.add_child(luz)
	_luces.append(luz)


func _banco(pos: Vector3, giro: float) -> void:
	var c := Piezas.cuerpo(region, Piezas.forma_caja(Vector3(1.5, 0.8, 0.5)), pos, Vector3(0, 0.4, 0))
	c.rotation.y = giro
	var clara := MADERA.lightened(0.15)
	Piezas.caja(c, Vector3(1.5, 0.08, 0.45), Vector3(0, 0.42, 0), clara)
	Piezas.caja(c, Vector3(1.5, 0.3, 0.07), Vector3(0, 0.75, -0.2), clara)
	for x in [-0.6, 0.6]:
		Piezas.caja(c, Vector3(0.1, 0.8, 0.4), Vector3(x, 0.4, -0.03), MADERA)


# --- Vegetación -----------------------------------------------------------

func _arboles() -> void:
	# Cinturón de bosque alrededor; deja libre la entrada por el oeste.
	var puestos := 0
	while puestos < 120:
		var p := Vector3(_rng.randf_range(-36, 36), 0, _rng.randf_range(-30, 28))
		var escala := _rng.randf_range(0.9, 1.5)
		var fuera := absf(p.x) > LIMITE.x - 1.5 or p.z < -LIMITE.y + 1.5 or p.z > LIMITE.y - 0.5
		if not fuera or (p.x < 0 and absf(p.z - 2) < 2.8):
			continue
		_arbol(p, escala)
		puestos += 1


func _arbol(pos: Vector3, escala: float) -> void:
	Piezas.cuerpo(region, Piezas.forma_cilindro(0.3 * escala, 2.0), pos, Vector3(0, 1, 0))
	_deco.poner_arbol(_rng, pos, escala)


func _matas() -> void:
	# Sin hierba donde hay plaza, estanque, bancales, fragua o casas.
	var casas: Array[Vector2] = []
	for n in find_children("*", "Node3D", true, false):
		if n is CasaPueblo:
			var c := to_local(n.global_position)
			casas.append(Vector2(c.x, c.z))
	_deco.hierba(Rect2(-24, -19, 48, 38), 3600, 200, semilla_decoracion, func(q: Vector2) -> bool:
		if q.distance_to(Vector2(PLAZA.x, PLAZA.z)) < 5.6 or q.distance_to(Vector2(-11, 9.5)) < 3.5:
			return false
		if Rect2(10.8, 7.3, 5.4, 3.4).has_point(q) or Rect2(11.8, -7.2, 4.0, 3.0).has_point(q):
			return false
		for c in casas:
			if q.distance_to(c) < 3.0:
				return false
		return not Decorado.en_camino(q, CAMINOS))

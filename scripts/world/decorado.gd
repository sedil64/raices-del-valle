class_name Decorado
extends Node3D
## Vegetación y suelo compartidos por la granja, el pueblo y el fondo del menú.
## Los modelos se apuntan con poner() y terminar() los dibuja todos juntos: un MultiMesh por
## pieza de cada modelo, para que un bosque entero cueste unas pocas llamadas de dibujo.

const ENTORNO := "res://assets/entorno/%s.glb"
const SUELO := preload("res://assets/shaders/suelo.gdshader")
const HIERBA := preload("res://assets/shaders/hierba.gdshader")
const MAX_CAMINOS := 16  # igual que en suelo.gdshader
const COLORES_FLOR: Array[Color] = [Color("fff6e0"), Color("f7d774"), Color("f3b6c8"), Color("b9a5ea")]

static var _piezas_modelo := {}  # nombre -> [[Mesh, Transform3D], ...]

var _puestos := {}  # nombre -> Array[Transform3D]


# --- Modelos --------------------------------------------------------------

## Apunta una copia de assets/entorno/<nombre>.glb. No crea colisión.
func poner(nombre: String, pos: Vector3, escala := 1.0, giro := 0.0) -> void:
	_apuntar(nombre, Transform3D(Basis(Vector3.UP, giro).scaled(Vector3.ONE * escala), pos))


## Árbol al azar: más redondos que pinos, con giro y tamaño propios.
func poner_arbol(rng: RandomNumberGenerator, pos: Vector3, escala: float) -> void:
	if rng.randf() < 0.6:
		poner("arbol_redondo", pos, escala * 0.95, rng.randf() * TAU)
	else:
		poner("pino", pos, escala * 0.9, rng.randf() * TAU)


## Valla recta de `a` a `b`, con un poste por metro (aprox.).
func poner_valla(a: Vector3, b: Vector3) -> void:
	var d := b - a
	var n := maxi(1, roundi(d.length()))
	var base := Basis(Vector3.UP, atan2(-d.z, d.x)) * Basis.from_scale(Vector3(d.length() / n, 1, 1))
	for i in n:
		_apuntar("valla", Transform3D(base, a + d * i / n))


func _apuntar(nombre: String, t: Transform3D) -> void:
	if not _puestos.has(nombre):
		_puestos[nombre] = []
	_puestos[nombre].append(t)


func terminar() -> void:
	for nombre: String in _puestos:
		var donde: Array = _puestos[nombre]
		for pieza: Array in _piezas(nombre):
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = pieza[0]
			mm.instance_count = donde.size()
			for i in donde.size():
				mm.set_instance_transform(i, donde[i] * pieza[1])
			_agregar(mm, true)
	_puestos.clear()


static func _piezas(nombre: String) -> Array:
	if not _piezas_modelo.has(nombre):
		var lista := []
		var raiz: Node = (load(ENTORNO % nombre) as PackedScene).instantiate()
		_recoger(raiz, Transform3D.IDENTITY, lista)
		raiz.free()
		_piezas_modelo[nombre] = lista
	return _piezas_modelo[nombre]


static func _recoger(nodo: Node, t: Transform3D, lista: Array) -> void:
	if nodo is Node3D:
		t = t * (nodo as Node3D).transform
	if nodo is MeshInstance3D:
		lista.append([nodo.mesh, t])
	for hijo in nodo.get_children():
		_recoger(hijo, t, lista)


# --- Suelo ----------------------------------------------------------------

## Hierba con manchas y caminos de tierra. Cada camino es [Vector2 desde, Vector2 hasta, ancho],
## en coordenadas locales del suelo. `parcela` es la zona de cultivo (hierba rala).
static func material_suelo(caminos: Array = [], parcela := Rect2()) -> ShaderMaterial:
	assert(caminos.size() <= MAX_CAMINOS)
	var tramos := PackedVector4Array()
	var anchos := PackedFloat32Array()
	tramos.resize(MAX_CAMINOS)
	anchos.resize(MAX_CAMINOS)
	for i in caminos.size():
		var a: Vector2 = caminos[i][0]
		var b: Vector2 = caminos[i][1]
		tramos[i] = Vector4(a.x, a.y, b.x, b.y)
		anchos[i] = caminos[i][2] * 0.5
	var m := ShaderMaterial.new()
	m.shader = SUELO
	m.set_shader_parameter("caminos", tramos)
	m.set_shader_parameter("anchos", anchos)
	m.set_shader_parameter("num_caminos", caminos.size())
	m.set_shader_parameter("parcela", Vector4(parcela.position.x, parcela.position.y, parcela.end.x, parcela.end.y))
	return m


static func en_camino(p: Vector2, caminos: Array, margen := 0.25) -> bool:
	for c: Array in caminos:
		var cerca := Geometry2D.get_closest_point_to_segment(p, c[0], c[1])
		if p.distance_to(cerca) < c[2] * 0.5 + margen:
			return true
	return false


# --- Hierba y flores ------------------------------------------------------

## Reparte matas (y algunas flores) por `zona`, agrupadas en manchas. `libre` recibe un Vector2
## (x, z) y devuelve false donde no debe crecer nada.
func hierba(zona: Rect2, matas: int, flores: int, semilla: int, libre: Callable) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla
	var manchas := FastNoiseLite.new()
	manchas.seed = semilla
	manchas.frequency = 0.09
	var sitios := _repartir(rng, zona, matas, func(p: Vector2) -> bool:
		return manchas.get_noise_2dv(p) > rng.randf_range(-0.35, 0.25) and libre.call(p))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _malla_mata()
	mm.instance_count = sitios.size()
	for i in sitios.size():
		mm.set_instance_transform(i, _de_pie(rng, sitios[i], rng.randf_range(0.7, 1.25)))
		mm.set_instance_custom_data(i, Color(rng.randf(), 0, 0))
	_agregar(mm, false)

	sitios = _repartir(rng, zona, flores, func(p: Vector2) -> bool:
		return manchas.get_noise_2dv(p + Vector2(300, 0)) > 0.12 and libre.call(p))
	mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _malla_flor()
	mm.instance_count = sitios.size()
	for i in sitios.size():
		mm.set_instance_transform(i, _de_pie(rng, sitios[i], rng.randf_range(0.8, 1.2)))
		mm.set_instance_color(i, COLORES_FLOR[rng.randi() % COLORES_FLOR.size()])
	_agregar(mm, false)


static func _repartir(rng: RandomNumberGenerator, zona: Rect2, cuantas: int, vale: Callable) -> PackedVector2Array:
	var sitios := PackedVector2Array()
	for _i in cuantas * 8:  # tope de intentos, por si casi nada está libre
		if sitios.size() >= cuantas:
			break
		var p := zona.position + Vector2(rng.randf(), rng.randf()) * zona.size
		if vale.call(p):
			sitios.append(p)
	return sitios


static func _de_pie(rng: RandomNumberGenerator, p: Vector2, escala: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * escala), Vector3(p.x, 0, p.y))


## Seis hojas en abanico. UV.y va de 0 (raíz) a 1 (punta), como espera hierba.gdshader.
static func _malla_mata() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 6:
		var ang := TAU * i / 6.0 + 0.4 * (i % 2)
		var fuera := Vector3(cos(ang), 0, sin(ang))
		var lado := Vector3(-sin(ang), 0, cos(ang)) * 0.028
		var base := fuera * 0.04
		var alto := 0.24 if i % 2 == 0 else 0.17
		for v: Array in [[base - lado, 0.0], [base + lado, 0.0], [base + fuera * 0.09 + Vector3(0, alto, 0), 1.0]]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(0.5, v[1]))
			st.add_vertex(v[0])
	var malla := st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = HIERBA
	malla.surface_set_material(0, mat)
	return malla


## Flor de cinco pétalos con tallo. Los pétalos toman el color de cada copia.
static func _malla_flor() -> ArrayMesh:
	var centro := Vector3(0, 0.2, 0)
	var petalos := PackedVector3Array()
	for i in 5:
		var a := TAU * i / 5.0
		var izq := centro + Vector3(cos(a - 0.5), 0, sin(a - 0.5)) * 0.055
		var der := centro + Vector3(cos(a + 0.5), 0, sin(a + 0.5)) * 0.055
		var punta := centro + Vector3(cos(a), 0.2, sin(a)) * 0.085
		petalos.append_array([centro, izq, punta, centro, punta, der])
	var malla := ArrayMesh.new()
	_superficie(malla, petalos, _mat_plano(Color.WHITE, true))
	_superficie(malla, _cuadro(centro + Vector3(0, 0.012, 0), Vector3(0.022, 0, 0), Vector3(0, 0, 0.022)),
			_mat_plano(Color(0.96, 0.76, 0.25), false))
	_superficie(malla, _cuadro(Vector3(0, 0.1, 0), Vector3(0.012, 0, 0), Vector3(0, 0.1, 0)),
			_mat_plano(Color(0.33, 0.55, 0.25), false))
	return malla


static func _cuadro(c: Vector3, u: Vector3, v: Vector3) -> PackedVector3Array:
	return PackedVector3Array([c - u - v, c + u - v, c + u + v, c - u - v, c + u + v, c - u + v])


static func _superficie(malla: ArrayMesh, vertices: PackedVector3Array, material: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in vertices:
		st.set_normal(Vector3.UP)
		st.set_color(Color.WHITE)
		st.add_vertex(v)
	st.commit(malla)
	malla.surface_set_material(malla.get_surface_count() - 1, material)


static func _mat_plano(color: Color, por_copia: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.vertex_color_use_as_albedo = por_copia
	m.vertex_color_is_srgb = por_copia
	m.roughness = 0.9
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _agregar(mm: MultiMesh, sombra: bool) -> void:
	if mm.instance_count == 0:
		return
	var m := MultiMeshInstance3D.new()
	m.multimesh = mm
	if not sombra:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)

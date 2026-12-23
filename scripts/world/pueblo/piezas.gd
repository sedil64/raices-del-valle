class_name Piezas
## Piezas low-poly por código para los decorados: mallas de color plano y cuerpos con colisión.
## Los materiales se comparten por color.

static var _materiales := {}


static func mat(color: Color) -> StandardMaterial3D:
	if not _materiales.has(color):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = 0.9
		_materiales[color] = m
	return _materiales[color]


static func malla(padre: Node3D, mesh: Mesh, pos: Vector3, material: Material, giro := Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.position = pos
	m.rotation = giro
	m.material_override = material
	padre.add_child(m)
	return m


static func caja(padre: Node3D, tam: Vector3, pos: Vector3, color: Color, giro := Vector3.ZERO) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = tam
	return malla(padre, b, pos, mat(color), giro)


static func cilindro(padre: Node3D, r_abajo: float, r_arriba: float, alto: float, pos: Vector3, color: Color, lados := 8) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.bottom_radius = r_abajo
	c.top_radius = r_arriba
	c.height = alto
	c.radial_segments = lados
	c.rings = 1
	return malla(padre, c, pos, mat(color))


static func esfera(padre: Node3D, radio: float, pos: Vector3, color: Color, escala := Vector3.ONE) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = radio
	s.height = radio * 2.0
	s.radial_segments = 8
	s.rings = 4
	var m := malla(padre, s, pos, mat(color))
	m.scale = escala
	return m


## Cuerpo sólido vacío en `pos`; las mallas se le añaden aparte.
static func cuerpo(padre: Node3D, forma: Shape3D, pos: Vector3, centro := Vector3.ZERO) -> StaticBody3D:
	var c := StaticBody3D.new()
	c.position = pos
	var col := CollisionShape3D.new()
	col.shape = forma
	col.position = centro
	c.add_child(col)
	padre.add_child(c)
	return c


static func forma_caja(tam: Vector3) -> BoxShape3D:
	var f := BoxShape3D.new()
	f.size = tam
	return f


static func forma_cilindro(radio: float, alto: float) -> CylinderShape3D:
	var f := CylinderShape3D.new()
	f.radius = radio
	f.height = alto
	return f

extends Node3D
## Escena de prueba de la granja: coloca el sol y una decoración provisional (árboles, rocas y casa).

@export var semilla_decoracion := 7


func _ready() -> void:
	_decorar()
	var args := OS.get_cmdline_user_args()
	if "demo" in args:
		_demo.call_deferred()
	# Para capturas: godot --path . -- demo hora=19.5
	for a in args:
		if a.begins_with("hora="):
			TimeManager.minutos = int(float(a.trim_prefix("hora=")) * 60)
			TimeManager.minuto_cambiado.emit(TimeManager.minutos)
		elif a.begins_with("sel="):
			Inventario.seleccionar.call_deferred(int(a.trim_prefix("sel=")))
		elif a.begins_with("zoom="):
			$CameraRig.distancia = float(a.trim_prefix("zoom="))
		elif a.begins_with("accion="):
			var anim := StringName(a.trim_prefix("accion="))
			get_tree().create_timer(0.5).timeout.connect(func(): $Player.personaje.hacer(anim))
		elif a == "mochila":
			get_tree().create_timer(0.3).timeout.connect(func(): $HUD/InventarioUI._alternar())


## Siembra una fila en cada etapa para revisar los visuales: godot --path . -- demo
func _demo() -> void:
	var g: FarmGrid = $FarmGrid
	for x in range(-4, 4):
		for z in range(-2, 3):
			var c := Vector2i(x, z)
			g.usar_herramienta(c, &"azada")
			if z > -2:
				g.usar_herramienta(c, &"semillas")
			g.celdas[c].etapa = clampi(z + 1, 0, 3) if z > -2 else 0
			g.celdas[c].regada = x % 2 == 0
			g._actualizar_visual(c)


func _decorar() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla_decoracion
	# Casa provisional al norte de la parcela.
	_bloque(Vector3(0, 1.25, -7.5), Vector3(5, 2.5, 3.5), Color(0.85, 0.75, 0.6))
	_bloque(Vector3(0, 3.0, -7.5), Vector3(5.6, 1.0, 4.0), Color(0.6, 0.3, 0.25))
	_bloque(Vector3(0, 0.9, -5.72), Vector3(1.0, 1.8, 0.1), Color(0.45, 0.28, 0.16))  # puerta
	_bloque(Vector3(0.35, 0.9, -5.65), Vector3(0.08, 0.08, 0.06), Color(0.85, 0.7, 0.3))  # pomo
	var colocados := 0
	while colocados < 40:
		var p := Vector3(rng.randf_range(-18, 18), 0, rng.randf_range(-18, 18))
		# Fuera de la parcela y de la casa.
		# Lejos de la parcela, de la casa y del lado de la cámara (sur).
		if abs(p.x) < 10 and p.z > -11 and p.z < 15:
			continue
		if rng.randf() < 0.75:
			_arbol(p, rng.randf_range(0.8, 1.3))
		else:
			_bloque(p + Vector3(0, 0.25, 0), Vector3.ONE * rng.randf_range(0.4, 0.8), Color(0.55, 0.55, 0.58))
		colocados += 1


func _arbol(pos: Vector3, escala: float) -> void:
	var cuerpo := StaticBody3D.new()
	add_child(cuerpo)
	cuerpo.position = pos
	cuerpo.scale = Vector3.ONE * escala
	var col := CollisionShape3D.new()
	var forma := CylinderShape3D.new()
	forma.radius = 0.25
	forma.height = 2.0
	col.shape = forma
	col.position.y = 1.0
	cuerpo.add_child(col)
	var tronco := CylinderMesh.new()
	tronco.top_radius = 0.15
	tronco.bottom_radius = 0.22
	tronco.height = 1.2
	tronco.radial_segments = 6
	cuerpo.add_child(_malla(tronco, Color(0.45, 0.3, 0.2), 0.6))
	var copa := CylinderMesh.new()
	copa.top_radius = 0.0
	copa.bottom_radius = 1.0
	copa.height = 2.0
	copa.radial_segments = 7
	cuerpo.add_child(_malla(copa, Color(0.25, 0.5, 0.3), 2.1))


func _bloque(pos: Vector3, tam: Vector3, color: Color) -> void:
	var cuerpo := StaticBody3D.new()
	add_child(cuerpo)
	cuerpo.position = pos
	var col := CollisionShape3D.new()
	var forma := BoxShape3D.new()
	forma.size = tam
	col.shape = forma
	cuerpo.add_child(col)
	var caja := BoxMesh.new()
	caja.size = tam
	cuerpo.add_child(_malla(caja, color, 0.0))


func _malla(mesh: Mesh, color: Color, y: float) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.position.y = y
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.9
	m.material_override = mat
	return m

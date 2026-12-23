class_name EfectosGranja
extends RefCounted
## Fábrica ligera de efectos de partículas 3D (CPUParticles3D) para acciones de granja,
## pasos al correr y emociones del jugador. Se autodestruyen al terminar.

static var _cache_mallas: Dictionary = {}


static func polvo_azada(padre: Node, pos: Vector3) -> void:
	# Terrones de tierra saltando en arco
	var terrones := _crear_emisor(padre, pos + Vector3(0.0, 0.08, 0.0), {
		"malla": _malla_caja(Vector3(0.075, 0.065, 0.075), Color("5c3a21")),
		"cantidad": 14,
		"vida": 0.55,
		"explosividad": 0.92,
		"direccion": Vector3(0.0, 1.0, 0.0),
		"dispersion": 52.0,
		"vel_min": 1.6,
		"vel_max": 3.1,
		"gravedad": Vector3(0.0, -9.8, 0.0),
		"escala_min": 0.65,
		"escala_max": 1.25,
		"radio_emision": 0.24,
	})
	terrones.emitting = true

	# Nubecitas suaves de polvo cálido
	var polvo := _crear_emisor(padre, pos + Vector3(0.0, 0.06, 0.0), {
		"malla": _malla_esfera(0.095, Color("c4a67e"), true),
		"cantidad": 8,
		"vida": 0.65,
		"explosividad": 0.85,
		"direccion": Vector3(0.0, 0.7, 0.0),
		"dispersion": 80.0,
		"vel_min": 0.45,
		"vel_max": 1.15,
		"gravedad": Vector3(0.0, 0.35, 0.0),
		"escala_min": 0.7,
		"escala_max": 1.5,
		"radio_emision": 0.22,
		"curva_desvanecer": true,
	})
	polvo.emitting = true


static func gotas_riego(padre: Node, pos: Vector3) -> void:
	# Ducha de gotitas azul celeste cayendo sobre la celda
	var gotas := _crear_emisor(padre, pos + Vector3(0.0, 0.58, 0.0), {
		"malla": _malla_gota(0.036, Color("5ec8ff")),
		"cantidad": 22,
		"vida": 0.48,
		"explosividad": 0.35,
		"direccion": Vector3(0.0, -1.0, 0.0),
		"dispersion": 26.0,
		"vel_min": 1.0,
		"vel_max": 2.0,
		"gravedad": Vector3(0.0, -6.5, 0.0),
		"escala_min": 0.7,
		"escala_max": 1.2,
		"radio_emision": 0.26,
	})
	gotas.emitting = true

	# Pequeñas salpicaduras claras en el suelo
	var espuma := _crear_emisor(padre, pos + Vector3(0.0, 0.06, 0.0), {
		"malla": _malla_esfera(0.032, Color("b8ecff"), true),
		"cantidad": 10,
		"vida": 0.38,
		"explosividad": 0.7,
		"direccion": Vector3(0.0, 1.0, 0.0),
		"dispersion": 65.0,
		"vel_min": 0.7,
		"vel_max": 1.4,
		"gravedad": Vector3(0.0, -5.5, 0.0),
		"escala_min": 0.6,
		"escala_max": 1.1,
		"radio_emision": 0.24,
		"curva_desvanecer": true,
	})
	espuma.emitting = true


static func semillas(padre: Node, pos: Vector3) -> void:
	# Semillitas doradas cayendo
	var granos := _crear_emisor(padre, pos + Vector3(0.0, 0.42, 0.0), {
		"malla": _malla_esfera(0.032, Color("e6c16a"), false),
		"cantidad": 10,
		"vida": 0.45,
		"explosividad": 0.75,
		"direccion": Vector3(0.0, -0.6, 0.0),
		"dispersion": 45.0,
		"vel_min": 0.6,
		"vel_max": 1.3,
		"gravedad": Vector3(0.0, -7.5, 0.0),
		"escala_min": 0.7,
		"escala_max": 1.1,
		"radio_emision": 0.18,
	})
	granos.emitting = true

	# Chispitas verdes de brote
	var brote := _crear_emisor(padre, pos + Vector3(0.0, 0.10, 0.0), {
		"malla": _malla_estrella(0.045, Color("86e86b")),
		"cantidad": 6,
		"vida": 0.55,
		"explosividad": 0.85,
		"direccion": Vector3(0.0, 1.0, 0.0),
		"dispersion": 55.0,
		"vel_min": 0.5,
		"vel_max": 1.1,
		"gravedad": Vector3(0.0, 0.2, 0.0),
		"escala_min": 0.7,
		"escala_max": 1.2,
		"radio_emision": 0.20,
		"curva_desvanecer": true,
	})
	brote.emitting = true


static func cosecha(padre: Node, pos: Vector3, color_fruto := Color("ffd54f")) -> void:
	# Estrellitas doradas celebrando la cosecha
	var chispas := _crear_emisor(padre, pos + Vector3(0.0, 0.22, 0.0), {
		"malla": _malla_estrella(0.068, Color("ffe066")),
		"cantidad": 16,
		"vida": 0.85,
		"explosividad": 0.90,
		"direccion": Vector3(0.0, 1.0, 0.0),
		"dispersion": 50.0,
		"vel_min": 1.3,
		"vel_max": 2.6,
		"gravedad": Vector3(0.0, -1.8, 0.0),
		"escala_min": 0.7,
		"escala_max": 1.4,
		"radio_emision": 0.22,
		"curva_desvanecer": true,
	})
	chispas.emitting = true

	# Hojitas y destellos del color del fruto
	var hojas := _crear_emisor(padre, pos + Vector3(0.0, 0.18, 0.0), {
		"malla": _malla_caja(Vector3(0.07, 0.02, 0.045), color_fruto.lerp(Color("66bb6a"), 0.5)),
		"cantidad": 10,
		"vida": 0.75,
		"explosividad": 0.85,
		"direccion": Vector3(0.0, 1.0, 0.0),
		"dispersion": 65.0,
		"vel_min": 1.0,
		"vel_max": 2.1,
		"gravedad": Vector3(0.0, -3.5, 0.0),
		"escala_min": 0.8,
		"escala_max": 1.3,
		"radio_emision": 0.20,
		"curva_desvanecer": true,
	})
	hojas.emitting = true


static func paso_polvo(padre: Node, pos: Vector3) -> void:
	var nubes := _crear_emisor(padre, pos + Vector3(0.0, 0.05, 0.0), {
		"malla": _malla_esfera(0.065, Color("dfd3bc"), true),
		"cantidad": 3,
		"vida": 0.42,
		"explosividad": 0.9,
		"direccion": Vector3(0.0, 0.8, 0.0),
		"dispersion": 75.0,
		"vel_min": 0.25,
		"vel_max": 0.65,
		"gravedad": Vector3(0.0, 0.4, 0.0),
		"escala_min": 0.6,
		"escala_max": 1.2,
		"radio_emision": 0.10,
		"curva_desvanecer": true,
	})
	nubes.emitting = true


static func sudor_cansado(padre: Node, pos_cabeza: Vector3) -> void:
	# Gotita celeste estilo Harvest Moon cayendo a un lado de la cabeza
	var sudor := _crear_emisor(padre, pos_cabeza + Vector3(0.18, 0.08, 0.05), {
		"malla": _malla_gota(0.045, Color("74d4ff")),
		"cantidad": 2,
		"vida": 0.55,
		"explosividad": 0.5,
		"direccion": Vector3(0.35, 0.2, 0.0),
		"dispersion": 18.0,
		"vel_min": 0.45,
		"vel_max": 0.85,
		"gravedad": Vector3(0.0, -5.0, 0.0),
		"escala_min": 0.85,
		"escala_max": 1.15,
		"radio_emision": 0.04,
		"curva_desvanecer": true,
	})
	sudor.emitting = true


static func emocion_feliz(padre: Node, pos_cabeza: Vector3) -> void:
	# Destellos cálidos rosados/dorados alrededor de la cabeza
	var feliz := _crear_emisor(padre, pos_cabeza + Vector3(0.0, 0.20, 0.0), {
		"malla": _malla_estrella(0.058, Color("ff9eb5")),
		"cantidad": 8,
		"vida": 0.72,
		"explosividad": 0.85,
		"direccion": Vector3(0.0, 1.0, 0.0),
		"dispersion": 65.0,
		"vel_min": 0.7,
		"vel_max": 1.4,
		"gravedad": Vector3(0.0, -0.5, 0.0),
		"escala_min": 0.7,
		"escala_max": 1.3,
		"radio_emision": 0.18,
		"curva_desvanecer": true,
	})
	feliz.emitting = true


# --- Helpers internos -------------------------------------------------------

static func _crear_emisor(padre: Node, pos: Vector3, cfg: Dictionary) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.top_level = true
	p.one_shot = true
	p.mesh = cfg["malla"]
	p.amount = int(cfg["cantidad"])
	p.lifetime = float(cfg["vida"])
	p.explosiveness = float(cfg["explosividad"])
	p.direction = cfg["direccion"]
	p.spread = float(cfg["dispersion"])
	p.initial_velocity_min = float(cfg["vel_min"])
	p.initial_velocity_max = float(cfg["vel_max"])
	p.gravity = cfg["gravedad"]
	p.scale_amount_min = float(cfg["escala_min"])
	p.scale_amount_max = float(cfg["escala_max"])
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = float(cfg["radio_emision"])
	if cfg.get("curva_desvanecer", false):
		var curva := Curve.new()
		curva.add_point(Vector2(0.0, 0.8))
		curva.add_point(Vector2(0.3, 1.0))
		curva.add_point(Vector2(1.0, 0.0))
		p.scale_amount_curve = curva

	var destino := padre.get_tree().current_scene if padre.get_tree() and padre.get_tree().current_scene else padre
	destino.add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	return p


static func _malla_caja(tam: Vector3, color: Color) -> Mesh:
	var clave := "box_%s_%s" % [tam, color.to_html()]
	if _cache_mallas.has(clave):
		return _cache_mallas[clave]
	var m := BoxMesh.new()
	m.size = tam
	m.material = _mat_particula(color, false)
	_cache_mallas[clave] = m
	return m


static func _malla_esfera(radio: float, color: Color, suave: bool) -> Mesh:
	var clave := "sph_%.3f_%s_%s" % [radio, color.to_html(), str(suave)]
	if _cache_mallas.has(clave):
		return _cache_mallas[clave]
	var m := SphereMesh.new()
	m.radius = radio
	m.height = radio * 2.0
	m.radial_segments = 8
	m.rings = 4
	m.material = _mat_particula(color, suave)
	_cache_mallas[clave] = m
	return m


static func _malla_gota(radio: float, color: Color) -> Mesh:
	var clave := "drop_%.3f_%s" % [radio, color.to_html()]
	if _cache_mallas.has(clave):
		return _cache_mallas[clave]
	var m := SphereMesh.new()
	m.radius = radio
	m.height = radio * 3.0
	m.radial_segments = 8
	m.rings = 4
	var mat := _mat_particula(color, false)
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 0.45
	m.material = mat
	_cache_mallas[clave] = m
	return m


static func _malla_estrella(radio: float, color: Color) -> Mesh:
	var clave := "star_%.3f_%s" % [radio, color.to_html()]
	if _cache_mallas.has(clave):
		return _cache_mallas[clave]
	var m := PrismMesh.new()
	m.size = Vector3(radio, radio, radio * 0.45)
	var mat := _mat_particula(color, false)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.material = mat
	_cache_mallas[clave] = m
	return m


static func _mat_particula(color: Color, suave: bool) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.85
	if suave:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color.a = 0.72
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return mat

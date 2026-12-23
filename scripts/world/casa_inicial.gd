class_name CasaInicial
extends Node3D
## Casa inicial de la granja: carga el modelo 3D estilizado, añade colisiones limpias,
## humo constante desde la chimenea y enciende automáticamente ventanas y farol al anochecer.

const MODELO := preload("res://assets/edificios/casa_inicial.glb")

## Hora con la que se iluminan ventanas y farol (-1 = la del juego). La usa el menú.
@export var hora_fija := -1.0

var _mat_ventana: StandardMaterial3D
var _mat_farol: StandardMaterial3D
var _luz_farol: OmniLight3D
var _humo: CPUParticles3D
var _tiempo := 0.0


func _ready() -> void:
	_montar_modelo()
	_montar_colisiones()
	_montar_farol()
	_montar_humo_chimenea()
	_actualizar_ambiente(_hora())


func _process(delta: float) -> void:
	_tiempo += delta
	_actualizar_ambiente(_hora())


func _hora() -> float:
	return TimeManager.horas_continuas() if hora_fija < 0.0 else hora_fija


func _montar_modelo() -> void:
	var instancia := MODELO.instantiate()
	instancia.name = "Modelo"
	add_child(instancia)

	# Clonar materiales emisivos (ventanas y farol) para animarlos según la hora del día
	for malla in _mallas(instancia):
		if malla.mesh == null:
			continue
		for i in malla.mesh.get_surface_count():
			var mat := malla.mesh.surface_get_material(i) as StandardMaterial3D
			if mat == null:
				continue
			if mat.resource_name == "Mat_WindowGlass":
				_mat_ventana = mat.duplicate() as StandardMaterial3D
				_mat_ventana.emission_enabled = true
				_mat_ventana.emission = Color("ffbe55")
				malla.set_surface_override_material(i, _mat_ventana)
			elif mat.resource_name == "Mat_LanternGlow":
				_mat_farol = mat.duplicate() as StandardMaterial3D
				_mat_farol.emission_enabled = true
				_mat_farol.emission = Color("ffb545")
				malla.set_surface_override_material(i, _mat_farol)


func _montar_colisiones() -> void:
	var cuerpo := StaticBody3D.new()
	cuerpo.name = "Colisiones"
	add_child(cuerpo)

	# Cuerpo principal de la casa (X: ±2.8, Z: -1.95..+1.95)
	_agregar_caja_colision(cuerpo, Vector3(0.0, 1.8, 0.0), Vector3(5.6, 3.6, 3.9))
	# Plataforma del porche (deja espacio libre en los escalones para interactuar con Cama)
	_agregar_caja_colision(cuerpo, Vector3(0.0, 0.9, 2.28), Vector3(2.3, 1.8, 0.72))
	# Leñero lateral izquierdo (-X)
	_agregar_caja_colision(cuerpo, Vector3(-3.05, 0.5, 0.22), Vector3(0.75, 1.0, 1.15))
	# Barril a la izquierda del porche
	_agregar_caja_colision(cuerpo, Vector3(-1.62, 0.4, 2.35), Vector3(0.62, 0.8, 0.62))


func _agregar_caja_colision(cuerpo: StaticBody3D, pos: Vector3, tam: Vector3) -> void:
	var col := CollisionShape3D.new()
	var caja := BoxShape3D.new()
	caja.size = tam
	col.shape = caja
	col.position = pos
	cuerpo.add_child(col)


func _montar_farol() -> void:
	_luz_farol = OmniLight3D.new()
	_luz_farol.name = "LuzFarol"
	_luz_farol.position = Vector3(0.86, 1.72, 2.86)
	_luz_farol.light_color = Color("ffb85c")
	_luz_farol.light_energy = 0.0
	_luz_farol.omni_range = 6.5
	_luz_farol.omni_attenuation = 1.6
	_luz_farol.shadow_enabled = false
	add_child(_luz_farol)


func _montar_humo_chimenea() -> void:
	_humo = CPUParticles3D.new()
	_humo.name = "HumoChimenea"
	_humo.position = Vector3(1.65, 5.45, -0.45)
	_humo.amount = 14
	_humo.lifetime = 3.6
	_humo.direction = Vector3(0.22, 1.0, 0.12)
	_humo.spread = 18.0
	_humo.initial_velocity_min = 0.45
	_humo.initial_velocity_max = 0.75
	_humo.gravity = Vector3(0.10, 0.12, 0.04)
	_humo.scale_amount_min = 0.55
	_humo.scale_amount_max = 1.35

	var curva := Curve.new()
	curva.add_point(Vector2(0.0, 0.35))
	curva.add_point(Vector2(0.45, 1.0))
	curva.add_point(Vector2(1.0, 0.0))
	_humo.scale_amount_curve = curva

	var esfera := SphereMesh.new()
	esfera.radius = 0.22
	esfera.height = 0.44
	esfera.radial_segments = 8
	esfera.rings = 5
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.94, 0.93, 0.91, 0.48)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	esfera.material = mat
	_humo.mesh = esfera
	add_child(_humo)


func _actualizar_ambiente(hora: float) -> void:
	# Factor cálido nocturno: 0 de día (07:00-17:30), 1 al anochecer/noche (19:30-06:00)
	var noche := 0.0
	if hora >= 17.5:
		noche = smoothstep(17.5, 19.3, hora)
	elif hora <= 7.0:
		noche = 1.0 - smoothstep(6.0, 7.0, hora)

	var parpadeo_llama := 1.0 + sin(_tiempo * 5.2) * 0.06 + sin(_tiempo * 11.7) * 0.03

	if _mat_ventana:
		_mat_ventana.albedo_color = Color(0.44, 0.65, 0.78).lerp(Color("ffd980"), noche)
		_mat_ventana.emission_energy_multiplier = lerpf(0.08, 2.2 * parpadeo_llama, noche)
	if _mat_farol:
		_mat_farol.emission_energy_multiplier = lerpf(0.35, 4.5 * parpadeo_llama, noche)
	if _luz_farol:
		_luz_farol.light_energy = lerpf(0.0, 2.2 * parpadeo_llama, noche)
		_luz_farol.visible = noche > 0.02


static func _mallas(raiz: Node) -> Array[MeshInstance3D]:
	var res: Array[MeshInstance3D] = []
	if raiz is MeshInstance3D:
		res.append(raiz)
	for hijo in raiz.get_children():
		res.append_array(_mallas(hijo))
	return res

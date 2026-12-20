extends Node3D
## Galería para revisar el sistema de personajes: el protagonista y varias combinaciones al azar.
##   godot --path . res://scenes/debug/galeria_personajes.tscn -- [anim=walk] [semilla=3] [espalda]

const FILAS := 2
const COLUMNAS := 5


func _ready() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var partes := a.split("=")
		args[partes[0]] = partes[1] if partes.size() > 1 else ""
	var rng := RandomNumberGenerator.new()
	rng.seed = int(args.get("semilla", "3"))
	var anim := StringName(args.get("anim", "idle"))

	var entorno := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("9fc7a0")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.75, 0.85)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	entorno.environment = env
	add_child(entorno)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-50, -30, 0)
	sol.shadow_enabled = true
	add_child(sol)
	var suelo := MeshInstance3D.new()
	var plano := PlaneMesh.new()
	plano.size = Vector2(20, 20)
	suelo.mesh = plano
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("6f9a4c")
	suelo.material_override = mat
	add_child(suelo)

	var proto: AparienciaPersonaje = load("res://resources/personajes/protagonista.tres")
	for i in FILAS * COLUMNAS:
		var p := PersonajeModular.new()
		p.apariencia = proto if i == 0 else AparienciaPersonaje.aleatoria(rng)
		p.position = Vector3((i % COLUMNAS - (COLUMNAS - 1) * 0.5) * 1.1, 0, (i / COLUMNAS) * 1.6 - 0.8)
		if args.has("espalda"):
			p.rotation.y = PI
		add_child(p)
		if anim in [&"idle", &"walk", &"run"]:
			p.reproducir(anim)
		else:
			p.hacer(anim)
		p.animaciones.seek(fmod(0.13 * i, p.animaciones.current_animation_length), true)

	var cam := Camera3D.new()
	cam.position = Vector3(0, 3.4, 6.2)
	cam.rotation_degrees = Vector3(-24, 0, 0)
	cam.fov = 42
	add_child(cam)
	cam.current = true

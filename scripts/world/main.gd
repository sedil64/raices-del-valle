extends Node3D
## Granja: monta el decorado (casa, suelo, bosque, valla y hierba) y atiende los argumentos de prueba.

## Caminos de tierra: [desde, hasta, ancho]. El primero va al pueblo, por el este.
const CAMINOS := [
	[Vector2(8, 4.2), Vector2(50, 4.2), 3.0],
	[Vector2(0, -3.9), Vector2(6.4, -3.9), 1.3],
	[Vector2(6.4, -3.9), Vector2(6.4, 0.2), 1.3],
	[Vector2(6.4, 0.2), Vector2(8.6, 4.2), 1.3],
]
const LIMITE := 19.4  # por dentro del borde sólido del terreno

@export var semilla_decoracion := 7


func _ready() -> void:
	_decorar()
	# Los argumentos de prueba solo funcionan en las versiones de desarrollo.
	var args := OS.get_cmdline_user_args() if OS.is_debug_build() else PackedStringArray()
	if "demo" in args:
		_demo.call_deferred()
	# Para capturas: godot --path . -- demo hora=19.5
	for a in args:
		if a.begins_with("hora="):
			TimeManager.minutos = int(float(a.trim_prefix("hora=")) * 60)
			TimeManager.minuto_cambiado.emit(TimeManager.minutos)
			get_tree().call_group("vecinos", "colocar_ahora")
		elif a.begins_with("sel="):
			Inventario.seleccionar.call_deferred(int(a.trim_prefix("sel=")))
		elif a.begins_with("zoom="):
			$CameraRig.distancia = float(a.trim_prefix("zoom="))
		elif a.begins_with("accion="):
			var anim := StringName(a.trim_prefix("accion="))
			get_tree().create_timer(0.5).timeout.connect(func(): $Player.personaje.hacer(anim))
		elif a.begins_with("pos="):
			var xz := a.trim_prefix("pos=").split(",")
			$Player.colocar.call_deferred(Vector3(float(xz[0]), 0, float(xz[1])), Vector3.FORWARD)
		elif a == "tienda":
			get_tree().create_timer(0.3).timeout.connect(func(): $Tienda.interactuar($Player))
		elif a.begins_with("hablar="):
			get_tree().create_timer(0.3).timeout.connect(func(): $Pueblo/Vecinos.get_node(a.trim_prefix("hablar=")).interactuar($Player))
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
	# Casa inicial estilizada al norte de la parcela (con humo de chimenea y luces noche).
	var casa := CasaInicial.new()
	casa.name = "CasaInicial"
	casa.position = Vector3(0.0, 0.0, -7.8)
	add_child(casa)
	var area: Rect2i = $FarmGrid.area
	$Suelo/Malla.set_surface_override_material(0, Decorado.material_suelo(CAMINOS, Rect2(area)))
	var deco := Decorado.new()
	deco.name = "Decorado"
	add_child(deco)
	var rng_deco := RandomNumberGenerator.new()  # aparte, para no mover lo ya colocado
	rng_deco.seed = semilla_decoracion
	_cartel_pueblo(Vector3(15.5, 0, 2.3))
	var colocados := 0
	while colocados < 40:
		var p := Vector3(rng.randf_range(-18, 18), 0, rng.randf_range(-18, 18))
		# Lejos de la parcela, de la casa y del lado de la cámara (sur).
		if abs(p.x) < 10 and p.z > -11 and p.z < 15:
			continue
		var es_arbol := rng.randf() < 0.75
		var tam := rng.randf_range(0.8, 1.3) if es_arbol else rng.randf_range(0.4, 0.8)
		if _en_camino(p):
			pass  # el camino al pueblo queda despejado
		elif es_arbol:
			Piezas.cuerpo(self, Piezas.forma_cilindro(0.3 * tam, 2.0), p, Vector3(0, 1, 0))
			deco.poner_arbol(rng_deco, p, tam)
		else:
			var cual: String = ["roca_a", "roca_b", "tocon"][rng_deco.randi() % 3]
			var escala := tam * (1.3 if cual == "roca_a" else 1.7)
			Piezas.cuerpo(self, Piezas.forma_cilindro(0.5 * escala, 1.0), p, Vector3(0, 0.5, 0))
			deco.poner(cual, p, escala, rng_deco.randf() * TAU)
		colocados += 1
	# Bosque al otro lado del límite, para que no se vea dónde acaba el mundo.
	colocados = 0
	while colocados < 90:
		var p := Vector3(rng.randf_range(-40, 40), 0, rng.randf_range(-38, 34))
		if maxf(absf(p.x), absf(p.z)) < 21 or _en_camino(p):
			continue
		deco.poner_arbol(rng_deco, p, rng.randf_range(0.9, 1.6))
		colocados += 1
	# Arbustos junto a la casa y repartidos por los bordes (se pueden atravesar).
	for p: Vector3 in [Vector3(-4.3, 0, -6.4), Vector3(-4.6, 0, -8.6), Vector3(4.4, 0, -7.4), Vector3(4.2, 0, -9.2)]:
		deco.poner("arbusto", p, rng_deco.randf_range(0.8, 1.05), rng_deco.randf() * TAU)
	for i in 16:
		var p := Vector3(rng_deco.randf_range(-18, 18), 0, rng_deco.randf_range(-18, 18))
		if maxf(absf(p.x), absf(p.z)) > 11 and not _en_camino(p):
			deco.poner("arbusto", p, rng_deco.randf_range(0.7, 1.2), rng_deco.randf() * TAU)
	# Valla en el límite del terreno, abierta en el camino al pueblo.
	var l := LIMITE
	deco.poner_valla(Vector3(-l, 0, -l), Vector3(l, 0, -l))
	deco.poner_valla(Vector3(-l, 0, l), Vector3(-l, 0, -l))
	deco.poner_valla(Vector3(l, 0, l), Vector3(-l, 0, l))
	deco.poner_valla(Vector3(l, 0, 2.2), Vector3(l, 0, -l))
	deco.poner_valla(Vector3(l, 0, 6.2), Vector3(l, 0, l))
	deco.terminar()
	var huerto := Rect2(area).grow(0.35)
	deco.hierba(Rect2(-24, -24, 48, 48), 4200, 220, semilla_decoracion, func(q: Vector2) -> bool:
		return not huerto.has_point(q) and not Rect2(-3.3, -10, 6.6, 5.6).has_point(q) \
				and not Rect2(5.8, -2.1, 3.4, 1.6).has_point(q) and not Decorado.en_camino(q, CAMINOS))


## El camino al pueblo queda despejado, con más margen al sur para que los árboles no lo tapen.
func _en_camino(p: Vector3) -> bool:
	return p.x > 0 and p.z > 1.5 and p.z < 8.5


func _cartel_pueblo(pos: Vector3) -> void:
	var c := Piezas.cuerpo(self, Piezas.forma_cilindro(0.15, 1.6), pos, Vector3(0, 0.8, 0))
	Piezas.caja(c, Vector3(0.12, 1.6, 0.12), Vector3(0, 0.8, 0), Color(0.38, 0.24, 0.13))
	Piezas.caja(c, Vector3(1.7, 0.42, 0.08), Vector3(0.25, 1.35, 0.08), Color(0.55, 0.37, 0.2))
	var l := Label3D.new()
	l.text = "Ilwen →"
	l.font_size = 64
	l.outline_size = 12
	l.pixel_size = 0.005
	l.modulate = Color(1, 0.95, 0.8)
	l.position = Vector3(0.25, 1.35, 0.13)
	c.add_child(l)

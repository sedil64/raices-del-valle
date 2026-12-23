extends Node3D
## Menú de inicio: Continuar, Nueva partida, Cargar, Opciones y Salir. De fondo, la granja al
## atardecer con la cámara girando despacio. Todo se construye por código.

const ESCENA_JUEGO := "res://scenes/main.tscn"
const APARIENCIA := preload("res://resources/personajes/protagonista.tres")
const DiaNoche := preload("res://scripts/world/dia_noche.gd")
const PanelOpciones := preload("res://scripts/ui/panel_opciones.gd")

## Hora de la luz del fondo (17:30 = atardecer).
@export var hora_fondo := 17.3
## La cámara se balancea a un lado y a otro (no da la vuelta entera para no perder al personaje).
@export var amplitud_giro := 14.0

var _pivote: Node3D
var _personaje: PersonajeModular
var _ui: Control
var _principal: VBoxContainer
var _continuar: Button
var _ranuras: PanelContainer
var _ranuras_titulo: Label
var _ranuras_lista: VBoxContainer
var _confirmar: PanelContainer
var _confirmar_texto: Label
var _opciones: PanelContainer
var _fundido: ColorRect
var _modo_nueva := true
var _ranura_pendiente := 0
var _saliendo := false
var _espera_saludo := 3.0
var _t := 0.0


func _ready() -> void:
	TimeManager.pausado = true
	_crear_mundo()
	_crear_ui()
	_mostrar(_principal)
	# Fundido de entrada.
	_fundido.color.a = 1.0
	create_tween().tween_property(_fundido, "color:a", 0.0, 0.8)


func _process(delta: float) -> void:
	_t += delta
	_pivote.rotation.y = deg_to_rad(-20.0 + sin(_t * 0.12) * amplitud_giro)
	_personaje.reproducir(&"idle")
	_espera_saludo -= delta
	if _espera_saludo <= 0.0:
		_espera_saludo = randf_range(7.0, 11.0)
		_personaje.hacer(&"wave")


func _unhandled_input(evento: InputEvent) -> void:
	if evento.is_action_pressed("ui_cancel") and not _principal.visible and not _saliendo:
		get_viewport().set_input_as_handled()
		if _confirmar.visible:
			_mostrar(_ranuras)
		else:
			_mostrar(_principal)


# --- Acciones -------------------------------------------------------------

func _on_continuar() -> void:
	var n := SaveManager.ultima_ranura()
	if n > 0:
		_empezar(n, false)


func _abrir_ranuras(nueva: bool) -> void:
	_modo_nueva = nueva
	_ranuras_titulo.text = "Nueva partida: elige una ranura" if nueva else "Cargar partida"
	for hijo in _ranuras_lista.get_children():
		hijo.queue_free()
	var primero: Button = null
	for n in range(1, SaveManager.NUM_RANURAS + 1):
		var info := SaveManager.info_ranura(n)
		var b := Button.new()
		b.custom_minimum_size = Vector2(460, 64)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.text = _texto_ranura(n, info)
		b.disabled = not nueva and (info.is_empty() or info.has("danada"))
		b.pressed.connect(_on_ranura.bind(n, info))
		_ranuras_lista.add_child(b)
		if primero == null and not b.disabled:
			primero = b
	_mostrar(_ranuras)
	if primero:
		primero.grab_focus.call_deferred()


func _on_ranura(n: int, info: Dictionary) -> void:
	if _modo_nueva and not info.is_empty():
		_ranura_pendiente = n
		_confirmar_texto.text = "La ranura %d ya tiene una partida.\n¿Borrarla y empezar de nuevo?" % n
		_mostrar(_confirmar)
		(_confirmar.find_child("No", true, false) as Button).grab_focus.call_deferred()
		return
	_empezar(n, _modo_nueva)


func _empezar(n: int, nueva: bool) -> void:
	if _saliendo:
		return
	_saliendo = true
	SaveManager.usar_ranura(n)
	if nueva:
		SaveManager.borrar_ranura(n)
	SaveManager.empezar_nueva = nueva
	_ui.mouse_filter = Control.MOUSE_FILTER_STOP
	var t := create_tween()
	t.tween_property(_fundido, "color:a", 1.0, 0.6)
	await t.finished
	get_tree().change_scene_to_file(ESCENA_JUEGO)


func _texto_ranura(n: int, info: Dictionary) -> String:
	if info.is_empty():
		return "Ranura %d  ·  Vacía" % n
	if info.has("danada"):
		return "Ranura %d  ·  Partida dañada" % n
	var dia := int(info.dia_total)
	@warning_ignore("integer_division")
	var estacion: String = TimeManager.ESTACIONES[((dia - 1) / TimeManager.DIAS_POR_ESTACION) % TimeManager.ESTACIONES.size()]
	var dia_est := (dia - 1) % TimeManager.DIAS_POR_ESTACION + 1
	var fecha := String(info.fecha).replace("T", "  ").left(17)
	return "Ranura %d  ·  %s, día %d  ·  %d G\n        Guardada: %s" % [n, estacion, dia_est, int(info.oro), fecha]


func _mostrar(panel: Control) -> void:
	for p in [_principal, _ranuras, _confirmar, _opciones]:
		p.visible = p == panel
	if panel == _principal:
		_continuar.disabled = SaveManager.ultima_ranura() == 0
		var foco: Button = _continuar if not _continuar.disabled else _principal.find_child("Nueva", true, false)
		foco.grab_focus.call_deferred()
	elif panel == _opciones:
		_opciones.enfocar.call_deferred()


# --- Interfaz -------------------------------------------------------------

func _crear_ui() -> void:
	var capa := CanvasLayer.new()
	add_child(capa)
	_ui = Control.new()
	_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.theme = TemaUI.tema()
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa.add_child(_ui)

	# Degradado oscuro a la izquierda para que se lea el texto sobre el paisaje.
	var sombra := TextureRect.new()
	var grad := GradientTexture2D.new()
	grad.gradient = Gradient.new()
	grad.gradient.set_color(0, Color(0, 0, 0, 0.6))
	grad.gradient.set_color(1, Color(0, 0, 0, 0))
	grad.fill_to = Vector2(1, 0)
	sombra.texture = grad
	sombra.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	sombra.offset_right = 620
	sombra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(sombra)

	var columna := VBoxContainer.new()
	columna.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	columna.grow_vertical = Control.GROW_DIRECTION_BOTH
	columna.offset_left = 80
	columna.add_theme_constant_override("separation", 6)
	_ui.add_child(columna)
	var titulo := TemaUI.etiqueta("Raíces del Valle", 64, TemaUI.CREMA)
	titulo.add_theme_constant_override("outline_size", 12)
	columna.add_child(titulo)
	var lema := TemaUI.etiqueta("Cultiva la tierra. Despierta a los Numen.", 18, TemaUI.DORADO)
	columna.add_child(lema)
	var hueco := Control.new()
	hueco.custom_minimum_size = Vector2(0, 30)
	columna.add_child(hueco)

	_principal = VBoxContainer.new()
	_principal.add_theme_constant_override("separation", 10)
	columna.add_child(_principal)
	_continuar = TemaUI.boton("Continuar", _on_continuar)
	_principal.add_child(_continuar)
	var nueva := TemaUI.boton("Nueva partida", _abrir_ranuras.bind(true))
	nueva.name = "Nueva"
	_principal.add_child(nueva)
	_principal.add_child(TemaUI.boton("Cargar partida", _abrir_ranuras.bind(false)))
	_principal.add_child(TemaUI.boton("Opciones", func(): _mostrar(_opciones)))
	_principal.add_child(TemaUI.boton("Salir", func(): get_tree().quit()))

	_ranuras = PanelContainer.new()
	columna.add_child(_ranuras)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_ranuras.add_child(v)
	_ranuras_titulo = TemaUI.etiqueta("", 24, TemaUI.DORADO)
	v.add_child(_ranuras_titulo)
	_ranuras_lista = VBoxContainer.new()
	_ranuras_lista.add_theme_constant_override("separation", 8)
	v.add_child(_ranuras_lista)
	v.add_child(TemaUI.boton("Volver", func(): _mostrar(_principal), 0))

	_confirmar = PanelContainer.new()
	columna.add_child(_confirmar)
	var vc := VBoxContainer.new()
	vc.add_theme_constant_override("separation", 14)
	_confirmar.add_child(vc)
	_confirmar_texto = TemaUI.etiqueta("", 20)
	vc.add_child(_confirmar_texto)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 10)
	vc.add_child(fila)
	var si := TemaUI.boton("Sí, borrarla", func(): _empezar(_ranura_pendiente, true), 180)
	fila.add_child(si)
	var no := TemaUI.boton("No", func(): _mostrar(_ranuras), 120)
	no.name = "No"
	fila.add_child(no)

	_opciones = PanelOpciones.new()
	_opciones.cerrado.connect(func(): _mostrar(_principal))
	columna.add_child(_opciones)

	var version := TemaUI.etiqueta("v%s" % ProjectSettings.get_setting("application/config/version", "0"), 13, Color(1, 1, 1, 0.5))
	version.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	version.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	version.grow_vertical = Control.GROW_DIRECTION_BEGIN
	version.offset_right = -16
	version.offset_bottom = -10
	_ui.add_child(version)

	_fundido = ColorRect.new()
	_fundido.color = Color(0, 0, 0, 0)
	_fundido.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fundido.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_fundido)


# --- Fondo 3D -------------------------------------------------------------

func _crear_mundo() -> void:
	var entorno := WorldEnvironment.new()
	var env := Environment.new()
	var cielo_mat := ProceduralSkyMaterial.new()
	var cielo := Sky.new()
	cielo.sky_material = cielo_mat
	env.background_mode = Environment.BG_SKY
	env.sky = cielo
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.9
	env.ssao_enabled = true
	env.fog_enabled = true
	env.fog_light_color = Color(0.85, 0.7, 0.6)
	env.fog_density = 0.007
	entorno.environment = env
	add_child(entorno)
	var sol := DirectionalLight3D.new()
	sol.shadow_enabled = true
	add_child(sol)
	var luz = DiaNoche.new()
	luz.sol = sol
	luz.entorno = entorno
	luz.set_process(false)
	add_child(luz)
	luz.aplicar(hora_fondo)

	var caminos := [[Vector2(0, -3.0), Vector2(0, -0.6), 1.3], [Vector2(0, -0.9), Vector2(-14, 1.6), 1.5]]
	var huerto := Rect2(-2.9, 0.4, 7.0, 3.0)
	var suelo := MeshInstance3D.new()
	var plano := PlaneMesh.new()
	plano.size = Vector2(120, 120)
	suelo.mesh = plano
	suelo.material_override = Decorado.material_suelo(caminos, huerto)
	add_child(suelo)
	var casa := CasaInicial.new()
	casa.hora_fija = 18.7  # ventanas ya encendidas
	casa.position = Vector3(0, 0, -6.2)
	add_child(casa)
	var caja := preload("res://assets/entorno/caja_envio.glb").instantiate()
	caja.position = Vector3(2.9, 0, -3.2)
	add_child(caja)
	# Huerto maduro: una fila de cada cultivo, dibujado por la misma cuadrícula del juego.
	var granja := FarmGrid.new()
	granja.position = Vector3(0.1, 0, 0.4)
	add_child(granja)
	var filas := ["nabo_lunar", "zanahoria_sol", "fresa_rocio"]
	for fila in filas.size():
		var cultivo: CropData = load("res://resources/crops/%s.tres" % filas[fila])
		for x in range(-3, 4):
			var celda := Vector2i(x, fila)
			granja.usar_herramienta(celda, &"azada")
			granja.usar_herramienta(celda, &"regadera")
			if (x + fila) % 4 != 0:
				granja.sembrar(celda, cultivo)
				granja.celdas[celda].etapa = cultivo.etapa_madura()
				granja._actualizar_visual(celda)
	# Valla, árboles, arbustos y hierba.
	var deco := Decorado.new()
	add_child(deco)
	deco.poner_valla(Vector3(-5, 0, 4.6), Vector3(6, 0, 4.6))
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var colocados := 0
	while colocados < 70:
		var p := Vector3(rng.randf_range(-28, 28), 0, rng.randf_range(-30, 25))
		if p.length() < 11.0 or (p.z > 3.0 and p.x < 2.0):  # sin tapar la cámara
			continue
		deco.poner_arbol(rng, p, rng.randf_range(0.9, 1.5))
		colocados += 1
	for p: Vector3 in [Vector3(-4.3, 0, -5.0), Vector3(-4.8, 0, -7.0), Vector3(4.4, 0, -5.6), Vector3(5.4, 0, -3.8)]:
		deco.poner("arbusto", p, rng.randf_range(0.8, 1.1), rng.randf() * TAU)
	deco.poner("roca_a", Vector3(-7.0, 0, -3.6), 0.9, 0.6)
	deco.terminar()
	deco.hierba(Rect2(-18, -16, 36, 26), 3000, 160, 11, func(q: Vector2) -> bool:
		return not huerto.grow(0.3).has_point(q) and not Rect2(-3.3, -8.6, 6.8, 5.8).has_point(q) \
				and not Decorado.en_camino(q, caminos))
	# Protagonista junto al huerto
	_personaje = PersonajeModular.new()
	_personaje.apariencia = APARIENCIA
	_personaje.position = Vector3(-1.6, 0, -1.6)
	_personaje.rotation.y = deg_to_rad(20)
	add_child(_personaje)
	# Cámara en un pivote que gira despacio alrededor del huerto.
	_pivote = Node3D.new()
	_pivote.position = Vector3(0, 0, 0)
	add_child(_pivote)
	var cam := Camera3D.new()
	cam.position = Vector3(-4.5, 2.4, 8.0)
	cam.fov = 50
	_pivote.add_child(cam)
	# Mira a un punto a la izquierda del personaje para que quede a la derecha del menú.
	cam.look_at(Vector3(-4.2, 1.1, -1.0))
	cam.current = true

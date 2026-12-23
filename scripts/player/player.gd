extends CharacterBody3D
## Jugador: se mueve según la cámara, apunta a la celda de delante y usa el objeto seleccionado
## de la barra rápida (Inventario). Lo que tiene seleccionado se ve en su mano.

## Animación y energía de cada acción de herramienta.
const ANIMACION := {&"azada": &"swing", &"regadera": &"water", &"sembrar": &"plant"}
const COSTE := {&"azada": 2.0, &"regadera": 1.0, &"sembrar": 0.0}
const UMBRAL_CANSANCIO := 0.25

@export var velocidad := 4.0
@export var velocidad_correr := 6.5
@export var alcance := 0.85
@export var granja: FarmGrid
@export var camara_rig: Node3D

var mirando := Vector3.BACK
## Si está bloqueado (diálogos, mochila, dormir) no se mueve ni responde a los controles.
var bloqueado := false
var _indicacion := ""
var _timer_polvo_pasos := 0.0
var _timer_sudor := 2.0

@onready var modelo: Node3D = $Modelo
@onready var personaje: PersonajeModular = $Modelo/Personaje
var _marcador: MeshInstance3D


func _ready() -> void:
	add_to_group("jugador")
	_crear_marcador()
	Inventario.seleccion_cambiada.connect(func(_i: int): _actualizar_mano())
	EstadoJugador.energia_cambiada.connect(_on_energia_cambiada)
	_on_energia_cambiada(EstadoJugador.energia, EstadoJugador.energia_max)
	_actualizar_mano.call_deferred()


func _physics_process(delta: float) -> void:
	var entrada := Input.get_vector("mover_izquierda", "mover_derecha", "mover_arriba", "mover_abajo")
	var dir := Vector3(entrada.x, 0.0, entrada.y)
	if camara_rig:
		dir = dir.rotated(Vector3.UP, camara_rig.rotation.y)
	# Mientras dura una acción (cavar, regar...) el personaje no se mueve.
	if personaje.ocupado() or bloqueado:
		dir = Vector3.ZERO
	var corriendo := Input.is_action_pressed("correr")
	var rapidez := velocidad_correr if corriendo else velocidad
	if dir.length() > 0.05:
		mirando = dir.normalized()
		modelo.rotation.y = lerp_angle(modelo.rotation.y, atan2(mirando.x, mirando.z), 1.0 - exp(-14.0 * delta))
		personaje.reproducir(&"run" if corriendo else &"walk", dir.length())
		if corriendo and is_on_floor():
			_timer_polvo_pasos -= delta
			if _timer_polvo_pasos <= 0.0:
				_timer_polvo_pasos = 0.22
				EfectosGranja.paso_polvo(self, global_position - mirando * 0.18)
	else:
		personaje.reproducir(&"idle")
		_timer_polvo_pasos = 0.0

	# Gotita periódica de sudor cuando queda poca energía
	if not bloqueado and _esta_cansado():
		_timer_sudor -= delta
		if _timer_sudor <= 0.0:
			_timer_sudor = 3.8
			EfectosGranja.sudor_cansado(self, personaje.posicion_cabeza_global())

	velocity.x = dir.x * rapidez
	velocity.z = dir.z * rapidez
	velocity.y = 0.0 if is_on_floor() else velocity.y - 20.0 * delta
	move_and_slide()
	_actualizar_marcador()
	_actualizar_indicacion()


func _unhandled_input(evento: InputEvent) -> void:
	if bloqueado:
		return
	if evento.is_action_pressed("usar"):
		_usar()
	elif evento.is_action_pressed("interactuar"):
		_interactuar()
	elif evento.is_action_pressed("herramienta_sig"):
		Inventario.seleccionar((Inventario.seleccionada + 1) % Inventario.COLUMNAS)
	elif evento.is_action_pressed("herramienta_ant"):
		Inventario.seleccionar((Inventario.seleccionada - 1 + Inventario.COLUMNAS) % Inventario.COLUMNAS)
	elif InputMap.has_action("dormir_debug") and evento.is_action_pressed("dormir_debug"):
		EventBus.dormir_pedido.emit(false)
	else:
		for i in Inventario.COLUMNAS:
			if evento.is_action_pressed("herramienta_%d" % (i + 1)):
				Inventario.seleccionar(i)


func celda_objetivo() -> Vector2i:
	return granja.celda_desde_pos(global_position + mirando * alcance)


## El Interactuable más cercano que esté a su alcance y más o menos delante.
func interactuable_cercano() -> Interactuable:
	var mejor: Interactuable = null
	var mejor_dist := INF
	for n in get_tree().get_nodes_in_group("interactuable"):
		var obj := n as Interactuable
		var hacia := obj.global_position - global_position
		hacia.y = 0.0
		var dist := hacia.length()
		if dist > obj.radio or dist >= mejor_dist:
			continue
		if dist > 0.4 and hacia.normalized().dot(mirando) < 0.2:
			continue
		mejor = obj
		mejor_dist = dist
	return mejor


## Coloca al jugador (al despertar o al cargar) mirando hacia `direccion`.
func colocar(pos: Vector3, direccion := Vector3.BACK) -> void:
	global_position = pos
	velocity = Vector3.ZERO
	mirando = direccion.normalized()
	modelo.rotation.y = atan2(mirando.x, mirando.z)
	if camara_rig:
		camara_rig.centrar()


# --- Acciones ---------------------------------------------------------------

func _usar() -> void:
	if personaje.ocupado():
		return
	var it := Inventario.item_seleccionado()
	if it == null:
		return
	var celda := celda_objetivo()
	var centro := granja.centro_celda(celda)
	match it.tipo:
		ItemData.Tipo.HERRAMIENTA:
			if not _gastar(it.accion):
				return
			personaje.hacer(ANIMACION.get(it.accion, &"swing"))
			var aviso := granja.usar_herramienta(celda, it.accion)
			_avisar(aviso)
			_emitir_efecto_herramienta(it.accion, centro, aviso == "")
		ItemData.Tipo.SEMILLA:
			var error := granja.puede_sembrar(celda)
			if error != "":
				_avisar(error.strip_edges())
				return
			personaje.hacer(ANIMACION[&"sembrar"])
			if granja.sembrar(celda, it.cultivo):
				Inventario.quitar_de(Inventario.seleccionada, 1)
				EfectosGranja.semillas(self, centro)
				personaje.impulsar_rebote(1.05)
		ItemData.Tipo.CULTIVO:
			_avisar("Llévalo a la caja de envío para venderlo.")


func _interactuar() -> void:
	var obj := interactuable_cercano()
	if obj:
		obj.interactuar(self)
		return
	var celda := celda_objetivo()
	var cultivo := granja.cultivo_maduro(celda)
	if cultivo == null:
		return
	if Inventario.espacio_para(cultivo.cosecha) < 1:
		_avisar("La mochila está llena.")
		return
	var centro := granja.centro_celda(celda)
	granja.cosechar(celda)
	Inventario.agregar(cultivo.cosecha, 1)
	personaje.hacer(&"plant")
	personaje.expresar(&"feliz", 1.35)
	EfectosGranja.cosecha(self, centro, cultivo.color_fruto)
	EfectosGranja.emocion_feliz(self, personaje.posicion_cabeza_global())


func _emitir_efecto_herramienta(accion: StringName, pos_celda: Vector3, exito: bool) -> void:
	match accion:
		&"azada":
			personaje.expresar(&"esfuerzo", 0.45)
			if exito:
				EfectosGranja.polvo_azada(self, pos_celda)
		&"regadera":
			personaje.impulsar_rebote(1.04)
			EfectosGranja.gotas_riego(self, pos_celda)
			get_tree().create_timer(0.20).timeout.connect(func() -> void:
				if is_instance_valid(self):
					EfectosGranja.gotas_riego(self, pos_celda)
			)


func _gastar(accion: StringName) -> bool:
	var coste: float = COSTE.get(accion, 0.0)
	if coste > 0.0 and not EstadoJugador.gastar(coste):
		_avisar("Estás agotado. Deberías irte a dormir.")
		personaje.expresar(&"agotado", 1.15)
		EfectosGranja.sudor_cansado(self, personaje.posicion_cabeza_global())
		return false
	return true


func _on_energia_cambiada(actual: float, maxima: float) -> void:
	var cansado := maxima > 0.0 and (actual / maxima) <= UMBRAL_CANSANCIO
	if personaje:
		personaje.establecer_cansado(cansado)


func _esta_cansado() -> bool:
	return EstadoJugador.energia_max > 0.0 and (EstadoJugador.energia / EstadoJugador.energia_max) <= UMBRAL_CANSANCIO


func _actualizar_mano() -> void:
	var it := Inventario.item_seleccionado()
	personaje.sostener(it.modelo_mano if it else "")


func _avisar(texto: String) -> void:
	if texto != "":
		EventBus.mensaje.emit(texto)


# --- Ayudas visuales --------------------------------------------------------

func _actualizar_indicacion() -> void:
	var obj := interactuable_cercano() if not bloqueado else null
	var texto := ""
	if obj:
		texto = "E: %s" % obj.texto_actual()
	elif granja.esta_madura(celda_objetivo()):
		texto = "E: Cosechar"
	if texto != _indicacion:
		_indicacion = texto
		EventBus.indicacion.emit(texto)


func _crear_marcador() -> void:
	_marcador = MeshInstance3D.new()
	var caja := BoxMesh.new()
	caja.size = Vector3(0.98, 0.02, 0.98)
	_marcador.mesh = caja
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1, 1, 0.7, 0.35)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_marcador.material_override = m
	_marcador.top_level = true
	add_child(_marcador)


func _actualizar_marcador() -> void:
	var celda := celda_objetivo()
	_marcador.global_position = granja.centro_celda(celda) + Vector3(0, 0.07, 0)
	_marcador.visible = granja.es_cultivable(celda) or granja.esta_labrada(celda)

extends Node
## Orquesta el final del día: preguntar si dormir, fundido a negro, avanzar el reloj, recuperar
## energía, guardar y despertar en casa. También el desmayo a las 2:00 y la carga al empezar.

@export var jugador: Node3D
@export var hud: CanvasLayer
@export var cama: Interactuable
## Dónde aparece el jugador al despertar y hacia dónde mira.
@export var punto_despertar: Marker3D

var _durmiendo := false


func _ready() -> void:
	EventBus.dormir_pedido.connect(dormir)
	EventBus.menu_cambiado.connect(func(abierto: bool): if not _durmiendo: _bloquear(abierto))
	TimeManager.hora_limite.connect(func(): dormir(true))
	if cama:
		cama.usado.connect(func(_quien: Node): _preguntar_dormir())
	var args := OS.get_cmdline_user_args()
	if not ("nueva" in args or "demo" in args) and SaveManager.existe():
		_cargar.call_deferred()


func _cargar() -> void:
	if SaveManager.cargar():
		_despertar_en_casa()
		EventBus.mensaje.emit("Partida cargada: %s, día %d" % [TimeManager.estacion(), TimeManager.dia_de_estacion()])


func _preguntar_dormir() -> void:
	if _durmiendo:
		return
	_bloquear(true)
	var si: bool = await hud.preguntar("¿Dormir hasta mañana?\n(Se guardará la partida)")
	if si:
		dormir(false)
	else:
		_bloquear(false)


func dormir(desmayo: bool) -> void:
	if _durmiendo:
		return
	_durmiendo = true
	_bloquear(true)
	if desmayo:
		hud.mostrar_mensaje("Te tambaleas de cansancio...")
	await hud.fundido(1.0, 1.2 if desmayo else 0.8)
	TimeManager.dormir()
	EstadoJugador.recuperar(EstadoJugador.RECUPERACION_DESMAYO if desmayo else 1.0)
	if desmayo:
		# Penalización suave: alguien te lleva a casa y cobra la "ayuda".
		@warning_ignore("integer_division")
		var multa := mini(EstadoJugador.oro / 10, 500)
		EstadoJugador.cambiar_oro(-multa)
	_despertar_en_casa()
	var guardado := SaveManager.guardar()
	hud.mostrar_titulo("%s · Día %d" % [TimeManager.estacion(), TimeManager.dia_de_estacion()])
	await get_tree().create_timer(1.0).timeout
	await hud.fundido(0.0, 0.8)
	if desmayo:
		hud.mostrar_mensaje("Te desmayaste. Alguien te llevó a casa... (energía a la mitad)")
	elif not guardado:
		hud.mostrar_mensaje("¡No se pudo guardar la partida!")
	_bloquear(false)
	_durmiendo = false


func _despertar_en_casa() -> void:
	if jugador and punto_despertar:
		jugador.colocar(punto_despertar.global_position, punto_despertar.global_basis.z)


func _bloquear(b: bool) -> void:
	TimeManager.pausado = b
	if jugador:
		jugador.bloqueado = b

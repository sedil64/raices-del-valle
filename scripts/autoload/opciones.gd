extends Node
## Opciones del jugador (pantalla completa y volumen). Se guardan en user://opciones.cfg,
## aparte de las partidas, y se aplican al arrancar.

signal cambiadas

const RUTA := "user://opciones.cfg"

var pantalla_completa := false
## Volumen general de 0 a 1.
var volumen := 0.8


func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(RUTA) == OK:
		pantalla_completa = bool(cfg.get_value("video", "pantalla_completa", false))
		volumen = float(cfg.get_value("audio", "volumen", 0.8))
	aplicar()


func aplicar() -> void:
	# En las pruebas sin ventana no hay pantalla que cambiar.
	if DisplayServer.get_name() != "headless":
		var modo := DisplayServer.WINDOW_MODE_FULLSCREEN if pantalla_completa else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != modo:
			DisplayServer.window_set_mode(modo)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volumen, 0.0001)))
	AudioServer.set_bus_mute(0, volumen <= 0.001)
	cambiadas.emit()


func cambiar_pantalla_completa(si: bool) -> void:
	pantalla_completa = si
	aplicar()
	guardar()


func cambiar_volumen(v: float) -> void:
	volumen = clampf(v, 0.0, 1.0)
	aplicar()
	guardar()


func guardar() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("video", "pantalla_completa", pantalla_completa)
	cfg.set_value("audio", "volumen", volumen)
	cfg.save(RUTA)

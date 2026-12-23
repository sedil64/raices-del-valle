extends SceneTree
## Pruebas sin ventana del pueblo: viajar, horarios de los vecinos, diálogos y desmayo fuera de casa.
## Uso: godot --headless --fixed-fps 60 --path . -s tests/test_pueblo.gd
## (--fixed-fps simula el tiempo tan rápido como puede el ordenador, sin esperar al reloj real.)

var main: Node
var fallos := 0


func _initialize() -> void:
	var sm: Node = root.get_node("SaveManager")
	sm.ruta = "user://test_pueblo.json"  # nunca tocar la partida real
	sm.borrar()
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_probar.call_deferred()


func _probar() -> void:
	var tm: Node = root.get_node("TimeManager")
	var jugador = main.get_node("Player")
	var pueblo = main.get_node("Pueblo")
	var zonas = main.get_node("GestorZonas")
	var dialogo = main.get_node("HUD/DialogoUI")
	for i in 10:
		await physics_frame

	print("Viajar")
	jugador.global_position = main.get_node("PortalPueblo").global_position
	await _hasta(func(): return zonas.viajando, 2.0)
	_check(tm.pausado and jugador.bloqueado, "el reloj y el jugador se paran durante el viaje")
	await _hasta(func(): return not zonas.viajando, 5.0)
	var llegada: Vector3 = pueblo.get_node("LlegadaPueblo").global_position
	_check(jugador.global_position.distance_to(llegada) < 0.3, "pisar el camino lleva al pueblo")
	_check(not tm.pausado and not jugador.bloqueado, "al llegar todo sigue")
	jugador.global_position = pueblo.get_node("PortalGranja").global_position
	await _hasta(func(): return zonas.viajando, 2.0)
	await _hasta(func(): return not zonas.viajando, 5.0)
	_check(jugador.global_position.distance_to(main.get_node("LlegadaGranja").global_position) < 0.3, "y se vuelve a la granja")

	print("Horarios")
	var vecinos: Array = pueblo.get_node("Vecinos").get_children()
	for v in vecinos:
		for h in v.datos.horario:
			var punto: String = v.datos.horario[h]
			_check(pueblo.has_node("Puntos/" + punto), "%s a las %d: existe %s" % [v.datos.nombre, h, punto])
		_check(v.dentro and not v.visible and not v.is_in_group("interactuable"), "%s a las 6:00 está en casa" % v.datos.nombre)
	# Recorrer el día entero caminando, sin teletransportes.
	for h in range(7, 22):
		tm.minutos = h * 60
		tm.minuto_cambiado.emit(tm.minutos)
		tm.pausado = false
		await _hasta(func(): return vecinos.all(func(v): return v._llego), 40.0)
		for v in vecinos:
			if v.datos.horario.has(h):
				var d: float = v.global_position.distance_to(pueblo.get_node("Puntos/" + v.lugar).global_position)
				_check(v._llego and d < 0.6, "%s llega a %s a las %d:00 (a %.2f m)" % [v.datos.nombre, v.lugar, h, d])
	_check(vecinos.all(func(v): return v.dentro), "por la noche todos están en casa")

	print("Diálogo")
	tm.minutos = 10 * 60
	call_group("vecinos", "colocar_ahora")
	var olaya = pueblo.get_node("Vecinos/Olaya")
	_check(olaya.lugar == "Tienda" and pueblo.get_node("Region/TiendaPueblo").esta_abierta(), "a las 10:00 Olaya atiende la tienda abierta")
	jugador.colocar(olaya.global_position + Vector3(0, 0, 1.2), Vector3.FORWARD)
	_check(jugador.interactuable_cercano() == olaya, "de cerca se le puede hablar")
	olaya.interactuar(jugador)
	_check(dialogo.abierto and jugador.bloqueado and tm.pausado, "hablar abre el diálogo y para el tiempo")
	var primera: String = dialogo._texto.text
	dialogo.avanzar()
	_check(dialogo.abierto and dialogo._texto.visible_ratio == 1.0, "la primera pulsación completa el texto")
	dialogo.avanzar()
	_check(not dialogo.abierto and not jugador.bloqueado and not tm.pausado, "la segunda lo cierra y todo sigue")
	olaya.interactuar(jugador)
	_check(dialogo._texto.text != primera, "la siguiente vez dice otra cosa")
	dialogo.cerrar()
	pueblo.get_node("Region/Tablon").interactuar(jugador)
	_check(dialogo.abierto and dialogo._paginas.size() == 3, "el tablón tiene varias páginas")
	dialogo.cerrar()

	print("Desmayo en el pueblo")
	jugador.global_position = llegada + Vector3(5, 0, 0)
	tm.minutos = 26 * 60 - 10
	tm._limite_emitido = false
	tm.avanzar_minutos(10)
	var gestor = main.get_node("GestorDia")
	await _hasta(func(): return not gestor._durmiendo, 10.0)
	_check(jugador.global_position.distance_to(main.get_node("PuntoDespertar").global_position) < 0.1, "despierta en la granja")
	_check(main.get_node("CameraRig").global_position.distance_to(jugador.global_position) < 0.5, "con la cámara en la granja")

	root.get_node("SaveManager").borrar()
	print("RESULTADO: %s" % ("OK" if fallos == 0 else "%d FALLOS" % fallos))
	quit(fallos)


## Espera a que se cumpla la condición o pasen `limite` segundos de juego.
func _hasta(cond: Callable, limite: float) -> void:
	var t := 0.0
	while not cond.call() and t < limite:
		await physics_frame
		t += 1.0 / Engine.physics_ticks_per_second


func _check(cond: bool, nombre: String) -> void:
	print(("  ✓ " if cond else "  ✗ ") + nombre)
	if not cond:
		fallos += 1

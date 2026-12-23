extends SceneTree
## Pruebas sin ventana: ciclo de cultivo, reloj, energía y guardado.
## Uso: godot --headless --path . -s tests/test_granja.gd
## (Variables sin tipo de clase: los scripts -s compilan antes que los autoloads.)

var main: Node
var _hecho := false
var codigo_salida := 0
var fallos := 0


func _initialize() -> void:
	var sm: Node = root.get_node("SaveManager")
	sm.ruta = "user://test_partida.json"  # nunca tocar la partida real
	sm.borrar()
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


var _fase := 0
var _espera := 0.0
var _antes := {}


func _process(delta: float) -> bool:
	match _fase:
		0:
			_probar_cultivo()
			_probar_reloj()
			_probar_energia()
			_probar_guardado()
			_probar_inventario()
			_probar_economia()
			_empezar_desmayo()
			_fase = 1
		1:
			# Esperar a que termine la secuencia de dormir (fundidos y pausa).
			_espera += delta
			var gestor = main.get_node("GestorDia")
			if not gestor._durmiendo or _espera > 10.0:
				_comprobar_desmayo()
				_fase = 2
		2:
			root.get_node("SaveManager").borrar()
			codigo_salida = fallos
			print("RESULTADO: %s" % ("OK" if fallos == 0 else "%d FALLOS" % fallos))
			quit(codigo_salida)
			_fase = 3
	return false


func _empezar_desmayo() -> void:
	print("Desmayo (secuencia completa)")
	var tm: Node = root.get_node("TimeManager")
	var ej: Node = root.get_node("EstadoJugador")
	ej.cambiar_oro(1000 - ej.oro)
	ej.gastar(500.0)
	main.get_node("Player").global_position = Vector3(4, 0, 4)
	# Lo que esté en la caja se cobra igual aunque te desmayes (después de la multa).
	main.get_node("CajaEnvio").contenido = [{"id": &"nabo_lunar", "cantidad": 2}]
	_antes = {"dia": tm.dia_total}
	tm.minutos = 26 * 60 - 10
	tm.pausado = false
	tm._limite_emitido = false
	tm.avanzar_minutos(10)  # llega a las 02:00 -> el GestorDia duerme al jugador


func _comprobar_desmayo() -> void:
	var tm: Node = root.get_node("TimeManager")
	var ej: Node = root.get_node("EstadoJugador")
	var jugador: Node3D = main.get_node("Player")
	var punto: Node3D = main.get_node("PuntoDespertar")
	_check(not main.get_node("GestorDia")._durmiendo, "la secuencia termina")
	_check(tm.dia_total == _antes.dia + 1 and tm.texto_hora() == "06:00", "despierta al día siguiente a las 06:00")
	_check(is_equal_approx(ej.energia, ej.energia_max * 0.5), "con la mitad de energía")
	_check(ej.oro == 900 + 70, "pierde el 10 %% del oro y cobra la caja (1000 -> 900 + 70 = %d)" % ej.oro)
	_check(main.get_node("CajaEnvio").contenido.is_empty(), "la caja queda vacía")
	_check(jugador.global_position.distance_to(punto.global_position) < 0.1, "aparece en casa")
	_check(not tm.pausado and not jugador.bloqueado, "el reloj y el jugador se desbloquean")
	_check(root.get_node("SaveManager").existe(), "guarda la partida al dormir")


func _probar_cultivo() -> void:
	print("Cultivo")
	var g = main.get_node("FarmGrid")
	var tm: Node = root.get_node("TimeManager")
	var c := Vector2i(0, 0)
	_check(g.usar_herramienta(Vector2i(20, 20), &"azada") != "", "no labra fuera de la zona")
	g.usar_herramienta(c, &"azada")
	_check(g.esta_labrada(c), "labra")
	_check(g.puede_sembrar(Vector2i(1, 0)) != "", "no siembra en tierra sin labrar")
	g.usar_herramienta(c, &"semillas")
	var dias: int = g.semilla_actual.dias_hasta_madurar()
	tm.dormir()
	_check(g.celdas[c].etapa == 0, "sin regar no crece")
	for i in dias:
		g.usar_herramienta(c, &"regadera")
		tm.dormir()
	_check(g.esta_madura(c), "madura tras %d días regados" % dias)
	_check(g.cosechar(c) == g.semilla_actual, "cosecha y devuelve el cultivo")
	_check(g.celdas[c].cultivo == null and g.esta_labrada(c), "queda labrada y vacía")


func _probar_reloj() -> void:
	print("Reloj")
	var tm: Node = root.get_node("TimeManager")
	tm.dormir()
	_check(tm.texto_hora() == "06:00", "al despertar son las 06:00")
	tm.avanzar_minutos(18 * 60 + 30)
	_check(tm.texto_hora() == "00:30", "pasada la medianoche marca 00:30")
	var avisos := [0]
	tm.hora_limite.connect(func(): avisos[0] += 1)
	tm.avanzar_minutos(90)
	tm.avanzar_minutos(10)
	_check(avisos[0] == 1, "a las 02:00 avisa una sola vez del desmayo")
	var dia_antes: int = tm.dia_total
	tm.dormir()
	_check(tm.dia_total == dia_antes + 1 and tm.minutos == 360, "dormir pasa al día siguiente a las 06:00")
	_check(tm.estacion() == "Primavera", "sigue siendo primavera")


func _probar_energia() -> void:
	print("Energía")
	var ej: Node = root.get_node("EstadoJugador")
	ej.recuperar()
	_check(ej.gastar(30.0) and is_equal_approx(ej.energia, 70.0), "gastar resta energía")
	ej.gastar(500.0)
	_check(ej.agotado() and ej.energia == 0.0, "no baja de 0")
	_check(not ej.gastar(1.0), "agotado no puede gastar")
	ej.recuperar(0.5)
	_check(is_equal_approx(ej.energia, 50.0), "desmayo: despierta con la mitad")


func _probar_guardado() -> void:
	print("Guardado")
	var g = main.get_node("FarmGrid")
	var tm: Node = root.get_node("TimeManager")
	var ej: Node = root.get_node("EstadoJugador")
	var sm: Node = root.get_node("SaveManager")
	var crop: Resource = g.semilla_actual
	g.usar_herramienta(Vector2i(2, 1), &"azada")
	g.usar_herramienta(Vector2i(2, 1), &"semillas")
	g.celdas[Vector2i(2, 1)].etapa = 2
	g.usar_herramienta(Vector2i(3, 1), &"azada")
	g.usar_herramienta(Vector2i(3, 1), &"regadera")
	ej.cambiar_oro(123 - ej.oro)
	var dia: int = tm.dia_total
	var n_celdas: int = g.celdas.size()
	_check(sm.guardar(), "guarda sin errores")
	# Estropear el estado y volver a cargar.
	tm.dormir()
	g.cargar_estado({})
	ej.cambiar_oro(999)
	_check(sm.cargar(), "carga sin errores")
	_check(tm.dia_total == dia, "recupera el día")
	_check(ej.oro == 123, "recupera el oro")
	_check(g.celdas.size() == n_celdas, "recupera las celdas labradas")
	var c: Dictionary = g.celdas.get(Vector2i(2, 1), {})
	_check(c.get("cultivo") == crop and c.get("etapa") == 2, "recupera el cultivo y su etapa")
	_check(g.celdas.get(Vector2i(3, 1), {}).get("regada") == true, "recupera la tierra regada")


func _probar_inventario() -> void:
	print("Inventario")
	var inv: Node = root.get_node("Inventario")
	var sm: Node = root.get_node("SaveManager")
	inv.nueva_partida()
	_check(inv.contar(&"azada") == 1 and inv.contar(&"semillas_nabo_lunar") == 15, "empieza con azada, regadera y 15 semillas")
	_check(inv.item_en(0).accion == &"azada" and inv.item_en(2).cultivo != null, "los objetos tienen sus datos")
	_check(inv.item_en(0).icono != null, "los objetos tienen icono")
	_check(inv.agregar(&"nabo_lunar", 120) == 0 and inv.contar(&"nabo_lunar") == 120, "apila (99 + 21) en dos casillas")
	var resto: int = inv.agregar(&"nabo_lunar", 99 * 20)
	_check(resto > 0, "si la mochila se llena devuelve lo que no cabe")
	_check(inv.espacio_para(&"azada") == 0, "llena: no cabe nada más")
	inv.nueva_partida()
	inv.mover(0, 5)
	_check(inv.item_en(5).id == &"azada" and inv.item_en(0) == null, "mover a casilla vacía")
	inv.mover(5, 1)
	_check(inv.item_en(1).id == &"azada" and inv.item_en(5).id == &"regadera", "intercambiar casillas")
	inv.agregar(&"nabo_lunar", 3)
	inv.seleccionar(2)
	_check(inv.quitar_de(2, 1) == 1 and inv.cantidad_en(2) == 14, "gastar una semilla")
	sm.guardar()
	inv.nueva_partida()
	sm.cargar()
	_check(inv.item_en(1).id == &"azada" and inv.cantidad_en(2) == 14 and inv.contar(&"nabo_lunar") == 3, "la mochila se guarda y se carga")
	_check(inv.seleccionada == 2, "recuerda la casilla seleccionada")


func _probar_economia() -> void:
	print("Caja de envío y tienda")
	var inv: Node = root.get_node("Inventario")
	var ej: Node = root.get_node("EstadoJugador")
	var sm: Node = root.get_node("SaveManager")
	var caja = main.get_node("CajaEnvio")
	var tienda = main.get_node("Tienda")
	inv.nueva_partida()
	caja.contenido.clear()
	# Caja de envío
	inv.agregar(&"nabo_lunar", 5)
	var i_nabo := -1
	for i in inv.casillas.size():
		if inv.casillas[i] and inv.casillas[i].id == &"nabo_lunar":
			i_nabo = i
	_check(caja.meter(0) == 0 and inv.contar(&"azada") == 1, "las herramientas no se pueden vender")
	_check(caja.meter(i_nabo) == 5 and inv.contar(&"nabo_lunar") == 0, "mete la pila entera en la caja")
	_check(caja.valor() == 5 * 35, "calcula lo que vale (5 × 35 G)")
	inv.agregar(&"nabo_lunar", 2)
	caja.meter(i_nabo)
	_check(caja.contenido.size() == 1 and caja.contenido[0].cantidad == 7, "junta la misma cosa seguida")
	inv.seleccionar(i_nabo)
	caja.sacar_ultimo()
	_check(caja.contenido.is_empty() and inv.contar(&"nabo_lunar") == 7, "saca lo último que metiste")
	caja.meter(i_nabo)
	sm.guardar()
	caja.contenido.clear()
	sm.cargar()
	_check(caja.valor() == 7 * 35, "el contenido de la caja se guarda")
	ej.cambiar_oro(100 - ej.oro)
	_check(caja.liquidar() == 245 and ej.oro == 345 and caja.contenido.is_empty(), "al liquidar paga y se vacía")
	# Tienda
	var tm: Node = root.get_node("TimeManager")
	tm.minutos = 7 * 60
	_check(not tienda.esta_abierta(), "a las 7:00 está cerrada")
	tm.minutos = 10 * 60
	_check(tienda.esta_abierta(), "a las 10:00 está abierta")
	_check(tienda.comprar(&"azada", 1) != "", "no vende lo que no tiene precio")
	_check(tienda.comprar(&"semillas_zanahoria_sol", 5) == "", "compra 5 semillas de zanahoria")
	_check(ej.oro == 345 - 5 * 35 and inv.contar(&"semillas_zanahoria_sol") == 5, "cobra 175 G y las mete en la mochila")
	_check(tienda.comprar(&"semillas_fresa_rocio", 5) != "" and ej.oro == 170, "sin oro suficiente no compra ni cobra")
	_check(inv.item(&"semillas_fresa_rocio").cultivo.etapa_rebrote >= 0, "la fresa rebrota")
	for id in tienda.catalogo:
		var it = inv.item(id)
		_check(it != null and it.precio_compra > 0 and it.icono != null and it.cultivo != null, "%s se vende y tiene icono y cultivo" % id)
		var cosecha = inv.item(it.cultivo.cosecha)
		_check(cosecha != null and cosecha.se_puede_vender(), "%s da una cosecha vendible" % id)
	caja.contenido.clear()


func _check(cond: bool, nombre: String) -> void:
	print(("  ✓ " if cond else "  ✗ ") + nombre)
	if not cond:
		fallos += 1

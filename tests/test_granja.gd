extends SceneTree
## Prueba sin ventana del ciclo labrar → sembrar → regar → crecer → cosechar.
## Uso: godot --headless --path . -s tests/test_granja.gd

var main: Node
var _hecho := false
var codigo_salida := 0


func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)


func _process(_delta: float) -> bool:
	if _hecho:
		return true
	_hecho = true
	_probar()
	quit(codigo_salida)
	return false


func _probar() -> void:
	var g = main.get_node("FarmGrid")  # sin tipo: los scripts -s compilan antes que los autoloads
	var tm: Node = root.get_node("TimeManager")
	var c := Vector2i(0, 0)
	var fallos := 0
	fallos += _check(g.usar_herramienta(Vector2i(20, 20), &"azada") != "", "no labra fuera de la zona")
	g.usar_herramienta(c, &"azada")
	fallos += _check(g.esta_labrada(c), "labra")
	g.usar_herramienta(c, &"semillas")
	var dias: int = g.semilla_actual.dias_hasta_madurar()
	tm.dormir()  # sin regar: no crece
	fallos += _check(g.celdas[c].etapa == 0, "sin regar no crece")
	for i in dias:
		g.usar_herramienta(c, &"regadera")
		tm.dormir()
	fallos += _check(g.esta_madura(c), "madura tras %d días regados" % dias)
	fallos += _check(g.interactuar(c).begins_with("Cosechaste"), "cosecha")
	fallos += _check(g.celdas[c].cultivo == null and g.esta_labrada(c), "queda labrada y vacía")
	codigo_salida = fallos
	print("RESULTADO: %s" % ("OK" if fallos == 0 else "%d FALLOS" % fallos))


func _check(cond: bool, nombre: String) -> int:
	print(("  ✓ " if cond else "  ✗ ") + nombre)
	return 0 if cond else 1

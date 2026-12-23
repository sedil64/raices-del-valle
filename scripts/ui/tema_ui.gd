class_name TemaUI
## Estilo común de los menús (madera oscura con borde dorado), para que todos se vean igual.

const FONDO := Color(0.16, 0.12, 0.09, 0.92)
const BORDE := Color("8a6a3e")
const DORADO := Color("ffd76a")
const CREMA := Color("f3e6c8")

static var _tema: Theme


static func tema() -> Theme:
	if _tema:
		return _tema
	_tema = Theme.new()
	_tema.default_font_size = 18
	var normal := estilo(Color(0.3, 0.22, 0.14, 0.95), BORDE, 2, 10)
	var encima := estilo(Color(0.42, 0.31, 0.19, 0.98), DORADO, 2, 10)
	var pulsado := estilo(Color(0.22, 0.16, 0.1, 1.0), DORADO, 2, 10)
	var apagado := estilo(Color(0.22, 0.18, 0.14, 0.7), Color(0.4, 0.33, 0.25), 2, 10)
	var foco := estilo(Color(0, 0, 0, 0), DORADO, 3, 10)
	for tipo in ["Button", "CheckButton", "OptionButton"]:
		_tema.set_stylebox("normal", tipo, normal)
		_tema.set_stylebox("hover", tipo, encima)
		_tema.set_stylebox("pressed", tipo, pulsado)
		_tema.set_stylebox("disabled", tipo, apagado)
		_tema.set_stylebox("focus", tipo, foco)
		_tema.set_color("font_color", tipo, CREMA)
		_tema.set_color("font_hover_color", tipo, Color.WHITE)
		_tema.set_color("font_focus_color", tipo, Color.WHITE)
		_tema.set_color("font_disabled_color", tipo, Color(1, 1, 1, 0.35))
	_tema.set_color("font_color", "Label", CREMA)
	_tema.set_color("font_outline_color", "Label", Color(0, 0, 0, 0.85))
	_tema.set_constant("outline_size", "Label", 4)
	_tema.set_stylebox("panel", "PanelContainer", estilo(FONDO, BORDE, 3, 20))
	var barra := StyleBoxFlat.new()
	barra.bg_color = Color(0, 0, 0, 0.5)
	barra.set_corner_radius_all(4)
	barra.content_margin_top = 4
	barra.content_margin_bottom = 4
	var relleno := barra.duplicate() as StyleBoxFlat
	relleno.bg_color = DORADO.darkened(0.2)
	_tema.set_stylebox("slider", "HSlider", barra)
	_tema.set_stylebox("grabber_area", "HSlider", relleno)
	_tema.set_stylebox("grabber_area_highlight", "HSlider", relleno)
	return _tema


static func estilo(fondo: Color, borde: Color, grosor: int, margen: int) -> StyleBoxFlat:
	var e := StyleBoxFlat.new()
	e.bg_color = fondo
	e.border_color = borde
	e.set_border_width_all(grosor)
	e.set_corner_radius_all(6)
	e.set_content_margin_all(margen)
	return e


static func etiqueta(texto: String, tam := 18, color := CREMA) -> Label:
	var l := Label.new()
	l.text = texto
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func boton(texto: String, accion: Callable, ancho := 260) -> Button:
	var b := Button.new()
	b.text = texto
	b.custom_minimum_size = Vector2(ancho, 46)
	b.pressed.connect(accion)
	return b

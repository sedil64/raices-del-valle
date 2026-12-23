@tool
class_name PersonajeModular
extends Node3D
## Monta un personaje a partir de una AparienciaPersonaje: cuerpo base con esqueleto y
## animaciones, piezas colgadas de los huesos, personalización de colores por zona y
## vida en tiempo real (parpadeo automático, expresiones faciales y squash-and-stretch).

signal accion_terminada(nombre: StringName)

const RUTA := "res://assets/personajes/"
const SHADER_RECOLOR := preload("res://assets/shaders/personaje_recolor.gdshader")
const HEROES_DETALLADOS := {
	"a": {"modelo": "base/hero_hombre.glb", "mascara": "base/hero_hombre_mask.png"},
	"b": {"modelo": "base/hero_mujer.glb", "mascara": "base/hero_mujer_mask.png"},
}
const ALIAS_HUESOS := {
	"hand.R": "mixamorig_RightHand",
	"hand_R": "mixamorig_RightHand",
	"hand.L": "mixamorig_LeftHand",
	"hand_L": "mixamorig_LeftHand",
	"head": "mixamorig_Head",
}
const ZONAS: Array[StringName] = [&"Piel", &"Pelo", &"Ojos", &"Ropa1", &"Ropa2", &"Calzado"]
## Colores fijos: el color va entero en el vértice.
const PALETA := &"Palette"
const BUCLES: Array[StringName] = [&"idle", &"walk", &"run"]

@export var apariencia: AparienciaPersonaje:
	set(v):
		if apariencia and apariencia.changed.is_connected(reconstruir):
			apariencia.changed.disconnect(reconstruir)
		apariencia = v
		if apariencia:
			apariencia.changed.connect(reconstruir)
		if is_node_ready():
			reconstruir()

## Usa hero_hombre.glb / hero_mujer.glb (rig Mixamo + textura hand-painted) cuando existen.
@export var usar_modelos_detallados := true:
	set(v):
		usar_modelos_detallados = v
		if is_node_ready():
			reconstruir()

## Aplica el shader de personalización por zonas sobre la textura hand-painted.
@export var recolorear_detallados := true:
	set(v):
		recolorear_detallados = v
		if is_node_ready():
			reconstruir()

## Activa el parpadeo automático natural en tiempo de juego.
@export var parpadeo_automatico := true

var esqueleto: Skeleton3D
var animaciones: AnimationPlayer
var _cuerpo: Node3D
var _materiales: Dictionary = {}  # zona -> StandardMaterial3D
var _materiales_shader: Array[ShaderMaterial] = []
var _es_detallado := false
var _accion := &""
var _ruta_mano := ""
var _enganches_mano: Array[Node] = []

# Estado de parpadeo y expresiones
var _rng := RandomNumberGenerator.new()
var _tiempo_hasta_parpadeo := 2.6
var _fase_parpadeo := -1.0
var _doble_parpadeo := false
var _cansado_persistente := false
var _expresion_actual := &"normal"
var _tiempo_expresion := 0.0
var _valor_parpadeo := 0.0
var _valor_rubor := 0.0
var _valor_cansancio := 0.0
var _tween_rebote: Tween


func _ready() -> void:
	_rng.randomize()
	_tiempo_hasta_parpadeo = _rng.randf_range(2.2, 4.6)
	reconstruir()


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or _materiales_shader.is_empty():
		return
	_actualizar_parpadeo_y_expresion(delta)


func reconstruir() -> void:
	if _cuerpo:
		_cuerpo.free()
		_cuerpo = null
	esqueleto = null
	animaciones = null
	_materiales_shader.clear()
	_es_detallado = false
	if apariencia == null:
		return

	var ruta_modelo := RUTA + "base/cuerpo_%s.glb" % apariencia.cuerpo
	var ruta_mascara := ""
	if usar_modelos_detallados and HEROES_DETALLADOS.has(apariencia.cuerpo):
		var info: Dictionary = HEROES_DETALLADOS[apariencia.cuerpo]
		var candidata := RUTA + String(info["modelo"])
		if ResourceLoader.exists(candidata):
			ruta_modelo = candidata
			ruta_mascara = RUTA + String(info["mascara"])
			_es_detallado = true

	var escena := load(ruta_modelo) as PackedScene
	if escena == null:
		push_error("Falta el cuerpo base: %s" % ruta_modelo)
		return

	_cuerpo = escena.instantiate()
	_cuerpo.name = "Cuerpo"
	add_child(_cuerpo)
	esqueleto = _buscar(_cuerpo, "Skeleton3D") as Skeleton3D
	animaciones = _buscar(_cuerpo, "AnimationPlayer") as AnimationPlayer
	if animaciones:
		animaciones.animation_finished.connect(_on_animacion_terminada)
		for nombre in BUCLES:
			if animaciones.has_animation(nombre):
				animaciones.get_animation(nombre).loop_mode = Animation.LOOP_LINEAR

	_crear_materiales()
	if _es_detallado:
		_aplicar_shader_detallado(_cuerpo, ruta_mascara)
	else:
		if apariencia.peinado != &"":
			_colgar("pelo/%s.glb" % apariencia.peinado)
		if apariencia.ropa != &"":
			_colgar("ropa/%s_%s.glb" % [apariencia.ropa, apariencia.cuerpo])
		for acc in apariencia.accesorios:
			_colgar("accesorios/%s.glb" % acc)
		_pintar(_cuerpo)

	_enganches_mano.clear()
	if _ruta_mano != "":
		sostener(_ruta_mano)
	reproducir(&"idle")


## Pone un objeto en la mano (ruta a un .glb de assets/objetos/, "" para dejarla vacía).
func sostener(ruta: String) -> void:
	_ruta_mano = ruta
	for e in _enganches_mano:
		if is_instance_valid(e):
			e.queue_free()
	_enganches_mano.clear()
	if ruta == "" or esqueleto == null:
		return
	_enganches_mano = _colgar(ruta, _es_detallado)
	for e in _enganches_mano:
		_pintar(e)


# --- Expresiones, parpadeo y vida -------------------------------------------

## Activa una expresión temporal: &"feliz", &"esfuerzo", &"agotado" o &"normal".
func expresar(estado: StringName, duracion := 1.2) -> void:
	_expresion_actual = estado
	_tiempo_expresion = duracion if estado != &"normal" else 0.0
	match estado:
		&"feliz":
			impulsar_rebote(1.09)
		&"esfuerzo":
			impulsar_rebote(0.93)
		&"agotado":
			impulsar_rebote(0.89)


## Activa o desactiva el estado persistente de cansancio (párpados entrecerrados y tono suave).
func establecer_cansado(activo: bool) -> void:
	_cansado_persistente = activo


## Pequeño rebote elástico (squash & stretch) que mantiene el volumen del cuerpo.
func impulsar_rebote(escala_y := 1.08) -> void:
	if _cuerpo == null or Engine.is_editor_hint():
		return
	if _tween_rebote and _tween_rebote.is_running():
		_tween_rebote.kill()
	var xz := 1.0 / sqrt(maxf(escala_y, 0.5))
	_tween_rebote = create_tween()
	_tween_rebote.tween_property(_cuerpo, "scale", Vector3(xz, escala_y, xz), 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween_rebote.tween_property(_cuerpo, "scale", Vector3.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Devuelve la posición mundial aproximada de la cabeza (para sudor/destellos).
func posicion_cabeza_global() -> Vector3:
	if esqueleto:
		var idx := _buscar_hueso("head")
		if idx >= 0:
			return esqueleto.to_global(esqueleto.get_bone_global_pose(idx).origin) + Vector3(0.0, 0.16, 0.0)
	return global_position + Vector3(0.0, 1.22, 0.0)


func _actualizar_parpadeo_y_expresion(delta: float) -> void:
	# 1. Expresión temporal
	if _tiempo_expresion > 0.0:
		_tiempo_expresion -= delta
		if _tiempo_expresion <= 0.0:
			_expresion_actual = &"normal"

	# 2. Ciclo natural de parpadeo automático
	var parpadeo_ciclo := 0.0
	if parpadeo_automatico:
		if _fase_parpadeo >= 0.0:
			_fase_parpadeo += delta
			var dur_cerrar := 0.06
			var dur_abrir := 0.09
			if _fase_parpadeo < dur_cerrar:
				parpadeo_ciclo = _fase_parpadeo / dur_cerrar
			elif _fase_parpadeo < dur_cerrar + dur_abrir:
				parpadeo_ciclo = 1.0 - (_fase_parpadeo - dur_cerrar) / dur_abrir
			else:
				_fase_parpadeo = -1.0
				if _doble_parpadeo:
					_doble_parpadeo = false
					_tiempo_hasta_parpadeo = 0.12
				else:
					_tiempo_hasta_parpadeo = _rng.randf_range(2.4, 5.2)
		else:
			_tiempo_hasta_parpadeo -= delta
			if _tiempo_hasta_parpadeo <= 0.0:
				_fase_parpadeo = 0.0
				_doble_parpadeo = _rng.randf() < 0.22

	# 3. Objetivos según expresión y cansancio
	var obj_parpadeo := 0.36 if _cansado_persistente else 0.0
	var obj_rubor := 0.0
	var obj_cansancio := 0.65 if _cansado_persistente else 0.0

	match _expresion_actual:
		&"feliz":
			obj_rubor = 0.90
			# Pequeño guiño alegre al inicio de la cosecha
			if _tiempo_expresion > 0.85:
				obj_parpadeo = 0.85
		&"esfuerzo":
			obj_parpadeo = maxf(obj_parpadeo, 0.55)
		&"agotado":
			obj_parpadeo = maxf(obj_parpadeo, 0.72)
			obj_cansancio = 1.0

	var target_parp := maxf(obj_parpadeo, parpadeo_ciclo)
	var vel_parp := 28.0 if parpadeo_ciclo > obj_parpadeo else 10.0
	_valor_parpadeo = lerpf(_valor_parpadeo, target_parp, clampf(vel_parp * delta, 0.0, 1.0))
	_valor_rubor = lerpf(_valor_rubor, obj_rubor, clampf(7.0 * delta, 0.0, 1.0))
	_valor_cansancio = lerpf(_valor_cansancio, obj_cansancio, clampf(5.0 * delta, 0.0, 1.0))

	for sm in _materiales_shader:
		sm.set_shader_parameter("parpadeo", _valor_parpadeo)
		sm.set_shader_parameter("rubor_extra", _valor_rubor)
		sm.set_shader_parameter("cansancio", _valor_cansancio)


# --- Animación --------------------------------------------------------------

## Bucles (idle, walk, run): cambia con un fundido suave.
func reproducir(nombre: StringName, velocidad := 1.0) -> void:
	if animaciones == null or not animaciones.has_animation(nombre) or _accion != &"":
		return
	if animaciones.current_animation != nombre:
		animaciones.play(nombre, 0.15, velocidad)
	else:
		animaciones.speed_scale = velocidad


## Acciones de una vez (swing, water, plant, slash, hurt, wave). Devuelve su duración.
func hacer(nombre: StringName) -> float:
	if animaciones == null or not animaciones.has_animation(nombre):
		return 0.0
	_accion = nombre
	animaciones.speed_scale = 1.0
	animaciones.play(nombre, 0.08)
	return animaciones.get_animation(nombre).length


func ocupado() -> bool:
	return _accion != &""


func _on_animacion_terminada(nombre: StringName) -> void:
	if nombre == _accion:
		_accion = &""
		accion_terminada.emit(nombre)
		reproducir(&"idle")


# --- Montaje ----------------------------------------------------------------

## Cuelga cada malla de la pieza del hueso que lleva su nombre. Devuelve los enganches creados.
## `ruta` es relativa a assets/personajes/ o una ruta res:// completa.
func _colgar(ruta: String, centrar_en_mano := false) -> Array[Node]:
	var creados: Array[Node] = []
	var escena := load(ruta if ruta.begins_with("res://") else RUTA + ruta) as PackedScene
	if escena == null or esqueleto == null:
		push_warning("Pieza no encontrada: %s" % ruta)
		return creados
	var pieza := escena.instantiate()
	var xf_esqueleto := _transform_relativa(esqueleto, _cuerpo)
	for malla in _mallas(pieza):
		var hueso := _buscar_hueso(_nombre_hueso(malla.name))
		if hueso < 0:
			push_warning("%s: no hay hueso '%s'" % [ruta, malla.name])
			continue
		var enganche := BoneAttachment3D.new()
		enganche.bone_idx = hueso
		esqueleto.add_child(enganche)
		creados.append(enganche)
		var xf_malla := _transform_relativa(malla, pieza)
		var reposo := xf_esqueleto * esqueleto.get_bone_global_rest(hueso)
		malla.owner = null
		malla.get_parent().remove_child(malla)
		enganche.add_child(malla)
		if centrar_en_mano and malla.mesh:
			# Centra herramientas heredadas del rig simple dentro de la mano Mixamo.
			# El esqueleto Mixamo viene escalado (×87.5 en hero_*): sin compensarlo, el objeto
			# hereda esa escala y se ve gigante (unos 50 m). Se divide por la escala del esqueleto.
			var aabb := malla.mesh.get_aabb()
			var escala := _transform_relativa(esqueleto, self).basis.get_scale()
			var base := Basis.IDENTITY.scaled(Vector3.ONE / escala.max(Vector3.ONE * 0.0001))
			malla.transform = Transform3D(base, base * -aabb.get_center())
		else:
			malla.transform = reposo.affine_inverse() * xf_malla
	pieza.free()
	return creados


func _aplicar_shader_detallado(raiz: Node, ruta_mascara: String) -> void:
	_materiales_shader.clear()
	var mascara_tex: Texture2D = load(ruta_mascara) if (ruta_mascara != "" and ResourceLoader.exists(ruta_mascara)) else null
	for malla in _mallas(raiz):
		if malla.mesh == null:
			continue
		for i in malla.mesh.get_surface_count():
			var orig := malla.mesh.surface_get_material(i) as StandardMaterial3D
			if orig == null or orig.albedo_texture == null:
				continue
			var sm := ShaderMaterial.new()
			sm.shader = SHADER_RECOLOR
			sm.set_shader_parameter("albedo_tex", orig.albedo_texture)
			if orig.normal_texture:
				sm.set_shader_parameter("normal_tex", orig.normal_texture)
				sm.set_shader_parameter("use_normal_map", true)
			if orig.roughness_texture:
				sm.set_shader_parameter("orm_tex", orig.roughness_texture)
				sm.set_shader_parameter("use_orm_map", true)
			else:
				sm.set_shader_parameter("default_roughness", orig.roughness)
				sm.set_shader_parameter("default_metallic", orig.metallic)
			if mascara_tex:
				sm.set_shader_parameter("mask_tex", mascara_tex)
			sm.set_shader_parameter("recolor_enabled", recolorear_detallados and mascara_tex != null)
			sm.set_shader_parameter("color_piel", apariencia.piel)
			sm.set_shader_parameter("color_pelo", apariencia.pelo)
			sm.set_shader_parameter("color_ojos", apariencia.ojos)
			sm.set_shader_parameter("color_ropa1", apariencia.ropa1)
			sm.set_shader_parameter("color_ropa2", apariencia.ropa2)
			sm.set_shader_parameter("color_calzado", apariencia.calzado)
			malla.set_surface_override_material(i, sm)
			_materiales_shader.append(sm)


func _crear_materiales() -> void:
	_materiales.clear()
	for zona in ZONAS:
		var m := StandardMaterial3D.new()
		m.resource_name = zona
		m.vertex_color_use_as_albedo = true  # el vértice trae el sombreado; se multiplica por el color
		m.albedo_color = apariencia.color_de_zona(zona)
		m.roughness = 0.85
		_materiales[zona] = m
	var paleta := StandardMaterial3D.new()
	paleta.resource_name = PALETA
	paleta.vertex_color_use_as_albedo = true
	paleta.roughness = 0.85
	_materiales[PALETA] = paleta


## Cambia los materiales de zona importados por los del color elegido.
func _pintar(raiz: Node) -> void:
	for malla in _mallas(raiz):
		if malla.mesh == null:
			continue
		for i in malla.mesh.get_surface_count():
			var mat := malla.mesh.surface_get_material(i)
			if mat and _materiales.has(StringName(mat.resource_name)):
				malla.set_surface_override_material(i, _materiales[StringName(mat.resource_name)])


# --- Utilidades -------------------------------------------------------------

## Godot no admite "." en nombres de nodo y lo cambia por "_" ("hand.R" llega como "hand_R").
func _buscar_hueso(nombre: String) -> int:
	var i := esqueleto.find_bone(nombre)
	var corte := nombre.rfind("_")
	if i < 0 and corte > 0:
		i = esqueleto.find_bone(nombre.left(corte) + "." + nombre.substr(corte + 1))
	if i < 0 and ALIAS_HUESOS.has(nombre):
		i = esqueleto.find_bone(String(ALIAS_HUESOS[nombre]))
	return i


static func _nombre_hueso(nombre_nodo: String) -> String:
	# Godot puede añadir sufijos al nombre del nodo al importar ("head2", "head_001").
	var n := nombre_nodo
	while n.length() > 0 and (n[-1].is_valid_int() or n[-1] == "_"):
		n = n.left(-1)
	return n


static func _transform_relativa(nodo: Node3D, raiz: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var n: Node = nodo
	while n and n != raiz:
		if n is Node3D:
			t = (n as Node3D).transform * t
		n = n.get_parent()
	return t


static func _mallas(raiz: Node) -> Array[MeshInstance3D]:
	var res: Array[MeshInstance3D] = []
	if raiz is MeshInstance3D:
		res.append(raiz)
	for hijo in raiz.get_children():
		res.append_array(_mallas(hijo))
	return res


static func _buscar(raiz: Node, clase: String) -> Node:
	if raiz.is_class(clase):
		return raiz
	for hijo in raiz.get_children():
		var r := _buscar(hijo, clase)
		if r:
			return r
	return null

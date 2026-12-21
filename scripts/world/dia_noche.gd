extends Node
## Ilumina la escena según la hora: amanecer cálido, mediodía blanco, atardecer naranja y noche azul.

@export var sol: DirectionalLight3D
@export var entorno: WorldEnvironment

## [hora, elevación del sol, giro, color del sol, energía, color ambiente, energía ambiente, cielo arriba, horizonte]
const CLAVES := [
	[6.0, 10.0, -70.0, Color("ffb37a"), 0.55, Color(0.62, 0.55, 0.6), 0.45, Color("7ea6d8"), Color("f2c49b")],
	[9.0, 38.0, -40.0, Color("fff1dc"), 1.0, Color(0.62, 0.68, 0.8), 0.55, Color("6b9de0"), Color("c9dcea")],
	[12.0, 58.0, -10.0, Color("ffffff"), 1.12, Color(0.62, 0.7, 0.82), 0.55, Color("6b9de0"), Color("c9dcea")],
	[16.0, 38.0, 30.0, Color("fff0d8"), 1.0, Color(0.64, 0.68, 0.78), 0.55, Color("6f9fd8"), Color("d8dce0")],
	[18.0, 14.0, 55.0, Color("ffa060"), 0.75, Color(0.66, 0.52, 0.52), 0.45, Color("6f88c0"), Color("f0a070")],
	[19.5, 6.0, 65.0, Color("d77a6a"), 0.3, Color(0.38, 0.38, 0.58), 0.38, Color("2c3a6e"), Color("8a6a8a")],
	# Noche: la "luna" ilumina desde arriba con luz azulada.
	[21.0, 50.0, 20.0, Color("8fa8ff"), 0.22, Color(0.28, 0.33, 0.55), 0.32, Color("101a3a"), Color("2a3560")],
	[26.0, 50.0, 20.0, Color("8fa8ff"), 0.22, Color(0.28, 0.33, 0.55), 0.32, Color("101a3a"), Color("2a3560")],
]


func _process(_delta: float) -> void:
	aplicar(TimeManager.horas_continuas())


func aplicar(hora: float) -> void:
	hora = clampf(hora, CLAVES[0][0], CLAVES[-1][0])
	var i := 0
	while i < CLAVES.size() - 2 and hora > CLAVES[i + 1][0]:
		i += 1
	var a: Array = CLAVES[i]
	var b: Array = CLAVES[i + 1]
	var t := smoothstep(0.0, 1.0, inverse_lerp(a[0], b[0], hora))
	if sol:
		sol.rotation_degrees = Vector3(-lerpf(a[1], b[1], t), lerpf(a[2], b[2], t), 0.0)
		sol.light_color = (a[3] as Color).lerp(b[3], t)
		sol.light_energy = lerpf(a[4], b[4], t)
	if entorno and entorno.environment:
		var env := entorno.environment
		env.ambient_light_color = (a[5] as Color).lerp(b[5], t)
		env.ambient_light_energy = lerpf(a[6], b[6], t)
		var cielo := env.sky.sky_material as ProceduralSkyMaterial if env.sky else null
		if cielo:
			cielo.sky_top_color = (a[7] as Color).lerp(b[7], t)
			cielo.sky_horizon_color = (a[8] as Color).lerp(b[8], t)
			cielo.ground_horizon_color = cielo.sky_horizon_color

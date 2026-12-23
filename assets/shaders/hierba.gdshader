shader_type spatial;
// Matas de hierba (MultiMesh). Degradado de la raíz a la punta y un vaivén suave con el viento.
// La altura de la hoja va en UV.y (0 = raíz, 1 = punta) y el tono de cada mata en INSTANCE_CUSTOM.r.
render_mode cull_disabled, diffuse_lambert;

uniform vec3 raiz : source_color = vec3(0.24, 0.42, 0.17);
uniform vec3 punta : source_color = vec3(0.55, 0.74, 0.32);
uniform vec3 punta_seca : source_color = vec3(0.7, 0.72, 0.36);
uniform float viento = 0.08;
uniform float velocidad = 1.6;

varying float tono;

void vertex() {
	tono = INSTANCE_CUSTOM.r;
	vec3 mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float fase = mundo.x * 0.35 + mundo.z * 0.25;
	float s = sin(TIME * velocidad + fase) + 0.4 * sin(TIME * velocidad * 2.3 + fase * 1.7);
	float peso = UV.y * UV.y;
	VERTEX.x += s * viento * peso;
	VERTEX.z += s * viento * 0.5 * peso;
	// Normal hacia arriba: así la hierba se ilumina como el suelo y no tiene caras oscuras.
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	// Godot invierte la normal en las caras de atrás; se deshace para que no salgan negras.
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	vec3 alto = mix(punta, punta_seca, tono * 0.6);
	ALBEDO = mix(raiz, alto, UV.y);
	ROUGHNESS = 0.9;
	SPECULAR = 0.1;
}

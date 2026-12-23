shader_type spatial;
// Suelo de la granja: hierba con manchas de varios verdes y caminos de tierra.
// Todo es procedural (sin texturas). Los caminos llegan como segmentos (x1, z1, x2, z2)
// en coordenadas locales del suelo, desde scripts/world/decorado.gd, cada uno con su ancho.

uniform vec3 hierba_oscura : source_color = vec3(0.29, 0.47, 0.2);
uniform vec3 hierba : source_color = vec3(0.37, 0.57, 0.24);
uniform vec3 hierba_clara : source_color = vec3(0.47, 0.65, 0.29);
uniform vec3 tierra : source_color = vec3(0.62, 0.49, 0.33);
uniform vec3 tierra_oscura : source_color = vec3(0.5, 0.38, 0.25);
uniform vec4 caminos[16];
uniform int num_caminos = 0;
uniform float anchos[16]; // mitad del ancho de cada camino
// Zona de cultivo (x1, z1, x2, z2): hierba rala con tierra a la vista. Vacía = no hay.
uniform vec4 parcela = vec4(0.0);

varying vec2 pos;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float ruido(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * ruido(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

float dist_segmento(vec2 p, vec2 a, vec2 b) {
	vec2 ab = b - a;
	float t = clamp(dot(p - a, ab) / max(dot(ab, ab), 1e-4), 0.0, 1.0);
	return length(p - a - ab * t);
}

void vertex() {
	pos = VERTEX.xz;
}

void fragment() {
	float n = fbm(pos * 0.12);
	float detalle = ruido(pos * 1.7);
	vec3 c = mix(hierba_oscura, hierba, smoothstep(0.32, 0.55, n));
	c = mix(c, hierba_clara, smoothstep(0.55, 0.78, n) * 0.85);
	c *= 0.94 + 0.12 * detalle;

	if (parcela.z > parcela.x) {
		vec2 q = abs(pos - (parcela.xy + parcela.zw) * 0.5) - (parcela.zw - parcela.xy) * 0.5;
		float fuera = max(q.x, q.y) + (ruido(pos * 2.6) - 0.5) * 0.35;
		float rala = 1.0 - smoothstep(-0.05, 0.2, fuera);
		vec3 suelta = mix(tierra_oscura, hierba, 0.35 + 0.3 * smoothstep(0.35, 0.65, ruido(pos * 2.1 + 7.0)));
		c = mix(c, suelta, rala * 0.85);
	}

	float d = 1e4;
	for (int i = 0; i < num_caminos; i++) {
		d = min(d, dist_segmento(pos, caminos[i].xy, caminos[i].zw) - anchos[i]);
	}
	float borde = (ruido(pos * 2.2) - 0.5) * 0.3;
	float camino = 1.0 - smoothstep(borde - 0.1, borde + 0.05, d);
	vec3 c_camino = mix(tierra_oscura, tierra, ruido(pos * 3.5) * 0.6 + 0.4);
	// Borde del camino un poco más oscuro, como hierba pisada.
	float pisado = (1.0 - smoothstep(borde, borde + 0.35, d)) * (1.0 - camino);
	c = mix(c, c * 0.82, pisado);
	c = mix(c, c_camino, camino);

	ALBEDO = c;
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
}

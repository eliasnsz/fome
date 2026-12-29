shader_type spatial;
render_mode cull_disabled;
// Pano rasgado: balanca mais perto do chao. "medo" acende o contorno quando o espectro esta vulneravel.
uniform sampler2D cor : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D nor : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float medo = 0.0;
uniform float some = 0.0;
varying vec3 loc;
void vertex() {
	loc = VERTEX;
	float k = pow(clamp(1.0 - VERTEX.y / 1.4, 0.0, 1.0), 1.5) * step(0.0, VERTEX.y);
	VERTEX.x += sin(TIME * 2.1 + VERTEX.y * 4.0 + VERTEX.z * 5.0) * 0.07 * k;
	VERTEX.z += cos(TIME * 1.7 + VERTEX.y * 5.0 + VERTEX.x * 6.0) * 0.08 * k;
}
void fragment() {
	vec4 t = texture(cor, UV);
	if (some > fract(sin(dot(floor(loc * 45.0), vec3(12.99, 78.23, 37.7))) * 43758.5)) discard;
	ALBEDO = t.rgb * 0.17;
	NORMAL_MAP = texture(nor, UV).rgb;
	ROUGHNESS = 0.95;
	float borda = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	EMISSION = vec3(0.10, 0.35, 1.0) * medo * (borda * 1.6 + 0.05) + vec3(1.0, 0.3, 0.05) * smoothstep(0.0, 0.2, some) * borda * 3.0;
}

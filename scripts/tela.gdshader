shader_type canvas_item;
// Vinheta + grao de filme. "perigo" fecha a visao e "pulso" acompanha as batidas do coracao.
uniform float perigo = 0.0;
uniform float pulso = 0.0;
uniform float medo = 0.0;
uniform float preto = 0.0;
void fragment() {
	vec2 p = (UV - 0.5) * vec2(1.05, 1.0);
	float v = smoothstep(0.42 - 0.16 * perigo, 0.86 - 0.10 * perigo, length(p));
	float g = fract(sin(dot(floor(FRAGCOORD.xy / 1.5) + fract(TIME) * 91.0, vec2(12.9898, 78.233))) * 43758.5453);
	vec3 c = mix(vec3(0.0), vec3(0.30, 0.0, 0.0), perigo * (0.35 + 0.65 * pulso));
	c = mix(c, vec3(0.03, 0.12, 0.45), medo * 0.8);
	float a = clamp(v * (0.72 + 0.2 * pulso * perigo + 0.15 * medo), 0.0, 1.0);
	COLOR = vec4(mix(mix(c, vec3(g), 0.035 * (1.0 - a)), vec3(0.0), preto), max(max(a, 0.035), preto));
}

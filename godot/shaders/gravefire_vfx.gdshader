shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;

// Hand-drawn 4x4 flipbook shader for Rook's black-gold Gravefire.
// Produces an ink-black core ringed by flickering ochre-gold ember edges.

uniform sampler2D flipbook_texture : source_color, filter_linear;
uniform bool has_flipbook_texture = false;
uniform vec4 core_black_color : source_color = vec4(0.04, 0.03, 0.06, 1.0);
uniform vec4 ember_gold_color : source_color = vec4(0.96, 0.72, 0.22, 1.0);
uniform float frame_speed : hint_range(1.0, 30.0) = 14.0;
uniform float intensity : hint_range(0.5, 4.0) = 1.8;

void fragment() {
	vec2 uv = UV;
	float mask = 0.0;

	if (has_flipbook_texture) {
		float idx = floor(mod(TIME * frame_speed, 16.0));
		float col = mod(idx, 4.0);
		float row = floor(idx / 4.0);
		vec2 cell_uv = (uv + vec2(col, row)) * 0.25;
		vec4 tex = texture(flipbook_texture, cell_uv);
		mask = tex.a;
		vec3 flame = mix(ember_gold_color.rgb * intensity, core_black_color.rgb, smoothstep(0.42, 0.78, tex.r));
		ALBEDO = flame;
		ALPHA = mask * COLOR.a;
	} else {
		// Clean procedural fallback before hand-drawn flipbook is dropped in
		vec2 centered = uv * 2.0 - 1.0;
		float flicker = sin(TIME * 18.0 + centered.y * 5.0) * 0.08;
		float dist = length(vec2(centered.x * 1.25 + flicker, (centered.y + 0.15) * 0.85));
		float outer = 1.0 - smoothstep(0.35, 0.78, dist);
		float inner = 1.0 - smoothstep(0.12, 0.42, dist);
		ALBEDO = mix(ember_gold_color.rgb * intensity, core_black_color.rgb, inner);
		ALPHA = outer * COLOR.a;
	}
}

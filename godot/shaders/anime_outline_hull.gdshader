shader_type spatial;
render_mode cull_front, unshaded, depth_draw_opaque;

// Inverted-hull anime outline scaled smoothly with camera distance for mobile screens.

uniform vec4 outline_color : source_color = vec4(0.07, 0.06, 0.09, 1.0);
uniform float outline_width : hint_range(0.0, 0.03) = 0.0045;
uniform float max_distance_fade : hint_range(5.0, 80.0) = 32.0;

void vertex() {
	vec4 world_pos = MODEL_MATRIX * vec4(VERTEX, 1.0);
	float cam_dist = length(CAMERA_POSITION_WORLD - world_pos.xyz);
	float dist_scale = clamp(cam_dist * 0.18, 0.65, 2.2);
	float fade = 1.0 - smoothstep(max_distance_fade * 0.6, max_distance_fade, cam_dist);
	VERTEX += normalize(NORMAL) * outline_width * dist_scale * fade;
}

void fragment() {
	ALBEDO = outline_color.rgb;
}

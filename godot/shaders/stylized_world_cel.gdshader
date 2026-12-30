shader_type spatial;
render_mode diffuse_toon, specular_toon, cull_back;

// Stylized world material shader that keeps Gallowmere architecture and ground
// locked to the exact same cel ramp, shadow hue, and rain wetness as Rook.

uniform vec4 base_tint : source_color = vec4(0.42, 0.40, 0.37, 1.0);
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap;
uniform bool has_albedo_texture = false;
uniform vec2 uv_scale = vec2(1.0, 1.0);

uniform vec4 shadow_tint : source_color = vec4(0.28, 0.28, 0.38, 1.0);
uniform float cel_threshold : hint_range(-0.5, 0.8) = 0.12;
uniform float cel_softness : hint_range(0.01, 0.35) = 0.08;
uniform float rain_wetness : hint_range(0.0, 1.0) = 0.0;
uniform float puddle_contrast : hint_range(0.0, 1.0) = 0.35;

void fragment() {
	vec2 scaled_uv = UV * uv_scale;
	vec4 tex = has_albedo_texture ? texture(albedo_texture, scaled_uv) : vec4(1.0);
	vec3 col = base_tint.rgb * tex.rgb;
	// Darken porous stone/wood slightly when wet in Gallowmere rain
	col *= mix(1.0, 0.72, rain_wetness * puddle_contrast);
	ALBEDO = col;
	ROUGHNESS = mix(0.86, 0.22, rain_wetness);
	SPECULAR = mix(0.12, 0.65, rain_wetness);
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float band = smoothstep(cel_threshold - cel_softness, cel_threshold + cel_softness, ndl);
	vec3 cel_col = mix(shadow_tint.rgb, vec3(1.0), band);
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * ATTENUATION * cel_col;
}

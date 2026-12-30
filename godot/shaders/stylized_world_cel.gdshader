shader_type spatial;
render_mode diffuse_toon, specular_toon, cull_back;

// Stylized Genshin-inspired world cel shader with crisp painted texture color preservation.

uniform vec4 base_tint : source_color = vec4(0.95, 0.95, 0.95, 1.0);
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform bool has_albedo_texture = false;
uniform vec2 uv_scale = vec2(1.0, 1.0);

uniform vec4 shadow_tint : source_color = vec4(0.42, 0.44, 0.58, 1.0);
uniform float cel_threshold : hint_range(-0.5, 0.8) = 0.08;
uniform float cel_softness : hint_range(0.01, 0.35) = 0.045;
uniform float rain_wetness : hint_range(0.0, 1.0) = 0.0;
uniform float puddle_contrast : hint_range(0.0, 1.0) = 0.25;

void fragment() {
	vec2 scaled_uv = UV * uv_scale;
	vec4 tex = has_albedo_texture ? texture(albedo_texture, scaled_uv) : vec4(1.0);
	vec3 col = base_tint.rgb * tex.rgb;
	col *= mix(1.0, 0.82, rain_wetness * puddle_contrast);
	ALBEDO = col;
	ROUGHNESS = mix(0.78, 0.24, rain_wetness);
	SPECULAR = mix(0.16, 0.58, rain_wetness);
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float band = smoothstep(cel_threshold - cel_softness, cel_threshold + cel_softness, ndl);
	vec3 cel_col = mix(shadow_tint.rgb, vec3(1.0), band);
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * ATTENUATION * cel_col;
}

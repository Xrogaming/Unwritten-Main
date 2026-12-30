shader_type spatial;
render_mode diffuse_toon, specular_toon, cull_back;

// Two- or three-tone anime cel shader with UV Face Shadow Map support for Godot 4 Mobile.
// Share shadow_tint & sun lighting across characters and stylized world shaders.

uniform vec4 albedo_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap;
uniform bool has_albedo_texture = false;

uniform vec4 shadow_tint : source_color = vec4(0.36, 0.34, 0.46, 1.0);
uniform vec4 midtone_tint : source_color = vec4(0.76, 0.74, 0.80, 1.0);
uniform float shadow_threshold : hint_range(-1.0, 1.0) = 0.05;
uniform float midtone_threshold : hint_range(-1.0, 1.0) = 0.42;
uniform float band_softness : hint_range(0.001, 0.25) = 0.035;

group_uniforms FaceShadowMap;
uniform bool use_face_shadow_map = false;
uniform sampler2D face_shadow_map : hint_default_white, filter_linear_mipmap;
uniform vec3 head_forward = vec3(0.0, 0.0, 1.0);
uniform vec3 head_right = vec3(1.0, 0.0, 0.0);

group_uniforms RimAndWetness;
uniform vec4 rim_color : source_color = vec4(0.95, 0.80, 0.45, 1.0);
uniform float rim_power : hint_range(1.0, 10.0) = 4.2;
uniform float rim_strength : hint_range(0.0, 1.5) = 0.42;
uniform float rain_wetness : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 base = albedo_color;
	if (has_albedo_texture) {
		base *= texture(albedo_texture, UV);
	}
	ALBEDO = base.rgb;
	ROUGHNESS = mix(0.68, 0.24, rain_wetness);
	SPECULAR = mix(0.18, 0.55, rain_wetness);
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float cel_factor = 0.0;

	if (use_face_shadow_map) {
		// Flatten light vector onto the horizontal head plane for clean anime face shadows
		vec3 flat_light = normalize(vec3(LIGHT.x, 0.0, LIGHT.z) + vec3(0.0001));
		vec3 fwd = normalize(vec3(head_forward.x, 0.0, head_forward.z) + vec3(0.0001));
		vec3 rgt = normalize(vec3(head_right.x, 0.0, head_right.z) + vec3(0.0001));

		float f_dot_l = dot(fwd, flat_light);
		float r_dot_l = dot(rgt, flat_light);

		vec2 sdf_uv = r_dot_l > 0.0 ? vec2(1.0 - UV.x, UV.y) : UV;
		float shadow_mask = texture(face_shadow_map, sdf_uv).r;
		float angle_threshold = 0.5 - 0.5 * f_dot_l;
		cel_factor = smoothstep(angle_threshold - band_softness, angle_threshold + band_softness, shadow_mask);
	} else {
		float band_1 = smoothstep(shadow_threshold - band_softness, shadow_threshold + band_softness, ndl);
		float band_2 = smoothstep(midtone_threshold - band_softness, midtone_threshold + band_softness, ndl);
		cel_factor = mix(0.0, mix(0.55, 1.0, band_2), band_1);
	}

	vec3 shaded = mix(shadow_tint.rgb, mix(midtone_tint.rgb, vec3(1.0), cel_factor), step(0.15, cel_factor));
	shaded = mix(shadow_tint.rgb, vec3(1.0), cel_factor);
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * ATTENUATION * shaded;

	// Fresnel anime rim aligned to light direction
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
	float light_rim_mask = clamp(ndl * 0.5 + 0.5, 0.0, 1.0);
	SPECULAR_LIGHT += rim_color.rgb * fresnel * rim_strength * light_rim_mask * LIGHT_COLOR * ATTENUATION;
}

shader_type spatial;
render_mode diffuse_toon, specular_toon, cull_back;

// Crisp 3-band Genshin / ZZZ style anime cel shader with UV Face Shadow Map + emissive accents.

uniform vec4 albedo_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap;
uniform bool has_albedo_texture = false;

uniform vec4 shadow_tint : source_color = vec4(0.30, 0.30, 0.42, 1.0);
uniform vec4 midtone_tint : source_color = vec4(0.72, 0.72, 0.80, 1.0);
uniform float shadow_threshold : hint_range(-1.0, 1.0) = 0.06;
uniform float midtone_threshold : hint_range(-1.0, 1.0) = 0.48;
uniform float band_softness : hint_range(0.001, 0.25) = 0.04;

group_uniforms FaceShadowMap;
uniform bool use_face_shadow_map = false;
uniform sampler2D face_shadow_map : hint_default_white, filter_linear_mipmap;
uniform vec3 head_forward = vec3(0.0, 0.0, 1.0);
uniform vec3 head_right = vec3(1.0, 0.0, 0.0);

group_uniforms RimAndEmissive;
uniform vec4 rim_color : source_color = vec4(0.86, 0.78, 0.58, 1.0);
uniform float rim_power : hint_range(1.0, 10.0) = 4.2;
uniform float rim_strength : hint_range(0.0, 2.0) = 0.44;
uniform float rain_wetness : hint_range(0.0, 1.0) = 0.0;
uniform vec4 emissive_color : source_color = vec4(0.95, 0.70, 0.30, 1.0);
uniform float emissive_strength : hint_range(0.0, 4.0) = 0.0;

void fragment() {
	vec4 base = albedo_color;
	if (has_albedo_texture) {
		base *= texture(albedo_texture, UV);
	}
	ALBEDO = base.rgb;
	ROUGHNESS = mix(0.58, 0.22, rain_wetness);
	SPECULAR = mix(0.24, 0.62, rain_wetness);
	if (emissive_strength > 0.001) {
		EMISSION = base.rgb * emissive_color.rgb * emissive_strength;
	}
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	vec3 shaded = shadow_tint.rgb;

	if (use_face_shadow_map) {
		vec3 flat_light = normalize(vec3(LIGHT.x, 0.0, LIGHT.z) + vec3(0.0001));
		vec3 fwd = normalize(vec3(head_forward.x, 0.0, head_forward.z) + vec3(0.0001));
		vec3 rgt = normalize(vec3(head_right.x, 0.0, head_right.z) + vec3(0.0001));

		float f_dot_l = dot(fwd, flat_light);
		float r_dot_l = dot(rgt, flat_light);

		vec2 sdf_uv = r_dot_l > 0.0 ? vec2(1.0 - UV.x, UV.y) : UV;
		float shadow_mask = texture(face_shadow_map, sdf_uv).r;
		float angle_threshold = 0.5 - 0.5 * f_dot_l;
		float face_lit = smoothstep(angle_threshold - band_softness, angle_threshold + band_softness, shadow_mask);
		shaded = mix(shadow_tint.rgb, vec3(1.0), face_lit);
	} else {
		float band_1 = smoothstep(shadow_threshold - band_softness, shadow_threshold + band_softness, ndl);
		float band_2 = smoothstep(midtone_threshold - band_softness, midtone_threshold + band_softness, ndl);
		shaded = mix(shadow_tint.rgb, mix(midtone_tint.rgb, vec3(1.0), band_2), band_1);
	}

	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * ATTENUATION * shaded;

	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
	float rim_step = smoothstep(0.32, 0.48, fresnel);
	float light_rim_mask = clamp(ndl * 0.45 + 0.55, 0.0, 1.0);
	SPECULAR_LIGHT += rim_color.rgb * rim_step * rim_strength * light_rim_mask * LIGHT_COLOR * ATTENUATION;
}

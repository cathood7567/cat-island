shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

// -----------------------------------------------------------------------
// WATER SHADER — Godot 4.7 — color-only (no normal map textures)
// Gerstner-wave vertex displacement provides the actual surface normal.
// Shading comes from wave geometry + depth-based color + fresnel + foam.
// -----------------------------------------------------------------------

group_uniforms Waves;
uniform float wave_speed : hint_range(0.0, 5.0) = 1.0;
// 6 waves instead of 4, wavelengths chosen with irrational ratios (not
// simple multiples of each other) so crests don't periodically re-align
// into a visible repeating grid. Small per-wave phase offsets added too.
uniform vec4 wave_a = vec4(1.00, 0.00, 0.22, 5.30);
uniform vec4 wave_b = vec4(0.62, 0.79, 0.16, 3.17);
uniform vec4 wave_c = vec4(-0.34, 0.94, 0.13, 2.11);
uniform vec4 wave_d = vec4(-0.81, -0.39, 0.09, 1.37);
uniform vec4 wave_e = vec4(0.18, -0.98, 0.07, 0.83);
uniform vec4 wave_f = vec4(-0.71, 0.53, 0.05, 0.51);
uniform float wave_height_scale : hint_range(0.0, 3.0) = 1.0;
// Low-frequency domain warp applied to sample position before the waves
// are evaluated — this is what actually kills the "grid" look, since it
// bends the wave lattice itself rather than just adding more layers.
uniform float warp_strength : hint_range(0.0, 5.0) = 1.5;
uniform float warp_scale : hint_range(0.01, 1.0) = 0.08;

group_uniforms Surface;
uniform vec4 water_color_shallow : source_color = vec4(0.10, 0.55, 0.55, 1.0);
uniform vec4 water_color_deep : source_color = vec4(0.01, 0.05, 0.12, 1.0);
uniform float depth_fade_distance : hint_range(0.1, 20.0) = 4.0;
uniform float roughness : hint_range(0.0, 1.0) = 0.05;
uniform float metallic : hint_range(0.0, 1.0) = 0.0;

group_uniforms Fresnel_Reflection;
uniform float fresnel_power : hint_range(0.1, 8.0) = 4.0;
uniform float fresnel_min : hint_range(0.0, 1.0) = 0.02;
uniform sampler2D SCREEN_TEXTURE : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D DEPTH_TEXTURE : hint_depth_texture, filter_linear_mipmap;
uniform float refraction_strength : hint_range(0.0, 0.2) = 0.03;

group_uniforms Foam;
uniform vec4 foam_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float foam_depth_threshold : hint_range(0.0, 3.0) = 0.35;
uniform float foam_edge_softness : hint_range(0.01, 2.0) = 0.5;
uniform float crest_foam_threshold : hint_range(0.0, 2.0) = 0.55;
uniform float foam_noise_scale : hint_range(0.1, 20.0) = 6.0;
uniform float foam_scroll_speed : hint_range(0.0, 2.0) = 0.15;

varying float wave_height;
varying vec3 world_pos;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}
float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(a, b, u.x) + (c - a) * u.y * (1.0 - u.x) + (d - b) * u.x * u.y;
}

// Two octaves of noise offset the XZ sampling position fed into the
// Gerstner waves below. This bends the wave lattice itself so crests don't
// line up into a periodic grid — much more effective at killing repetition
// than just adding more wave layers with different frequencies alone.
vec2 domain_warp(vec2 pos, float t) {
	float wx = value_noise(pos * warp_scale + vec2(t * 0.05, 0.0)) * 2.0 - 1.0;
	float wz = value_noise(pos * warp_scale + vec2(0.0, t * 0.05) + 17.3) * 2.0 - 1.0;
	return pos + vec2(wx, wz) * warp_strength;
}

vec3 gerstner_wave(vec4 wave, vec3 pos, float t, float phase_offset, inout vec3 tangent, inout vec3 binormal) {
	float steepness = wave.z;
	float wavelength = max(wave.w, 0.01);
	float k = 2.0 * PI / wavelength;
	float c = sqrt(9.8 / k);
	vec2 d = normalize(wave.xy);
	float f = k * (dot(d, pos.xz) - c * t * wave_speed) + phase_offset;
	float a = steepness / k;

	tangent += vec3(
		-d.x * d.x * steepness * sin(f),
		d.x * steepness * cos(f),
		-d.x * d.y * steepness * sin(f)
	);
	binormal += vec3(
		-d.x * d.y * steepness * sin(f),
		d.y * steepness * cos(f),
		-d.y * d.y * steepness * sin(f)
	);

	return vec3(d.x * a * cos(f), a * sin(f), d.y * a * cos(f));
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME;
	vec3 warped_pos = vec3(0.0);
	warped_pos.xz = domain_warp(world_pos.xz, t);
	warped_pos.y = world_pos.y;

	vec3 tangent = vec3(1.0, 0.0, 0.0);
	vec3 binormal = vec3(0.0, 0.0, 1.0);
	vec3 offset = vec3(0.0);

	offset += gerstner_wave(wave_a, warped_pos, t, 0.0, tangent, binormal);
	offset += gerstner_wave(wave_b, warped_pos, t, 1.7, tangent, binormal);
	offset += gerstner_wave(wave_c, warped_pos, t, 3.4, tangent, binormal);
	offset += gerstner_wave(wave_d, warped_pos, t, 5.1, tangent, binormal);
	offset += gerstner_wave(wave_e, warped_pos, t, 2.6, tangent, binormal);
	offset += gerstner_wave(wave_f, warped_pos, t, 4.3, tangent, binormal);
	offset *= wave_height_scale;

	VERTEX += offset;
	wave_height = offset.y;

	NORMAL = normalize(cross(binormal, tangent));
	TANGENT = normalize(tangent);
	BINORMAL = normalize(binormal);
}

// Reconstructs linear view-space depth from the depth buffer, handling the
// NDC.z range difference between Compatibility (OpenGL: [-1,1]) and
// Forward+/Mobile (Vulkan: [0,1]). OUTPUT_IS_SRGB is true only when running
// under the Compatibility renderer.
// NOTE: INV_PROJECTION_MATRIX is not a built-in under Compatibility (GLES3),
// only Forward+/Mobile, so we compute it manually with inverse() instead —
// this works identically on all three renderers.
float linear_view_depth(vec2 screen_uv, float raw_depth, mat4 inv_projection) {
	vec3 ndc;
	if (OUTPUT_IS_SRGB) {
		ndc = vec3(screen_uv, raw_depth) * 2.0 - 1.0;
	} else {
		ndc = vec3(screen_uv * 2.0 - 1.0, raw_depth);
	}
	vec4 view_pos = inv_projection * vec4(ndc, 1.0);
	view_pos.xyz /= view_pos.w;
	return -view_pos.z;
}

void fragment() {
	mat4 inv_projection = inverse(PROJECTION_MATRIX);

	// --- Depth-based color (shoreline shallow -> deep gradient) ---
	float raw_depth = texture(DEPTH_TEXTURE, SCREEN_UV).r;

	// Sky detection: if there's no geometry behind the water (open horizon),
	// the depth buffer holds the far-plane clear value instead of real scene
	// depth. Without this check, scene_depth blows up toward infinity there,
	// depth_diff maxes out, fade clamps to 1.0, and the whole horizon gets
	// painted with water_color_deep — showing up as a black band on distant
	// waves. sky_mask is 1.0 when we're looking at open sky, 0.0 otherwise.
	float sky_depth_cutoff = OUTPUT_IS_SRGB ? 0.9999 : 0.99999;
	float sky_mask = step(sky_depth_cutoff, raw_depth);

	float scene_depth = linear_view_depth(SCREEN_UV, raw_depth, inv_projection);
	float water_depth = -VERTEX.z;
	float depth_diff = clamp(scene_depth - water_depth, 0.0, 100.0);

	float fade = clamp(depth_diff / depth_fade_distance, 0.0, 1.0);
	// Where we're looking at sky, don't fade to deep water color — hold at a
	// shallow-ish blend instead so the horizon doesn't go black.
	fade = mix(fade, 0.35, sky_mask);
	vec3 base_color = mix(water_color_shallow.rgb, water_color_deep.rgb, fade);

	// --- Refraction using the geometric (Gerstner) normal, no normal map ---
	vec2 refract_uv = SCREEN_UV + NORMAL.xz * refraction_strength;
	float refract_depth_raw = texture(DEPTH_TEXTURE, refract_uv).r;
	float refract_scene_depth = linear_view_depth(refract_uv, refract_depth_raw, inv_projection);
	vec2 safe_refract_uv = (refract_scene_depth < water_depth || sky_mask > 0.5) ? SCREEN_UV : refract_uv;
	vec3 refraction_color = textureLod(SCREEN_TEXTURE, safe_refract_uv, ROUGHNESS * 4.0).rgb;

	vec3 water_col = mix(refraction_color, base_color, clamp(fade * 0.85, 0.0, 0.9));

	// --- Fresnel ---
	float fresnel = fresnel_min + (1.0 - fresnel_min) * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), fresnel_power);

	// --- Foam, procedural noise instead of a texture ---
	float shore_foam = 1.0 - smoothstep(0.0, foam_depth_threshold, depth_diff);
	vec2 noise_uv = world_pos.xz * foam_noise_scale * 0.1 + vec2(TIME * foam_scroll_speed, TIME * foam_scroll_speed * 0.6);
	float foam_noise_val = value_noise(noise_uv) * 0.5 + value_noise(noise_uv * 2.3 - TIME * 0.1) * 0.5;
	shore_foam = smoothstep(0.0, foam_edge_softness, shore_foam - (1.0 - foam_noise_val) * 0.4);

	float crest_foam = smoothstep(crest_foam_threshold, crest_foam_threshold + 0.2, wave_height) * foam_noise_val;

	float foam_mask = clamp(shore_foam + crest_foam, 0.0, 1.0);

	vec3 final_color = mix(water_col, foam_color.rgb, foam_mask);
	final_color += fresnel * 0.15;

	ALBEDO = final_color;
	ROUGHNESS = mix(roughness, 0.9, foam_mask);
	METALLIC = mix(metallic, 0.0, foam_mask);
	SPECULAR = mix(0.5, 0.1, foam_mask);
	ALPHA = 1.0;
}
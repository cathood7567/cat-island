shader_type spatial;

render_mode diffuse_lambert, specular_disabled;

// 🎨 MAIN COLOR (this is what you want)
uniform vec4 color : source_color = vec4(1.0, 1.0, 1.0, 1.0);

// Optional texture
uniform sampler2D albedo_texture : source_color;
uniform bool use_texture = false;

// Toon settings
uniform float shade_steps = 3.0;
uniform float smoothness = 0.05;

// Shadow tint
uniform vec3 shadow_color : source_color = vec3(0.6, 0.7, 0.9);

void fragment() {
    vec3 base;

    if (use_texture) {
        base = texture(albedo_texture, UV).rgb * color.rgb;
    } else {
        base = color.rgb;
    }

    ALBEDO = base;
    ALPHA = color.a;
}

void light() {
    float NdotL = max(dot(NORMAL, LIGHT), 0.0);

    float scaled = NdotL * shade_steps;
    float base = floor(scaled) / shade_steps;
    float next = ceil(scaled) / shade_steps;

    float blend = smoothstep(0.0, smoothness, fract(scaled));
    float toon = mix(base, next, blend);

    vec3 lit = ALBEDO * LIGHT_COLOR;
    vec3 shaded = mix(shadow_color * ALBEDO, lit, toon);

    DIFFUSE_LIGHT += shaded;
}
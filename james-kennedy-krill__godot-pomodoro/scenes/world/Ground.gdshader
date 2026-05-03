shader_type spatial;
render_mode unshaded;

uniform vec4 color_low    : source_color = vec4(0.08, 0.12, 0.16, 1.0);
uniform vec4 color_high   : source_color = vec4(0.06, 0.09, 0.13, 1.0);
uniform float fresnel_strength = 0.06;

varying float v_world_y;

void vertex() {
    // Pass world-space Y down to fragment
    vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    v_world_y = world_pos.y;
}

void fragment() {
    // Height blend (for a flat plane this is constant, but safe for future terrain)
    float y = clamp((v_world_y + 1.0) * 0.5, 0.0, 1.0);
    vec3 base = mix(color_low.rgb, color_high.rgb, y);

    // Subtle fresnel to soften toward the horizon
    float facing = abs(dot(normalize(VIEW), NORMAL));
    float f = pow(1.0 - facing, 2.0);
    ALBEDO = base + f * fresnel_strength;
}

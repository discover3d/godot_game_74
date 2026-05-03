shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never;

uniform vec4 top_color    : source_color = vec4(0.05, 0.07, 0.12, 1.0);
uniform vec4 mid_color    : source_color = vec4(0.14, 0.18, 0.28, 1.0);
uniform vec4 horizon_col  : source_color = vec4(0.10, 0.12, 0.16, 1.0);

/* ↓ add these ↓ */
uniform float brightness = 0.70;
uniform float sun_strength = 0.06;   // was 0.15
uniform float sun_power    = 24.0;   // slightly tighter hotspot

varying vec3 v_world_dir;
void vertex() { vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; v_world_dir = normalize(wp); }
void fragment() {
    float h = clamp(v_world_dir.y * 0.5 + 0.5, 0.0, 1.0);
    vec4 base = mix(horizon_col, mid_color, smoothstep(0.2, 0.6, h));
    base = mix(base, top_color,   smoothstep(0.6, 1.0, h));
    float sun_dot = max(dot(v_world_dir, normalize(vec3(0.3,0.4,0.2))), 0.0);
    float glow = pow(sun_dot, sun_power) * sun_strength;
    ALBEDO = (base.rgb + glow) * brightness;   // ← scale overall luminance
    ALPHA = 1.0;
}

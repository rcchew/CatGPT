shader_type spatial;
render_mode unshaded, depth_draw_never, cull_front;

uniform vec4 outline_color : source_color = vec4(1.0, 0.6, 0.0, 1.0);  // Orange by default
uniform float outline_thickness : hint_range(0.0, 0.1) = 0.015;

void vertex() {
    // Expand vertices outward along normals (in world space)
    vec3 world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
    VERTEX += world_normal * outline_thickness;
}

void fragment() {
    ALBEDO = outline_color.rgb;
    ALPHA = outline_color.a;
}
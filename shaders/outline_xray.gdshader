shader_type spatial;
render_mode unshaded, depth_draw_always;  // Important for seeing through walls

uniform vec4 outline_color : source_color = vec4(0.0, 1.0, 1.0, 1.0); // cyan by default
uniform float outline_width : hint_range(0.0, 0.1) = 0.015;

void vertex() {
    // Scale the vertices outward along normals to create the outline thickness
    VERTEX += NORMAL * outline_width;
}

void fragment() {
    // Make it always render on top (ignores depth)
    DEPTH = 0.0;
    ALBEDO = outline_color.rgb;
    ALPHA = outline_color.a;
}
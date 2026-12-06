
shader_type canvas_item;

uniform vec4 background : source_color = vec4(0.012, 0.016, 0.024, 1.0);
uniform vec4 grid_color : source_color = vec4(0.08, 0.19, 0.25, 1.0);
uniform vec4 accent_cyan : source_color = vec4(0.0, 0.65, 0.85, 1.0);
uniform vec4 accent_red : source_color = vec4(0.85, 0.12, 0.12, 1.0);

uniform float grid_size = 40.0;
uniform float grid_strength = 0.18;
uniform float scan_speed = 0.12;
uniform float glow = 0.35;
uniform float noise_strength = 0.025;

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);

    return mix(
        mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
        mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x),
        f.y
    );
}

void fragment() {
    vec2 uv = UV;
    vec2 centered = uv - 0.5;
    float t = TIME;

    vec3 col = background.rgb;

    // Metallic noise texture
    float grain = noise(uv * 180.0 + t * 0.2);
    col += (grain - 0.5) * noise_strength;

    // Subtle large-scale texture
    float clouds = noise(uv * 9.0 + vec2(t * 0.02, 0.0));
    col += clouds * 0.018;

    // Fine blueprint grid
    vec2 grid_uv = uv * grid_size;
    vec2 grid_dist = abs(fract(grid_uv) - 0.5);

    float fine_grid = max(
        1.0 - smoothstep(0.475, 0.495, grid_dist.x),
        1.0 - smoothstep(0.475, 0.495, grid_dist.y)
    );

    col += grid_color.rgb * fine_grid * grid_strength;

    // Major grid divisions
    vec2 major_uv = uv * (grid_size / 5.0);
    vec2 major_dist = abs(fract(major_uv) - 0.5);

    float major_grid = max(
        1.0 - smoothstep(0.48, 0.495, major_dist.x),
        1.0 - smoothstep(0.48, 0.495, major_dist.y)
    );

    col += accent_cyan.rgb * major_grid * 0.09;

    // Horizontal scanning light
    float scan_y = fract(t * scan_speed);
    float scan_dist = abs(uv.y - scan_y);
    float scan = exp(-scan_dist * 100.0);
    float scan_glow = exp(-scan_dist * 12.0);

    col += accent_cyan.rgb * scan * 0.3;
    col += accent_cyan.rgb * scan_glow * 0.08;

    // Secondary red scanning light
    float red_y = fract(t * scan_speed * 0.55 + 0.5);
    float red_scan = exp(-abs(uv.y - red_y) * 140.0);

    col += accent_red.rgb * red_scan * 0.12;

    // Tactical coordinate markers
    vec2 cells = floor(uv * vec2(16.0, 10.0));
    float marker_hash = hash(cells);
    float blink = smoothstep(
        0.6, 0.95,
        sin(t * 1.5 + marker_hash * 30.0)
    );

    float marker = step(0.985, marker_hash);
    vec3 marker_color = mix(
        accent_cyan.rgb,
        accent_red.rgb,
        step(0.5, marker_hash)
    );

    col += marker_color * marker * blink * 0.65;

    // Corner targeting brackets
    vec2 p = abs(centered);
    float corner_x = step(0.38, p.x) * step(p.y, 0.42);
    float corner_y = step(0.38, p.y) * step(p.x, 0.42);

    float bracket = max(corner_x, corner_y);
    float bracket_edges = max(
        1.0 - smoothstep(0.003, 0.008, abs(p.x - 0.39)),
        1.0 - smoothstep(0.003, 0.008, abs(p.y - 0.39))
    );

    col += accent_cyan.rgb * bracket * bracket_edges * 0.08;

    // Diagonal hazard pattern near edges
    float edge = max(abs(centered.x), abs(centered.y));
    float stripes = step(
        0.94,
        fract((uv.x + uv.y) * 65.0)
    );

    float edge_mask = smoothstep(0.32, 0.49, edge);
    col += vec3(0.12, 0.035, 0.025) * stripes * edge_mask * 0.2;

    // Vignette
    float vignette = smoothstep(0.2, 0.8, length(centered * 1.4));
    col *= 1.0 - vignette * 0.65;

    COLOR = vec4(col, 1.0);
}

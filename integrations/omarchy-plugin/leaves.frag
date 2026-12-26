#version 440
// Falling leaves of the Eco mode, with soft light and drifting pollen.
//
// Each leaf is a flat sheet turned in space: it swings from side to side, tips
// over at the end of each swing and shows its paler back.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float time;
    float front; // 1 for the copy drawn over the logo
};

float hash1(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float value(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash1(i), hash1(i + vec2(1.0, 0.0)), f.x), mix(hash1(i + vec2(0.0, 1.0)), hash1(i + vec2(1.0, 1.0)), f.x), f.y);
}
// Half the width of the leaf at height y, from the stem (0) to the tip (1).
float outline(float y) {
    if (y <= 0.0 || y >= 1.0) return 0.0;
    return 0.36 * pow(y, 0.55) * pow(1.0 - y, 0.85) * 1.9;
}
// Premultiplied color of one leaf. q: from its middle, in leaf lengths.
vec4 leaf(vec2 q, float roll, float flip, float seed, float blur) {
    // Undo the turn in space: squeezed across by the roll, along by the flip.
    float across = cos(roll), along = cos(flip);
    across = abs(across) < 0.14 ? 0.14 * (across < 0.0 ? -1.0 : 1.0) : across;
    along = max(abs(along), 0.35);
    vec2 l = vec2(q.x / across, q.y / along);
    l.x += 0.16 * (l.y * l.y - 0.1) * (seed - 0.5) * 2.0; // a slight bend
    float y = l.y + 0.5, half_ = outline(y);
    float d = (abs(l.x) - half_) * abs(across);
    float shape = 1.0 - smoothstep(-blur, blur, d);
    shape *= smoothstep(-0.02, 0.02 + blur, y) * smoothstep(1.02, 0.98 - blur, y);
    // Stem
    float stem = (1.0 - smoothstep(0.008, 0.012 + blur, abs(l.x + 0.03 * sin(y * 9.0)) * abs(across))) * step(-0.2, y) * step(y, 0.05);
    float a = max(shape, stem * 0.9);
    if (a <= 0.003) return vec4(0.0);
    vec3 dark = mix(vec3(0.03, 0.24, 0.07), vec3(0.16, 0.26, 0.03), seed);
    vec3 light = mix(vec3(0.20, 0.68, 0.22), vec3(0.62, 0.78, 0.16), seed);
    // The two halves catch the light differently, like a folded sheet.
    float side = l.x * across > 0.0 ? 1.0 : 0.0;
    float lit = 0.36 + 0.30 * side + 0.30 * sin(roll + 0.7) * (side * 2.0 - 1.0) + 0.22 * y;
    if (across < 0.0) lit = lit * 0.75 + 0.24; // paler back
    // Thin near the edge, so light comes through
    lit += 0.28 * smoothstep(0.35, 1.0, abs(l.x) / max(half_, 0.001));
    vec3 c = mix(dark, light, clamp(lit, 0.0, 1.0));
    float sharp = 1.0 - smoothstep(0.02, 0.07, blur);
    float rib = 1.0 - smoothstep(0.006, 0.022, abs(l.x));
    float slant = abs(fract((y - abs(l.x) * 0.95) * 7.0) - 0.5);
    float veins = smoothstep(0.40, 0.49, slant) * smoothstep(0.0, 0.04, abs(l.x));
    c = mix(c, light * 1.25, (rib * 0.7 + veins * 0.30) * sharp);
    // Glint when the sheet faces the light
    c += vec3(0.50, 0.60, 0.32) * pow(max(0.0, cos(roll - 0.9 - l.x * 1.2)), 14.0) * 0.55;
    return vec4(min(c, 1.0) * a, a);
}
vec4 effect(vec2 uv, float t, float front) {
    vec2 p = vec2(uv.x - 0.5, uv.y);
    vec4 sum = vec4(0.0);
    if (front < 0.5) {
        // Light falling through a canopy
        vec2 s = p - vec2(-0.30, 1.15);
        float angle = atan(s.x, -s.y);
        float rays = value(vec2(angle * 11.0 + t * 0.05, t * 0.07)) * value(vec2(angle * 23.0 - t * 0.08, 4.0));
        vec3 glow = vec3(0.36, 0.62, 0.22) * smoothstep(0.12, 0.75, rays) * 0.34 * smoothstep(1.35, 0.35, length(s));
        vec2 q = p - vec2(0.0, 0.5);
        glow += vec3(0.05, 0.34, 0.12) * 0.75 * exp(-dot(q, q) * 13.0);
        sum = vec4(glow, max(glow.g, glow.r) * 0.5);
    }
    // Pollen, bright specks that wander
    for (int i = 0; i < 12; i++) {
        float n = float(i) + front * 40.0;
        float life = fract(t * (0.035 + 0.03 * hash1(vec2(n, 1.0))) + hash1(vec2(n, 2.0)));
        vec2 at = vec2(hash1(vec2(n, 3.0)) - 0.5 + 0.06 * sin(t * 0.5 + n), 0.08 + 0.84 * fract(hash1(vec2(n, 4.0)) + life * 0.35) + 0.03 * sin(t * 0.8 + n * 2.0));
        float d = length(p - at), r = 0.0016 + 0.002 * hash1(vec2(n, 5.0));
        float on = sin(life * 3.14159) * (0.6 + 0.4 * sin(t * 2.0 + n * 5.0));
        vec3 c = (vec3(0.95, 1.0, 0.62) * smoothstep(r, r * 0.3, d) + vec3(0.42, 0.72, 0.18) * exp(-d / (r * 2.6)) * 0.55) * on;
        sum += vec4(c, max(c.r, c.g) * 0.6);
    }
    int many = front < 0.5 ? 19 : 5;
    for (int i = 0; i < many; i++) {
        float n = float(i) + front * 60.0;
        float near = front < 0.5 ? float(i) / 19.0 : 1.15 + 0.5 * hash1(vec2(n, 9.0)); // far ones first
        float pace = 0.050 + 0.045 * near + 0.02 * hash1(vec2(n, 1.0));
        float run = t * pace + hash1(vec2(n, 2.0)) * 7.0;
        float life = fract(run), again = floor(run); // each fall takes a new path
        float h1 = hash1(vec2(n, again + 3.0)), h2 = hash1(vec2(n, again + 11.0)), h3 = hash1(vec2(n, again + 23.0));
        float swing = t * (1.1 + 0.6 * h2) + h1 * 6.28;
        vec2 at = vec2((h1 - 0.5) * 0.92 + sin(swing) * (0.035 + 0.04 * h2) + (life - 0.5) * 0.14,
                       1.08 - 1.16 * life + 0.014 * cos(swing * 2.0));
        float size = (0.034 + 0.034 * near) * (0.85 + 0.3 * h3);
        vec2 q = p - at;
        if (dot(q, q) > size * size) continue;
        float turn = h2 * 6.28 + cos(swing) * 0.75 + t * (h3 - 0.5) * 0.5;
        q = mat2(cos(turn), -sin(turn), sin(turn), cos(turn)) * q / size;
        float blur = front < 0.5 ? 0.012 + 0.07 * (1.0 - near) * (1.0 - near) : 0.012 + 0.13 * max(0.0, near - 1.35);
        vec4 c = leaf(q, sin(swing) * 1.25 + t * (0.35 + 0.5 * h3) + h1 * 6.0, cos(swing * 0.9 + h3 * 5.0) * 0.9, h3, blur);
        c.rgb *= 0.45 + 0.55 * min(near, 1.0); // far ones sink into the dark
        sum = c + sum * (1.0 - c.a);
    }
    float edge = smoothstep(0.5, 0.40, abs(p.x)) * smoothstep(1.0, 0.88, p.y) * smoothstep(0.0, 0.12, p.y);
    return clamp(sum, 0.0, 1.0) * edge;
}
void main() {
    fragColor = effect(vec2(qt_TexCoord0.x, 1.0 - qt_TexCoord0.y), time, front) * qt_Opacity;
}

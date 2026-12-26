#version 440
// Embers of the Balanced mode: glowing flecks that ride warm air over a bed
// of coals, with thin smoke.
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
float fbm(vec2 p) {
    return 0.5 * value(p) + 0.25 * value(p * 2.1 + 3.7) + 0.125 * value(p * 4.3 + 9.2) + 0.0625 * value(p * 8.9 + 1.3);
}
vec4 effect(vec2 uv, float t, float front) {
    vec2 p = vec2(uv.x - 0.5, uv.y);
    vec3 c = vec3(0.0);
    if (front < 0.5) {
        // Coals: a low mound whose cracks breathe
        float ground = 0.17 - 0.55 * p.x * p.x;
        float depth = (ground - p.y) / 0.11;
        vec2 g = vec2(p.x * 17.0, p.y * 40.0);
        float cracks = 1.0 - abs(2.0 * fbm(g * 0.55 + 4.0) / 0.94 - 1.0);
        float breath = 0.45 + 0.55 * value(vec2(p.x * 6.0 - t * 0.25, t * 0.55));
        float bed = smoothstep(0.0, 0.30, depth) * smoothstep(1.15, 0.5, depth) * smoothstep(0.38, 0.12, abs(p.x));
        c += vec3(1.0, 0.30, 0.05) * pow(max(cracks, 0.0), 5.0) * bed * breath * 1.25;
        c += vec3(1.0, 0.72, 0.30) * pow(max(cracks, 0.0), 16.0) * bed * breath;
        c += vec3(0.42, 0.10, 0.015) * bed * 0.45;
        // Warm light over them
        vec2 q = (p - vec2(0.0, 0.20)) * vec2(1.7, 2.6);
        c += vec3(0.62, 0.20, 0.03) * 0.55 * exp(-dot(q, q) * 3.4) * (0.88 + 0.12 * value(vec2(t * 2.0, 1.0)));
        // Smoke, lit from below
        vec2 s = vec2(p.x * 2.6, p.y * 1.9 - t * 0.09);
        float smoke = fbm(s + vec2(fbm(s * 1.4 + t * 0.04) * 1.6, 0.0));
        c += vec3(0.50, 0.21, 0.07) * smoothstep(0.42, 0.85, smoke) * 0.62 * smoothstep(0.95, 0.15, p.y) * smoothstep(0.44, 0.08, abs(p.x));
    }
    int many = front < 0.5 ? 34 : 7;
    for (int i = 0; i < many; i++) {
        float n = float(i) + front * 70.0;
        float near = front < 0.5 ? float(i) / 34.0 : 1.2 + 0.8 * hash1(vec2(n, 9.0));
        float run = t * (0.075 + 0.07 * hash1(vec2(n, 1.0))) + hash1(vec2(n, 2.0)) * 9.0;
        float life = fract(run), again = floor(run);
        float h1 = hash1(vec2(n, again + 3.0)), h2 = hash1(vec2(n, again + 11.0)), h3 = hash1(vec2(n, again + 23.0));
        // Curls that widen as it climbs
        float wave = t * (0.8 + h2) + h1 * 6.28;
        vec2 at = vec2((h1 - 0.5) * 0.62 + (h2 - 0.5) * 0.50 * life + (0.012 + 0.055 * life) * sin(wave + life * 7.0),
                       0.13 + 0.86 * life + 0.012 * sin(wave * 1.7));
        vec2 q = p - at;
        float size = (0.0026 + 0.0040 * near * near) * (0.6 + 0.8 * h3) * (1.0 - 0.45 * life);
        float reach = size * 9.0;
        if (dot(q, q) > reach * reach) continue;
        // An uneven fleck that tumbles, so its bright side comes and goes
        float turn = wave * 1.6 + h3 * 6.0;
        vec2 r = mat2(cos(turn), -sin(turn), sin(turn), cos(turn)) * q;
        r.y /= 0.42 + 0.50 * abs(sin(wave * 1.3));
        float around = atan(r.y, r.x);
        float ragged = 1.0 + 0.10 * sin(around * 2.0 + h2 * 9.0) + 0.07 * sin(around * 5.0 + h3 * 9.0);
        float d = length(r) / ragged;
        float blur = front < 0.5 ? 0.25 + 0.9 * (1.0 - near) : 0.3 + 1.0 * max(0.0, near - 1.45);
        float body = smoothstep(size * (1.0 + blur), size * max(0.0, 1.0 - blur), d);
        float heat = (1.0 - 0.75 * life) * (0.70 + 0.30 * sin(t * (3.0 + 5.0 * h3) + h1 * 40.0));
        vec3 glow = mix(vec3(0.75, 0.08, 0.01), vec3(1.0, 0.42, 0.07), heat);
        vec3 core = mix(vec3(0.95, 0.22, 0.03), vec3(1.0, 0.86, 0.50), heat * heat);
        float on = smoothstep(0.0, 0.07, life) * smoothstep(1.0, 0.65, life) * (front < 0.5 ? 0.55 + 0.45 * near : 0.85);
        float fade = 1.0 - dot(q, q) / (reach * reach);
        c += (core * body + glow * exp(-length(q) / (size * 1.9)) * 0.62 * fade) * on * (0.45 + 0.65 * heat);
    }
    float edge = smoothstep(0.5, 0.40, abs(p.x)) * smoothstep(1.0, 0.86, p.y) * smoothstep(0.0, 0.08, p.y);
    c = min(c * edge, 1.0);
    return vec4(c, clamp(max(c.r, max(c.g, c.b)) * 0.66, 0.0, 1.0));
}
void main() {
    fragColor = effect(vec2(qt_TexCoord0.x, 1.0 - qt_TexCoord0.y), time, front) * qt_Opacity;
}

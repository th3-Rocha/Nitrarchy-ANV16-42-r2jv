#version 440
// Snow and cold mist of the Quiet mode.
//
// Many sheets of flakes at different depths, an idea from "Multilayer Snowfall
// Shader" on godotshaders.com (CC0); near and far flakes are out of focus.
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
// size and blur in item widths
float flakes(vec2 p, float t, float cells, float fall, float size, float blur, float seed, float many) {
    // Every column falls at its own pace, so no rows show.
    p.x += 0.05 * sin(t * 0.35 + p.y * 2.3 + seed) + 0.012 * sin(t * 1.1 + p.y * 9.0 + seed * 2.0);
    vec2 g = p * cells;
    float column = floor(g.x);
    g.y += t * fall * cells * (0.75 + 0.5 * hash1(vec2(column, seed))) + 17.0 * hash1(vec2(column, seed + 2.0));
    vec2 id = vec2(column, floor(g.y)), f = fract(g) - 0.5;
    if (hash1(id + seed) > many) return 0.0;
    float r = size * (0.55 + 0.9 * hash1(id + seed + 4.0));
    vec2 room = vec2(max(0.0, 0.5 - (r + blur) * cells));
    vec2 at = (vec2(hash1(id + seed + 6.0), hash1(id + seed + 8.0)) * 2.0 - 1.0) * room;
    float d = length(f - at) / cells;
    float twinkle = 0.75 + 0.25 * sin(t * 2.2 + hash1(id + seed) * 60.0);
    return smoothstep(r + blur, max(0.0, r - blur), d) * twinkle;
}
vec4 effect(vec2 uv, float t, float front) {
    vec2 p = vec2(uv.x - 0.5, uv.y);
    vec3 c = vec3(0.0);
    vec3 ice = vec3(0.80, 0.90, 1.0);
    if (front < 0.5) {
        float wide = 1.0 - smoothstep(0.12, 0.5, abs(p.x));
        // Mist lying low and drifting, thinning out upwards
        float m = fbm(vec2(p.x * 3.2 - t * 0.07, p.y * 5.0 + 0.25 * sin(t * 0.2)) + fbm(p * 4.0 + vec2(t * 0.05, 0.0)) * 1.3);
        float low = exp(-pow((p.y - 0.13) / 0.17, 2.0));
        c += vec3(0.50, 0.62, 0.78) * smoothstep(0.30, 0.80, m) * low * wide * 0.75;
        // Soft moonlight behind the logo
        vec2 q = p - vec2(0.0, 0.52);
        c += vec3(0.42, 0.55, 0.78) * 0.34 * exp(-dot(q, q) * 14.0) * (0.92 + 0.08 * sin(t * 0.6));
        c += ice * flakes(p, t, 26.0, 0.030, 0.0018, 0.0022, 1.0, 0.45) * 0.55;
        c += ice * flakes(p, t, 18.0, 0.045, 0.0030, 0.0016, 2.0, 0.42) * 0.75;
        c += ice * flakes(p, t, 11.0, 0.060, 0.0046, 0.0014, 3.0, 0.34) * 0.95;
    } else {
        c += ice * flakes(p, t, 12.0, 0.075, 0.0052, 0.0016, 5.0, 0.16);
        c += ice * flakes(p, t, 5.0, 0.115, 0.0150, 0.0110, 7.0, 0.30) * 0.34;
        float m = fbm(vec2(p.x * 2.6 + t * 0.09, p.y * 6.0) + 5.0);
        c += vec3(0.55, 0.66, 0.80) * smoothstep(0.34, 0.8, m) * exp(-pow((p.y - 0.08) / 0.09, 2.0)) * (1.0 - smoothstep(0.1, 0.45, abs(p.x))) * 0.5;
    }
    float edge = smoothstep(0.5, 0.36, abs(p.x)) * smoothstep(1.0, 0.84, p.y) * smoothstep(0.0, 0.10, p.y);
    c = min(c * edge, 1.0);
    return vec4(c, clamp(max(c.r, max(c.g, c.b)) * 0.8, 0.0, 1.0));
}
void main() {
    fragColor = effect(vec2(qt_TexCoord0.x, 1.0 - qt_TexCoord0.y), time, front) * qt_Opacity;
}

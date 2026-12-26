#version 440
// Fire and sparks of the Performance mode.
//
// The flame is layered noise that rises and bends itself, after "Fire effect"
// from godotshaders.com (MIT) and "Balatro Fire Shader" by xxidbr9 (CC0). The
// simplex noise in it is by Inigo Quilez (MIT). See fire-LICENSE.txt. The sparks are our own.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float time;
    float front; // 1 for the copy drawn over the logo
};

vec2 hash2(vec2 p) {
    p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
    return -1.0 + 2.0 * fract(sin(p) * 43758.5453123);
}
float hash1(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float noise(vec2 p) {
    const float K1 = 0.366025404, K2 = 0.211324865;
    vec2 i = floor(p + (p.x + p.y) * K1);
    vec2 a = p - i + (i.x + i.y) * K2;
    vec2 o = step(a.yx, a.xy);
    vec2 b = a - o + K2, c = a - 1.0 + 2.0 * K2;
    vec3 h = max(0.5 - vec3(dot(a, a), dot(b, b), dot(c, c)), 0.0);
    return dot(h * h * h * h * vec3(dot(a, hash2(i)), dot(b, hash2(i + o)), dot(c, hash2(i + 1.0))), vec3(70.0));
}
float fbm(vec2 p) {
    const mat2 turn = mat2(1.6, 1.2, -1.2, 1.6);
    float f = 0.5 * noise(p); p = turn * p;
    f += 0.25 * noise(p); p = turn * p;
    f += 0.125 * noise(p); p = turn * p;
    return f + 0.0625 * noise(p);
}
// p: x from -0.5 to 0.5, y from 0 at the bottom to 1 at the top.
vec3 flame(vec2 p, float t, float seed, float tall, float wide) {
    float y = p.y / tall;
    vec2 q = vec2(p.x * 2.6 + seed, p.y * 1.7 - t * 1.15);
    // The higher, the more the flame is pushed around.
    float push = noise(vec2(p.x * 1.6 + seed, p.y * 1.3 - t * 0.7));
    q.x += push * (0.25 + 0.7 * y);
    float n = fbm(q) + 0.45 * fbm(q * 2.3 + vec2(3.1, -t * 0.9));
    float side = abs(p.x + push * 0.07 * y) / (wide * (1.0 - 0.55 * smoothstep(0.0, 1.0, y)));
    // Heat left at this point: runs out upwards and to the sides.
    float heat = 1.0 - y * 1.0 - side * side * 0.8 + n * (0.95 + 0.6 * y);
    // No hard floor: the fire curves up at the sides and frays below.
    heat *= smoothstep(0.03, 0.30, p.y - p.x * p.x * 0.3 + 0.05 * noise(vec2(p.x * 7.0 + seed, t * 1.3)));
    float body = smoothstep(0.12, 0.75, heat);
    float core = smoothstep(0.62, 1.35, heat);
    vec3 color = mix(vec3(0.55, 0.02, 0.0), vec3(1.0, 0.20, 0.02), smoothstep(0.05, 0.5, body));
    color = mix(color, vec3(1.0, 0.56, 0.10), smoothstep(0.55, 1.0, body) * 0.85);
    color = mix(color, vec3(1.0, 0.90, 0.58), core * 0.9);
    return color * body;
}
// One sheet of sparks: a grid that rises, with at most one spark per cell.
vec3 sparks(vec2 p, float t, float cells, float speed, float seed) {
    p.x += 0.035 * sin(p.y * 7.0 + t * 1.7 + seed) + 0.05 * noise(vec2(p.x * 2.0 + seed, p.y * 2.0 - t * 0.6));
    vec2 g = vec2(p.x * cells, p.y * cells * 0.45 - t * speed);
    // Every column rises at its own pace, so no rows show.
    float column = floor(g.x);
    g.y -= t * speed * 0.6 * hash1(vec2(column, seed)) + 13.0 * hash1(vec2(column, seed + 2.0));
    vec2 id = vec2(column, floor(g.y)), f = fract(g) - 0.5;
    float r = hash1(id + seed);
    if (r > 0.55) return vec3(0.0);
    vec2 at = vec2(hash1(id + seed + 3.7) - 0.5, hash1(id + seed + 9.1) - 0.5) * vec2(0.5, 0.3) + vec2(0.0, 0.12);
    vec2 d = (f - at) * vec2(1.0, 1.0 / 0.45) / cells;
    float dim = 0.55 + 0.45 * sin(t * (9.0 + 14.0 * r * 3.0) + r * 80.0);
    float size = 0.0022 + 0.0032 * hash1(id + seed + 5.3);
    // Short tail below the spark
    d.y = d.y < 0.0 ? d.y * 0.3 : d.y;
    float dist = length(d);
    float dot_ = smoothstep(size, size * 0.25, dist), glow = exp(-dist / (size * 2.6)) * 0.5;
    float life = smoothstep(0.02, 0.18, p.y) * (1.0 - smoothstep(0.45 + 0.5 * hash1(id + seed + 1.3), 1.0, p.y)) * (1.0 - smoothstep(0.16 + 0.22 * p.y, 0.30 + 0.2 * p.y, abs(p.x)));
    return (vec3(1.0, 0.86, 0.55) * dot_ + vec3(1.0, 0.36, 0.06) * glow) * dim * life * smoothstep(0.5, 0.3, abs(f.x)) * smoothstep(0.5, 0.36, abs(f.y));
}
vec4 effect(vec2 uv, float t, float front) {
    vec2 p = vec2(uv.x - 0.5, uv.y);
    vec3 c = front < 0.5 ? flame(p, t, 0.0, 0.92, 0.36) : flame(p, t * 1.12, 7.3, 0.44, 0.27) * 0.7;
    if (front < 0.5) {
        c += sparks(p, t, 13.0, 1.5, 11.0) + sparks(p, t, 19.0, 1.9, 23.0) * 0.8;
        c += vec3(0.5, 0.09, 0.01) * 0.5 * exp(-dot((p - vec2(0.0, 0.16)) * vec2(1.9, 3.2), (p - vec2(0.0, 0.16)) * vec2(1.9, 3.2)) * 3.0) * (0.9 + 0.1 * sin(t * 11.0));
    } else c += sparks(p, t, 9.0, 1.5, 41.0);
    float edge = smoothstep(0.5, 0.40, abs(p.x)) * smoothstep(1.0, 0.86, p.y) * smoothstep(0.0, 0.05, p.y);
    c = min(c * edge, 1.0);
    // Premultiplied; low alpha for dim parts adds light instead of covering.
    return vec4(c, clamp(max(c.r, max(c.g, c.b)) * 0.72, 0.0, 1.0));
}
void main() {
    fragColor = effect(vec2(qt_TexCoord0.x, 1.0 - qt_TexCoord0.y), time, front) * qt_Opacity;
}

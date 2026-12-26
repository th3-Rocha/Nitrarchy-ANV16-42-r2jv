#version 440
// Lightning of the Turbo mode. A bolt is a line pushed aside by rough noise,
// brighter the closer a point is to it; it strikes, flickers and moves on.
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
// Straight pieces between random points: corners, unlike smooth noise.
float jag(float x, float seed) {
    float i = floor(x);
    return mix(hash1(vec2(i, seed)), hash1(vec2(i + 1.0, seed)), fract(x)) * 2.0 - 1.0;
}
float path(float u, float seed, float t) {
    float s = jag(u * 5.0, seed) * 0.55 + jag(u * 12.0, seed + 3.0) * 0.28 + jag(u * 29.0, seed + 7.0) * 0.13 + jag(u * 61.0 , seed + 11.0) * 0.05;
    return s + 0.10 * jag(u * 9.0 + t * 7.0, seed + 17.0); // crackles while it lasts
}
// x: the thin core, y: the glow around it
vec2 bolt(vec2 p, vec2 a, vec2 b, float wild, float seed, float t, float thick) {
    vec2 along = b - a;
    float len = length(along);
    along /= len;
    vec2 q = p - a;
    float u = dot(q, along) / len, v = dot(q, vec2(-along.y, along.x));
    float inside = clamp(u, 0.0, 1.0);
    float held = smoothstep(0.0, 0.14, inside) * (1.0 - 0.75 * smoothstep(0.75, 1.0, inside)); // both ends stay put
    float d = abs(v - path(inside, seed, t) * wild * len * held) * 0.82;
    d = length(vec2(d, (u - inside) * len));
    float w = thick * (1.0 - 0.6 * inside);
    return vec2(smoothstep(w * 1.7, w * 0.3, d), w * 1.7 / (d + w * 1.4)) * vec2(1.0, smoothstep(0.16, 0.0, d));
}
vec4 effect(vec2 uv, float t, float front) {
    vec2 p = vec2(uv.x - 0.5, uv.y - 0.5);
    vec3 c = vec3(0.0);
    float flash = 0.0;
    int many = front < 0.5 ? 5 : 2;
    for (int i = 0; i < many; i++) {
        float n = float(i) + front * 30.0;
        float run = t * (1.05 + 0.5 * hash1(vec2(n, 1.0))) + hash1(vec2(n, 2.0)) * 7.0;
        float life = fract(run), seed = floor(run) * 1.7 + n * 13.0;
        if (hash1(vec2(seed, 4.0)) > (front < 0.5 ? 0.80 : 0.62)) continue; // some strikes are skipped
        // Hits hard, flickers twice, dies out
        float on = exp(-life * 5.5) + 0.75 * exp(-pow((life - 0.17) * 22.0, 2.0)) + 0.55 * exp(-pow((life - 0.33) * 20.0, 2.0));
        on *= 0.80 + 0.20 * hash1(vec2(floor(t * 45.0), n));
        if (on < 0.02) continue;
        float angle = hash1(vec2(seed, 5.0)) * 6.2832;
        vec2 dir = vec2(cos(angle), sin(angle));
        vec2 a, b;
        if (front < 0.5) {
            a = dir * vec2(0.07, 0.12);
            float reach = 0.29 + 0.13 * hash1(vec2(seed, 6.0)), bend = angle + (hash1(vec2(seed, 7.0)) - 0.5) * 0.9;
            b = vec2(cos(bend), sin(bend)) * reach;
        } else { // short arcs that crawl over the logo
            a = dir * vec2(0.13, 0.20);
            b = vec2(cos(angle + 2.3), sin(angle + 2.3)) * vec2(0.12, 0.19);
        }
        vec2 l = bolt(p, a, b, 0.24, seed, t, front < 0.5 ? 0.0030 : 0.0021);
        // Branches leave the main bolt where it really passes
        for (int k = 0; k < 2; k++) {
            float s2 = seed + 31.0 * float(k + 1), at = 0.28 + 0.42 * hash1(vec2(s2, 1.0));
            vec2 along = b - a;
            float held = smoothstep(0.0, 0.14, at) * (1.0 - 0.75 * smoothstep(0.75, 1.0, at));
            vec2 from = a + along * at + vec2(-along.y, along.x) * path(at, seed, t) * 0.24 * held;
            float side = (hash1(vec2(s2, 2.0)) < 0.5 ? -1.0 : 1.0) * (0.45 + 0.5 * hash1(vec2(s2, 3.0)));
            vec2 to = from + mat2(cos(side), sin(side), -sin(side), cos(side)) * along * (0.30 + 0.25 * hash1(vec2(s2, 4.0)));
            l += bolt(p, from, to, 0.26, s2, t, front < 0.5 ? 0.0016 : 0.0012) * 0.65;
        }
        vec3 tint = mix(vec3(1.0, 0.16, 0.66), vec3(0.62, 0.26, 1.0), hash1(vec2(seed, 8.0)) * 0.6);
        c += (vec3(1.0, 0.90, 0.98) * l.x * 1.1 + tint * pow(l.y, 1.35) * 0.55) * on;
        flash += on;
    }
    if (front < 0.5) {
        flash = min(flash, 1.6);
        // Charged air: always faint, lit up by each strike
        vec2 s = p * 3.4;
        float cloud = fbm(s + vec2(fbm(s + t * 0.22) * 1.8, -t * 0.16));
        float round_ = exp(-dot(p, p) * 11.0);
        c += mix(vec3(0.55, 0.05, 0.42), vec3(0.34, 0.12, 0.72), value(s * 0.8 + 7.0)) * smoothstep(0.30, 0.80, cloud) * round_ * (0.42 + 0.75 * flash);
        c += vec3(0.70, 0.08, 0.42) * exp(-dot(p, p) * 22.0) * (0.16 + 0.34 * flash);
    }
    // Sparks thrown out from the middle
    for (int i = 0; i < 10; i++) {
        float n = float(i) + front * 50.0;
        float run = t * (0.9 + 0.8 * hash1(vec2(n, 1.0))) + hash1(vec2(n, 2.0)) * 5.0;
        float life = fract(run), s = floor(run) + n * 7.0;
        float angle = hash1(vec2(s, 3.0)) * 6.2832;
        vec2 dir = vec2(cos(angle), sin(angle));
        vec2 at = dir * (0.10 + (0.16 + 0.20 * hash1(vec2(s, 4.0))) * (1.0 - pow(1.0 - life, 2.0))) - vec2(0.0, 0.14 * life * life);
        vec2 move = normalize(dir * (1.0 - life) * 0.5 - vec2(0.0, 0.28 * life) + 0.0001);
        vec2 q = p - at;
        float back = clamp(-dot(q, move), 0.0, 0.022 * (1.0 - life));
        float d = length(q + move * back);
        c += (vec3(1.0, 0.86, 0.96) * smoothstep(0.0020, 0.0006, d) + vec3(1.0, 0.20, 0.66) * exp(-d / 0.0036) * 0.40) * (1.0 - life) * smoothstep(0.0, 0.05, life);
    }
    float edge = smoothstep(0.5, 0.42, abs(p.x)) * smoothstep(0.5, 0.42, abs(p.y));
    c = min(c * edge, 1.0);
    return vec4(c, clamp(max(c.r, max(c.g, c.b)) * 0.70, 0.0, 1.0));
}
void main() {
    fragColor = effect(vec2(qt_TexCoord0.x, 1.0 - qt_TexCoord0.y), time, front) * qt_Opacity;
}

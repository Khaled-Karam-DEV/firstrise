#version 460 core
#include <flutter/runtime_effect.glsl>
precision highp float;
// One loaf seen from above. Nothing here is a picture: the dome, the flour, the cut and the crust are worked out for every pixel.
uniform vec2 uOrigin;
uniform float uSize; // the side of the square it's drawn in
uniform float uPx; // one real pixel, in the same units
uniform float uBake; // 0 raw, 1 baked
uniform float uSeed;
uniform float uRye;
uniform float uSeeds;
uniform sampler2D uMark; // red is the cut, green is a wide blur of it
out vec4 fragColor;

float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float noise(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y); }
float fbm(vec2 p) { float s = 0.5 * noise(p); p = p * 2.03 + 17.1; s += 0.25 * noise(p); p = p * 2.03 + 17.1; s += 0.125 * noise(p); p = p * 2.03 + 17.1; return s + 0.0625 * noise(p); }
float edge(vec2 p) { float a = atan(p.y, p.x); return 0.80 + uBake * 0.10 + 0.012 * sin(a * 3.0 + uSeed) + 0.010 * sin(a * 5.0 + uSeed * 2.0); }
vec2 mark(vec2 p) { vec2 q = p / (1.0 + uBake * 0.13); return texture(uMark, clamp(q * 0.5 + 0.5, 0.0, 1.0)).rg; }
float rings(vec2 p) { return length(p + 0.02 * vec2(noise(p * 3.0), noise(p * 3.0 + 9.0))) * 62.0 + atan(p.y, p.x); } // left by the basket it rose in
vec2 seedAt(vec2 p) { // x: how much of a seed is here, y: which one
  vec2 g = p * 15.0, i = floor(g); float best = 0.0, id = 0.0;
  for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
    vec2 c = i + vec2(float(x), float(y)); float r = hash(c + uSeed);
    if (r > 0.55) continue;
    vec2 d = g - c - vec2(hash(c + 3.1), hash(c + 7.7)); float a = r * 40.0; d = vec2(d.x * cos(a) - d.y * sin(a), d.x * sin(a) + d.y * cos(a));
    float s = smoothstep(1.0, 0.75, length(d * vec2(3.0, 5.6))); if (s > best) { best = s; id = hash(c + 1.3); }
  }
  return vec2(best * uSeeds, id);
}
float height(vec2 p) {
  float d = length(p) / edge(p), dome = sqrt(max(0.0, 1.0 - pow(d, 2.6))) * (0.40 + 0.16 * uBake);
  vec2 m = mark(p);
  float cut = smoothstep(0.25, 0.9, m.r) * 0.05 * (1.0 - 0.8 * uBake) + uBake * smoothstep(0.30, 0.62, m.g) * 0.06; // it opens as it bakes
  float lip = uBake * smoothstep(0.10, 0.30, m.g) * (1.0 - smoothstep(0.30, 0.50, m.g)) * 0.060;
  return dome + sin(rings(p)) * 0.0035 * (1.0 - 0.5 * uBake) - cut + lip + (fbm(p * 7.0 + uSeed) - 0.5) * 0.02 + uBake * (noise(p * 42.0) - 0.5) * 0.006;
}
void main() {
  vec2 p = (FlutterFragCoord().xy - uOrigin) / uSize * 2.0 - 1.0;
  float d = length(p) / edge(p), px = 3.0 * uPx / uSize;
  if (d > 1.0 + px) { fragColor = vec4(0.0); return; }
  vec2 seeds = uSeeds > 0.0 ? seedAt(p) : vec2(0.0);
  float h = height(p);
  vec3 n = normalize(vec3(h - height(p + vec2(0.006, 0.0)), h - height(p + vec2(0.0, 0.006)), 0.0062));
  vec3 L = normalize(vec3(-0.55, -0.70, 0.75));
  float lit = max(0.0, dot(n, L)), spec = pow(max(0.0, dot(n, normalize(L + vec3(0.0, 0.0, 1.0)))), 22.0);
  vec2 m = mark(p);
  float flour = smoothstep(0.1, 0.75, sin(rings(p)) * 0.5 + 0.5) * smoothstep(0.28 - 0.1 * uRye, 0.62, fbm(p * 5.0 + uSeed + 4.0)) * smoothstep(1.0, 0.8, d) * (1.0 - 0.75 * uSeeds);
  vec3 raw = mix(mix(vec3(0.90, 0.84, 0.73), vec3(0.70, 0.60, 0.49), uRye), vec3(0.97, 0.94, 0.88), flour * (1.0 - 0.25 * uRye));
  float hot = smoothstep(0.0, 1.0, uBake * 1.25 - 0.25 * (1.0 - d) + (fbm(p * 4.0 + uSeed) - 0.5) * 0.5 * uBake); // browns from the rim in
  vec3 crust = mix(vec3(0.93, 0.72, 0.42), vec3(0.72, 0.38, 0.13), hot);
  crust = mix(crust, vec3(0.38, 0.17, 0.07), smoothstep(0.5, 1.1, hot * (fbm(p * 9.0 + uSeed * 3.0) * 0.9 + 0.3) + smoothstep(0.78, 1.0, d) * 0.2));
  crust = mix(crust, crust * vec3(0.52, 0.47, 0.50), uRye);
  crust = mix(crust, vec3(0.95, 0.89, 0.78), flour * 0.62);
  float open = smoothstep(0.30, 0.52, m.g);
  vec3 crumb = mix(vec3(0.97, 0.85, 0.62), vec3(0.85, 0.58, 0.28), fbm(p * vec2(26.0, 19.0)) * 0.9 + 0.1 * hot);
  crumb = mix(crumb, vec3(0.72, 0.52, 0.34), uRye * 0.8);
  crust = mix(crust, crumb, open);
  crust = mix(crust, vec3(0.30, 0.11, 0.04), smoothstep(0.20, 0.30, m.g) * (1.0 - smoothstep(0.30, 0.40, m.g)) * 0.65);
  raw = mix(raw, raw * vec3(0.70, 0.63, 0.54), smoothstep(0.25, 0.85, m.r) * 0.85);
  vec3 c = mix(raw, crust, smoothstep(0.05, 0.85, uBake));
  vec3 grain = mix(vec3(0.95, 0.86, 0.64), vec3(0.36, 0.30, 0.27), step(0.6, seeds.y)); grain = mix(grain, grain * vec3(0.88, 0.66, 0.42), uBake);
  c = mix(c, grain, seeds.x * (1.0 - open * uBake) * (1.0 - smoothstep(0.2, 0.6, m.r)));
  c *= 0.46 + 0.72 * lit;
  c += spec * mix(0.05, 0.16, uBake) * (1.0 - flour * 0.7);
  c *= 1.0 - smoothstep(0.82, 1.0, d) * 0.35;
  float a = 1.0 - smoothstep(1.0 - px, 1.0 + px, d);
  fragColor = vec4(clamp(c, 0.0, 1.0) * a, a);
}

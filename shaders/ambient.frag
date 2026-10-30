// Fondo ambiental de MoodyDo.
//
// Degradado vertical profundo con tres campos de luz (azul, cian y azul
// tenue) que recorren órbitas lentas de Lissajous. El tiempo es continuo,
// por lo que no hay reinicios perceptibles. Un tramado mínimo evita bandas.
#version 460 core
#include <flutter/runtime_effect.glsl>

precision mediump float;

uniform vec2 uSize;
uniform float uTime;
uniform vec3 uTop;
uniform vec3 uBottom;
uniform vec3 uGlowA;
uniform vec3 uGlowB;
uniform float uIntensity;
uniform float uVignette;

out vec4 fragColor;

float field(vec2 p, vec2 c, float radius) {
  vec2 d = p - c;
  return exp(-dot(d, d) / (radius * radius));
}

void main() {
  vec2 frag = FlutterFragCoord().xy;
  vec2 uv = frag / uSize;
  float aspect = uSize.x / uSize.y;
  vec2 p = vec2(uv.x * aspect, uv.y);
  float t = uTime;

  vec3 col = mix(uTop, uBottom, smoothstep(0.0, 1.0, uv.y));

  vec2 c1 = vec2(aspect * (0.50 + 0.22 * sin(t * 0.050)), 0.16 + 0.06 * sin(t * 0.070 + 1.0));
  vec2 c2 = vec2(aspect * (0.15 + 0.18 * sin(t * 0.037 + 2.0)), 0.55 + 0.14 * cos(t * 0.041));
  vec2 c3 = vec2(aspect * (0.85 + 0.12 * cos(t * 0.029 + 0.5)), 0.86 + 0.08 * sin(t * 0.053 + 3.0));

  float pulse = 0.85 + 0.15 * sin(t * 0.21);
  col = mix(col, uGlowA, field(p, c1, 0.32) * 0.48 * uIntensity * pulse);
  col = mix(col, uGlowB, field(p, c2, 0.30) * 0.20 * uIntensity);
  col = mix(col, uGlowA, field(p, c3, 0.32) * 0.18 * uIntensity);

  // Viñeta: bordes casi negros, como en el mockup.
  vec2 v = uv - vec2(0.5, 0.42);
  col *= 1.0 - 0.45 * uIntensity * uVignette * clamp(dot(v, v) * 1.6, 0.0, 1.0);

  float dither = fract(sin(dot(frag, vec2(12.9898, 78.233))) * 43758.5453) - 0.5;
  col += dither / 255.0;

  fragColor = vec4(col, 1.0);
}

// Esfera de MoodyDo.
//
// Un único pase de fragmentos dibuja: halo ambiental, anillo exterior,
// destello del pedestal y la esfera con "nebulosa" animada (fbm de ruido
// 3D sobre la normal rotada), luz difusa móvil, especular y fresnel.
// La salida es premultiplicada, como espera Flutter.
#version 460 core
#include <flutter/runtime_effect.glsl>

precision mediump float;

uniform vec2 uSize;
uniform float uTime;     // segundos, continuo
uniform float uEnergy;   // 0..1, matiz y brillo
uniform float uProgress; // 0..1, intensidad del halo
uniform float uPulse;    // 0..1, reacción a interacciones
uniform float uDark;     // 1 tema oscuro, 0 claro
uniform float uThinking; // 0..1, el algoritmo está planificando

out vec4 fragColor;

float hash(vec3 p) {
  p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
  p *= 17.0;
  return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 x) {
  vec3 i = floor(x);
  vec3 f = fract(x);
  f = f * f * (3.0 - 2.0 * f);
  return mix(
    mix(mix(hash(i + vec3(0, 0, 0)), hash(i + vec3(1, 0, 0)), f.x),
        mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
    mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x),
        mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y),
    f.z);
}

float fbm(vec3 p) {
  float v = 0.0;
  float a = 0.5;
  for (int i = 0; i < 4; i++) {
    v += a * noise(p);
    p = p * 2.02 + vec3(1.7, 9.2, 3.1);
    a *= 0.5;
  }
  return v;
}

void main() {
  vec2 frag = FlutterFragCoord().xy;
  float halfSize = 0.5 * min(uSize.x, uSize.y);
  vec2 uv = (frag - 0.5 * uSize) / halfSize; // -1..1, y hacia abajo
  float r = length(uv);

  float breathe = 0.5 + 0.5 * sin(uTime * 0.6);
  float R = 0.56 + 0.012 * breathe + 0.03 * uPulse;

  vec3 cyan = vec3(0.31, 0.82, 0.91);
  vec3 blue = vec3(0.20, 0.50, 1.00);

  // Fondo premultiplicado: halo, anillo y pedestal.
  vec4 col = vec4(0.0);

  float haloA = exp(-pow(max(r - R, 0.0) * 3.2, 2.0)) * (0.20 + 0.18 * uProgress + 0.25 * uPulse);
  haloA *= mix(0.55, 1.0, uDark);
  vec3 haloC = mix(blue, cyan, 0.45 + 0.25 * sin(uTime * 0.25));
  col += vec4(haloC * haloA, haloA);

  float ringR = R * 1.32;
  float ring = smoothstep(0.012, 0.0, abs(r - ringR)) * (0.16 + 0.10 * uPulse);
  float ringShade = 0.6 + 0.4 * smoothstep(0.6, -0.6, uv.x - uv.y);
  col += vec4(cyan * ring * ringShade, ring * ringShade);

  // Partículas sutiles que orbitan el anillo; se intensifican al planificar.
  for (int i = 0; i < 6; i++) {
    float fi = float(i);
    float ang = uTime * (0.35 + 0.07 * fi) * (1.0 + 2.0 * uThinking) + fi * 1.047;
    vec2 pos = vec2(cos(ang), sin(ang)) * ringR * (1.0 + 0.04 * sin(uTime + fi));
    float d = length(uv - pos);
    float pa = exp(-d * d * 2200.0) * (0.35 + 0.65 * uThinking);
    col += vec4(mix(cyan, vec3(0.55, 1.0, 0.75), fract(fi * 0.37)) * pa, pa);
  }

  // Ondas que se expanden desde la esfera mientras se planifica.
  for (int k = 0; k < 3; k++) {
    float phase = fract(uTime * 0.55 + float(k) / 3.0);
    float rr = R * (1.02 + 0.85 * phase);
    float wave = smoothstep(0.02, 0.0, abs(r - rr)) * (1.0 - phase) * uThinking * 0.5;
    col += vec4(cyan * wave, wave);
  }

  vec2 ped = vec2(uv.x / (R * 1.25), (uv.y - R * 1.18) / (R * 0.16));
  float pedA = exp(-dot(ped, ped) * 1.6) * (0.35 + 0.2 * breathe) * mix(0.6, 1.0, uDark);
  col += vec4(cyan * pedA, pedA);

  if (r < R + 0.01) {
    vec2 p = uv / R;
    float d = clamp(dot(p, p), 0.0, 1.0);
    float z = sqrt(1.0 - d);
    vec3 n = vec3(p.x, -p.y, z);

    float a = uTime * (0.11 + 0.45 * uThinking);
    float ca = cos(a);
    float sa = sin(a);
    vec3 q = vec3(n.x * ca + n.z * sa, n.y, -n.x * sa + n.z * ca);

    float f = fbm(q * 2.1 + vec3(0.0, uTime * 0.04, 0.0));
    float g = fbm(q * 3.6 + vec3(f * 1.8) - vec3(uTime * 0.025));

    // Paleta iridiscente: azul eléctrico de base con vetas cian, verde y un
    // toque violeta que cambia con la orientación de la superficie.
    vec3 deep = vec3(0.07, 0.24, 0.70);
    vec3 green = vec3(0.30, 0.92, 0.62);
    vec3 violet = vec3(0.55, 0.42, 1.00);
    vec3 c = mix(deep, blue, smoothstep(0.28, 0.58, f));
    c = mix(c, cyan, smoothstep(0.46, 0.76, g) * 0.9);
    c = mix(c, green, smoothstep(0.56, 0.84, g * 1.15 - f * 0.15) * (0.45 + 0.55 * uEnergy));
    float irid = 0.5 + 0.5 * sin(6.0 * (q.y + q.x * 0.6) + f * 5.0 + uTime * 0.2);
    c = mix(c, violet, smoothstep(0.75, 1.0, irid) * 0.28);
    // Motas brillantes de la nebulosa.
    float sparkle = smoothstep(0.72, 0.9, fbm(q * 9.0 + vec3(uTime * 0.05)));
    c += vec3(0.75, 0.95, 1.0) * sparkle * 0.45;

    vec3 L = normalize(vec3(-0.45 + 0.12 * sin(uTime * 0.17), 0.55, 0.70));
    float diff = clamp(dot(n, L), 0.0, 1.0);
    float spec = pow(clamp(dot(reflect(-L, n), vec3(0.0, 0.0, 1.0)), 0.0, 1.0), 22.0);
    float fres = pow(1.0 - z, 2.2);

    c *= 0.62 + 0.62 * diff;
    c += vec3(0.95, 0.98, 1.0) * spec * 0.95;
    c += mix(cyan, vec3(0.6, 0.9, 1.0), 0.4) * fres * 0.9;
    c *= 0.88 + 0.22 * uEnergy + 0.30 * uPulse + 0.15 * uThinking;

    float edge = smoothstep(R + 0.01, R - 0.01, r);
    col = vec4(c * edge, edge) + col * (1.0 - edge);
  }

  fragColor = col;
}

#version 460 core
#include <flutter/runtime_effect.glsl>

precision highp float;

// Image-filter shader (Impeller only): a real glass lens over a rounded rect.
//
// Used through `ui.ImageFilter.shader` inside a `BackdropFilter`. The engine
// contract for image-filter shaders is: the first uniform is a vec2 that the
// engine fills with the size of the bound backdrop texture, and the first
// sampler2D is filled with the filter input. The engine hands the shader the
// whole backdrop texture and global fragment coordinates, so the surface's own
// rectangle inside that texture is passed in `uRect` / `uRectSize` (set from
// Dart at paint time, in texture pixels).
//
// The maths follows Artefact's RoundedRectRefraction / WithDispersion shaders
// (adapted from AndroidLiquidGlass by kyant0, Apache-2.0): inside a band along
// the outline the sampled coordinate is bent along the rounded-rect SDF
// gradient (a circular map so the bend peaks at the edge and fades to zero at
// the inner edge of the band). Optional depth adds a radial pull and optional
// dispersion samples red/green/blue at slightly different bend amounts, giving
// the prismatic fringes of Crystal glass.
//
// On Impeller's OpenGL(ES) backend the input texture is sampled with a flipped
// y axis; the geometry uses the fragment coordinate directly, the same way as
// `edge_fade.frag` does.

uniform vec2 uSize;        // engine-set: backdrop texture size in pixels
uniform vec2 uRect;        // surface rect top-left inside the texture, pixels
uniform vec2 uRectSize;    // surface rect size, pixels
uniform float uRadius;     // corner radius in pixels
uniform float uBand;       // refraction band height in pixels
uniform float uAmount;     // displacement at the edge in pixels
uniform float uDepth;      // 0 or 1: extra radial pull
uniform float uDispersion; // 0..1 chromatic dispersion
uniform sampler2D uTexture; // engine-set: filter input

out vec4 fragColor;

float sdRoundedRect(vec2 coord, vec2 halfSize, float radius) {
  vec2 cornerCoord = abs(coord) - (halfSize - vec2(radius));
  float outside = length(max(cornerCoord, 0.0)) - radius;
  float inside = min(max(cornerCoord.x, cornerCoord.y), 0.0);
  return outside + inside;
}

vec2 gradSdRoundedRect(vec2 coord, vec2 halfSize, float radius) {
  vec2 cornerCoord = abs(coord) - (halfSize - vec2(radius));
  if (cornerCoord.x >= 0.0 || cornerCoord.y >= 0.0) {
    vec2 m = max(cornerCoord, 0.0);
    float l = length(m);
    return sign(coord) * (l > 1e-5 ? m / l : vec2(0.0));
  } else {
    float gradX = step(cornerCoord.y, cornerCoord.x);
    return sign(coord) * vec2(gradX, 1.0 - gradX);
  }
}

float circleMap(float x) {
  return 1.0 - sqrt(max(0.0, 1.0 - x * x));
}

vec4 tap(vec2 coord) {
  vec2 uv = coord / uSize;
#ifdef IMPELLER_TARGET_OPENGLES
  uv.y = 1.0 - uv.y;
#endif
  return texture(uTexture, clamp(uv, vec2(0.0), vec2(1.0)));
}

void main() {
  vec2 coord = FlutterFragCoord().xy;
  vec2 centered = coord - (uRect + uRectSize * 0.5);
  vec2 halfSize = max(uRectSize * 0.5, vec2(1.0));
  float radius = min(uRadius, min(halfSize.x, halfSize.y));
  float sd = sdRoundedRect(centered, halfSize, radius);
  float band = max(uBand, 0.001);

  if (-sd >= band || uAmount <= 0.001) {
    fragColor = tap(coord);
    return;
  }

  // Thick-bevel profile: full displacement at the edge easing out to zero at
  // the inner limit of the band (quadratic, steepest at the rim) so the optic
  // reads as a clean rounded meniscus rather than a mid-band fold.
  float k = clamp(1.0 - (-sd) / band, 0.0, 1.0);
  float d = (k * k) * uAmount;
  float gradRadius = min(radius * 1.5, min(halfSize.x, halfSize.y));
  float radialLen = max(length(centered), 0.001);
  vec2 grad = normalize(
    gradSdRoundedRect(centered, halfSize, gradRadius) + uDepth * (centered / radialLen) + vec2(1e-5)
  );
  // Pull the edge sample from inside the pane: the classic thick-glass lens.
  vec2 refracted = coord - d * grad;

  if (uDispersion <= 0.001) {
    fragColor = tap(refracted);
    return;
  }

  float dispersionIntensity =
    uDispersion * ((centered.x * centered.y) / max(halfSize.x * halfSize.y, 1.0));
  vec2 dispersed = -d * grad * dispersionIntensity;
  float spread = dot(dispersed, dispersed);
  if (spread < 0.25) {
    fragColor = tap(refracted);
    return;
  }
  if (spread < 4.0) {
    vec4 r = tap(refracted + dispersed * 0.4286);
    vec4 g = tap(refracted + dispersed * 0.0952);
    vec4 b = tap(refracted - dispersed * 0.6667);
    fragColor = vec4(r.r, g.g, b.b, (r.a + g.a + b.a) / 3.0);
    return;
  }

  // Wide fringe: seven spectral taps, one per hue (Artefact's weights).
  vec4 color = vec4(0.0);
  vec4 red = tap(refracted + dispersed);
  color.r += red.r / 3.5;
  color.a += red.a / 7.0;

  vec4 orange = tap(refracted + dispersed * (2.0 / 3.0));
  color.r += orange.r / 3.5;
  color.g += orange.g / 7.0;
  color.a += orange.a / 7.0;

  vec4 yellow = tap(refracted + dispersed * (1.0 / 3.0));
  color.r += yellow.r / 3.5;
  color.g += yellow.g / 3.5;
  color.a += yellow.a / 7.0;

  vec4 green = tap(refracted);
  color.g += green.g / 3.5;
  color.a += green.a / 7.0;

  vec4 cyan = tap(refracted - dispersed * (1.0 / 3.0));
  color.g += cyan.g / 3.5;
  color.b += cyan.b / 3.5;
  color.a += cyan.a / 7.0;

  vec4 blue = tap(refracted - dispersed * (2.0 / 3.0));
  color.b += blue.b / 3.5;
  color.a += blue.a / 7.0;

  vec4 purple = tap(refracted - dispersed);
  color.r += purple.r / 7.0;
  color.b += purple.b / 3.5;
  color.a += purple.a / 7.0;

  fragColor = color;
}

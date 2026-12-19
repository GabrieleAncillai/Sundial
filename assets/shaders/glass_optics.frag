#include <flutter/runtime_effect.glsl>

precision highp float;

// Paint-path shader: the specular optics of a liquid glass surface.
//
// Follows Artefact's Highlight shader (DefaultHighlightShaderString, adapted
// from AndroidLiquidGlass by kyant0, Apache-2.0): the brightness of the rim at
// a point is `pow(abs(dot(sdfGradient, lightNormal)), falloff)`, so the edge
// catches the light in broad crescents on the lit corners instead of a uniform
// outline. A short soft glow falls inward from the rim and a faint top sheen
// gives the pane its gloss. Painted with BlendMode.plus over the surface.

uniform vec2 uSize;      // surface size in logical pixels
uniform float uRadius;   // corner radius
uniform float uStroke;   // rim width, logical pixels
uniform float uAngle;    // light direction, radians
uniform float uFalloff;  // rim falloff exponent
uniform float uGlow;     // inner glow strength 0..1
uniform float uPrism;    // prismatic corner tint 0..1
uniform vec4 uColor;     // highlight colour, straight rgb + alpha
uniform vec4 uPrismA;    // warm prism colour, straight rgb + alpha
uniform vec4 uPrismB;    // cool prism colour, straight rgb + alpha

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

void main() {
  vec2 p = FlutterFragCoord().xy;
  vec2 halfSize = uSize * 0.5;
  vec2 centered = p - halfSize;
  float radius = min(uRadius, min(halfSize.x, halfSize.y));
  float sd = sdRoundedRect(centered, halfSize, radius);
  if (sd > 0.0) {
    fragColor = vec4(0.0);
    return;
  }
  float inside = -sd;
  float w = max(uStroke, 0.5);

  // Directional specular rim: bright crescents on the corners whose outward
  // normal faces the light, still a fine hairline on the shadow side.
  float gradRadius = min(radius * 1.5, min(halfSize.x, halfSize.y));
  vec2 grad = gradSdRoundedRect(centered, halfSize, gradRadius);
  vec2 light = vec2(cos(uAngle), sin(uAngle));
  float lit = pow(clamp(abs(dot(grad, light)), 0.0, 1.0), uFalloff);

  float rimBand = 1.0 - smoothstep(w * 0.3, w, inside);
  float rimA = rimBand * (0.14 + 0.86 * lit) * uColor.a;

  float glowA = exp(-inside / (w * 2.4)) * lit * uGlow * uColor.a;

  // Soft sheen pouring down from the top edge.
  float band = clamp(1.0 - (centered.y + halfSize.y) / max(uSize.y * 0.42, 1.0), 0.0, 1.0);
  float sheenA = band * band * 0.10 * uColor.a;

  // Prism tint in the corners (Crystal): warm where x and y share a sign.
  float corner = clamp(abs(centered.x * centered.y) / max(halfSize.x * halfSize.y, 1.0), 0.0, 1.0);
  vec3 prismRgb = mix(uPrismB.rgb, uPrismA.rgb, step(0.0, centered.x * centered.y));
  float prismMix = clamp(rimBand * corner * uPrism, 0.0, 0.75);
  vec3 rgb = mix(uColor.rgb, prismRgb, prismMix);

  float a = clamp(rimA + glowA + sheenA, 0.0, 1.0);
  fragColor = vec4(rgb * a, a);
}

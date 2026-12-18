#include <flutter/runtime_effect.glsl>

precision highp float;

// Paint-path shader: the optics of a liquid glass surface (specular rim, inner
// bevel, prismatic corner fringe) for a rounded rectangle.
//
// Adapted from Kyant's highlight shader (`HighlightStyle.Default`) used by
// Artefact's glass, which lights a rounded-rect stroke by how closely its
// normal faces the light. Drawn by GlassOpticsPainter over the glass surface.

uniform vec2 uSize;      // surface size in logical pixels
uniform float uRadius;   // corner radius
uniform float uAngle;    // light direction, radians (top-left = 0.7854)
uniform float uFalloff;  // rim sharpness
uniform float uStroke;   // rim band width
uniform float uBevelWidth;
uniform float uRim;      // rim strength 0..1
uniform float uBevel;    // bevel strength 0..1
uniform float uPrism;    // prism strength 0..1
uniform vec4 uRimColor;   // straight rgb, alpha multiplier
uniform vec4 uBevelColor; // straight rgb
uniform vec4 uPrismA;     // straight rgb
uniform vec4 uPrismB;     // straight rgb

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
    vec2 m = max(cornerCoord, vec2(0.0));
    float len = length(m);
    return len > 0.0001 ? sign(coord) * (m / len) : vec2(0.0);
  }
  float gradX = step(cornerCoord.y, cornerCoord.x);
  return sign(coord) * vec2(gradX, 1.0 - gradX);
}

void main() {
  vec2 p = FlutterFragCoord().xy;
  vec2 halfSize = uSize * 0.5;
  vec2 centered = p - halfSize;
  float radius = min(uRadius, min(halfSize.x, halfSize.y));
  float sd = sdRoundedRect(centered, halfSize, radius);
  float inside = -sd;

  float band = uStroke + uBevelWidth + 1.0;
  float mask = step(-1.0, inside) * step(inside, band);

  vec2 grad = gradSdRoundedRect(centered, halfSize, radius);
  vec2 light = vec2(cos(uAngle), sin(uAngle));
  float facing = dot(grad, light);

  // Specular rim: a crisp hairline at the boundary plus a short inner glow,
  // lit from the top-left corner (the side whose normal points back at the
  // light) with a faint bounce on the opposite edge so the shape still closes.
  float edgeLine = 1.0 - smoothstep(0.0, max(uStroke, 0.05), inside);
  float innerGlow = exp(-max(inside, 0.0) / max(uStroke * 3.0, 0.1)) * 0.42;
  float falloff = max(uFalloff, 0.05);
  float lit = pow(clamp(-facing, 0.0, 1.0), falloff) + 0.16 * pow(clamp(facing, 0.0, 1.0), falloff);
  float rimIntensity = clamp((edgeLine + innerGlow) * lit * uRim, 0.0, 1.0);

  // Bevel: the glass thickness reads darkest just inside the edge on the side
  // turned away from the light (normals pointing away from the light source
  // have a positive facing in the y-down coordinate space).
  float bevelBand = 1.0 - smoothstep(0.0, max(uBevelWidth, 0.1), inside);
  float shadowSide = pow(clamp(facing, 0.0, 1.0), 0.85);
  float bevelAlpha = clamp(bevelBand * shadowSide * uBevel, 0.0, 1.0);

  // Prism: the chromatic fringe concentrates in the two corners the light
  // crosses, one pair warm and one pair cool.
  float corner = abs(centered.x * centered.y) / max(halfSize.x * halfSize.y, 0.001);
  float prismBand = edgeLine * corner * uPrism;
  float warm = step(0.0, centered.x * centered.y);
  vec3 prismRgb = mix(uPrismB.rgb, uPrismA.rgb, warm);
  float prismAlpha = clamp(prismBand * 0.55, 0.0, 1.0);

  // Compose premultiplied, bottom to top: bevel, prism, rim.
  vec4 outColor = vec4(0.0);
  outColor = vec4(uBevelColor.rgb * bevelAlpha, bevelAlpha) + outColor * (1.0 - bevelAlpha);
  outColor = vec4(prismRgb * prismAlpha, prismAlpha) + outColor * (1.0 - prismAlpha);
  float rimA = rimIntensity * uRimColor.a;
  outColor = vec4(uRimColor.rgb * rimA, rimA) + outColor * (1.0 - rimA);
  outColor *= mask;

  fragColor = outColor;
}

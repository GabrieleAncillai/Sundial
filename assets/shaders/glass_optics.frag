#include <flutter/runtime_effect.glsl>

precision highp float;

// Paint-path shader: the optics of a liquid glass surface for a rounded
// rectangle — a directional specular rim, the soft sheen across the top edge
// and, for the Crystal preset, a faint prismatic fringe in the corners.
//
// The glass itself is the backdrop pass in `GlassSurface`; this shader only
// adds the light catching the edge, so it stays thin and crisp rather than
// painting a plastic bevel.

uniform vec2 uSize;       // surface size in logical pixels
uniform float uRadius;    // corner radius
uniform float uStroke;    // rim width, logical pixels
uniform float uPrism;     // prism strength 0..1
uniform vec4 uRim;        // specular rim, straight rgb + alpha
uniform vec4 uRimSoft;    // shadow-side rim, straight rgb + alpha
uniform vec4 uPrismA;     // straight rgb + alpha
uniform vec4 uPrismB;     // straight rgb + alpha

out vec4 fragColor;

float sdRoundedRect(vec2 coord, vec2 halfSize, float radius) {
  vec2 cornerCoord = abs(coord) - (halfSize - vec2(radius));
  float outside = length(max(cornerCoord, 0.0)) - radius;
  float inside = min(max(cornerCoord.x, cornerCoord.y), 0.0);
  return outside + inside;
}

void main() {
  vec2 p = FlutterFragCoord().xy;
  vec2 halfSize = uSize * 0.5;
  vec2 centered = p - halfSize;
  float radius = min(uRadius, min(halfSize.x, halfSize.y));
  float sd = sdRoundedRect(centered, halfSize, radius);
  float inside = -sd;
  if (sd > 1.0) {
    fragColor = vec4(0.0);
    return;
  }

  // Normalised position: 0 at the top, 1 at the bottom; slightly biased so
  // the light also favours the left edge.
  float topness = clamp(1.0 - (centered.y + halfSize.y) / uSize.y, 0.0, 1.0);
  float leftness = clamp(1.0 - (centered.x + halfSize.x) / uSize.x, 0.0, 1.0);
  float lit = clamp(topness * 0.78 + leftness * 0.22, 0.0, 1.0);

  // Crisp hairline rim, brightest at the top/left, softer at the bottom.
  float edgeBand = 1.0 - smoothstep(0.0, max(uStroke, 0.5), inside);
  float edgeMask = step(0.0, inside);
  vec4 rimCol = mix(uRimSoft, uRim, pow(lit, 1.15));

  // Soft sheen falling from the top edge into the glass.
  float band = clamp(1.0 - (centered.y + halfSize.y) / max(uSize.y * 0.42, 1.0), 0.0, 1.0);
  float sheenA = band * band * 0.30 * uRim.a;
  vec4 sheen = vec4(uRim.rgb * sheenA, sheenA) * edgeMask;

  // Prism: a chromatic fringe that lives in the corners.
  float corner = abs(centered.x * centered.y) / max(halfSize.x * halfSize.y, 1.0);
  float prismA = edgeBand * edgeMask * corner * uPrism * 0.7;
  vec3 prismRgb = mix(uPrismB.rgb, uPrismA.rgb, step(0.0, centered.x * centered.y));
  vec4 prism = vec4(prismRgb * prismA, prismA);

  // Rim on top.
  float rimA = edgeBand * edgeMask * rimCol.a;
  vec4 rim = vec4(rimCol.rgb * rimA, rimA);

  vec4 outColor = vec4(0.0);
  outColor = sheen + outColor * (1.0 - sheen.a);
  outColor = prism + outColor * (1.0 - prism.a);
  outColor = rim + outColor * (1.0 - rim.a);

  fragColor = outColor;
}

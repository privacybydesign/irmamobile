#version 460 core

// The tabs inside the floating tab bar's lifted lens, in the selected
// colour, bent as iOS bends them: adapted from liquid_glass_widgets (MIT),
// its lens_content_warp.frag (UIKit's liftedContentWarpWrapper: displacement
// -17.5 over an 11.2 bevel, ovalization 0.5; red/blue split 2.7 over 14).
//
// Applied with ImageFilter.shader to the selected-colour copy of the tabs. A
// sample d points in from the rim reads that copy at
//   p + n * displacement * (1 - sqrt(1 - t^2)),  t = clamp(1 - d / bevel)
// (eased a little at the rim), with n the outward rim normal bent halfway to
// the inscribed ellipse's. The displacement is negative: the rim band reads
// from further in, a mirrored, compressed copy, so an icon or label crossing
// the edge folds back. Red and blue are split across the outer band, over
// the lens' own colour, so a glyph fringes in colour. Masked to the lens.

#include <flutter/runtime_effect.glsl>

// Set by the engine: the size of the filtered texture, in pixels.
uniform vec2 u_size;
// The logical size that texture covers.
uniform vec2 u_logical;
// The lens' middle and half its size, in logical pixels.
uniform vec2 u_centre;
uniform vec2 u_half;
// How far the lens has lifted, 0 to 1.
uniform float u_shown;
// The colour behind the tabs in the lens.
uniform vec3 u_backdrop;

uniform sampler2D u_texture;

out vec4 frag_color;

const float kDisplacement = -17.5;
const float kBevel = 11.2;
const float kOvalization = 0.5;
const float kAberration = 2.7;
const float kAberrationBand = 14.0;

float lensSd(vec2 q, vec2 h) {
  float r = min(h.x, h.y);
  vec2 d = abs(q) - h + vec2(r);
  return length(max(d, vec2(0.0))) + min(max(d.x, d.y), 0.0) - r;
}

float lensDistance(vec2 q, vec2 h, out vec2 normal) {
  float r = min(h.x, h.y);
  vec2 d = abs(q) - h + vec2(r);
  float sd = length(max(d, vec2(0.0))) + min(max(d.x, d.y), 0.0) - r;
  vec2 s = vec2(q.x >= 0.0 ? 1.0 : -1.0, q.y >= 0.0 ? 1.0 : -1.0);
  vec2 rim;
  if (d.x > 0.0 && d.y > 0.0) {
    rim = normalize(d) * s;
  } else if (d.x > d.y) {
    rim = vec2(s.x, 0.0);
  } else {
    rim = vec2(0.0, s.y);
  }
  vec2 e = q / (h * h);
  float el = length(e);
  e = el > 1e-6 ? e / el : rim;
  vec2 n = mix(rim, e, kOvalization);
  float nl = length(n);
  normal = nl > 1e-6 ? n / nl : rim;
  return sd;
}

// The copy at q (points from the lens' middle), masked to the lens.
vec4 sampleAt(vec2 q, vec2 h, vec2 scale, float aa) {
  float mask = clamp(0.5 - lensSd(q, h) * aa, 0.0, 1.0);
  if (mask <= 0.0) return vec4(0.0);
  vec2 uv = (u_centre + q) * scale / u_size;
  return texture(u_texture, clamp(uv, vec2(0.0), vec2(1.0))) * mask;
}

void main() {
  vec2 scale = u_size / max(u_logical, vec2(1.0));
  float aa = 0.5 * (scale.x + scale.y);
  vec2 q = FlutterFragCoord().xy / scale - u_centre;
  vec2 h = max(u_half, vec2(0.5));

  vec2 n;
  float sd = lensDistance(q, h, n);
  float cover = clamp(0.5 - sd * aa, 0.0, 1.0);
  float d = max(-sd, 0.0);
  // Clear of the lens' hairline and rim light as it lifts.
  cover *= mix(1.0, smoothstep(0.65, 2.0, d), clamp(u_shown * 4.375, 0.0, 1.0));
  if (cover <= 0.0) {
    frag_color = vec4(0.0);
    return;
  }
  float t = clamp(1.0 - d / kBevel, 0.0, 1.0);
  float profile = (1.0198039 - sqrt(1.04 - t * t)) / 0.8198039;
  vec2 source = q + n * (kDisplacement * u_shown * profile);
  vec4 centre = sampleAt(source, h, scale, aa);
  vec4 c = centre;

  float amount = kAberration * u_shown
               * clamp(1.0 - d / kAberrationBand, 0.0, 1.0);
  if (amount > 0.001) {
    vec2 rel = q / h;
    vec2 dir = vec2(rel.y, rel.x);
    float dl = length(dir);
    dir = dl > 1e-4 ? dir / dl : vec2(0.0);
    vec2 step_ = dir * (amount * 0.85);
    vec3 colour = vec3(0.0);
    vec3 cov = vec3(0.0);
    for (int i = 0; i < 5; i++) {
      float s = float(i) * 0.5 - 1.0;
      vec3 w = max(vec3(0.0), vec3(1.0) - abs(vec3(s) - vec3(1.0, 0.0, -1.0)) / 1.2);
      vec4 tap = i == 2 ? centre : sampleAt(source + step_ * s, h, scale, aa);
      colour += tap.rgb * w;
      cov += vec3(tap.a) * w;
    }
    const vec3 inv = vec3(0.57142857, 0.4, 0.57142857);
    colour *= inv;
    cov *= inv;
    // On a light lens the missing channels are filled with its colour, so a
    // dark glyph fringes in colour rather than grey.
    float fill = smoothstep(0.25, 0.65, dot(u_backdrop, vec3(0.2126, 0.7152, 0.0722)));
    float most = max(cov.r, max(cov.g, cov.b));
    float mean = (cov.r + cov.g + cov.b) / 3.0;
    c = vec4(min(colour + (vec3(most) - cov) * u_backdrop * fill, vec3(1.0)),
             mix(mean, most, fill));
  }
  frag_color = c * cover;
}

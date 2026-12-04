#version 460 core

// The floating tab bar's lifted lens, as clear glass over what is behind it
// (a backdrop filter): the backdrop warp of iOS's tab bar lens, adapted from
// liquid_glass_widgets (MIT), its native lens in liquid_glass_render.frag
// (IndicatorLensOptics: displacement 9 over a 36 bevel, ovalization 0.5,
// red/blue split 2.7 over a 14 band, read from UIKit's _UILiquidLensView).
//
// A sample d points in from the rim reads the backdrop at
//   p + n * displacement * (1 - sqrt(1 - t^2)),  t = clamp(1 - d / bevel)
// along the rim's normal bent halfway to the inscribed ellipse's, so what is
// just outside the lens is pulled into its edge; samples pushed past the lens
// repeat its edge (they are held just inside it), smearing it along the rim.
// Then red and blue are split across the outer band, a hairline darkens the
// very edge (most at the sides), and the rim is lit in two lobes, at its top
// and bottom.
//
// Under Impeller a backdrop filter's input is the whole screen, and
// FlutterFragCoord is in the screen's pixels; so the lens comes in screen
// pixels too.

#include <flutter/runtime_effect.glsl>

// Set by the engine: the size of the input, in pixels.
uniform vec2 u_size;
// The lens' middle and half its size, in screen pixels.
uniform vec2 u_centre;
uniform vec2 u_half;
// Pixels to a point (the screen's pixel ratio, times any scale the lens is
// drawn at).
uniform float u_scale;
// How far the lens has lifted, 0 (no effect) to 1.
uniform float u_shown;
// A faint tint over the glass, not premultiplied.
uniform vec4 u_tint;
// The rim's light, and the hairline's colour, not premultiplied.
uniform vec4 u_light;
uniform vec4 u_line;

uniform sampler2D u_input;

out vec4 frag_color;

const float kDisplacement = 9.0;
const float kBevel = 36.0;
const float kOvalization = 0.5;
const float kAberration = 2.7;
const float kAberrationBand = 14.0;

// The stadium in points: the distance to its rim (negative inside), and the
// warp direction there.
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

// The backdrop at q (points from the lens' middle), held inside the lens.
vec4 sampleAt(vec2 q, vec2 h) {
  float r = min(h.x, h.y);
  vec2 seg = h - vec2(r);
  float inner = max(r - max(1.0, 2.0 / u_scale), 0.5);
  vec2 spine = clamp(q, -seg, seg);
  vec2 off = q - spine;
  float len = length(off);
  if (len > inner) q = spine + off * (inner / len);
  vec2 half_texel = 0.5 / u_size;
  vec2 uv = clamp((u_centre + q * u_scale) / u_size, half_texel,
                  vec2(1.0) - half_texel);
  return texture(u_input, uv);
}

void main() {
  vec2 p = FlutterFragCoord().xy;
  // In points, from the lens' middle.
  vec2 q = (p - u_centre) / u_scale;
  vec2 h = max(u_half / u_scale, vec2(1.0));

  vec2 n;
  float sd = lensDistance(q, h, n);
  // Covered: 1 inside, 0 outside, over a pixel at the rim.
  float cover = clamp(0.5 - sd * u_scale, 0.0, 1.0);
  if (cover <= 0.0) {
    frag_color = vec4(0.0);
    return;
  }
  float d = max(-sd, 0.0);
  float t = clamp(1.0 - d / kBevel, 0.0, 1.0);
  float profile = 1.0 - sqrt(max(0.0, 1.0 - t * t));
  vec2 base = q + n * (kDisplacement * u_shown * profile);

  vec4 green = sampleAt(base, h);
  vec3 c = green.rgb;
  float amount = kAberration * u_shown
               * clamp(1.0 - d / kAberrationBand, 0.0, 1.0);
  if (amount > 0.01) {
    // Five taps through the spectrum along the position's normalised (y, x).
    vec2 rel = q / h;
    vec2 dir = vec2(rel.y, rel.x);
    float dl = length(dir);
    dir = dl > 1e-4 ? dir / dl : vec2(0.0);
    vec2 step_ = dir * (amount * 0.65);
    vec3 sum = vec3(0.0);
    for (int i = 0; i < 5; i++) {
      float s = float(i) * 0.5 - 1.0;
      vec3 w = max(vec3(0.0), vec3(1.0) - abs(vec3(s) - vec3(1.0, 0.0, -1.0)) / 1.2);
      vec3 tap = i == 2 ? green.rgb : sampleAt(base + step_ * s, h).rgb;
      sum += tap * w;
    }
    c = sum * vec3(0.57142857, 0.4, 0.57142857);
  }
  c = mix(c, u_tint.rgb * green.a, u_tint.a * u_shown);

  float luma = clamp(dot(c, vec3(0.2126, 0.7152, 0.0722)), 0.0, 1.0);
  // Lit from above: how much the rim faces up (+1) or down (-1).
  float lit = -n.y;
  // The hairline: half a point on the very edge.
  float line = 1.0 - smoothstep(0.25, 0.67, d);
  // The rim light: a sharp core just inside the hairline and a soft tail a
  // few points into the body, in lobes at the top and bottom.
  float up = max(lit, 0.0);
  float down = max(-lit, 0.0);
  float lobe = 0.84 * up * up * up + 1.02 * down * down * down;
  float inset = max(0.0, d - 0.75) * 3.0;
  float glow = lobe * pow(1.0 - luma, 0.3)
             * (0.175 * exp(-inset / 1.5) + 0.055 * exp(-inset / 8.0))
             * 1.32 * (1.0 - line);
  c = mix(c, u_light.rgb, clamp(glow * u_light.a * u_shown, 0.0, 1.0));
  // Darkest across the light axis (the sides), weakest at its ends.
  float across = max(1.0 - lit * lit, 0.0);
  float shade = mix(0.35, 1.0, across * sqrt(across) * sqrt(sqrt(across)));
  c = mix(c, u_line.rgb, clamp(line * shade * u_line.a * u_shown, 0.0, 1.0));

  frag_color = vec4(clamp(c, 0.0, green.a), green.a) * cover;
}

import "dart:async";
import "dart:math";
import "dart:typed_data";
import "dart:ui" as ui;

import "package:flutter/painting.dart";
import "package:flutter_svg/flutter_svg.dart";

import "../../surfaces/base64_image.dart";

/// What the Yivi card needs to know about an issuer's logo to draw it: a
/// one-ink version for the small tile in the card's header, and whether the
/// logo brings its own background.
class LogoPictogram {
  /// The logo as a single ink: white, with the strength of the ink in the
  /// alpha channel, cropped to the figure. Tint it with the card's text
  /// colour. Null when no figure was found.
  final ui.Image? mask;

  /// Whether too little of the logo is left at the size of the header tile
  /// (see [analyseLogo]); the tile then shows the issuer's initial.
  final bool tooSmallToRead;

  /// The background the logo brings itself (an opaque logo, or a
  /// see-through one that is a filled panel); null for a see-through logo.
  final Color? ground;

  const LogoPictogram({
    required this.mask,
    required this.tooSmallToRead,
    required this.ground,
  });
}

/// The pictogram of the logo with this [base64], when it was worked out
/// before; null when not (yet) or when the logo cannot be read.
LogoPictogram? cachedLogoPictogram(String base64) => _done[base64];

/// Works out the pictogram of a logo, once per logo. Completes with null for
/// a logo that cannot be read.
Future<LogoPictogram?> logoPictogram(String base64, {String? mimeType}) =>
    _pending.putIfAbsent(base64, () async {
      final result = await _make(base64, mimeType);
      if (result != null) {
        _done[base64] = result;
        if (_done.length > _limit) _done.remove(_done.keys.first);
      }
      if (_pending.length > _limit) _pending.remove(_pending.keys.first);
      return result;
    });

const _limit = 256;
final _done = <String, LogoPictogram>{};
final _pending = <String, Future<LogoPictogram?>>{};

/// How large the pictogram is drawn, in the tile on a card's header.
const double logoPictogramSize = 21;

/// The longest side the logo is analysed at: enough for [logoPictogramSize].
const _side = 128;

Future<LogoPictogram?> _make(String base64, String? mimeType) async {
  try {
    final bytes = decodeBase64Cached(base64.trim());
    if (bytes.isEmpty) return null;
    final image = isSvgImage(bytes, mimeType: mimeType)
        ? await _svg(bytes)
        : await _bitmap(bytes);
    if (image == null) return null;
    final data = await image.toByteData(
      format: ui.ImageByteFormat.rawStraightRgba,
    );
    final width = image.width, height = image.height;
    image.dispose();
    if (data == null) return null;
    final analysis = analyseLogo(data.buffer.asUint8List(), width, height);
    return LogoPictogram(
      mask: analysis.mask == null
          ? null
          : await _maskImage(
              analysis.mask!,
              analysis.maskWidth,
              analysis.maskHeight,
            ),
      tooSmallToRead: analysis.tooSmallToRead,
      ground: analysis.ground,
    );
  } catch (_) {
    // A logo that cannot be decoded gets no pictogram, like no logo.
    return null;
  }
}

Future<ui.Image?> _bitmap(Uint8List bytes) async {
  final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
  final descriptor = await ui.ImageDescriptor.encoded(buffer);
  final scale = _side / max(descriptor.width, descriptor.height);
  final codec = await descriptor.instantiateCodec(
    targetWidth: max(1, (descriptor.width * scale).round()),
    targetHeight: max(1, (descriptor.height * scale).round()),
  );
  final frame = await codec.getNextFrame();
  codec.dispose();
  descriptor.dispose();
  buffer.dispose();
  return frame.image;
}

Future<ui.Image?> _svg(Uint8List bytes) async {
  if (bytes.length > maxSvgBytes) return null;
  final info = await vg.loadPicture(SvgBytesLoader(bytes), null);
  final size = info.size;
  if (size.isEmpty) {
    info.picture.dispose();
    return null;
  }
  final scale = _side / max(size.width, size.height);
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder)
    ..scale(scale)
    ..drawPicture(info.picture);
  final picture = recorder.endRecording();
  final image = await picture.toImage(
    max(1, (size.width * scale).round()),
    max(1, (size.height * scale).round()),
  );
  picture.dispose();
  info.picture.dispose();
  return image;
}

Future<ui.Image> _maskImage(Uint8List alpha, int width, int height) {
  // White, premultiplied: every channel is the alpha.
  final pixels = Uint8List(width * height * 4);
  for (var i = 0; i < alpha.length; i++) {
    final a = alpha[i];
    pixels[i * 4] = a;
    pixels[i * 4 + 1] = a;
    pixels[i * 4 + 2] = a;
    pixels[i * 4 + 3] = a;
  }
  final done = Completer<ui.Image>();
  ui.decodeImageFromPixels(
    pixels,
    width,
    height,
    ui.PixelFormat.rgba8888,
    done.complete,
  );
  return done.future;
}

/// The result of [analyseLogo].
typedef LogoAnalysis = ({
  /// The strength of the ink per pixel (0–255), cropped to the figure; null
  /// when no figure was found.
  Uint8List? mask,
  int maskWidth,
  int maskHeight,
  bool tooSmallToRead,
  Color? ground,
});

/// The widest figure, as width over height, that still reads in the tile.
const _widest = 1.8;

/// The share of a figure's ink that may blur away at the size of the tile.
const _finest = 0.5;

/// Turns a logo into a one-ink pictogram. [rgba] holds [width] × [height]
/// pixels, four bytes each, alpha not premultiplied.
///
/// 1. The ground: the logo is see-through around its edge, or the ground is
///    the colour along its edge. A see-through logo that is one filled panel
///    in one colour has that colour as its ground.
/// 2. The figure: everything that is not ground.
/// 3. The ink: a figure in one tone is solid; in a figure with more tones a
///    pixel gets more ink the more its lightness differs from the ground.
///
/// The pictogram is too small to read when the figure is wider than
/// [_widest], when more than [_finest] of its ink blurs away at [logoPictogramSize],
/// or when it is nearly empty or nearly full.
LogoAnalysis analyseLogo(Uint8List rgba, int width, int height) {
  final count = width * height;
  int r(int i) => rgba[i * 4];
  int g(int i) => rgba[i * 4 + 1];
  int b(int i) => rgba[i * 4 + 2];
  int a(int i) => rgba[i * 4 + 3];
  const none = (
    mask: null,
    maskWidth: 0,
    maskHeight: 0,
    tooSmallToRead: true,
    ground: null,
  );
  if (count == 0 || rgba.length < count * 4) return none;

  // 1. The ground.
  final edge = <int>[
    for (var y = 0; y < height; y++)
      for (var x = 0; x < width; x++)
        if (x < 2 || y < 2 || x >= width - 2 || y >= height - 2) y * width + x,
  ];
  var clear = edge.where((i) => a(i) < 32).length / edge.length > 0.4;
  (int, int, int)? ground;
  if (clear) {
    final buckets = <int, int>{};
    final visible = <int>[];
    for (var i = 0; i < count; i++) {
      if (a(i) < 128) continue;
      visible.add(i);
      final key = (r(i) >> 4) << 8 | (g(i) >> 4) << 4 | (b(i) >> 4);
      buckets[key] = (buckets[key] ?? 0) + 1;
    }
    if (visible.isNotEmpty) {
      final box = _boundsOf(visible, width);
      final most = buckets.entries.reduce((p, q) => p.value >= q.value ? p : q);
      final filled = visible.length / (box.width * box.height);
      if (filled > 0.9 && most.value / visible.length > 0.5) {
        clear = false;
        ground = (
          (most.key >> 8) * 16 + 8,
          (most.key >> 4 & 15) * 16 + 8,
          (most.key & 15) * 16 + 8,
        );
      }
    }
  } else {
    final solid = edge.where((i) => a(i) >= 32).toList();
    int median(int Function(int) channel) {
      final values = solid.map(channel).toList()..sort();
      return values[values.length ~/ 2];
    }

    ground = (median(r), median(g), median(b));
  }

  // 2. The figure.
  final figure = Float32List(count);
  for (var i = 0; i < count; i++) {
    final alpha = a(i) / 255;
    if (ground == null) {
      figure[i] = alpha;
    } else {
      final dr = r(i) - ground.$1, dg = g(i) - ground.$2, db = b(i) - ground.$3;
      final distance = sqrt(dr * dr + dg * dg + db * db);
      figure[i] = ((distance - 28) / 40).clamp(0.0, 1.0) * alpha;
    }
  }
  final inside = [
    for (var i = 0; i < count; i++)
      if (figure[i] > 0.5) i,
  ];
  final groundColor = ground == null
      ? null
      : Color.fromARGB(255, ground.$1, ground.$2, ground.$3);
  if (inside.isEmpty) {
    return (
      mask: null,
      maskWidth: 0,
      maskHeight: 0,
      tooSmallToRead: true,
      ground: groundColor,
    );
  }

  // 3. The ink.
  double lightness(int i) => _lightness(r(i), g(i), b(i));
  final tones = inside.map(lightness).toList()..sort();
  final low = tones[(tones.length * 0.05).floor()];
  final high = tones[min(tones.length - 1, (tones.length * 0.95).floor())];
  final ink = Float32List(count);
  if (high - low > 0.3) {
    final mean = tones.reduce((p, q) => p + q) / tones.length;
    final from = ground == null
        // A light logo is made for a dark card, and the other way round.
        ? (mean > 0.6 ? 0.0 : 1.0)
        : _lightness(ground.$1, ground.$2, ground.$3);
    final far = max((low - from).abs(), (high - from).abs());
    for (var i = 0; i < count; i++) {
      ink[i] =
          figure[i] * (0.3 + 0.7 * min(1.0, (lightness(i) - from).abs() / far));
    }
  } else {
    ink.setAll(0, figure);
  }

  final (:left, :top, width: w, height: h) = _boundsOf(inside, width);
  final mask = Uint8List(w * h);
  var total = 0.0;
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final value = ink[(top + y) * width + left + x];
      total += value;
      mask[y * w + x] = (value * 255).round();
    }
  }
  final cover = total / (w * h);

  // How it holds up in the tile: shrunk to its size there, the share of the inked
  // pixels that are neither ink nor empty.
  final scale = logoPictogramSize / max(w, h);
  final int sw = max(1, (w * scale).round());
  final int sh = max(1, (h * scale).round());
  final sum = Float32List(sw * sh), samples = Int32List(sw * sh);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final int cell =
          min<int>(sh - 1, (y * scale).floor()) * sw +
          min<int>(sw - 1, (x * scale).floor());
      if (mask[y * w + x] > 51) sum[cell]++;
      samples[cell]++;
    }
  }
  var inked = 0, blurred = 0;
  for (var i = 0; i < sum.length; i++) {
    if (samples[i] == 0) continue;
    final value = sum[i] / samples[i];
    if (value > 0.12) {
      inked++;
      if (value < 0.72) blurred++;
    }
  }
  final tooFine = inked == 0 || blurred / inked > _finest;

  return (
    mask: mask,
    maskWidth: w,
    maskHeight: h,
    tooSmallToRead: w / h > _widest || tooFine || cover > 0.88 || cover < 0.03,
    ground: groundColor,
  );
}

/// How light a colour is to the eye, from 0 to 1 (Rec. 709).
double _lightness(int r, int g, int b) =>
    (0.2126 * r + 0.7152 * g + 0.0722 * b) / 255;

/// The box around [pixels] (at least one), indices in a picture [rowWidth]
/// wide.
({int left, int top, int width, int height}) _boundsOf(
  List<int> pixels,
  int rowWidth,
) {
  var left = rowWidth, right = -1, top = pixels.first ~/ rowWidth, bottom = -1;
  for (final i in pixels) {
    final x = i % rowWidth, y = i ~/ rowWidth;
    left = min(left, x);
    right = max(right, x);
    top = min(top, y);
    bottom = max(bottom, y);
  }
  return (
    left: left,
    top: top,
    width: right - left + 1,
    height: bottom - top + 1,
  );
}

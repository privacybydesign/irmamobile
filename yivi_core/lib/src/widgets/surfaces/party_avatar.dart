import "dart:async";
import "dart:io";
import "dart:typed_data";

import "package:flutter_svg/flutter_svg.dart";
import "package:material_ui/material_ui.dart";

import "../../../package_name.dart";
import "../../models/credential.dart" show LogoImage;
import "../../theme/yivi_palette.dart";
import "avatar.dart";
import "base64_image.dart";

/// The deep colours of a party without a logo: one per name, so the same
/// party always gets the same colour and parties are told apart.
const _fills = [
  Color(0xFF2F5D8A),
  Color(0xFF7A1F2E),
  Color(0xFF3D6B4F),
  Color(0xFF6B4E8A),
  Color(0xFF8A5A2F),
];

/// The fill behind [name]'s initial, the same wherever the party shows (its
/// name may have non-breaking hyphens in one place and plain ones in another).
Color partyInitialFill(String name) {
  final key = name.trim().replaceAll("‑", "-");
  return _fills[key.codeUnits.fold(0, (a, c) => a + c) % _fills.length];
}

/// The first letter of a party without a logo, white, for a [size] disc or
/// tile in [partyInitialFill]; or in [color].
class PartyInitial extends StatelessWidget {
  final String name;
  final double size;
  final Color color;

  const PartyInitial({
    super.key,
    required this.name,
    required this.size,
    this.color = Colors.white,
  });

  @override
  Widget build(BuildContext context) {
    final trimmed = name.trim();
    return Text(
      trimmed.isEmpty ? "?" : trimmed.characters.first.toUpperCase(),
      style: TextStyle(
        package: packageName,
        fontFamily: "Alexandria",
        fontWeight: FontWeight.w700,
        fontSize: size * 0.44,
        height: 1,
        color: color,
      ),
    );
  }
}

/// Our own drawing of a scheme issuer's logo, for the issuers whose
/// logo.png (in the signed scheme, so not ours to change) reads poorly in a
/// circle: by the issuer's directory in the scheme, `<scheme>/<issuer>`.
const _builtInIssuerLogos = {
  "pbdf/pbdf": "pbdf.svg",
  "pbdf/gemeente": "gemeente.svg",
};

/// The asset of our drawing of the logo at [imagePath], if we have one.
String? builtInIssuerLogo(String? imagePath) {
  if (imagePath == null) return null;
  final parts = imagePath.replaceAll(r"\", "/").split("/");
  if (parts.length < 3 || parts.last != "logo.png") return null;
  final dir = "${parts[parts.length - 3]}/${parts[parts.length - 2]}";
  final name = _builtInIssuerLogos[dir];
  return name == null ? null : yiviAsset("ui/issuers/$name");
}

/// The logo path of the issuer of the card type [credentialId]
/// (`<scheme>.<issuer>.<card>`) when we have our own drawing of that
/// issuer's logo ([builtInIssuerLogo] then finds it), else null: for where
/// only the card type is known (the activity log).
String? builtInIssuerLogoPathOf(String credentialId) {
  final parts = credentialId.split(".");
  if (parts.length < 3) return null;
  final dir = "${parts[0]}/${parts[1]}";
  return _builtInIssuerLogos.containsKey(dir) ? "$dir/logo.png" : null;
}

/// A party's logo as a circle: the share screen's requestor, the other
/// party in Activity. Without a logo its initial on [partyInitialFill]. A
/// logo has a thin ring, so a logo on white still reads as a circle on a
/// white card.
class PartyAvatar extends StatelessWidget {
  final String name;
  final LogoImage? image;
  final String? imagePath;
  final double size;

  /// Without a logo, a pale tint of the party's colour with the initial in
  /// that colour, instead of a deep disc with a white initial: quiet, in a
  /// list of many (Activity).
  final bool pale;

  const PartyAvatar({
    super.key,
    required this.name,
    required this.size,
    this.image,
    this.imagePath,
    this.pale = false,
  });

  @override
  Widget build(BuildContext context) {
    final image = this.image;
    if (builtInIssuerLogo(imagePath) case final asset?) {
      return ClipOval(
        child: SvgPicture.asset(
          asset,
          width: size,
          height: size,
          semanticsLabel: name,
        ),
      );
    }
    if (image == null && imagePath == null) {
      final fill = partyInitialFill(name);
      final dark = YiviPalette.of(context).isDark;
      return Semantics(
        label: name,
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: pale ? fill.withValues(alpha: dark ? 0.45 : 0.14) : fill,
            shape: BoxShape.circle,
          ),
          child: ExcludeSemantics(
            child: PartyInitial(
              name: name,
              size: size,
              color: !pale
                  ? Colors.white
                  : dark
                  ? Color.lerp(fill, Colors.white, 0.6)!
                  : fill,
            ),
          ),
        ),
      );
    }
    final palette = YiviPalette.of(context);
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: ShapeDecoration(
        shape: CircleBorder(
          side: BorderSide(
            color: palette.text.withValues(alpha: 0.12),
            width: (size / 60).clamp(0.75, 1.5),
          ),
        ),
      ),
      child: _Logo(name: name, image: image, imagePath: imagePath, size: size),
    );
  }
}

/// Width over height of the logos whose shape is known, by their base64 or
/// file path: a logo shown again (the hero to the issuer's page) is drawn
/// right away the way it was.
final _aspects = <String, double>{};

/// Whether a logo of [aspect] fills the circle: about square. A wider or
/// taller one (a word mark) would lose its ends, so it fits inside instead.
bool _fillsCircle(double? aspect) =>
    aspect != null && aspect >= 0.8 && aspect <= 1.25;

/// A party's logo in its circle, on white: an about square logo covers the
/// whole circle, edge to edge; any other shape, or one whose shape is not
/// known yet, is drawn whole inside it with a little room.
class _Logo extends StatefulWidget {
  final String name;
  final LogoImage? image;
  final String? imagePath;
  final double size;

  const _Logo({
    required this.name,
    required this.image,
    required this.imagePath,
    required this.size,
  });

  @override
  State<_Logo> createState() => _LogoState();
}

class _LogoState extends State<_Logo> {
  String get _key => widget.image?.base64 ?? widget.imagePath!;

  @override
  void initState() {
    super.initState();
    _learnShape();
  }

  @override
  void didUpdateWidget(_Logo old) {
    super.didUpdateWidget(old);
    if (old.image?.base64 != widget.image?.base64 ||
        old.imagePath != widget.imagePath) {
      _learnShape();
    }
  }

  Future<void> _learnShape() async {
    final key = _key;
    if (_aspects.containsKey(key)) return;
    final aspect = await _measure();
    if (aspect == null || !aspect.isFinite || aspect <= 0) return;
    _aspects[key] = aspect;
    if (mounted && _key == key) setState(() {});
  }

  /// Width over height of the logo, or null when it cannot be read.
  Future<double?> _measure() async {
    final image = widget.image;
    if (image != null) {
      final Uint8List bytes;
      try {
        bytes = decodeBase64Cached(image.base64.trim());
      } on FormatException {
        return null;
      }
      if (bytes.isEmpty) return null;
      if (isSvgImage(bytes, mimeType: image.mimeType)) {
        if (bytes.length > maxSvgBytes) return null;
        try {
          final info = await vg.loadPicture(SvgBytesLoader(bytes), null);
          info.picture.dispose();
          return info.size.width / info.size.height;
        } catch (_) {
          return null;
        }
      }
      // The same provider the logo is drawn with: decoded once.
      return _bitmapAspect(MemoryImage(bytes));
    }
    final file = File(widget.imagePath!);
    if (!file.existsSync()) return null;
    return _bitmapAspect(FileImage(file));
  }

  static Future<double?> _bitmapAspect(ImageProvider provider) {
    final done = Completer<double?>();
    final stream = provider.resolve(ImageConfiguration.empty);
    late final ImageStreamListener listener;
    listener = ImageStreamListener(
      (info, _) {
        final aspect = info.image.width / info.image.height;
        info.dispose();
        stream.removeListener(listener);
        if (!done.isCompleted) done.complete(aspect);
      },
      onError: (_, _) {
        stream.removeListener(listener);
        if (!done.isCompleted) done.complete(null);
      },
    );
    stream.addListener(listener);
    return done.future;
  }

  @override
  Widget build(BuildContext context) {
    final image = widget.image;
    final size = widget.size;
    final fill = _fillsCircle(_aspects[_key]);
    final fit = fill ? BoxFit.cover : BoxFit.contain;
    return Avatar(
      size: size,
      logoFit: fit,
      logoPadding: fill ? 0 : size * 0.08,
      logoBackground: Colors.white,
      logoImage: image == null
          ? null
          : Base64Image(
              base64: image.base64,
              mimeType: image.mimeType,
              fit: fit,
            ),
      logoPath: image == null ? widget.imagePath : null,
      logoSemanticsLabel: widget.name,
      initials: widget.name.isEmpty ? "?" : widget.name.characters.first,
    );
  }
}

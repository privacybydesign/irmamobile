part of "home_navigation.dart";

/// The glass of the floating tab bar's capsule and the rail: what is behind
/// it blurred and a little more saturated.
final _glassFilter = ui.ImageFilter.compose(
  outer: _FloatingTabBarState._saturate(1.6),
  inner: ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16, tileMode: TileMode.clamp),
);

/// The shadow of the floating tab bar's capsule (and the rail's), only
/// outside it: the
/// capsule is glass, and its own shadow under it would grey it.
class _CapsuleShadowPainter extends CustomPainter {
  final BoxShadow shadow;

  const _CapsuleShadowPainter(this.shadow);

  @override
  void paint(Canvas canvas, Size size) {
    final shape = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(size.shortestSide / 2),
    );
    canvas.save();
    canvas.clipPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect((Offset.zero & size).inflate(64))
        ..addRRect(shape),
    );
    canvas.drawRRect(shape.shift(shadow.offset), shadow.toPaint());
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CapsuleShadowPainter old) => old.shadow != shadow;
}

/// The floating tab bar's capsule: a fill that lets the blurred page
/// through ([solid]: not), a light rim along its top (where the palette has
/// one), and a hairline round it.
class _CapsulePainter extends CustomPainter {
  final YiviPalette palette;
  final bool solid;

  const _CapsulePainter(this.palette, {this.solid = false});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final shape = RRect.fromRectAndRadius(
      rect,
      Radius.circular(size.shortestSide / 2),
    );
    canvas.drawRRect(
      shape,
      Paint()
        ..color = solid ? palette.tabBar.withValues(alpha: 1) : palette.tabBar,
    );
    canvas.save();
    canvas.clipRRect(shape);
    if (palette.tabBarRim.a > 0) {
      canvas.drawPath(
        _crescent(shape, const Offset(0, 1)),
        Paint()..color = palette.tabBarRim,
      );
    }
    canvas.restore();
    canvas.drawRRect(
      shape.deflate(0.5),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = palette.tabBarEdge,
    );
  }

  @override
  bool shouldRepaint(_CapsulePainter old) =>
      old.palette != palette || old.solid != solid;
}

/// The lifted lens' shadows, faded in with it ([shown]), as iOS's (from
/// liquid_glass_widgets (MIT), `LensInnerShadowPainter`: 7 down, blurred 3):
/// one outside it, and a soft shade inside along its top. Where the shader
/// lights its rim, nothing more; without it ([rim]) a gleam at its top, a bright line along it,
/// fainter lines along its bottom and sides, and a fine rim.
class _LensPainter extends CustomPainter {
  final YiviPalette palette;
  final double shown;
  final bool rim;

  const _LensPainter(this.palette, this.shown, {required this.rim});

  Color _faded(Color color) => color.withValues(alpha: color.a * shown);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final shape = RRect.fromRectAndRadius(
      rect,
      Radius.circular(size.shortestSide / 2),
    );
    const drop = Offset(0, 7);
    final shadow = Paint()
      ..color = _faded(
        palette.glassShadow.withValues(alpha: palette.glassShadow.a * 0.6),
      )
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.5);
    final around = rect.inflate(32);
    canvas.save();
    canvas.clipPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(around)
        ..addRRect(shape),
    );
    canvas.drawRRect(shape.shift(drop), shadow);
    canvas.restore();
    // Inside, clear of its rim.
    canvas.save();
    canvas.clipRRect(shape.deflate(1.25));
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(around)
        ..addRRect(shape.shift(drop)),
      shadow,
    );
    canvas.restore();
    if (!rim) return;

    canvas.save();
    canvas.clipRRect(shape);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            _faded(palette.tabLensGloss),
            Colors.white.withValues(alpha: 0),
          ],
          stops: const [0, 0.12],
        ).createShader(rect),
    );
    final low = Paint()..color = _faded(palette.tabLensGlossLow);
    canvas.drawPath(
      _crescent(shape, const Offset(0, 1)),
      Paint()..color = _faded(palette.tabLensGlossRim),
    );
    canvas.drawPath(_crescent(shape, const Offset(0, -1)), low);
    canvas.drawPath(_crescent(shape, const Offset(1, 0)), low);
    canvas.drawPath(_crescent(shape, const Offset(-1, 0)), low);
    canvas.restore();
    canvas.drawRRect(
      shape.deflate(0.5),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = _faded(palette.tabLensRim),
    );
  }

  @override
  bool shouldRepaint(_LensPainter old) =>
      old.palette != palette || old.shown != shown || old.rim != rim;
}

/// What an inset shadow without blur, moved by [offset], shows of [shape]:
/// the part the shape moved that way leaves uncovered, a thin crescent
/// along the edge it moved away from.
Path _crescent(RRect shape, Offset offset) => Path.combine(
  PathOperation.difference,
  Path()..addRRect(shape),
  Path()..addRRect(shape.shift(offset)),
);

/// The lens, a stadium filling [lens] (in the clip's box); with [inverse]
/// all but the lens.
class _LensClip extends CustomClipper<Path> {
  final Rect? lens;
  final bool inverse;

  const _LensClip(this.lens, {this.inverse = false});

  @override
  Path getClip(Size size) {
    final lens = this.lens;
    if (lens == null) return Path()..addRect(Offset.zero & size);
    final shape = Path()
      ..addRRect(
        RRect.fromRectAndRadius(lens, Radius.circular(lens.shortestSide / 2)),
      );
    if (!inverse) return shape;
    // Larger than the box: a tab's dot may reach past it.
    return Path()
      ..fillType = PathFillType.evenOdd
      ..addRect((Offset.zero & size).inflate(50))
      ..addPath(shape, Offset.zero);
  }

  @override
  bool shouldReclip(_LensClip old) =>
      old.lens != lens || old.inverse != inverse;
}

/// A [ClipPath] for painting only: what is clipped away still takes its
/// hits (the tabs under the lens stay tappable for tests and assistive
/// technology).
class _PaintClip extends ClipPath {
  const _PaintClip({required CustomClipper<Path> super.clipper, super.child});

  @override
  RenderClipPath createRenderObject(BuildContext context) =>
      _RenderPaintClip(clipper: clipper);
}

class _RenderPaintClip extends RenderClipPath {
  _RenderPaintClip({super.clipper});

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!size.contains(position)) return false;
    if (hitTestChildren(result, position: position) || hitTestSelf(position)) {
      result.add(BoxHitTestEntry(this, position));
      return true;
    }
    return false;
  }
}

/// The tabs under the lens ([child], laid out over the whole box), clipped
/// to the lens, a stadium filling [lens]; as it lifts ([shown]) bent by
/// [program] (`shaders/tab_lens_content.frag`), folded back at its rim with
/// colour fringes over [backdrop]. Without it, only clipped. Adapted from
/// liquid_glass_widgets (MIT), its `LensContentWarp`.
class _LensContent extends StatelessWidget {
  final ui.FragmentProgram? program;
  final Rect lens;
  final double shown;
  final Color backdrop;
  final Widget child;

  const _LensContent({
    required this.program,
    required this.lens,
    required this.shown,
    required this.backdrop,
    required this.child,
  });

  static final _identity = ui.ImageFilter.matrix(Matrix4.identity().storage);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        final program = this.program;
        final bending = program != null && shown > 0.001 && !size.isEmpty;
        final ui.ImageFilter filter;
        if (bending) {
          final shader = program.fragmentShader()
            ..setFloat(2, size.width)
            ..setFloat(3, size.height)
            ..setFloat(4, lens.center.dx)
            ..setFloat(5, lens.center.dy)
            ..setFloat(6, lens.width / 2)
            ..setFloat(7, lens.height / 2)
            ..setFloat(8, shown)
            ..setFloat(9, backdrop.r)
            ..setFloat(10, backdrop.g)
            ..setFloat(11, backdrop.b);
          filter = ui.ImageFilter.shader(shader);
        } else {
          filter = _identity;
        }
        // Bending, the shader masks to the lens and needs the whole box: it
        // maps the texture back to the box, so a near-clear fill keeps the
        // texture from shrinking to the glyphs.
        return ClipPath(
          clipBehavior: bending ? Clip.none : Clip.antiAlias,
          clipper: _LensClip(bending ? null : lens),
          child: ImageFiltered(
            enabled: bending,
            imageFilter: filter,
            child: ClipRect(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  bending
                      ? const ColoredBox(color: Color(0x01000000))
                      : const SizedBox.shrink(),
                  child,
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The lens' glass ([program], `shaders/tab_drop.frag`) as a backdrop
/// filter over its box, the lens [inset] in from its edges: what is behind
/// it bent outwards near its rim, with colour fringes, a faint [tint], its
/// rim lit in [light] and edged in [line]. The shader works in the screen's
/// pixels, so the lens is handed to it there, as painted (with any scale it
/// is drawn at).
class _DropGlass extends LeafRenderObjectWidget {
  final ui.FragmentProgram program;
  final double inset;
  final double shown;
  final Color tint;
  final Color light;
  final Color line;

  const _DropGlass({
    required this.program,
    required this.inset,
    required this.shown,
    required this.tint,
    required this.light,
    required this.line,
  });

  @override
  _RenderDropGlass createRenderObject(BuildContext context) =>
      _RenderDropGlass(program, inset, shown, tint, light, line)
        ..ratio = MediaQuery.devicePixelRatioOf(context);

  @override
  void updateRenderObject(BuildContext context, _RenderDropGlass glass) {
    glass
      ..program = program
      ..inset = inset
      ..shown = shown
      ..tint = tint
      ..light = light
      ..line = line
      ..ratio = MediaQuery.devicePixelRatioOf(context);
  }
}

class _RenderDropGlass extends RenderBox {
  _RenderDropGlass(
    this._program,
    this._inset,
    this._shown,
    this._tint,
    this._light,
    this._line,
  );

  ui.FragmentProgram _program;
  set program(ui.FragmentProgram value) {
    if (value == _program) return;
    _program = value;
    markNeedsPaint();
  }

  double _inset;
  set inset(double value) {
    if (value == _inset) return;
    _inset = value;
    markNeedsPaint();
  }

  double _shown;
  set shown(double value) {
    if (value == _shown) return;
    _shown = value;
    markNeedsPaint();
  }

  Color _tint;
  set tint(Color value) {
    if (value == _tint) return;
    _tint = value;
    markNeedsPaint();
  }

  Color _light;
  set light(Color value) {
    if (value == _light) return;
    _light = value;
    markNeedsPaint();
  }

  Color _line;
  set line(Color value) {
    if (value == _line) return;
    _line = value;
    markNeedsPaint();
  }

  double _ratio = 1;
  set ratio(double value) {
    if (value == _ratio) return;
    _ratio = value;
    markNeedsPaint();
  }

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  BackdropFilterLayer? get layer => super.layer as BackdropFilterLayer?;

  @override
  void paint(PaintingContext context, Offset offset) {
    // The lens' corners on the screen, in pixels.
    final toScreen = getTransformTo(null);
    final a =
        MatrixUtils.transformPoint(toScreen, Offset(_inset, _inset)) * _ratio;
    final b =
        MatrixUtils.transformPoint(
          toScreen,
          Offset(size.width - _inset, size.height - _inset),
        ) *
        _ratio;
    final width = size.width - 2 * _inset;
    final scale = width > 0 ? (b.dx - a.dx) / width : _ratio;
    final shader = _program.fragmentShader()
      ..setFloat(2, (a.dx + b.dx) / 2)
      ..setFloat(3, (a.dy + b.dy) / 2)
      ..setFloat(4, (b.dx - a.dx) / 2)
      ..setFloat(5, (b.dy - a.dy) / 2)
      ..setFloat(6, scale)
      ..setFloat(7, _shown);
    var i = 8;
    for (final color in [_tint, _light, _line]) {
      shader
        ..setFloat(i++, color.r)
        ..setFloat(i++, color.g)
        ..setFloat(i++, color.b)
        ..setFloat(i++, color.a);
    }
    layer ??= BackdropFilterLayer();
    layer!.filter = ui.ImageFilter.shader(shader);
    context.pushLayer(layer!, (context, offset) {}, offset);
  }
}

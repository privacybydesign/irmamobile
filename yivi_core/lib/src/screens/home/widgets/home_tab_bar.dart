part of "home_navigation.dart";

/// The tab bar of a phone held upright: on iOS a capsule floating over the
/// content with the four tabs, and the round Scan QR button on its own beside
/// it ([_FloatingTabBar]); on Android a bar docked to the bottom, under the
/// system's buttons or gesture handle, with the four tabs, a divider, and
/// the Scan QR button at its right end.
class HomeTabBar extends StatefulWidget {
  final HomeTab selectedTab;
  final ValueChanged<HomeTab> onChangeTab;
  final bool docked;

  const HomeTabBar({
    super.key,
    required this.selectedTab,
    required this.onChangeTab,
    required this.docked,
  });

  /// The floating capsule's height, and the Scan button's beside it.
  static const double floatingHeight = 62;

  /// The docked bar's height above the system's inset.
  static const double dockedHeight = 66;

  @override
  State<HomeTabBar> createState() => _HomeTabBarState();
}

class _HomeTabBarState extends State<HomeTabBar> {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Off once a page covers home, on again as it goes; a menu or a sheet
    // over home leaves it on (a sheet has the band in its own colour).
    final shown = widget.docked && TickerMode.valuesOf(context).enabled;
    HomeNavigation._report(this, shown: shown);
  }

  @override
  void dispose() {
    HomeNavigation._report(this, shown: false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.docked) {
      return _FloatingTabBar(
        selectedTab: widget.selectedTab,
        onChangeTab: widget.onChangeTab,
      );
    }
    final palette = YiviPalette.of(context);
    final padding = MediaQuery.viewPaddingOf(context);
    return Container(
      height: HomeTabBar.dockedHeight + padding.bottom,
      // The Scan button 16 in from the edge, as the page's content.
      padding: EdgeInsets.only(
        left: padding.left + 4,
        right: padding.right + 16,
        bottom: padding.bottom,
      ),
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(top: BorderSide(color: palette.divider)),
      ),
      child: Row(
        children: [
          Expanded(
            child: _TabRow(
              selectedTab: widget.selectedTab,
              onChangeTab: widget.onChangeTab,
            ),
          ),
          const SizedBox(width: YiviSpace.x8),
          const HomeScanButton(),
        ],
      ),
    );
  }
}

/// The docked bar's four tabs side by side, each taking its own taps, with
/// the selected one's line on the bar's top edge, sliding to the tab picked.
class _TabRow extends StatelessWidget {
  final HomeTab selectedTab;
  final ValueChanged<HomeTab> onChangeTab;

  const _TabRow({required this.selectedTab, required this.onChangeTab});

  static const _lineWidth = 28.0;

  @override
  Widget build(BuildContext context) {
    final count = homeTabs.length;
    final index = homeTabs.indexWhere((t) => t.$1 == selectedTab);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    // The place of the selected tab, counted from the left.
    final place = rtl ? count - 1 - index : index;
    return LayoutBuilder(
      builder: (context, constraints) {
        final tabWidth = constraints.maxWidth / count;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Row(
              children: [
                for (final (tab, labelKey, activeIcon, icon) in homeTabs)
                  Expanded(
                    child: _Tab(
                      key: Key("nav_button_${tab.name}"),
                      label: context.tr(labelKey),
                      icon: tab == selectedTab ? activeIcon : icon,
                      selected: tab == selectedTab,
                      dot: tabDotOf(tab),
                      onTap: () => onChangeTab(tab),
                    ),
                  ),
              ],
            ),
            AnimatedPositioned(
              duration: HomeNavigation._slide(context),
              curve: YiviMotion.ease,
              top: 0,
              left: tabWidth * place + (tabWidth - _lineWidth) / 2,
              width: _lineWidth,
              height: HomeNavigation.lineThickness,
              child: const _Line(edge: AxisDirection.up),
            ),
          ],
        );
      },
    );
  }
}

/// The floating tab bar (iOS), as iOS 27's: a capsule with the four tabs, the
/// open one on a platter, laid out as Apple's ([tabBarLayout]); the Scan
/// button on its own beside it, 10 away, under the capsule where the lens
/// reaches it. Icons filled for every tab but Activity; the platter's tab in
/// the selected colour.
///
/// It moves as iOS's, as liquid_glass_widgets (MIT) measured it from UIKit
/// and as this bar takes it over: a finger down lifts the platter where it is
/// into a lens of clear glass, 12 longer at either end and 8 taller, and the
/// capsule swells to 1.04. Held a moment (or let go), the lens glides to the
/// tab under the finger on a quick spring, its front pulled ahead and its
/// body thinned as it sets off; as it lands its back end overshoots, so it
/// squishes narrower and bulges, and it settles back into the platter. A
/// finger sliding along the tabs drags the lens after it, stretching as it
/// speeds up and squishing as it slows; past the first or last tab the lens
/// stretches after it, like a rubber band, and the capsule stays. Between
/// two tabs the lens' width goes from one platter's to the other's. The tab
/// is picked when the finger lets go (the tab straight below it, also from
/// above the bar or over Scan); back on the open tab after trying others,
/// nothing. No haptics.
///
/// The lens bends what is behind it outwards near its rim, so what is just
/// outside is pulled into its edge, and shows the tabs under it in the
/// selected colour, 1.16 times larger, folded back at its rim, with colour
/// fringes ([_DropGlass], [_LensContent]); without shader filters (Skia) a
/// plain clip and a light tint.
///
/// With Reduce motion no lens: the platter goes to the tab under the finger
/// at once.
///
/// [Axis.vertical] is the glass rail of a phone held sideways ([HomeRail]):
/// the same capsule upright, its tabs top to bottom as the rail lays them
/// out, no Scan beside it; the lens moves, grows and stretches along the
/// column as it does along the row. "Along" below is the row's way, or the
/// column's; "across" the other.
class _FloatingTabBar extends StatefulWidget {
  final HomeTab selectedTab;
  final ValueChanged<HomeTab> onChangeTab;
  final Axis axis;

  /// Upright ([Axis.vertical]): the rail's height.
  final double railHeight;

  const _FloatingTabBar({
    required this.selectedTab,
    required this.onChangeTab,
    this.axis = Axis.horizontal,
    this.railHeight = HomeRail.height,
  });

  @override
  State<_FloatingTabBar> createState() => _FloatingTabBarState();
}

class _FloatingTabBarState extends State<_FloatingTabBar>
    with SingleTickerProviderStateMixin {
  static const _height = HomeTabBar.floatingHeight;

  /// Between the capsule and the Scan button.
  static const _gap = 10.0;

  /// The row of tabs inside the capsule, from its ends.
  static const _inset = 4.0;

  /// The platter at rest: 5 from the capsule's edge all round.
  static const _platterHeight = _height - 2 * (_inset + tabPlatterInset);

  /// How far the lifted lens grows past the platter at either end, and
  /// across.
  static const _growX = 12.0;
  static const _growY = 8.0;

  /// How much larger the tabs show in the lifted lens, each on its middle.
  static const _magnify = 1.16;

  /// The capsule's size while a finger is on it.
  static const _pressScale = 1.04;

  /// How far past the lens its glass, and past the row the lens' tabs, are
  /// drawn.
  static const _reach = 24.0;

  /// The lens' shaders, loaded once; null until they are, or where shader
  /// filters do not work (Skia).
  static ui.FragmentProgram? _glassProgram;
  static ui.FragmentProgram? _contentProgram;
  static var _loading = false;

  static const _iconSize = 28.0;
  static const _labelSize = 10.5;

  // The springs, as measured from UIKit (adapted from liquid_glass_widgets
  // (MIT): GlassTabBar's TabIndicator and IndicatorJellyPhysics.native).
  //
  // The lens gliding to a tab, and dragged after a finger.
  static final _glide = SpringDescription.withDurationAndBounce(
    duration: const Duration(milliseconds: 350),
    bounce: 0.15,
  );
  static final _track = SpringDescription.withDurationAndBounce(
    duration: const Duration(milliseconds: 150),
    bounce: 0.14,
  );

  /// Lifting into the lens and settling back.
  static final _lifting = SpringDescription.withDurationAndBounce(
    duration: const Duration(milliseconds: 300),
    bounce: 0.15,
  );

  /// The capsule swelling under a finger (1.04 in about 150 ms), and back
  /// (once through, a single dip).
  static final _pressing = SpringDescription.withDurationAndBounce(
    duration: const Duration(milliseconds: 320),
    bounce: 0.37,
  );
  static final _releasing = SpringDescription.withDurationAndBounce(
    duration: const Duration(milliseconds: 360),
    bounce: 0.4,
  );

  /// Setting off: the front pulled ahead (to 19 % of the lens, held 120 ms)
  /// and the lens thinned (55 % of that, and 4 % more for 280 ms).
  static final _stretching = SpringDescription.withDurationAndBounce(
    duration: const Duration(milliseconds: 410),
    bounce: 0.15,
  );
  static final _unstretching = SpringDescription.withDurationAndBounce(
    duration: const Duration(milliseconds: 325),
  );
  static final _flattening = SpringDescription.withDurationAndBounce(
    duration: const Duration(milliseconds: 350),
  );
  static final _unflattening = SpringDescription.withDurationAndBounce(
    duration: const Duration(milliseconds: 200),
  );
  static const _travelStretch = 0.19;
  static const _stretchHold = 0.12;
  static const _travelThinning = 0.55;
  static const _travelFlatten = 0.04;
  static const _flattenHold = 0.28;

  /// Landing: the back end follows on a slower, bouncy spring and overshoots
  /// the front, so the lens squishes (at most 40 %, almost all from its back)
  /// and bulges.
  static final _trailing = SpringDescription.withDurationAndBounce(
    duration: const Duration(milliseconds: 660),
    bounce: 0.31,
  );
  static const _squishAnchor = 0.95;
  static const _bulge = 1.15;
  static const _maxSquish = 0.4;

  /// Dragged: stretched up to 12 % as it speeds up, thinning with it.
  static const _dragStretch = 0.12;
  static const _dragThinning = 0.65;

  late final _ticker = createTicker(_tick);

  /// Ticks once a frame while the lens moves (and on every change a finger
  /// makes), so only the bar rebuilds.
  final _frame = ValueNotifier(0);

  /// The springs' clock, in seconds: it runs on while the ticker does and
  /// waits while it is stopped, so a spring set off between frames starts
  /// on the next one.
  double _clock = 0;
  Duration? _last;

  /// The lens: its middle along the row, from its start; how far it has lifted
  /// (0, the platter, to 1); the capsule's scale.
  final _x = _Spring(0);
  final _lift = _Spring(0);
  final _press = _Spring(1);

  /// Its jelly: the back end's place, the pull at its front (a part of its
  /// length; + onwards) and its flattening as it sets off, and its shape
  /// while dragged.
  final _trail = _Spring(0);
  final _stretch = _Spring(0);
  final _flatten = _Spring(0);
  final _dragJelly = _DragJelly();
  double? _stretchRelaxAt;
  double? _flattenRelaxAt;
  double _lastX = 0;

  /// Which way it last set off (+1 onwards), and a turn not yet taken: it is
  /// once the front has passed the back end.
  double _direction = 1;
  double? _turn;

  var _placed = false;

  int? _pointer;

  /// Where the finger went down, and when (on the clock) a finger held still
  /// takes the lens to its tab.
  double _downX = 0;
  double? _showAt;

  /// The finger has slid along the tabs: the lens follows it.
  var _dragging = false;

  /// The place (0 at the start) under the finger, and whether it has been on
  /// another tab than where it went down.
  var _hover = 0;
  var _moved = false;

  final _row = GlobalKey();
  TabBarLayout? _layout;
  Object? _layoutFor;

  @override
  void initState() {
    super.initState();
    if (ui.ImageFilter.isShaderFilterSupported && !_loading) {
      _loading = true;
      // Without them, the lens is drawn as without shader filters.
      ui.FragmentProgram.fromAsset(
        "packages/yivi_core/shaders/tab_drop.frag",
      ).then((program) {
        _glassProgram = program;
        if (mounted) _frame.value++;
      }, onError: (Object _) {});
      ui.FragmentProgram.fromAsset(
        "packages/yivi_core/shaders/tab_lens_content.frag",
      ).then((program) {
        _contentProgram = program;
        if (mounted) _frame.value++;
      }, onError: (Object _) {});
    }
  }

  @override
  void didUpdateWidget(_FloatingTabBar old) {
    super.didUpdateWidget(old);
    // Picked elsewhere (assistive technology, or the app): the lens goes
    // there.
    if (old.selectedTab != widget.selectedTab &&
        _pointer == null &&
        _layout != null) {
      _glideTo(_selectedPlace);
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  int get _count => homeTabs.length;

  bool get _vertical => widget.axis == Axis.vertical;

  /// Right to left, the row's places run from the right; the rail's column
  /// always from the top.
  bool get _rtl =>
      !_vertical && Directionality.of(context) == TextDirection.rtl;

  /// The capsule across, the row's inset from its ends, and the platter
  /// across.
  double get _thickness => _vertical ? HomeRail.width : _height;
  double get _rowInset => _vertical ? HomeRail._rowInset : _inset;
  double get _platterThickness =>
      _vertical ? HomeRail._platterWidth : _platterHeight;

  /// A rect from its start and end along and across.
  Rect _rect(double start, double top, double end, double bottom) => _vertical
      ? Rect.fromLTRB(top, start, bottom, end)
      : Rect.fromLTRB(start, top, end, bottom);

  /// [along] the row and [across] it, as an offset.
  Offset _offset(double along, double across) =>
      _vertical ? Offset(across, along) : Offset(along, across);

  /// The tab at [place]'s room, along the row and all of it across.
  Widget _room(TabBarLayout layout, int place, Widget child) {
    final start = layout.bounds[place];
    final length = layout.bounds[place + 1] - start;
    return _vertical
        ? Positioned(
            top: start,
            height: length,
            left: 0,
            right: 0,
            child: child,
          )
        : Positioned(
            left: start,
            width: length,
            top: 0,
            bottom: 0,
            child: child,
          );
  }

  bool get _reduceMotion => MediaQuery.disableAnimationsOf(context);

  /// The tab at [place], counted from the start; the other way round, the
  /// place of a tab (it is the same mapping).
  int _tabAt(int place) => _rtl ? _count - 1 - place : place;

  int get _selectedPlace =>
      _tabAt(homeTabs.indexWhere((t) => t.$1 == widget.selectedTab));

  /// The labels keep their size at any system text size, as iOS's own tab
  /// bars do: the bar stays the same and the labels inside it.
  static const _scaler = TextScaler.noScaling;

  TextStyle _labelStyle(YiviPalette palette) => palette
      .body(_labelSize, weight: FontWeight.w600)
      .copyWith(height: 13 / _labelSize);

  /// The layout for [labels] (by place) in a row [rowWidth] wide, from the
  /// labels' widths as drawn; kept until any of that changes.
  TabBarLayout _measure(
    BuildContext context,
    List<String> labels,
    double rowWidth,
  ) {
    const scaler = _scaler;
    final key = (rowWidth, labels.join("\n"), scaler);
    final known = _layout;
    if (known != null && key == _layoutFor) return known;
    // As the label draws it: on the text style round it (its letter
    // spacing, say).
    final style = DefaultTextStyle.of(
      context,
    ).style.merge(_labelStyle(YiviPalette.of(context)));
    final widths = [
      for (final label in labels)
        () {
          final painter = TextPainter(
            text: TextSpan(text: label, style: style),
            textDirection: Directionality.of(context),
            textScaler: scaler,
            maxLines: 1,
          )..layout();
          final width = painter.width;
          painter.dispose();
          return width;
        }(),
    ];
    _layoutFor = key;
    return _layout = tabBarLayout(widths, rowWidth);
  }

  void _changed() => _frame.value++;

  void _kick() {
    if (_ticker.isActive) return;
    _last = null;
    _ticker.start();
  }

  /// Where the lens' middle comes to rest on [place]: its platter's middle,
  /// kept 5 in from the capsule's ends.
  double _restX(int place) {
    final layout = _layout!;
    final half = layout.widths[place] / 2;
    final rowWidth = layout.bounds.last;
    return layout.centres[place]
        .clamp(
          tabPlatterInset + half,
          max(tabPlatterInset + half, rowWidth - tabPlatterInset - half),
        )
        .toDouble();
  }

  /// From one tab's middle to the next, on average: the unit the jelly is
  /// measured in.
  double get _spacing {
    final centres = _layout!.centres;
    return max(1.0, (centres.last - centres.first) / (_count - 1));
  }

  /// How near its tab the lens settles back into the platter.
  double get _near => 0.025 * (_restX(_count - 1) - _restX(0));

  /// Where the lens heads for a finger at [dx] along the row: right under
  /// it, and past the first or last tab a part of the way, as far as the
  /// row's end.
  double _fingerX(double dx) {
    final x = dx.clamp(0.0, _layout!.bounds.last).toDouble();
    final first = _restX(0);
    final last = _restX(_count - 1);
    if (x < first) return first - (first - x) * 0.4;
    if (x > last) return last + (x - last) * 0.4;
    return x;
  }

  /// The platter on [place] at once, flat.
  void _jumpTo(int place) {
    _rest(place);
    _changed();
  }

  /// [_jumpTo] without redrawing (while building).
  void _rest(int place) {
    _ticker.stop();
    final x = _restX(place);
    for (final spring in [_x, _trail]) {
      spring.jump(x);
    }
    _lift.jump(0);
    _press.jump(1);
    _stretch.jump(0);
    _flatten.jump(0);
    _dragJelly.reset();
    _stretchRelaxAt = _flattenRelaxAt = _showAt = _turn = null;
    _lastX = x;
  }

  /// Off to the tab at [place] (tapped, or picked elsewhere): it sets off
  /// stretched and lands with a squish.
  void _glideTo(int place) {
    if (_reduceMotion) return _jumpTo(place);
    final x = _restX(place);
    if (x != _x.target) {
      final heading = (x - _x.value).sign;
      if (heading != 0) {
        _stretch.to(heading * _travelStretch, _stretching, _clock);
        _flatten.to(_travelFlatten, _flattening, _clock);
        _stretchRelaxAt = _clock + _stretchHold;
        _flattenRelaxAt = _clock + _flattenHold;
      }
      _setOff(x);
      _x.to(x, _glide, _clock);
    }
    _kick();
    _changed();
  }

  /// Let go after a drag: it glides to the tab at [place] and lands with a
  /// squish, from where it was.
  void _release(int place) {
    final x = _restX(place);
    _trail.jump(_x.value);
    _setOff(x);
    _x.to(x, _glide, _clock);
    _kick();
    _changed();
  }

  /// The back end follows to [x].
  void _setOff(double x) {
    final delta = x - _trail.value;
    if (delta.abs() < 1e-6) return;
    final next = delta.sign;
    if (next == _direction) {
      _turn = null;
    } else if ((_x.value - _trail.value) * next >= 0) {
      _direction = next;
      _turn = null;
    } else {
      _turn = next;
    }
    _trail.to(x, _trailing, _clock);
  }

  // The springs, stepped once a frame on the clock.
  void _tick(Duration elapsed) {
    final last = _last;
    _last = elapsed;
    final dt = last == null
        ? 0.0
        : min(0.05, (elapsed - last).inMicroseconds / 1e6);
    _clock += dt;
    if (_stretchRelaxAt case final at? when _clock >= at) {
      _stretchRelaxAt = null;
      _stretch.to(0, _unstretching, _clock);
    }
    if (_flattenRelaxAt case final at? when _clock >= at) {
      _flattenRelaxAt = null;
      _flatten.to(0, _unflattening, _clock);
    }
    // Held still a moment: the lens goes to the tab under the finger.
    if (_showAt case final at? when _clock >= at) {
      _showAt = null;
      _glideTo(_hover);
    }
    _x.advance(_clock, 0.05);
    // Lifted while a finger is down and until the lens is nearly there.
    final lift = _pointer != null || (_x.value - _x.target).abs() > _near
        ? 1.0
        : 0.0;
    if (lift != _lift.target) _lift.to(lift, _lifting, _clock);
    _lift.advance(_clock, 5e-4);
    _press.advance(_clock, 5e-4);
    _trail.advance(_clock, 0.05);
    _stretch.advance(_clock, 5e-4);
    _flatten.advance(_clock, 5e-4);
    final speed = _dragging && dt > 0
        ? (_x.value - _lastX) / _spacing / dt
        : 0.0;
    _lastX = _x.value;
    if (_dragging || _dragJelly.active) _dragJelly.advance(dt, speed);
    if (_turn case final turn? when (_x.value - _trail.value) * turn >= 0) {
      _direction = turn;
      _turn = null;
    }
    final busy =
        _x.moving ||
        _lift.moving ||
        _press.moving ||
        _trail.moving ||
        _stretch.moving ||
        _flatten.moving ||
        _dragJelly.active ||
        _stretchRelaxAt != null ||
        _flattenRelaxAt != null ||
        _showAt != null;
    if (!busy) _ticker.stop();
    _changed();
  }

  /// Where [event] is along the row, as it is now: the capsule swells while
  /// the finger is on it.
  double _local(PointerEvent event) {
    final box = _row.currentContext?.findRenderObject() as RenderBox?;
    final at = box == null || !box.attached
        ? event.localPosition
        : box.globalToLocal(event.position);
    return _vertical ? at.dy : at.dx;
  }

  void _down(PointerDownEvent event) {
    final layout = _layout;
    if (_pointer != null || layout == null) return;
    _pointer = event.pointer;
    _moved = false;
    _dragging = false;
    _downX = _local(event);
    _hover = layout.tabAt(_downX);
    if (_reduceMotion) return _jumpTo(_hover);
    // It lifts where it is; held, it goes to the finger's tab.
    _showAt = _clock + 0.1;
    _press.to(_pressScale, _pressing, _clock);
    _kick();
    _changed();
  }

  void _move(PointerMoveEvent event) {
    final layout = _layout;
    if (event.pointer != _pointer || layout == null) return;
    final dx = _local(event);
    final hover = layout.tabAt(dx);
    if (hover != _hover) {
      _moved = true;
      _hover = hover;
    }
    if (_reduceMotion) return _jumpTo(hover);
    if (!_dragging) {
      if ((dx - _downX).abs() <= kTouchSlop) return;
      _dragging = true;
      _showAt = null;
      _stretch.to(0, _unstretching, _clock);
      _flatten.to(0, _unflattening, _clock);
      _stretchRelaxAt = _flattenRelaxAt = null;
      _lastX = _x.value;
    }
    _x.to(_fingerX(dx), _track, _clock);
    _trail.jump(_x.value);
    _kick();
    _changed();
  }

  void _up(PointerUpEvent event) {
    if (event.pointer != _pointer) return;
    _pointer = null;
    _showAt = null;
    final place = _hover;
    _settle(place);
    final tab = homeTabs[_tabAt(place)].$1;
    // Back on the tab it started on after trying others: nothing, rather
    // than the scroll to the top that a tap on the open tab does.
    if (tab != widget.selectedTab || !_moved) widget.onChangeTab(tab);
  }

  void _lost(PointerCancelEvent event) {
    if (event.pointer != _pointer) return;
    _pointer = null;
    _showAt = null;
    _settle(_selectedPlace);
  }

  /// The finger gone: the lens to the tab at [place], the capsule back.
  void _settle(int place) {
    if (_reduceMotion) return _jumpTo(place);
    _press.to(1, _releasing, _clock);
    if (_dragging) {
      _dragging = false;
      _release(place);
    } else {
      _glideTo(place);
    }
  }

  /// At rest the platter is on the open tab (also after the layout changed:
  /// turned, or the text size).
  void _placeAtRest() {
    if (!_placed || (_pointer == null && !_ticker.isActive)) {
      _placed = true;
      _rest(_selectedPlace);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    if (_vertical) {
      // The rail's column, laid out as the rail has it.
      final labels = [for (final tab in homeTabs) context.tr(tab.$2)];
      final layout = _layout = HomeRail._glassLayout(widget.railHeight);
      _placeAtRest();
      return SizedBox(
        width: HomeRail.width,
        height: widget.railHeight,
        child: AnimatedBuilder(
          animation: _frame,
          builder: (context, _) => _bar(
            context,
            palette: palette,
            layout: layout,
            labels: labels,
            capsuleLength: widget.railHeight,
          ),
        ),
      );
    }
    final scan = HomeScanButton(
      size: HomeScanButton.barSize,
      pressScale: HomeScanButton.barPressScale,
      // The bar's own shadow: the two float at one height.
      shadows: [YiviEdges.floatingShadow(palette)],
    );
    return SizedBox(
      height: _height,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final capsuleWidth =
              constraints.maxWidth - HomeScanButton.barSize - _gap;
          final rowWidth = capsuleWidth - 2 * _inset;
          final labels = [
            for (var place = 0; place < _count; place++)
              context.tr(homeTabs[_tabAt(place)].$2),
          ];
          final layout = _measure(context, labels, rowWidth);
          _placeAtRest();
          return AnimatedBuilder(
            animation: _frame,
            builder: (context, _) => _bar(
              context,
              palette: palette,
              layout: layout,
              labels: labels,
              capsuleLength: capsuleWidth,
              scan: scan,
            ),
          );
        },
      ),
    );
  }

  /// The lens' shape now, from its springs: a scale about its middle (along,
  /// across) and a shift of that middle along (a part of its length). Adapted from
  /// liquid_glass_widgets (MIT), `IndicatorJelly.resolve`.
  (double, double, double) _jelly() {
    final stretch = _stretch.value;
    var right = max(stretch, 0.0);
    var left = min(stretch, 0.0);
    var scaleY = 1 - _travelThinning * stretch.abs() - _flatten.value;

    void dragged(double u) {
      if (u >= 0) {
        final dx = _softLimit(u, _dragStretch);
        left -= dx / 2;
        right += dx / 2;
        scaleY -= _dragThinning * dx;
      } else {
        // Slowing down or turning: narrower and taller.
        final squish = _softLimit(-u, 0.13);
        left += squish / 2;
        right -= squish / 2;
        scaleY += 1.55 * squish;
      }
    }

    if (_dragging) {
      dragged(_dragJelly.value);
    } else {
      // The back end past the front: the landing squish.
      final overshoot = -(_x.value - _trail.value) / _spacing * _direction;
      if (overshoot > 0) {
        final squish = min(overshoot, _maxSquish);
        final back = squish * (1 + _squishAnchor) / 2;
        final front = squish * (1 - _squishAnchor) / 2;
        if (_direction > 0) {
          left += back;
          right -= front;
        } else {
          right -= back;
          left += front;
        }
        scaleY *= 1 + _bulge * squish;
      }
      if (_dragJelly.active) dragged(_dragJelly.value);
      // At the row's end its front stays on the last tab: what would push
      // it further squishes it instead.
      if (_direction > 0) {
        final past = (_x.value - _restX(_count - 1)) / _spacing + right;
        if (past > 0) right -= past;
      } else {
        final past = (_restX(0) - _x.value) / _spacing - left;
        if (past > 0) left += past;
      }
    }
    return (max(1 + right - left, 0.05), max(scaleY, 0.05), (right + left) / 2);
  }

  static double _softLimit(double x, double cap) {
    final e = exp(-2 * x / cap);
    return cap * (1 - e) / (1 + e);
  }

  Widget _bar(
    BuildContext context, {
    required YiviPalette palette,
    required TabBarLayout layout,
    required List<String> labels,
    required double capsuleLength,
    Widget? scan,
  }) {
    final centres = layout.centres;
    final widths = layout.widths;
    final rowLength = layout.bounds.last;
    final thickness = _thickness;
    final lift = _lift.value.clamp(-0.2, 1.2).toDouble();
    final shown = _lift.value.clamp(0.0, 1.0).toDouble();

    // The lens' middle stays between the first and last platters'; past
    // them it keeps its inner end and stretches after the finger.
    final first = _restX(0);
    final last = _restX(_count - 1);
    final x = _x.value.clamp(first, last).toDouble();
    final over = _x.value - x;
    // Between two tabs its width goes from one platter's to the other's.
    var lo = 0;
    while (lo < _count - 2 && x > centres[lo + 1]) {
      lo++;
    }
    final f = ((x - centres[lo]) / (centres[lo + 1] - centres[lo]))
        .clamp(0.0, 1.0)
        .toDouble();
    final fitWidth = widths[lo] + (widths[lo + 1] - widths[lo]) * f;
    final growAlong = _growX * lift;
    final growAcross = _growY * lift;
    final lens = _rect(
      x - fitWidth / 2 + min(over, 0.0) - growAlong,
      (thickness - _platterThickness) / 2 - growAcross,
      x + fitWidth / 2 + max(over, 0.0) + growAlong,
      (thickness + _platterThickness) / 2 + growAcross,
    );
    final lensAlong = _vertical ? lens.height : lens.width;
    final lensAcross = _vertical ? lens.width : lens.height;
    final (scaleAlong, scaleAcross, shift) = _reduceMotion
        ? (1.0, 1.0, 0.0)
        : _jelly();
    final dropAlong = lensAlong * scaleAlong;
    final dropAcross = max(1.0, lensAcross * scaleAcross);
    final drop = Rect.fromCenter(
      center: lens.center + _offset(shift * lensAlong, 0),
      width: _vertical ? dropAcross : dropAlong,
      height: _vertical ? dropAlong : dropAcross,
    );

    final style = _labelStyle(palette);
    const scaler = _scaler;

    Widget face(int place, Color color) {
      final (tab, _, filled, outline) = homeTabs[_tabAt(place)];
      // Filled icons, as iOS draws them, but Activity's outline clock.
      final icon = tab == HomeTab.activity ? outline : filled;
      if (_vertical) {
        return _RailFace(
          icon: icon,
          dot: tabDotOf(tab),
          label: labels[place],
          color: color,
          style: HomeRail._labelStyle(palette),
        );
      }
      return _GlassFace(
        icon: icon,
        dot: tabDotOf(tab),
        label: labels[place],
        labelWidth: layout.labelWidths[place],
        color: color,
        style: style,
        scaler: scaler,
      );
    }

    // A tab's room runs halfway to the next icons; its face sits in the
    // middle of its platter (on the rail, as wide as it).
    Widget centred(int place, Widget child) {
      final offset = _offset(
        centres[place] - (layout.bounds[place] + layout.bounds[place + 1]) / 2,
        0,
      );
      if (_vertical) {
        return Transform.translate(
          offset: offset,
          child: Center(
            child: SizedBox(width: _platterThickness, child: child),
          ),
        );
      }
      return OverflowBox(
        minWidth: 0,
        maxWidth: double.infinity,
        minHeight: 0,
        child: Transform.translate(offset: offset, child: child),
      );
    }

    Widget placed(int place, Widget child) =>
        _room(layout, place, centred(place, child));

    // The tabs as the lens shows them: in the selected colour, larger as it
    // lifts.
    final magnify = 1 + (_magnify - 1) * shown;
    final lensTabs = Stack(
      clipBehavior: Clip.none,
      children: [
        for (var place = 0; place < _count; place++)
          placed(
            place,
            Transform.scale(
              scale: magnify,
              child: face(place, palette.selectedTab),
            ),
          ),
      ],
    );

    final row = Listener(
      key: _row,
      behavior: HitTestBehavior.opaque,
      onPointerDown: _down,
      onPointerMove: _move,
      onPointerUp: _up,
      onPointerCancel: _lost,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // At rest the platter lies flat in the bar, under the tabs; it
          // gives way to the clear lens as that lifts.
          Positioned.fromRect(
            rect: drop,
            child: IgnorePointer(
              child: Opacity(
                opacity: (1 - shown / 0.15).clamp(0.0, 1.0).toDouble(),
                child: DecoratedBox(
                  key: const Key("nav_tab_platter"),
                  decoration: ShapeDecoration(
                    color: palette.tabPlatter,
                    shape: StadiumBorder(
                      side: BorderSide(color: palette.tabPlatterEdge),
                    ),
                  ),
                ),
              ),
            ),
          ),
          // The tabs outside the lens.
          Positioned.fill(
            child: _PaintClip(
              clipper: _LensClip(drop, inverse: true),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  for (var place = 0; place < _count; place++)
                    _room(layout, place, () {
                      final (tab, _, icon, _) = homeTabs[_tabAt(place)];
                      return _Tab(
                        key: Key("nav_button_${tab.name}"),
                        label: labels[place],
                        icon: icon,
                        selected: tab == widget.selectedTab,
                        dot: tabDotOf(tab),
                        handlesTaps: false,
                        onTap: () => widget.onChangeTab(tab),
                        face: centred(place, face(place, palette.tabInk)),
                      );
                    }()),
                ],
              ),
            ),
          ),
          if (shown > 0.05) _glass(palette, drop, shown),
          // The tabs under the lens.
          Positioned(
            left: -_reach,
            top: -_reach,
            right: -_reach,
            bottom: -_reach,
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: _LensContent(
                  program: _contentProgram,
                  lens: drop.shift(const Offset(_reach, _reach)),
                  shown: shown,
                  backdrop: palette.tabBar,
                  child: Padding(
                    padding: const EdgeInsets.all(_reach),
                    child: lensTabs,
                  ),
                ),
              ),
            ),
          ),
          if (shown > 0.05)
            // Its shadow, and without the shader its rim.
            Positioned.fromRect(
              rect: drop,
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _LensPainter(
                    palette,
                    shown,
                    rim: _glassProgram == null,
                  ),
                ),
              ),
            ),
        ],
      ),
    );

    final capsule = Stack(
      clipBehavior: Clip.none,
      children: [
        // Glass, as iOS's own bars: what is behind it blurred, under a
        // fill that lets it through. Its shadow only round it, not under
        // the glass, which would grey it.
        Positioned.fill(
          child: CustomPaint(
            painter: _CapsuleShadowPainter(YiviEdges.floatingShadow(palette)),
          ),
        ),
        Positioned.fill(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(thickness / 2),
            child: BackdropFilter(
              key: Key(_vertical ? "nav_rail_glass" : "nav_tab_glass"),
              filter: _glassFilter,
              child: CustomPaint(
                painter: _CapsulePainter(
                  palette,
                  // Increase Contrast: no see-through.
                  solid: MediaQuery.highContrastOf(context),
                ),
              ),
            ),
          ),
        ),
        Positioned.fromRect(
          rect: _rect(_rowInset, 0, _rowInset + rowLength, thickness),
          child: row,
        ),
      ],
    );

    // It swells a little while the finger is on it; past the first or last
    // tab only the lens stretches.
    final swelling = Transform.scale(
      key: Key(_vertical ? "nav_rail_capsule" : "nav_tab_capsule"),
      scale: _press.value,
      child: capsule,
    );
    if (scan == null) return swelling;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        // Under the capsule: the lens may reach over its edge.
        PositionedDirectional(end: 0, top: 0, child: scan),
        Positioned(
          left: _rtl ? HomeScanButton.barSize + _gap : 0.0,
          top: 0,
          width: capsuleLength,
          height: _height,
          child: swelling,
        ),
      ],
    );
  }

  /// The lens' glass, over what is behind it ([_DropGlass]). Without shader
  /// filters (Skia), only a little more saturated, with a light tint.
  Widget _glass(YiviPalette palette, Rect drop, double shown) {
    final tint = palette.tabLensTint.withValues(
      alpha: palette.tabLensTint.a * shown,
    );
    final program = _glassProgram;
    if (program == null) {
      return Positioned.fromRect(
        rect: drop,
        child: IgnorePointer(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(drop.shortestSide / 2),
            child: BackdropFilter(
              key: const Key("nav_tab_drop"),
              filter: _saturate(1 + 0.4 * shown),
              child: ColoredBox(color: tint),
            ),
          ),
        ),
      );
    }
    final light = !palette.isDark;
    // A box [_reach] larger than the lens all round; outside the lens the
    // shader leaves the backdrop as it is.
    return Positioned.fromRect(
      rect: drop.inflate(_reach),
      child: IgnorePointer(
        child: ClipRect(
          child: _DropGlass(
            program: program,
            inset: _reach,
            shown: shown,
            tint: palette.tabLensTint,
            light: palette.tabLensGlossRim,
            // The hairline about as deep as iOS's on the light material.
            line: palette.tabLensRim.withValues(
              alpha: min(1.0, palette.tabLensRim.a * (light ? 2.5 : 1)),
            ),
          ),
        ),
      ),
    );
  }

  /// CSS's `saturate(s)`.
  static ColorFilter _saturate(double s) {
    const r = 0.213, g = 0.715, b = 0.072;
    return ColorFilter.matrix([
      r + (1 - r) * s, g - g * s, b - b * s, 0, 0, //
      r - r * s, g + (1 - g) * s, b - b * s, 0, 0, //
      r - r * s, g - g * s, b + (1 - b) * s, 0, 0, //
      0, 0, 0, 1, 0,
    ]);
  }
}

/// One value on a spring, run on the bar's clock and set off again from where
/// it is, at its speed, whenever its target changes (as liquid_glass_widgets'
/// springs, adapted from it (MIT)).
class _Spring {
  _Spring(this.value) : target = value;

  double value;
  double target;
  double velocity = 0;
  SpringSimulation? _simulation;
  double _start = 0;

  bool get moving => _simulation != null;

  void to(double next, SpringDescription spring, double now) {
    target = next;
    _simulation = SpringSimulation(spring, value, next, velocity);
    _start = now;
  }

  void advance(double now, double tolerance) {
    final simulation = _simulation;
    if (simulation == null) return;
    final t = max(0.0, now - _start);
    value = simulation.x(t);
    velocity = simulation.dx(t);
    if ((value - target).abs() <= tolerance &&
        velocity.abs() <= tolerance * 10) {
      jump(target);
    }
  }

  void jump(double next) {
    value = target = next;
    velocity = 0;
    _simulation = null;
  }
}

/// The lens' shape while dragged: a damped oscillator driven by how its speed
/// changes, so it stretches as it speeds up, relaxes at a steady speed and
/// squishes as it slows down or turns. Adapted from liquid_glass_widgets
/// (MIT), its `_DragJellyOscillator` (fitted to UIKit's `_UILiquidLensView`).
class _DragJelly {
  static const _tauIn = 0.035;
  static const _tauHp = 0.14;
  static const _omega = 26.0;
  static const _zeta = 0.36;
  static const _gain = 0.014;

  double value = 0;
  double _rate = 0;
  double _velocity = 0;
  double _average = 0;

  bool get active =>
      value.abs() >= 2e-4 ||
      _rate.abs() >= 2e-3 ||
      _velocity.abs() >= 1e-3 ||
      _average >= 1e-3;

  /// [dt] seconds on, the lens going at [speed] (tabs a second).
  void advance(double dt, double speed) {
    if (dt <= 1e-6) return;
    final steps = (dt * 120).ceil().clamp(1, 8);
    final h = dt / steps;
    final alphaIn = 1 - exp(-h / _tauIn);
    final alphaHp = 1 - exp(-h / _tauHp);
    for (var i = 0; i < steps; i++) {
      _velocity += alphaIn * (speed - _velocity);
      final now = _velocity.abs();
      _average += alphaHp * (now - _average);
      final target = _gain * (now - _average);
      _rate +=
          (_omega * _omega * (target - value) - 2 * _zeta * _omega * _rate) * h;
      value += _rate * h;
    }
    if (!active) reset();
  }

  void reset() => value = _rate = _velocity = _average = 0;
}

/// A floating tab's icon over its label, as iOS draws them: 28 and filled,
/// 10.5 semibold, no gap between. A label wider than [labelWidth] is cut
/// short.
class _GlassFace extends StatelessWidget {
  final TabGlyph icon;
  final TabDot? dot;
  final String label;
  final double labelWidth;
  final Color color;
  final TextStyle style;
  final TextScaler scaler;

  const _GlassFace({
    required this.icon,
    required this.dot,
    required this.label,
    required this.labelWidth,
    required this.color,
    required this.style,
    required this.scaler,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TabIcon(
          icon: icon,
          color: color,
          dot: dot,
          size: _FloatingTabBarState._iconSize,
          ring: false,
        ),
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: labelWidth + 1),
          child: Text(
            label,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            textScaler: scaler,
            style: style.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}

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
/// through ([solid]: not), a soft shade inside its edge and a light rim
/// along its top (where the palette has them), and a hairline round it.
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
    if (palette.tabBarShade.a > 0) {
      canvas.drawPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(rect.inflate(32))
          ..addRRect(shape),
        Paint()
          ..color = palette.tabBarShade
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
      );
    }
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

/// The selected tab's line, square on the [edge] it sits on.
class _Line extends StatelessWidget {
  final AxisDirection edge;

  const _Line({required this.edge});

  @override
  Widget build(BuildContext context) {
    const r = Radius.circular(HomeNavigation.lineThickness);
    return IgnorePointer(
      child: DecoratedBox(
        key: const Key("nav_selected_line"),
        decoration: BoxDecoration(
          color: YiviPalette.of(context).primary,
          borderRadius: switch (edge) {
            AxisDirection.up => const BorderRadius.vertical(bottom: r),
            AxisDirection.left => const BorderRadius.horizontal(right: r),
            _ => BorderRadius.zero,
          },
        ),
      ),
    );
  }
}

/// One tab: its icon over its label, rose when selected; or the [face]
/// given (the floating tab bar draws its own).
class _Tab extends StatelessWidget {
  final String label;
  final TabGlyph icon;
  final bool selected;
  final TabDot? dot;

  /// 12, as in the docked bar; the rail standing free has smaller labels.
  /// Unused with a [face].
  final double labelSize;
  final Widget? face;

  /// Whether the tab takes taps itself; the floating tab bar's tabs leave
  /// them to the bar ([_FloatingTabBar]) and only offer [onTap] to assistive
  /// technology.
  final bool handlesTaps;
  final VoidCallback onTap;

  const _Tab({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.dot,
    this.labelSize = 12,
    this.face,
    this.handlesTaps = true,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final color = selected ? palette.selectedTab : palette.heading;
    final content =
        face ??
        Column(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: YiviSpace.x2,
          children: [
            TabIcon(icon: icon, color: color, dot: dot),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              // The same size at any system text size, as iOS's tab bars.
              textScaler: TextScaler.noScaling,
              style: palette
                  .body(
                    labelSize,
                    weight: selected ? FontWeight.w600 : FontWeight.w500,
                  )
                  .copyWith(color: color, height: 14 / labelSize),
            ),
          ],
        );
    // More, while setting up is unfinished: "More, 1 thing to do", as its
    // dot shows.
    if (dot == TabDot.setup) {
      return Consumer(
        builder: (context, ref, _) => _semantics(
          context,
          content,
          ref.watch(setupUnfinishedProvider)
              ? "$label, ${context.tr("secure.finish.todo")}"
              : label,
        ),
      );
    }
    return _semantics(context, content, label);
  }

  Widget _semantics(BuildContext context, Widget content, String label) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      container: true,
      onTap: onTap,
      child: handlesTaps
          ? PressScale(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onTap,
                child: content,
              ),
            )
          : content,
    );
  }
}

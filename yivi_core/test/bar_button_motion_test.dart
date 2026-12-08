import "dart:ui" as ui;

import "package:flutter/rendering.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/widgets/bars/app_bar.dart";
import "package:yivi_core/src/widgets/bars/route_fixed_bar.dart";
import "package:yivi_core/src/widgets/buttons/close_button.dart";
import "package:yivi_core/src/widgets/sheet/sheet.dart";

import "support/test_app.dart";

// The buttons of a bar while pages change, as on iOS: a button on both
// pages stays as it is; one on one page only fades in or out where it is,
// coming in with a small pop ([BarButtonMotion], [RouteFixedBar]).

late BuildContext _home;

final _shot = GlobalKey();

Widget _page(
  String title, {
  Widget? leading,
  List<Widget> actions = const [],
}) => Scaffold(
  appBar: YiviAppBar(titleString: title, leading: leading, actions: actions),
  body: Center(child: Text("$title page")),
);

/// Page A (a back button, nothing at the end) at home.
Future<void> _pumpHome(
  WidgetTester tester, {
  bool reduce = false,
  List<Widget> actions = const [],
  bool nested = false,
}) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = const Size(400, 800);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    RepaintBoundary(
      key: _shot,
      child: MediaQuery(
        data: MediaQueryData(
          size: const Size(400, 800),
          disableAnimations: reduce,
        ),
        child: testApp(() {
          Widget home(BuildContext context) {
            _home = context;
            return _page(
              "A",
              leading: YiviBackButton(key: const Key("a_back"), onTap: () {}),
              actions: actions,
            );
          }

          // A flow with a navigator of its own, as a request's pages.
          return nested
              ? Navigator(
                  onGenerateRoute: (_) =>
                      MaterialPageRoute<void>(builder: home),
                )
              : Builder(builder: home);
        }()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void _push(Widget page, {bool root = false}) => Navigator.of(
  _home,
  rootNavigator: root,
).push(MaterialPageRoute<void>(builder: (_) => page));

/// How [finder] shows: its opacity (all its fades multiplied) and the scale
/// it is drawn at.
({double opacity, double scale, Rect rect}) _seen(
  WidgetTester tester,
  Finder finder,
) {
  final opacity =
      tester
          .widgetList<Opacity>(
            find.ancestor(of: finder, matching: find.byType(Opacity)),
          )
          .fold(1.0, (o, w) => o * w.opacity) *
      tester
          .renderObjectList<RenderBarButton>(
            find.ancestor(of: finder, matching: find.byType(BarButtonPaint)),
          )
          .fold(1.0, (o, r) => o * r.shown.opacity);
  final box = tester.renderObject<RenderBox>(finder);
  final rect = MatrixUtils.transformRect(
    box.getTransformTo(null),
    Offset.zero & box.size,
  );
  return (opacity: opacity, scale: rect.width / box.size.width, rect: rect);
}

/// The pixels of [rect] on the screen.
Future<List<int>> _pixels(WidgetTester tester, Rect rect) async {
  final boundary =
      _shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await tester.runAsync(() => boundary.toImage());
  final data = await tester.runAsync(
    () => image!.toByteData(format: ui.ImageByteFormat.rawRgba),
  );
  final bytes = data!.buffer.asUint8List();
  final width = image!.width;
  return [
    for (var y = rect.top.round(); y < rect.bottom.round(); y++)
      for (var x = rect.left.round(); x < rect.right.round(); x++)
        ...bytes.sublist((y * width + x) * 4, (y * width + x) * 4 + 4),
  ];
}

void main() {
  group("BarButtonMotion", () {
    test("a button both pages have: the top page's shows, the other's not", () {
      for (final q in [0.3, 0.7, 1.0]) {
        expect(
          BarButtonMotion.of(top: true, shared: true, q: q),
          BarButtonMotion.still,
        );
        expect(
          BarButtonMotion.of(top: false, shared: true, q: q),
          BarButtonMotion.hidden,
        );
      }
    });

    test("a shared button at the very start or end: the under page's", () {
      expect(
        BarButtonMotion.of(top: true, shared: true, q: 0),
        BarButtonMotion.hidden,
      );
      expect(
        BarButtonMotion.of(top: false, shared: true, q: 0),
        BarButtonMotion.still,
      );
    });

    test("one page's own buttons only fade, as iOS 18's: no scale", () {
      for (var q = 0.0; q <= 1; q += 0.01) {
        final arriving = BarButtonMotion.of(top: true, shared: false, q: q);
        final leaving = BarButtonMotion.of(top: false, shared: false, q: q);
        expect(arriving.scale, 1);
        expect(leaving.scale, 1);
        expect(
          arriving.opacity,
          closeTo(((q - 0.1) / 0.6).clamp(0.0, 1.0), 1e-9),
        );
        expect(leaving.opacity, closeTo(1 - (q / 0.4).clamp(0.0, 1.0), 1e-9));
      }
    });

    test("titles: the leaving and arriving one never both over half", () {
      for (var q = 0.0; q <= 1; q += 0.001) {
        final leaving = BarProgress.leavingTitleOpacity(q);
        final arriving = BarProgress.arrivingTitleOpacity(q);
        expect(leaving > 0.5 && arriving > 0.5, isFalse, reason: "q $q");
      }
      expect(BarProgress.leavingTitleShift(1), -83);
      expect(BarProgress.arrivingTitleShift(0), 150);
    });
  });

  group("pushed pages", () {
    testWidgets(
      "a back button on both pages stays exactly as it is, both ways",
      (tester) async {
        await _pumpHome(tester);
        final aBack = find.byKey(const Key("a_back"));
        final rest = _seen(tester, aBack).rect;
        final restPixels = await _pixels(tester, rest);
        var ink = 0;
        for (var i = 0; i < restPixels.length; i += 4) {
          if (restPixels[i] < 128) ink++;
        }
        expect(ink, greaterThan(20), reason: "the arrow is drawn there");

        final bBack = find.byKey(const Key("b_back"));
        var frames = 0;

        /// Every frame: exactly one of the two arrows shows, fully, at its
        /// place, with the same pixels.
        Future<void> check() async {
          frames++;
          // Offstage (under a page that has fully come in): not drawn.
          final shown = [
            for (final f in [aBack, bBack])
              if (f.evaluate().isNotEmpty) _seen(tester, f),
          ].where((s) => s.opacity > 0).toList();
          expect(shown, hasLength(1), reason: "frame $frames");
          expect(shown.single.opacity, 1);
          expect(shown.single.rect, rest);
          // The icon's pixels (the dark ones): the same. What is around
          // it is the pages', which move and dim under it.
          final now = await _pixels(tester, rest);
          // Its solid strokes exactly; its soft edges, which let the page
          // through, within what the page under them changes.
          for (var i = 0; i < now.length; i += 4) {
            final r = restPixels[i];
            if (r >= 128) continue;
            for (var c = 0; c < 4; c++) {
              expect(
                (now[i + c] - restPixels[i + c]).abs(),
                lessThanOrEqualTo(r < 40 ? 0 : 3),
                reason: "frame $frames, byte ${i + c}",
              );
            }
          }
        }

        /// From the frame the change starts to the frame after it ends.
        Future<void> run(void Function() change) async {
          change();
          await tester.pump();
          await check();
          while (tester.binding.hasScheduledFrame) {
            await tester.pump(const Duration(milliseconds: 16));
            await check();
          }
        }

        await run(
          () => _push(
            _page(
              "B",
              leading: YiviBackButton(key: const Key("b_back"), onTap: () {}),
            ),
          ),
        );
        expect(_seen(tester, bBack).opacity, 1);
        await run(() => Navigator.of(tester.element(bBack)).pop());
        expect(bBack, findsNothing);
        expect(frames, greaterThan(40));
        expect(_seen(tester, aBack).opacity, 1);
        expect(_seen(tester, aBack).rect, rest);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets("a button on one page only fades where it is, no scale", (
      tester,
    ) async {
      await _pumpHome(tester);
      _push(
        _page(
          "B",
          leading: const YiviBackButton(),
          actions: [YiviCloseButton(key: const Key("b_close"), onTap: () {})],
        ),
      );
      await tester.pump();
      final close = find.byKey(const Key("b_close"));
      final seen = <({double opacity, double scale, Rect rect})>[];
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        seen.add(_seen(tester, close));
      }
      await tester.pumpAndSettle();
      final rest = _seen(tester, close);
      expect(rest.opacity, 1);
      expect(rest.scale, 1);
      expect(seen.first.opacity, 0);
      expect(seen.any((s) => s.opacity > 0 && s.opacity < 1), isTrue);
      // It only fades: as large as at rest all along.
      for (final s in seen) {
        expect(s.scale, 1);
      }
      // Where it is at rest, all along (the page under it slides in).
      for (final s in seen) {
        expect(s.rect.center.dx, closeTo(rest.rect.center.dx, 0.01));
        expect(s.rect.center.dy, closeTo(rest.rect.center.dy, 0.01));
      }

      // Back: it fades out the same way.
      Navigator.of(tester.element(close)).pop();
      await tester.pump();
      var last = 1.0;
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        final s = _seen(tester, close);
        expect(s.scale, 1);
        expect(s.opacity, lessThanOrEqualTo(last));
        expect(s.rect.center.dx, closeTo(rest.rect.center.dx, 0.01));
        last = s.opacity;
      }
      expect(last, 0);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets(
      "a back swipe: the shared button holds, the other follows the finger",
      (tester) async {
        await _pumpHome(tester);
        final aBack = find.byKey(const Key("a_back"));
        final rest = _seen(tester, aBack).rect;
        _push(
          _page(
            "B",
            leading: YiviBackButton(key: const Key("b_back"), onTap: () {}),
            actions: [YiviCloseButton(key: const Key("b_close"), onTap: () {})],
          ),
        );
        await tester.pumpAndSettle();
        final bBack = find.byKey(const Key("b_back"));
        final close = find.byKey(const Key("b_close"));

        // Called off halfway.
        var g = await tester.startGesture(const Offset(200, 400));
        for (var i = 0; i < 10; i++) {
          await g.moveBy(const Offset(15, 0));
          await tester.pump(const Duration(milliseconds: 16));
          expect(_seen(tester, bBack).opacity, 1);
          expect(_seen(tester, bBack).rect, rest);
          expect(_seen(tester, aBack).opacity, 0);
          expect(_seen(tester, close).scale, lessThanOrEqualTo(1));
        }
        final held = _seen(tester, close);
        expect(held.opacity, inExclusiveRange(0, 1));
        await tester.pump(const Duration(milliseconds: 200));
        await g.up();
        for (var i = 0; i < 30; i++) {
          await tester.pump(const Duration(milliseconds: 16));
          expect(_seen(tester, bBack).rect, rest);
          expect(_seen(tester, bBack).opacity, 1);
          expect(_seen(tester, close).scale, lessThanOrEqualTo(1));
        }
        await tester.pumpAndSettle();
        expect(_seen(tester, close).opacity, 1);

        // Carried through.
        g = await tester.startGesture(const Offset(100, 400));
        for (var i = 0; i < 16; i++) {
          await g.moveBy(const Offset(15, 0));
          await tester.pump(const Duration(milliseconds: 16));
          expect(_seen(tester, bBack).rect, rest);
          expect(_seen(tester, aBack).opacity, 0);
        }
        await tester.pump(const Duration(milliseconds: 200));
        await g.up();
        while (bBack.evaluate().isNotEmpty) {
          await tester.pump(const Duration(milliseconds: 16));
          if (bBack.evaluate().isEmpty) break;
          expect(_seen(tester, bBack).rect, rest);
          expect(_seen(tester, bBack).opacity, 1);
        }
        expect(_seen(tester, aBack).opacity, 1);
        expect(_seen(tester, aBack).rect, rest);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets(
      "the titles hand over in the bar, as on iOS 18, never both over half",
      (tester) async {
        await _pumpHome(tester);
        final restA = tester.getCenter(find.text("A")).dx;
        final a = find.text("A"), b = find.text("B");
        var frames = 0;
        Future<void> check() async {
          frames++;
          if (a.evaluate().isEmpty || b.evaluate().isEmpty) return;
          final sa = _seen(tester, a), sb = _seen(tester, b);
          final shiftA = sa.rect.center.dx - restA;
          final shiftB = sb.rect.center.dx - restA;
          // Where the pages are, from the first page's title (83 pt left at
          // the second page).
          final q = -shiftA / 83;
          expect(q, inInclusiveRange(-0.001, 1.001));
          expect(shiftB, closeTo(150 * (1 - q), 0.5), reason: "frame $frames");
          expect(sa.opacity, closeTo(BarProgress.leavingTitleOpacity(q), 0.01));
          expect(
            sb.opacity,
            closeTo(BarProgress.arrivingTitleOpacity(q), 0.01),
          );
          expect(sa.opacity > 0.5 && sb.opacity > 0.5, isFalse);
        }

        Future<void> run(void Function() change) async {
          change();
          await tester.pump();
          await check();
          while (tester.binding.hasScheduledFrame) {
            await tester.pump(const Duration(milliseconds: 16));
            await check();
          }
        }

        await run(() => _push(_page("B", leading: const YiviBackButton())));
        await run(
          () => Navigator.of(
            tester.element(find.byType(YiviBackButton).last),
          ).pop(),
        );
        expect(frames, greaterThan(40));
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets(
      "a title both pages have stays exactly as it is, as a shared button: "
      "pushed, popped and swiped back",
      (tester) async {
        await _pumpHome(tester);
        // Page A's title is "A": a page "A" over it has the same title.
        final titles = find.text("A");
        final rest = _seen(tester, titles).rect;
        final restPixels = await _pixels(tester, rest);
        var ink = 0;
        for (var i = 0; i < restPixels.length; i += 4) {
          if (restPixels[i] < 40) ink++;
        }
        expect(ink, greaterThan(10), reason: "the title is drawn there");
        final w = rest.width.round();
        var frames = 0, core = 0;
        var halves = 0.0;

        /// Every frame: exactly one of the two titles shows, fully, at its
        /// place, with the same pixels; its left and right half alike.
        Future<void> check() async {
          frames++;
          final shown = [
            for (final e in titles.evaluate())
              _seen(tester, find.byElementPredicate((x) => x == e)),
          ].where((s) => s.opacity > 0).toList();
          expect(shown, hasLength(1), reason: "frame $frames");
          expect(shown.single.opacity, 1, reason: "frame $frames");
          expect(shown.single.rect, rest, reason: "frame $frames");
          final now = await _pixels(tester, rest);
          var l = 0.0, r = 0.0, lr = 0.0, rr = 0.0;
          for (var i = 0; i < now.length; i += 4) {
            final was = restPixels[i];
            if (was >= 128) continue;
            // Its solid strokes exactly; its soft edges, which let the
            // page through, within what the page under them changes.
            for (var c = 0; c < 4; c++) {
              final change = (now[i + c] - restPixels[i + c]).abs();
              if (was < 40 && change > core) core = change;
              expect(
                change,
                lessThanOrEqualTo(was < 40 ? 0 : 3),
                reason: "frame $frames, byte ${i + c}",
              );
            }
            final a = 128.0 - was, b = (128.0 - now[i]).clamp(0.0, a);
            if ((i ~/ 4) % w < w / 2) {
              l += b;
              lr += a;
            } else {
              r += b;
              rr += a;
            }
          }
          final half = (l / lr - r / rr).abs();
          if (half > halves) halves = half;
          expect(half, lessThan(0.01), reason: "frame $frames");
        }

        Future<void> run(void Function() change) async {
          change();
          await tester.pump();
          await check();
          while (tester.binding.hasScheduledFrame) {
            await tester.pump(const Duration(milliseconds: 16));
            await check();
          }
        }

        Widget pageB() => _page(
          "A",
          leading: YiviBackButton(key: const Key("b_back"), onTap: () {}),
        );
        await run(() => _push(pageB()));
        await run(
          () => Navigator.of(
            tester.element(find.byKey(const Key("b_back"))),
          ).pop(),
        );
        expect(frames, greaterThan(40));

        // A back swipe, called off halfway and then carried through.
        _push(pageB());
        await tester.pumpAndSettle();
        for (final distance in [150.0, 300.0]) {
          final g = await tester.startGesture(const Offset(5, 400));
          for (var moved = 0.0; moved < distance; moved += 15) {
            await g.moveBy(const Offset(15, 0));
            await tester.pump(const Duration(milliseconds: 16));
            await check();
          }
          await g.up();
          while (tester.binding.hasScheduledFrame) {
            await tester.pump(const Duration(milliseconds: 16));
            await check();
          }
        }
        expect(find.byKey(const Key("b_back")), findsNothing);
        debugPrint(
          "shared title: $frames frames, solid core changed at most $core "
          "of 255, halves differ at most $halves",
        );
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets(
      "another button at the same spot: the two cross-fade in place",
      (tester) async {
        await _pumpHome(tester);
        final aBack = find.byKey(const Key("a_back"));
        final rest = _seen(tester, aBack).rect;
        _push(
          _page(
            "B",
            leading: YiviCloseButton(key: const Key("b_close"), onTap: () {}),
          ),
        );
        await tester.pump();
        var both = false;
        for (var i = 0; i < 30; i++) {
          await tester.pump(const Duration(milliseconds: 16));
          final a = _seen(tester, aBack);
          final b = _seen(tester, find.byKey(const Key("b_close")));
          expect((a.rect.center - rest.center).distance, lessThan(0.01));
          expect((b.rect.center - rest.center).distance, lessThan(0.01));
          if (a.opacity > 0 && b.opacity > 0) both = true;
        }
        expect(both, isTrue);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets(
      "a page with a navigator of its own (change PIN): its back button "
      "stays and its title hands over, as for any pushed page",
      (tester) async {
        await _pumpHome(tester);
        final aBack = find.byKey(const Key("a_back"));
        final bBack = find.byKey(const Key("b_back"));
        final rest = _seen(tester, aBack).rect;
        final restPixels = await _pixels(tester, rest);
        final restTitle = tester.getCenter(find.text("A")).dx;
        var frames = 0;

        Future<void> check() async {
          frames++;
          // Drawn, not only placed: the flow's own navigator does not cut
          // it off where its page has not come yet.
          final now = await _pixels(tester, rest);
          for (var i = 0; i < now.length; i += 4) {
            if (restPixels[i] >= 40) continue;
            expect(
              (now[i] - restPixels[i]).abs(),
              lessThanOrEqualTo(3),
              reason: "frame $frames, byte $i",
            );
          }
          final shown = [
            for (final f in [aBack, bBack])
              if (f.evaluate().isNotEmpty) _seen(tester, f),
          ].where((s) => s.opacity > 0).toList();
          expect(shown, hasLength(1), reason: "frame $frames");
          expect(shown.single.opacity, 1, reason: "frame $frames");
          expect(shown.single.rect, rest, reason: "frame $frames");
          final b = find.text("B");
          if (b.evaluate().isNotEmpty) {
            // In the bar: at most 150 pt right of its place, never with
            // the page (which starts 400 pt right).
            expect(
              tester.getCenter(b).dx - restTitle,
              lessThanOrEqualTo(150.5),
              reason: "frame $frames",
            );
          }
        }

        Future<void> run(void Function() change) async {
          change();
          await tester.pump();
          await check();
          while (tester.binding.hasScheduledFrame) {
            await tester.pump(const Duration(milliseconds: 16));
            await check();
          }
        }

        await run(
          () => _push(
            Navigator(
              // As change PIN's: a navigator that clips would cut the
              // button off where its page has not come yet.
              clipBehavior: Clip.none,
              onGenerateRoute: (_) => MaterialPageRoute<void>(
                builder: (_) => _page(
                  "B",
                  leading: YiviBackButton(
                    key: const Key("b_back"),
                    onTap: () {},
                  ),
                ),
              ),
            ),
          ),
        );
        expect(_seen(tester, bBack).opacity, 1);
        await run(() => Navigator.of(_home).pop());
        expect(bBack, findsNothing);
        expect(frames, greaterThan(40));
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );

    testWidgets("with reduced motion nothing scales; a shared button stays", (
      tester,
    ) async {
      await _pumpHome(tester, reduce: true);
      final aBack = find.byKey(const Key("a_back"));
      final rest = _seen(tester, aBack).rect;
      _push(
        _page(
          "B",
          leading: YiviBackButton(key: const Key("b_back"), onTap: () {}),
          actions: [YiviCloseButton(key: const Key("b_close"), onTap: () {})],
        ),
      );
      await tester.pump();
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(_seen(tester, find.byKey(const Key("b_close"))).scale, 1);
        expect(_seen(tester, find.byKey(const Key("b_back"))).rect, rest);
        expect(_seen(tester, aBack).rect, rest);
      }
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  });

  for (final nested in [false, true]) {
    testWidgets(
      "a button only the page under has fades over both pages, never cut "
      "by the edge of the page coming in or going${nested ? ", from a "
                "flow's own navigator under the app's" : ""}",
      (tester) => _neverCut(tester, nested: nested),
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );
  }

  testWidgets(
    "a bar that is not shown (a tab that is offstage) is not drawn by the "
    "page over it",
    (tester) async {
      await _pumpHome(
        tester,
        actions: [
          // A second bar on the same page, as the home tabs have, but
          // offstage: its ✕ never shows.
          Offstage(
            child: SizedBox(
              width: 44,
              height: 44,
              child: YiviAppBar(
                titleString: "hidden",
                leading: null,
                actions: [
                  YiviCloseButton(key: const Key("hidden"), onTap: () {}),
                ],
              ),
            ),
          ),
        ],
      );
      _push(_page("B", leading: const YiviBackButton()));
      await tester.pump();
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        final hidden = tester.renderObject<RenderBarButton>(
          find
              .ancestor(
                of: find.byKey(const Key("hidden"), skipOffstage: false),
                matching: find.byType(BarButtonPaint, skipOffstage: false),
              )
              .first,
        );
        expect(hidden.onScreen, isFalse);
        expect(hidden.ghost, isNull);
      }
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    "a sheet over a page is no page change: the page's title and buttons "
    "stay as they are while it comes up and goes",
    (tester) async {
      await _pumpHome(tester);
      // A plain page route under the sheet, as home is when it comes in at
      // once: one that a sheet would move along with it.
      late BuildContext page;
      Navigator.of(_home).push(
        PageRouteBuilder<void>(
          transitionDuration: Duration.zero,
          reverseTransitionDuration: Duration.zero,
          pageBuilder: (context, _, _) => Builder(
            builder: (context) {
              page = context;
              return _page(
                "C",
                leading: null,
                actions: [
                  YiviCloseButton(key: const Key("c_close"), onTap: () {}),
                ],
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      final title = find.text("C");
      final close = find.byKey(const Key("c_close"));
      final restTitle = _seen(tester, title).rect;
      final restClose = _seen(tester, close).rect;
      var frames = 0;

      Future<void> run(void Function() change) async {
        change();
        do {
          await tester.pump(const Duration(milliseconds: 16));
          // Fully open the sheet takes the page offstage (it draws the
          // strip above it itself).
          if (title.evaluate().isEmpty) continue;
          frames++;
          for (final (f, rest) in [(title, restTitle), (close, restClose)]) {
            final seen = _seen(tester, f);
            expect(seen.opacity, 1, reason: "frame $frames");
            expect(seen.rect, rest, reason: "frame $frames");
          }
        } while (tester.binding.hasScheduledFrame);
      }

      await run(
        () => showSheet<void>(
          context: page,
          builder: (_) => const SizedBox(height: 300, child: Text("sheet")),
        ),
      );
      expect(find.text("sheet"), findsOneWidget);
      await run(() => Navigator.of(tester.element(find.text("sheet"))).pop());
      expect(find.text("sheet"), findsNothing);
      expect(frames, greaterThan(20));
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  group("sheet pages", () {
    testWidgets(
      "a close button at the start and a back button there cross-fade; "
      "the close at the end stays",
      (tester) async {
        late StateSetter setPages;
        var two = false;
        await _pumpHome(tester);
        showSheet<void>(
          context: _home,
          builder: (_) => StatefulBuilder(
            builder: (context, setState) {
              setPages = setState;
              return SheetPages(
                onBack: () => setState(() => two = false),
                pages: [
                  SheetPage.scroll(
                    key: const ValueKey("one"),
                    title: SheetTitle("First"),
                    exits: const SheetExits(close: SheetClose.start),
                    child: const Text("first page"),
                  ),
                  if (two)
                    SheetPage.scroll(
                      key: const ValueKey("two"),
                      title: SheetTitle("Second"),
                      exits: SheetExits(
                        onBack: () => setState(() => two = false),
                      ),
                      child: const Text("second page"),
                    ),
                ],
              );
            },
          ),
        );
        await tester.pumpAndSettle();
        final close = find.byType(YiviCloseButton);
        final startClose = close.first;
        final rest = _seen(tester, startClose).rect;

        setPages(() => two = true);
        await tester.pump();
        await tester.pump();
        var crossed = false;
        for (var i = 0; i < 30; i++) {
          await tester.pump(const Duration(milliseconds: 16));
          final going = _seen(tester, startClose);
          final back = _seen(tester, find.byType(YiviBackButton));
          expect((going.rect.center - rest.center).distance, lessThan(0.01));
          expect((back.rect.center - rest.center).distance, lessThan(0.01));
          if (going.opacity > 0 && back.opacity > 0) crossed = true;
        }
        expect(crossed, isTrue);
        await tester.pumpAndSettle();
        expect(_seen(tester, find.byType(YiviBackButton)).opacity, 1);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );
  });
}

/// A button only the page under has fades over both pages, never cut by the
/// edge of the page coming in or going; with [nested] the page is in a
/// navigator of its own (a request's flow) and the page over it is pushed
/// on the app's navigator (the party's page).
Future<void> _neverCut(WidgetTester tester, {required bool nested}) async {
  await _pumpHome(
    tester,
    actions: [YiviCloseButton(key: const Key("a_close"), onTap: () {})],
    nested: nested,
  );
  final close = find.byKey(const Key("a_close"));
  final rest = _seen(tester, close).rect;

  final rest0 = await _pixels(tester, rest);
  final w = rest.width.round();
  int ink(List<int> px, int i) => px[i] < 150 ? 150 - px[i] : 0;

  /// How much of the ✕ at rest is still there, on its left and its
  /// right half, pixel by pixel (what passes under it can't add to it):
  /// a page's edge over it takes one side first, a fade or a shrink
  /// both alike.
  Future<(double, double)> kept() async {
    final px = await _pixels(tester, rest);
    var l = 0.0, r = 0.0, lr = 0.0, rr = 0.0;
    for (var i = 0; i < px.length; i += 4) {
      final a = ink(rest0, i);
      if (a == 0) continue;
      final b = ink(px, i);
      final m = (b < a ? b : a).toDouble();
      if ((i ~/ 4) % w < w / 2) {
        l += m;
        lr += a;
      } else {
        r += m;
        rr += a;
      }
    }
    return (l / lr, r / rr);
  }

  var frames = 0, faded = 0;
  Future<void> check() async {
    frames++;
    final (l, r) = await kept();
    if (l + r > 0.1) {
      expect((l - r).abs(), lessThan(0.15), reason: "frame $frames");
      if (l + r < 1.9) faded++;
    }
  }

  Future<void> run(void Function() change) async {
    change();
    await tester.pump();
    await check();
    while (tester.binding.hasScheduledFrame) {
      await tester.pump(const Duration(milliseconds: 16));
      await check();
    }
  }

  // No title: nothing of the page passes under the ✕.
  await run(
    () => _push(_page("", leading: const YiviBackButton()), root: nested),
  );
  await run(
    () => Navigator.of(tester.element(find.byType(YiviBackButton).last)).pop(),
  );
  expect(faded, greaterThan(4), reason: "it faded out and back in");
  expect(_seen(tester, close).opacity, 1);
}

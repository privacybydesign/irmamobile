import "package:flutter/rendering.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/theme/yivi_palette.dart";
import "package:yivi_core/src/widgets/buttons/pill_buttons.dart";

import "support/devices.dart";
import "support/pump_translated.dart";
import "support/test_app.dart";

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  double textScale = 1,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = iphone14;
  addTearDown(tester.view.reset);
  await pumpTranslated(
    tester,
    testApp(
      MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
        child: Scaffold(
          body: Center(
            child: SizedBox(width: 300, child: Center(child: child)),
          ),
        ),
      ),
    ),
  );
}

void main() {
  group("pill sizes", () {
    testWidgets("a fancy pill of size bar is 36 high, as wide as its label", (
      tester,
    ) async {
      await _pump(
        tester,
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: PrimaryPillButton(
                key: const Key("fancy"),
                label: "Next",
                onPressed: () {},
                size: PillSize.bar,
              ),
            ),
          ],
        ),
      );
      final size = tester.getSize(find.byKey(const Key("fancy")));
      expect(size.height, 36);
      expect(size.width, lessThan(120));
    });

    // The bar's size is the fancy pill's alone (the way on in a sheet's bar).
    for (final size in [PillSize.large, PillSize.regular]) {
      testWidgets("a fancy and a text pill of size ${size.name} are "
          "${size.height} high", (tester) async {
        await _pump(
          tester,
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              PrimaryPillButton(
                key: const Key("fancy"),
                label: "Share",
                onPressed: () {},
                size: size,
              ),
              PillButton(
                key: const Key("text"),
                label: "Cancel",
                style: PillStyle.text,
                onPressed: () {},
                size: size,
              ),
            ],
          ),
        );
        expect(
          tester.getSize(find.byKey(const Key("fancy"))).height,
          size.height,
        );
        expect(
          tester.getSize(find.byKey(const Key("text"))).height,
          size.height,
        );
      });
    }

    testWidgets("the defaults: fancy large, the others regular", (
      tester,
    ) async {
      await _pump(
        tester,
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PrimaryPillButton(
              key: const Key("fancy"),
              label: "Share",
              onPressed: () {},
            ),
            PillButton(
              key: const Key("outlined"),
              label: "Help",
              onPressed: () {},
            ),
          ],
        ),
      );
      expect(tester.getSize(find.byKey(const Key("fancy"))).height, 56);
      expect(tester.getSize(find.byKey(const Key("outlined"))).height, 52);
    });

    testWidgets("large text makes a pill taller instead of clipping it", (
      tester,
    ) async {
      await _pump(
        tester,
        PrimaryPillButton(
          key: const Key("fancy"),
          label: "A rather long label that has to wrap at a large size",
          onPressed: () {},
          size: PillSize.regular,
        ),
        textScale: 2,
      );
      expect(
        tester.getSize(find.byKey(const Key("fancy"))).height,
        greaterThan(52),
      );
      expect(tester.takeException(), isNull);
    });
  });

  group("styles", () {
    testWidgets("every pill label is Alexandria 16 bold", (tester) async {
      await _pump(
        tester,
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PrimaryPillButton(label: "Primary", onPressed: () {}),
            for (final style in PillStyle.values)
              PillButton(label: style.name, style: style, onPressed: () {}),
          ],
        ),
      );
      for (final label in [
        "Primary",
        for (final style in PillStyle.values) style.name,
      ]) {
        // As drawn: the primary's style comes from an animated default.
        final style = tester
            .renderObject<RenderParagraph>(find.text(label))
            .text
            .style;
        expect(style?.fontFamily, contains("Alexandria"), reason: label);
        expect(style?.fontSize, 16, reason: label);
        expect(style?.fontWeight, FontWeight.w700, reason: label);
      }
    });

    testWidgets("a disabled pill is half transparent and does nothing", (
      tester,
    ) async {
      await _pump(
        tester,
        const PillButton(key: Key("off"), label: "Off", onPressed: null),
      );
      final opacity = tester.widget<Opacity>(
        find.ancestor(of: find.text("Off"), matching: find.byType(Opacity)),
      );
      expect(opacity.opacity, 0.5);
    });

    testWidgets("a disabled fancy pill is a solid neutral fill, no red", (
      tester,
    ) async {
      await _pump(
        tester,
        const PrimaryPillButton(label: "Next", onPressed: null),
      );
      await tester.pumpAndSettle();
      final palette = YiviPalette.of(tester.element(find.text("Next")));
      // Opaque: no Opacity around it, the neutral fill under it.
      expect(
        find.ancestor(of: find.text("Next"), matching: find.byType(Opacity)),
        findsNothing,
      );
      expect(
        tester
            .widgetList<ColoredBox>(
              find.ancestor(
                of: find.text("Next"),
                matching: find.byType(ColoredBox),
              ),
            )
            .map((b) => b.color),
        contains(palette.disabledFill),
      );
      // The red art is faded out, the label grey.
      final red = tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity));
      expect(red.opacity, 0);
      expect(
        tester
            .renderObject<RenderParagraph>(find.text("Next"))
            .text
            .style
            ?.color,
        palette.secondaryText,
      );
    });

    testWidgets("a fancy pill turns red when it can be pressed", (
      tester,
    ) async {
      await _pump(tester, PrimaryPillButton(label: "Next", onPressed: () {}));
      await tester.pumpAndSettle();
      expect(
        tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity,
        1,
      );
      expect(
        tester
            .renderObject<RenderParagraph>(find.text("Next"))
            .text
            .style
            ?.color,
        Colors.white,
      );
    });
  });

  group("small buttons", () {
    testWidgets("SmallPill: 32 high, at least 44 wide, Open Sans 13 semibold", (
      tester,
    ) async {
      var taps = 0;
      await _pump(
        tester,
        SmallPill(
          key: const Key("pill"),
          label: "Change",
          onPressed: () => taps++,
        ),
      );
      expect(tester.getSize(find.byKey(const Key("pill"))).height, 32);
      expect(
        tester.getSize(find.byKey(const Key("pill"))).width,
        greaterThanOrEqualTo(44),
      );
      expect(
        tester
            .getSize(
              find.descendant(
                of: find.byKey(const Key("pill")),
                matching: find.byType(Material),
              ),
            )
            .height,
        SmallPill.height,
      );
      final text = tester.widget<Text>(find.text("Change"));
      expect(text.style?.fontSize, 13);
      expect(text.style?.fontWeight, FontWeight.w600);
      await tester.tap(find.byKey(const Key("pill")));
      expect(taps, 1);
    });

    testWidgets("TextLink and PlainIconButton", (tester) async {
      await _pump(
        tester,
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextLink(
              key: const Key("link"),
              label: "Send again",
              onPressed: () {},
            ),
            YiviIconButton(
              key: const Key("icon"),
              icon: Icons.delete_outline_rounded,
              label: "Delete",
              danger: true,
              onTap: () {},
            ),
          ],
        ),
      );
      expect(
        tester.getSize(find.byKey(const Key("link"))).height,
        greaterThanOrEqualTo(44),
      );
      expect(tester.getSize(find.byKey(const Key("icon"))), const Size(44, 44));
      final link = tester.widget<Text>(find.text("Send again"));
      expect(link.style?.decoration, TextDecoration.none);
      expect(link.style?.fontWeight, FontWeight.w600);
    });
  });

  testWidgets("a round icon button is 44 across, solid, and fades", (
    tester,
  ) async {
    await _pump(
      tester,
      YiviIconButton(
        key: const Key("round"),
        icon: Icons.close,
        label: "Close",
        onTap: () {},
        opacity: 0.4,
        look: IconButtonLook.bar,
      ),
    );
    expect(
      tester.getSize(find.byKey(const Key("round"))),
      const Size(YiviIconButton.size, YiviIconButton.size),
    );
    expect(find.byType(BackdropFilter), findsNothing);
    expect(tester.widget<Opacity>(find.byType(Opacity)).opacity, 0.4);
  });
}

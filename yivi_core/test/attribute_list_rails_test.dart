import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/models/credential.dart";
import "package:yivi_core/src/screens/session/disclosure/disclosure_value_list.dart";
import "package:yivi_core/src/theme/yivi_palette.dart";
import "package:yivi_core/src/widgets/credential_card/attribute_groups/attribute_value_formatting.dart";
import "package:yivi_core/src/widgets/credential_card/attribute_list/pinned_path.dart";
import "package:yivi_core/src/widgets/credential_card/card_attribute_list.dart";

import "support/test_app.dart";

// The list of values with nested claims (design "Gegevenslijst"): no lines
// between values, a rail per level, a place per item, and the path of a
// deep row pinned under the page's bar.

Attribute _header(List<dynamic> path, String name) =>
    Attribute(claimPath: path, displayName: name);

Attribute _value(List<dynamic> path, String name, String value) => Attribute(
  claimPath: path,
  displayName: name,
  value: AttributeValue(type: AttributeType.string, string: value),
);

/// Four levels: faculties, their departments, their courses, and a course's
/// result. Every list has two items.
List<Attribute> _deep() => [
  _value(["institution"], "Institution", "Utrecht University"),
  _header(["faculties"], "Faculties"),
  for (var f = 0; f < 2; f++) ...[
    _value(["faculties", f, "name"], "Name", "F$f"),
    _header(["faculties", f, "departments"], "Departments"),
    for (var d = 0; d < 2; d++) ...[
      _value(["faculties", f, "departments", d, "name"], "Name", "D$f$d"),
      _header(["faculties", f, "departments", d, "courses"], "Courses"),
      for (var c = 0; c < 2; c++) ...[
        _value(
          ["faculties", f, "departments", d, "courses", c, "name"],
          "Name",
          "C$f$d$c",
        ),
        _header([
          "faculties",
          f,
          "departments",
          d,
          "courses",
          c,
          "result",
        ], "Result"),
        _value(
          ["faculties", f, "departments", d, "courses", c, "result", "grade"],
          "Grade",
          "G$f$d$c",
        ),
        _value(
          ["faculties", f, "departments", d, "courses", c, "result", "date"],
          "Date",
          "2019-0$f-$d$c",
        ),
      ],
    ],
  ],
];

List<Attribute> _flat(int n) => [
  for (var i = 0; i < n; i++) _value(["v$i"], "Label $i", "Value $i"),
];

double _left(WidgetTester tester, String text) =>
    tester.getTopLeft(find.text(text)).dx;

/// The rails: the painters of the nested blocks, with where they are.
List<Rect> _rails(WidgetTester tester) => [
  for (final e in find.byType(CustomPaint).evaluate())
    if ((e.widget as CustomPaint).painter?.runtimeType.toString() ==
        "_RailPainter")
      tester.getRect(find.byWidget(e.widget)),
];

void main() {
  group("a value", () {
    testWidgets("no lines between values", (tester) async {
      await tester.pumpWidget(scrollingTestApp(CardAttributeList(_flat(4))));
      await tester.pumpAndSettle();

      expect(
        find.byWidgetPredicate(
          (w) => w is Container && w.constraints?.maxHeight == 1,
        ),
        findsNothing,
      );
      // The name over its value, 2 between; 8 above and below a pair.
      final label = tester.getRect(find.text("Label 1"));
      final value = tester.getRect(find.text("Value 1"));
      expect(value.top - label.bottom, 2);
      expect(
        tester.getTopLeft(find.text("Label 2")).dy -
            tester.getBottomLeft(find.text("Value 1")).dy,
        16,
      );
    });

    testWidgets("pills have a tint fill and no outline", (tester) async {
      await tester.pumpWidget(
        scrollingTestApp(
          CardAttributeList([
            for (final (i, v) in ["NL", "BE"].indexed)
              Attribute(
                claimPath: ["nationalities", i],
                displayName: null,
                value: AttributeValue(type: AttributeType.string, string: v),
              ),
          ]),
        ),
      );
      await tester.pumpAndSettle();

      final pill = tester.widget<Container>(
        find
            .ancestor(
              of: find.text("NL"),
              matching: find.byWidgetPredicate(
                (w) => w is Container && w.decoration is ShapeDecoration,
              ),
            )
            .first,
      );
      final shape = (pill.decoration! as ShapeDecoration).shape;
      expect(shape, isA<StadiumBorder>());
      expect((shape as StadiumBorder).side, BorderSide.none);
      expect(
        (pill.decoration! as ShapeDecoration).color,
        YiviPalette.of(tester.element(find.text("NL"))).tint,
      );
    });
  });

  group("something inside something", () {
    testWidgets("indented 14 per level, on a rail", (tester) async {
      await tester.pumpWidget(scrollingTestApp(CardAttributeList(_deep())));
      await tester.pumpAndSettle();

      final top = _left(tester, "Institution");
      // A list's name with its count, at its own level.
      expect(find.text("Faculties (2)"), findsOneWidget);
      expect(_left(tester, "Faculties (2)"), top);
      // Its items one level in, theirs two, ...
      expect(_left(tester, "F0"), top + 14);
      expect(_left(tester, "D00"), top + 28);
      expect(_left(tester, "C000"), top + 42);
      expect(_left(tester, "G000"), top + 56);

      // A rail at the start of every level, 2 wide, in the divider colour.
      final rails = _rails(tester);
      expect(rails, isNotEmpty);
      final starts = {for (final r in rails) r.left};
      expect(starts, {top, top + 14, top + 28, top + 42});
    });

    testWidgets("each item has its own piece of rail, starting with its "
        "place; broken between items", (tester) async {
      await tester.pumpWidget(scrollingTestApp(CardAttributeList(_deep())));
      await tester.pumpAndSettle();

      final top = _left(tester, "Institution");
      final faculties = _rails(tester).where((r) => r.left == top).toList()
        ..sort((a, b) => a.top.compareTo(b.top));
      expect(faculties, hasLength(2));
      // 14 between the two pieces.
      expect(faculties[1].top - faculties[0].bottom, 14);
      // Each starts with its place: 12, semibold, grey.
      final place = find.text("1 of 2").first;
      // (In the middle of the first place's 22.)
      expect(tester.getTopLeft(place).dy, closeTo(faculties[0].top, 3));
      final style = tester.widget<Text>(place).style!;
      expect(style.fontSize, 12);
      expect(style.fontWeight, FontWeight.w600);
      expect(style.color, YiviPalette.of(tester.element(place)).secondaryText);
    });

    testWidgets("an object's rail starts right under its name and ends with "
        "its last value", (tester) async {
      await tester.pumpWidget(
        scrollingTestApp(
          CardAttributeList([
            _header(["address"], "Address"),
            _value(["address", "city"], "City", "Nijmegen"),
            _value(["address", "country"], "Country", "Netherlands"),
          ]),
        ),
      );
      await tester.pumpAndSettle();

      final rails = _rails(tester);
      expect(rails, hasLength(1));
      final block = rails.single;
      final painter =
          tester
                  .widget<CustomPaint>(
                    find.byWidgetPredicate(
                      (w) =>
                          w is CustomPaint &&
                          w.painter.runtimeType.toString() == "_RailPainter",
                    ),
                  )
                  .painter!
              as dynamic;
      // 2 into the block, down to 8 above its bottom: the bottom of the
      // last value.
      expect(painter.top, 2);
      expect(
        tester.getBottomLeft(find.text("Netherlands")).dy,
        block.bottom - 8,
      );
      expect(
        tester.getBottomLeft(find.text("Address")).dy,
        closeTo(block.top - 2, 1),
      );
      expect(
        painter.color,
        AttributeColors.of(tester.element(find.text("City"))).divider,
      );
    });

    testWidgets("rails at the start in a right-to-left language", (
      tester,
    ) async {
      await tester.pumpWidget(
        scrollingTestApp(
          Directionality(
            textDirection: TextDirection.rtl,
            child: CardAttributeList([
              _header(["address"], "Address"),
              _value(["address", "city"], "City", "Nijmegen"),
            ]),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final name = tester.getRect(find.text("Address"));
      final city = tester.getRect(find.text("City"));
      expect(city.right, name.right - 14);
    });

    testWidgets("folded, a name is over one line of what it holds", (
      tester,
    ) async {
      await tester.pumpWidget(scrollingTestApp(CardAttributeList(_deep())));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.expand_more_rounded), findsWidgets);
      await tester.tap(find.text("Faculties (2)"));
      await tester.pumpAndSettle();
      expect(find.text("F0, F1"), findsOneWidget);
      expect(_rails(tester), isEmpty);
    });

    testWidgets("where nothing folds: no chevrons, the same layout", (
      tester,
    ) async {
      await tester.pumpWidget(
        scrollingTestApp(CardAttributeList(_deep(), disclosure: true)),
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.expand_more_rounded), findsNothing);
      final top = _left(tester, "Institution");
      expect(_left(tester, "G000"), top + 56);
      expect(find.text("1 of 2"), findsWidgets);
    });
  });

  group("keeping your place", () {
    // The page's bar ends 52 down (no status bar in a test); the strip is 8
    // under it, 36 high.
    const bar = 52.0;

    Future<ScrollController> pumpPage(
      WidgetTester tester,
      List<Attribute> attributes,
    ) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        testApp(
          Scaffold(
            body: ListView(
              controller: controller,
              padding: const EdgeInsets.fromLTRB(16, bar + 12, 16, 600),
              children: [
                DisclosureValueCard(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: CardAttributeList(attributes),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return controller;
    }

    final strip = find.byKey(PinnedPathFrame.stripKey);

    String path(WidgetTester tester) => tester
        .widgetList<Text>(
          find.descendant(of: strip, matching: find.byType(Text)),
        )
        .map((t) => t.data)
        .join(" ");

    /// Scrolls so the top of [text] is just under the strip.
    Future<void> scrollTo(
      WidgetTester tester,
      ScrollController controller,
      String text,
    ) async {
      final y = tester.getTopLeft(find.text(text)).dy;
      controller.jumpTo(controller.offset + y - (bar + 8 + 36 + 4));
      await tester.pump();
    }

    testWidgets("none at the top", (tester) async {
      await pumpPage(tester, _deep());
      expect(strip, findsNothing);
    });

    testWidgets("the path of a deep row: the outermost name, then the "
        "nearest two", (tester) async {
      final controller = await pumpPage(tester, _deep());
      await scrollTo(tester, controller, "G000");

      expect(strip, findsOneWidget);
      expect(path(tester), "Faculties 1/2 › … › Courses 1/2 › Result");
      // The last part in the text colour, semibold.
      final last = tester.widget<Text>(
        find.descendant(of: strip, matching: find.text("Result")),
      );
      expect(last.style?.fontWeight, FontWeight.w600);
      // Against the bar, no room between them; inside the white card, 36
      // high.
      final rect = tester.getRect(strip);
      expect(rect.top, bar);
      expect(rect.height, 36);
      expect(
        rect.width,
        tester.getSize(find.byType(DisclosureValueCard)).width,
      );
    });

    testWidgets("a short path is shown whole", (tester) async {
      final controller = await pumpPage(tester, _deep());
      await scrollTo(tester, controller, "D00");
      expect(path(tester), "Faculties 1/2 › Departments 1/2");
    });

    testWidgets("none while the row at the top is not nested", (tester) async {
      final controller = await pumpPage(tester, _flat(30));
      await scrollTo(tester, controller, "Value 20");
      expect(strip, findsNothing);
    });

    testWidgets("tapping it goes back to the start of the structure", (
      tester,
    ) async {
      final controller = await pumpPage(tester, _deep());
      await scrollTo(tester, controller, "G110");
      expect(path(tester), startsWith("Faculties 2/2"));

      await tester.tap(strip);
      await tester.pumpAndSettle();
      // The structure's name is back under the bar, 12 below it.
      final name = find.text("Faculties (2)");
      expect(name.hitTestable(), findsOneWidget);
      expect(tester.getTopLeft(name).dy, greaterThan(bar));
      expect(tester.getTopLeft(name).dy, lessThan(bar + 40));
      expect(strip, findsNothing);
    });

    testWidgets("in a table: the table's name", (tester) async {
      Attribute attr(String id, AttributeValue value) =>
          Attribute(claimPath: [id], displayName: id, value: value);
      const codes = ["AM", "A1", "A2", "A", "B1", "B", "BE", "C1", "C"];
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        testApp(
          Scaffold(
            body: ListView(
              controller: controller,
              padding: const EdgeInsets.fromLTRB(16, bar + 12, 16, 600),
              children: [
                DisclosureValueCard(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: CardAttributeList([
                        _value(["documentNumber"], "Number", "5021478903"),
                        for (final code in codes) ...[
                          attr(
                            "category$code",
                            AttributeValue(
                              type: AttributeType.boolean,
                              boolValue: true,
                            ),
                          ),
                          attr(
                            "category${code}DateOfIssue",
                            AttributeValue(
                              type: AttributeType.string,
                              string: "2012-03-12",
                            ),
                          ),
                        ],
                      ], credentialId: "pbdf-staging.pbdf.drivinglicence"),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(strip, findsNothing);

      await scrollTo(tester, controller, "C1");
      expect(path(tester), "Driving licence categories");
    });

    testWidgets("it leaves with the card", (tester) async {
      final controller = await pumpPage(tester, _deep());
      await scrollTo(tester, controller, "2019-01-11");
      // The card's bottom 30 under the bar: the strip goes up with it.
      final card = find.byType(DisclosureValueCard);
      controller.jumpTo(
        controller.offset + tester.getRect(card).bottom - (bar + 30),
      );
      await tester.pump();
      expect(strip, findsOneWidget);
      expect(tester.getRect(strip).bottom, tester.getRect(card).bottom);
      expect(tester.getRect(strip).top, lessThan(bar + 8));
    });
  });
}

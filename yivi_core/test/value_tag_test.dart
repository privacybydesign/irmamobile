import "package:flutter/rendering.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/widgets/credential_card/attribute_list/value_tag.dart";

import "support/test_app.dart";

/// A tag is one line: too long for the room, its text ends in "…"; beside a
/// value it goes to the next line first.
void main() {
  final long = "Asked: Province ${"Gelderland, " * 8}";

  Future<void> pump(WidgetTester tester, Widget child) => pumpTestApp(
    tester,
    Center(
      child: SizedBox(
        width: 240,
        child: Align(alignment: Alignment.topLeft, child: child),
      ),
    ),
  );

  testWidgets("too long: cut, still 24 high", (tester) async {
    await pump(tester, ValueTag(text: long, tone: ValueTagTone.asked));
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(ValueTag)), const Size(240, 24));
    expect(
      tester.renderObject<RenderParagraph>(find.text(long)).didExceedMaxLines,
      isTrue,
    );
  });

  testWidgets("beside a value without room: on the next line, whole", (
    tester,
  ) async {
    await pump(
      tester,
      const Wrap(
        children: [
          SizedBox(key: Key("value"), width: 200, height: 20),
          ValueTag(text: "Asked: Yes", tone: ValueTagTone.asked),
        ],
      ),
    );
    final tag = tester.getRect(find.byType(ValueTag));
    expect(tag.top, tester.getRect(find.byKey(const Key("value"))).bottom);
    expect(
      tester
          .renderObject<RenderParagraph>(find.text("Asked: Yes"))
          .didExceedMaxLines,
      isFalse,
    );
  });
}

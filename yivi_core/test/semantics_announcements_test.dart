import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/widgets/feedback/announced.dart";

// What a screen reader is told about a change it is not on: said once the
// text has stood for a moment, not per letter typed, and not when it is
// first shown.

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets("a result text is said once it has settled", (tester) async {
    final said = <String>[];
    tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler<dynamic>(
      SystemChannels.accessibility,
      (message) async {
        final m = message as Map;
        if (m["type"] == "announce") {
          said.add((m["data"] as Map)["message"] as String);
        }
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger
          .setMockDecodedMessageHandler<dynamic>(
            SystemChannels.accessibility,
            null,
          ),
    );

    Future<void> show(String? text) =>
        tester.pumpWidget(MaterialApp(home: Announced(text: text)));

    // First shown: nothing.
    await show("3 results");
    await tester.pump(const Duration(seconds: 1));
    expect(said, isEmpty);

    // Changing per letter: only the last one, once it stands.
    await show("2 results");
    await tester.pump(const Duration(milliseconds: 200));
    await show("1 result");
    await tester.pump(const Duration(milliseconds: 200));
    expect(said, isEmpty);
    await tester.pump(const Duration(seconds: 1));
    expect(said, ["1 result"]);

    // The search ends: nothing.
    await show(null);
    await tester.pump(const Duration(seconds: 1));
    expect(said, ["1 result"]);
  });
}

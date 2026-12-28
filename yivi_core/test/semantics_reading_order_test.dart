import "package:flutter/semantics.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/widgets/bars/scroll_edge.dart";

import "support/test_app.dart";

// A page's content starts at the top of the screen, behind its bar. A screen
// reader still reads the bar first.

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets("the bar is read before what scrolls under it", (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      testApp(
        Scaffold(
          body: ScrollEdge(
            height: 56,
            bar: const [
              Positioned(top: 8, right: 8, child: Text("In the bar")),
            ],
            child: ListView(children: const [Text("On the page")]),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final read = <String>[];
    void walk(SemanticsNode node) {
      if (node.label.isNotEmpty) read.add(node.label);
      node
          .debugListChildrenInOrder(DebugSemanticsDumpOrder.traversalOrder)
          .forEach(walk);
    }

    walk(tester.getSemantics(find.byType(ScrollEdge)));
    expect(read, ["In the bar", "On the page"]);
    handle.dispose();
  });
}

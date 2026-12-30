import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/widgets/surfaces/row_highlight.dart";

/// The opacity of each line between the rows of the group [of] (default:
/// all on screen), top to bottom.
List<double> lineOpacities(WidgetTester tester, {Finder? of}) {
  final lines = find.byType(RowLine);
  return [
    for (final line in tester.widgetList<RowLine>(
      of == null ? lines : find.descendant(of: of, matching: lines),
    ))
      tester
          .widget<AnimatedOpacity>(
            find.descendant(
              of: find.byWidget(line),
              matching: find.byType(AnimatedOpacity),
            ),
          )
          .opacity,
  ];
}

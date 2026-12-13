import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:yivi_core/src/models/credential.dart";
import "package:yivi_core/src/providers/wallet_cards_provider.dart";

/// A wallet that holds [items], in that order.
class FixedOrder extends CredentialOrderController {
  FixedOrder([this.items = const []]);

  final List<Credential> items;

  @override
  Future<List<Credential>> build() async => items;
}

/// Picks [view] ("stack", "list", ...) in the Data tab's arrange menu.
Future<void> pickView(WidgetTester tester, String view) async {
  await tester.tap(find.byKey(const Key("wallet_arrange")));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(Key("wallet_view_$view")));
}

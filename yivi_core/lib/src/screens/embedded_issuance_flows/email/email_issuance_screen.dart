import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:go_router/go_router.dart";
import "package:material_ui/material_ui.dart";

import "../../../providers/email_issuance_provider.dart";
import "../../../theme/theme.dart";
import "../../../util/navigation.dart";
import "../../../widgets/irma_app_bar.dart";
import "../../../widgets/irma_bottom_bar.dart";
import "widgets/enter_email_screen.dart";

// ==========================================================

class EmailIssuanceScreen extends ConsumerWidget {
  const EmailIssuanceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(emailIssuanceProvider, (prev, next) {
      if (prev?.stage == .waiting && next.stage == .enteringVerificationCode) {
        context.pushReplacementVerifyEmailScreen(
          VerifyEmailRouteParams(email: next.email),
        );
      }
    });

    return switch (ref.watch(emailIssuanceProvider).stage) {
      .enteringEmail => EnterEmailScreen(),
      .waiting || .enteringVerificationCode => EmailWaitingScreen(),
    };
  }
}

class EmailWaitingScreen extends StatelessWidget {
  const EmailWaitingScreen();

  @override
  Widget build(BuildContext context) {
    final theme = IrmaTheme.of(context);
    return Scaffold(
      appBar: IrmaAppBar(
        titleTranslationKey: "email_issuance.enter_email.title",
      ),
      body: Padding(
        padding: .all(theme.defaultSpacing),
        child: Center(child: CircularProgressIndicator()),
      ),
      bottomNavigationBar: IrmaBottomBar(
        secondaryButtonLabel: "email_issuance.enter_email.back_button",
        onSecondaryPressed: context.pop,
      ),
    );
  }
}

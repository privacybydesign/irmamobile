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
    final stage = ref.watch(emailIssuanceProvider).stage;

    // Replacing works on the top route, so wait until that is this screen: a
    // session may have opened over it. It is built again when it is on top.
    if (stage == .enteringVerificationCode &&
        ModalRoute.of(context)!.isCurrent) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted || !ModalRoute.of(context)!.isCurrent) return;
        context.pushReplacementVerifyEmailScreen(
          VerifyEmailRouteParams(email: ref.read(emailIssuanceProvider).email),
        );
      });
    }

    return switch (stage) {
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

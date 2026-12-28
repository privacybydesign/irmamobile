import "package:material_ui/material_ui.dart";

import "../../../theme/theme.dart";
import "../../../widgets/yivi_themed_button.dart";

class EnrollmentNavBar extends StatelessWidget {
  final VoidCallback? onContinue;

  const EnrollmentNavBar({super.key, this.onContinue});

  @override
  Widget build(BuildContext context) {
    final theme = IrmaTheme.of(context);

    return SafeArea(
      child: Semantics(
        button: true,
        child: Container(
          height: 100,
          color: theme.themeData.colorScheme.surface,
          padding: EdgeInsets.all(theme.mediumSpacing),
          child: Row(
            mainAxisSize: MainAxisSize.max,
            mainAxisAlignment: MainAxisAlignment.end,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const Spacer(),
              Expanded(
                child: YiviThemedButton(
                  key: const Key("enrollment_next_button"),
                  label: "ui.next",
                  onPressed: onContinue,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

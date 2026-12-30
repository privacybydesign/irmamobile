import "package:flutter/scheduler.dart";
import "package:material_ui/material_ui.dart";

import "../../theme/yivi_palette.dart";
import "../../theme/yivi_space.dart";
import "../../util/adaptive_layout.dart";
import "../../util/text_fit.dart";
import "../buttons/pill_buttons.dart";
import "../feedback/spinner.dart";
import "sheet.dart";
import "sheet_layout.dart";

/// The buttons of a step in a sheet, side by side so they take little height:
/// the way back ([secondaryLabel], a text pill like every other Cancel) on
/// the left and the way on
/// ([primaryLabel], the fancy red button) on the right, always equally wide.
/// With only one of them it takes the whole width. A label that wraps (at a
/// large text size) makes both buttons taller, never just one.
///
/// A tap on them keeps the keyboard up ([_SheetKeepsKeyboard]).
class SheetActionRow extends StatelessWidget {
  final String? primaryLabel;

  /// Shown in the primary button instead of [primaryLabel] when that would
  /// not fit on one line.
  final String? primaryShortLabel;
  final VoidCallback? onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  /// Shown in the primary button before its label, e.g. a spinner while busy.
  final Widget? primaryLeading;

  final Key? primaryKey;
  final Key? secondaryKey;

  /// The way on as a neutral (grey) pill (see [SheetAction.neutral]).
  final bool primaryNeutral;

  /// Both buttons are this tall, so the row reads as one.
  static const double height = PillSize.regularHeight;

  const SheetActionRow({
    super.key,
    this.primaryLabel,
    this.primaryShortLabel,
    this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
    this.primaryLeading,
    this.primaryKey,
    this.secondaryKey,
    this.primaryNeutral = false,
  }) : assert(
         primaryLabel != null || secondaryLabel != null,
         "a row needs at least one button",
       );

  /// The way on [primary] and the other choice [secondary]; a row without
  /// either keeps its room.
  SheetActionRow.of(SheetAction? primary, {super.key, SheetAction? secondary})
    : primaryKey = primary?.key,
      primaryLabel = primary == null && secondary == null
          ? " "
          : primary?.label,
      primaryShortLabel = primary?.shortLabel,
      onPrimary = primary?.whenEnabled,
      primaryLeading = primary?.busy ?? false ? const Spinner.onButton() : null,
      primaryNeutral = primary?.neutral ?? false,
      secondaryKey = secondary?.key,
      secondaryLabel = secondary?.label,
      onSecondary = secondary?.whenEnabled;

  /// The width of the way on in landscape, at the right of the footer.
  static const double landscapeWidth = 320;

  @override
  Widget build(BuildContext context) {
    final short = primaryShortLabel;
    if (short == null || primaryLabel == null) {
      return _row(context, primaryLabel);
    }
    // The label on one line, or the short one: decided from the row's
    // width (the button itself sits in an IntrinsicHeight, where it cannot
    // measure itself).
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = useSheetColumns(context) && !SheetSplit.isIn(context);
        final button = columns
            ? landscapeWidth
            : secondaryLabel == null
            ? constraints.maxWidth
            : (constraints.maxWidth - YiviSpace.x8) / 2;
        final style = PillSize.labelStyle(YiviPalette.of(context));
        return _row(
          context,
          labelThatFits(
            context,
            full: primaryLabel!,
            short: short,
            style: style,
            width:
                button -
                2 * PillSize.labelSide -
                (primaryLeading == null ? 0 : 24),
          ),
        );
      },
    );
  }

  Widget _row(BuildContext context, String? primary) {
    final secondary = secondaryLabel;
    final secondaryButton = secondary == null
        ? null
        : PillButton(
            key: secondaryKey,
            label: secondary,
            onPressed: onSecondary,
            style: PillStyle.text,
            size: PillSize.regular,
          );
    final primaryButton = primary == null
        ? null
        : primaryNeutral
        ? PillButton(
            key: primaryKey,
            label: primary,
            onPressed: onPrimary,
            style: PillStyle.neutral,
            size: PillSize.regular,
          )
        : PrimaryPillButton(
            key: primaryKey,
            label: primary,
            onPressed: onPrimary,
            leading: primaryLeading,
            size: PillSize.regular,
          );
    // In the left column of a [SheetSplit] they take its width, side by
    // side, as in portrait.
    if (useSheetColumns(context) && !SheetSplit.isIn(context)) {
      // A phone held sideways: the way on at the right, 320 wide, the way
      // back as text to its left.
      return _SheetKeepsKeyboard(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          spacing: YiviSpace.x12,
          children: [
            if (secondaryButton != null)
              Flexible(
                child: SizedBox(height: height, child: secondaryButton),
              ),
            if (primaryButton != null)
              SizedBox(width: landscapeWidth, child: primaryButton),
          ],
        ),
      );
    }
    return _SheetKeepsKeyboard(
      child: IntrinsicHeight(
        child: Row(
          spacing: YiviSpace.x8,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (secondaryButton != null) Expanded(child: secondaryButton),
            if (primaryButton != null) Expanded(child: primaryButton),
          ],
        ),
      ),
    );
  }
}

/// A sheet's buttons ([SheetActionRow], [SheetBarButton]) are part of its
/// text fields' tap region: a tap on one is not a tap outside the field
/// (which puts the keyboard away, see `UnfocusOnTapOutside`). "Send code"
/// keeps the keyboard up while the code is sent, so it goes on to the code
/// boxes without going down and up. Where the next page has no field the
/// keyboard still goes: the page under it gives up its focus.
class _SheetKeepsKeyboard extends StatelessWidget {
  final Widget child;

  const _SheetKeepsKeyboard({required this.child});

  @override
  Widget build(BuildContext context) => TextFieldTapRegion(child: child);
}

/// The way on of a sheet page, as data: where it shows is the page's
/// business ([SheetPage.action]). On a phone held upright it is the
/// wide button at the bottom, right above the keyboard; everywhere else
/// (sideways, on a tablet) the capsule at the top right of the bar
/// ([SheetBarButton]), where the keyboard never covers it. A page has one
/// at most; other choices are links in its content.
@immutable
class SheetAction {
  final String label;

  /// Shown instead of [label] when that would not fit on one line (a long
  /// name in it); screen readers still hear [label].
  final String? shortLabel;

  /// Null: greyed out (the step is not ready, or finishes by itself).
  final VoidCallback? onTap;

  /// Under way: a spinner before the label, and greyed out.
  final bool busy;

  /// For tests to find it, wherever it shows.
  final Key? key;

  /// A neutral (grey) button instead of the red one: the way on that goes
  /// ahead anyway, after a warning ("Add anyway").
  final bool neutral;

  const SheetAction({
    required this.label,
    this.shortLabel,
    this.onTap,
    this.busy = false,
    this.key,
    this.neutral = false,
  });

  /// Whether it is ready to be tapped.
  bool get enabled => onTap != null && !busy;

  /// [onTap] while it is [enabled].
  VoidCallback? get whenEnabled => enabled ? onTap : null;

  /// Whether [other] looks the same (its callback aside).
  bool looksLike(SheetAction? other) =>
      other != null &&
      other.label == label &&
      other.shortLabel == shortLabel &&
      other.busy == busy &&
      other.enabled == enabled &&
      other.key == key &&
      other.neutral == neutral;
}

/// Where screens that are not the sheet page itself (the document screens,
/// in a navigator of their own inside the page) put their way on: the page
/// shows the slot's [action] in its bar when it has none of its own. On a
/// phone held upright a page that [takesBottom] shows [action] and
/// [secondary] in its own bottom bar, which stays put while the screens
/// change (only the labels change, as the title does).
class SheetActionSlot extends ChangeNotifier {
  SheetAction? _action;
  SheetAction? _secondary;
  Object? _owner;

  /// The page shows the slot's buttons at its bottom on a phone held
  /// upright (`SheetPage.slotBottom`).
  bool takesBottom = false;

  SheetAction? get action => _action;

  /// The other choice next to [action] at the bottom (upright only).
  SheetAction? get secondary => _secondary;

  /// Who put the [action] there (see [set]).
  Object? get owner => _owner;

  /// Puts [action] in the slot (null clears it), for [owner]. Safe to call
  /// from a build: a change that shows is told after the frame; a new
  /// callback alone is taken without a rebuild (the bar's button calls the
  /// latest one).
  void set(SheetAction? action, {SheetAction? secondary, Object? owner}) {
    bool differs(SheetAction? a, SheetAction? b) =>
        a == null ? b != null : !a.looksLike(b);
    final shows = differs(action, _action) || differs(secondary, _secondary);
    _action = action;
    _secondary = secondary;
    _owner = action == null && secondary == null ? null : owner;
    if (!shows) return;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (_alive) notifyListeners();
    });
  }

  bool _alive = true;

  @override
  void dispose() {
    _alive = false;
    super.dispose();
  }

  /// The slot of the sheet page around [context], if any.
  static SheetActionSlot? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<SheetActionSlotScope>()?.slot;
}

/// Hands the page's [SheetActionSlot] to the screens inside it.
class SheetActionSlotScope extends InheritedWidget {
  final SheetActionSlot slot;

  const SheetActionSlotScope({
    super.key,
    required this.slot,
    required super.child,
  });

  @override
  bool updateShouldNotify(SheetActionSlotScope old) => old.slot != slot;
}

/// A sheet's way on in its bar: a capsule in the faceted red, as wide as
/// its label, greyed out while [SheetAction.enabled] is false.
class SheetBarButton extends StatelessWidget {
  final SheetAction action;

  /// Called instead of the action's own callback (the slot's latest one).
  final VoidCallback? onTap;

  const SheetBarButton({super.key, required this.action, this.onTap});

  @override
  Widget build(BuildContext context) => _SheetKeepsKeyboard(
    child: PrimaryPillButton(
      key: action.key,
      label: action.label,
      shortLabel: action.shortLabel,
      onPressed: action.enabled ? (onTap ?? action.onTap) : null,
      size: PillSize.bar,
      leading: action.busy ? const Spinner.onButton(size: 14) : null,
    ),
  );
}

/// Puts [action] in the [SheetActionSlot] of the sheet page around it while
/// its route is the current one (a document screen in the page's own
/// navigator), and shows [child] in its place. A screen that becomes
/// current again (the one above it popped) puts its action back; one that
/// goes takes its action with it, unless another put one there since.
class SheetSlotAction extends StatefulWidget {
  final SheetAction? action;

  /// See [SheetActionSlot.secondary].
  final SheetAction? secondary;
  final Widget child;

  const SheetSlotAction({
    super.key,
    required this.action,
    this.secondary,
    this.child = const SizedBox.shrink(),
  });

  /// Whether the screen at [context] puts its buttons in the bottom bar of
  /// the sheet page around it ([SheetActionSlot.takesBottom]).
  static bool atBottom(BuildContext context) =>
      SheetActionSlot.maybeOf(context)?.takesBottom ?? false;

  @override
  State<SheetSlotAction> createState() => _SheetSlotActionState();
}

class _SheetSlotActionState extends State<SheetSlotAction> {
  SheetActionSlot? _slot;

  @override
  Widget build(BuildContext context) {
    final slot = _slot = SheetActionSlot.maybeOf(context);
    if (slot != null && (ModalRoute.isCurrentOf(context) ?? true)) {
      slot.set(widget.action, secondary: widget.secondary, owner: this);
    }
    return widget.child;
  }

  @override
  void dispose() {
    // Only what this one put there: a screen that rebuilt in another place
    // (or another screen) may have taken the slot since.
    final slot = _slot;
    if (slot != null && identical(slot.owner, this)) slot.set(null);
    super.dispose();
  }
}

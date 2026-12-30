part of "add_first_page.dart";

/// Why a card cannot be added: it cannot be renewed, or Yivi cannot add it
/// (get it from its issuer first).
String _blockedReason(BuildContext context, AddStepRow row, String issuer) {
  final t = context.tr;
  return row.problem != null
      ? t("share.blocked.cant_renew", {
          "problem": problemWord(context, row.problem!),
          "issuer": issuer,
        })
      : issuer.isEmpty
      ? t("share.blocked.cant_add_unknown")
      : t("share.blocked.cant_add", {"issuer": issuer});
}

/// What a row of the add step says: its title (the card names), the line
/// under it and its tone, and the blue tags of what is asked.
class _Words {
  final String title;
  final String? sub;
  final _Tone tone;
  final List<String> asked;

  const _Words(this.title, this.sub, this.tone, this.asked);
}

_Words _wordsOf(BuildContext context, DisclosurePlan plan, AddStepRow row) {
  final t = context.tr;
  final choice = plan.choices[row.choice];
  String orList(List<String> xs) => joinOr(context, xs);

  final String title;
  String? sub;
  var tone = _Tone.plain;
  final asked = <String>[];
  // What is in the app instead of the value asked: it, in red, and the
  // value asked.
  void inApp(OtherValue o) {
    sub = t("share.addstep.in_app", {
      "name": o.have.effectiveDisplayName,
      "value": localizedAttributeText(context, o.have.value) ?? "",
    });
    tone = _Tone.bad;
    asked.add(askedText(context, o.asked));
  }

  switch (row.state) {
    case AddRowState.done:
      final option = choice.options[row.doneOption!];
      title = slotNames(option.slots);
      sub = t("share.addstep.added");
      tone = _Tone.ok;
    case AddRowState.blocked:
      final slot = row.blockedSlot;
      final d = slot == null ? null : addableFor(slot);
      title = slot == null ? "" : addName(slot);
      final issuer = d?.issuer.name ?? "";
      // Under the name, what to do: the block under the rows says to open
      // the request again.
      sub = row.problem != null || issuer.isEmpty
          ? _blockedReason(context, row, issuer)
          : t("share.blocked.get_first", {"issuer": issuer});
    case AddRowState.oneWay:
      final way = row.ways.single;
      final option = choice.options[way.option];
      title = slotNames(option.slots, toAdd: true);
      if (row.otherValue case final o?) {
        inApp(o);
      } else if (row.problem case final p?) {
        sub = t("share.problem.add_again", {
          "problem": problemWord(context, p),
        });
        tone = _Tone.bad;
      } else if (row.together case (final have, final total)) {
        sub = t("share.addstep.together", {"have": "$have", "total": "$total"});
      } else {
        sub = addableFor(way.todo.first)?.issuer.name;
      }
    case AddRowState.severalCards:
      title = orList([for (final w in row.ways) addName(w.todo.first)]);
      if (row.problemWay case final w?) {
        sub = t("share.problem.one_of_bad", {
          "name": addName(w.todo.first),
          "problem": inSentenceOf(context, problemWord(context, w.problem!)),
        });
        tone = _Tone.bad;
      } else if (row.otherValue case final o?) {
        inApp(o);
      } else {
        sub = t("share.addstep.one_enough");
      }
    case AddRowState.severalThings:
      title = t("share.addstep.ways", {
        "count": countWord(context, row.ways.length),
      });
      sub = optionNames([
        for (final w in row.ways) choice.options[w.option],
      ], toAdd: true);
  }
  if (row.otherValue == null) {
    for (final a in row.asked) {
      asked.add(askedText(context, a));
    }
  }
  return _Words(title, sub, tone, [
    for (final a in asked)
      if (a.isNotEmpty) a,
  ]);
}

/// The style of the line under a card's name.
TextStyle _subStyle(YiviPalette palette, _Tone tone, double size) => palette
    .body(size, weight: tone == _Tone.plain ? FontWeight.w400 : FontWeight.w600)
    .copyWith(
      color: switch (tone) {
        _Tone.plain => palette.secondaryText,
        _Tone.ok => palette.successTextInk,
        _Tone.bad => palette.errorText,
      },
    );

enum _Tone { plain, ok, bad }

/// The blue tag of what is asked of a value.
class _AskedTagChip extends StatelessWidget {
  final String text;
  const _AskedTagChip({required this.text});

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    return Container(
      key: const Key("add_step_asked"),
      margin: const EdgeInsets.only(top: YiviSpace.x4),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: palette.infoSurface,
        borderRadius: YiviCorners.chipRadius,
      ),
      child: Text(
        text,
        style: palette
            .body(12.5, weight: FontWeight.w600)
            .copyWith(height: 18 / 12.5, color: palette.link),
      ),
    );
  }
}

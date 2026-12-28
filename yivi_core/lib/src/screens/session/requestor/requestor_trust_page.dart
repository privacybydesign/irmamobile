import "package:material_ui/material_ui.dart";

import "../../../models/credential.dart";
import "../../../models/requestor_trust.dart";
import "../../../providers/irma_repository_provider.dart";
import "../../../theme/yivi_corners.dart";
import "../../../theme/yivi_palette.dart";
import "../../../theme/yivi_space.dart";
import "../../../util/adaptive_layout.dart";
import "../../../util/i18n.dart";
import "../../../util/pushed_routes.dart";
import "../../../util/string.dart";
import "../../../widgets/bars/app_bar.dart";
import "../../../widgets/layout/column_page.dart";
import "../../../widgets/layout/column_stack.dart";
import "../../../widgets/layout/fill_scroll_view.dart";
import "../../../widgets/sheet/sheet.dart";
import "../../../widgets/sheet/sheet_layout.dart";
import "../../../widgets/surfaces/about_row.dart";
import "../../../widgets/surfaces/icon_square.dart";
import "../../../widgets/surfaces/list_row.dart";
import "../../../widgets/surfaces/surface_card.dart";
import "../../../widgets/text/section_header.dart";
import "../layout/session_layout.dart";
import "../layout/session_scaffold.dart";
import "../models/technical_details.dart";
import "requestor_card.dart";
import "technical_details_page.dart";

const _portal = "https://portal.yivi.app";
const _euTrustedList =
    "https://eidas.ec.europa.eu/efda/trust-services/browse/eidas/tls";

/// What it means that [requestor] is (or is not) vouched for: the party's
/// page, pushed over the page whose card ([RequestorCard]) was tapped, with
/// a back arrow. With [technicalDetails] it ends with a row that pushes
/// them as a further page.
///
/// [onDontShare] is "Don't share" for a party nobody vouches for: it closes
/// the request. [issuer]: about the issuer of a card being added (see
/// [RequestorTrustPage.issuer]). [past]: opened from the activity, about a
/// request that is over (see [RequestorTrustPage.past]); [technicalIntro]
/// is then the technical details' own first line.
///
/// With [logoHeroTag] the logo is a hero from the card's logo
/// ([RequestorLogo.heroTag]): it grows into the page as it slides in, and
/// goes back as it goes, also following the finger of a swipe back.
///
/// With [routes] the page goes when the screen that pushed it goes (a
/// request that ends while it is open).
///
/// [column]: the page is the right column of a request whose left column,
/// who asks, is held beside it (see [RequestorTrustPage.column]).
///
/// [wrap] goes around the page (what hands it to a home tab's column stack
/// when the phone turns sideways).
Future<void> pushRequestorTrustPage({
  required BuildContext context,
  required TrustedParty requestor,
  VoidCallback? onDontShare,
  List<TechGroup>? technicalDetails,
  bool issuer = false,
  bool past = false,
  String? technicalIntro,
  Object? logoHeroTag,
  PushedRoutes? routes,
  bool column = false,
  Widget Function(Widget page)? wrap,
}) {
  final route = MaterialPageRoute<void>(
    builder: (_) => (wrap ?? (page) => page)(
      RequestorTrustPage(
        requestor: requestor,
        onDontShare: onDontShare,
        technicalDetails: technicalDetails,
        technicalIntro: technicalIntro,
        issuer: issuer,
        past: past,
        logoHeroTag: logoHeroTag,
        routes: routes,
        column: column,
      ),
    ),
  );
  return PushedRoutes.pushOn(routes, context, route);
}

/// The party's page: who it is (the logo, the name, who vouches and the
/// website), what that means in two facts, what you can do, a few faint
/// facts about the party, and the links. One page wherever it opens, with
/// the logo as a hero from the card that was tapped ([logoHeroTag]).
///
/// Pushed as a page of its own ([pushRequestorTrustPage]) it has a back
/// arrow; upright it scrolls under the bar; held sideways and on a tablet
/// who it is is in the panel at the left and the facts scroll at the right.
///
/// As one of a sheet's pages ([SheetPages], the issuer of a card being
/// added) it is a [SheetPage] with the sheet's bar: no title, the back arrow
/// calls [onBack], and the technical details are a further page of the
/// sheet ([onTechnicalDetails]).
class RequestorTrustPage extends StatelessWidget {
  final TrustedParty requestor;
  final VoidCallback? onDontShare;
  final List<TechGroup>? technicalDetails;

  /// About the issuer of a card being added rather than a party that asks:
  /// what you take responsibility for is adding, and there is no request
  /// to stop or a registration to ask for.
  final bool issuer;

  /// About a request that is over (opened from its activity): nothing to
  /// decide and no request to stop, so no "You still decide" and no "Don't
  /// share".
  final bool past;

  /// The technical details' first line, in place of the one for a request
  /// in progress.
  final String? technicalIntro;
  final Object? logoHeroTag;
  final PushedRoutes? routes;

  /// In a sheet: back to the page under it.
  final VoidCallback? onBack;

  /// In a sheet: opens the technical details as its next page; no row for
  /// them when null.
  final VoidCallback? onTechnicalDetails;

  /// The right column of a request held sideways or on a tablet, beside
  /// who asks (held in the left column): the back arrow, a title, and
  /// what it means; not who it is again.
  final bool column;

  /// A column of a home tab beside the rail ([ColumnStack]): the issuer of
  /// a card, the party of an activity entry. Who it is and what that means
  /// in one column under the column's bar, which shows the party's name
  /// once that has scrolled under it; the technical details open as the
  /// next column.
  final bool homeColumn;

  const RequestorTrustPage({
    super.key,
    required this.requestor,
    this.onDontShare,
    this.technicalDetails,
    this.technicalIntro,
    this.issuer = false,
    this.past = false,
    this.logoHeroTag,
    this.routes,
    this.onBack,
    this.onTechnicalDetails,
    this.column = false,
    this.homeColumn = false,
  });

  @override
  Widget build(BuildContext context) {
    final inSheet = SheetPages.maybeOf(context) != null;
    final groups = technicalDetails;
    if (homeColumn) {
      return _TrustSemantics(
        child: KeyedSubtree(
          key: const Key("requestor_trust_page"),
          child: _inColumn(context, groups),
        ),
      );
    }
    final (who, facts) = _trustContent(
      context,
      requestor: requestor,
      issuer: issuer,
      past: past,
      split: inSheet ? useSheetColumns(context) : column || _split(context),
      onDontShare: onDontShare,
      logoHeroTag: logoHeroTag,
      onTechnicalDetails: inSheet || groups == null
          ? onTechnicalDetails
          : () {
              final route = MaterialPageRoute<void>(
                builder: (_) =>
                    TechnicalDetailsPage(groups: groups, intro: technicalIntro),
              );
              PushedRoutes.pushOn(routes, context, route);
            },
    );
    final page = inSheet
        ? _inSheet(context, who, facts)
        : column
        ? _column(context, facts)
        : _pushed(context, who, facts);
    return _TrustSemantics(
      child: KeyedSubtree(key: const Key("requestor_trust_page"), child: page),
    );
  }

  Widget _pushed(BuildContext context, List<Widget> who, List<Widget> facts) {
    const back = YiviBackButton(key: Key("trust_page_back"));
    return _split(context)
        ? SessionScaffold(
            wide: true,
            scrollsUnderBars: true,
            cornerClose: true,
            leading: back,
            body: SidewaysLayout(
              panel: SessionPanel(
                top: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: who,
                ),
                action: null,
              ),
              content: SessionPanelContent(children: facts),
            ),
          )
        : useSessionColumn(context)
        // A tablet: one white card, as the request is.
        ? SessionScaffold(
            wide: true,
            scrollsUnderBars: true,
            leading: back,
            body: SessionCard(children: [...who, ...facts]),
          )
        : SessionScaffold(
            scrollsUnderBars: true,
            leading: back,
            body: Builder(
              builder: (context) {
                final insets = MediaQuery.paddingOf(context);
                return FillScrollView(
                  padding: EdgeInsets.fromLTRB(
                    YiviSpace.x16 + insets.left,
                    YiviSpace.x4 + insets.top,
                    YiviSpace.x16 + insets.right,
                    YiviSpace.x24 + insets.bottom,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [...who, ...facts],
                  ),
                );
              },
            ),
          );
  }

  /// Whether the pushed page is two columns: who it is at the left, the
  /// facts at the right. Not on a tablet, where a request is one column.
  bool _split(BuildContext context) =>
      useSessionSplit(context) && !useSessionColumn(context);

  /// A column of a home tab ([homeColumn]).
  Widget _inColumn(BuildContext context, List<TechGroup>? groups) {
    final stack = ColumnStack.maybeOf(context);
    final (who, facts) = _trustContent(
      context,
      requestor: requestor,
      issuer: issuer,
      past: past,
      split: false,
      // No logo hero: the page comes in with its column, not as a route.
      onTechnicalDetails: groups == null || stack == null
          ? null
          : () => stack.open(
              source: "technical_details",
              builder: (_) => TechnicalDetailsPage(
                groups: groups,
                intro: technicalIntro,
                homeColumn: true,
              ),
            ),
    );
    return ColumnPage(
      compactTitle: ColumnPage.title(context, requestor.name),
      builder: (context, padding, headerKey) => SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        // At most 480 wide in the middle on a tablet.
        padding: padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Column(
              key: headerKey,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: who,
            ),
            ...facts,
          ],
        ),
      ),
    );
  }

  /// The right column ([column]): its bar with the back arrow, the title,
  /// and the facts under it.
  Widget _column(BuildContext context, List<Widget> facts) {
    final palette = YiviPalette.of(context);
    return SessionScaffold(
      scrollsUnderBars: true,
      leading: const YiviBackButton(key: Key("trust_page_back")),
      body: Builder(
        builder: (context) {
          final insets = MediaQuery.paddingOf(context);
          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              YiviSpace.x16,
              YiviSpace.x4 + insets.top,
              YiviSpace.x16,
              YiviSpace.x24 + insets.bottom,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: YiviSpace.x4),
                  child: Semantics(
                    header: true,
                    container: true,
                    child: Text(
                      context.tr("share.trust.sheet.name"),
                      key: const Key("trust_page_title"),
                      style: palette.titleStep,
                    ),
                  ),
                ),
                const SizedBox(height: YiviSpace.x16),
                ...facts,
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _inSheet(BuildContext context, List<Widget> who, List<Widget> facts) =>
      useSheetColumns(context)
      // Held sideways the columns scroll each on their own.
      ? SheetPage.split(
          title: SheetTitle(""),
          exits: SheetExits(onBack: onBack),
          child: SheetSplit(
            start: who,
            end: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: facts,
            ),
          ),
        )
      // No title in the bar; once something is under it, the hard edge.
      : SheetPage.scroll(
          title: SheetTitle(""),
          exits: SheetExits(onBack: onBack),
          padding: const EdgeInsets.fromLTRB(
            YiviSpace.x16,
            YiviSpace.x4,
            YiviSpace.x16,
            YiviSpace.x24,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [...who, ...facts],
          ),
        );
}

/// The bar has no title: the party's name is the heading. Screen readers still
/// hear what the page is.
class _TrustSemantics extends StatelessWidget {
  final Widget child;

  const _TrustSemantics({required this.child});

  @override
  Widget build(BuildContext context) => Semantics(
    label: context.tr("share.trust.sheet.name"),
    namesRoute: true,
    scopesRoute: true,
    explicitChildNodes: true,
    child: child,
  );
}

/// The party's page in two parts, for its two frames to lay out: who it
/// is (the logo, the name, who vouches and the website), and the rest: what
/// that means, what you can do, about the party, and the links. [split]:
/// the rest is a column of its own, starting at its top.
(List<Widget> who, List<Widget> rest) _trustContent(
  BuildContext context, {
  required TrustedParty requestor,
  required bool issuer,
  required bool past,
  required bool split,
  VoidCallback? onDontShare,
  VoidCallback? onTechnicalDetails,
  Object? logoHeroTag,
}) {
  final palette = YiviPalette.of(context);
  final style = RequestorTrustStyle.of(context, requestor);
  final name = requestor.name;
  final trust = style.trust;
  final risky = !trust.vouched;
  void open(String url) => browserOf(context).openInApp(url);

  final source = elsewhereSourceOf(requestor);
  final anchor = requestor.trustAnchor ?? "";
  final host = hostOfUrl(requestor.url);
  final registration = requestor.evidence?.registrationId ?? "";
  final params = {"requestor": name};

  // Two facts: what the line under the name means.
  final facts = switch (trust) {
    RequestorTrust.yivi => [
      _Fact.yes(context.tr("share.trust.sheet.yivi.fact_verified")),
      _Fact.yes(context.tr("share.trust.sheet.yivi.fact_listed")),
    ],
    RequestorTrust.elsewhere => [
      _Fact.yes(context.tr("share.trust.sheet.elsewhere.fact_name")),
      _Fact.info(context.tr("share.trust.sheet.elsewhere.fact_not_yivi")),
    ],
    _ => [
      _Fact.no(context.tr("share.trust.sheet.unknown.fact_unchecked")),
      _Fact.no(context.tr("share.trust.sheet.unknown.fact_self")),
    ],
  };

  // What you can do: while a request is open, decide (or not share with a
  // party nobody vouches for); afterwards only reach out to the party.
  final (String doLabel, List<_Do> dos) = trust.vouched
      ? (
          context.tr("share.trust.sheet.do.good_to_know"),
          [
            if (!past)
              _Do(
                icon: Icons.shield_outlined,
                title: context.tr("share.trust.sheet.do.decide"),
                subtitle: context.tr("share.trust.sheet.do.decide_text"),
              ),
          ],
        )
      : (
          context.tr("share.trust.sheet.do.unsure"),
          [
            if (!issuer && !past)
              _Do(
                key: const Key("trust_sheet_dont_share"),
                icon: Icons.shield_outlined,
                title: context.tr("share.trust.sheet.do.dont_share"),
                subtitle: context.tr("share.trust.sheet.do.dont_share_text"),
                onTap: onDontShare == null
                    ? null
                    : () {
                        Navigator.of(context).pop();
                        onDontShare();
                      },
              ),
            _Do(
              key: const Key("trust_sheet_contact"),
              icon: Icons.call_outlined,
              title: context.tr("share.trust.sheet.do.contact", params),
              subtitle: context.tr("share.trust.sheet.do.contact_text"),
            ),
            if (!issuer)
              _Do(
                key: const Key("trust_sheet_register"),
                icon: Icons.open_in_new_rounded,
                title: context.tr("share.trust.sheet.do.register"),
                subtitle: context.tr("share.trust.sheet.do.register_text"),
                onTap: () => open(_portal),
              ),
          ],
        );

  // Who checked them, the website and the registration: a table, in one
  // card with the links.
  final checkedBy = switch (trust) {
    RequestorTrust.yivi => "Yivi",
    RequestorTrust.elsewhere =>
      anchor.isNotEmpty
          ? anchor
          : context.tr("share.trust.sheet.about.trust_service"),
    RequestorTrust.unknown => context.tr("share.trust.sheet.about.nobody"),
    RequestorTrust.unevaluated => null,
  };
  final about = [
    if (checkedBy != null)
      AboutRow(
        key: const Key("trust_sheet_checked_by"),
        label: context.tr("share.trust.sheet.about.checked_by"),
        value: checkedBy,
      ),
    if (host != null)
      AboutRow(
        key: const Key("trust_sheet_website"),
        label: context.tr("share.trust.sheet.about.website"),
        value: host,
      ),
    if (registration.isNotEmpty)
      AboutRow(
        key: const Key("trust_sheet_registration"),
        label: context.tr("share.tech.row.registration"),
        value: registration,
      ),
  ];

  // The links, under the table: what the European list is, and the
  // technical details.
  final links = <Widget>[
    if (trust == RequestorTrust.elsewhere &&
        source == ElsewhereSource.euTrustedList)
      _LinkRow(
        key: const Key("trust_sheet_eu_list"),
        title: context.tr("share.trust.sheet.do.eu_list"),
        external: true,
        onTap: () => open(_euTrustedList),
      ),
    if (onTechnicalDetails case final details?)
      _LinkRow(
        key: const Key("trust_sheet_technical_details"),
        title: context.tr("share.tech.link"),
        onTap: details,
      ),
  ];

  final label = style.label;
  final who = <Widget>[
    // The card's logo flies in here.
    Center(
      child: RequestorLogo(
        requestor: requestor,
        style: style,
        size: 88,
        heroTag: logoHeroTag,
        badgeRing: palette.background,
      ),
    ),
    const SizedBox(height: YiviSpace.x16),
    Semantics(
      header: true,
      container: true,
      child: Text(
        name,
        key: const Key("trust_sheet_head"),
        textAlign: TextAlign.center,
        style: palette.titleStep.copyWith(color: palette.text),
      ),
    ),
    if (label != null || host != null) ...[
      const SizedBox(height: 6),
      // Who vouches, in its colour, and the website.
      Text.rich(
        key: const Key("trust_sheet_trust"),
        TextSpan(
          children: [
            if (label != null)
              TextSpan(
                text: label,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: style.labelInk(palette),
                ),
              ),
            if (host != null) TextSpan(text: label == null ? host : " · $host"),
          ],
        ),
        textAlign: TextAlign.center,
        style: palette.paragraph.copyWith(
          height: 20 / 15,
          color: palette.heading,
        ),
      ),
    ],
  ];

  final rest = <Widget>[
    SectionHeader(
      context.tr(
        risky ? "share.trust.sheet.means_unknown" : "share.trust.sheet.means",
      ),
      top: split ? 0 : YiviSpace.x32,
    ),
    _FactCard(facts: facts, warning: risky),
    if (dos.isNotEmpty) ...[
      SectionHeader(doLabel),
      _Group(children: [for (final d in dos) _DoRow(item: d)]),
    ],
    if (about.isNotEmpty || links.isNotEmpty) ...[
      const SizedBox(height: YiviSpace.x24),
      _Group(
        key: const Key("trust_sheet_about"),
        indent: ListRow.side,
        children: [...about, ...links],
      ),
    ],
  ];
  return (who, rest);
}

enum _FactKind { yes, no, info }

class _Fact {
  final String text;
  final _FactKind kind;

  const _Fact.yes(this.text) : kind = _FactKind.yes;
  const _Fact.no(this.text) : kind = _FactKind.no;
  const _Fact.info(this.text) : kind = _FactKind.info;
}

class _Do {
  final Key? key;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  const _Do({
    this.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
  });
}

/// A rounded group of rows on a surface card, with lines between them,
/// [indent] in from the start (where the rows' text starts).
class _Group extends StatelessWidget {
  final List<Widget> children;
  final double indent;

  const _Group({super.key, required this.children, this.indent = 66});

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    return DecoratedBox(
      decoration: SurfaceCard.decoration(context),
      // A row's press highlight paints here, over the card and within its
      // corners.
      child: Material(
        type: MaterialType.transparency,
        shape: const RoundedRectangleBorder(
          borderRadius: YiviCorners.cardRadius,
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            for (final (i, child) in children.indexed) ...[
              if (i > 0)
                Divider(
                  height: 1,
                  thickness: 1,
                  indent: indent,
                  color: palette.divider,
                ),
              child,
            ],
          ],
        ),
      ),
    );
  }
}

/// The two facts in a card: a small check, cross or "i" in the fact's
/// colour before each. For a party nobody vouches for the card is a
/// warning: red, with red lines.
class _FactCard extends StatelessWidget {
  final List<_Fact> facts;
  final bool warning;

  const _FactCard({required this.facts, required this.warning});

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final line = warning
        ? palette.danger.withValues(alpha: palette.isDark ? 0.35 : 0.22)
        : palette.divider;
    return Container(
      key: const Key("trust_sheet_facts"),
      decoration: warning
          ? ShapeDecoration(
              color: palette.errorSurface,
              shape: const RoundedRectangleBorder(
                borderRadius: YiviCorners.cardRadius,
              ),
            )
          : SurfaceCard.decoration(context),
      padding: const EdgeInsets.symmetric(horizontal: ListRow.side),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, fact) in facts.indexed) ...[
            if (i > 0) Divider(height: 1, thickness: 1, color: line),
            _FactRow(fact: fact),
          ],
        ],
      ),
    );
  }
}

class _FactRow extends StatelessWidget {
  final _Fact fact;

  const _FactRow({required this.fact});

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final (IconData icon, Color ink) = switch (fact.kind) {
      _FactKind.yes => (Icons.check_rounded, palette.successInk),
      _FactKind.no => (Icons.close_rounded, palette.danger),
      _FactKind.info => (Icons.info_outline_rounded, palette.link),
    };
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: YiviSpace.minTap),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: YiviSpace.x8),
        child: Row(
          spacing: YiviSpace.x12,
          children: [
            ExcludeSemantics(child: Icon(icon, size: 18, color: ink)),
            Expanded(
              child: Text(
                fact.text,
                style: palette.rowTitle.copyWith(
                  height: 22 / 16,
                  color: palette.text,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DoRow extends StatelessWidget {
  final _Do item;

  const _DoRow({required this.item});

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final tap = item.onTap;
    return ListRow(
      key: item.key,
      leading: ExcludeSemantics(
        child: IconSquare(
          icon: item.icon,
          fill: palette.tint,
          ink: palette.link,
        ),
      ),
      title: item.title,
      subtitle: item.subtitle,
      subtitleMaxLines: 3,
      trailing: tap == null ? RowTrailing.none : RowTrailing.chevron,
      onTap: tap,
    );
  }
}

/// A plain row of the links card: a website ([external], with the open-in
/// icon) or a further page (a chevron).
class _LinkRow extends StatelessWidget {
  final String title;
  final bool external;
  final VoidCallback onTap;

  const _LinkRow({
    super.key,
    required this.title,
    this.external = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    return ListRow(
      title: title,
      dense: true,
      link: external,
      trailingWidget: external
          ? Icon(Icons.open_in_new_rounded, size: 18, color: palette.faint)
          : null,
      onTap: onTap,
    );
  }
}

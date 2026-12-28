part of "../card_attribute_list.dart";

// ─────────────────────────────────────────────────────────────────────────────
// Nested claims.
//
// One list of values at every depth. An object or a list is its name (a
// list's with its count, "Vakken (3)"), and what it holds is on a rail under
// it: indented 14 per level, a 2 wide line in the divider colour at the
// start, then 12. Each item of a list of more than one has its own piece of
// rail, starting with its place ("1 van 3"); a one-item list has no place.
// Where [_Ctx.foldable] is on, a name folds its object or list and a place
// its item: folded, the name is over one line of what is inside. Everything
// starts open.
//
// Every row is a [PinnedPathMark] with the path of what it lies in, so a
// [PinnedPathFrame] around the list can pin it under the page's bar.
// ─────────────────────────────────────────────────────────────────────────────

class _Ctx {
  // Folding is offered.
  final bool foldable;
  final bool disclosure;
  final CredentialCardLayout layout;
  final String? matchedTag;
  final String? mismatchedTag;

  /// Said of a value the requestor keeps, beside its marker; null: no
  /// markers.
  final String? keptLabel;

  const _Ctx({
    required this.foldable,
    required this.disclosure,
    required this.layout,
    this.matchedTag,
    this.mismatchedTag,
    this.keptLabel,
  });
}

/// How far past a row at [depth] its press highlight reaches: out to the
/// edges of the card (16 at the sides, and the rails at the start).
EdgeInsets _bleed(BuildContext context, int depth) =>
    EdgeInsetsDirectional.only(
      start: YiviSpace.x16 + _Rail.step * depth,
      end: YiviSpace.x16,
    ).resolve(Directionality.of(context));

// ── The list's own rows ──────────────────────────────────────────────────────

class _NestedList extends StatelessWidget {
  final List<AttributeNode> nodes;
  final _Ctx ctx;

  const _NestedList({required this.nodes, required this.ctx});

  @override
  Widget build(BuildContext context) {
    // A structure is known by this list and its place in it: a block can
    // hold the lists of several cards.
    Object structure(Object id) => (context, id);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, node) in nodes.indexed)
          if (isNestedNode(node))
            _Nested(
              key: ValueKey(claimPathKey((node as GroupNode).path)),
              group: node,
              depth: 0,
              path: const [],
              structure: structure(claimPathKey(node.path)),
              ctx: ctx,
            )
          else if (node is AttributeGroupNode)
            // A table: the start of a structure of its own, whose rows say
            // its name (see [PinnedPathMark.inside]).
            PinnedPathScope(
              path: const [],
              structure: structure(i),
              child: PinnedPathMark(
                path: const [],
                structure: structure(i),
                start: true,
                child: _FlatRow(
                  node: node,
                  ctx: ctx,
                  bleed: _bleed(context, 0),
                ),
              ),
            )
          else
            PinnedPathMark(
              path: const [],
              child: _FlatRow(node: node, ctx: ctx, bleed: _bleed(context, 0)),
            ),
      ],
    );
  }
}

/// The rows of an object or an item at [depth]: values, and objects and
/// lists with their own rails.
class _Rows extends StatelessWidget {
  final List<AttributeNode> nodes;
  final int depth;
  final List<String> path;
  final Object structure;
  final _Ctx ctx;

  const _Rows({
    required this.nodes,
    required this.depth,
    required this.path,
    required this.structure,
    required this.ctx,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final n in nodes)
          if (isNestedNode(n))
            _Nested(
              key: ValueKey(claimPathKey((n as GroupNode).path)),
              group: n,
              depth: depth,
              path: path,
              structure: structure,
              ctx: ctx,
            )
          else
            PinnedPathMark(
              path: path,
              structure: structure,
              child: _FlatRow(node: n, ctx: ctx, bleed: _bleed(context, depth)),
            ),
      ],
    );
  }
}

/// An object or a list at [depth] in the structure [structure]: its name,
/// and on a rail under it its fields, or its items. [path] is what it lies
/// in.
class _Nested extends StatefulWidget {
  final GroupNode group;
  final int depth;
  final List<String> path;
  final Object structure;
  final _Ctx ctx;

  const _Nested({
    super.key,
    required this.group,
    required this.depth,
    required this.path,
    required this.structure,
    required this.ctx,
  });

  @override
  State<_Nested> createState() => _NestedState();
}

class _NestedState extends State<_Nested> {
  bool _open = true;

  @override
  Widget build(BuildContext context) {
    final g = widget.group;
    final ctx = widget.ctx;
    final depth = widget.depth;
    final label = groupLabel(g);
    final list = isListNode(g);
    final items = list ? g.children.cast<ItemNode>() : const <ItemNode>[];
    final open = _open || !ctx.foldable;
    final inner = [...widget.path, label];

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PinnedPathMark(
          path: widget.path,
          structure: widget.structure,
          start: depth == 0,
          child: _NameRow(
            title: label,
            count: list ? items.length : null,
            summary: open ? null : _summary(context, [g]),
            layout: ctx.layout,
            open: open,
            onTap: ctx.foldable ? () => setState(() => _open = !_open) : null,
            bleed: _bleed(context, depth),
          ),
        ),
        if (open)
          if (!list || items.length == 1)
            _Rail(
              top: YiviSpace.x2,
              child: _Rows(
                nodes: list ? items.single.children : g.children,
                depth: depth + 1,
                path: inner,
                structure: widget.structure,
                ctx: ctx,
              ),
            )
          else
            for (final (i, item) in items.indexed)
              Padding(
                key: ValueKey(claimPathKey(item.path)),
                // The rail is broken between items.
                padding: EdgeInsets.only(
                  top: i == 0 ? _Item.firstGap : _Item.gap,
                ),
                child: _Item(
                  item: item,
                  index: i,
                  count: items.length,
                  depth: depth + 1,
                  path: [...widget.path, "$label ${i + 1}/${items.length}"],
                  structure: widget.structure,
                  ctx: ctx,
                ),
              ),
      ],
    );
  }
}

/// One item of a list of more than one, on its own piece of rail: its
/// place ("1 van 3"), which folds it, over its values. No value is ever the
/// item's title: every value is a labelled row.
class _Item extends StatefulWidget {
  final ItemNode item;
  final int index;
  final int count;
  final int depth;
  final List<String> path;
  final Object structure;
  final _Ctx ctx;

  const _Item({
    required this.item,
    required this.index,
    required this.count,
    required this.depth,
    required this.path,
    required this.structure,
    required this.ctx,
  });

  /// Above the first item, and between two.
  static const double firstGap = 6;
  static const double gap = 14;

  @override
  State<_Item> createState() => _ItemState();
}

class _ItemState extends State<_Item> {
  bool _open = true;

  @override
  Widget build(BuildContext context) {
    final ctx = widget.ctx;
    final body = widget.item.children;
    final foldable = ctx.foldable && body.isNotEmpty;
    final open = _open || !foldable;
    return _Rail(
      top: 0,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PinnedPathMark(
            path: widget.path,
            structure: widget.structure,
            child: _PlaceRow(
              place: context.tr("credential.nested.place", {
                "index": "${widget.index + 1}",
                "count": "${widget.count}",
              }),
              summary: open ? null : _summary(context, body),
              layout: ctx.layout,
              open: open,
              // As high as the first item's room above it and its place.
              minHeight: widget.index == 0 ? 28 - _Item.firstGap : 0,
              onTap: foldable ? () => setState(() => _open = !_open) : null,
              bleed: _bleed(context, widget.depth),
            ),
          ),
          if (open && body.isNotEmpty)
            _Rows(
              nodes: body,
              depth: widget.depth,
              path: widget.path,
              structure: widget.structure,
              ctx: ctx,
            ),
        ],
      ),
    );
  }
}

/// What an object, a list or an item holds: indented [step], with a rail
/// at the start from [top] down to 8 above its bottom (the bottom of its
/// last row's text). The rails of what it lies in run on beside it.
class _Rail extends StatelessWidget {
  final double top;
  final Widget child;

  const _Rail({required this.top, required this.child});

  /// One level: the rail and the room after it.
  static const double step = 14;
  static const double width = 2;

  /// Between the end of the rail and the bottom of what it holds.
  static const double bottom = YiviSpace.x8;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _RailPainter(
        color: AttributeColors.of(context).divider,
        top: top,
        rtl: Directionality.of(context) == TextDirection.rtl,
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.only(start: step),
        child: child,
      ),
    );
  }
}

class _RailPainter extends CustomPainter {
  final Color color;
  final double top;
  final bool rtl;

  const _RailPainter({
    required this.color,
    required this.top,
    required this.rtl,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final end = size.height - _Rail.bottom;
    if (end <= top) return;
    final left = rtl ? size.width - _Rail.width : 0.0;
    canvas.drawRRect(
      RRect.fromLTRBR(
        left,
        top,
        left + _Rail.width,
        end,
        const Radius.circular(_Rail.width / 2),
      ),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_RailPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.top != top ||
      oldDelegate.rtl != rtl;
}

/// The name of an object or a list (a list's with its count) over, folded,
/// one line of what it holds, and a chevron where it folds. Without
/// [onTap] it is a plain heading.
class _NameRow extends StatelessWidget {
  final String title;
  final int? count;
  final String? summary;
  final CredentialCardLayout layout;
  final bool open;
  final VoidCallback? onTap;
  final EdgeInsets bleed;

  const _NameRow({
    required this.title,
    required this.count,
    required this.summary,
    required this.layout,
    required this.open,
    required this.onTap,
    required this.bleed,
  });

  /// Marks the name of an object or list, so readers of the list (and
  /// tests) can tell it from an attribute's label.
  static const headingKey = Key("attribute_fold_header");

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final style = attributeLabelStyle(context, layout: layout);
    final name = Text.rich(
      TextSpan(
        text: title,
        children: [
          if (count case final count?)
            TextSpan(
              text: " ($count)",
              style: TextStyle(color: palette.secondaryText),
            ),
        ],
      ),
      style: style,
    );
    final row = ConstrainedBox(
      key: headingKey,
      constraints: const BoxConstraints(minHeight: 34),
      child: Padding(
        // Open, what it holds is right under it.
        padding: summary == null
            ? const EdgeInsets.only(top: YiviSpace.x12, bottom: YiviSpace.x2)
            : const EdgeInsets.symmetric(vertical: YiviSpace.x8),
        child: Row(
          spacing: YiviSpace.x8,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                spacing: YiviSpace.x2,
                children: [
                  name,
                  if (summary case final summary?)
                    Text(
                      summary,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: attributeValueStyle(
                        context,
                        AttributeColors.of(context).value,
                        layout: layout,
                      ),
                    ),
                ],
              ),
            ),
            if (onTap != null) _Chevron(open: open, size: 22),
          ],
        ),
      ),
    );
    if (onTap == null) {
      return Semantics(container: true, header: true, child: row);
    }
    return Semantics(
      button: true,
      expanded: open,
      label: [title, if (count != null) "$count", ?summary].join(", "),
      excludeSemantics: true,
      container: true,
      onTap: onTap,
      child: RowInk(onTap: onTap!, bleed: bleed, child: row),
    );
  }
}

/// The place of an item ("1 van 3") over, folded, one line of what it
/// holds, and a chevron where it folds.
class _PlaceRow extends StatelessWidget {
  final String place;
  final String? summary;
  final CredentialCardLayout layout;
  final bool open;
  final double minHeight;
  final VoidCallback? onTap;
  final EdgeInsets bleed;

  const _PlaceRow({
    required this.place,
    required this.summary,
    required this.layout,
    required this.open,
    required this.minHeight,
    required this.onTap,
    required this.bleed,
  });

  @override
  Widget build(BuildContext context) {
    final palette = YiviPalette.of(context);
    final row = ConstrainedBox(
      key: _NameRow.headingKey,
      constraints: BoxConstraints(minHeight: onTap == null ? 0 : minHeight),
      child: Row(
        spacing: YiviSpace.x8,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              spacing: YiviSpace.x2,
              children: [
                Text(
                  place,
                  style: palette
                      .body(12, weight: FontWeight.w600)
                      .copyWith(height: 16 / 12, color: palette.secondaryText),
                ),
                if (summary case final summary?)
                  Text(
                    summary,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: attributeValueStyle(
                      context,
                      AttributeColors.of(context).value,
                      layout: layout,
                    ),
                  ),
              ],
            ),
          ),
          if (onTap != null) _Chevron(open: open, size: 18),
        ],
      ),
    );
    if (onTap == null) {
      return Semantics(container: true, header: true, child: row);
    }
    return Semantics(
      button: true,
      expanded: open,
      label: [place, ?summary].join(", "),
      excludeSemantics: true,
      container: true,
      onTap: onTap,
      child: RowInk(onTap: onTap!, bleed: bleed, child: row),
    );
  }
}

/// Down while folded, up while open.
class _Chevron extends StatelessWidget {
  final bool open;
  final double size;

  const _Chevron({required this.open, required this.size});

  @override
  Widget build(BuildContext context) => AnimatedRotation(
    turns: open ? 0.5 : 0,
    duration: YiviMotion.quick,
    curve: Curves.easeOutCubic,
    child: Icon(
      Icons.expand_more_rounded,
      size: size,
      color: YiviPalette.of(context).faint,
    ),
  );
}

// ── Words for the tree ──────────────────────────────────────────────────────

Iterable<String> _values(BuildContext context, AttributeNode n) sync* {
  switch (n) {
    case RowNode r
        when r.attribute.value != null && !isImageAttribute(r.attribute):
      yield formatAttributeValue(context, r.attribute.value!);
    case PrimArrayNode p:
      for (final v in p.values) {
        yield formatAttributeValue(context, v);
      }
    default:
      for (final c in nodeChildren(n) ?? const <AttributeNode>[]) {
        yield* _values(context, c);
      }
  }
}

/// An item's first value, for a summary: its first text value, else its
/// place in the list ("Alignment 2").
String _itemFirst(BuildContext context, ItemNode item, String listLabel) {
  final first = item.children.firstWhereOrNull(
    (c) => c is RowNode && c.attribute.value?.type == AttributeType.string,
  );
  if (first is RowNode) {
    return formatAttributeValue(context, first.attribute.value!);
  }
  return context.tr("credential.nested.item", {
    "label": listLabel,
    "number": "${itemNumber(item)}",
  });
}

/// One line for something folded: its own plain values; else the first
/// values of the items of its lists; else every value in it.
String _summary(BuildContext context, List<AttributeNode> nodes) {
  final plain = [
    for (final n in nodes)
      if (n is RowNode) ..._values(context, n),
  ];
  if (plain.isNotEmpty) return plain.join(", ");
  final names = [
    for (final n in nodes)
      if (isListNode(n))
        for (final i in (n as GroupNode).children.cast<ItemNode>())
          _itemFirst(context, i, groupLabel(n)),
  ];
  if (names.isNotEmpty) return names.join(", ");
  return nodes.expand((n) => _values(context, n)).join(", ");
}

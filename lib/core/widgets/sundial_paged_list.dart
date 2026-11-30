import 'package:material_ui/material_ui.dart';

import '../i18n/l10n.dart';

/// A bounded list for a card that sits inside a page scroll view.
///
/// A `Column` inside `ListView` builds every row eagerly, so a long search,
/// shopping or maintenance group can build hundreds of widgets that are not on
/// screen yet. This shows [initialVisible] rows and reveals the rest on request,
/// keeping the page's own lazy scroll view in charge of the first screen.
class SundialPagedList<T> extends StatefulWidget {
  const SundialPagedList({
    super.key,
    required this.items,
    required this.itemBuilder,
    this.initialVisible = 20,
    this.dividerIndent = 0,
  });

  final List<T> items;
  final Widget Function(BuildContext context, T item, int index) itemBuilder;

  /// Rows shown before the "show more" action appears.
  final int initialVisible;

  /// Indent for the divider between rows, matching the row's leading gutter.
  final double dividerIndent;

  @override
  State<SundialPagedList<T>> createState() => _SundialPagedListState<T>();
}

class _SundialPagedListState<T> extends State<SundialPagedList<T>> {
  late int _visible = widget.initialVisible;

  @override
  void didUpdateWidget(covariant SundialPagedList<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialVisible != oldWidget.initialVisible) {
      _visible = widget.initialVisible;
    }
  }

  void _showMore() {
    setState(() => _visible += widget.initialVisible);
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.items.length;
    final shown = total < _visible ? total : _visible;
    final remaining = total - shown;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var index = 0; index < shown; index++) ...[
          if (index > 0) Divider(height: 1, indent: widget.dividerIndent),
          widget.itemBuilder(context, widget.items[index], index),
        ],
        if (remaining > 0)
          TextButton(onPressed: _showMore, child: Text(context.l10n.showMoreCount(remaining))),
      ],
    );
  }
}

import 'package:flutter/material.dart';

import '../data/models/keyword.dart';
import '../features/browse/keyword_screen.dart';

/// One keyword as a tappable pill. The same widget is used on a title's page
/// and above search results, so a keyword looks and behaves the same wherever
/// it is offered.
///
/// The label is always English: TMDb does not translate keyword names, and a
/// keyword id means the same category on both language pages.
class KeywordChip extends StatelessWidget {
  const KeywordChip({super.key, required this.keyword, this.isTv = false});

  final Keyword keyword;
  final bool isTv;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(999),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => KeywordScreen.open(context, keyword, isTv: isTv),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Text(
            keyword.name,
            textDirection: TextDirection.ltr,
            style: TextStyle(fontSize: 12.5, color: colors.onSurfaceVariant),
          ),
        ),
      ),
    );
  }
}

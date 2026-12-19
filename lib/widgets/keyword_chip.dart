import 'package:flutter/material.dart';

import '../core/localization/keyword_names_ar.dart';
import '../core/localization/localization_service.dart';
import '../data/models/keyword.dart';
import '../features/browse/keyword_screen.dart';

/// One keyword as a tappable pill. The same widget is used on a title's page
/// and above search results, so a keyword looks and behaves the same wherever
/// it is offered.
///
/// TMDb does not translate keyword names, so on an Arabic page the label is the
/// curated Arabic name where one exists and TMDb's English name where it does
/// not. A curated list beats machine translation: a wrong Arabic word reads
/// worse than an honest English one.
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
            keywordLabel(keyword.name, arabic: LocalizationService().isArabic),
            textDirection: LocalizationService().isArabic &&
                    arabicKeywordNames.containsKey(keyword.name.trim().toLowerCase())
                ? null
                : TextDirection.ltr,
            style: TextStyle(fontSize: 12.5, color: colors.onSurfaceVariant),
          ),
        ),
      ),
    );
  }
}

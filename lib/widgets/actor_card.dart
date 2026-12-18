import 'package:flutter/material.dart';

import '../core/config/qa_artwork.dart';
import '../data/models/movie_details.dart';
import '../features/person/person_screen.dart';
import 'poster_image.dart';

/// The name style, with the line height set explicitly so two lines are a
/// known height, exactly as the poster cards do for film titles.
TextStyle _nameStyle(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return (Theme.of(context).textTheme.labelSmall ?? const TextStyle())
      .copyWith(color: scheme.onSurface, fontWeight: FontWeight.w600, height: 1.3);
}

TextStyle _roleStyle(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return (Theme.of(context).textTheme.labelSmall ?? const TextStyle())
      .copyWith(color: scheme.onSurfaceVariant, height: 1.3);
}

double _nameBoxHeight(BuildContext context) {
  final painter = TextPainter(
    text: TextSpan(text: 'Xg\nXg', style: _nameStyle(context)),
    maxLines: 2,
    textDirection: TextDirection.ltr,
    textScaler: MediaQuery.textScalerOf(context),
  )..layout();
  return painter.height;
}

double _roleBoxHeight(BuildContext context) {
  final painter = TextPainter(
    text: TextSpan(text: 'Xg', style: _roleStyle(context)),
    maxLines: 1,
    textDirection: TextDirection.ltr,
    textScaler: MediaQuery.textScalerOf(context),
  )..layout();
  return painter.height;
}

class ActorCard extends StatelessWidget {
  const ActorCard({super.key, required this.member, this.width = 92});

  final CastMember member;
  final double width;

  @override
  Widget build(BuildContext context) {
    final profile = member.profilePath;

    return SizedBox(
      width: width,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => PersonScreen.open(context, member.id, name: member.name),
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PosterImage(
            url: QaArtwork.poster(
              profile == null ? null : 'https://image.tmdb.org/t/p/w185$profile',
              member.id,
            ),
            borderRadius: 999,
            aspectRatio: 1,
          ),
          const SizedBox(height: 8),
          // Two lines are always reserved for the name. "Robert Downey Jr."
          // wraps where "Chris Evans" does not, and without the reserved box
          // the character name below it moves and gets clipped by the row.
          SizedBox(
            height: _nameBoxHeight(context),
            child: Text(
              member.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              semanticsLabel: member.name,
              style: _nameStyle(context),
            ),
          ),
          if (member.character.isNotEmpty)
            SizedBox(
              height: _roleBoxHeight(context),
              child: Text(
                member.character,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _roleStyle(context),
              ),
            ),
        ],
        ),
      ),
    );
  }
}
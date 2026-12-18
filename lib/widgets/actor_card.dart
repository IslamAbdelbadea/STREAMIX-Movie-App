import 'package:flutter/material.dart';

import '../core/config/qa_artwork.dart';
import '../data/models/movie_details.dart';
import '../features/person/person_screen.dart';
import 'poster_image.dart';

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
          Text(
            member.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context)
                .textTheme
                .labelSmall
                ?.copyWith(color: Theme.of(context).colorScheme.onSurface, fontWeight: FontWeight.w600),
          ),
          if (member.character.isNotEmpty)
            Text(
              member.character,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
        ],
        ),
      ),
    );
  }
}
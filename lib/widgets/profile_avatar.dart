import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../core/profile_photo.dart';
import '../core/theme/app_theme.dart';

/// The person's avatar: their own photo when they picked one, otherwise the
/// preset they chose, otherwise a neutral mark.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    this.presetAsset,
    this.size = 60,
    this.onTap,
  });

  /// The preset avatar, as an asset path.
  final String? presetAsset;
  final double size;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return ValueListenableBuilder<Uint8List?>(
      valueListenable: ProfilePhoto.instance.notifier,
      builder: (context, photo, _) {
        final preset = presetAsset;
        final content = Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: scheme.surfaceContainerHighest,
            image: photo != null
                ? DecorationImage(image: MemoryImage(photo), fit: BoxFit.cover)
                : (preset != null
                    ? DecorationImage(image: AssetImage(preset), fit: BoxFit.cover)
                    : null),
          ),
          alignment: Alignment.center,
          child: photo == null && preset == null
              ? Icon(AppIcons.profile, size: size * 0.47, color: scheme.onSurfaceVariant)
              : null,
        );

        if (onTap == null) return content;
        return Semantics(
          button: true,
          label: MaterialLocalizations.of(context).okButtonLabel,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: content,
          ),
        );
      },
    );
  }
}

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/profile_photo.dart';
import 'package:streamix/core/theme/app_theme.dart';
import 'package:streamix/widgets/profile_avatar.dart';

/// A 1x1 transparent PNG: enough to prove bytes round-trip and render.
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ProfilePhoto.instance.resetForTesting();
  });

  test('a picked photo is stored and read back', () async {
    final photo = ProfilePhoto.instance;
    expect(photo.hasPhoto, isFalse);

    await photo.save(_png);
    expect(photo.hasPhoto, isTrue);
    expect(photo.bytes, _png);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(ProfilePhoto.key), base64Encode(_png),
        reason: 'the photo has to survive the app closing');

    photo.resetForTesting();
    await photo.load();
    expect(photo.bytes, _png);
  });

  test('removing the photo puts the preset back in charge', () async {
    final photo = ProfilePhoto.instance;
    await photo.save(_png);
    await photo.clear();

    expect(photo.hasPhoto, isFalse);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(ProfilePhoto.key), isNull);
  });

  testWidgets('the avatar shows the photo when there is one, the preset otherwise',
      (tester) async {
    Widget host() => MaterialApp(
          theme: AppTheme.dark(),
          home: const Scaffold(
            body: Center(
              child: ProfileAvatar(presetAsset: 'assets/images/gamer2.png'),
            ),
          ),
        );

    await tester.pumpWidget(host());
    var box = tester.widget<Container>(find.byType(Container).first);
    expect((box.decoration! as BoxDecoration).image!.image,
        isA<AssetImage>(),
        reason: 'no photo means the preset avatar');

    await ProfilePhoto.instance.save(_png);
    await tester.pumpWidget(host());
    box = tester.widget<Container>(find.byType(Container).first);
    expect((box.decoration! as BoxDecoration).image!.image,
        isA<MemoryImage>(),
        reason: 'a photo the person picked wins over the preset');
  });
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/localization/localization_service.dart';
import 'package:streamix/core/theme/app_theme.dart';
import 'package:streamix/data/library/library_repository.dart';
import 'package:streamix/features/profile/profile_screen.dart';
import 'package:streamix/widgets/skeleton.dart';

/// While the cloud copy of an account's lists is being read, the phone still
/// holds the guest's empty lists. The profile tab has to say "on their way",
/// not "you have saved nothing".
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the syncing flag is on for the whole read and off afterwards', () async {
    final library = LibraryRepository.instance;
    final gate = Completer<void>();

    final running = library.whileSyncing(() => gate.future);
    expect(library.isSyncing, isTrue);

    gate.complete();
    await running;
    expect(library.isSyncing, isFalse);
  });

  test('a read that fails still clears the flag', () async {
    final library = LibraryRepository.instance;

    await expectLater(
      library.whileSyncing(() async => throw Exception('offline')),
      throwsException,
    );
    expect(library.isSyncing, isFalse,
        reason: 'a failed sync must not leave the tab waiting for ever');
  });

  testWidgets('the library shows a placeholder while the lists arrive',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await LocalizationService().init();
    await LibraryRepository.instance.load();

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final gate = Completer<void>();
    final running = LibraryRepository.instance.whileSyncing(() => gate.future);

    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark(),
      home: const ProfileScreen(),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(Skeleton), findsAtLeastNWidgets(1),
        reason: 'the account has films; the phone just has not read them yet');

    gate.complete();
    await running;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(Skeleton), findsNothing);
  });
}

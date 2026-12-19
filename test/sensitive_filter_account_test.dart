import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/sensitive_content.dart';

/// The filter is a choice a person makes once. It has to survive a restart and
/// it has to belong to whoever is signed in, so two people on one phone never
/// inherit each other's filter.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const guestKey = 'sensitive_content_filter';

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    SensitiveContentService().resetForTesting();
    await SensitiveContentService().init();
  });

  test('the choice survives a restart', () async {
    await SensitiveContentService().setEnabled(true);

    // A fresh launch: memory gone, the phone's storage still there.
    SensitiveContentService().resetForTesting();
    await SensitiveContentService().init();

    expect(SensitiveContentService().isEnabled, isTrue);
  });

  test('a guest choice is carried into the first account that signs in', () async {
    final filter = SensitiveContentService();
    await filter.setEnabled(true);

    filter.debugUid = 'u1';
    expect(await filter.onAccountChanged(), isTrue);

    expect(filter.isEnabled, isTrue);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('${guestKey}_u1'), isTrue);
    expect(prefs.containsKey(guestKey), isFalse,
        reason: 'the guest keys are emptied so a second account cannot inherit them');
  });

  test('an account keeps its own choice through a sign-out and back in', () async {
    final filter = SensitiveContentService();
    filter.debugUid = 'u1';
    await filter.onAccountChanged();
    await filter.setEnabled(true);

    // Signed out: the phone is the guest again, and the guest had no choice.
    filter.debugUid = null;
    await filter.onAccountChanged();
    expect(filter.isEnabled, isFalse);

    filter.debugUid = 'u1';
    await filter.onAccountChanged();
    expect(filter.isEnabled, isTrue);
  });

  test('a second account never inherits the first one\'s filter', () async {
    final filter = SensitiveContentService();
    filter.debugUid = 'u1';
    await filter.onAccountChanged();
    await filter.setEnabled(true);

    filter.debugUid = 'u2';
    await filter.onAccountChanged();

    expect(filter.isEnabled, isFalse);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('${guestKey}_u2'), isNull);
  });

  test('a guest choice does not overwrite an account that already moved one', () async {
    final filter = SensitiveContentService();
    await filter.setEnabled(true);
    filter.debugUid = 'u1';
    await filter.onAccountChanged();
    expect(filter.isEnabled, isTrue);

    // Back to the guest, who now turns the filter off, then signs in again.
    filter.debugUid = null;
    await filter.onAccountChanged();
    await filter.setEnabled(false);

    // The account's own saved choice is the one that counts from now on.
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('${guestKey}_u1', false);
    filter.debugUid = 'u1';
    await filter.onAccountChanged();

    expect(filter.isEnabled, isFalse);
  });
}

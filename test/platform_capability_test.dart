import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/google_auth.dart';
import 'package:streamix/features/auth/register_screen.dart';
import 'package:streamix/widgets/trailer_player.dart';

/// What each platform can actually do, decided from the platform rather than
/// from an error after the tap.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  group('Google sign-in', () {
    test('windows and linux are told up front that it cannot work', () {
      for (final platform in [TargetPlatform.windows, TargetPlatform.linux]) {
        debugDefaultTargetPlatformOverride = platform;
        expect(GoogleAuth.platformCanSignIn(), isFalse, reason: '$platform');
        GoogleAuth.instance.resetForTesting();
        GoogleAuth.instance.probe();
        expect(GoogleAuth.instance.canOffer, isFalse,
            reason: 'no button on $platform, so nothing can fail at the tap');
      }
    });

    test('the platforms with a Google plugin still offer it', () {
      for (final platform in [
        TargetPlatform.android,
        TargetPlatform.iOS,
        TargetPlatform.macOS,
      ]) {
        debugDefaultTargetPlatformOverride = platform;
        expect(GoogleAuth.platformCanSignIn(), isTrue, reason: '$platform');
        GoogleAuth.instance.resetForTesting();
        GoogleAuth.instance.probe();
        expect(GoogleAuth.instance.canOffer, isTrue, reason: '$platform');
      }
    });
  });

  group('the embedded trailer', () {
    test('plays inline where the player exists', () {
      for (final platform in [
        TargetPlatform.android,
        TargetPlatform.iOS,
        TargetPlatform.macOS,
      ]) {
        debugDefaultTargetPlatformOverride = platform;
        expect(trailerPlaysInline(), isTrue, reason: '$platform');
      }
    });

    test('hands off to the browser where it does not', () {
      for (final platform in [TargetPlatform.windows, TargetPlatform.linux]) {
        debugDefaultTargetPlatformOverride = platform;
        expect(trailerPlaysInline(), isFalse, reason: '$platform');
      }
    });
  });

  group('the phone field', () {
    test('is optional, so anyone outside Egypt can sign up', () {
      expect(isValidPhoneNumber(''), isTrue);
      expect(isValidPhoneNumber('   '), isTrue);
    });

    test('accepts numbers from other countries when one is typed', () {
      for (final number in [
        '01010407802', // Egypt
        '+44 7700 900123', // United Kingdom
        '+1 (415) 555-2671', // United States
        '+49 30 12345678', // Germany
        '+971 50 123 4567', // UAE
        '0090 532 123 45 67',
      ]) {
        expect(isValidPhoneNumber(number), isTrue, reason: number);
      }
    });

    test('still refuses something that is not a phone number', () {
      for (final bad in ['abc', '12345', '+++', '+1234567890123456', 'call me']) {
        expect(isValidPhoneNumber(bad), isFalse, reason: bad);
      }
    });
  });
}

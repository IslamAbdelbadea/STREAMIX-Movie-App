import 'package:flutter_test/flutter_test.dart';
import 'package:streamix/core/account_deletion.dart';

void main() {
  test('the account goes first, the profile document after it', () async {
    final order = <String>[];

    await deleteAccount(
      deleteUser: () async => order.add('account'),
      deleteProfile: () async => order.add('profile'),
    );

    expect(order, ['account', 'profile'],
        reason: 'a profile removed before a failed account deletion leaves '
            'the person with no data and the account still open');
  });

  test('a profile document left behind does not fail the deletion', () async {
    var profileTried = false;

    await deleteAccount(
      deleteUser: () async {},
      deleteProfile: () async {
        profileTried = true;
        throw Exception('permission-denied');
      },
    );

    expect(profileTried, isTrue,
        reason: 'the cleanup is attempted even though it may fail');
  });

  test('a failed account deletion removes nothing', () async {
    var profileTouched = false;

    await expectLater(
      deleteAccount(
        deleteUser: () async => throw Exception('requires-recent-login'),
        deleteProfile: () async => profileTouched = true,
      ),
      throwsException,
    );

    expect(profileTouched, isFalse,
        reason: 'the account survived, so its data has to survive with it');
  });
}

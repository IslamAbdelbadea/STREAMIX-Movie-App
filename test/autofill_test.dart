import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamix/core/localization/localization_service.dart';
import 'package:streamix/core/theme/app_theme.dart';
import 'package:streamix/features/auth/register_screen.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('the sign-up fields tell the password manager what they are',
      (tester) async {
    await LocalizationService().init();
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark(),
      home: const RegisterScreen(firstRun: true),
      routes: {'Home': (_) => const Scaffold(body: Text('home'))},
    ));
    await tester.pump();

    // The hints land on the editable itself, not on the form field wrapper.
    final fields = tester
        .widgetList<EditableText>(find.byType(EditableText))
        .map((f) => f.autofillHints?.toList() ?? const <String>[])
        .toList();

    expect(fields.length, 5, reason: 'name, email, password, confirm, phone');
    expect(fields[0], contains(AutofillHints.name));
    expect(fields[1], contains(AutofillHints.email));
    expect(fields[2], contains(AutofillHints.newPassword));
    expect(fields[3], contains(AutofillHints.newPassword));
    expect(fields[4], contains(AutofillHints.telephoneNumber));
    expect(find.byType(AutofillGroup), findsOneWidget,
        reason: 'one group so the pair is offered and saved together');
  });
}

import 'package:flutter/material.dart';

/// Going back has to work even when there is nothing behind the screen.
///
/// On the web every screen has an address, so a reload or a shared link can put
/// someone on the register, reset or profile-edit page with no history under
/// it. A plain pop there removes the only route and leaves a blank window, so
/// the arrow falls back to the screen that would normally have led here.
void goBack(BuildContext context, {required String fallbackRoute}) {
  final navigator = Navigator.of(context);
  if (navigator.canPop()) {
    navigator.pop();
    return;
  }
  navigator.pushReplacementNamed(fallbackRoute);
}

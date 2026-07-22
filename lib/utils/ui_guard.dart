import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Every Firestore write from the UI goes through here: try/catch around the
/// async action, with a success or failure SnackBar either way. Keeps the
/// "safely caught, user-facing feedback" requirement in one place instead of
/// repeated per button handler across the 4 module screens. Returns whether
/// the action succeeded, so callers can chain follow-up UI (e.g. closing a
/// bottom sheet) only on success — existing call sites that ignore the
/// return value are unaffected.
Future<bool> runGuarded(
  BuildContext context,
  Future<void> Function() action, {
  String? successMessage,
}) async {
  try {
    await action();
    if (successMessage != null && context.mounted) {
      _showSnack(context, successMessage, success: true);
    }
    return true;
  } catch (e) {
    if (context.mounted) {
      _showSnack(context, 'Something went wrong: $e', success: false);
    }
    return false;
  }
}

void _showSnack(BuildContext context, String message, {required bool success}) {
  ScaffoldMessenger.of(context).hideCurrentSnackBar();
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(message),
      backgroundColor: success ? AppColors.successText : AppColors.dangerText,
      duration: Duration(seconds: success ? 2 : 4),
    ),
  );
}

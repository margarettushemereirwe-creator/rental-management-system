import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'confirm_dialog.dart';

/// Returns an AppBar leading widget: back button that pops or goes to dashboard.
/// Use on all authenticated screens so every page has a visible back button.
Widget buildBackLeading(BuildContext context) {
  final router = GoRouter.of(context);
  return IconButton(
    icon: const Icon(Icons.arrow_back),
    onPressed: () {
      if (router.canPop()) {
        context.pop();
      } else {
        context.go('/dashboard');
      }
    },
  );
}

/// Returns an AppBar leading widget for auth screens (e.g. Register): back pops to previous.
Widget buildAuthBackLeading(BuildContext context) {
  return IconButton(
    icon: const Icon(Icons.arrow_back),
    onPressed: () {
      if (GoRouter.of(context).canPop()) {
        context.pop();
      }
    },
  );
}

/// Wraps the app with exit confirmation when Android back would close the app.
/// Use only on root screens: Login and Dashboard.
Future<void> showExitConfirmAndPop(BuildContext context) async {
  final confirmed = await showConfirmDialog(
    context,
    title: 'Exit app',
    message: 'Do you really want to exit?',
    confirmLabel: 'Exit',
    isDestructive: true,
  );
  if (confirmed && context.mounted) {
    SystemNavigator.pop();
  }
}

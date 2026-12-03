import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/constants/routes.dart';
import '../core/widgets/app_error_view.dart';

class RouteErrorScreen extends StatelessWidget {
  const RouteErrorScreen({this.error, super.key});

  final String? error;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AppErrorView(
        title: 'Page not found',
        message: 'That screen does not exist in this build.',
        details: error,
        retryLabel: 'Go to start',
        onRetry: () => context.go(AppRoutes.splash),
      ),
    );
  }
}

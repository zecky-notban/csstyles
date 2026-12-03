import 'package:flutter/material.dart';

import '../domain/gamification.dart';

/// Shows the clues already bought for a box.
///
/// Buying a clue no longer opens this dialog; it only shows a short
/// "Clue bought" toast.
Future<void> showClueDialog(
  BuildContext context, {
  required String clue,
  required CssConcept concept,
  required List<String> properties,
}) {
  final ThemeData theme = Theme.of(context);
  final ColorScheme scheme = theme.colorScheme;
  final TextStyle? codeStyle = theme.textTheme.bodyMedium?.copyWith(
    fontFamily: 'monospace',
    fontWeight: FontWeight.w700,
    color: scheme.primary,
  );

  return showDialog<void>(
    context: context,
    builder: (BuildContext dialogContext) => AlertDialog(
      icon: Icon(concept.icon, size: 32),
      title: const Text('Clue'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(clue, style: theme.textTheme.bodyLarge?.copyWith(height: 1.5)),
            if (properties.isNotEmpty) ...<Widget>[
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.07),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: scheme.primary.withValues(alpha: 0.4),
                    width: 1.5,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    for (final String property in properties)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Icon(
                              Icons.check_circle_outline_rounded,
                              size: 16,
                              color: scheme.primary,
                            ),
                            const SizedBox(width: 8),
                            Expanded(child: Text(property, style: codeStyle)),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      actions: <Widget>[
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('Got it'),
        ),
      ],
    ),
  );
}

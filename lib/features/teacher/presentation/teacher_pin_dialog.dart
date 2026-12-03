import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../services/teacher_approval_service.dart';
import '../../gamification/application/gamification_controller.dart';
import '../../profiles/domain/student_profile.dart';
import '../../session/application/session_controller.dart';

Future<bool> requestTeacherPin(
  BuildContext context, {
  required TeacherApprovalService service,
  String title = 'Teacher PIN required',
  String reason = 'Enter the teacher PIN to continue.',
  String confirmLabel = 'Unlock & leave',
  String cancelLabel = 'Stay',
  bool locked = false,
}) async {
  final bool hasPin = await service.hasPin();
  if (!context.mounted) {
    return false;
  }

  if (!hasPin) {
    await showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        icon: const Icon(Icons.shield_outlined),
        title: const Text('Teacher PIN not set'),
        content: const Text(
          'No teacher PIN is configured on this device yet, so this action '
          'cannot be locked. Ask a teacher to set one from Teacher mode.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
    return true;
  }

  final bool? ok = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (BuildContext dialogContext) => _TeacherPinDialog(
      service: service,
      title: title,
      reason: reason,
      confirmLabel: confirmLabel,
      cancelLabel: cancelLabel,
      locked: locked,
    ),
  );
  return ok ?? false;
}

class _TeacherPinDialog extends StatefulWidget {
  const _TeacherPinDialog({
    required this.service,
    required this.title,
    required this.reason,
    required this.confirmLabel,
    required this.cancelLabel,
    required this.locked,
  });

  final TeacherApprovalService service;
  final String title;
  final String reason;
  final String confirmLabel;
  final String cancelLabel;
  final bool locked;

  @override
  State<_TeacherPinDialog> createState() => _TeacherPinDialogState();
}

class _TeacherPinDialogState extends State<_TeacherPinDialog> {
  final TextEditingController _controller = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) {
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });

    final String pin = _controller.text.trim();
    final bool ok = await widget.service.verifyPin(pin);
    if (!mounted) {
      return;
    }
    if (ok) {
      if (pin == AppConstants.cheatPin) {
        await _grantCheatXp();
        if (!mounted) {
          return;
        }
      }
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _busy = false;
      _error = 'That PIN is not correct.';
    });
  }

  /// TEMPORARY cheat: the cheat PIN pays out [AppConstants.cheatXp] XP.
  Future<void> _grantCheatXp() async {
    final ProviderContainer container = ProviderScope.containerOf(
      context,
      listen: false,
    );
    final StudentProfile? student = container.read(sessionProvider).value;
    if (student == null) {
      return;
    }
    await container
        .read(gamificationControllerProvider)
        .grantXp(studentId: student.id, amount: AppConstants.cheatXp);
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Cheat: +${AppConstants.cheatXp} XP'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !widget.locked,
      child: AlertDialog(
        icon: const Icon(Icons.lock_outline_rounded),
        title: Text(widget.title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(widget.reason),
            const SizedBox(height: 16),
            TextField(
              controller: _controller,
              autofocus: true,
              obscureText: true,
              keyboardType: TextInputType.number,
              maxLength: 6,
              inputFormatters: <TextInputFormatter>[
                FilteringTextInputFormatter.digitsOnly,
              ],
              decoration: InputDecoration(
                labelText: 'Six-digit PIN',
                counterText: '',
                border: const OutlineInputBorder(),
                errorText: _error,
              ),
              onSubmitted: (_) => _submit(),
            ),
            if (widget.locked) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                'This dialog stays open until a teacher enters the PIN.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
        actions: <Widget>[
          if (!widget.locked)
            TextButton(
              onPressed: _busy ? null : () => Navigator.of(context).pop(false),
              child: Text(widget.cancelLabel),
            ),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: _busy
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(widget.confirmLabel),
          ),
        ],
      ),
    );
  }
}

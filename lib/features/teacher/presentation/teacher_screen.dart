import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/game_theme.dart';
import '../../../data/providers.dart';
import '../../../services/teacher_approval_service.dart';

class TeacherScreen extends ConsumerStatefulWidget {
  const TeacherScreen({super.key});

  @override
  ConsumerState<TeacherScreen> createState() => _TeacherScreenState();
}

class _TeacherScreenState extends ConsumerState<TeacherScreen> {
  final TextEditingController _pinController = TextEditingController();
  final TextEditingController _confirmController = TextEditingController();

  bool _loading = true;
  bool _hasPin = false;
  bool _unlocked = false;
  bool _busy = false;
  String? _error;
  List<TeacherApprovalRequest> _requests = const <TeacherApprovalRequest>[];

  TeacherApprovalService get _service =>
      ref.read(teacherApprovalServiceProvider);

  @override
  void initState() {
    super.initState();
    _loadPinState();
  }

  @override
  void dispose() {
    _pinController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _loadPinState() async {
    final bool hasPin = await _service.hasPin();
    if (!mounted) {
      return;
    }
    setState(() {
      _hasPin = hasPin;
      _loading = false;
    });
  }

  Future<void> _createPin() async {
    final String pin = _pinController.text;
    if (pin != _confirmController.text) {
      setState(() => _error = 'The two PINs do not match.');
      return;
    }
    if (!TeacherApprovalService.isValidPinFormat(pin)) {
      setState(() => _error = 'Use exactly six digits.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });
    await _service.setPin(pin);
    if (!mounted) {
      return;
    }
    _pinController.clear();
    _confirmController.clear();
    setState(() {
      _busy = false;
      _hasPin = true;
      _unlocked = true;
    });
    await _reloadRequests();
  }

  Future<void> _unlock() async {
    setState(() {
      _busy = true;
      _error = null;
    });

    final bool ok = await _service.verifyPin(_pinController.text);
    if (!mounted) {
      return;
    }
    if (!ok) {
      setState(() {
        _busy = false;
        _error = 'That PIN is not correct.';
      });
      return;
    }

    _pinController.clear();
    setState(() {
      _busy = false;
      _unlocked = true;
    });
    await _reloadRequests();
  }

  Future<void> _reloadRequests() async {
    final List<TeacherApprovalRequest> requests = await _service.requests();
    if (!mounted) {
      return;
    }
    setState(() => _requests = requests);
  }

  Future<void> _decide(TeacherApprovalRequest request, bool approved) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _service.decide(
        requestId: request.id,
        approved: approved,
        teacherName: 'Teacher',
      );
      await _reloadRequests();
    } catch (error) {
      if (mounted) {
        setState(() => _error = 'Could not update the request: $error');
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Teacher mode'),
        actions: <Widget>[
          if (_unlocked)
            IconButton(
              tooltip: 'Lock',
              icon: const Icon(Icons.lock_outline_rounded),
              onPressed: () => setState(() => _unlocked = false),
            ),
        ],
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 680),
                    child: _unlocked
                        ? _buildQueue(context)
                        : _buildGate(context),
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildGate(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(
                  Icons.admin_panel_settings_outlined,
                  color: scheme.primary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _hasPin ? 'Enter teacher PIN' : 'Set a teacher PIN',
                    style: theme.textTheme.titleLarge,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              _hasPin
                  ? 'Approving an interrupted attempt requires the six-digit '
                        'PIN set on this device.'
                  : 'Choose a six-digit PIN. Only a salted hash is stored on '
                        'this device — the PIN itself is never saved.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 20),
            _PinField(controller: _pinController, label: 'PIN'),
            if (!_hasPin) ...<Widget>[
              const SizedBox(height: 12),
              _PinField(controller: _confirmController, label: 'Confirm PIN'),
            ],
            if (_error != null) ...<Widget>[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: theme.textTheme.bodySmall?.copyWith(color: scheme.error),
              ),
            ],
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _busy ? null : (_hasPin ? _unlock : _createPin),
              child: Text(_hasPin ? 'Unlock' : 'Save PIN'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQueue(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final GameTheme game = GameTheme.of(context);

    final List<TeacherApprovalRequest> pending = _requests
        .where((TeacherApprovalRequest request) => request.isPending)
        .toList(growable: false);
    final List<TeacherApprovalRequest> decided = _requests
        .where((TeacherApprovalRequest request) => !request.isPending)
        .toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: <Widget>[
                Icon(Icons.verified_user_outlined, color: game.completed),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    pending.isEmpty
                        ? 'No attempts are waiting for approval.'
                        : '${pending.length} attempt'
                              '${pending.length == 1 ? '' : 's'} waiting for '
                              'approval.',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        for (final TeacherApprovalRequest request in pending)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _RequestCard(
              request: request,
              busy: _busy,
              onApprove: () => _decide(request, true),
              onReject: () => _decide(request, false),
            ),
          ),
        if (_error != null) ...<Widget>[
          const SizedBox(height: 4),
          Text(
            _error!,
            style: theme.textTheme.bodySmall?.copyWith(color: scheme.error),
          ),
          const SizedBox(height: 12),
        ],
        if (decided.isNotEmpty) ...<Widget>[
          const SizedBox(height: 8),
          Text('Recent decisions', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          for (final TeacherApprovalRequest request in decided.take(10))
            ListTile(
              dense: true,
              leading: Icon(
                request.status == ApprovalStatus.approved
                    ? Icons.check_circle_rounded
                    : Icons.cancel_rounded,
                size: 18,
                color: request.status == ApprovalStatus.approved
                    ? game.completed
                    : scheme.error,
              ),
              title: Text(
                '${request.studentName} · ${request.boxTitle}',
                style: theme.textTheme.bodyMedium,
              ),
              subtitle: Text(
                '${request.status.name} · ${_formatWhen(request.decidedAt ?? request.createdAt)}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ],
    );
  }
}

class _PinField extends StatelessWidget {
  const _PinField({required this.controller, required this.label});

  final TextEditingController controller;
  final String label;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      obscureText: true,
      maxLength: 6,
      inputFormatters: <TextInputFormatter>[
        FilteringTextInputFormatter.digitsOnly,
      ],
      decoration: InputDecoration(
        labelText: label,
        counterText: '',
        border: const OutlineInputBorder(),
      ),
    );
  }
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({
    required this.request,
    required this.busy,
    required this.onApprove,
    required this.onReject,
  });

  final TeacherApprovalRequest request;
  final bool busy;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final GameTheme game = GameTheme.of(context);

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: game.inProgress.withValues(alpha: 0.4)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(Icons.flag_outlined, size: 18, color: game.inProgress),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${request.studentName} · Level ${request.levelNumber}',
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                Text(
                  _formatWhen(request.createdAt),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(request.boxTitle, style: theme.textTheme.bodyMedium),
            const SizedBox(height: 4),
            Text(
              request.interruptions == 1
                  ? '1 app interruption recorded.'
                  : '${request.interruptions} app interruptions recorded.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: <Widget>[
                FilledButton.icon(
                  onPressed: busy ? null : onApprove,
                  icon: const Icon(Icons.check_rounded, size: 18),
                  label: const Text('Approve'),
                ),
                OutlinedButton.icon(
                  onPressed: busy ? null : onReject,
                  icon: const Icon(Icons.close_rounded, size: 18),
                  label: const Text('Reject'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

String _formatWhen(DateTime when) {
  final DateTime local = when.toLocal();
  final String day = local.day.toString().padLeft(2, '0');
  final String month = local.month.toString().padLeft(2, '0');
  final String hour = local.hour.toString().padLeft(2, '0');
  final String minute = local.minute.toString().padLeft(2, '0');
  return '$day/$month $hour:$minute';
}

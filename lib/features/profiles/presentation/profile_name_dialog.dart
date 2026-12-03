import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/utils/identity.dart';

class ProfileNameDialog extends StatefulWidget {
  const ProfileNameDialog({
    required this.title,
    required this.actionLabel,
    this.initialName = '',
    this.existingNames = const <String>[],
    super.key,
  });

  final String title;
  final String actionLabel;
  final String initialName;
  final List<String> existingNames;

  @override
  State<ProfileNameDialog> createState() => _ProfileNameDialogState();
}

class _ProfileNameDialogState extends State<ProfileNameDialog> {
  late final TextEditingController _controller;
  String? _error;
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialName);
    _controller.addListener(_clearError);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      _controller.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _controller.text.length,
      );
    }
  }

  @override
  void dispose() {
    _controller
      ..removeListener(_clearError)
      ..dispose();
    super.dispose();
  }

  void _clearError() {
    if (_error != null) {
      setState(() => _error = null);
    }
  }

  void _submit() {
    final String name = normalizeDisplayName(_controller.text);

    if (name.isEmpty) {
      setState(() => _error = 'Enter a name for the profile.');
      return;
    }
    if (name.length > 32) {
      setState(() => _error = 'Use 32 characters or fewer.');
      return;
    }

    final String lowered = name.toLowerCase();
    final bool duplicate = widget.existingNames.any(
      (String existing) =>
          normalizeDisplayName(existing).toLowerCase() == lowered,
    );
    if (duplicate) {
      setState(() => _error = 'A profile named "$name" already exists.');
      return;
    }

    Navigator.of(context).pop(name);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            TextField(
              controller: _controller,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.done,
              maxLength: 32,
              inputFormatters: <TextInputFormatter>[
                LengthLimitingTextInputFormatter(32),
              ],
              decoration: InputDecoration(
                labelText: 'Display name',
                hintText: 'e.g. Alex',
                errorText: _error,
                counterText: '',
              ),
              onSubmitted: (_) => _submit(),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _submit, child: Text(widget.actionLabel)),
      ],
    );
  }
}

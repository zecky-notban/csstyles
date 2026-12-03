import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/game_theme.dart';
import '../../../core/utils/responsive.dart';
import '../../code_editor/presentation/widgets/html_preview.dart';
import '../application/studio_providers.dart';
import '../domain/studio_draft.dart';

/// A free coding playground unlocked once every level has been cleared.
class StudioScreen extends ConsumerStatefulWidget {
  const StudioScreen({super.key});

  @override
  ConsumerState<StudioScreen> createState() => _StudioScreenState();
}

class _StudioScreenState extends ConsumerState<StudioScreen> {
  final TextEditingController _html = TextEditingController();
  final TextEditingController _css = TextEditingController();
  Timer? _saveTimer;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    unawaited(_seed());
  }

  Future<void> _seed() async {
    StudioDraft draft;
    try {
      draft = await ref.read(studioDraftProvider.future);
    } catch (_) {
      draft = StudioDraft.sample;
    }
    if (!mounted) {
      return;
    }
    _html.text = draft.html;
    _css.text = draft.css;
    _html.addListener(_onChanged);
    _css.addListener(_onChanged);
    setState(() => _ready = true);
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    _html.dispose();
    _css.dispose();
    super.dispose();
  }

  void _onChanged() {
    if (!_ready) {
      return;
    }
    // Rebuild so the live preview follows the typing.
    setState(() {});
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 400), _persist);
  }

  void _persist() {
    unawaited(
      ref
          .read(studioDraftProvider.notifier)
          .save(StudioDraft(html: _html.text, css: _css.text)),
    );
  }

  Future<void> _reset() async {
    _saveTimer?.cancel();
    await ref.read(studioDraftProvider.notifier).reset();
    if (!mounted) {
      return;
    }
    setState(() {
      _html.text = StudioDraft.sample.html;
      _css.text = StudioDraft.sample.css;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Studio reset to the sample page.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppBar(
        centerTitle: true,
        title: const Text('Secret Studio'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Reset to the sample page',
            onPressed: _ready ? _reset : null,
            icon: const Icon(Icons.restart_alt_rounded),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(20),
          child: Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              'Free coding · saved automatically',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
      body: !_ready
          ? const Center(child: CircularProgressIndicator())
          : context.isCompact
          ? _compactLayout(context)
          : _wideLayout(context),
    );
  }

  Widget _compactLayout(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Column(
        children: <Widget>[
          const TabBar(
            tabs: <Widget>[
              Tab(icon: Icon(Icons.code_rounded), text: 'Code'),
              Tab(icon: Icon(Icons.visibility_rounded), text: 'Preview'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: <Widget>[
                SingleChildScrollView(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      _CodePanel(
                        title: 'index.html',
                        controller: _html,
                        maxLines: 14,
                      ),
                      const SizedBox(height: 12),
                      _CodePanel(
                        title: 'styles.css',
                        controller: _css,
                        maxLines: 14,
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: _PreviewPanel(html: _html.text, css: _css.text),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _wideLayout(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: Row(
        children: <Widget>[
          Expanded(
            flex: 3,
            child: Column(
              children: <Widget>[
                Expanded(
                  child: _CodePanel(
                    title: 'index.html',
                    controller: _html,
                    expand: true,
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: _CodePanel(
                    title: 'styles.css',
                    controller: _css,
                    expand: true,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: _PreviewPanel(html: _html.text, css: _css.text),
          ),
        ],
      ),
    );
  }
}

class _CodePanel extends StatelessWidget {
  const _CodePanel({
    required this.title,
    required this.controller,
    this.expand = false,
    this.maxLines = 14,
  });

  final String title;
  final TextEditingController controller;
  final bool expand;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    final Widget field = TextField(
      controller: controller,
      expands: expand,
      maxLines: expand ? null : maxLines,
      textAlignVertical: TextAlignVertical.top,
      style: const TextStyle(
        fontFamily: 'monospace',
        fontSize: 13,
        height: 1.5,
      ),
      decoration: const InputDecoration(
        border: OutlineInputBorder(),
        isDense: true,
        contentPadding: EdgeInsets.all(12),
      ),
    );

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
          children: <Widget>[
            Text(title, style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            if (expand) Expanded(child: field) else field,
          ],
        ),
      ),
    );
  }
}

class _PreviewPanel extends StatelessWidget {
  const _PreviewPanel({required this.html, required this.css});

  final String html;
  final String css;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final GameTheme game = GameTheme.of(context);

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(Icons.visibility_rounded, size: 18, color: game.available),
                const SizedBox(width: 8),
                Text('Live preview', style: theme.textTheme.titleSmall),
                const Spacer(),
                Text(
                  'index.html + styles.css',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: HtmlPreview(html: html, css: css),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

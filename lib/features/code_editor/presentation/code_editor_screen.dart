import 'package:flutter/material.dart';

import '../../../core/theme/game_theme.dart';
import '../../../core/utils/responsive.dart';
import '../../content/domain/challenge_content.dart';
import '../../evaluation/presentation/widgets/evaluation_service.dart';
import '../../gamification/domain/gamification.dart';
import '../../gamification/presentation/clue_dialog.dart';
import '../../gamification/presentation/gamification_widgets.dart';
import '../domain/clue_scaffold.dart';
import 'widgets/html_preview.dart';

class CodeEditorScreen extends StatefulWidget {
  const CodeEditorScreen({
    super.key,
    required this.levelNumber,
    required this.boxId,
    required this.starterHtml,
    required this.starterCss,
    required this.checks,
    required this.onSubmit,
    this.passingScore = 70,
    this.boxTitle = '',
    this.brief = '',
    this.instructions = const <SolveInstruction>[],
    this.onBuyClue,
    this.onChecksPassed,
    this.xp = 0,
    this.clue = '',
    this.clueProperties = const <String>{},
    this.clueValues = const <String>{},
  });

  final int levelNumber;
  final String boxId;
  final String starterHtml;
  final String starterCss;
  final List<StyleCheck> checks;
  final int passingScore;

  final ValueChanged<EvaluationResult> onSubmit;

  final String boxTitle;

  final String brief;

  final List<SolveInstruction> instructions;

  final Future<bool> Function(ClueOffer offer)? onBuyClue;

  final VoidCallback? onChecksPassed;

  final int xp;

  /// Normal prose clue shown by every clue popup.
  final String clue;

  /// Properties already bought for this box, keyed without the level/box part.
  final Set<String> clueProperties;

  /// Properties whose example value clue was already bought for this box.
  final Set<String> clueValues;

  @override
  State<CodeEditorScreen> createState() => _CodeEditorScreenState();
}

class _CodeEditorScreenState extends State<CodeEditorScreen> {
  final _htmlController = TextEditingController();
  final _cssController = TextEditingController();

  bool _isChecking = false;
  EvaluationResult? _result;
  bool _changedSinceCheck = false;
  bool _clueBusy = false;

  final Set<String> _boughtProperties = <String>{};
  final Set<String> _boughtValues = <String>{};
  late final CssConcept _clueConcept;
  late final String _clueText;

  bool get _passed => (_result?.passed ?? false) && !_changedSinceCheck;

  @override
  void initState() {
    super.initState();
    _clueConcept = conceptForProperties(
      widget.checks.map((StyleCheck check) => check.property),
    );
    final List<String> pool = kClues[_clueConcept] ?? const <String>[];
    _clueText = widget.clue.trim().isNotEmpty
        ? widget.clue.trim()
        : pool.isEmpty
        ? 'Think about which CSS property changes this part of the page.'
        : pool.first;

    _boughtProperties.addAll(
      widget.clueProperties.map(ClueScaffold.normalizeProperty),
    );
    _boughtValues.addAll(widget.clueValues.map(ClueScaffold.normalizeProperty));

    _htmlController.text = _starterHtml;
    _cssController.text = _starterCss;
    _applyBoughtClues();

    _htmlController.addListener(_onCodeChanged);
    _cssController.addListener(_onCodeChanged);
  }

  @override
  void didUpdateWidget(covariant CodeEditorScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final int before = _boughtProperties.length + _boughtValues.length;
    _boughtProperties.addAll(
      widget.clueProperties.map(ClueScaffold.normalizeProperty),
    );
    _boughtValues.addAll(widget.clueValues.map(ClueScaffold.normalizeProperty));
    if (_boughtProperties.length + _boughtValues.length != before) {
      _applyBoughtClues();
    }
  }

  @override
  void dispose() {
    _htmlController.removeListener(_onCodeChanged);
    _cssController.removeListener(_onCodeChanged);
    _htmlController.dispose();
    _cssController.dispose();
    super.dispose();
  }

  String get _starterHtml => widget.starterHtml.isNotEmpty
      ? widget.starterHtml
      : _defaultStarterHtml();

  String get _starterCss =>
      widget.starterCss.isNotEmpty ? widget.starterCss : _defaultStarterCss();

  String _defaultStarterHtml() =>
      '<!DOCTYPE html><html><head><meta charset="utf-8"><title>Mystery Tiles</title></head><body></body></html>';

  String _defaultStarterCss() =>
      'body { margin: 0; font-family: system-ui, sans-serif; }';

  List<CssPropertyCheck> get _propertyChecks => widget.checks
      .map(
        (StyleCheck check) => CssPropertyCheck(
          selector: check.selector,
          property: check.property,
          expected: check.expected,
          points: check.points,
          source: _sourceFor(check.source),
        ),
      )
      .toList();

  CssSource _sourceFor(String source) => switch (source) {
    'external' => CssSource.external,
    'internal' => CssSource.internal,
    'inline' => CssSource.inline,
    _ => CssSource.any,
  };

  CssSource? get _requiredSource {
    for (final StyleCheck check in widget.checks) {
      final CssSource source = _sourceFor(check.source);
      if (source != CssSource.any) {
        return source;
      }
    }
    return null;
  }

  bool get _hideCssFile {
    final CssSource? required = _requiredSource;
    return required == CssSource.internal || required == CssSource.inline;
  }

  String? get _cssMethodHint => switch (_requiredSource) {
    CssSource.internal =>
      'This challenge uses INTERNAL CSS. The styles.css file is hidden — '
          'write your rules inside a <style> tag in index.html.',
    CssSource.inline =>
      'This challenge uses INLINE CSS. The styles.css file is hidden — add '
          'style="" attributes directly on the elements in index.html.',
    CssSource.external =>
      'This challenge uses EXTERNAL CSS. Write your rules in styles.css.',
    CssSource.any || null => null,
  };

  int get _clueTotal => ClueScaffold.uniqueProperties(widget.checks).length;

  List<String> get _orderedBoughtProperties {
    final List<String> properties = ClueScaffold.uniqueProperties(
      widget.checks,
    );
    return <String>[
      for (final String property in properties)
        if (_boughtProperties.contains(property)) property,
    ];
  }

  int get _clueCount => _orderedBoughtProperties.length;

  int get _clueCost => Xp.clueCost;

  List<String> get _orderedBoughtValues {
    final List<String> properties = ClueScaffold.uniqueProperties(
      widget.checks,
    );
    return <String>[
      for (final String property in properties)
        if (_boughtValues.contains(property)) property,
    ];
  }

  ClueOffer? get _nextClue => ClueScaffold.nextOffer(
    checks: widget.checks,
    purchased: _boughtProperties,
    valued: _boughtValues,
    html: _htmlController.text,
    css: _cssController.text,
  );

  String get _clueTooltip {
    if (_passed) {
      return _clueCount > 0 ? 'View clues' : 'Clues disabled';
    }
    final ClueOffer? offer = _nextClue;
    if (offer != null) {
      return offer.isValue
          ? 'Buy the example value for ${offer.property} '
                '(${offer.step} of ${offer.total}) — $_clueCost XP'
          : 'Buy clue ${offer.step} of ${offer.total} — $_clueCost XP';
    }
    return _clueCount > 0 ? 'View clues' : 'Clue';
  }

  void _applyBoughtClues() {
    String html = _htmlController.text;
    String css = _cssController.text;
    if (_boughtProperties.contains(ClueScaffold.mechanismClue)) {
      final ClueEdit mechanism = ClueScaffold.addMechanism(
        html: html,
        css: css,
        checks: widget.checks,
      );
      html = mechanism.html;
      css = mechanism.css;
    }
    for (final String property in _orderedBoughtProperties) {
      final ClueEdit edit = ClueScaffold.addProperty(
        html: html,
        css: css,
        property: property,
        checks: widget.checks,
      );
      html = edit.html;
      css = edit.css;
    }
    for (final String property in _orderedBoughtValues) {
      final ClueEdit edit = ClueScaffold.addValue(
        html: html,
        css: css,
        property: property,
        checks: widget.checks,
      );
      html = edit.html;
      css = edit.css;
    }
    if (html != _htmlController.text) {
      _htmlController.text = html;
    }
    if (css != _cssController.text) {
      _cssController.text = css;
    }
  }

  Future<void> _handleCluePressed() async {
    if (_clueBusy) {
      return;
    }
    if (!_passed) {
      final ClueOffer? offer = _nextClue;
      if (offer != null && widget.onBuyClue != null) {
        await _buyClue(offer);
        return;
      }
    }
    if (_clueCount > 0) {
      await _viewClues();
      return;
    }
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _passed
              ? 'You passed this challenge, so clues are no longer needed.'
              : 'Every property in this tile is already in your code.',
        ),
      ),
    );
  }

  Future<void> _buyClue(ClueOffer offer) async {
    final Future<bool> Function(ClueOffer offer)? buy = widget.onBuyClue;
    if (buy == null || _clueBusy) {
      return;
    }

    setState(() => _clueBusy = true);
    bool bought = false;
    try {
      bought = await buy(offer);
    } finally {
      if (mounted) {
        setState(() => _clueBusy = false);
      }
    }
    if (!bought || !mounted) {
      return;
    }

    if (offer.isValue) {
      _boughtValues.add(offer.property);
    } else {
      _boughtProperties.add(offer.property);
    }
    final ClueEdit edit = offer.isMechanism
        ? ClueScaffold.addMechanism(
            html: _htmlController.text,
            css: _cssController.text,
            checks: widget.checks,
          )
        : offer.isValue
        ? ClueScaffold.addValue(
            html: _htmlController.text,
            css: _cssController.text,
            property: offer.property,
            checks: widget.checks,
          )
        : ClueScaffold.addProperty(
            html: _htmlController.text,
            css: _cssController.text,
            property: offer.property,
            checks: widget.checks,
          );
    if (edit.html != _htmlController.text) {
      _htmlController.text = edit.html;
    }
    if (edit.css != _cssController.text) {
      _cssController.text = edit.css;
    }
    if (!mounted) {
      return;
    }
    setState(() => _changedSinceCheck = true);
    _showClueBoughtToast();
  }

  /// Short pop-up confirmation shown after a clue is bought, instead of a
  /// whole dialog that the player has to dismiss.
  void _showClueBoughtToast() {
    if (!mounted) {
      return;
    }
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        width: 200,
        duration: const Duration(milliseconds: 1300),
        content: TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0.4, end: 1),
          duration: const Duration(milliseconds: 380),
          curve: Curves.elasticOut,
          builder: (BuildContext context, double scale, Widget? child) =>
              Transform.scale(scale: scale, child: child),
          child: const Text('Clue bought', textAlign: TextAlign.center),
        ),
      ),
    );
  }

  Future<void> _viewClues() async {
    if (!mounted) {
      return;
    }
    _applyBoughtClues();
    final List<String> bought = _orderedBoughtProperties;
    if (bought.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('You have not bought a clue yet.')),
      );
      return;
    }
    await showClueDialog(
      context,
      clue: _clueText,
      concept: _clueConcept,
      properties: bought,
    );
  }

  Future<void> _runChecks() async {
    if (_isChecking) return;

    if (widget.checks.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('This challenge has no checks yet.')),
      );
      return;
    }

    setState(() => _isChecking = true);
    final String html = _htmlController.text;
    final String css = _cssController.text;
    final EvaluationResult result = await EvaluationService.evaluateChallenge(
      html: html,
      css: css,
      checks: _propertyChecks,
      passingScore: widget.passingScore,
    );
    if (!mounted) return;

    final bool changed =
        _htmlController.text != html || _cssController.text != css;

    setState(() {
      _result = result;
      _isChecking = false;
      _changedSinceCheck = changed;
    });

    if (changed) {
      return;
    }

    if (result.passed) {
      widget.onChecksPassed?.call();
      await _showSuccessDialog(result);
    } else {
      await _showMissingDialog(result);
    }
  }

  Future<void> _showSuccessDialog(EvaluationResult result) async {
    if (!mounted) {
      return;
    }
    final Color successColor = GameTheme.of(context).completed;
    final bool? proceed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) => AlertDialog(
        icon: Icon(Icons.check_circle_rounded, size: 44, color: successColor),
        title: const Text('Congratulations!'),
        content: const Text('You solved the challenge.'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('View code'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    if (proceed == true && mounted) {
      widget.onSubmit(result);
    }
  }

  Future<void> _showMissingDialog(EvaluationResult result) async {
    final List<String> missing = <String>[];
    for (int i = 0; i < widget.checks.length; i++) {
      final RequirementResult? requirement = i < result.requirements.length
          ? result.requirements[i]
          : null;
      if (requirement?.passed != true) {
        missing.add(widget.checks[i].label);
      }
    }
    if (missing.isEmpty || !mounted) {
      return;
    }

    final ThemeData theme = Theme.of(context);
    await showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        icon: Icon(
          Icons.search_off_rounded,
          size: 32,
          color: theme.colorScheme.error,
        ),
        title: const Text('Not quite yet'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'These requirements are still missing:',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 12),
              for (final String label in missing)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Icon(
                          Icons.cancel_rounded,
                          size: 18,
                          color: theme.colorScheme.error,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(label, style: theme.textTheme.bodyMedium),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        actions: <Widget>[
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Keep trying'),
          ),
        ],
      ),
    );
  }

  void _onCodeChanged() {
    if (!mounted) return;

    // Rebuild on every edit so the live preview keeps up. Once code changes,
    // any earlier check result is marked stale until the checks run again.
    setState(() {
      _changedSinceCheck = true;
    });
  }

  void _resetToStarter() {
    _htmlController.text = _starterHtml;
    _cssController.text = _starterCss;
    _applyBoughtClues();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _clueCount == 0
              ? 'Code reset to starter files.'
              : 'Code reset. Your bought clue code was restored.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isCompact = context.isCompact;

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        centerTitle: true,

        title: XpBadge(xp: widget.xp),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(20),
          child: Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              widget.boxTitle.isEmpty
                  ? 'Level ${widget.levelNumber} · Tile ${widget.boxId}'
                  : 'Level ${widget.levelNumber} · ${widget.boxTitle}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        actions: <Widget>[
          if (widget.onBuyClue != null)
            IconButton(
              icon: Icon(
                _clueCount > 0
                    ? Icons.lightbulb_rounded
                    : Icons.lightbulb_outline_rounded,
                color: _clueCount > 0
                    ? Theme.of(context).colorScheme.primary
                    : null,
              ),
              tooltip: _clueTooltip,
              onPressed: _clueBusy ? null : _handleCluePressed,
            ),
          IconButton(
            icon: const Icon(Icons.checklist_rounded),
            tooltip: 'Run checks',
            onPressed: _isChecking ? null : _runChecks,
          ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Reset to starter',
            onPressed: _resetToStarter,
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          return isCompact ? _mobileLayout(context) : _desktopLayout(context);
        },
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.only(bottom: 8),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
          child: _passed
              ? SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () => widget.onSubmit(_result!),
                    icon: const Icon(Icons.arrow_forward_rounded),
                    label: const Text('Finish challenge'),
                  ),
                )
              : SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _isChecking ? null : _runChecks,
                    icon: _isChecking
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.play_arrow_rounded),
                    label: Text(_isChecking ? 'Checking…' : 'Check my code'),
                  ),
                ),
        ),
      ),
    );
  }

  Widget _mobileLayout(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: Column(
        children: <Widget>[
          const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: <Widget>[
              Tab(icon: Icon(Icons.flag_outlined), text: 'Mission'),
              Tab(icon: Icon(Icons.code_rounded), text: 'Code'),
              Tab(icon: Icon(Icons.visibility_rounded), text: 'Preview'),
              Tab(icon: Icon(Icons.checklist_rounded), text: 'Checks'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: <Widget>[
                _MissionPanel(
                  boxTitle: widget.boxTitle,
                  brief: widget.brief,
                  instructions: widget.instructions,
                  onBuyClue: widget.onBuyClue != null && _nextClue != null
                      ? _handleCluePressed
                      : null,
                  onViewClue: _clueCount > 0 ? _viewClues : null,
                  clueCount: _clueCount,
                  clueTotal: _clueTotal,
                  clueStep: _nextClue?.step ?? 1,
                  clueValue: _nextClue?.isValue ?? false,
                  clueEnabled: !_passed,
                  clueCost: _clueCost,
                ),
                _mobileEditorTab(context),
                _mobilePreviewTab(context),
                _ChecksPanel(
                  checks: widget.checks,
                  result: _result,
                  isChecking: _isChecking,
                  xp: widget.xp,
                  stale: _changedSinceCheck,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _mobileEditorTab(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (_cssMethodHint != null) ...<Widget>[
            _MethodHint(text: _cssMethodHint!),
            const SizedBox(height: 16),
          ],
          Text('index.html', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          _CodeTextField(
            controller: _htmlController,
            label: 'HTML',
            maxLines: 12,
          ),
          if (!_hideCssFile) ...<Widget>[
            const SizedBox(height: 24),
            Text('styles.css', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            _CodeTextField(
              controller: _cssController,
              label: 'CSS',
              maxLines: 12,
            ),
          ],
          const SizedBox(height: 16),
          Text(
            'Tip: CSS works in styles.css, in a <style> tag in index.html, '
            'or with inline style="" attributes. Colors can be a name (red) or '
            'a hex code — both count.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _mobilePreviewTab(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: _PreviewPanel(
        html: _htmlController.text,
        css: _cssController.text,
      ),
    );
  }

  Widget _desktopLayout(BuildContext context) {
    final bool expanded = context.isExpanded;
    return Row(
      children: <Widget>[
        const SizedBox(width: 16),
        Expanded(
          flex: 3,
          child: Column(
            children: <Widget>[
              if (_cssMethodHint != null) ...<Widget>[
                const SizedBox(height: 12),
                _MethodHint(text: _cssMethodHint!),
              ],
              Expanded(
                child: _CodeArea(
                  html: _htmlController,
                  css: _cssController,

                  stacked: !expanded,

                  showCss: !_hideCssFile,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 2,
          child: _SideTabs(
            boxTitle: widget.boxTitle,
            brief: widget.brief,
            instructions: widget.instructions,
            onBuyClue: widget.onBuyClue != null && _nextClue != null
                ? _handleCluePressed
                : null,
            onViewClue: _clueCount > 0 ? _viewClues : null,
            clueCount: _clueCount,
            clueTotal: _clueTotal,
            clueStep: _nextClue?.step ?? 1,
            clueValue: _nextClue?.isValue ?? false,
            clueEnabled: !_passed,
            clueCost: _clueCost,
            checks: widget.checks,
            result: _result,
            isChecking: _isChecking,
            xp: widget.xp,
            stale: _changedSinceCheck,
            html: _htmlController.text,
            css: _cssController.text,
          ),
        ),
        const SizedBox(width: 16),
      ],
    );
  }
}

class _CodeArea extends StatelessWidget {
  const _CodeArea({
    required this.html,
    required this.css,
    required this.stacked,
    this.showCss = true,
  });

  final TextEditingController html;
  final TextEditingController css;
  final bool stacked;
  final bool showCss;

  @override
  Widget build(BuildContext context) {
    final Widget htmlPanel = _CodePanel(title: 'index.html', controller: html);
    if (!showCss) {
      return htmlPanel;
    }
    final Widget cssPanel = _CodePanel(title: 'styles.css', controller: css);

    if (stacked) {
      return Column(
        children: <Widget>[
          Expanded(child: htmlPanel),
          const SizedBox(height: 8),
          Expanded(child: cssPanel),
        ],
      );
    }
    return Row(
      children: <Widget>[
        Expanded(child: htmlPanel),
        const SizedBox(width: 12),
        Expanded(child: cssPanel),
      ],
    );
  }
}

class _MethodHint extends StatelessWidget {
  const _MethodHint({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.secondary.withValues(alpha: 0.55)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(
            Icons.info_outline_rounded,
            size: 18,
            color: scheme.onSecondaryContainer,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSecondaryContainer,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SideTabs extends StatelessWidget {
  const _SideTabs({
    required this.boxTitle,
    required this.brief,
    required this.instructions,
    required this.onBuyClue,
    required this.onViewClue,
    required this.clueCount,
    required this.clueTotal,
    required this.clueStep,
    required this.clueValue,
    required this.clueEnabled,
    required this.clueCost,
    required this.checks,
    required this.result,
    required this.isChecking,
    required this.xp,
    required this.stale,
    required this.html,
    required this.css,
  });

  final String boxTitle;
  final String brief;
  final List<SolveInstruction> instructions;
  final VoidCallback? onBuyClue;
  final VoidCallback? onViewClue;
  final int clueCount;
  final int clueTotal;
  final int clueStep;
  final bool clueValue;
  final bool clueEnabled;
  final int clueCost;
  final List<StyleCheck> checks;
  final EvaluationResult? result;
  final bool isChecking;
  final int xp;
  final bool stale;
  final String html;
  final String css;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return DefaultTabController(
      length: 3,
      child: Column(
        children: <Widget>[
          Material(
            color: theme.colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(16),
            clipBehavior: Clip.antiAlias,
            child: const TabBar(
              labelPadding: EdgeInsets.symmetric(horizontal: 4),
              tabs: <Widget>[
                Tab(icon: Icon(Icons.flag_outlined, size: 18), text: 'Mission'),
                Tab(
                  icon: Icon(Icons.checklist_rounded, size: 18),
                  text: 'Checks',
                ),
                Tab(
                  icon: Icon(Icons.visibility_rounded, size: 18),
                  text: 'Preview',
                ),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              children: <Widget>[
                _MissionPanel(
                  boxTitle: boxTitle,
                  brief: brief,
                  instructions: instructions,
                  onBuyClue: onBuyClue,
                  onViewClue: onViewClue,
                  clueCount: clueCount,
                  clueTotal: clueTotal,
                  clueStep: clueStep,
                  clueValue: clueValue,
                  clueEnabled: clueEnabled,
                  clueCost: clueCost,
                ),
                _ChecksPanel(
                  checks: checks,
                  result: result,
                  isChecking: isChecking,
                  xp: xp,
                  stale: stale,
                ),
                _PreviewPanel(html: html, css: css),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MissionPanel extends StatelessWidget {
  const _MissionPanel({
    required this.boxTitle,
    required this.brief,
    required this.instructions,
    this.onBuyClue,
    this.onViewClue,
    this.clueCount = 0,
    this.clueTotal = 0,
    this.clueStep = 1,
    this.clueValue = false,
    this.clueEnabled = true,
    this.clueCost = Xp.clueCost,
  });

  final String boxTitle;
  final String brief;
  final List<SolveInstruction> instructions;
  final VoidCallback? onBuyClue;
  final VoidCallback? onViewClue;
  final int clueCount;
  final int clueTotal;
  final int clueStep;
  final bool clueValue;
  final bool clueEnabled;
  final int clueCost;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final GameTheme game = GameTheme.of(context);

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(Icons.flag_outlined, size: 20, color: game.mysteryGlow),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    boxTitle.isEmpty ? 'Mission' : boxTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            if (onBuyClue != null || onViewClue != null) ...<Widget>[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  if (onBuyClue != null)
                    OutlinedButton.icon(
                      onPressed: clueEnabled ? onBuyClue : null,
                      icon: const Icon(
                        Icons.lightbulb_outline_rounded,
                        size: 18,
                      ),
                      label: Text(
                        clueEnabled
                            ? clueValue
                                  ? 'Buy value clue $clueStep of '
                                        '$clueTotal — $clueCost XP'
                                  : 'Buy clue $clueStep of $clueTotal — '
                                        '$clueCost XP'
                            : 'Clue buying disabled',
                      ),
                    ),
                  if (onViewClue != null)
                    TextButton.icon(
                      onPressed: onViewClue,
                      icon: const Icon(Icons.lightbulb_rounded, size: 18),
                      label: Text(clueCount == 1 ? 'View clue' : 'View clues'),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 10),
            Expanded(
              child: ListView(
                children: <Widget>[
                  if (brief.isNotEmpty)
                    Text(
                      brief,
                      style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
                    ),
                  if (instructions.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 16),
                    Container(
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
                          Row(
                            children: <Widget>[
                              Icon(
                                Icons.tips_and_updates_rounded,
                                size: 18,
                                color: scheme.primary,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'How to solve it',
                                style: theme.textTheme.titleSmall?.copyWith(
                                  color: scheme.primary,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          for (
                            int index = 0;
                            index < instructions.length;
                            index++
                          )
                            Padding(
                              padding: EdgeInsets.only(
                                bottom: index == instructions.length - 1
                                    ? 0
                                    : 8,
                              ),
                              child: instructions[index].isSubtitle
                                  ? Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.center,
                                      children: <Widget>[
                                        Container(
                                          width: 3,
                                          height: 16,
                                          decoration: BoxDecoration(
                                            color: scheme.primary,
                                            borderRadius: BorderRadius.circular(
                                              99,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            instructions[index].text,
                                            style: theme.textTheme.labelLarge
                                                ?.copyWith(
                                                  color: scheme.primary,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                          ),
                                        ),
                                      ],
                                    )
                                  : Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          '${_missionStepNumberAt(instructions, index)}.',
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                                color: scheme.primary,
                                                fontWeight: FontWeight.w800,
                                              ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            instructions[index].text,
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(height: 1.45),
                                          ),
                                        ),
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
          ],
        ),
      ),
    );
  }
}

/// Numbers only the real steps, so a subtitle in the middle of a section does
/// not skip a number.
int _missionStepNumberAt(List<SolveInstruction> instructions, int index) =>
    instructions
        .take(index + 1)
        .where((SolveInstruction step) => !step.isSubtitle)
        .length;

class _PreviewPanel extends StatelessWidget {
  const _PreviewPanel({required this.html, required this.css});

  final String html;
  final String css;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final GameTheme game = GameTheme.of(context);

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 12),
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
                  'scroll to see it all',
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

class _CodeTextField extends StatelessWidget {
  const _CodeTextField({
    required this.controller,
    required this.label,
    required this.maxLines,
  });

  final TextEditingController controller;
  final String label;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      maxLines: maxLines,
      style: const TextStyle(
        fontFamily: 'monospace',
        fontSize: 13,
        height: 1.5,
      ),
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        hintText: 'Enter $label code here…',
      ),
    );
  }
}

class _CodePanel extends StatelessWidget {
  const _CodePanel({required this.title, required this.controller});

  final String title;
  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(title, style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            Expanded(
              child: _CodeTextField(
                controller: controller,
                label: title,
                maxLines: 1000,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChecksPanel extends StatelessWidget {
  const _ChecksPanel({
    required this.checks,
    required this.result,
    required this.isChecking,
    required this.xp,
    required this.stale,
  });

  final List<StyleCheck> checks;
  final EvaluationResult? result;
  final bool isChecking;
  final int xp;
  final bool stale;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final GameTheme game = GameTheme.of(context);
    final EvaluationResult? current = result;
    final List<RequirementResult> results =
        current?.requirements ?? const <RequirementResult>[];

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(Icons.checklist_rounded, size: 20, color: game.inProgress),
                const SizedBox(width: 8),
                Text('Checks', style: theme.textTheme.titleMedium),
                const Spacer(),
                if (isChecking)
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else if (current != null)
                  Text(
                    stale
                        ? 'Check again'
                        : current.passed
                        ? 'Passed'
                        : 'Not yet',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: stale
                          ? game.inProgress
                          : current.passed
                          ? game.completed
                          : theme.colorScheme.error,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              current == null
                  ? 'Run the checks to see which requirements you have met.'
                  : stale
                  ? 'Code changed — run the checks again to update.'
                  : current.passed
                  ? 'All requirements met — you can continue.'
                  : 'Not passed yet: some requirements are still missing.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: checks.isEmpty
                  ? const Center(
                      child: Text('This challenge has no checks yet.'),
                    )
                  : ListView.separated(
                      itemCount: checks.length,
                      separatorBuilder: (BuildContext context, int index) =>
                          const Divider(height: 16),
                      itemBuilder: (BuildContext context, int index) {
                        final StyleCheck check = checks[index];
                        final RequirementResult? requirement =
                            index < results.length ? results[index] : null;
                        return _CheckTile(
                          check: check,
                          requirement: requirement,
                        );
                      },
                    ),
            ),
            const SizedBox(height: 12),
            _XpNote(xp: xp),
          ],
        ),
      ),
    );
  }
}

class _XpNote extends StatelessWidget {
  const _XpNote({required this.xp});

  final int xp;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: scheme.primaryContainer.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: scheme.primary.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: <Widget>[
          Icon(Icons.bolt_rounded, size: 16, color: scheme.onPrimaryContainer),
          const SizedBox(width: 8),
          Text(
            'Your XP: $xp',
            style: theme.textTheme.labelLarge?.copyWith(
              color: scheme.onPrimaryContainer,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _CheckTile extends StatelessWidget {
  const _CheckTile({required this.check, required this.requirement});

  final StyleCheck check;
  final RequirementResult? requirement;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final GameTheme game = GameTheme.of(context);

    final IconData icon;
    final Color color;
    switch (requirement?.passed) {
      case true:
        icon = Icons.check_circle_rounded;
        color = game.completed;
      case false:
        icon = Icons.cancel_rounded;
        color = theme.colorScheme.error;
      default:
        icon = Icons.radio_button_unchecked_rounded;
        color = theme.colorScheme.outline;
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 18, color: color),
        ),
        const SizedBox(width: 10),
        Expanded(child: Text(check.label, style: theme.textTheme.bodyMedium)),
      ],
    );
  }
}

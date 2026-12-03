import 'dart:async';

import 'package:flutter/material.dart';
import 'package:webview_all/webview_all.dart';

import '../../../../core/widgets/preview_coverage.dart';

class HtmlPreview extends StatefulWidget {
  const HtmlPreview({required this.html, required this.css, super.key});

  final String html;

  final String css;

  @override
  State<HtmlPreview> createState() => _HtmlPreviewState();
}

class _HtmlPreviewState extends State<HtmlPreview> {
  late final WebViewController _controller;
  Timer? _debounce;
  String _lastLoaded = '';
  bool _hidden = false;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.disabled)
      ..setBackgroundColor(Colors.white)
      ..setVerticalScrollBarEnabled(true);
    _load(immediate: true);
  }

  @override
  void didUpdateWidget(covariant HtmlPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.html != widget.html || oldWidget.css != widget.css) {
      _debounce?.cancel();
      _debounce = Timer(const Duration(milliseconds: 350), _load);
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _load({bool immediate = false}) {
    final String document = _buildDocument(widget.html, widget.css);
    if (!immediate && document == _lastLoaded) {
      return;
    }
    _lastLoaded = document;
    unawaited(_controller.loadHtmlString(document));
  }

  String _buildDocument(String html, String css) {
    const String viewport =
        '<meta name="viewport" content="width=device-width, initial-scale=1">';
    final String style = '$viewport<style>\n$css\n</style>';
    final String trimmed = html.trim();

    if (RegExp(r'<html[\s>]', caseSensitive: false).hasMatch(trimmed)) {
      if (trimmed.contains('</head>')) {
        return trimmed.replaceFirst('</head>', '$style</head>');
      }
      return '<!DOCTYPE html><html><head><meta charset="utf-8">$style</head>'
          '<body>$trimmed</body></html>';
    }

    return '<!DOCTYPE html><html><head><meta charset="utf-8">$style</head>'
        '<body>$trimmed</body></html>';
  }

  @override
  Widget build(BuildContext context) {
    // The WebView is a native layer (GTK overlay on Linux, a platform view on
    // Android/iOS) that renders and receives input above everything Flutter
    // paints. When a dialog is opened on top of the editor, or the lock gate
    // covers the app outside the route stack, that layer would cover the
    // Flutter content and swallow taps meant for its buttons, so the WebView
    // is kept out of the tree until it is visible again.
    final ModalRoute<Object?>? route = ModalRoute.of(context);
    final bool coveredByRoute = route != null && !route.isCurrent;
    if (coveredByRoute || PreviewCoverage.of(context)) {
      _hidden = true;
      return const SizedBox.expand();
    }
    if (_hidden) {
      _hidden = false;
      WidgetsBinding.instance.addPostFrameCallback((Duration _) {
        if (!mounted) {
          return;
        }
        // The native view is re-created when it comes back, so reload the
        // document instead of showing an empty page.
        _lastLoaded = '';
        _load(immediate: true);
      });
    }
    return WebViewWidget(controller: _controller);
  }
}

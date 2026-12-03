import 'dart:convert';

import 'package:flutter/foundation.dart';

const String _sampleHtml = '''
<main class="card">
  <h1>My Secret Page</h1>
  <p>Every level is cleared. Now this page is yours.</p>
  <button>Make something cool</button>
</main>''';

const String _sampleCss = '''
body {
  margin: 0;
  min-height: 100vh;
  display: flex;
  align-items: center;
  justify-content: center;
  font-family: system-ui, sans-serif;
  background: linear-gradient(135deg, #2a1a5e, #b23ae5);
}

.card {
  padding: 40px;
  border-radius: 24px;
  background: #fff8e7;
  text-align: center;
  box-shadow: 0 24px 60px rgba(0, 0, 0, 0.35);
}

h1 {
  margin: 0 0 12px;
  font-size: 40px;
  color: #5b2ed6;
}

p {
  color: #4a4760;
}

button {
  margin-top: 20px;
  padding: 12px 24px;
  border: 0;
  border-radius: 999px;
  background: #f5a300;
  color: #3b2200;
  font-size: 16px;
  font-weight: 700;
}''';

/// The HTML and CSS a student writes in the secret studio.
@immutable
class StudioDraft {
  const StudioDraft({required this.html, required this.css});

  final String html;
  final String css;

  /// Starter page shown the first time the studio opens.
  static const StudioDraft sample = StudioDraft(
    html: _sampleHtml,
    css: _sampleCss,
  );

  StudioDraft copyWith({String? html, String? css}) {
    return StudioDraft(html: html ?? this.html, css: css ?? this.css);
  }

  Map<String, dynamic> toJson() => <String, dynamic>{'html': html, 'css': css};

  /// Reads a stored draft, falling back to [sample] when it is missing or
  /// corrupt.
  static StudioDraft decode(String? raw) {
    if (raw == null || raw.isEmpty) {
      return sample;
    }
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map) {
        return sample;
      }
      final Object? html = decoded['html'];
      final Object? css = decoded['css'];
      if (html is! String || css is! String) {
        return sample;
      }
      return StudioDraft(html: html, css: css);
    } catch (_) {
      return sample;
    }
  }
}

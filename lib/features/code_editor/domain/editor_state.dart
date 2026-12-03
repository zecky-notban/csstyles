import 'package:flutter/foundation.dart';

@immutable
class EditorState {
  const EditorState({
    required this.html,
    required this.css,
    this.readOnly = false,
  });

  final String html;
  final String css;
  final bool readOnly;

  EditorState copyWith({String? html, String? css, bool? readOnly}) {
    return EditorState(
      html: html ?? this.html,
      css: css ?? this.css,
      readOnly: readOnly ?? this.readOnly,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is EditorState &&
        other.html == html &&
        other.css == css &&
        other.readOnly == readOnly;
  }

  @override
  int get hashCode => Object.hash(html, css, readOnly);

  @override
  String toString() =>
      'EditorState(html: ${html.length} chars, css: ${css.length} chars)';
}

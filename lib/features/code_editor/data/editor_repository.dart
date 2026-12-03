import '../domain/editor_state.dart';

abstract class EditorRepository {
  EditorState get editorState;

  Future<void> setValue(String value);

  Future<void> autosave();
}

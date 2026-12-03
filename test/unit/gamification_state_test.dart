import 'package:css_mystery_game/features/gamification/application/gamification_controller.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('introSeen survives a JSON round-trip', () {
    const GamificationState state = GamificationState(introSeen: true);

    final GamificationState copy = GamificationState.fromJson(state.toJson());

    expect(copy.introSeen, isTrue);
  });

  test('introSeen defaults to false', () {
    const GamificationState state = GamificationState();

    expect(state.introSeen, isFalse);
    expect(GamificationState.fromJson(<String, dynamic>{}).introSeen, isFalse);
  });

  test('clueProperties survive a JSON round-trip', () {
    const GamificationState state = GamificationState(
      clueProperties: <String>{'1:mbox1:color', '1:mbox1:background-color'},
    );

    final GamificationState copy = GamificationState.fromJson(state.toJson());

    expect(copy.clueProperties, state.clueProperties);
  });

  test('clueProperties are scoped to one level and box', () {
    const GamificationState state = GamificationState(
      clueProperties: <String>{
        '1:mbox1:color',
        '1:mbox2:color',
        '2:mbox1:color',
      },
    );

    expect(state.hasClueProperty(1, 'mbox1', 'color'), isTrue);
    expect(state.hasClueProperty(1, 'mbox1', 'background-color'), isFalse);
    expect(state.cluePropertiesFor(1, 'mbox1'), <String>{'color'});
    expect(state.cluePropertiesFor(2, 'mbox1'), <String>{'color'});
  });
}

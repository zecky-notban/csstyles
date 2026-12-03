import 'package:flutter_test/flutter_test.dart';
import 'package:css_mystery_game/features/progress/domain/level_box_usage.dart';

void main() {
  group('LevelBoxUsage give-ups', () {
    test('three given-up boxes lock the level', () {
      const LevelBoxUsage usage = LevelBoxUsage(
        levelNumber: 1,
        opened: <String>{'mbox1', 'mbox2', 'mbox3'},
        abandoned: <String>{'mbox1', 'mbox2', 'mbox3'},
      );

      expect(usage.giveUps, 3);
      expect(usage.isLocked, isTrue);
    });

    test('opening or solving boxes never counts as a give-up', () {
      const LevelBoxUsage usage = LevelBoxUsage(
        levelNumber: 1,
        opened: <String>{'mbox1', 'mbox2', 'mbox3', 'mbox4'},
        abandoned: <String>{},
      );

      expect(usage.giveUps, 0);
      expect(usage.isLocked, isFalse);
    });

    test('boxes that were cleared are dropped from the give-up count', () {
      const LevelBoxUsage usage = LevelBoxUsage(
        levelNumber: 1,
        opened: <String>{'mbox1', 'mbox2', 'mbox3', 'mbox4'},
        abandoned: <String>{'mbox1', 'mbox2', 'mbox3'},
      );

      final LevelBoxUsage cleaned = usage.withoutCompleted(<String>{
        'mbox1',
        'mbox2',
        'mbox3',
      });

      expect(cleaned.giveUps, 0);
      expect(cleaned.isLocked, isFalse);
      expect(cleaned.isAbandoned('mbox1'), isFalse);
      expect(cleaned.isOpened('mbox4'), isTrue);
    });

    test('clearing some boxes keeps real give-ups on unsolved boxes', () {
      const LevelBoxUsage usage = LevelBoxUsage(
        levelNumber: 1,
        opened: <String>{'mbox1', 'mbox2', 'mbox3'},
        abandoned: <String>{'mbox1', 'mbox2', 'mbox3'},
      );

      final LevelBoxUsage cleaned = usage.withoutCompleted(<String>{'mbox1'});

      expect(cleaned.giveUps, 2);
      expect(cleaned.isLocked, isFalse);
    });
  });
}

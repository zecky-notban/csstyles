import 'package:css_mystery_game/core/utils/responsive.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FormFactor.fromWidth', () {
    test('classifies compact widths', () {
      expect(FormFactor.fromWidth(0), FormFactor.compact);
      expect(FormFactor.fromWidth(320), FormFactor.compact);
      expect(FormFactor.fromWidth(599.99), FormFactor.compact);
    });

    test('classifies medium widths', () {
      expect(FormFactor.fromWidth(600), FormFactor.medium);
      expect(FormFactor.fromWidth(800), FormFactor.medium);
      expect(FormFactor.fromWidth(1023.99), FormFactor.medium);
    });

    test('classifies expanded widths', () {
      expect(FormFactor.fromWidth(1024), FormFactor.expanded);
      expect(FormFactor.fromWidth(1920), FormFactor.expanded);
    });

    test('exposes convenience getters', () {
      expect(FormFactor.compact.isCompact, isTrue);
      expect(FormFactor.medium.isCompact, isFalse);
      expect(FormFactor.expanded.isExpanded, isTrue);
    });
  });
}

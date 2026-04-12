import 'package:flutter_test/flutter_test.dart';
import 'package:pedidocerto/utils/input_formatters.dart';

void main() {
  group('nomeTitleCase', () {
    test('preposições em minúsculas', () {
      expect(
        nomeTitleCase('ALESSANDRA FERNANDA DE SOUZA'),
        'Alessandra Fernanda de Souza',
      );
    });

    test('trecho com hífen', () {
      expect(
        nomeTitleCase('ANA-PAULA DOS SANTOS'),
        'Ana-Paula dos Santos',
      );
    });
  });
}

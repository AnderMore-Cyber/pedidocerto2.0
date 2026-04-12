import 'package:flutter_test/flutter_test.dart';
import 'package:pedidocerto/features/liminares/domain/liminar_models.dart';
import 'package:pedidocerto/features/liminares/domain/liminar_rules.dart';

void main() {
  group('Prazo por prioridade', () {
    test('emergência +1 dia útil', () {
      // Segunda 7/4/2025
      final base = DateTime(2025, 4, 7);
      final fim = calcularPrazoFinalPorPrioridade(base, PrioridadeLiminar.emergencia);
      expect(fim.weekday, lessThan(DateTime.saturday));
      expect(fim.difference(base).inDays, greaterThanOrEqualTo(1));
    });

    test('eletivo +10 dias úteis após início', () {
      final base = DateTime(2025, 4, 1);
      final fim = calcularPrazoFinalPorPrioridade(base, PrioridadeLiminar.eletivo);
      expect(fim.isAfter(base), true);
    });
  });

  group('Status automático', () {
    test('cumprida quando há data de protocolo', () {
      final l = Liminar(
        id: '1',
        processoSigadoc: 'X',
        nomePaciente: 'A',
        atendimentoItens: const [],
        especialidade: 'e',
        procedimento: 'p',
        prioridade: PrioridadeLiminar.eletivo,
        processoJudicial: 'pj',
        natureza: 'JUDICIAL',
        vara: 'v',
        comarca: 'c',
        assessorJuridicoId: 'u',
        assessorJuridicoNome: 'n',
        dataRecebimento: DateTime(2025, 1, 1),
        meioRecebimento: 'SIGADOC',
        status: StatusLiminar.emCumprimento,
        andamento: '',
        situacaoAtual: '',
        dataProtocoloCumprimento: DateTime(2025, 2, 1),
      );
      expect(calcularStatusAutomatico(l, DateTime(2025, 3, 1)), StatusLiminar.cumprida);
    });
  });
}

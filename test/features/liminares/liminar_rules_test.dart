import 'package:flutter_test/flutter_test.dart';
import 'package:pedidocerto/features/liminares/domain/liminar_assessoramento_pastas.dart';
import 'package:pedidocerto/features/liminares/domain/liminar_fluxo_pasta.dart';
import 'package:pedidocerto/features/liminares/domain/liminar_models.dart';
import 'package:pedidocerto/features/liminares/domain/liminar_rules.dart';

void main() {
  group('Prazo por prioridade (dias corridos)', () {
    test('emergência +1 dia corrido', () {
      final base = DateTime(2025, 4, 7);
      final fim = calcularPrazoFinalPorPrioridade(base, PrioridadeLiminar.emergencia);
      expect(fim, DateTime(2025, 4, 8));
    });

    test('eletivo +10 dias corridos', () {
      final base = DateTime(2025, 4, 1);
      final fim = calcularPrazoFinalPorPrioridade(base, PrioridadeLiminar.eletivo);
      expect(fim, DateTime(2025, 4, 11));
    });
  });

  group('Prazo por classificação (clínica + DP estadual)', () {
    test('prevalece o menor prazo: eletivo + P0 → 1 dia corrido', () {
      final base = DateTime(2025, 4, 7);
      final fim = calcularPrazoFinalPorClassificacao(
        base,
        PrioridadeLiminar.eletivo,
        PrioridadeDpEstadual.p0,
      );
      expect(fim, DateTime(2025, 4, 8));
      expect(diasCorridosPrazoFinalEfetivos(PrioridadeLiminar.eletivo, PrioridadeDpEstadual.p0), 1);
    });

    test('sexta +1 dia corrido: limite no sábado seguinte', () {
      final base = DateTime(2026, 4, 17);
      final fim = calcularPrazoFinalPorClassificacao(
        base,
        PrioridadeLiminar.urgencia,
        PrioridadeDpEstadual.p0,
      );
      expect(fim, DateTime(2026, 4, 18));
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

  group('Status para exibição (pastas citadas)', () {
    Liminar mk({required List<LiminarTrilhaPasta> fluxoPastas}) {
      return Liminar(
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
        status: StatusLiminar.aCumprir,
        andamento: '',
        situacaoAtual: '',
        prazoFinal: DateTime(2025, 1, 5),
        fluxoPastas: fluxoPastas,
      );
    }

    test('uma pasta em cumprimento: prazo vencido não vira Atrasada no chip', () {
      final l = mk(
        fluxoPastas: [
          LiminarTrilhaPasta(
            pasta: PastaAssessoramentoRef.fromEnum(PastaAssessoramento.pasta1),
            situacaoCumprimento: SituacaoGeralLiminar.emCumprimento,
          ),
        ],
      );
      expect(
        statusParaExibicao(l, DateTime(2025, 2, 1)),
        StatusLiminar.emCumprimento,
      );
    });

    test('várias pastas citadas e só uma em cumprimento: Em cumprimento parcial', () {
      final l = mk(
        fluxoPastas: [
          LiminarTrilhaPasta(
            pasta: PastaAssessoramentoRef.fromEnum(PastaAssessoramento.pasta1),
            situacaoCumprimento: SituacaoGeralLiminar.emCumprimento,
          ),
          LiminarTrilhaPasta(
            pasta: PastaAssessoramentoRef.fromEnum(PastaAssessoramento.pasta2),
            situacaoCumprimento: SituacaoGeralLiminar.naoCumprido,
          ),
        ],
      );
      expect(
        statusParaExibicao(l, DateTime(2025, 2, 1)),
        StatusLiminar.emCumprimentoParcial,
      );
    });
  });
}

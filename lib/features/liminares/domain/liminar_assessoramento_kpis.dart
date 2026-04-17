import 'liminar_assessoramento_pastas.dart';
import 'liminar_models.dart';

/// KPIs táticos por pasta de assessoramento.
class PastaAssessoramentoKpi {
  const PastaAssessoramentoKpi({
    required this.pasta,
    required this.liminaresDistintas,
    required this.aCumprir,
    required this.emCumprimento,
    required this.cumpridas,
    required this.atrasadas,
    required this.aguardandoManifestacao,
    required this.novasUltimos30Dias,
    required this.alertasNaoLidosDestaPasta,
  });

  final PastaAssessoramento pasta;
  final int liminaresDistintas;
  final int aCumprir;
  final int emCumprimento;
  final int cumpridas;
  final int atrasadas;
  final int aguardandoManifestacao;
  final int novasUltimos30Dias;
  final int alertasNaoLidosDestaPasta;

  int get emAberto =>
      aCumprir + emCumprimento + atrasadas + aguardandoManifestacao;
}

/// Calcula KPIs para todas as pastas com base nas liminares e alertas carregados no repositório.
List<PastaAssessoramentoKpi> computeKpisPastasAssessoramento({
  required List<Liminar> liminares,
  required List<AlertaLiminar> alertas,
}) {
  final agora = DateTime.now();
  final limite30 = agora.subtract(const Duration(days: 30));

  int naoLidosPasta(PastaAssessoramento p) {
    final badge = p.tipoBadge;
    return alertas.where((a) => !a.lido && a.tipoBadge == badge).length;
  }

  PastaAssessoramentoKpi uma(PastaAssessoramento pasta) {
    final conj = liminares.where((l) => pastasAssessoramentoParaLiminar(l).contains(pasta)).toList();

    var aCumprir = 0;
    var emCumprimento = 0;
    var cumpridas = 0;
    var atrasadas = 0;
    var aguardando = 0;
    var novas30 = 0;

    for (final l in conj) {
      final ref = l.registradoEm ?? l.dataRecebimento;
      if (!ref.isBefore(limite30)) novas30++;

      switch (l.status) {
        case StatusLiminar.aCumprir:
          aCumprir++;
          break;
        case StatusLiminar.emCumprimento:
          emCumprimento++;
          break;
        case StatusLiminar.cumprida:
          cumpridas++;
          break;
        case StatusLiminar.atrasada:
          atrasadas++;
          break;
        case StatusLiminar.aguardandoManifestacao:
          aguardando++;
          break;
      }
    }

    return PastaAssessoramentoKpi(
      pasta: pasta,
      liminaresDistintas: conj.length,
      aCumprir: aCumprir,
      emCumprimento: emCumprimento,
      cumpridas: cumpridas,
      atrasadas: atrasadas,
      aguardandoManifestacao: aguardando,
      novasUltimos30Dias: novas30,
      alertasNaoLidosDestaPasta: naoLidosPasta(pasta),
    );
  }

  return [for (final p in PastaAssessoramento.values) uma(p)];
}

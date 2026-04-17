import 'liminar_assessoramento_pastas.dart';

/// Tramitação esperada **por pasta de assessoramento** citada na liminar (1–5).
/// Complementa o fluxo institucional único em [Liminar] (envio assessor / setor global).
class LiminarTrilhaPasta {
  LiminarTrilhaPasta({
    required this.pasta,
    this.alertaGeradoEm,
    this.assessorVisualizouEm,
    this.encaminhouAoSetorEm,
    this.setorRecebeuEm,
    this.setorManifestouEm,
    this.textoManifestacao,
    this.retornouAoAssessorEm,
  });

  final PastaAssessoramento pasta;

  /// Alerta «Pasta N» gerado no cadastro / distribuição automática.
  DateTime? alertaGeradoEm;

  /// Primeira leitura no sistema pelo assessor da competência (abertura do processo nesta pasta).
  DateTime? assessorVisualizouEm;

  /// Encaminhamento ao setor de referência desta pasta.
  DateTime? encaminhouAoSetorEm;

  /// Setor competente abriu / registrou recebimento.
  DateTime? setorRecebeuEm;

  /// Manifestação técnica do setor.
  DateTime? setorManifestouEm;
  String? textoManifestacao;

  /// Devolução ao assessor da pasta para acompanhamento antes do cumprimento final.
  DateTime? retornouAoAssessorEm;

  /// 0–1 progresso linear das etapas registradas.
  double get progresso {
    var n = 0;
    if (alertaGeradoEm != null) n++;
    if (assessorVisualizouEm != null) n++;
    if (encaminhouAoSetorEm != null) n++;
    if (setorRecebeuEm != null) n++;
    if (setorManifestouEm != null) n++;
    if (retornouAoAssessorEm != null) n++;
    return n / 6;
  }

  String get rotuloEtapaAtual {
    if (retornouAoAssessorEm != null) return 'Devolvido ao assessor';
    if (setorManifestouEm != null) return 'Setor manifestou';
    if (setorRecebeuEm != null) return 'Setor recebeu';
    if (encaminhouAoSetorEm != null) return 'Encaminhado ao setor';
    if (assessorVisualizouEm != null) return 'Assessor leu';
    if (alertaGeradoEm != null) return 'Alerta gerado';
    return '—';
  }
}

/// Uma trilha por pasta efetivamente citada no cadastro.
List<LiminarTrilhaPasta> trilhasIniciaisParaPastas(
  Set<PastaAssessoramento> pastas,
  DateTime referencia,
) {
  final ordenadas = List<PastaAssessoramento>.from(PastaAssessoramento.values)
    ..removeWhere((p) => !pastas.contains(p));
  return [
    for (final p in ordenadas)
      LiminarTrilhaPasta(
        pasta: p,
        alertaGeradoEm: referencia,
      ),
  ];
}

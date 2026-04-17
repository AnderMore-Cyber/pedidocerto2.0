import 'liminar_assessoramento_pastas.dart';
import 'liminar_models.dart';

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
    this.situacaoCumprimento = SituacaoGeralLiminar.naoCumprido,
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

  /// Cumprimento informado pelo setor desta pasta (não é editado no cadastro da liminar).
  /// Passa a **Em cumprimento** automaticamente quando [setorRecebeuEm] é registrado (abertura).
  SituacaoGeralLiminar situacaoCumprimento;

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
        situacaoCumprimento: SituacaoGeralLiminar.naoCumprido,
      ),
  ];
}

/// Situação geral persistida na liminar, derivada das pastas citadas.
SituacaoGeralLiminar situacaoGeralAgregadaDasPastas(List<LiminarTrilhaPasta> trilhas) {
  if (trilhas.isEmpty) return SituacaoGeralLiminar.naoCumprido;
  var todosCumpridos = true;
  var algumEmCumprimento = false;
  for (final t in trilhas) {
    final s = t.situacaoCumprimento;
    if (s != SituacaoGeralLiminar.cumprido) todosCumpridos = false;
    if (s == SituacaoGeralLiminar.emCumprimento) algumEmCumprimento = true;
  }
  if (todosCumpridos) return SituacaoGeralLiminar.cumprido;
  if (algumEmCumprimento) return SituacaoGeralLiminar.emCumprimento;
  return SituacaoGeralLiminar.naoCumprido;
}

/// Ao registrar abertura pelo setor ([setorRecebeuEm]), força **Em cumprimento** se ainda estava «Não cumprido».
void aplicarEmCumprimentoAoAbrirPasta(LiminarTrilhaPasta t) {
  if (t.setorRecebeuEm == null) return;
  if (t.situacaoCumprimento == SituacaoGeralLiminar.naoCumprido) {
    t.situacaoCumprimento = SituacaoGeralLiminar.emCumprimento;
  }
}

/// Registra [LiminarTrilhaPasta.setorRecebeuEm] quando o operador escolheu o setor da pasta
/// ([setorOperadorCompetenteId] == setor com [LiminarSetor.assessoramentoPasta]) ou quando
/// [usuarioId] está em [LiminarSetor.responsaveisSetorUsuarioIds] (responsáveis do setor na pasta).
///
/// Retorna entradas para histórico: número da pasta e sigla do setor usada no registro.
List<({int pastaNumero, String siglaSetor})>
    registrarRecebimentoPastasPorResponsavelDoSetor({
  required List<LiminarTrilhaPasta> fluxoPastas,
  required List<LiminarSetor> setores,
  required String? usuarioId,
  required String? setorOperadorCompetenteId,
  required DateTime agora,
}) {
  final out = <({int pastaNumero, String siglaSetor})>[];
  final uid = usuarioId?.trim();
  final sop = setorOperadorCompetenteId?.trim();

  void marca(LiminarTrilhaPasta t, LiminarSetor s, int pastaNumero) {
    if (t.setorRecebeuEm != null) return;
    t.setorRecebeuEm = agora;
    aplicarEmCumprimentoAoAbrirPasta(t);
    out.add((pastaNumero: pastaNumero, siglaSetor: s.sigla.trim()));
  }

  if (sop != null && sop.isNotEmpty) {
    for (final s in setores) {
      if (s.id != sop || !s.ativo) continue;
      final n = s.assessoramentoPasta;
      if (n == null) continue;
      for (final t in fluxoPastas) {
        if (t.pasta.numero != n) continue;
        marca(t, s, n);
      }
    }
  }

  if (uid != null && uid.isNotEmpty) {
    for (final t in fluxoPastas) {
      if (t.setorRecebeuEm != null) continue;
      for (final s in setores) {
        if (!s.ativo) continue;
        if (s.assessoramentoPasta != t.pasta.numero) continue;
        final ids = s.responsaveisSetorUsuarioIds;
        if (!ids.any((x) => x.trim() == uid)) continue;
        marca(t, s, t.pasta.numero);
        break;
      }
    }
  }

  return out;
}

/// Assessor **da pasta**: registra [LiminarTrilhaPasta.assessorVisualizouEm] só nas pastas
/// em que [usuarioId] consta em [LiminarSetor.assessoresPastaUsuarioIds] do setor vinculado àquela pasta.
List<int> registrarLeituraAssessorDaPastaPorUsuario({
  required List<LiminarTrilhaPasta> fluxoPastas,
  required List<LiminarSetor> setores,
  required String? usuarioId,
  required DateTime agora,
}) {
  final out = <int>[];
  final uid = usuarioId?.trim();
  if (uid == null || uid.isEmpty) return out;

  for (final t in fluxoPastas) {
    if (t.assessorVisualizouEm != null) continue;
    for (final s in setores) {
      if (!s.ativo) continue;
      if (s.assessoramentoPasta != t.pasta.numero) continue;
      final aids = s.assessoresPastaUsuarioIds;
      if (!aids.any((x) => x.trim() == uid)) continue;
      t.assessorVisualizouEm = agora;
      out.add(t.pasta.numero);
      break;
    }
  }
  return out;
}

/// Texto para exibir na ficha (por pasta / setor de referência).
String textoResumoCumprimentoPastas(List<LiminarTrilhaPasta> trilhas) {
  if (trilhas.isEmpty) return '—';
  return trilhas
      .map((t) =>
          '${t.pasta.tipoBadge} (${t.pasta.marcaDaguaAssessoramento}): ${t.situacaoCumprimento.labelPt}')
      .join('\n');
}

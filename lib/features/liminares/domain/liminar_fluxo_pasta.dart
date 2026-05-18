import 'liminar_assessoramento_pastas.dart';
import 'liminar_models.dart';
import 'liminar_subpastas.dart';

/// Mensagem entre assessor da pasta e setor (persistida em `fluxo_pastas_json.comunicacao_log`).
class ComunicacaoTrilhaEntrada {
  const ComunicacaoTrilhaEntrada({
    required this.quando,
    required this.papel,
    required this.texto,
    required this.usuarioNome,
    this.documentoElaborado,
    this.situacao,
    this.numerosDocumento = const [],
    this.solicitadoProvidenciasSetor = false,
    this.liminarConcluida,
    this.observacaoSetor,
    this.acompanhamentoPaciente,
  });

  final DateTime quando;
  /// `assessor` ou `setor`
  final String papel;
  /// Detalhe livre ou resumo (sempre preenchido na persistência para leituras antigas).
  final String texto;
  final String usuarioNome;

  /// Referência do documento elaborado (assessor → setor).
  final String? documentoElaborado;

  /// Situação narrada pelo assessor.
  final String? situacao;

  /// Um ou mais números de documento (ofício, memorando, SEI etc.).
  final List<String> numerosDocumento;

  /// Assessor marcou solicitação formal de providências ao setor responsável.
  final bool solicitadoProvidenciasSetor;

  /// Setor informa se a liminar está concluída nesta pasta (`null` = não informado neste registro).
  final bool? liminarConcluida;

  /// Observação adicional do setor (além do parecer em [texto]).
  final String? observacaoSetor;

  /// `alta`, `obito` ou vazio — desfecho clínico para o parecer do setor.
  final String? acompanhamentoPaciente;
}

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
    this.haEstoque,
    this.fornecerRegistradoEm,
    this.certidaoGeradaOperacionalEm,
    this.manifestacaoAutosSpaEm,
    this.haVagaRedeSus,
    this.cotacaoPrivadaEm,
    this.empenhoRegistradoEm,
    this.depositoRegistradoEm,
    this.desfechoPacienteCodigo,
    this.desfechoPacienteEm,
    this.informouAssessorDaPastaEm,
    this.manifestacaoCumprimentoParcialSetor,
    this.manifestacaoCumprimentoParcialEm,
    this.tramitePendencia,
    this.tramiteSolicitacaoAoAssessorEm,
    this.tramiteUltimoEnvioAoSetorEm,
    this.tramiteUltimoRetornoAoAssessorEm,
    this.tramiteProcessoRef,
    /// Protocolo SES-PRO administrativo aberto pela competência desta pasta (persistente; exibido no PDF).
    this.processoSesProPasta,
    this.tramiteSituacaoProcesso,
    this.tramiteObservacaoAssessor,
    this.tramiteObservacaoSetor,
    this.tramiteUltimoEnvioVisivelTodosSetor,
    List<String>? tramiteUltimoEnvioDestinatariosResponsavelIds,
    this.cumprimentoRegistradoEm,
    this.cumprimentoProtocoloResumo,
    List<ComunicacaoTrilhaEntrada>? comunicacaoLog,
    this.assessorDirecionadoUsuarioId,
    this.definirAssessorPastaDepois = false,
    this.subpastaFolhaId,
  })  : tramiteUltimoEnvioDestinatariosResponsavelIds =
            List<String>.from(
                tramiteUltimoEnvioDestinatariosResponsavelIds ?? const []),
        comunicacaoLog =
            List<ComunicacaoTrilhaEntrada>.from(comunicacaoLog ?? const []);

  /// Setor competente pode assumir o trâmite sem aguardar o envio do assessor (com confirmação e histórico).
  /// Falso quando já é a vez do setor após envio formal do assessor (`tramitePendencia == 'setor'`).
  bool get setorPodeIniciarTramiteSemEnvioAssessor {
    if (situacaoCumprimento == SituacaoGeralLiminar.cumprido) return false;
    if (tramitePendencia == 'setor') return false;
    final envio = tramiteUltimoEnvioAoSetorEm;
    final retorno = tramiteUltimoRetornoAoAssessorEm;
    if (envio == null) return true;
    return retorno != null && retorno.isAfter(envio);
  }

  final PastaAssessoramentoRef pasta;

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

  // --- Fluxo operacional SAF (Pasta 1) ---
  /// Resposta «há estoque?» após o setor abrir a pasta.
  bool? haEstoque;
  DateTime? fornecerRegistradoEm;
  DateTime? certidaoGeradaOperacionalEm;
  DateTime? manifestacaoAutosSpaEm;

  // --- Fluxo vaga SUS / rede privada (Pastas 2–4: ATCRUE, Home Care, CRIDAC; setores como CERMAC seguem o mesmo roteiro) ---
  bool? haVagaRedeSus;
  DateTime? cotacaoPrivadaEm;
  DateTime? empenhoRegistradoEm;
  DateTime? depositoRegistradoEm;
  /// `alta` ou `obito`.
  String? desfechoPacienteCodigo;
  DateTime? desfechoPacienteEm;
  DateTime? informouAssessorDaPastaEm;
  String? manifestacaoCumprimentoParcialSetor;
  DateTime? manifestacaoCumprimentoParcialEm;

  // --- Trâmite assessor ↔ setor (fluxo simplificado na aba «Fluxo e trâmites») ---
  /// Próximo ator: `assessor` | `setor` | null (sem pendência nesta pasta).
  String? tramitePendencia;
  DateTime? tramiteSolicitacaoAoAssessorEm;
  DateTime? tramiteUltimoEnvioAoSetorEm;
  DateTime? tramiteUltimoRetornoAoAssessorEm;
  /// Referência / número de processo informado pelo assessor da pasta.
  String? tramiteProcessoRef;
  String? processoSesProPasta;
  String? tramiteSituacaoProcesso;
  String? tramiteObservacaoAssessor;
  String? tramiteObservacaoSetor;

  /// Último envio ao setor: visível para todos os responsáveis cadastrados (sem citação direcionada).
  bool? tramiteUltimoEnvioVisivelTodosSetor;

  /// Quando [tramiteUltimoEnvioVisivelTodosSetor] é false, UUIDs dos responsáveis citados explicitamente.
  final List<String> tramiteUltimoEnvioDestinatariosResponsavelIds;

  /// Cumprimento protocolado **nesta pasta** (quando há várias pastas na liminar).
  DateTime? cumprimentoRegistradoEm;
  String? cumprimentoProtocoloResumo;

  /// Assessor da pasta escolhido no cadastro/edição (UUID em `usuarios`).
  String? assessorDirecionadoUsuarioId;

  /// Cadastro registrou «definir assessor depois» para esta pasta (sem UUID nesta etapa).
  bool definirAssessorPastaDepois;

  /// Identificador da folha (2.º nível) em [LiminarSetor.subpastasAssessoramento] ou [LiminarSetor.subpastasSetor].
  String? subpastaFolhaId;

  /// Observações trocadas entre assessor da pasta e setor (não substitui marcos operacionais).
  final List<ComunicacaoTrilhaEntrada> comunicacaoLog;

  /// 0–1: trilha administrativa (6 marcos) + marcos operacionais (SAF ou vaga SUS), quando aplicável.
  double get progresso {
    var n = 0;
    if (alertaGeradoEm != null) n++;
    if (assessorVisualizouEm != null) n++;
    if (encaminhouAoSetorEm != null) n++;
    if (setorRecebeuEm != null) n++;
    if (setorManifestouEm != null) n++;
    if (retornouAoAssessorEm != null) n++;
    final adm = n / 6.0;
    final op = _contagemOperacionalTrilha();
    if (op.$2 == 0) return adm;
    final opFrac = op.$1 / op.$2;
    return ((adm * 6) + opFrac * op.$2) / (6 + op.$2);
  }

  String get rotuloEtapaAtual {
    String base;
    if (retornouAoAssessorEm != null) {
      base = 'Devolvido ao assessor';
    } else if (setorManifestouEm != null) {
      base = 'Setor manifestou';
    } else if (setorRecebeuEm != null) {
      base = 'Setor recebeu';
    } else if (encaminhouAoSetorEm != null) {
      base = 'Encaminhado ao setor';
    } else if (assessorVisualizouEm != null) {
      base = 'Assessor leu';
    } else if (alertaGeradoEm != null) {
      base = 'Alerta gerado';
    } else {
      base = '—';
    }
    final op = rotuloFluxoOperacionalResumo(this);
    if (op.isEmpty || retornouAoAssessorEm != null) return base;
    return '$base · $op';
  }

  (int feitos, int total) _contagemOperacionalTrilha() {
    if (setorRecebeuEm == null) return (0, 0);
    if (pastaComFluxoOperacionalSaf(pasta)) {
      var done = 0;
      var tot = 0;
      tot++;
      if (haEstoque != null) done++;
      if (haEstoque == true) {
        tot++;
        if (fornecerRegistradoEm != null) done++;
        tot++;
        if (certidaoGeradaOperacionalEm != null) done++;
        tot++;
        if (manifestacaoAutosSpaEm != null) done++;
      } else if (haEstoque == false) {
        tot++;
        if (manifestacaoAutosSpaEm != null) done++;
      }
      return (done, tot);
    }
    if (pastaComFluxoOperacionalVagaSus(pasta)) {
      var done = 0;
      var tot = 0;
      tot++;
      if (haVagaRedeSus != null) done++;
      if (haVagaRedeSus == false) {
        tot++;
        if (cotacaoPrivadaEm != null) done++;
        tot++;
        if (empenhoRegistradoEm != null) done++;
        tot++;
        if (depositoRegistradoEm != null) done++;
      }
      tot++;
      if (certidaoGeradaOperacionalEm != null) done++;
      tot++;
      if (manifestacaoAutosSpaEm != null) done++;
      tot++;
      if (desfechoPacienteCodigo != null) done++;
      tot++;
      if (informouAssessorDaPastaEm != null) done++;
      tot++;
      if (manifestacaoCumprimentoParcialEm != null) done++;
      return (done, tot);
    }
    return (0, 0);
  }
}

/// Ações discretas do fluxo operacional por pasta (SAF · vaga SUS / rede privada).
enum AcaoOperacionalTrilhaPasta {
  safHaEstoqueSim,
  safHaEstoqueNao,
  safMarcarFornecer,
  safMarcarCertidaoGerada,
  safMarcarManifestacaoSpa,
  vagaHaRedeSusSim,
  vagaHaRedeSusNao,
  vagaMarcarCotacaoPrivada,
  vagaMarcarEmpenho,
  vagaMarcarDeposito,
  vagaMarcarCertidaoGerada,
  vagaMarcarManifestacaoSpa,
  vagaRegistrarDesfechoAlta,
  vagaRegistrarDesfechoObito,
  vagaInformarAssessorDesfecho,
  vagaManifestarCumprimentoParcialSetor,
}

bool pastaComFluxoOperacionalSaf(PastaAssessoramentoRef p) =>
    p.enumValueOrNull == PastaAssessoramento.pasta1;

bool pastaComFluxoOperacionalVagaSus(PastaAssessoramentoRef p) {
  final e = p.enumValueOrNull;
  if (e == null) return false;
  return e == PastaAssessoramento.pasta2 ||
      e == PastaAssessoramento.pasta3 ||
      e == PastaAssessoramento.pasta4;
}

bool usuarioPodeRegistrarOperacaoNaTrilha({
  required LiminarTrilhaPasta trilha,
  required List<LiminarSetor> setores,
  required String? usuarioId,
  required String? meuSetorCompetenteId,
  bool isAdministradorSistema = false,
}) {
  if (isAdministradorSistema) return true;
  if (usuarioEhAssessorDaPastaNaTrilha(
        trilha: trilha,
        setores: setores,
        usuarioId: usuarioId,
      ) ||
      usuarioEhResponsavelSetorNaTrilha(
        trilha: trilha,
        setores: setores,
        usuarioId: usuarioId,
        meuSetorCompetenteId: meuSetorCompetenteId,
      )) {
    return true;
  }
  return false;
}

/// Usuário logado é assessor da pasta (módulo jurídico) nesta trilha.
bool usuarioEhAssessorDaPastaNaTrilha({
  required LiminarTrilhaPasta trilha,
  required List<LiminarSetor> setores,
  required String? usuarioId,
}) {
  final uid = usuarioId?.trim();
  if (uid == null || uid.isEmpty) return false;
  final n = trilha.pasta.numero;
  final fid = trilha.subpastaFolhaId?.trim();
  if (fid != null && fid.isNotEmpty) {
    for (final s in setores) {
      if (!s.ativo || s.assessoramentoPasta != n) continue;
      final folha = s.folhaAssessoramentoPorId(fid);
      if (folha != null) {
        return usuarioNoEscopoAssessorSubpasta(
          folha: folha,
          assessoresPastaSetor: s.assessoresPastaUsuarioIds,
          usuarioId: uid,
        );
      }
    }
  }
  for (final s in setores) {
    if (!s.ativo || s.assessoramentoPasta != n) continue;
    if (s.assessoresPastaUsuarioIds.any((x) => x.trim() == uid)) return true;
  }
  return false;
}

/// Usuário logado é responsável do setor (ou setor sem lista explícita) nesta trilha.
bool usuarioEhResponsavelSetorNaTrilha({
  required LiminarTrilhaPasta trilha,
  required List<LiminarSetor> setores,
  required String? usuarioId,
  required String? meuSetorCompetenteId,
}) {
  final uid = usuarioId?.trim();
  final sid = meuSetorCompetenteId?.trim();
  final n = trilha.pasta.numero;
  final fid = trilha.subpastaFolhaId?.trim();
  if (fid != null && fid.isNotEmpty) {
    for (final s in setores) {
      if (!s.ativo || s.assessoramentoPasta != n) continue;
      if (sid != null && sid.isNotEmpty && s.id.trim() == sid) {
        final folha = s.folhaSetorPorId(fid);
        if (folha != null) {
          return usuarioNoEscopoResponsavelSubpasta(
            folha: folha,
            responsaveisSetor: s.responsaveisSetorUsuarioIds,
            usuarioId: uid ?? '',
          );
        }
      }
    }
    return false;
  }
  for (final s in setores) {
    if (!s.ativo || s.assessoramentoPasta != n) continue;
    if (sid != null && sid.isNotEmpty && s.id.trim() == sid) {
      final resp = s.responsaveisSetorUsuarioIds;
      if (resp.isEmpty) return true;
      if (uid != null && uid.isNotEmpty && resp.any((x) => x.trim() == uid)) {
        return true;
      }
    }
  }
  return false;
}

String labelAcaoOperacional(AcaoOperacionalTrilhaPasta a) {
  return switch (a) {
    AcaoOperacionalTrilhaPasta.safHaEstoqueSim => 'Há estoque: Sim',
    AcaoOperacionalTrilhaPasta.safHaEstoqueNao => 'Há estoque: Não',
    AcaoOperacionalTrilhaPasta.safMarcarFornecer => 'Marcar «Fornecer»',
    AcaoOperacionalTrilhaPasta.safMarcarCertidaoGerada => 'Certidão gerada',
    AcaoOperacionalTrilhaPasta.safMarcarManifestacaoSpa => 'Manifestar nos autos (SPA)',
    AcaoOperacionalTrilhaPasta.vagaHaRedeSusSim => 'Há vaga na rede SUS: Sim',
    AcaoOperacionalTrilhaPasta.vagaHaRedeSusNao => 'Há vaga na rede SUS: Não',
    AcaoOperacionalTrilhaPasta.vagaMarcarCotacaoPrivada => 'Cotação privada registrada',
    AcaoOperacionalTrilhaPasta.vagaMarcarEmpenho => 'Empenho registrado',
    AcaoOperacionalTrilhaPasta.vagaMarcarDeposito => 'Depósito registrado',
    AcaoOperacionalTrilhaPasta.vagaMarcarCertidaoGerada => 'Certidão gerada',
    AcaoOperacionalTrilhaPasta.vagaMarcarManifestacaoSpa => 'Manifestar nos autos (SPA)',
    AcaoOperacionalTrilhaPasta.vagaRegistrarDesfechoAlta => 'Paciente teve alta',
    AcaoOperacionalTrilhaPasta.vagaRegistrarDesfechoObito => 'Paciente óbito',
    AcaoOperacionalTrilhaPasta.vagaInformarAssessorDesfecho => 'Informar assessor da pasta (desfecho)',
    AcaoOperacionalTrilhaPasta.vagaManifestarCumprimentoParcialSetor =>
      'Manifestar cumprimento / não cumprimento (parte do setor)',
  };
}

bool podeAplicarAcaoOperacional(LiminarTrilhaPasta t, AcaoOperacionalTrilhaPasta a) {
  if (t.setorRecebeuEm == null) return false;
  if (pastaComFluxoOperacionalSaf(t.pasta)) {
    return switch (a) {
      AcaoOperacionalTrilhaPasta.safHaEstoqueSim ||
      AcaoOperacionalTrilhaPasta.safHaEstoqueNao =>
        t.haEstoque == null,
      AcaoOperacionalTrilhaPasta.safMarcarFornecer =>
        t.haEstoque == true && t.fornecerRegistradoEm == null,
      AcaoOperacionalTrilhaPasta.safMarcarCertidaoGerada =>
        t.haEstoque == true &&
            t.fornecerRegistradoEm != null &&
            t.certidaoGeradaOperacionalEm == null,
      AcaoOperacionalTrilhaPasta.safMarcarManifestacaoSpa =>
        t.manifestacaoAutosSpaEm == null &&
            ((t.haEstoque == true &&
                    t.certidaoGeradaOperacionalEm != null) ||
                t.haEstoque == false),
      _ => false,
    };
  }
  if (pastaComFluxoOperacionalVagaSus(t.pasta)) {
    return switch (a) {
      AcaoOperacionalTrilhaPasta.vagaHaRedeSusSim ||
      AcaoOperacionalTrilhaPasta.vagaHaRedeSusNao =>
        t.haVagaRedeSus == null,
      AcaoOperacionalTrilhaPasta.vagaMarcarCotacaoPrivada =>
        t.haVagaRedeSus == false && t.cotacaoPrivadaEm == null,
      AcaoOperacionalTrilhaPasta.vagaMarcarEmpenho =>
        t.haVagaRedeSus == false &&
            t.cotacaoPrivadaEm != null &&
            t.empenhoRegistradoEm == null,
      AcaoOperacionalTrilhaPasta.vagaMarcarDeposito =>
        t.haVagaRedeSus == false &&
            t.empenhoRegistradoEm != null &&
            t.depositoRegistradoEm == null,
      AcaoOperacionalTrilhaPasta.vagaMarcarCertidaoGerada =>
        (t.haVagaRedeSus == true ||
                (t.haVagaRedeSus == false && t.depositoRegistradoEm != null)) &&
            t.certidaoGeradaOperacionalEm == null,
      AcaoOperacionalTrilhaPasta.vagaMarcarManifestacaoSpa =>
        t.certidaoGeradaOperacionalEm != null && t.manifestacaoAutosSpaEm == null,
      AcaoOperacionalTrilhaPasta.vagaRegistrarDesfechoAlta =>
        t.manifestacaoAutosSpaEm != null && t.desfechoPacienteCodigo == null,
      AcaoOperacionalTrilhaPasta.vagaRegistrarDesfechoObito =>
        t.manifestacaoAutosSpaEm != null && t.desfechoPacienteCodigo == null,
      AcaoOperacionalTrilhaPasta.vagaInformarAssessorDesfecho =>
        t.desfechoPacienteCodigo != null && t.informouAssessorDaPastaEm == null,
      AcaoOperacionalTrilhaPasta.vagaManifestarCumprimentoParcialSetor =>
        t.informouAssessorDaPastaEm != null && t.manifestacaoCumprimentoParcialEm == null,
      _ => false,
    };
  }
  return false;
}

void aplicarAcaoOperacionalTrilhaPasta(
  LiminarTrilhaPasta t,
  AcaoOperacionalTrilhaPasta acao,
  DateTime agoraUtc, {
  String? textoManifestacaoCumprimentoParcial,
}) {
  if (!podeAplicarAcaoOperacional(t, acao)) {
    throw StateError('Ação não permitida nesta etapa: ${labelAcaoOperacional(acao)}');
  }
  switch (acao) {
    case AcaoOperacionalTrilhaPasta.safHaEstoqueSim:
      t.haEstoque = true;
      break;
    case AcaoOperacionalTrilhaPasta.safHaEstoqueNao:
      t.haEstoque = false;
      break;
    case AcaoOperacionalTrilhaPasta.safMarcarFornecer:
      t.fornecerRegistradoEm = agoraUtc;
      break;
    case AcaoOperacionalTrilhaPasta.safMarcarCertidaoGerada:
      t.certidaoGeradaOperacionalEm = agoraUtc;
      break;
    case AcaoOperacionalTrilhaPasta.safMarcarManifestacaoSpa:
      if (t.haEstoque == true && t.certidaoGeradaOperacionalEm == null) {
        throw StateError('Registre a certidão antes da manifestação nos autos.');
      }
      t.manifestacaoAutosSpaEm = agoraUtc;
      break;
    case AcaoOperacionalTrilhaPasta.vagaHaRedeSusSim:
      t.haVagaRedeSus = true;
      break;
    case AcaoOperacionalTrilhaPasta.vagaHaRedeSusNao:
      t.haVagaRedeSus = false;
      break;
    case AcaoOperacionalTrilhaPasta.vagaMarcarCotacaoPrivada:
      t.cotacaoPrivadaEm = agoraUtc;
      break;
    case AcaoOperacionalTrilhaPasta.vagaMarcarEmpenho:
      t.empenhoRegistradoEm = agoraUtc;
      break;
    case AcaoOperacionalTrilhaPasta.vagaMarcarDeposito:
      t.depositoRegistradoEm = agoraUtc;
      break;
    case AcaoOperacionalTrilhaPasta.vagaMarcarCertidaoGerada:
      t.certidaoGeradaOperacionalEm = agoraUtc;
      break;
    case AcaoOperacionalTrilhaPasta.vagaMarcarManifestacaoSpa:
      t.manifestacaoAutosSpaEm = agoraUtc;
      break;
    case AcaoOperacionalTrilhaPasta.vagaRegistrarDesfechoAlta:
      t.desfechoPacienteCodigo = 'alta';
      t.desfechoPacienteEm = agoraUtc;
      break;
    case AcaoOperacionalTrilhaPasta.vagaRegistrarDesfechoObito:
      t.desfechoPacienteCodigo = 'obito';
      t.desfechoPacienteEm = agoraUtc;
      break;
    case AcaoOperacionalTrilhaPasta.vagaInformarAssessorDesfecho:
      t.informouAssessorDaPastaEm = agoraUtc;
      break;
    case AcaoOperacionalTrilhaPasta.vagaManifestarCumprimentoParcialSetor:
      final tx = textoManifestacaoCumprimentoParcial?.trim() ?? '';
      if (tx.isEmpty) {
        throw StateError(
          'Informe o texto da manifestação (cumprimento ou não cumprimento da parte do setor).',
        );
      }
      t.manifestacaoCumprimentoParcialSetor = tx;
      t.manifestacaoCumprimentoParcialEm = agoraUtc;
      break;
  }
}

String rotuloFluxoOperacionalResumo(LiminarTrilhaPasta t) {
  if (t.setorRecebeuEm == null) return '';
  if (pastaComFluxoOperacionalSaf(t.pasta)) {
    if (t.haEstoque == null) return 'SAF: aguardando «há estoque?»';
    if (t.haEstoque == false) {
      return t.manifestacaoAutosSpaEm != null
          ? 'SAF: sem estoque — SPA registrada'
          : 'SAF: sem estoque — manifestar SPA se aplicável';
    }
    if (t.fornecerRegistradoEm == null) return 'SAF: marcar «Fornecer»';
    if (t.certidaoGeradaOperacionalEm == null) return 'SAF: certidão pendente';
    if (t.manifestacaoAutosSpaEm == null) return 'SAF: manifestar SPA';
    return 'SAF: monitoramento até cumprimento/arquivamento';
  }
  if (pastaComFluxoOperacionalVagaSus(t.pasta)) {
    final sigla = t.pasta.marcaDaguaAssessoramento;
    if (t.haVagaRedeSus == null) {
      return '$sigla: aguardando «há vaga na rede SUS?»';
    }
    if (t.haVagaRedeSus == true) {
      if (t.certidaoGeradaOperacionalEm == null) return '$sigla: vaga SUS — certidão';
      if (t.manifestacaoAutosSpaEm == null) return '$sigla: vaga SUS — manifestar SPA';
      if (t.desfechoPacienteCodigo == null) return '$sigla: acompanhar alta/óbito';
      if (t.informouAssessorDaPastaEm == null) return '$sigla: informar assessor (desfecho)';
      if (t.manifestacaoCumprimentoParcialEm == null) {
        return '$sigla: manifestar cumprimento parcial do setor';
      }
      return '$sigla: operação concluída nesta pasta';
    }
    if (t.cotacaoPrivadaEm == null) return '$sigla: privado — cotação';
    if (t.empenhoRegistradoEm == null) return '$sigla: privado — empenho';
    if (t.depositoRegistradoEm == null) return '$sigla: privado — depósito';
    if (t.certidaoGeradaOperacionalEm == null) return '$sigla: certidão';
    if (t.manifestacaoAutosSpaEm == null) return '$sigla: manifestar SPA';
    if (t.desfechoPacienteCodigo == null) return '$sigla: acompanhar alta/óbito';
    if (t.informouAssessorDaPastaEm == null) return '$sigla: informar assessor';
    if (t.manifestacaoCumprimentoParcialEm == null) return '$sigla: manifestar cumprimento parcial';
    return '$sigla: operação concluída nesta pasta';
  }
  return '';
}

String _desfechoPacienteLegendaPt(String? cod) {
  final c = (cod ?? '').toLowerCase();
  if (c == 'obito') return 'óbito';
  if (c == 'alta') return 'alta';
  if (c.isEmpty) return '—';
  return c;
}

/// Destinatários com perfil de «assessor da pasta» na trilha: UUID direcionado ou fallback (gerência).
Set<String> destinatariosAlertaAssessorNaTrilhaOuFallback({
  required LiminarTrilhaPasta trilha,
  required Set<String> usuarioIdsQuandoSemAssessorDirecionado,
}) {
  final u = <String>{};
  if (!trilha.definirAssessorPastaDepois) {
    final id = trilha.assessorDirecionadoUsuarioId?.trim();
    if (id != null && id.isNotEmpty) u.add(id);
  }
  if (u.isEmpty) u.addAll(usuarioIdsQuandoSemAssessorDirecionado);
  return u;
}

/// Linhas para `insert` em `public.liminar_alertas` quando o setor confirma ter informado o assessor da pasta (após alta/óbito).
List<Map<String, dynamic>> liminarAlertasInformouAssessorPastaSupabaseRows({
  required String liminarId,
  required LiminarTrilhaPasta trilha,
  required String processoSigadoc,
  required String nomePaciente,
  required Set<String> destinatariosUsuarioIds,
}) {
  if (destinatariosUsuarioIds.isEmpty) return [];
  final p = trilha.pasta;
  final titulo = '${p.tipoBadge}: assessor informado — $processoSigadoc';
  final mensagem =
      'O setor registrou que informou o assessor da pasta (${p.tituloAmigavel}) sobre desfecho '
      'clínico: ${_desfechoPacienteLegendaPt(trilha.desfechoPacienteCodigo)} · paciente $nomePaciente. '
      'Abra a liminar na aba «Fluxo e trâmites das pastas competentes» para manifestação de cumprimento parcial, se aplicável.';
  final base = <String, dynamic>{
    'liminar_id': liminarId,
    'tipo_badge': p.tipoBadge,
    'titulo': titulo,
    'mensagem': mensagem,
    'lido': false,
  };
  return [
    for (final uid in destinatariosUsuarioIds)
      if (uid.trim().isNotEmpty)
        <String, dynamic>{
          ...base,
          'usuario_destino_id': uid.trim(),
        },
  ];
}

/// Alerta em memória (mock), equivalente a uma linha de [liminarAlertasInformouAssessorPastaSupabaseRows].
AlertaLiminar liminarAlertaInformouAssessorPastaInMemory({
  required String liminarId,
  required LiminarTrilhaPasta trilha,
  required String processoSigadoc,
  required String nomePaciente,
  required DateTime criadoEm,
  String? destinatarioUsuarioId,
}) {
  final p = trilha.pasta;
  final msg =
      'O setor registrou que informou o assessor da pasta (${p.tituloAmigavel}) sobre desfecho '
      'clínico: ${_desfechoPacienteLegendaPt(trilha.desfechoPacienteCodigo)} · paciente $nomePaciente. '
      'Abra a liminar na aba «Fluxo e trâmites das pastas competentes» para manifestação de cumprimento parcial, se aplicável.';
  final suf = destinatarioUsuarioId?.trim().isNotEmpty == true
      ? '-${destinatarioUsuarioId!.trim()}'
      : '';
  return AlertaLiminar(
    id: 'al-inf-$liminarId-${p.numero}$suf-${criadoEm.millisecondsSinceEpoch}',
    tipoBadge: p.tipoBadge,
    titulo: '${p.tipoBadge}: assessor informado — $processoSigadoc',
    mensagem: msg,
    criadoEm: criadoEm,
    liminarId: liminarId,
    destinatarioUsuarioId: destinatarioUsuarioId?.trim().isNotEmpty == true
        ? destinatarioUsuarioId!.trim()
        : null,
  );
}

/// Uma trilha por pasta efetivamente citada no cadastro.
List<LiminarTrilhaPasta> trilhasIniciaisParaPastas(
  Set<PastaAssessoramentoRef> pastas,
  DateTime referencia,
) {
  final ordenadas = pastas.toList()
    ..sort((a, b) => a.numero.compareTo(b.numero));
  return [
    for (final p in ordenadas)
      LiminarTrilhaPasta(
        pasta: p,
        alertaGeradoEm: referencia,
        situacaoCumprimento: SituacaoGeralLiminar.naoCumprido,
      ),
  ];
}

/// Após editar o cadastro, mantém trilhas das pastas ainda citadas e cria trilhas novas para pastas incluídas.
List<LiminarTrilhaPasta> mergeTrilhasAposEdicaoCadastro({
  required List<LiminarTrilhaPasta> atuais,
  required Set<PastaAssessoramentoRef> pastasDesejadas,
  required DateTime referenciaNovaPasta,
}) {
  final byNum = {for (final t in atuais) t.pasta.numero: t};
  final ordenadas = pastasDesejadas.toList()
    ..sort((a, b) => a.numero.compareTo(b.numero));
  return [
    for (final p in ordenadas)
      if (byNum[p.numero] != null)
        byNum[p.numero]!
      else
        LiminarTrilhaPasta(
          pasta: p,
          alertaGeradoEm: referenciaNovaPasta,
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

/// Destaque na lista da pasta (assessor): distribuição nova ou trâmite aguardando o assessor.
bool liminarEmDestaqueAtencaoAssessorNaPasta(Liminar l, PastaAssessoramentoRef pasta) {
  LiminarTrilhaPasta? trilha;
  for (final t in l.fluxoPastas) {
    if (t.pasta == pasta) {
      trilha = t;
      break;
    }
  }
  if (trilha == null) return false;
  if (trilha.situacaoCumprimento == SituacaoGeralLiminar.cumprido) return false;
  if (trilha.tramitePendencia == 'assessor') return true;
  final pend = trilha.tramitePendencia?.trim() ?? '';
  if (pend.isEmpty &&
      trilha.alertaGeradoEm != null &&
      trilha.tramiteSolicitacaoAoAssessorEm == null &&
      trilha.tramiteUltimoEnvioAoSetorEm == null) {
    return true;
  }
  return false;
}

/// Assessores direcionados por pasta (`fluxo_pastas` / `assessor_direcionado_usuario_id`), UUIDs distintos.
Set<String> assessorDirecionadoUsuarioIdsTrilhasLiminar(Liminar liminar) {
  final out = <String>{};
  for (final t in liminar.fluxoPastas) {
    final id = t.assessorDirecionadoUsuarioId?.trim();
    if (id != null && id.isNotEmpty) out.add(id);
  }
  return out;
}

/// Responsáveis do setor citados no último envio ao setor (`tramite_ultimo_envio_destinatarios`), por pasta.
Set<String> responsaveisCitadosUltimoEnvioTrilhasLiminar(Liminar liminar) {
  final out = <String>{};
  for (final t in liminar.fluxoPastas) {
    for (final raw in t.tramiteUltimoEnvioDestinatariosResponsavelIds) {
      final x = raw.trim();
      if (x.isNotEmpty) out.add(x);
    }
  }
  return out;
}

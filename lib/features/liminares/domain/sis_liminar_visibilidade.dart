import '../../../modules/usuarios/models/usuario_model.dart';
import 'liminar_assessoramento_pastas.dart';
import 'liminar_atendimento_item.dart';
import 'liminar_models.dart';
import 'liminar_subpastas.dart';
import 'sis_liminar_perfil_operador.dart';

/// Incluir, editar ou excluir registros em `liminar_varas_tjmt`.
/// Apenas administrador global ou gerente do módulo SisLiminar.
bool usuarioPodeGerenciarVarasTjmtSisLiminar(UsuarioModel? usuario) {
  if (usuario == null) return false;
  if (usuario.isAdministrador) return true;
  if (usuario.sisLiminarGerenteModulo) return true;
  return false;
}

/// Administrador global, alta gestão ou gerente do módulo SisLiminar: todas as pastas.
bool usuarioVeTodasPastasSisLiminar(UsuarioModel? usuario) {
  if (usuario == null) return false;
  if (usuario.isAdministrador) return true;
  /// Administradores do módulo jurídico enxergam o conjunto inteiro como gerência.
  if (usuario.adminModuloJuridica) return true;
  if (usuario.sisLiminarAltaGestaoModulo) return true;
  if (usuario.sisLiminarGerenteModulo) return true;
  return false;
}

/// Convidado: somente visualização (dashboard / ficha sem alterações). Administrador global nunca é tratado como convidado.
bool usuarioEhConvidadoSisLiminar(UsuarioModel? usuario) {
  if (usuario == null) return false;
  if (usuario.isAdministrador) return false;
  return usuario.sisLiminarConvidadoModulo;
}

/// Alterar dados, tramitar ou cadastrar no módulo.
bool usuarioPodeManipularNoSisLiminar(UsuarioModel? usuario) {
  if (usuario == null) return true;
  return !usuarioEhConvidadoSisLiminar(usuario);
}

/// Excluir liminar: administrador global (`perfil_sistema = administrador`), ou —
/// para natureza **extrajudicial** — quem realizou o cadastro (`created_by`), alinhado ao RLS.
bool usuarioPodeExcluirLiminarNoSisLiminar({
  required UsuarioModel? usuario,
  Liminar? liminar,
}) {
  if (usuario == null) return false;
  if (usuario.isAdministrador) return true;
  final l = liminar;
  if (l == null) return false;
  if (NaturezaLiminar.fromDb(l.natureza) != NaturezaLiminar.extrajudicial) {
    return false;
  }
  final uid = usuario.id?.trim();
  final criador = l.cadastranteUsuarioId?.trim();
  if (uid == null ||
      uid.isEmpty ||
      criador == null ||
      criador.isEmpty) {
    return false;
  }
  return uid == criador;
}

/// União das pastas em que o usuário é assessor da pasta **ou** responsável pelo setor (cadastro de setores).
Set<int> pastasVinculoDiretoUsuario(String? usuarioId, List<LiminarSetor> setores) {
  if (usuarioId == null || usuarioId.isEmpty) return {};
  return {
    ...pastasOndeUsuarioEhAssessor(usuarioId, setores),
    ...pastasOndeUsuarioEhResponsavelSetor(usuarioId, setores),
  };
}

/// Pode abrir a tela / atalho desta pasta.
bool usuarioPodeAcessarPastaSisLiminar({
  required UsuarioModel? usuario,
  required PastaAssessoramentoRef pasta,
  required List<LiminarSetor> setores,
  bool? veTodasOverride,
  Set<int>? vinculoPastasOverride,
}) {
  final veTodas =
      veTodasOverride ?? usuarioVeTodasPastasSisLiminar(usuario);
  if (veTodas) return true;
  final uid = usuario?.id;
  final vinc =
      vinculoPastasOverride ?? pastasVinculoDiretoUsuario(uid, setores);
  return vinc.contains(pasta.numero);
}

/// Gerente e administrativo enxergam liminar completa; assessor e responsável só o que couber à competência.
bool perfilVeLiminarIntegral(SisLiminarPerfilOperador? perfil) {
  if (perfil == null) return true;
  return perfil == SisLiminarPerfilOperador.gestor ||
      perfil == SisLiminarPerfilOperador.administrativo;
}

/// Designar assessor ou técnico do setor competente, além de redistribuir: administrador do sistema,
/// admin do módulo jurídico, alta gestão / gerência SisLiminar, ou perfil integral (gestor + administrativo).
bool usuarioPodeDesignarOuTransferirAssessorTecnicoLiminar({
  required UsuarioModel? usuario,
  required SisLiminarPerfilOperador? perfil,
}) {
  if (usuario != null) {
    if (usuario.isAdministrador) return true;
    if (usuario.adminModuloJuridica) return true;
    if (usuario.sisLiminarGerenteModulo) return true;
    if (usuario.sisLiminarAltaGestaoModulo) return true;
  }
  return perfilVeLiminarIntegral(perfil);
}

/// Transferência de competência do item: assessores e responsáveis da pasta do item, ou visão integral.
bool usuarioPodeTransferirCompetenciaDoItem({
  required SisLiminarPerfilOperador? perfil,
  required String? usuarioId,
  required List<LiminarSetor> setores,
  required LiminarAtendimentoItem item,
  Set<int>? pastasPermitidasOverride,
}) {
  if (!item.competenciaAtiva) return false;
  if (perfilVeLiminarIntegral(perfil)) return true;
  final uid = usuarioId?.trim();
  if (uid == null || uid.isEmpty) return false;
  final pNum = pastaAssessoramentoDoItem(item).numero;
  final vinc =
      pastasPermitidasOverride ?? pastasVinculoDiretoUsuario(uid, setores);
  return vinc.contains(pNum);
}

/// Pastas (números 1–5) em que o usuário atua como assessor da pasta (cadastro de setores).
Set<int> pastasOndeUsuarioEhAssessor(String usuarioId, List<LiminarSetor> setores) {
  final out = <int>{};
  final uid = usuarioId.trim();
  if (uid.isEmpty) return out;
  for (final s in setores) {
    if (!s.ativo) continue;
    final n = s.assessoramentoPasta;
    if (n == null) continue;
    if (s.assessoresPastaUsuarioIds.any((x) => x.trim() == uid)) {
      out.add(n);
      continue;
    }
    for (final n1 in s.subpastasAssessoramento) {
      for (final f in n1.filhos) {
        if (usuarioNoEscopoAssessorSubpasta(
          folha: f,
          assessoresPastaSetor: s.assessoresPastaUsuarioIds,
          usuarioId: uid,
        )) {
          out.add(n);
          break;
        }
      }
    }
  }
  return out;
}

/// Pastas em que o usuário é responsável pelo setor vinculado à pasta.
Set<int> pastasOndeUsuarioEhResponsavelSetor(String usuarioId, List<LiminarSetor> setores) {
  final out = <int>{};
  final uid = usuarioId.trim();
  if (uid.isEmpty) return out;
  for (final s in setores) {
    if (!s.ativo) continue;
    final n = s.assessoramentoPasta;
    if (n == null) continue;
    if (s.responsaveisSetorUsuarioIds.any((x) => x.trim() == uid)) {
      out.add(n);
      continue;
    }
    for (final n1 in s.subpastasSetor) {
      for (final f in n1.filhos) {
        if (usuarioNoEscopoResponsavelSubpasta(
          folha: f,
          responsaveisSetor: s.responsaveisSetorUsuarioIds,
          usuarioId: uid,
        )) {
          out.add(n);
          break;
        }
      }
    }
  }
  return out;
}

/// IDs de setores onde o usuário é responsável (para cruzar com [Liminar.setorCompetenteId]).
Set<String> idsSetoresOndeUsuarioEhResponsavel(String usuarioId, List<LiminarSetor> setores) {
  final out = <String>{};
  for (final s in setores) {
    if (!s.ativo) continue;
    if (s.responsaveisSetorUsuarioIds.any((x) => x.trim() == usuarioId)) {
      out.add(s.id.trim());
    }
  }
  return out;
}

/// Se a liminar aparece na lista / pode abrir o detalhe para este usuário e perfil.
/// [pastasPermitidasOverride] — ex.: simulação de assessor (pasta 1) sem vínculo real no cadastro.
bool liminarVisivelParaPerfilOperador({
  required SisLiminarPerfilOperador? perfil,
  required String? usuarioId,
  required Liminar liminar,
  required List<LiminarSetor> setores,
  Set<int>? pastasPermitidasOverride,
  UsuarioModel? usuario,
}) {
  if (usuario?.isAdministrador == true) return true;
  if (usuarioId == null || usuarioId.isEmpty) return true;
  if (perfilVeLiminarIntegral(perfil)) return true;

  final pastasLim =
      pastasAssessoramentoParaLiminar(liminar).map((e) => e.numero).toSet();
  if (pastasLim.isEmpty) {
    // Sem itens/pastas inferidas: gerente já viu; restritos não têm âncora — não listar.
    return perfilVeLiminarIntegral(perfil);
  }

  if (perfil == SisLiminarPerfilOperador.assessor) {
    final minhas = pastasPermitidasOverride != null &&
            pastasPermitidasOverride.isNotEmpty
        ? pastasPermitidasOverride
        : pastasOndeUsuarioEhAssessor(usuarioId, setores);
    return pastasLim.any(minhas.contains);
  }
  if (perfil == SisLiminarPerfilOperador.responsavelSetor) {
    final minhasPastas = pastasPermitidasOverride != null &&
            pastasPermitidasOverride.isNotEmpty
        ? pastasPermitidasOverride
        : pastasOndeUsuarioEhResponsavelSetor(usuarioId, setores);
    if (pastasLim.any(minhasPastas.contains)) return true;
    final sid = liminar.setorCompetenteId?.trim();
    if (sid != null &&
        sid.isNotEmpty &&
        idsSetoresOndeUsuarioEhResponsavel(usuarioId, setores).contains(sid)) {
      return true;
    }
    return false;
  }
  return true;
}

/// Itens da liminar que competem às pastas indicadas (visão restrita).
List<LiminarAtendimentoItem> filtrarItensPorPastas(
  List<LiminarAtendimentoItem> itens,
  Set<int> pastasPermitidas,
) {
  if (pastasPermitidas.isEmpty) return [];
  return [
    for (final i in itens)
      if (i.competenciaAtiva &&
          pastasPermitidas.contains(pastaAssessoramentoDoItem(i).numero))
        i,
  ];
}

/// Conjunto de pastas que o usuário pode ver para esta liminar (para recorte de UI).
Set<int> pastasPermitidasParaUsuario({
  required SisLiminarPerfilOperador? perfil,
  required String? usuarioId,
  required List<LiminarSetor> setores,
  Set<int>? pastasPermitidasOverride,
}) {
  if (pastasPermitidasOverride != null && pastasPermitidasOverride.isNotEmpty) {
    return pastasPermitidasOverride;
  }
  if (usuarioId == null || usuarioId.isEmpty) {
    return {for (var i = 1; i <= 5; i++) i};
  }
  if (perfilVeLiminarIntegral(perfil)) {
    return {for (var i = 1; i <= 5; i++) i};
  }
  if (perfil == SisLiminarPerfilOperador.assessor) {
    return pastasOndeUsuarioEhAssessor(usuarioId, setores);
  }
  if (perfil == SisLiminarPerfilOperador.responsavelSetor) {
    return pastasOndeUsuarioEhResponsavelSetor(usuarioId, setores);
  }
  return {for (var i = 1; i <= 5; i++) i};
}

/// Interseção entre pastas citadas na liminar e pastas em que o usuário pode atuar.
Set<int> pastasVisiveisNaLiminar({
  required SisLiminarPerfilOperador? perfil,
  required String? usuarioId,
  required Liminar liminar,
  required List<LiminarSetor> setores,
  Set<int>? pastasPermitidasOverride,
}) {
  final citadas =
      pastasAssessoramentoParaLiminar(liminar).map((e) => e.numero).toSet();
  if (usuarioId == null || usuarioId.isEmpty) return citadas;
  if (perfilVeLiminarIntegral(perfil)) return citadas;
  final permitidas = pastasPermitidasParaUsuario(
    perfil: perfil,
    usuarioId: usuarioId,
    setores: setores,
    pastasPermitidasOverride: pastasPermitidasOverride,
  );
  return citadas.intersection(permitidas);
}

/// Extrai o número da pasta (1–5) de [HistoricoAlteracaoLiminar.campo], se existir.
int? numeroPastaEmCampoHistorico(String campo) {
  final p = [
    RegExp(r'cumprimento\.pasta\.(\d+)'),
    RegExp(r'fluxo_pasta\.(\d+)[.]'),
    RegExp(r'tramite\.pasta\.(\d+)'),
    RegExp(r'fluxo\.pasta\.(\d+)(?:\.|$)'),
    RegExp(r'fluxo\.operacional_pasta_(\d+)'),
    RegExp(r'fluxo\.comunicacao_pasta_(\d+)'),
  ];
  for (final re in p) {
    final m = re.firstMatch(campo);
    if (m != null) return int.tryParse(m.group(1)!);
  }
  return null;
}

/// Histórico restrito a eventos globais do fluxo ou ligados a uma das [pastasPermitidas].
List<HistoricoAlteracaoLiminar> filtrarHistoricoPorCompetenciaPastas({
  required List<HistoricoAlteracaoLiminar> eventos,
  required Set<int> pastasPermitidas,
  required bool visaoIntegral,
}) {
  if (visaoIntegral) return eventos;
  if (pastasPermitidas.isEmpty) return const [];

  const globais = <String>{
    'fluxo.abertura_assessor',
    'fluxo.abertura_setor',
    'fluxo.encaminhamento_setor',
    'fluxo.marcacao_setor',
  };

  return [
    for (final e in eventos)
      if (globais.contains(e.campo) ||
          (() {
            final n = numeroPastaEmCampoHistorico(e.campo);
            return n != null && pastasPermitidas.contains(n);
          }()))
        e,
  ];
}

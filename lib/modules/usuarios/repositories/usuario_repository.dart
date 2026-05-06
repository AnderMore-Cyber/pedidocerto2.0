import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../audit/services/audit_log_service.dart';
import '../../sistema/modulo_sistema.dart';
import '../models/usuario_model.dart';

class UsuarioRepository {
  final _supabase = Supabase.instance.client;
  final String _tableName = 'usuarios';

  void _dispararWebPushModuloSolicitacao(String moduloId) {
    unawaited(() async {
      try {
        await _supabase.functions.invoke(
          'web-push-notify',
          body: {
            'kind': 'modulo_solicitacao',
            'modulo_id': moduloId,
          },
        );
      } catch (e, st) {
        debugPrint('web-push-notify (modulo_solicitacao): $e\n$st');
      }
    }());
  }

  void _dispararWebPushModuloAprovado({
    required String moduloId,
    required String usuarioAlvoId,
  }) {
    unawaited(() async {
      try {
        await _supabase.functions.invoke(
          'web-push-notify',
          body: {
            'kind': 'modulo_aprovado',
            'modulo_id': moduloId,
            'usuario_alvo_id': usuarioAlvoId,
          },
        );
      } catch (e, st) {
        debugPrint('web-push-notify (modulo_aprovado): $e\n$st');
      }
    }());
  }

  Future<List<UsuarioModel>> getUsuarios() async {
    final response = await _supabase.from(_tableName).select();
    final list = response as List<dynamic>;
    return list
        .map((e) => UsuarioModel.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  /// Busca local (nome, documento, cargo, e-mail) para autocomplete em equipes de projeto.
  /// Com [apenasIdsMembrosDeTimes], só retorna quem está em algum time (módulo projetos).
  Future<List<UsuarioModel>> buscarUsuariosParaProjetos(
    String filtro, {
    int limite = 60,
    Set<String>? apenasIdsMembrosDeTimes,
  }) async {
    final todos = await getUsuarios();
    var base = todos.where((u) => u.id != null).toList();
    if (apenasIdsMembrosDeTimes != null) {
      if (apenasIdsMembrosDeTimes.isEmpty) {
        return [];
      }
      base = base.where((u) => apenasIdsMembrosDeTimes.contains(u.id)).toList();
    }
    final f = filtro.trim().toLowerCase();
    if (f.isEmpty) {
      final sorted = [...base]..sort((a, b) => a.nome.compareTo(b.nome));
      return sorted.length > limite ? sorted.sublist(0, limite) : sorted;
    }
    return base
        .where((u) {
          final n = u.nome.toLowerCase();
          final d = (u.documento ?? '').toLowerCase();
          final c = (u.cargo ?? '').toLowerCase();
          final e = (u.email ?? '').toLowerCase();
          return n.contains(f) ||
              d.contains(f) ||
              c.contains(f) ||
              e.contains(f);
        })
        .take(limite)
        .toList()
      ..sort((a, b) => a.nome.compareTo(b.nome));
  }

  /// Quem pode ser convidado para editar um fluxo isométrico: acesso ao módulo [ModuloSistema.fluxoIsometrico],
  /// cadastro aprovado, situação ativa e fora de [excluirIds] (criador e quem já está na equipe).
  /// A tabela `fluxo_isometrico_membro` referencia `public.usuarios` (não `auth.users`).
  Future<List<UsuarioModel>> buscarUsuariosParaConviteFluxoIsometrico(
    String filtro, {
    int limite = 60,
    Set<String> excluirIds = const {},
  }) async {
    final excluirNorm =
        excluirIds.map((e) => e.trim().toLowerCase()).toSet();
    final todos = await getUsuarios();
    var base = todos.where((u) {
      final id = u.id?.trim();
      if (id == null || id.isEmpty) return false;
      if (excluirNorm.contains(id.toLowerCase())) return false;
      if (u.isPendenteAprovacao) return false;
      if (u.isAcessoDesativado) return false;
      return u.temAcessoModulo(ModuloSistema.fluxoIsometrico);
    }).toList();

    final f = filtro.trim().toLowerCase();
    if (f.isNotEmpty) {
      base = base
          .where((u) {
            final n = u.nome.toLowerCase();
            final d = (u.documento ?? '').toLowerCase();
            final c = (u.cargo ?? '').toLowerCase();
            final e = (u.email ?? '').toLowerCase();
            return n.contains(f) ||
                d.contains(f) ||
                c.contains(f) ||
                e.contains(f);
          })
          .toList();
    }

    base.sort((a, b) => a.nome.compareTo(b.nome));
    if (base.length > limite) {
      base = base.sublist(0, limite);
    }
    return base;
  }

  /// Antes do `signUp`: verifica matrícula sem exigir sessão (RPC `matricula_cadastro_disponivel`).
  /// Lança se a resposta do servidor for inválida.
  Future<bool> matriculaDisponivelParaCadastro(String matricula) async {
    final m = matricula.trim();
    if (m.isEmpty) return true;
    final res = await _supabase.rpc(
      'matricula_cadastro_disponivel',
      params: {'p_matricula': m},
    );
    return _interpretarRpcBooleanoDisponivel(res);
  }

  /// Na tela de login: existe linha em `usuarios` com este e-mail e `pendente_aprovacao`.
  Future<bool> emailTemCadastroPendenteAprovacao(String email) async {
    final e = email.trim().toLowerCase();
    if (e.isEmpty) return false;
    final res = await _supabase.rpc(
      'email_cadastro_pendente_aprovacao',
      params: {'p_email': e},
    );
    return _interpretarRpcBooleanoOpcional(res);
  }

  /// Interpreta boolean vindo do PostgREST; valor inválido vira `false` (não bloqueia o login).
  bool _interpretarRpcBooleanoOpcional(dynamic res) {
    if (res is bool) return res;
    if (res == null) return false;
    if (res is String) {
      final s = res.toLowerCase().trim();
      if (s == 'true' || s == 't' || s == '1') return true;
      if (s == 'false' || s == 'f' || s == '0') return false;
    }
    if (res is num) {
      if (res == 1) return true;
      if (res == 0) return false;
    }
    return false;
  }

  /// Resposta do PostgREST para função SQL que retorna boolean (formatos variam por plataforma).
  bool _interpretarRpcBooleanoDisponivel(dynamic res) {
    if (res is bool) return res;
    if (res == null) {
      throw Exception('Resposta vazia ao verificar matrícula.');
    }
    if (res is String) {
      final s = res.toLowerCase().trim();
      if (s == 'true' || s == 't' || s == '1') return true;
      if (s == 'false' || s == 'f' || s == '0') return false;
    }
    if (res is num) {
      if (res == 1) return true;
      if (res == 0) return false;
    }
    throw Exception('Resposta inválida ao verificar matrícula.');
  }

  /// Apaga linhas `pendente_aprovacao` com o mesmo e-mail e matrícula mas outro [id],
  /// até não restar conflito ou encontrar registro que não possa ser removido.
  Future<void> _resolverConflitoEmailCadastro({
    required String novoAuthId,
    required String emailNorm,
    required String? matricula,
  }) async {
    final mat = matricula?.trim();
    if (mat == null || mat.isEmpty) {
      await _falharSeEmailJaUsadoPorOutroId(novoAuthId, emailNorm);
      return;
    }

    while (true) {
      final response = await _supabase
          .from(_tableName)
          .select('id,perfil_sistema,matricula')
          .eq('email', emailNorm)
          .neq('id', novoAuthId);
      final list = response as List<dynamic>;
      if (list.isEmpty) {
        return;
      }

      var removeuAlgum = false;
      for (final raw in list) {
        final m = Map<String, dynamic>.from(raw as Map);
        final pid = m['id'] as String?;
        final perfil = m['perfil_sistema'] as String?;
        final mrow = (m['matricula'] as String?)?.trim();
        if (pid == null) continue;
        final pendente = perfil == 'pendente_aprovacao';
        if (pendente && mrow == mat) {
          await _supabase.from(_tableName).delete().eq('id', pid);
          removeuAlgum = true;
        }
      }

      if (!removeuAlgum) {
        throw Exception('Já existe um usuário cadastrado com este e-mail.');
      }
    }
  }

  Future<void> _falharSeEmailJaUsadoPorOutroId(
    String novoAuthId,
    String emailNorm,
  ) async {
    final response = await _supabase
        .from(_tableName)
        .select('id')
        .eq('email', emailNorm)
        .neq('id', novoAuthId);
    if ((response as List).isNotEmpty) {
      throw Exception('Já existe um usuário cadastrado com este e-mail.');
    }
  }

  Future<void> _verificarDuplicidade(UsuarioModel usuario) async {
    final idStr = usuario.id?.trim();
    // Sem o UUID do Auth não dá para excluir «o próprio» registro na checagem —
    // qualquer linha com o mesmo e-mail virava falso «duplicado» (ex.: sessão ainda não disponível após signUp).
    if (idStr == null || idStr.isEmpty) {
      throw Exception(
        'CADASTRO_SEM_UID: não foi possível obter o identificador do usuário após o cadastro. '
        'Confirme o e-mail, se solicitado, e entre pelo login — o perfil poderá ser concluído em seguida.',
      );
    }

    // E-mail: remove cadastro pendente obsoleto (mesmo e-mail + mesma matrícula, outro id),
    // típico após novo auth.users para o mesmo colaborador; depois confere se sobrou conflito real.
    if (usuario.email != null && usuario.email!.trim().isNotEmpty) {
      await _resolverConflitoEmailCadastro(
        novoAuthId: idStr,
        emailNorm: usuario.email!.trim(),
        matricula: usuario.matricula?.trim(),
      );
    }

    // Verifica matricula
    if (usuario.matricula != null && usuario.matricula!.trim().isNotEmpty) {
      final query = _supabase
          .from(_tableName)
          .select('id')
          .eq('matricula', usuario.matricula!.trim());
      final result = await query.neq('id', idStr);
      if ((result as List).isNotEmpty) {
        throw Exception('Já existe um usuário cadastrado com esta matrícula.');
      }
    }

    // Verifica documento
    if (usuario.documento != null && usuario.documento!.trim().isNotEmpty) {
      final query = _supabase
          .from(_tableName)
          .select('id')
          .eq('documento', usuario.documento!.trim());
      final result = await query.neq('id', idStr);
      if ((result as List).isNotEmpty) {
        throw Exception('Já existe um usuário cadastrado com este documento.');
      }
    }
  }

  String _formatarNome(String nome) {
    if (nome.trim().isEmpty) return nome;
    return nome.trim().toLowerCase().split(' ').map((word) {
      if (word.isEmpty) return '';
      // Exceções comuns que não devem ser capitalizadas (opcional, pode ajustar conforme necessidade)
      if (['da', 'de', 'do', 'das', 'dos', 'e'].contains(word)) return word;
      return word[0].toUpperCase() + word.substring(1);
    }).join(' ');
  }

  UsuarioModel _formatarDados(UsuarioModel usuario) {
    return usuario.copyWith(
      nome: _formatarNome(usuario.nome),
      email: usuario.email?.trim().toLowerCase(),
    );
  }

  Future<UsuarioModel> createUsuario(UsuarioModel usuario) async {
    final usuarioFormatado = _formatarDados(usuario);
    final uidJwtRaw = _supabase.auth.currentUser?.id;
    final uidJwt = uidJwtRaw != null && uidJwtRaw.trim().isNotEmpty
        ? uidJwtRaw.trim()
        : null;
    final uidModel = usuarioFormatado.id?.trim();
    final resolvedId = (uidModel != null && uidModel.isNotEmpty)
        ? uidModel
        : (uidJwt != null && uidJwt.isNotEmpty ? uidJwt : null);

    final paraGravar = resolvedId != null
        ? usuarioFormatado.copyWith(id: resolvedId)
        : usuarioFormatado;

    if (resolvedId != null && resolvedId.isNotEmpty) {
      final existente = await getUsuarioById(resolvedId);
      if (existente != null) {
        return existente;
      }
    }

    await _verificarDuplicidade(paraGravar);

    final response = await _supabase
        .from(_tableName)
        .insert(paraGravar.toJson())
        .select()
        .single();
    return UsuarioModel.fromJson(response);
  }

  /// Define [situacao] como `Ativo` ou `Inativo` (gestão de acessos pelo administrador).
  Future<UsuarioModel> definirSituacaoAcesso({
    required String id,
    required bool ativo,
  }) async {
    final atual = await getUsuarioById(id);
    if (atual == null) {
      throw Exception('Usuário não encontrado.');
    }
    return updateUsuario(
      atual.copyWith(situacao: ativo ? 'Ativo' : 'Inativo'),
    );
  }

  Future<UsuarioModel> updateUsuario(UsuarioModel usuario) async {
    if (usuario.id == null) {
      throw Exception('ID do usuário não pode ser nulo para atualização');
    }

    final usuarioFormatado = _formatarDados(usuario);
    await _verificarDuplicidade(usuarioFormatado);

    final anterior = await getUsuarioById(usuarioFormatado.id!);

    final response = await _supabase
        .from(_tableName)
        .update(usuarioFormatado.toJson())
        .eq('id', usuarioFormatado.id!)
        .select()
        .single();
    final novo = UsuarioModel.fromJson(response);

    if (anterior != null) {
      try {
        await AuditLogService.logUpdate(
          entityName: _tableName,
          entityId: usuarioFormatado.id,
          oldValue: anterior.toJson(),
          newValue: novo.toJson(),
        );
      } catch (_) {
        // RLS ou indisponibilidade da trilha não devem impedir o salvamento.
      }
    }

    return novo;
  }

  /// Atualiza `auth.users.email` para o e-mail já salvo em [usuarios] (mesmo `id`), sem mudar o UUID.
  /// Exige perfil **administrador** e a Edge Function `admin-sincronizar-email-auth` publicada.
  Future<void> adminSincronizarEmailLoginAuth(String usuarioId) async {
    final id = usuarioId.trim();
    if (id.isEmpty) {
      throw Exception('ID do usuário inválido.');
    }
    final res = await _supabase.functions.invoke(
      'admin-sincronizar-email-auth',
      body: {'usuario_id': id},
    );
    final data = res.data;
    if (res.status != 200) {
      var msg =
          'Não foi possível atualizar o e-mail no login (Auth). Código ${res.status}.';
      if (data is Map && data['error'] != null) {
        msg = data['error'].toString();
      }
      throw Exception(msg);
    }
  }

  Future<void> deleteUsuario(String id) async {
    await _supabase.from(_tableName).delete().eq('id', id);
  }

  Future<UsuarioModel?> getUsuarioById(String id) async {
    final response =
        await _supabase.from(_tableName).select().eq('id', id).maybeSingle();
    if (response == null) return null;
    return UsuarioModel.fromJson(response);
  }

  /// Carga em lote para enriquecer responsáveis do plano (etapas / entregas / tarefas).
  Future<List<UsuarioModel>> listarUsuariosPorIds(Set<String> ids) async {
    if (ids.isEmpty) return [];
    final list = ids.toList();
    final response =
        await _supabase.from(_tableName).select().inFilter('id', list);
    final raw = response as List<dynamic>;
    return raw
        .map((e) => UsuarioModel.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<UsuarioModel?> getUsuarioByEmail(String email) async {
    final response = await _supabase
        .from(_tableName)
        .select()
        .eq('email', email)
        .maybeSingle();
    if (response == null) return null;
    return UsuarioModel.fromJson(response);
  }

  /// Lista usuários com perfil pendente de aprovação (apenas administradores devem usar).
  Future<List<UsuarioModel>> getUsuariosPendentes() async {
    final response = await _supabase
        .from(_tableName)
        .select()
        .eq('perfil_sistema', 'pendente_aprovacao')
        .order('nome');
    final list = response as List<dynamic>;
    return list
        .map((e) => UsuarioModel.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  /// Usuários com pedido de adesão pendente a um módulo do portal (filtro no cliente).
  Future<List<UsuarioModel>> getUsuariosPendentesModulo(String moduloId) async {
    final todos = await getUsuarios();
    return todos.where((u) => u.modulosSolicitados.contains(moduloId)).toList()
      ..sort((a, b) => a.nome.compareTo(b.nome));
  }

  /// Pedido de adesão a um módulo do portal (Macro Sigma-H ou SES-MT). Idempotente.
  Future<UsuarioModel> solicitarAcessoModuloSes({
    required UsuarioModel usuario,
    required String moduloId,
  }) async {
    if (!ModuloSistema.modulosSolicitaveisCadastro.contains(moduloId)) {
      throw Exception(
          'Solicitação não disponível para este módulo pelo portal.');
    }
    if (usuario.id == null) {
      throw Exception('Usuário inválido.');
    }
    if (usuario.temAcessoModulo(moduloId)) {
      return usuario;
    }
    if (usuario.modulosSolicitados.contains(moduloId)) {
      return usuario;
    }
    final sols = List<String>.from(usuario.modulosSolicitados)..add(moduloId);
    final novo =
        await updateUsuario(usuario.copyWith(modulosSolicitados: sols));
    _dispararWebPushModuloSolicitacao(moduloId);
    return novo;
  }

  /// Conta pares usuário×módulo com pedido pendente (solicitado e ainda não liberado).
  Future<
      ({
        int sigmaH,
        int projetos,
        int juridica,
        int pessoas,
        int fluxos,
      })> getResumoSolicitacoesPendentesModulosSes() async {
    final todos = await getUsuarios();
    var sigmaH = 0;
    var projetos = 0;
    var juridica = 0;
    var pessoas = 0;
    var fluxos = 0;
    for (final u in todos) {
      if (u.modulosSolicitados.contains(ModuloSistema.sigmaH) &&
          !u.modulosLiberados.contains(ModuloSistema.sigmaH)) {
        sigmaH++;
      }
      if (u.modulosSolicitados.contains(ModuloSistema.projetosSes) &&
          !u.modulosLiberados.contains(ModuloSistema.projetosSes)) {
        projetos++;
      }
      if (u.modulosSolicitados.contains(ModuloSistema.juridicaSes) &&
          !u.modulosLiberados.contains(ModuloSistema.juridicaSes)) {
        juridica++;
      }
      if (u.modulosSolicitados.contains(ModuloSistema.pessoasSes) &&
          !u.modulosLiberados.contains(ModuloSistema.pessoasSes)) {
        pessoas++;
      }
      if (u.modulosSolicitados.contains(ModuloSistema.fluxoIsometrico) &&
          !u.modulosLiberados.contains(ModuloSistema.fluxoIsometrico)) {
        fluxos++;
      }
    }
    return (
      sigmaH: sigmaH,
      projetos: projetos,
      juridica: juridica,
      pessoas: pessoas,
      fluxos: fluxos,
    );
  }

  /// Aprova pedido de cadastro: perfil ativo e libera os módulos escolhidos; dispara push por módulo novo.
  Future<UsuarioModel> aprovarCadastroPendenteComModulos(
    UsuarioModel usuario, {
    required Set<String> modulosIds,
  }) async {
    if (usuario.id == null || usuario.id!.isEmpty) {
      throw Exception('ID do usuário é obrigatório');
    }
    final validos =
        modulosIds.where((m) => ModuloSistema.todosModulosPortal.contains(m)).toSet();
    final jaLiberados = Set<String>.from(usuario.modulosLiberados);
    final novo = await updateUsuario(
      usuario.comCadastroUsuarioAprovadoComModulos(validos),
    );
    for (final m in validos) {
      if (!jaLiberados.contains(m)) {
        _dispararWebPushModuloAprovado(
          moduloId: m,
          usuarioAlvoId: usuario.id!,
        );
      }
    }
    return novo;
  }

  /// Aprova acesso ao módulo: retira de [modulos_solicitados] e inclui em [modulos_liberados].
  Future<UsuarioModel> aprovarAcessoModulo({
    required UsuarioModel usuario,
    required String moduloId,
  }) async {
    if (usuario.id == null) {
      throw Exception('ID do usuário é obrigatório');
    }
    final libs = List<String>.from(usuario.modulosLiberados);
    final sols = List<String>.from(usuario.modulosSolicitados);
    sols.remove(moduloId);
    if (!libs.contains(moduloId)) libs.add(moduloId);
    final novo = await updateUsuario(
      usuario.copyWith(modulosLiberados: libs, modulosSolicitados: sols),
    );
    _dispararWebPushModuloAprovado(
      moduloId: moduloId,
      usuarioAlvoId: usuario.id!,
    );
    return novo;
  }

  /// Usuários aprovados com aniversário no mês de [referencia] (ordenados por dia).
  Future<List<UsuarioModel>> getAniversariantesDoMes(
      {DateTime? referencia}) async {
    final ref = referencia ?? DateTime.now();
    final mes = ref.month;
    final response =
        await _supabase.from(_tableName).select().not('nascimento', 'is', null);
    final list = (response as List<dynamic>)
        .map((e) => UsuarioModel.fromJson(Map<String, dynamic>.from(e as Map)))
        .where((u) {
      final n = u.nascimento;
      if (n == null || n.month != mes) return false;
      if (u.isPendenteAprovacao) return false;
      return true;
    }).toList();
    list.sort((a, b) {
      final da = a.nascimento!.day.compareTo(b.nascimento!.day);
      if (da != 0) return da;
      return a.nome.toLowerCase().compareTo(b.nome.toLowerCase());
    });
    return list;
  }
}

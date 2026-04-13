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
          return n.contains(f) || d.contains(f) || c.contains(f) || e.contains(f);
        })
        .take(limite)
        .toList()
      ..sort((a, b) => a.nome.compareTo(b.nome));
  }

  Future<void> _verificarDuplicidade(UsuarioModel usuario) async {
    // Verifica email
    if (usuario.email != null && usuario.email!.trim().isNotEmpty) {
      final query = _supabase
          .from(_tableName)
          .select('id')
          .eq('email', usuario.email!.trim());
      final result =
          usuario.id != null ? await query.neq('id', usuario.id!) : await query;
      if ((result as List).isNotEmpty) {
        throw Exception('Já existe um usuário cadastrado com este e-mail.');
      }
    }

    // Verifica matricula
    if (usuario.matricula != null && usuario.matricula!.trim().isNotEmpty) {
      final query = _supabase
          .from(_tableName)
          .select('id')
          .eq('matricula', usuario.matricula!.trim());
      final result =
          usuario.id != null ? await query.neq('id', usuario.id!) : await query;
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
      final result =
          usuario.id != null ? await query.neq('id', usuario.id!) : await query;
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
    await _verificarDuplicidade(usuarioFormatado);

    final response = await _supabase
        .from(_tableName)
        .insert(usuarioFormatado.toJson())
        .select()
        .single();
    return UsuarioModel.fromJson(response);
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
    final response = await _supabase.from(_tableName).select().inFilter('id', list);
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

  /// Usuários com pedido de adesão pendente a um módulo SES-MT (filtro no cliente).
  Future<List<UsuarioModel>> getUsuariosPendentesModulo(String moduloId) async {
    final todos = await getUsuarios();
    return todos
        .where((u) => u.modulosSolicitados.contains(moduloId))
        .toList()
      ..sort((a, b) => a.nome.compareTo(b.nome));
  }

  /// Pedido de adesão a um módulo SES-MT (portal / Meus dados). Idempotente.
  Future<UsuarioModel> solicitarAcessoModuloSes({
    required UsuarioModel usuario,
    required String moduloId,
  }) async {
    if (!ModuloSistema.modulosSolicitaveisCadastro.contains(moduloId)) {
      throw Exception('Solicitação não disponível para este módulo pelo portal.');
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

  /// Conta pares usuário×módulo SES com pedido pendente (solicitado e ainda não liberado).
  Future<({int projetos, int juridica, int pessoas})>
      getResumoSolicitacoesPendentesModulosSes() async {
    final todos = await getUsuarios();
    var projetos = 0;
    var juridica = 0;
    var pessoas = 0;
    for (final u in todos) {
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
    }
    return (projetos: projetos, juridica: juridica, pessoas: pessoas);
  }

  /// Aprova acesso ao módulo SES-MT: retira de [modulos_solicitados] e inclui em [modulos_liberados].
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
  Future<List<UsuarioModel>> getAniversariantesDoMes({DateTime? referencia}) async {
    final ref = referencia ?? DateTime.now();
    final mes = ref.month;
    final response = await _supabase
        .from(_tableName)
        .select()
        .not('nascimento', 'is', null);
    final list = (response as List<dynamic>)
        .map((e) => UsuarioModel.fromJson(Map<String, dynamic>.from(e as Map)))
        .where((u) {
          final n = u.nascimento;
          if (n == null || n.month != mes) return false;
          if (u.isPendenteAprovacao) return false;
          return true;
        })
        .toList();
    list.sort((a, b) {
      final da = a.nascimento!.day.compareTo(b.nascimento!.day);
      if (da != 0) return da;
      return a.nome.toLowerCase().compareTo(b.nome.toLowerCase());
    });
    return list;
  }
}

import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/catmed_model.dart';
import '../models/catmed_opcao_model.dart';

class CatmedRepository {
  final _supabase = Supabase.instance.client;

  /// Select com joins das classificações externas (após script catmed_classificacoes_externas.sql).
  static const String _selectMedicamentosComClassificacoes = '''
codigo_siag, descritivo_tecnico, unidade, exemplos, embalagem, cap, tipo, cb, ce, pe, hosp, ex,
codigo_atc, atc, obs, status, data_atualizacao,
conservacao_id, atencao_especial_id, classe_terapeutica_id,
catmed_opcoes_conservacao!conservacao_id(id, nome),
catmed_opcoes_atencao_especial!atencao_especial_id(id, nome),
catmed_opcoes_classe_terapeutica!classe_terapeutica_id(id, nome)
''';

  /// Banco ainda sem colunas/embeds de classificação.
  static const String _selectMedicamentosLegado = '''
codigo_siag, descritivo_tecnico, unidade, exemplos, embalagem, cap, tipo, cb, ce, pe, hosp, ex,
codigo_atc, atc, obs, status, data_atualizacao
''';

  Future<List<CatmedModel>> getMedicamentos({
    String? termoBusca,
    String? statusFiltro,
    int limite = 50,
    int offset = 0,
  }) async {
    try {
      return await _fetchMedicamentos(
        select: _selectMedicamentosComClassificacoes,
        termoBusca: termoBusca,
        statusFiltro: statusFiltro,
        limite: limite,
        offset: offset,
      );
    } catch (_) {
      return _fetchMedicamentos(
        select: _selectMedicamentosLegado,
        termoBusca: termoBusca,
        statusFiltro: statusFiltro,
        limite: limite,
        offset: offset,
      );
    }
  }

  Future<List<CatmedModel>> _fetchMedicamentos({
    required String select,
    String? termoBusca,
    String? statusFiltro,
    required int limite,
    required int offset,
  }) async {
    var query = _supabase.from('catmed_medicamentos').select(select);

    if (statusFiltro != null && statusFiltro.isNotEmpty && statusFiltro != 'Todos') {
      query = query.eq('status', statusFiltro.toLowerCase());
    }

    if (termoBusca != null && termoBusca.trim().isNotEmpty) {
      final termos = termoBusca.trim().split(RegExp(r'\s+'));
      for (final t in termos) {
        query = query.or('codigo_siag.ilike.%$t%,descritivo_tecnico.ilike.%$t%,exemplos.ilike.%$t%');
      }
    }

    final response = await query
        .order('descritivo_tecnico', ascending: true)
        .range(offset, offset + limite - 1);

    return (response as List).map((json) => CatmedModel.fromJson(Map<String, dynamic>.from(json as Map))).toList();
  }

  /// Recarrega um medicamento com classificações (após salvar no modal).
  Future<CatmedModel?> getMedicamentoPorCodigo(String codigoSiag) async {
    try {
      final row = await _supabase
          .from('catmed_medicamentos')
          .select(_selectMedicamentosComClassificacoes)
          .eq('codigo_siag', codigoSiag)
          .maybeSingle();
      if (row == null) return null;
      return CatmedModel.fromJson(Map<String, dynamic>.from(row));
    } catch (_) {
      final row = await _supabase
          .from('catmed_medicamentos')
          .select(_selectMedicamentosLegado)
          .eq('codigo_siag', codigoSiag)
          .maybeSingle();
      if (row == null) return null;
      return CatmedModel.fromJson(Map<String, dynamic>.from(row));
    }
  }

  /// Indica se o Supabase já tem tabelas/colunas de classificação (para UI do modal).
  Future<bool> classificacoesExternasDisponivel() async {
    try {
      await _supabase.from('catmed_opcoes_conservacao').select('id').limit(1);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Total de medicamentos (para KPI do dashboard).
  Future<int> getCount() async {
    final res = await _supabase.from('catmed_medicamentos').select('codigo_siag');
    return (res as List).length;
  }

  Future<List<CatmedOpcaoModel>> listOpcoesConservacao() async {
    final res = await _supabase.from('catmed_opcoes_conservacao').select().order('nome', ascending: true);
    return (res as List).map((e) => CatmedOpcaoModel.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  Future<List<CatmedOpcaoModel>> listOpcoesAtencaoEspecial() async {
    final res = await _supabase.from('catmed_opcoes_atencao_especial').select().order('nome', ascending: true);
    return (res as List).map((e) => CatmedOpcaoModel.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  Future<List<CatmedOpcaoModel>> listOpcoesClasseTerapeutica() async {
    final res = await _supabase.from('catmed_opcoes_classe_terapeutica').select().order('nome', ascending: true);
    return (res as List).map((e) => CatmedOpcaoModel.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  Future<CatmedOpcaoModel> _inserirOuObterOpcao({
    required String tabela,
    required String nome,
  }) async {
    final t = nome.trim();
    if (t.isEmpty) throw ArgumentError('Nome da opção não pode ser vazio.');
    final norm = t.toLowerCase();
    final existente = await _supabase.from(tabela).select().eq('nome_normalizado', norm).maybeSingle();
    if (existente != null) {
      return CatmedOpcaoModel.fromJson(Map<String, dynamic>.from(existente));
    }
    try {
      final row = await _supabase.from(tabela).insert({'nome': t}).select().single();
      return CatmedOpcaoModel.fromJson(Map<String, dynamic>.from(row));
    } catch (_) {
      final again = await _supabase.from(tabela).select().eq('nome_normalizado', norm).maybeSingle();
      if (again != null) return CatmedOpcaoModel.fromJson(Map<String, dynamic>.from(again));
      rethrow;
    }
  }

  Future<CatmedOpcaoModel> inserirOpcaoConservacao(String nome) =>
      _inserirOuObterOpcao(tabela: 'catmed_opcoes_conservacao', nome: nome);

  Future<CatmedOpcaoModel> inserirOpcaoAtencaoEspecial(String nome) =>
      _inserirOuObterOpcao(tabela: 'catmed_opcoes_atencao_especial', nome: nome);

  Future<CatmedOpcaoModel> inserirOpcaoClasseTerapeutica(String nome) =>
      _inserirOuObterOpcao(tabela: 'catmed_opcoes_classe_terapeutica', nome: nome);

  /// Atualiza os três vínculos de classificação externa (passe sempre os valores atuais para não zerar colunas).
  Future<void> atualizarClassificacoesMedicamento(
    String codigoSiag, {
    required String? conservacaoId,
    required String? atencaoEspecialId,
    required String? classeTerapeuticaId,
  }) async {
    await _supabase.from('catmed_medicamentos').update({
      'conservacao_id': conservacaoId,
      'atencao_especial_id': atencaoEspecialId,
      'classe_terapeutica_id': classeTerapeuticaId,
      'data_atualizacao': DateTime.now().toUtc().toIso8601String(),
    }).eq('codigo_siag', codigoSiag);
  }
}

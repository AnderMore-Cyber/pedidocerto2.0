import 'package:supabase_flutter/supabase_flutter.dart';

import '../../audit/services/audit_log_service.dart';
import '../ata_credor_catalogo.dart';
import '../models/ata_credor_item_model.dart';
import '../models/ata_credor_model.dart';
import '../models/ata_model.dart';

class AtaRepository {
  final _supabase = Supabase.instance.client;

  Future<List<AtaModel>> getAtas() async {
    final response = await _supabase
        .from('atas')
        .select()
        .order('created_at', ascending: false);
    return (response as List)
        .map((e) => AtaModel.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<AtaModel?> getAtaById(String id) async {
    try {
      final response =
          await _supabase.from('atas').select().eq('id', id).single();
      return AtaModel.fromJson(Map<String, dynamic>.from(response));
    } catch (_) {
      return null;
    }
  }

  /// Salva ata manual (cabeçalho + um credor, sem itens). Retorna (ata, credorId) para depois adicionar itens.
  Future<({AtaModel ata, String credorId})> saveAtaManual({
    required AtaModel ata,
    required AtaCredorModel credor,
  }) async {
    final ataJson = ata.toJson();
    ataJson.remove('id');
    final ataResponse =
        await _supabase.from('atas').insert(ataJson).select().single();
    final ataInserida =
        AtaModel.fromJson(Map<String, dynamic>.from(ataResponse));
    final ataId = ataInserida.id!;

    final credorComAtaId = AtaCredorModel(
      ataId: ataId,
      fornecedorId: credor.fornecedorId,
      representanteId: credor.representanteId,
      cnpj: credor.cnpj,
      razaoSocial: credor.razaoSocial,
      nomeFantasia: credor.nomeFantasia,
      endereco: credor.endereco,
      contato: credor.contato,
      situacao: credor.situacao,
      representanteNome: credor.representanteNome,
      representanteCpf: credor.representanteCpf,
      representanteRg: credor.representanteRg,
      representanteContato: credor.representanteContato,
      representanteEmail: credor.representanteEmail,
    );
    final credorResponse = await _supabase
        .from('ata_credores')
        .insert(credorComAtaId.toJson())
        .select()
        .single();
    final credorInserido =
        AtaCredorModel.fromJson(Map<String, dynamic>.from(credorResponse));
    try {
      await AuditLogService.logCreate(
        entityName: 'atas',
        entityId: ataInserida.id,
        newValue: ataInserida.toJson(),
      );
    } catch (_) {}
    return (ata: ataInserida, credorId: credorInserido.id!);
  }

  /// Salva só o cabeçalho da ata e um credor interno de catálogo (itens sem fornecedor até vincular).
  Future<({AtaModel ata, String credorCatalogoId})>
      saveAtaCabecalhoComCatalogoInterno(AtaModel ata) async {
    final ataJson = ata.toJson()..remove('id');
    final ataResponse =
        await _supabase.from('atas').insert(ataJson).select().single();
    final ataInserida =
        AtaModel.fromJson(Map<String, dynamic>.from(ataResponse));
    final credorCatalogo = AtaCredorModel(
      ataId: ataInserida.id!,
      razaoSocial: kRazaoSocialCredorCatalogo,
      cnpj: null,
      fornecedorId: null,
      representanteId: null,
    );
    final credorResponse = await _supabase
        .from('ata_credores')
        .insert(credorCatalogo.toJson())
        .select()
        .single();
    final credorInserido =
        AtaCredorModel.fromJson(Map<String, dynamic>.from(credorResponse));
    try {
      await AuditLogService.logCreate(
        entityName: 'atas',
        entityId: ataInserida.id,
        newValue: ataInserida.toJson(),
      );
    } catch (_) {}
    return (ata: ataInserida, credorCatalogoId: credorInserido.id!);
  }

  /// Move itens de um credor para outro na mesma ata (ex.: catálogo → fornecedor).
  Future<void> moverItensParaOutroCredor({
    required String ataId,
    required String credorOrigemId,
    required String credorDestinoId,
    required List<String> idsItens,
  }) async {
    if (idsItens.isEmpty) return;
    final origem = await _supabase
        .from('ata_credores')
        .select('id, ata_id')
        .eq('id', credorOrigemId)
        .maybeSingle();
    final destino = await _supabase
        .from('ata_credores')
        .select('id, ata_id')
        .eq('id', credorDestinoId)
        .maybeSingle();
    if (origem == null || destino == null) {
      throw Exception('Credor não encontrado.');
    }
    if (origem['ata_id'] != ataId || destino['ata_id'] != ataId) {
      throw Exception('Os credores devem pertencer à mesma ata.');
    }
    final destItens = await _supabase
        .from('ata_credor_itens')
        .select('id, numero_item')
        .eq('ata_credor_id', credorDestinoId) as List;
    final numerosDest = <int>{};
    for (final d in destItens) {
      final m = d as Map;
      final n = m['numero_item'];
      final v = n is int ? n : int.tryParse(n?.toString() ?? '') ?? 0;
      if (v > 0) numerosDest.add(v);
    }
    for (final itemId in idsItens) {
      final row = await _supabase
          .from('ata_credor_itens')
          .select('id, numero_item')
          .eq('id', itemId)
          .eq('ata_credor_id', credorOrigemId)
          .maybeSingle();
      if (row == null) {
        throw Exception('Item não encontrado no credor de origem.');
      }
      final n = row['numero_item'];
      final numItem = n is int ? n : int.tryParse(n?.toString() ?? '') ?? 0;
      if (numItem > 0 && numerosDest.contains(numItem)) {
        throw Exception(
            'Já existe item nº $numItem no fornecedor de destino. Ajuste os números antes de vincular.');
      }
      if (numItem > 0) numerosDest.add(numItem);
    }
    for (final itemId in idsItens) {
      await _supabase
          .from('ata_credor_itens')
          .update({'ata_credor_id': credorDestinoId}).eq('id', itemId);
    }
  }

  /// Adiciona um credor (fornecedor) a uma ata já existente. Não verifica duplicidade aqui (validar CNPJ na UI).
  Future<String> addCredorToAta({required String ataId, required AtaCredorModel credor}) async {
    final json = credor.toJson()..remove('id');
    json['ata_id'] = ataId;
    final credorResponse = await _supabase
        .from('ata_credores')
        .insert(json)
        .select()
        .single();
    final credorInserido = AtaCredorModel.fromJson(Map<String, dynamic>.from(credorResponse));
    return credorInserido.id!;
  }

  /// Salva sub-ata (ata + um credor + itens). Pode haver várias atas com mesmo número (um por credor).
  Future<AtaModel> saveAtaCompleta({
    required AtaModel ata,
    required List<Map<String, dynamic>> credoresEItens,
  }) async {
    final ataJson = ata.toJson();
    ataJson.remove('id');
    final ataResponse =
        await _supabase.from('atas').insert(ataJson).select().single();
    final ataInserida =
        AtaModel.fromJson(Map<String, dynamic>.from(ataResponse));
    final ataId = ataInserida.id!;

    for (final credorMap in credoresEItens) {
      final cnpj = credorMap['cnpj']?.toString();
      final razaoSocial = credorMap['razaoSocial']?.toString();
      final itens = credorMap['itens'] as List<dynamic>? ?? [];
      final credor = AtaCredorModel(
        ataId: ataId,
        cnpj: cnpj,
        razaoSocial: razaoSocial,
        nomeFantasia: credorMap['nomeFantasia']?.toString(),
        endereco: credorMap['endereco']?.toString(),
        contato: credorMap['contato']?.toString(),
        situacao: credorMap['situacao']?.toString(),
        representanteNome: credorMap['representanteNome']?.toString(),
        representanteCpf: credorMap['representanteCpf']?.toString(),
        representanteRg: credorMap['representanteRg']?.toString(),
        representanteContato: credorMap['representanteContato']?.toString(),
        representanteEmail: credorMap['representanteEmail']?.toString(),
      );
      final credorResponse = await _supabase
          .from('ata_credores')
          .insert(credor.toJson())
          .select()
          .single();
      final credorInserido =
          AtaCredorModel.fromJson(Map<String, dynamic>.from(credorResponse));
      final credorId = credorInserido.id!;

      for (final itemMap in itens) {
        final item = AtaCredorItemModel(
          ataCredorId: credorId,
          numeroItem: itemMap['numeroItem'] is int
              ? itemMap['numeroItem'] as int
              : int.tryParse(itemMap['numeroItem']?.toString() ?? '0') ?? 0,
          descricao: itemMap['descricao']?.toString(),
          quantidade: (itemMap['quantidade'] as num?)?.toDouble() ?? 0,
          valorUnitario: (itemMap['valorUnitario'] as num?)?.toDouble() ?? 0,
          valorTotal: (itemMap['valorTotal'] as num?)?.toDouble() ?? 0,
          codigoItemPadrao: itemMap['codigoItemPadrao']?.toString(),
          tipoItemPadrao: itemMap['tipoItemPadrao']?.toString(),
          descricaoItemPadrao: itemMap['descricaoItemPadrao']?.toString(),
          nomeItem: itemMap['nomeItem']?.toString(),
          catmedConservacaoLabel: itemMap['catmedConservacaoLabel']?.toString(),
          catmedAtencaoEspecialLabel: itemMap['catmedAtencaoEspecialLabel']?.toString(),
          catmedClasseTerapeuticaLabel: itemMap['catmedClasseTerapeuticaLabel']?.toString(),
        );
        await _supabase.from('ata_credor_itens').insert(item.toJson());
      }
    }

    return ataInserida;
  }

  /// Credores de uma ata com seus itens (para exibição).
  Future<List<Map<String, dynamic>>> getCredoresComItens(String ataId) async {
    final credores = await _supabase
        .from('ata_credores')
        .select()
        .eq('ata_id', ataId) as List;
    final result = <Map<String, dynamic>>[];
    for (final c in credores) {
      final credorMap = Map<String, dynamic>.from(c as Map);
      final credorId = credorMap['id'] as String?;
      if (credorId == null) continue;
      final itensResponse = await _supabase
          .from('ata_credor_itens')
          .select()
          .eq('ata_credor_id', credorId) as List;
      final itens = itensResponse
          .map((e) =>
              AtaCredorItemModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      result.add({
        'id': credorId,
        'cnpj': credorMap['cnpj'],
        'razaoSocial': credorMap['razao_social'],
        'nomeFantasia': credorMap['nome_fantasia'],
        'endereco': credorMap['endereco'],
        'contato': credorMap['contato'],
        'situacao': credorMap['situacao'],
        'representanteNome': credorMap['representante_nome'],
        'representanteCpf': credorMap['representante_cpf'],
        'representanteRg': credorMap['representante_rg'],
        'representanteContato': credorMap['representante_contato'],
        'representanteEmail': credorMap['representante_email'],
        'itens': itens
            .map((i) => {
                  'id': i.id,
                  'ataCredorId': i.ataCredorId,
                  'numeroItem': i.numeroItem,
                  'descricao': i.descricao ?? i.nomeItem,
                  'nomeItem': i.nomeItem,
                  'especificacao': i.especificacao,
                  'quantidade': i.quantidade,
                  'valorUnitario': i.valorUnitario,
                  'valorTotal': i.valorTotal,
                  'codigoItemPadrao': i.codigoItemPadrao,
                  'tipoItemPadrao': i.tipoItemPadrao,
                  'descricaoItemPadrao': i.descricaoItemPadrao,
                  'marcaFabricanteId': i.marcaFabricanteId,
                  'unidadeMedidaId': i.unidadeMedidaId,
                  'usuarioCadastrouNome': i.usuarioCadastrouNome,
                  'usuarioCadastrouMatricula': i.usuarioCadastrouMatricula,
                  'createdAt': i.createdAt?.toIso8601String(),
                  'catmedConservacaoLabel': i.catmedConservacaoLabel,
                  'catmedAtencaoEspecialLabel': i.catmedAtencaoEspecialLabel,
                  'catmedClasseTerapeuticaLabel': i.catmedClasseTerapeuticaLabel,
                })
            .toList(),
      });
    }
    return result;
  }

  /// Atualiza apenas o cabeçalho da ata (tabela atas).
  Future<void> updateAta(AtaModel ata) async {
    if (ata.id == null) return;
    final oldAta = await getAtaById(ata.id!);
    final json = ata.toJson();
    json.remove('id');
    json.remove('created_at');
    await _supabase.from('atas').update(json).eq('id', ata.id!);
    try {
      await AuditLogService.logUpdate(
        entityName: 'atas',
        entityId: ata.id,
        oldValue: oldAta?.toJson(),
        newValue: ata.toJson(),
      );
    } catch (_) {}
  }

  /// Remove um credor da ata (e todos os itens dele). Não remove a ata.
  Future<void> deleteCredor(String credorId) async {
    await _supabase.from('ata_credor_itens').delete().eq('ata_credor_id', credorId);
    await _supabase.from('ata_credores').delete().eq('id', credorId);
  }

  /// Retorna valor total e quantidade de credores por ata (para lista e regra de exclusão).
  Future<Map<String, ({double total, int credores})>> getTotaisECredoresPorAta() async {
    final credores = await _supabase.from('ata_credores').select('id, ata_id') as List;
    final credorParaAta = <String, String>{};
    final credoresPorAta = <String, int>{};
    for (final c in credores) {
      final m = c as Map;
      final id = m['id'] as String?;
      final ataId = m['ata_id'] as String?;
      if (id != null && ataId != null) {
        credorParaAta[id] = ataId;
        credoresPorAta[ataId] = (credoresPorAta[ataId] ?? 0) + 1;
      }
    }
    if (credorParaAta.isEmpty) return {};
    final itens = await _supabase
        .from('ata_credor_itens')
        .select('ata_credor_id, valor_total') as List;
    final totais = <String, double>{};
    for (final i in itens) {
      final m = i as Map;
      final credorId = m['ata_credor_id'] as String?;
      final ataId = credorId != null ? credorParaAta[credorId] : null;
      if (ataId == null) continue;
      final valor = (m['valor_total'] as num?)?.toDouble() ?? 0.0;
      totais[ataId] = (totais[ataId] ?? 0) + valor;
    }
    return Map.fromEntries(
      credoresPorAta.keys.map((ataId) => MapEntry(ataId, (total: totais[ataId] ?? 0, credores: credoresPorAta[ataId] ?? 0))),
    );
  }

  /// Remove um item de ata_credor_itens.
  Future<void> deleteItem(String itemId) async {
    await _supabase.from('ata_credor_itens').delete().eq('id', itemId);
  }

  /// Atualiza um item em ata_credor_itens (o item deve ter id).
  Future<void> updateItem(AtaCredorItemModel item) async {
    if (item.id == null) return;
    final json = item.toJson();
    json.remove('id');
    json.remove('ata_credor_id'); // não alterar o vínculo
    await _supabase.from('ata_credor_itens').update(json).eq('id', item.id!);
  }

  Future<void> deleteAta(String id) async {
    final oldAta = await getAtaById(id);
    final credoresRows =
        await _supabase.from('ata_credores').select().eq('ata_id', id) as List;
    final itensRows = <Map<String, dynamic>>[];
    for (final c in credoresRows) {
      final credorId = (c as Map)['id'] as String?;
      if (credorId != null) {
        final itens =
            await _supabase.from('ata_credor_itens').select().eq('ata_credor_id', credorId) as List;
        for (final i in itens) {
          itensRows.add(Map<String, dynamic>.from(i as Map));
        }
      }
    }
    for (final c in credoresRows) {
      final credorId = (c as Map)['id'] as String?;
      if (credorId != null) {
        await _supabase.from('ata_credor_itens').delete().eq('ata_credor_id', credorId);
      }
    }
    await _supabase.from('ata_credores').delete().eq('ata_id', id);
    await _supabase.from('atas').delete().eq('id', id);
    try {
      final oldValue = oldAta != null
          ? (Map<String, dynamic>.from(oldAta.toJson())
            ..['_related'] = {
              'ata_credores': credoresRows.map((e) => Map<String, dynamic>.from(e as Map)).toList(),
              'ata_credor_itens': itensRows,
            })
          : null;
      await AuditLogService.logDelete(
        entityName: 'atas',
        entityId: id,
        oldValue: oldValue,
      );
    } catch (_) {}
  }

  /// Adiciona itens à ata (com detalhamento: nome, especificação, marca, unidade, valores).
  Future<void> adicionarItensAta(String ataCredorId, List<AtaCredorItemModel> itens) async {
    for (final item in itens) {
      final json = item.toJson();
      json.remove('id');
      json['ata_credor_id'] = ataCredorId;
      await _supabase.from('ata_credor_itens').insert(json);
    }
  }

  /// Números de item já usados nesta ata (todos os fornecedores).
  /// [excludeItemId] / [excludeItemIds] ignoram itens (ex.: ao mover ou editar em lote).
  Future<Set<int>> getNumerosItemUsadosNaAta(
    String ataId, {
    String? excludeItemId,
    Set<String>? excludeItemIds,
  }) async {
    final credores =
        await _supabase.from('ata_credores').select('id').eq('ata_id', ataId) as List;
    if (credores.isEmpty) return {};
    final credorIds = credores
        .map((e) => (e as Map)['id'] as String?)
        .whereType<String>()
        .toList();
    if (credorIds.isEmpty) return {};
    final itens = await _supabase
        .from('ata_credor_itens')
        .select('id, numero_item')
        .inFilter('ata_credor_id', credorIds) as List;
    final exclude = <String>{};
    if (excludeItemId != null) exclude.add(excludeItemId);
    if (excludeItemIds != null) exclude.addAll(excludeItemIds);
    final used = <int>{};
    for (final i in itens) {
      final m = i as Map;
      final id = m['id'] as String?;
      if (id != null && exclude.contains(id)) continue;
      final n = m['numero_item'];
      final v = n is int ? n : int.tryParse(n?.toString() ?? '') ?? 0;
      if (v > 0) used.add(v);
    }
    return used;
  }

  /// Atualiza o item completo, incluindo `ata_credor_id` (ex.: mover para outro fornecedor).
  Future<void> atualizarItemAtaCredorCompleto(AtaCredorItemModel item) async {
    if (item.id == null) return;
    final json = item.toJson();
    json.remove('id');
    json.remove('created_at');
    await _supabase.from('ata_credor_itens').update(json).eq('id', item.id!);
  }
}

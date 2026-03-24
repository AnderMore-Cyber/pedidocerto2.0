import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/ata_uso_metricas.dart';
import '../models/ordem_fornecimento_model.dart';
import '../models/recebimento_estoque_model.dart';
import '../services/arp_of_regras_service.dart';

class OrdemFornecimentoRepository {
  final _supabase = Supabase.instance.client;

  /// Contagem total de OFs (para KPI da visão geral). Retorna 0 se a tabela não existir ou em erro de rede.
  Future<int> countOrdensTotal() async {
    try {
      final rows = await _supabase.from('ordens_fornecimento').select('id');
      return (rows as List).length;
    } catch (_) {
      return 0;
    }
  }

  Future<List<OrdemFornecimentoModel>> getOrdensPorAta(String ataId) async {
    final rows = await _supabase
        .from('ordens_fornecimento')
        .select()
        .eq('id_ata_vinculada', ataId)
        .order('data_emissao', ascending: false) as List;

    final out = <OrdemFornecimentoModel>[];
    for (final row in rows) {
      final map = Map<String, dynamic>.from(row as Map);
      final ofId = map['id'] as String?;
      final itensRows = ofId == null
          ? <dynamic>[]
          : await _supabase
              .from('ordens_fornecimento_itens')
              .select()
              .eq('id_ordem_fornecimento', ofId) as List;
      map['itens_of'] = itensRows;
      out.add(OrdemFornecimentoModel.fromJson(map));
    }
    return out;
  }

  /// Agrega valores de OF por credor e no total da ata (para % de uso acompanhável).
  Future<AtaUsoMetricas> getMetricasUsoAta(String ataId) async {
    try {
      final ordens = await getOrdensPorAta(ataId);
      final idsProduto = <String>{};
      for (final o in ordens) {
        if (o.status == StatusOrdemFornecimento.cancelada) continue;
        for (final i in o.itens) {
          if (i.idProdutoAta.isNotEmpty) idsProduto.add(i.idProdutoAta);
        }
      }
      final mapProdutoCredor = await _mapProdutoAtaParaCredor(idsProduto);

      var totalComp = 0.0;
      var totalRec = 0.0;
      final compPorCredor = <String, double>{};
      final recPorCredor = <String, double>{};

      for (final o in ordens) {
        if (o.status == StatusOrdemFornecimento.cancelada) continue;
        for (final i in o.itens) {
          final credorId = mapProdutoCredor[i.idProdutoAta];
          if (credorId == null) continue;
          final vComp = i.quantidadeSolicitada * i.valorUnitarioAta;
          final vRec = i.quantidadeRecebida * i.valorUnitarioAta;
          totalComp += vComp;
          totalRec += vRec;
          compPorCredor[credorId] = (compPorCredor[credorId] ?? 0) + vComp;
          recPorCredor[credorId] = (recPorCredor[credorId] ?? 0) + vRec;
        }
      }

      return AtaUsoMetricas(
        valorComprometidoTotal: totalComp,
        valorRecebidoTotal: totalRec,
        valorComprometidoPorCredor: compPorCredor,
        valorRecebidoPorCredor: recPorCredor,
      );
    } catch (_) {
      return AtaUsoMetricas.empty;
    }
  }

  Future<Map<String, String>> _mapProdutoAtaParaCredor(Set<String> idsProduto) async {
    if (idsProduto.isEmpty) return {};
    final rows = await _supabase
        .from('ata_credor_itens')
        .select('id, ata_credor_id')
        .inFilter('id', idsProduto.toList()) as List;
    final out = <String, String>{};
    for (final r in rows) {
      final m = Map<String, dynamic>.from(r as Map);
      final id = m['id'] as String?;
      final cid = m['ata_credor_id'] as String?;
      if (id != null && cid != null) out[id] = cid;
    }
    return out;
  }

  /// Para filtrar recebimento por credor: produto ata → credor da ata.
  Future<Map<String, String>> mapProdutoAtaParaCredor(Set<String> idsProduto) =>
      _mapProdutoAtaParaCredor(idsProduto);

  Future<Map<String, double>> getQuantidadeJaEntreguePorProdutoAta(
      String ataId) async {
    final ordens = await getOrdensPorAta(ataId);
    final acumulado = <String, double>{};
    for (final of in ordens) {
      if (of.status == StatusOrdemFornecimento.cancelada) continue;
      for (final item in of.itens) {
        acumulado[item.idProdutoAta] =
            (acumulado[item.idProdutoAta] ?? 0) + item.quantidadeRecebida;
      }
    }
    return acumulado;
  }

  Future<String> criarOrdem(OrdemFornecimentoModel ordem) async {
    final header = ordem.toJson()
      ..remove('id')
      ..remove('itens_of');
    final inserted = await _supabase
        .from('ordens_fornecimento')
        .insert(header)
        .select()
        .single();
    final ofId = inserted['id'] as String;

    for (final item in ordem.itens) {
      final json = item.toJson()
        ..remove('id')
        ..['id_ordem_fornecimento'] = ofId;
      await _supabase.from('ordens_fornecimento_itens').insert(json);
    }
    return ofId;
  }

  Future<void> registrarRecebimentoItem({
    required OrdemFornecimentoModel ordem,
    required OrdemFornecimentoItemModel item,
    required double quantidadeNf,
    required ConversaoUnidadeMedidaModel conversao,
    required String numeroLote,
    required DateTime dataValidade,
    DateTime? dataFabricacao,
    String? fabricante,
  }) async {
    final qtdConvertida = ArpOfRegrasService.converterQuantidadeNf(
      quantidadeNf: quantidadeNf,
      conversao: conversao,
    );
    final divExcedente = ArpOfRegrasService.validarRecebimentoExcedente(
      quantidadeNfConvertida: qtdConvertida,
      itemOf: item,
    );
    if (divExcedente != null && divExcedente.bloqueante) {
      throw Exception(divExcedente.mensagem);
    }
    final divLote = ArpOfRegrasService.validarIntegridadeLote(
      numeroLote: numeroLote,
      dataValidade: dataValidade,
    );
    if (divLote != null && divLote.bloqueante) {
      throw Exception(divLote.mensagem);
    }
    if (item.id == null) {
      throw Exception('Item da OF sem identificador.');
    }

    final novaQtdRecebida = item.quantidadeRecebida + qtdConvertida;
    await _supabase.from('ordens_fornecimento_itens').update({
      'quantidade_recebida': novaQtdRecebida,
    }).eq('id', item.id!);

    final lote = LoteEstoqueModel(
      idOrdemFornecimentoItem: item.id!,
      numeroLote: numeroLote,
      dataFabricacao: dataFabricacao,
      dataValidade: dataValidade,
      fabricante: fabricante,
      quantidadeEntrada: qtdConvertida,
      status: ArpOfRegrasService.statusInicialLote(),
    );
    await _supabase.from('lotes_estoque').insert(lote.toJson()..remove('id'));

    await _atualizarStatusOrdem(ordem.id!);
  }

  Future<void> atestarLote({
    required String loteId,
    required bool aprovado,
    required String atestadoPor,
  }) async {
    await _supabase.from('lotes_estoque').update({
      'status_lote': aprovado
          ? StatusLoteEstoque.disponivel.dbValue
          : StatusLoteEstoque.reprovado.dbValue,
      'atestado_em': DateTime.now().toIso8601String(),
      'atestado_por': atestadoPor,
    }).eq('id', loteId);
  }

  Future<void> _atualizarStatusOrdem(String ordemId) async {
    final itens = await _supabase
        .from('ordens_fornecimento_itens')
        .select()
        .eq('id_ordem_fornecimento', ordemId) as List;
    if (itens.isEmpty) return;

    var somaSolicitada = 0.0;
    var somaRecebida = 0.0;
    for (final row in itens) {
      final m = row as Map;
      somaSolicitada += (m['quantidade_solicitada'] as num?)?.toDouble() ?? 0;
      somaRecebida += (m['quantidade_recebida'] as num?)?.toDouble() ?? 0;
    }

    final status = somaRecebida <= 0
        ? StatusOrdemFornecimento.enviada
        : (somaRecebida < somaSolicitada
            ? StatusOrdemFornecimento.recebidaParcial
            : StatusOrdemFornecimento.concluida);
    await _supabase
        .from('ordens_fornecimento')
        .update({'status_of': status.dbValue}).eq('id', ordemId);
  }
}

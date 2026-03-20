import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../modules/cnes/services/cnes_xlsx_parse.dart';
import '../../theme/pedido_certo_theme.dart';
import '../../widgets/constrained_content.dart';

/// Lotes menores para tabelas largas (evita timeout / limite de payload).
int _batchSizeForTable(String table) {
  if (table == 'cnes_estabelecimentos_novo') return 25;
  if (table == 'cnes_leitos') return 80;
  return 100;
}

/// Tela: upload de DADOS CNES.xlsx (sobrescreve tabelas). Apenas na Área de Administradores.
class CnesXlsxScreen extends StatefulWidget {
  const CnesXlsxScreen({super.key, this.onBack});

  final VoidCallback? onBack;

  @override
  State<CnesXlsxScreen> createState() => _CnesXlsxScreenState();
}

class _CnesXlsxScreenState extends State<CnesXlsxScreen> {
  final _supabase = Supabase.instance.client;
  bool _processando = false;
  bool _cancelar = false;
  double _progresso = 0.0;
  final List<String> _logs = [];

  void _log(String msg) {
    if (!mounted) return;
    setState(() {
      _logs.add('${DateTime.now().toIso8601String().substring(11, 19)} $msg');
      if (_logs.length > 200) _logs.removeAt(0);
    });
  }

  Future<void> _truncateTabelas() async {
    try {
      await _supabase.rpc('truncate_cnes_tabelas');
      _log('Tabelas CNES esvaziadas.');
    } catch (e) {
      _log('Truncar RPC falhou ($e). Apagando em lotes...');
      for (final table in cnesSheetToTable.values) {
        var deleted = 0;
        while (!_cancelar) {
          final res = await _supabase.from(table).select('id').limit(500);
          final list = res as List;
          if (list.isEmpty) break;
          final ids =
              list.map((e) => (e as Map)['id']).whereType<int>().toList();
          if (ids.isEmpty) break;
          await _supabase.from(table).delete().inFilter('id', ids);
          deleted += ids.length;
          if (deleted % 5000 == 0) _log('$table: removidos $deleted...');
        }
      }
    }
  }

  Future<void> _processarArquivo() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['xlsx'],
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;
      final bytes = result.files.first.bytes;
      if (bytes == null) {
        _log('Erro: arquivo sem bytes (tente de novo ou use arquivo menor).');
        return;
      }

      setState(() {
        _processando = true;
        _cancelar = false;
        _progresso = 0;
        _logs.clear();
      });
      _log(
          'Lendo planilha (pode levar 1–3 min em arquivo grande; na Web fica na mesma aba)...');

      final u8 = Uint8List.fromList(bytes);
      final parsed = await parseCnesXlsxAsync(u8);
      if (!mounted) return;

      if (parsed.isEmpty) {
        _log(
            'Erro: nenhuma aba CNES encontrada. Nomes exatos: ${cnesSheetColumns.keys.join(", ")}');
        setState(() => _processando = false);
        return;
      }
      for (final e in parsed.entries) {
        _log('${e.key}: ${e.value.length} linhas');
      }

      _log('Esvaziando tabelas...');
      await _truncateTabelas();
      if (!mounted || _cancelar) return;

      final sheetOrder = [
        'CNES_LEITOS',
        'CNES_ESTABELECIMENTOS_NOVO',
        'CNES_EQUIPAMENTOS_NOVO',
        'CNES_EQUIPESATENCAOBASICA_NOVO',
        'CNES_SERVICOCLASSIFICACAO_NOVO',
      ];

      int totalRows = 0;
      for (final name in sheetOrder) {
        totalRows += (parsed[name]?.length ?? 0);
      }
      if (totalRows == 0) {
        _log('Nenhuma linha de dados.');
        setState(() => _processando = false);
        return;
      }

      int doneRows = 0;
      for (final sheetName in sheetOrder) {
        if (_cancelar) break;
        final rows = parsed[sheetName];
        if (rows == null || rows.isEmpty) continue;
        final table = cnesSheetToTable[sheetName]!;
        final batch = _batchSizeForTable(table);
        int inserted = 0;
        int failed = 0;

        Future<void> insertChunk(List<Map<String, String>> chunk,
            {int depth = 0}) async {
          if (chunk.isEmpty) return;
          final payload =
              chunk.map((m) => Map<String, dynamic>.from(m)).toList();
          try {
            await _supabase.from(table).insert(payload);
            inserted += chunk.length;
          } catch (e) {
            if (chunk.length == 1) {
              failed++;
              _log('Linha rejeitada $table: $e');
              return;
            }
            if (depth > 12) {
              failed += chunk.length;
              _log('Lote $table (${chunk.length} linhas) falhou: $e');
              return;
            }
            final mid = chunk.length ~/ 2;
            await insertChunk(chunk.sublist(0, mid), depth: depth + 1);
            await insertChunk(chunk.sublist(mid), depth: depth + 1);
          }
        }

        for (var i = 0; i < rows.length; i += batch) {
          if (_cancelar) break;
          final end = i + batch > rows.length ? rows.length : i + batch;
          final chunk = rows.sublist(i, end);
          await insertChunk(chunk);
          doneRows += chunk.length;
          if (mounted) {
            setState(() => _progresso = doneRows / totalRows);
          }
          await Future.delayed(const Duration(milliseconds: 15));
        }
        _log('$table: inseridos ~$inserted (falhas: $failed)');
      }

      if (mounted && !_cancelar) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text(
                  'Importação CNES finalizada. Veja o log se houver falhas.')),
        );
      }
    } catch (e, st) {
      _log('Erro: $e');
      _log(st.toString().length > 500
          ? st.toString().substring(0, 500)
          : st.toString());
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _processando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        leading: widget.onBack != null
            ? IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: widget.onBack,
                tooltip: 'Voltar')
            : null,
        title: const Text('Atualização dados do CNES em XLSX'),
        backgroundColor: PedidoCertoTheme.white,
        foregroundColor: const Color(0xFF1F2937),
      ),
      body: ConstrainedContent(
        maxWidth: 700,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Arquivos grandes (100k+ linhas): no computador a leitura roda em segundo plano. '
                        'No navegador pode demorar vários minutos sem atualizar a tela — prefira rodar o app no Windows/Android.',
                        style: Theme.of(context)
                            .textTheme
                            .bodyMedium
                            ?.copyWith(color: Colors.orange.shade900),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Cada envio apaga e recarrega as 5 tabelas CNES. Todas as colunas são enviadas em cada linha.',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _processando ? null : _processarArquivo,
                      icon: _processando
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white),
                            )
                          : const Icon(Icons.upload_file),
                      label: Text(
                          _processando ? 'Importando...' : 'Selecionar .XLSX'),
                      style: FilledButton.styleFrom(
                        backgroundColor: PedidoCertoTheme.primaryBlue,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                    ),
                  ),
                  if (_processando) ...[
                    const SizedBox(width: 12),
                    OutlinedButton(
                      onPressed: () => setState(() => _cancelar = true),
                      child: const Text('Cancelar'),
                    ),
                  ],
                ],
              ),
              if (_processando) ...[
                const SizedBox(height: 12),
                LinearProgressIndicator(
                    value: _progresso > 0.01 ? _progresso : null),
                Text('${(_progresso * 100).toStringAsFixed(1)}%',
                    textAlign: TextAlign.end),
              ],
              if (_logs.isNotEmpty) ...[
                const SizedBox(height: 24),
                Text('Log', style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  constraints: const BoxConstraints(maxHeight: 400),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: _logs.length,
                    itemBuilder: (_, i) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: SelectableText(
                        _logs[i],
                        style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 11,
                            color: Colors.grey.shade800),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

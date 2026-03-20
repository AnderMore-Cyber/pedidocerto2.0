import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../modules/unidade_patrimonio/models/unidade_patrimonio_equipamento_model.dart';
import '../../modules/unidade_patrimonio/repositories/unidade_patrimonio_equipamento_repository.dart';
import '../../modules/unidade_patrimonio/services/patrimonio_lista_import_service.dart';

/// Lista consolidada + importação da planilha (todas as unidades por SIGLA/CNES).
class PatrimonioConsolidadoScreen extends StatefulWidget {
  const PatrimonioConsolidadoScreen({
    super.key,
    this.onBack,
    this.onImportConcluido,
  });

  final VoidCallback? onBack;
  final VoidCallback? onImportConcluido;

  @override
  State<PatrimonioConsolidadoScreen> createState() =>
      _PatrimonioConsolidadoScreenState();
}

class _PatrimonioConsolidadoScreenState extends State<PatrimonioConsolidadoScreen> {
  final _repo = UnidadePatrimonioEquipamentoRepository();
  final _importService = PatrimonioListaImportService();
  List<UnidadePatrimonioEquipamentoModel> _lista = [];
  bool _carregando = true;
  bool _importando = false;
  String _importStatus = '';
  String? _erro;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      final list = await _repo.getConsolidado();
      if (mounted) {
        setState(() {
          _lista = list;
          _carregando = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _erro = e.toString();
          _carregando = false;
        });
      }
    }
  }

  Future<void> _importarPlanilha() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['csv', 'xlsx', 'xls'],
      withData: true,
    );
    if (result == null || result.files.isEmpty) return;
    if (!mounted) return;
    final file = result.files.first;
    final bytes = file.bytes;
    if (bytes == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Não foi possível ler o arquivo.')));
      return;
    }
    final ext = file.extension ?? 'csv';
    setState(() {
      _importando = true;
      _importStatus = 'Iniciando...';
    });
    try {
      final r = await _importService.importar(
        bytes: bytes,
        extensao: ext,
        onLog: (_) {},
        onProgressStatus: (s) {
          if (mounted) setState(() => _importStatus = s);
        },
      );
      if (!mounted) return;
      setState(() {
        _importando = false;
        _importStatus = '';
      });
      widget.onImportConcluido?.call();
      await _carregar();
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Importação concluída'),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Inseridos: ${r.inseridos} · Ignorados (vazios): ${r.ignorados}'),
                if (r.erros.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text('Avisos:', style: Theme.of(context).textTheme.titleSmall),
                  ...r.erros.take(12).map((e) => Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(e, style: const TextStyle(fontSize: 12)),
                      )),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _importando = false;
        _importStatus = '';
      });
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: widget.onBack != null
            ? IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: widget.onBack,
              )
            : null,
        title: const Text('Patrimônio consolidado'),
        actions: [
          IconButton(
            icon: const Icon(Icons.upload_file),
            tooltip: 'Subir planilha (CSV/XLSX)',
            onPressed: _importando ? null : _importarPlanilha,
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _carregando || _importando ? null : _carregar,
          ),
        ],
      ),
      body: Stack(
        children: [
          _carregando
              ? const Center(child: CircularProgressIndicator())
              : _erro != null
                  ? Center(child: Text(_erro!))
                  : _lista.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(32),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.inventory_2_outlined,
                                  size: 64,
                                  color: Theme.of(context)
                                      .colorScheme
                                      .outline
                                      .withValues(alpha: 0.7),
                                ),
                                const SizedBox(height: 16),
                                const Text(
                                  'Nenhum equipamento importado ainda.',
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 8),
                                FilledButton.icon(
                                  onPressed: _importando ? null : _importarPlanilha,
                                  icon: const Icon(Icons.upload_file),
                                  label: const Text('Subir planilha consolidada'),
                                ),
                              ],
                            ),
                          ),
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                              child: Text(
                                'Planilha LISTA ACOMPANHAMENTO: colunas EQUIPAMENTO, LOCALIZAÇÃO ATUAL (SIGLA), DESTINO (CNES).',
                                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: Theme.of(context).colorScheme.outline,
                                    ),
                              ),
                            ),
                            Expanded(
                              child: ListView.builder(
                                padding: const EdgeInsets.all(16),
                                itemCount: _lista.length,
                                itemBuilder: (context, i) {
                                  final m = _lista[i];
                                  final pct = m.compatibilidadePercentual;
                                  final temDestino = m.destinoCnes != null &&
                                      m.destinoCnes!.trim().isNotEmpty;
                                  return Card(
                                    margin: const EdgeInsets.only(bottom: 8),
                                    child: ListTile(
                                      title: Text(
                                        m.equipamentoTextoOrigem ??
                                            m.equipamentoNome ??
                                            m.codItemRenem ??
                                            '—',
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w600),
                                      ),
                                      subtitle: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          if (pct != null)
                                            Text(
                                              'Compatibilidade RENEM: ${pct.toStringAsFixed(1)}%',
                                              style: TextStyle(
                                                color: pct >= 70
                                                    ? Colors.green.shade800
                                                    : pct >= 40
                                                        ? Colors.orange.shade800
                                                        : Colors.red.shade800,
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          if (m.codItemRenem != null)
                                            Text(
                                                'RENEM: ${m.codItemRenem} · ${m.equipamentoNome ?? ""}'),
                                          if (m.localizacaoSigla != null)
                                            Text(
                                                'Localização (SIGLA): ${m.localizacaoSigla}'),
                                        ],
                                      ),
                                      trailing: temDestino
                                          ? Chip(
                                              label: Text('CNES ${m.destinoCnes}'),
                                              backgroundColor: Theme.of(context)
                                                  .colorScheme
                                                  .primaryContainer,
                                            )
                                          : null,
                                      isThreeLine: true,
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
          if (_importando)
            Container(
              color: Colors.black26,
              child: Center(
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const CircularProgressIndicator(),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: 320,
                          child: Text(
                            _importStatus.isEmpty
                                ? 'Importando planilha e calculando compatibilidade RENEM...'
                                : _importStatus,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../modules/renem/repositories/renem_repository.dart';
import '../../modules/unidades_lotacao/models/unidade_hospitalar_model.dart';
import '../../modules/unidade_patrimonio/models/unidade_patrimonio_equipamento_model.dart';
import '../../modules/unidade_patrimonio/repositories/unidade_patrimonio_equipamento_repository.dart';
import '../../modules/unidade_patrimonio/services/patrimonio_lista_import_service.dart';
import '../../widgets/renem_equipamento_search_dialog.dart';
import 'patrimonio_consolidado_screen.dart';

/// Lista, importação LISTA ACOMPANHAMENTO (CSV/XLSX) e cadastro manual de patrimônio por unidade.
class UnidadePatrimonioEquipamentosScreen extends StatefulWidget {
  const UnidadePatrimonioEquipamentosScreen({
    super.key,
    required this.unidade,
    this.onAlterado,
  });

  final UnidadeHospitalarModel unidade;
  final VoidCallback? onAlterado;

  @override
  State<UnidadePatrimonioEquipamentosScreen> createState() =>
      _UnidadePatrimonioEquipamentosScreenState();
}

class _UnidadePatrimonioEquipamentosScreenState
    extends State<UnidadePatrimonioEquipamentosScreen> {
  final _repo = UnidadePatrimonioEquipamentoRepository();
  final _repoRenem = RenemRepository();
  final _importService = PatrimonioListaImportService();

  List<UnidadePatrimonioEquipamentoModel> _lista = [];
  bool _carregando = true;
  bool _importando = false;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    if (widget.unidade.id == null) {
      setState(() {
        _lista = [];
        _carregando = false;
        _erro = 'Unidade sem ID.';
      });
      return;
    }
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      final list = await _repo.getByUnidadeId(widget.unidade.id!);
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

  Future<void> _importarLista() async {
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
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Não foi possível ler o arquivo.')));
      return;
    }
    final ext = file.extension ?? 'csv';
    setState(() => _importando = true);
    final logs = <String>[];
    try {
      final r = await _importService.importar(
        bytes: bytes,
        extensao: ext,
        onLog: (s) => logs.add(s),
      );
      if (!mounted) return;
      setState(() => _importando = false);
      widget.onAlterado?.call();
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
                  Text(
                    'Avisos:',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  ...r.erros.take(15).map((e) => Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(e, style: const TextStyle(fontSize: 12)),
                      )),
                  if (r.erros.length > 15)
                    Text('... e mais ${r.erros.length - 15} avisos.'),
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
      setState(() => _importando = false);
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro na importação: $e')));
    }
  }

  Future<void> _abrirFormulario([UnidadePatrimonioEquipamentoModel? existente]) async {
    final renem = existente == null
        ? await showRenemEquipamentoSearchDialog(context, repo: _repoRenem)
        : null;
    if (!mounted) return;
    if (existente == null && renem == null) return;

    final marcaCtrl = TextEditingController(text: existente?.marca ?? '');
    final serieCtrl = TextEditingController(text: existente?.numeroSerie ?? '');
    final equipNome = existente?.equipamentoNome ??
        renem?.item ??
        renem?.codItem ??
        '';

    try {
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(existente == null
              ? 'Registrar equipamento'
              : 'Editar patrimônio'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  equipNome,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
                if (existente != null || renem != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Cód. RENEM: ${existente?.codItemRenem ?? renem!.codItem}',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.outline,
                        ),
                  ),
                ],
                const SizedBox(height: 16),
                TextField(
                  controller: marcaCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Marca',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: serieCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Número de série',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Salvar'),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;

      if (existente != null) {
        await _repo.update(UnidadePatrimonioEquipamentoModel(
          id: existente.id,
          unidadeId: existente.unidadeId,
          codItemRenem: existente.codItemRenem,
          equipamentoNome: existente.equipamentoNome,
          equipamentoTextoOrigem: existente.equipamentoTextoOrigem,
          compatibilidadePercentual: existente.compatibilidadePercentual,
          localizacaoSigla: existente.localizacaoSigla,
          destinoCnes: existente.destinoCnes,
          importBatchId: existente.importBatchId,
          origem: existente.origem,
          marca: marcaCtrl.text.trim().isEmpty ? null : marcaCtrl.text.trim(),
          numeroSerie: serieCtrl.text.trim().isEmpty ? null : serieCtrl.text.trim(),
          createdAt: existente.createdAt,
        ));
      } else {
        await _repo.insert(UnidadePatrimonioEquipamentoModel(
          unidadeId: widget.unidade.id!,
          codItemRenem: renem!.codItem,
          equipamentoNome: renem.item ?? renem.codItem,
          compatibilidadePercentual: 100,
          origem: 'manual',
          marca: marcaCtrl.text.trim().isEmpty ? null : marcaCtrl.text.trim(),
          numeroSerie: serieCtrl.text.trim().isEmpty ? null : serieCtrl.text.trim(),
        ));
      }
      widget.onAlterado?.call();
      _carregar();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(existente == null ? 'Registrado.' : 'Atualizado.')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Erro: $e')));
      }
    } finally {
      marcaCtrl.dispose();
      serieCtrl.dispose();
    }
  }

  Future<void> _excluir(UnidadePatrimonioEquipamentoModel m) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Excluir registro'),
        content: Text(
          'Remover "${m.equipamentoNome ?? m.codItemRenem}" do patrimônio?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Não'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Sim'),
          ),
        ],
      ),
    );
    if (ok != true || m.id == null) return;
    try {
      await _repo.delete(m.id!);
      widget.onAlterado?.call();
      _carregar();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Erro: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final u = widget.unidade;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Patrimônio de equipamentos'),
        actions: [
          IconButton(
            icon: const Icon(Icons.table_chart_outlined),
            tooltip: 'Visão consolidada (todas as unidades)',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => const PatrimonioConsolidadoScreen(),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.upload_file),
            tooltip: 'Importar CSV ou Excel (LISTA ACOMPANHAMENTO)',
            onPressed: _importando ? null : _importarLista,
          ),
        ],
      ),
      body: Stack(
        children: [
          _carregando
              ? const Center(child: CircularProgressIndicator())
              : _erro != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(_erro!, textAlign: TextAlign.center),
                            const SizedBox(height: 16),
                            FilledButton.icon(
                              onPressed: _carregar,
                              icon: const Icon(Icons.refresh),
                              label: const Text('Tentar novamente'),
                            ),
                          ],
                        ),
                      ),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            u.nome,
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Text(
                            'Equipamentos desta unidade (SIGLA em LOCALIZAÇÃO ATUAL na importação). '
                            'Compatibilidade com RENEM; DESTINO (CNES) evidenciado.',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  color: Theme.of(context).colorScheme.outline,
                                ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Expanded(
                          child: _lista.isEmpty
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
                                          'Nenhum equipamento nesta unidade.',
                                          textAlign: TextAlign.center,
                                        ),
                                        const SizedBox(height: 8),
                                        const Text(
                                          'Importe uma planilha (EQUIPAMENTO, LOCALIZAÇÃO ATUAL, DESTINO) ou use + para registrar manualmente.',
                                          textAlign: TextAlign.center,
                                        ),
                                      ],
                                    ),
                                  ),
                                )
                              : ListView.builder(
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
                                            Text(
                                              [
                                                if (m.codItemRenem != null)
                                                  'RENEM: ${m.codItemRenem}',
                                                if (m.marca != null)
                                                  'Marca: ${m.marca}',
                                                if (m.numeroSerie != null)
                                                  'Série: ${m.numeroSerie}',
                                              ].join(' · '),
                                            ),
                                            if (m.localizacaoSigla != null)
                                              Text(
                                                  'Local (SIGLA): ${m.localizacaoSigla}'),
                                          ],
                                        ),
                                        isThreeLine: true,
                                        trailing: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            if (temDestino)
                                              Padding(
                                                padding: const EdgeInsets.only(right: 8),
                                                child: Chip(
                                                  label: Text(
                                                    'CNES ${m.destinoCnes}',
                                                    style: const TextStyle(fontSize: 11),
                                                  ),
                                                  padding: EdgeInsets.zero,
                                                  materialTapTargetSize:
                                                      MaterialTapTargetSize.shrinkWrap,
                                                  backgroundColor: Theme.of(context)
                                                      .colorScheme
                                                      .primaryContainer,
                                                ),
                                              ),
                                            IconButton(
                                              icon: const Icon(Icons.edit_outlined),
                                              onPressed: () => _abrirFormulario(m),
                                              tooltip: 'Editar',
                                            ),
                                            IconButton(
                                              icon: const Icon(Icons.delete_outline),
                                              onPressed: () => _excluir(m),
                                              tooltip: 'Excluir',
                                            ),
                                          ],
                                        ),
                                        onTap: () => _abrirFormulario(m),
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
              child: const Center(
                child: Card(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(),
                        SizedBox(height: 16),
                        Text('Importando e calculando compatibilidade RENEM...'),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      floatingActionButton: u.id != null
          ? FloatingActionButton(
              onPressed: () => _abrirFormulario(),
              tooltip: 'Registrar equipamento (RENEM)',
              child: const Icon(Icons.add),
            )
          : null,
    );
  }
}

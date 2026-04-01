import 'dart:convert';
import 'dart:math' show min;
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

import '../../../modules/audit/services/audit_log_service.dart';
import '../../../modules/custo_unidade/models/relatorio_custos_excel_snapshot_model.dart';
import '../../../modules/custo_unidade/repositories/relatorio_custos_excel_snapshot_repository.dart';
import '../../../modules/custo_unidade/services/custos_hospitalares_xlsx_parser.dart';
import '../../../modules/usuarios/models/usuario_model.dart';
import '../../../services/relatorio_custos_hospitalares_xlsx_pdf_service.dart';
import '../../../theme/pedido_certo_theme.dart';
import '../../../widgets/constrained_content.dart';

/// Relatório visual a partir de planilhas «Custos Hospitalares» (.xlsx exportado),
/// com salvamento (nuvem + dispositivo), KPIs e rolagem horizontal sem quebra nas células.
class RelatorioCustosHospitalaresXlsxScreen extends StatefulWidget {
  const RelatorioCustosHospitalaresXlsxScreen({
    super.key,
    required this.onBack,
    this.usuarioLogado,
  });

  final VoidCallback onBack;
  final UsuarioModel? usuarioLogado;

  @override
  State<RelatorioCustosHospitalaresXlsxScreen> createState() =>
      _RelatorioCustosHospitalaresXlsxScreenState();
}

class _RelatorioCustosHospitalaresXlsxScreenState
    extends State<RelatorioCustosHospitalaresXlsxScreen> {
  final _tituloRelatorio = TextEditingController();
  final _scrollTabelaHorizontal = ScrollController();
  final _fmt = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$', decimalDigits: 2);
  final _repo = RelatorioCustosExcelSnapshotRepository();

  String? _nomeArquivo;
  Uint8List? _bytesArquivoAtual;
  Map<String, CustosHospPlanilhaParse>? _abas;
  String? _abaSelecionada;
  int? _linhaResumoIndex;
  String? _erro;
  bool _carregandoSalvo = false;
  bool _salvando = false;
  String? _ultimaMsgSalvo;
  DateTime? _salvoEm;

  static const _corPendenteFundo = Color(0xFFFFF8E1);
  static const _corPendenteTexto = Color(0xFF823D08);

  static const _maxBytesSalvar = 6 * 1024 * 1024;

  @override
  void initState() {
    super.initState();
    _carregarSalvoInicial();
  }

  @override
  void dispose() {
    _tituloRelatorio.dispose();
    _scrollTabelaHorizontal.dispose();
    super.dispose();
  }

  String get _usuarioIdChave =>
      widget.usuarioLogado?.id?.trim().isNotEmpty == true
          ? widget.usuarioLogado!.id!
          : 'local';

  Future<void> _carregarSalvoInicial() async {
    setState(() => _carregandoSalvo = true);
    try {
      RelatorioCustosExcelSnapshotModel? snap;
      if (widget.usuarioLogado?.id != null) {
        snap = await _repo.getRemoto(widget.usuarioLogado!.id!);
      }
      snap ??= await _repo.getLocal();
      if (snap == null || !mounted) {
        if (mounted) setState(() => _carregandoSalvo = false);
        return;
      }
      final bytes = base64Decode(snap.arquivoBase64);
      final salvo = snap;
      await _aplicarBytes(bytes,
          nomeArquivo: salvo.nomeArquivo ?? 'salvo.xlsx',
          titulo: salvo.titulo.isNotEmpty ? salvo.titulo : null,
          aba: salvo.abaSelecionada,
          linhaIdx: salvo.linhaResumoIndex,
          silent: true);
      if (mounted) {
        setState(() {
          _salvoEm = salvo.updatedAt ?? DateTime.now();
          _ultimaMsgSalvo = 'Último relatório restaurado automaticamente.';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _erro = 'Não foi possível restaurar dados salvos: $e');
      }
    } finally {
      if (mounted) setState(() => _carregandoSalvo = false);
    }
  }

  Future<void> _aplicarBytes(
    Uint8List bytes, {
    required String nomeArquivo,
    String? titulo,
    String? aba,
    int? linhaIdx,
    bool silent = false,
  }) async {
    final map = CustosHospitalaresXlsxParser.parseBytes(bytes);
    if (map.isEmpty) {
      if (!silent && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nenhuma aba reconhecida neste Excel.')),
        );
      }
      return;
    }
    final primeira = aba != null && map.containsKey(aba) ? aba : map.keys.first;
    final parse = map[primeira]!;
    final pref = CustosHospitalaresXlsxParser.indiceLinhaResumoPreferida(parse.linhasResumo);
    final idxLinha = linhaIdx ??
        pref ??
        (parse.linhasResumo.isNotEmpty ? parse.linhasResumo.first.indiceLinha : null);
    if (!mounted) return;
    setState(() {
      _bytesArquivoAtual = bytes;
      _nomeArquivo = nomeArquivo;
      _abas = map;
      _abaSelecionada = primeira;
      _linhaResumoIndex = idxLinha;
      if (titulo != null && titulo.isNotEmpty) {
        _tituloRelatorio.text = titulo;
      } else if (_tituloRelatorio.text.trim().isEmpty) {
        _tituloRelatorio.text = _tituloSugerido(nomeArquivo);
      }
    });
  }

  String _tituloSugerido(String nomeArquivo) {
    final s = nomeArquivo.replaceAll('.xlsx', '').replaceAll('.XLSX', '');
    return s.length > 80 ? '${s.substring(0, 77)}…' : s;
  }

  CustosHospPlanilhaParse? get _parseAtual =>
      _abas != null && _abaSelecionada != null ? _abas![_abaSelecionada!] : null;

  String? _rotuloLinhaResumoAtual() {
    final p = _parseAtual;
    final idx = _linhaResumoIndex;
    if (p == null || idx == null) return null;
    for (final o in p.linhasResumo) {
      if (o.indiceLinha == idx) return o.rotulo;
    }
    return null;
  }

  Future<void> _escolherArquivo() async {
    setState(() {
      _erro = null;
      _abas = null;
      _abaSelecionada = null;
      _linhaResumoIndex = null;
      _bytesArquivoAtual = null;
      _ultimaMsgSalvo = null;
    });
    try {
      final r = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['xlsx'],
        withData: true,
      );
      if (r == null || r.files.isEmpty) return;
      final f = r.files.first;
      final bytes = f.bytes;
      if (bytes == null) {
        setState(() => _erro = 'Não foi possível ler o arquivo.');
        return;
      }
      await _aplicarBytes(bytes, nomeArquivo: f.name);
      if (!mounted) return;
      await _persistirSnapshot();
    } catch (e) {
      if (mounted) setState(() => _erro = e.toString());
    }
  }

  Future<void> _persistirSnapshot() async {
    final bytes = _bytesArquivoAtual;
    if (bytes == null || _abaSelecionada == null) return;
    if (bytes.length > _maxBytesSalvar) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Arquivo muito grande para salvar na nuvem (máx. ~6 MB). '
              'Reduza o tamanho ou use apenas nesta sessão.',
            ),
          ),
        );
      }
      return;
    }
    setState(() => _salvando = true);
    final model = RelatorioCustosExcelSnapshotModel(
      usuarioId: _usuarioIdChave,
      titulo: _tituloRelatorio.text.trim(),
      nomeArquivo: _nomeArquivo,
      abaSelecionada: _abaSelecionada,
      linhaResumoIndex: _linhaResumoIndex,
      arquivoBase64: base64Encode(bytes),
    );
    var nuvemOk = false;
    try {
      if (widget.usuarioLogado?.id != null) {
        try {
          await _repo.salvarRemoto(
            RelatorioCustosExcelSnapshotModel(
              usuarioId: widget.usuarioLogado!.id!,
              titulo: model.titulo,
              nomeArquivo: model.nomeArquivo,
              abaSelecionada: model.abaSelecionada,
              linhaResumoIndex: model.linhaResumoIndex,
              arquivoBase64: model.arquivoBase64,
            ),
          );
          nuvemOk = true;
        } catch (_) {
          nuvemOk = false;
        }
      }
      try {
        await _repo.salvarLocal(model);
        if (mounted) {
          setState(() {
            if (widget.usuarioLogado?.id != null) {
              _ultimaMsgSalvo = nuvemOk
                  ? 'Salvo na nuvem e neste dispositivo.'
                  : 'Salvo neste dispositivo (nuvem indisponível — execute o SQL de RLS no Supabase se precisar da cópia na nuvem).';
            } else {
              _ultimaMsgSalvo =
                  'Salvo apenas neste dispositivo (sem usuário logado).';
            }
            _salvoEm = DateTime.now();
          });
        }
      } catch (e) {
        if (mounted) {
          setState(() {
            _ultimaMsgSalvo = nuvemOk
                ? 'Salvo na nuvem, mas falhou a cópia no dispositivo: $e'
                : 'Não foi possível salvar no dispositivo: $e';
            _salvoEm = DateTime.now();
          });
        }
      }
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  Future<void> _salvarManualmente() async {
    await _persistirSnapshot();
    if (mounted && _ultimaMsgSalvo != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_ultimaMsgSalvo!)),
      );
    }
  }

  Future<void> _excluirDadosSalvos() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Excluir dados salvos?'),
        content: const Text(
          'Remove o relatório guardado na nuvem (se aplicável) e no dispositivo, '
          'e limpa a tela (tabela e indicadores).',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            style: FilledButton.styleFrom(
              backgroundColor: PedidoCertoTheme.errorRed,
            ),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      if (widget.usuarioLogado?.id != null) {
        try {
          await _repo.excluirRemoto(widget.usuarioLogado!.id!);
        } catch (_) {}
      }
      await _repo.excluirLocal();
      if (mounted) {
        if (_scrollTabelaHorizontal.hasClients) {
          _scrollTabelaHorizontal.jumpTo(0);
        }
        setState(() {
          _abas = null;
          _abaSelecionada = null;
          _linhaResumoIndex = null;
          _bytesArquivoAtual = null;
          _nomeArquivo = null;
          _erro = null;
          _tituloRelatorio.clear();
          _ultimaMsgSalvo = 'Dados salvos removidos e visualização limpa.';
          _salvoEm = null;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Dados salvos excluídos.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro: $e')),
        );
      }
    }
  }

  Future<void> _exportarPdf() async {
    final p = _parseAtual;
    final idx = _linhaResumoIndex;
    if (p == null || idx == null || !mounted) return;
    final linhas = p.montarResumoPorHospital(indiceLinhaResumo: idx);
    if (linhas.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sem dados para gerar o PDF.')),
      );
      return;
    }
    try {
      final bytes =
          await RelatorioCustosHospitalaresXlsxPdfService.gerarPaisagem(
        titulo: _tituloRelatorio.text.trim().isNotEmpty
            ? _tituloRelatorio.text.trim()
            : 'Custos hospitalares (Excel)',
        nomeArquivoOrigem: _nomeArquivo,
        nomeAba: _abaSelecionada,
        anoCompetencia: p.anoCompetencia,
        rotuloLinhaResumo: _rotuloLinhaResumoAtual() ?? 'Linha $idx',
        linhas: linhas,
        rotulosMeses: p.rotulosMeses,
        hierarquiaContaCusteio: p.hierarquiaContaCusteio,
        indiceUltimaLinhaInclusaCusteio: p.indiceUltimaLinhaInclusaCusteio,
      );
      if (!mounted) return;
      final ano = p.anoCompetencia ?? DateTime.now().year;
      _abrirPreviewPdf(bytes, 'custos-hosp-excel-$ano.pdf');
      try {
        await AuditLogService.logCreate(
          entityName: 'relatorio_custos_excel_pdf',
          entityId: null,
          newValue: {
            'titulo': _tituloRelatorio.text.trim(),
            'nome_arquivo': _nomeArquivo,
            'aba': _abaSelecionada,
            'ano_competencia': p.anoCompetencia,
            'linha_resumo': _rotuloLinhaResumoAtual(),
          },
        );
      } catch (_) {}
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao gerar PDF: $e')),
        );
      }
    }
  }

  void _abrirPreviewPdf(Uint8List bytes, String filename) {
    if (!mounted) return;
    final size = MediaQuery.sizeOf(context);
    showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) {
        return Dialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          clipBehavior: Clip.antiAlias,
          child: SizedBox(
            width: min(size.width - 32, 1100),
            height: min(size.height - 40, 900),
            child: PdfPreview(
              build: (_) async => bytes,
              pdfFileName: filename,
              initialPageFormat: PdfPageFormat.a4.landscape,
              canChangePageFormat: false,
              canChangeOrientation: false,
              canDebug: false,
              allowPrinting: true,
              allowSharing: true,
              previewPageMargin: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 12,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              actionBarTheme: const PdfActionBarTheme(
                alignment: WrapAlignment.center,
                actionSpacing: 24,
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Custos hospitalares (Excel)'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: widget.onBack,
        ),
        actions: [
          if (_parseAtual != null && _linhaResumoIndex != null)
            IconButton(
              tooltip: 'Exportar PDF (paisagem)',
              icon: const Icon(Icons.picture_as_pdf_outlined),
              onPressed: _exportarPdf,
            ),
        ],
      ),
      body: _carregandoSalvo
          ? const Center(child: CircularProgressIndicator())
          : ConstrainedContent(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Planilha «Custos Hospitalares» (hospitais em blocos de colunas). '
                      'Ao carregar, o relatório é salvo automaticamente (nuvem + dispositivo, se possível). '
                      'Na tabela: arraste horizontalmente com o mouse ou use a barra de rolagem para ver os valores inteiros.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.outline,
                      ),
                    ),
                    if (_ultimaMsgSalvo != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _salvoEm != null
                            ? '${_ultimaMsgSalvo!} (${DateFormat('dd/MM/yyyy HH:mm', 'pt_BR').format(_salvoEm!)}).'
                            : _ultimaMsgSalvo!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: PedidoCertoTheme.brandGreen,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    TextField(
                      controller: _tituloRelatorio,
                      decoration: const InputDecoration(
                        labelText: 'Identificação / referência deste relatório',
                        hintText: 'Ex.: Custos hospitalares 2024 — revisão SES',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      maxLines: 2,
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        FilledButton.icon(
                          onPressed: _salvando ? null : _escolherArquivo,
                          icon: const Icon(Icons.upload_file_outlined),
                          label: const Text('Carregar planilha (.xlsx)'),
                          style: FilledButton.styleFrom(
                            backgroundColor: PedidoCertoTheme.brandNavy,
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed:
                              _bytesArquivoAtual == null || _salvando ? null : _salvarManualmente,
                          icon: _salvando
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.save_outlined),
                          label: const Text('Sobrescrever salvos'),
                        ),
                        OutlinedButton.icon(
                          onPressed: _excluirDadosSalvos,
                          icon: const Icon(Icons.delete_outline),
                          label: const Text('Excluir dados salvos'),
                        ),
                        if (_nomeArquivo != null)
                          Chip(
                            avatar: const Icon(Icons.insert_drive_file_outlined, size: 18),
                            label: Text(
                              _nomeArquivo!,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                    ),
                    if (_erro != null) ...[
                      const SizedBox(height: 12),
                      SelectableText(_erro!, style: const TextStyle(color: Colors.red)),
                    ],
                    if (_abas != null && _abas!.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          SizedBox(
                            width: 320,
                            child: DropdownButtonFormField<String>(
                              key: ValueKey(_abaSelecionada),
                              isExpanded: true,
                              initialValue: _abaSelecionada,
                              decoration: const InputDecoration(
                                labelText: 'Aba da planilha',
                                border: OutlineInputBorder(),
                                isDense: true,
                              ),
                              items: _abas!.keys
                                  .map(
                                    (k) => DropdownMenuItem(value: k, child: Text(k)),
                                  )
                                  .toList(),
                              onChanged: (v) async {
                                if (v == null) return;
                                final p = _abas![v]!;
                                final pref =
                                    CustosHospitalaresXlsxParser.indiceLinhaResumoPreferida(
                                  p.linhasResumo,
                                );
                                setState(() {
                                  _abaSelecionada = v;
                                  _linhaResumoIndex = pref ??
                                      (p.linhasResumo.isNotEmpty
                                          ? p.linhasResumo.first.indiceLinha
                                          : null);
                                });
                                await _persistirSnapshot();
                              },
                            ),
                          ),
                          if (_parseAtual != null && _parseAtual!.linhasResumo.isNotEmpty)
                            SizedBox(
                              width: 420,
                              child: DropdownButtonFormField<int>(
                                key: ValueKey('${_abaSelecionada}_$_linhaResumoIndex'),
                                isExpanded: true,
                                initialValue: _linhaResumoIndex,
                                decoration: const InputDecoration(
                                  labelText: 'Linha de totais (coluna «Conta»)',
                                  border: OutlineInputBorder(),
                                  isDense: true,
                                ),
                                items: _parseAtual!.linhasResumo
                                    .map(
                                      (o) => DropdownMenuItem(
                                        value: o.indiceLinha,
                                        child: Text(
                                          o.rotulo,
                                          overflow: TextOverflow.ellipsis,
                                          maxLines: 2,
                                        ),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (v) async {
                                  setState(() => _linhaResumoIndex = v);
                                  await _persistirSnapshot();
                                },
                              ),
                            ),
                        ],
                      ),
                      if (_tituloRelatorio.text.trim().isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Text(
                          _tituloRelatorio.text.trim(),
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: PedidoCertoTheme.brandNavy,
                          ),
                        ),
                      ],
                      if (_parseAtual?.anoCompetencia != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Ano de competência (cabeçalho da planilha): ${_parseAtual!.anoCompetencia}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.outline,
                          ),
                        ),
                      ],
                      if (_parseAtual != null &&
                          _parseAtual!.hierarquiaContaCusteio.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        _PainelHierarquiaConta(
                          hierarquia: _parseAtual!.hierarquiaContaCusteio,
                          indiceUltimaLinhaCusteio:
                              _parseAtual!.indiceUltimaLinhaInclusaCusteio,
                        ),
                      ],
                      if (_parseAtual != null && _linhaResumoIndex != null) ...[
                        const SizedBox(height: 12),
                        _KpisResumo(
                          parse: _parseAtual!,
                          indiceLinha: _linhaResumoIndex!,
                          fmt: _fmt,
                        ),
                        const SizedBox(height: 8),
                        MouseRegion(
                          cursor: SystemMouseCursors.grab,
                          child: GestureDetector(
                            behavior: HitTestBehavior.translucent,
                            onHorizontalDragUpdate: (details) {
                              final c = _scrollTabelaHorizontal;
                              if (!c.hasClients) return;
                              final p = c.position;
                              c.jumpTo(
                                (c.offset - details.delta.dx).clamp(
                                  p.minScrollExtent,
                                  p.maxScrollExtent,
                                ),
                              );
                            },
                            child: Scrollbar(
                              controller: _scrollTabelaHorizontal,
                              thumbVisibility: true,
                              child: SingleChildScrollView(
                                controller: _scrollTabelaHorizontal,
                                scrollDirection: Axis.horizontal,
                                child: _TabelaResumo(
                                  parse: _parseAtual!,
                                  indiceLinha: _linhaResumoIndex!,
                                  fmt: _fmt,
                                  corPendenteFundo: _corPendenteFundo,
                                  corPendenteTexto: _corPendenteTexto,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ),
    );
  }
}

/// Lista coluna «Conta» com indentação (conjunto / subconjunto), só até custeio.
class _PainelHierarquiaConta extends StatelessWidget {
  const _PainelHierarquiaConta({
    required this.hierarquia,
    this.indiceUltimaLinhaCusteio,
  });

  final List<CustosHospContaHierarquia> hierarquia;
  final int? indiceUltimaLinhaCusteio;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      elevation: 0,
      color: Colors.grey.shade50,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: const BorderSide(color: PedidoCertoTheme.borderGray),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.account_tree_outlined,
                  size: 22,
                  color: PedidoCertoTheme.brandNavy,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Estrutura coluna «Conta» (conjuntos e subconjuntos)',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: PedidoCertoTheme.brandNavy,
                    ),
                  ),
                ),
              ],
            ),
            if (indiceUltimaLinhaCusteio != null) ...[
              const SizedBox(height: 6),
              Text(
                'Até custeio (linha $indiceUltimaLinhaCusteio); investimentos (IRE/IRC) abaixo não entram nesta lista.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.outline,
                ),
              ),
            ],
            const SizedBox(height: 10),
            SizedBox(
              height: 260,
              child: Scrollbar(
                thumbVisibility: true,
                child: ListView.separated(
                  itemCount: hierarquia.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 4),
                  itemBuilder: (context, i) {
                    final h = hierarquia[i];
                    return Padding(
                      padding: EdgeInsets.only(left: 4 + h.nivel * 14),
                      child: Text(
                        h.rotulo,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontSize: 12,
                          fontWeight: h.isTotalOuSubtotal
                              ? FontWeight.w600
                              : FontWeight.w400,
                          height: 1.25,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _KpisResumo extends StatelessWidget {
  const _KpisResumo({
    required this.parse,
    required this.indiceLinha,
    required this.fmt,
  });

  final CustosHospPlanilhaParse parse;
  final int indiceLinha;
  final NumberFormat fmt;

  @override
  Widget build(BuildContext context) {
    final linhas = parse.montarResumoPorHospital(indiceLinhaResumo: indiceLinha);
    if (linhas.isEmpty) return const SizedBox.shrink();
    final nMeses = parse.rotulosMeses.length;
    var totalGeral = 0.0;
    var pendentes = 0;
    for (final h in linhas) {
      if (h.pendente) pendentes++;
      if (h.totalAnual != null) totalGeral += h.totalAnual!;
    }
    final media =
        nMeses > 0 ? totalGeral / nMeses : 0.0;
    final theme = Theme.of(context);

    Widget chip(String label, String valor, {IconData? icon}) {
      return Card(
        elevation: 0,
        color: PedidoCertoTheme.brandNavy.withValues(alpha: 0.06),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: const BorderSide(color: PedidoCertoTheme.borderGray),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 20, color: PedidoCertoTheme.brandNavy),
                const SizedBox(width: 8),
              ],
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.outline,
                    ),
                  ),
                  Text(
                    valor,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: PedidoCertoTheme.brandNavy,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        chip('Hospitais', '${linhas.length}', icon: Icons.local_hospital_outlined),
        chip('Total (soma dos totais por hospital)', fmt.format(totalGeral),
            icon: Icons.payments_outlined),
        chip('Média por mês (total ÷ $nMeses meses)', fmt.format(media),
            icon: Icons.analytics_outlined),
        chip('Pendentes', '$pendentes', icon: Icons.warning_amber_outlined),
        chip(
          'Linhas de totais (coluna Conta)',
          '${parse.linhasResumo.length}',
          icon: Icons.view_list_outlined,
        ),
      ],
    );
  }
}

class _TabelaResumo extends StatelessWidget {
  const _TabelaResumo({
    required this.parse,
    required this.indiceLinha,
    required this.fmt,
    required this.corPendenteFundo,
    required this.corPendenteTexto,
  });

  final CustosHospPlanilhaParse parse;
  final int indiceLinha;
  final NumberFormat fmt;
  final Color corPendenteFundo;
  final Color corPendenteTexto;

  static const _colMoeda = 148.0;
  static const _colHospital = 280.0;

  @override
  Widget build(BuildContext context) {
    final linhas = parse.montarResumoPorHospital(indiceLinhaResumo: indiceLinha);
    if (linhas.isEmpty) {
      return const Text('Sem dados para a linha selecionada.');
    }
    final meses = parse.rotulosMeses;
    final nMeses = meses.length;
    final totaisMes = List<double>.filled(nMeses, 0);
    var totalGeral = 0.0;
    for (final h in linhas) {
      for (var i = 0; i < nMeses; i++) {
        final v = i < h.valoresMeses.length ? h.valoresMeses[i] : null;
        if (v != null) totaisMes[i] += v;
      }
      if (h.totalAnual != null) totalGeral += h.totalAnual!;
    }

    final headerStyle = Theme.of(context).textTheme.labelLarge?.copyWith(
          color: Colors.white,
          fontWeight: FontWeight.w600,
        );
    final dataStyle = Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 11.5);

    final columnWidths = <int, TableColumnWidth>{
      0: const FixedColumnWidth(_colHospital),
      for (var i = 0; i < nMeses; i++) i + 1: const FixedColumnWidth(_colMoeda),
      nMeses + 1: const FixedColumnWidth(_colMoeda),
    };

    Widget cell(
      String text, {
      bool header = false,
      bool right = false,
      bool pendente = false,
      bool total = false,
      bool hospitalName = false,
    }) {
      final bg = header
          ? PedidoCertoTheme.brandNavy
          : pendente
              ? corPendenteFundo
              : total
                  ? Colors.grey.shade200
                  : Colors.white;
      final fg = pendente && hospitalName ? corPendenteTexto : null;
      final child = Text(
        text,
        style: (header ? headerStyle : dataStyle)?.copyWith(
          fontWeight: total ? FontWeight.w600 : null,
          color: fg ?? (header ? Colors.white : null),
        ),
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.clip,
      );
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        decoration: BoxDecoration(
          color: bg,
          border: Border.all(color: Colors.grey.shade400),
        ),
        child: header
            ? child
            : right
                ? Align(alignment: Alignment.centerRight, child: child)
                : child,
      );
    }

    final tableRows = <TableRow>[
      TableRow(
        children: [
          cell('Hospitais', header: true),
          ...meses.map((m) => cell(m, header: true, right: true)),
          cell('Total', header: true, right: true),
        ],
      ),
      ...linhas.map((h) {
        final pend = h.pendente;
        return TableRow(
          children: [
            cell(
              pend ? '${h.nomeHospital}  [PENDENTE]' : h.nomeHospital,
              pendente: pend,
              hospitalName: true,
            ),
            ...List.generate(nMeses, (i) {
              final v = i < h.valoresMeses.length ? h.valoresMeses[i] : null;
              return cell(
                v == null ? '—' : fmt.format(v),
                right: true,
                pendente: pend,
              );
            }),
            cell(
              h.totalAnual == null ? '—' : fmt.format(h.totalAnual!),
              right: true,
              pendente: pend,
            ),
          ],
        );
      }),
      TableRow(
        children: [
          cell('TOTAL', total: true),
          ...totaisMes.map((t) => cell(fmt.format(t), right: true, total: true)),
          cell(fmt.format(totalGeral), right: true, total: true),
        ],
      ),
    ];

    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(
        dragDevices: {
          PointerDeviceKind.touch,
          PointerDeviceKind.mouse,
          PointerDeviceKind.trackpad,
        },
      ),
      child: Table(
        columnWidths: columnWidths,
        defaultColumnWidth: const FixedColumnWidth(_colMoeda),
        border: TableBorder.all(color: Colors.grey.shade400),
        children: tableRows,
      ),
    );
  }
}

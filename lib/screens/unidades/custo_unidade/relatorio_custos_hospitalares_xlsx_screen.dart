import 'dart:convert';
import 'dart:math' show min;

import 'package:fl_chart/fl_chart.dart';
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
  final _fmt =
      NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$', decimalDigits: 2);

  /// Percentuais de representatividade face ao total geral (2 casas para valores pequenos não ficarem «0,0%»).
  final _fmtPct = NumberFormat('#,##0.00', 'pt_BR');
  final _repo = RelatorioCustosExcelSnapshotRepository();

  String? _nomeArquivo;
  Uint8List? _bytesArquivoAtual;
  Map<String, CustosHospPlanilhaParse>? _abas;
  String? _abaSelecionada;
  int? _linhaResumoIndex;
  /// Com lista por conjuntos macro: `null` = nenhum isolado → KPIs/tabela/gráfico usam linha TTC (total geral).
  int? _idMacroSobDestaque;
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
    final pref = CustosHospitalaresXlsxParser.indiceLinhaResumoPreferida(
        parse.linhasResumo);
    final idxLinha = linhaIdx ??
        pref ??
        (parse.linhasResumo.isNotEmpty
            ? parse.linhasResumo.first.indiceLinha
            : null);
    if (!mounted) return;
    setState(() {
      _bytesArquivoAtual = bytes;
      _nomeArquivo = nomeArquivo;
      _abas = map;
      _abaSelecionada = primeira;
      _idMacroSobDestaque = null;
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
      _abas != null && _abaSelecionada != null
          ? _abas![_abaSelecionada!]
          : null;

  bool _modoListaMacro(CustosHospPlanilhaParse p) {
    if (p.hierarquiaContaCusteio.isEmpty) return false;
    final segmentos = CustosHospitalaresXlsxParser.segmentarConjuntosMacroSes(
      p.hierarquiaContaCusteio,
    );
    return !(segmentos.length == 1 && segmentos.first.numeroMacro == 0);
  }

  /// Linha que alimenta KPIs, gráfico e tabela: TTC (total geral) quando todos os macros estão em destaque; senão a linha escolhida.
  int? _indiceLinhaParaKpisTabelaGrafico() {
    final p = _parseAtual;
    if (p == null) return null;
    if (_modoListaMacro(p) && _idMacroSobDestaque == null) {
      return CustosHospitalaresXlsxParser.indiceLinhaResumoPreferida(
            p.linhasResumo,
          ) ??
          _linhaResumoIndex;
    }
    return _linhaResumoIndex;
  }

  String? _rotuloLinhaDashboardEfetivo() {
    final p = _parseAtual;
    final idx = _indiceLinhaParaKpisTabelaGrafico();
    if (p == null || idx == null) return null;
    for (final o in p.linhasResumo) {
      if (o.indiceLinha == idx) return o.rotulo;
    }
    for (final h in p.hierarquiaContaCusteio) {
      if (h.indiceLinha == idx) return h.rotulo;
    }
    return 'Linha $idx';
  }

  Future<void> _escolherArquivo() async {
    setState(() {
      _erro = null;
      _abas = null;
      _abaSelecionada = null;
      _linhaResumoIndex = null;
      _idMacroSobDestaque = null;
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
          _idMacroSobDestaque = null;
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
    final idx = _indiceLinhaParaKpisTabelaGrafico();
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
        rotuloLinhaResumo: _rotuloLinhaDashboardEfetivo() ?? 'Linha $idx',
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
            'linha_resumo': _rotuloLinhaDashboardEfetivo(),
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

  Future<void> _onLinhaContaTocada(int indiceLinha) async {
    final p = _parseAtual;
    if (p == null) return;
    if (indiceLinha < 0 || indiceLinha >= p.linhasDados.length) return;
    final linhas = p.montarResumoPorHospital(indiceLinhaResumo: indiceLinha);
    if (linhas.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Esta linha não tem dados de hospitais na planilha para alimentar a tabela e o gráfico.',
          ),
          duration: Duration(seconds: 4),
        ),
      );
      return;
    }
    setState(() {
      _linhaResumoIndex = indiceLinha;
      final pref = CustosHospitalaresXlsxParser.indiceLinhaResumoPreferida(
        p.linhasResumo,
      );
      if (pref != null && indiceLinha == pref) {
        _idMacroSobDestaque = null;
      }
    });
    await _persistirSnapshot();
  }

  void _abrirPreviewPdf(Uint8List bytes, String filename) {
    if (!mounted) return;
    final size = MediaQuery.sizeOf(context);
    showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) {
        return Dialog(
          insetPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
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
    final idxLinhaKpisTabelaGrafico = _indiceLinhaParaKpisTabelaGrafico();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Custos hospitalares (Excel)'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: widget.onBack,
        ),
        actions: [
          if (_parseAtual != null && idxLinhaKpisTabelaGrafico != null)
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
                          onPressed: _bytesArquivoAtual == null || _salvando
                              ? null
                              : _salvarManualmente,
                          icon: _salvando
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2),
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
                            avatar: const Icon(Icons.insert_drive_file_outlined,
                                size: 18),
                            label: Text(
                              _nomeArquivo!,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                    ),
                    if (_erro != null) ...[
                      const SizedBox(height: 12),
                      SelectableText(_erro!,
                          style: const TextStyle(color: Colors.red)),
                    ],
                    if (_abas != null && _abas!.isNotEmpty) ...[
                      const SizedBox(height: 20),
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
                          key: ValueKey(
                            '${_nomeArquivo ?? ''}_${_abaSelecionada ?? ''}',
                          ),
                          parse: _parseAtual!,
                          fmt: _fmt,
                          fmtPct: _fmtPct,
                          hierarquia: _parseAtual!.hierarquiaContaCusteio,
                          indiceUltimaLinhaCusteio:
                              _parseAtual!.indiceUltimaLinhaInclusaCusteio,
                          indiceLinhaResumoSelecionado: _linhaResumoIndex,
                          idMacroSobDestaque: _idMacroSobDestaque,
                          onIdMacroSobDestaqueChanged: (v) =>
                              setState(() => _idMacroSobDestaque = v),
                          linhasResumoIndices: _parseAtual!.linhasResumo
                              .map((e) => e.indiceLinha)
                              .toSet(),
                          onSelecionarLinhaConta: _onLinhaContaTocada,
                        ),
                      ],
                      if (_parseAtual != null && idxLinhaKpisTabelaGrafico != null) ...[
                        const SizedBox(height: 12),
                        _KpisResumo(
                          parse: _parseAtual!,
                          indiceLinha: idxLinhaKpisTabelaGrafico,
                          fmt: _fmt,
                        ),
                        const SizedBox(height: 12),
                        _GraficoLinhaTempoConsolidado(
                          parse: _parseAtual!,
                          indiceLinha: idxLinhaKpisTabelaGrafico,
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
                                  indiceLinha: idxLinhaKpisTabelaGrafico,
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

double _somaLinhasHospital(List<CustosHospHospitalResumo> linhas) {
  var s = 0.0;
  for (final h in linhas) {
    if (h.totalAnual != null) s += h.totalAnual!;
  }
  return s;
}

double _somaConsolidadaLinhaResumo(
  CustosHospPlanilhaParse p,
  int indiceLinha,
) {
  final linhas = p.montarResumoPorHospital(indiceLinhaResumo: indiceLinha);
  return _somaLinhasHospital(linhas);
}

double? _somaMacroSegmentoOuPrimeiroTotal(
  CustosHospPlanilhaParse parse,
  int? indiceLinhaTotalNumerado,
  List<CustosHospContaHierarquia> linhasSegmento,
  Set<int> linhasResumoIndices,
) {
  if (indiceLinhaTotalNumerado != null) {
    return _somaConsolidadaLinhaResumo(parse, indiceLinhaTotalNumerado);
  }
  for (final h in linhasSegmento) {
    if (linhasResumoIndices.contains(h.indiceLinha)) {
      return _somaConsolidadaLinhaResumo(parse, h.indiceLinha);
    }
  }
  return null;
}

/// [pct] = 100 × numerador ÷ denominador; [sufixo] ex.: «do total» ou «do conjunto».
String _textoPctFormatado(
  NumberFormat fmtPct,
  double? pct,
  String sufixo,
) {
  if (pct == null) return '— % $sufixo';
  return '${fmtPct.format(pct)}% $sufixo';
}

/// Peso face ao total geral de custeio (mesma base do chip «Total geral» / linha TTC).
String _textoPctDoTotalGeral(NumberFormat fmtPct, double? pct) =>
    _textoPctFormatado(fmtPct, pct, 'do total geral');

/// Coluna «Conta»: conjuntos macro (valor e % do total geral) e explosão por níveis.
class _PainelHierarquiaConta extends StatefulWidget {
  const _PainelHierarquiaConta({
    super.key,
    required this.parse,
    required this.fmt,
    required this.fmtPct,
    required this.hierarquia,
    this.indiceUltimaLinhaCusteio,
    this.indiceLinhaResumoSelecionado,
    this.idMacroSobDestaque,
    required this.onIdMacroSobDestaqueChanged,
    required this.linhasResumoIndices,
    required this.onSelecionarLinhaConta,
  });

  final CustosHospPlanilhaParse parse;
  final NumberFormat fmt;
  final NumberFormat fmtPct;
  final List<CustosHospContaHierarquia> hierarquia;
  final int? indiceUltimaLinhaCusteio;
  final int? indiceLinhaResumoSelecionado;
  final int? idMacroSobDestaque;
  final ValueChanged<int?> onIdMacroSobDestaqueChanged;
  final Set<int> linhasResumoIndices;
  final Future<void> Function(int indiceLinha) onSelecionarLinhaConta;

  @override
  State<_PainelHierarquiaConta> createState() => _PainelHierarquiaContaState();
}

class _PainelHierarquiaContaState extends State<_PainelHierarquiaConta> {
  late Set<int> _expandidos;
  /// Conjuntos macro: chave = [CustosHospContaHierarquia.indiceLinha] da 1.ª linha do segmento.
  late Set<int> _macrosExpandidos;

  @override
  void initState() {
    super.initState();
    _expandidos = <int>{};
    _macrosExpandidos = <int>{};
  }

  void _toggleMacro(int idLinhaPrimeiraDoSegmento) {
    setState(() {
      if (_macrosExpandidos.contains(idLinhaPrimeiraDoSegmento)) {
        _macrosExpandidos.remove(idLinhaPrimeiraDoSegmento);
      } else {
        _macrosExpandidos.add(idLinhaPrimeiraDoSegmento);
      }
    });
  }

  void _toggle(int indiceLinha) {
    setState(() {
      if (_expandidos.contains(indiceLinha)) {
        _expandidos.remove(indiceLinha);
      } else {
        _expandidos.add(indiceLinha);
      }
    });
  }

  /// Soma consolidada da linha TTC / total geral de custeio (denominador único dos %).
  double get _somaTtcReferencia {
    final idx = CustosHospitalaresXlsxParser.indiceLinhaResumoPreferida(
      widget.parse.linhasResumo,
    );
    if (idx == null) return 0;
    return _somaConsolidadaLinhaResumo(widget.parse, idx);
  }

  /// Evita repetir o prefixo «Serviços Médicos » nas rubricas sob um conjunto macro.
  String _rotuloExibicaoRubrica(String rotulo, {required bool sobMacro}) {
    if (!sobMacro) return rotulo;
    final t = rotulo.trim();
    const prefixo = 'Serviços Médicos ';
    if (t.startsWith(prefixo)) return t.substring(prefixo.length);
    return t;
  }

  Widget _buildForest(
    List<CustosHospContaNode> nodes, {
    int? macroContexto,
    double? somaBaseConjuntoParaPct,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final n in nodes)
          _buildNode(
            n,
            macroContexto: macroContexto,
            somaBaseConjuntoParaPct: somaBaseConjuntoParaPct,
          ),
      ],
    );
  }

  Widget _buildNode(
    CustosHospContaNode n, {
    int? macroContexto,
    double? somaBaseConjuntoParaPct,
  }) {
    final temFilhos = n.children.isNotEmpty;
    final id = n.item.indiceLinha;
    final exp = _expandidos.contains(id);
    final sel = widget.indiceLinhaResumoSelecionado == id;
    final podeResumo = widget.linhasResumoIndices.contains(id);
    final theme = Theme.of(context);

    final linhasDados =
        widget.parse.montarResumoPorHospital(indiceLinhaResumo: id);
    final temDadosLinha = linhasDados.isNotEmpty;
    final somaLinha =
        temDadosLinha ? _somaLinhasHospital(linhasDados) : null;
    final somaTtc = _somaTtcReferencia;
    final pctDoTotal = somaLinha != null && somaTtc > 0
        ? 100.0 * somaLinha / somaTtc
        : null;
    final pctDoConjunto = macroContexto != null &&
            somaBaseConjuntoParaPct != null &&
            somaBaseConjuntoParaPct > 0 &&
            somaLinha != null
        ? 100.0 * somaLinha / somaBaseConjuntoParaPct
        : null;
    final usarPctDentroDoConjunto = macroContexto != null &&
        somaBaseConjuntoParaPct != null &&
        somaBaseConjuntoParaPct > 0;

    Color? fundo;
    if (sel) {
      fundo = PedidoCertoTheme.brandNavy.withValues(alpha: 0.12);
    } else if (podeResumo) {
      fundo = Colors.amber.shade50.withValues(alpha: 0.65);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Material(
          color: fundo,
          child: InkWell(
            onTap: () async {
              if (temDadosLinha) {
                if (macroContexto != null) {
                  widget.onIdMacroSobDestaqueChanged(macroContexto);
                }
                await widget.onSelecionarLinhaConta(id);
              } else if (temFilhos) {
                _toggle(id);
              }
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 36,
                    child: temFilhos
                        ? IconButton(
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 36,
                              minHeight: 32,
                            ),
                            icon: Icon(
                              exp ? Icons.expand_more : Icons.chevron_right,
                              size: 22,
                              color: PedidoCertoTheme.brandNavy,
                            ),
                            onPressed: () => _toggle(id),
                            tooltip: exp ? 'Recolher' : 'Expandir',
                          )
                        : const SizedBox(height: 32),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 6, bottom: 4),
                      child: Text(
                        _rotuloExibicaoRubrica(
                          n.item.rotulo,
                          sobMacro: macroContexto != null,
                        ),
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontSize: 12.5,
                          height: 1.3,
                          fontWeight: n.item.isTotalOuSubtotal
                              ? FontWeight.w700
                              : FontWeight.w400,
                          color: podeResumo ? PedidoCertoTheme.brandNavy : null,
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(left: 6, top: 4),
                    child: Text(
                      somaLinha != null ? widget.fmt.format(somaLinha) : '—',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: PedidoCertoTheme.brandNavy,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(left: 6, top: 4),
                    child: Text(
                      usarPctDentroDoConjunto
                          ? _textoPctFormatado(
                              widget.fmtPct,
                              pctDoConjunto,
                              'do conjunto',
                            )
                          : (somaTtc > 0
                              ? _textoPctDoTotalGeral(
                                  widget.fmtPct,
                                  pctDoTotal,
                                )
                              : '— % do total geral'),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurface
                            .withValues(alpha: 0.78),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (temFilhos && exp)
          Padding(
            padding: const EdgeInsets.only(left: 14),
            child: _buildForest(
              n.children,
              macroContexto: macroContexto,
              somaBaseConjuntoParaPct: somaBaseConjuntoParaPct,
            ),
          ),
      ],
    );
  }

  Widget _buildUmMacro(CustosHospSegmentoMacro seg) {
    final theme = Theme.of(context);
    final parse = widget.parse;
    final rebased =
        CustosHospitalaresXlsxParser.rebaseNiveisSegmento(seg.linhas);
    final paraArvore = seg.numeroMacro > 0
        ? CustosHospitalaresXlsxParser.promoverRubricasEntreMacroETotalNoSegmento(
            rebased,
          )
        : rebased;
    final forest =
        CustosHospitalaresXlsxParser.montarArvoreColunaConta(paraArvore);
    if (forest.isEmpty) return const SizedBox.shrink();

    final primeira = rebased.first;
    final idMacro = seg.linhas.first.indiceLinha;
    /// Evita repetir o título do conjunto macro na explosão (já está na linha do cabeçalho).
    final tituloMacro = primeira.rotulo.trim();
    var forestExpandida =
        forest.length == 1 && forest.first.item.indiceLinha == idMacro
            ? forest.first.children
            : forest;
    forestExpandida = forestExpandida
        .where((CustosHospContaNode n) => n.item.rotulo.trim() != tituloMacro)
        .toList();
    final expMacro = _macrosExpandidos.contains(idMacro);

    final idxTtc = CustosHospitalaresXlsxParser.indiceLinhaResumoPreferida(
      parse.linhasResumo,
    );
    final somaTtc =
        idxTtc != null ? _somaConsolidadaLinhaResumo(parse, idxTtc) : 0.0;

    final idxTotal = seg.numeroMacro > 0
        ? CustosHospitalaresXlsxParser.indiceLinhaTotalNumeradoNoSegmento(
            seg.linhas,
            seg.numeroMacro,
          )
        : null;
    final somaVal = _somaMacroSegmentoOuPrimeiroTotal(
      parse,
      idxTotal,
      seg.linhas,
      widget.linhasResumoIndices,
    );
    final pct = somaVal != null && somaTtc > 0
        ? 100.0 * somaVal / somaTtc
        : null;

    final indiceSelResumo = idxTotal;
    final podeResumoLinha = indiceSelResumo != null &&
        widget.linhasResumoIndices.contains(indiceSelResumo);

    final temConteudoExpandir = forest.length > 1 ||
        forest.any((CustosHospContaNode n) => n.children.isNotEmpty);

    final idDest = widget.idMacroSobDestaque;
    final evidenciarComoGrupo =
        idDest == null || idMacro == idDest;

    Color? fundo;
    if (idDest != null && idMacro == idDest) {
      fundo = PedidoCertoTheme.brandNavy.withValues(alpha: 0.12);
    } else if (idDest == null && podeResumoLinha) {
      fundo = Colors.amber.shade50.withValues(alpha: 0.65);
    }

    final corRotulo = evidenciarComoGrupo
        ? (podeResumoLinha ? PedidoCertoTheme.brandNavy : null)
        : theme.colorScheme.onSurface.withValues(alpha: 0.55);
    final corValor = evidenciarComoGrupo
        ? PedidoCertoTheme.brandNavy
        : theme.colorScheme.onSurface.withValues(alpha: 0.55);
    final corPct = evidenciarComoGrupo
        ? theme.colorScheme.onSurface.withValues(alpha: 0.78)
        : theme.colorScheme.onSurface.withValues(alpha: 0.45);

    Future<void> onTapLinha() async {
      final ttc = CustosHospitalaresXlsxParser.indiceLinhaResumoPreferida(
        parse.linhasResumo,
      );
      if (widget.idMacroSobDestaque != null &&
          widget.idMacroSobDestaque == idMacro) {
        widget.onIdMacroSobDestaqueChanged(null);
        if (ttc != null) await widget.onSelecionarLinhaConta(ttc);
        return;
      }
      widget.onIdMacroSobDestaqueChanged(idMacro);
      if (podeResumoLinha) {
        await widget.onSelecionarLinhaConta(indiceSelResumo);
      } else if (temConteudoExpandir) {
        _toggleMacro(idMacro);
      }
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Material(
            color: fundo,
            child: InkWell(
              onTap: onTapLinha,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 36,
                      child: temConteudoExpandir
                          ? IconButton(
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 36,
                                minHeight: 32,
                              ),
                              icon: Icon(
                                expMacro
                                    ? Icons.expand_more
                                    : Icons.chevron_right,
                                size: 22,
                                color: PedidoCertoTheme.brandNavy,
                              ),
                              onPressed: () => _toggleMacro(idMacro),
                              tooltip: expMacro ? 'Recolher' : 'Expandir',
                            )
                          : const SizedBox(height: 32),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 6, bottom: 4),
                        child: Text(
                          primeira.rotulo,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontSize: 12.5,
                            height: 1.3,
                            fontWeight: primeira.isTotalOuSubtotal
                                ? FontWeight.w700
                                : FontWeight.w400,
                            color: corRotulo,
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(left: 6, top: 4),
                      child: Text(
                        somaVal != null ? widget.fmt.format(somaVal) : '—',
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: corValor,
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(left: 6, top: 4),
                      child: Text(
                        somaTtc > 0
                            ? _textoPctDoTotalGeral(widget.fmtPct, pct)
                            : '— % do total geral',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: corPct,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (expMacro && temConteudoExpandir)
            Padding(
              padding: const EdgeInsets.only(left: 14),
              child: _buildForest(
                forestExpandida,
                macroContexto: idMacro,
                somaBaseConjuntoParaPct: somaVal,
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final segmentos = CustosHospitalaresXlsxParser.segmentarConjuntosMacroSes(
      widget.hierarquia,
    );
    final modoListaMacro =
        !(segmentos.length == 1 && segmentos.first.numeroMacro == 0);
    final somaTtcRef = _somaTtcReferencia;
    var somaConjuntosListados = 0.0;
    if (modoListaMacro) {
      for (final seg in segmentos) {
        final idxT = seg.numeroMacro > 0
            ? CustosHospitalaresXlsxParser.indiceLinhaTotalNumeradoNoSegmento(
                seg.linhas,
                seg.numeroMacro,
              )
            : null;
        final s = _somaMacroSegmentoOuPrimeiroTotal(
          widget.parse,
          idxT,
          seg.linhas,
          widget.linhasResumoIndices,
        );
        if (s != null) somaConjuntosListados += s;
      }
    }
    final pctSomaConjuntosListados = modoListaMacro && somaTtcRef > 0
        ? 100.0 * somaConjuntosListados / somaTtcRef
        : null;
    final florestaUnica = modoListaMacro
        ? const <CustosHospContaNode>[]
        : CustosHospitalaresXlsxParser.montarArvoreColunaConta(
            widget.hierarquia,
          );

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
                    modoListaMacro
                        ? 'Coluna «Conta» — conjuntos macro (valor e % do total geral de custeio) e explosão por níveis'
                        : 'Coluna «Conta» — conjuntos macro (valor e % do total geral) e explosão por níveis',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: PedidoCertoTheme.brandNavy,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              modoListaMacro
                  ? 'Cada linha agrupa um bloco da coluna Conta (inclui linhas anteriores ao «1 …» e conjuntos numerados até 99). Nos cabeçalhos, o % é o peso face ao total geral de custeio (mesma base do chip «Total geral» / linha TTC: soma do «Total acumulado» por hospital). '
                      'Ao expandir, cada rubrica mostra o % face ao total daquele conjunto. '
                      'A soma dos valores dos blocos listados (total visível) costuma ser inferior ao TTC — ver linha de rodapé e nota abaixo. '
                      'Com todos os conjuntos destacados, KPIs/tabela/gráfico usam esse total geral. '
                      'Toque num conjunto ou numa rubrica para ver só esse total. Toque de novo na linha TTC na árvore para voltar ao total geral. '
                      'Por defeito os conjuntos aparecem todos destacados; ao tocar num, só esse fica evidenciado. '
                      'Nada vem expandido por defeito.'
                  : 'Expanda cada ramo com «>» para ver rubricas — nada vem aberto por defeito. '
                      'Cada linha mostra valor e % do total geral (linha TTC); toque para alimentar a tabela e o gráfico.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.72),
                height: 1.35,
              ),
            ),
            if (widget.indiceUltimaLinhaCusteio != null) ...[
              const SizedBox(height: 6),
              Text(
                'Até custeio (linha ${widget.indiceUltimaLinhaCusteio}); investimentos (IRE/IRC) abaixo não entram nesta lista.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.outline,
                ),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(
                  Icons.unfold_more_outlined,
                  size: 18,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    modoListaMacro
                        ? 'Conjuntos macro e rubricas'
                        : 'Explosão da conta — expanda os níveis',
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.8),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (modoListaMacro &&
                somaTtcRef > 0 &&
                pctSomaConjuntosListados != null) ...[
              Text(
                'Soma de todos os blocos listados (incl. linhas antes do 1.º número): ${widget.fmt.format(somaConjuntosListados)} '
                '— ${widget.fmtPct.format(pctSomaConjuntosListados)}% do total geral (TTC). '
                'O restante do custeio está em linhas da planilha fora destes blocos.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.outline,
                  fontStyle: FontStyle.italic,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 8),
            ],
            SizedBox(
              height: modoListaMacro ? 420 : 320,
              child: Scrollbar(
                thumbVisibility: true,
                child: SingleChildScrollView(
                  child: modoListaMacro
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final seg in segmentos) _buildUmMacro(seg),
                            if (somaConjuntosListados > 0) ...[
                              const SizedBox(height: 4),
                              Material(
                                color: Colors.grey.shade200,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 8,
                                    horizontal: 4,
                                  ),
                                  child: Row(
                                    children: [
                                      const SizedBox(width: 36),
                                      Expanded(
                                        child: Text(
                                          'TOTAL VISÍVEL (soma dos blocos listados)',
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 12.5,
                                            color: PedidoCertoTheme.brandNavy,
                                          ),
                                        ),
                                      ),
                                      Padding(
                                        padding:
                                            const EdgeInsets.only(left: 6),
                                        child: Text(
                                          widget.fmt
                                              .format(somaConjuntosListados),
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                            fontWeight: FontWeight.w800,
                                            color: PedidoCertoTheme.brandNavy,
                                          ),
                                        ),
                                      ),
                                      Padding(
                                        padding:
                                            const EdgeInsets.only(left: 6),
                                        child: Text(
                                          pctSomaConjuntosListados != null
                                              ? '100% dos blocos listados · '
                                                  '${widget.fmtPct.format(pctSomaConjuntosListados)}% do total geral'
                                              : '100% dos blocos listados',
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                            color: theme.colorScheme.onSurface
                                                .withValues(alpha: 0.78),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ],
                        )
                      : _buildForest(florestaUnica),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Soma mensal de todas as unidades para a linha de totais selecionada (linha do tempo).
class _GraficoLinhaTempoConsolidado extends StatelessWidget {
  const _GraficoLinhaTempoConsolidado({
    required this.parse,
    required this.indiceLinha,
    required this.fmt,
  });

  final CustosHospPlanilhaParse parse;
  final int indiceLinha;
  final NumberFormat fmt;

  @override
  Widget build(BuildContext context) {
    final linhas =
        parse.montarResumoPorHospital(indiceLinhaResumo: indiceLinha);
    final meses = parse.rotulosMeses;
    final n = meses.length;
    if (n == 0 || linhas.isEmpty) return const SizedBox.shrink();

    final totaisMes = List<double>.filled(n, 0);
    for (final h in linhas) {
      for (var i = 0; i < n; i++) {
        final v = i < h.valoresMeses.length ? h.valoresMeses[i] : null;
        if (v != null) totaisMes[i] += v;
      }
    }

    final maxY = totaisMes.fold<double>(0, (a, b) => a > b ? a : b);
    final topY = maxY <= 0 ? 1.0 : maxY * 1.12;
    final theme = Theme.of(context);
    final fmtEixo = NumberFormat.compactCurrency(
      locale: 'pt_BR',
      symbol: 'R\$',
      decimalDigits: maxY >= 1e6 ? 1 : 0,
    );
    final spots = <FlSpot>[
      for (var i = 0; i < n; i++) FlSpot(i.toDouble(), totaisMes[i]),
    ];
    final barLinhaTempo = LineChartBarData(
      spots: spots,
      isCurved: true,
      curveSmoothness: 0.22,
      color: PedidoCertoTheme.brandGreen,
      barWidth: 3,
      isStrokeCapRound: true,
      dotData: const FlDotData(show: true),
      belowBarData: BarAreaData(
        show: true,
        color: PedidoCertoTheme.brandGreen.withValues(alpha: 0.12),
      ),
    );

    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: const BorderSide(color: PedidoCertoTheme.borderGray),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 14, 12, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.show_chart,
                    color: PedidoCertoTheme.brandNavy, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Linha do tempo — consolidado mensal (soma de todas as unidades)',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: PedidoCertoTheme.brandNavy,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Mesma linha de totais da tabela abaixo; eixo Y = soma dos valores mensais de cada hospital.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.outline,
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 268,
              child: LineChart(
                LineChartData(
                  minX: 0,
                  maxX: (n - 1).toDouble(),
                  minY: 0,
                  maxY: topY,
                  clipData: const FlClipData.none(),
                  lineTouchData: LineTouchData(
                    enabled: true,
                    touchTooltipData: LineTouchTooltipData(
                      getTooltipItems: (touched) {
                        final out = <LineTooltipItem>[];
                        for (final t in touched) {
                          final i = t.x.toInt();
                          if (i < 0 || i >= n) continue;
                          out.add(
                            LineTooltipItem(
                              '${meses[i]}\n${fmt.format(totaisMes[i])}',
                              const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                              ),
                            ),
                          );
                        }
                        return out;
                      },
                    ),
                  ),
                  showingTooltipIndicators: [
                    for (var i = 0; i < n; i++)
                      ShowingTooltipIndicators([
                        LineBarSpot(barLinhaTempo, 0, spots[i]),
                      ]),
                  ],
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    horizontalInterval: topY > 0 ? topY / 4 : 1,
                  ),
                  borderData: FlBorderData(
                    show: true,
                    border: Border.all(color: Colors.grey.shade400),
                  ),
                  titlesData: FlTitlesData(
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 64,
                        interval: topY > 0 ? topY / 4 : 1,
                        getTitlesWidget: (v, meta) {
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: Text(
                              fmtEixo.format(v),
                              style: const TextStyle(fontSize: 9),
                              textAlign: TextAlign.right,
                            ),
                          );
                        },
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 28,
                        interval: 1,
                        getTitlesWidget: (v, meta) {
                          final i = v.round();
                          if (i < 0 || i >= n) {
                            return const SizedBox.shrink();
                          }
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              meses[i],
                              style: const TextStyle(fontSize: 10),
                            ),
                          );
                        },
                      ),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                  ),
                  lineBarsData: [barLinhaTempo],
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
    final linhas =
        parse.montarResumoPorHospital(indiceLinhaResumo: indiceLinha);
    if (linhas.isEmpty) return const SizedBox.shrink();
    final nMeses = parse.rotulosMeses.length;
    var totalGeral = 0.0;
    var pendentes = 0;
    for (final h in linhas) {
      if (h.pendente) pendentes++;
      if (h.totalAnual != null) totalGeral += h.totalAnual!;
    }
    final media = nMeses > 0 ? totalGeral / nMeses : 0.0;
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
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 20, color: PedidoCertoTheme.brandNavy),
                const SizedBox(width: 8),
              ],
              ConstrainedBox(
                constraints: const BoxConstraints(
                  minWidth: 140,
                  maxWidth: 300,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      maxLines: 3,
                      softWrap: true,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color:
                            theme.colorScheme.onSurface.withValues(alpha: 0.78),
                        fontWeight: FontWeight.w600,
                        height: 1.25,
                        letterSpacing: 0.15,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      valor,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: PedidoCertoTheme.brandNavy,
                      ),
                    ),
                  ],
                ),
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
        chip('Hospitais no relatório', '${linhas.length}',
            icon: Icons.local_hospital_outlined),
        chip(
          'Total geral (soma do «Total acumulado» de cada hospital)',
          fmt.format(totalGeral),
          icon: Icons.payments_outlined,
        ),
        chip(
          'Média mensal (total geral ÷ $nMeses meses)',
          fmt.format(media),
          icon: Icons.analytics_outlined,
        ),
        chip(
          'Unidades sem valor (pendentes)',
          '$pendentes',
          icon: Icons.warning_amber_outlined,
        ),
        chip(
          'Linhas de totais disponíveis (coluna «Conta»)',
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
    final linhas =
        parse.montarResumoPorHospital(indiceLinhaResumo: indiceLinha);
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
    final dataStyle =
        Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 11.5);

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
          ...totaisMes
              .map((t) => cell(fmt.format(t), right: true, total: true)),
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

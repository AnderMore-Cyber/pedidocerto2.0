import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

import '../../../modules/usuarios/models/usuario_model.dart';
import '../../../utils/input_formatters.dart';
import '../domain/liminar_models.dart';
import 'sis_liminar_pdf_export.dart';
import 'sis_liminar_theme.dart';

/// Pré-visualização do PDF da liminar antes de imprimir ou compartilhar.
Future<void> showLiminarPdfPreviewDialog(
  BuildContext context, {
  required Liminar liminar,
  UsuarioModel? usuarioLogado,
  List<LiminarSetor> setoresTitulosPastas = const [],
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) => _LiminarPdfPreview(
      liminar: liminar,
      emitidoPorNome: usuarioLogado?.nome.trim().isNotEmpty == true
          ? usuarioLogado!.nome.trim()
          : null,
      emitidoPorMatricula: usuarioLogado?.matricula?.trim().isNotEmpty == true
          ? usuarioLogado!.matricula!.trim()
          : null,
      setoresTitulosPastas: setoresTitulosPastas,
    ),
  );
}

class _LiminarPdfPreview extends StatefulWidget {
  const _LiminarPdfPreview({
    required this.liminar,
    this.emitidoPorNome,
    this.emitidoPorMatricula,
    this.setoresTitulosPastas = const [],
  });

  final Liminar liminar;
  final String? emitidoPorNome;
  final String? emitidoPorMatricula;
  final List<LiminarSetor> setoresTitulosPastas;

  @override
  State<_LiminarPdfPreview> createState() => _LiminarPdfPreviewState();
}

class _LiminarPdfPreviewState extends State<_LiminarPdfPreview> {
  Uint8List? _bytes;
  Object? _erro;

  @override
  void initState() {
    super.initState();
    _gerar();
  }

  Future<void> _gerar() async {
    try {
      final b = await gerarPdfLiminarResumo(
        widget.liminar,
        emitidoPorNome: widget.emitidoPorNome,
        emitidoPorMatricula: widget.emitidoPorMatricula,
        setoresTitulosPastas: widget.setoresTitulosPastas,
      );
      if (mounted) setState(() => _bytes = b);
    } catch (e) {
      if (mounted) setState(() => _erro = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    var fileSlug = widget.liminar.processoSigadoc.trim();
    if (fileSlug.isEmpty) {
      final jud =
          digitosNumeroProcessoJudicial(widget.liminar.processoJudicial);
      fileSlug = jud.length == 20
          ? jud
          : (widget.liminar.protocoloRegistro?.trim() ?? '');
    }
    if (fileSlug.isEmpty) fileSlug = widget.liminar.id;
    final safe = fileSlug.replaceAll(RegExp(r'[^\w\-/]'), '_');
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 960,
          maxHeight: MediaQuery.sizeOf(context).height * 0.92,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Material(
              color: Colors.white,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
                child: Row(
                  children: [
                    const Icon(Icons.picture_as_pdf,
                        color: SisLiminarTheme.primaryBlue),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Pré-visualização — impressão da liminar',
                            style: TextStyle(
                                fontWeight: FontWeight.w800, fontSize: 16),
                          ),
                          Text(
                            'Revise os dados, o trâmite por pasta e o histórico antes de imprimir.',
                            style: TextStyle(
                                fontSize: 12, color: Colors.grey.shade700),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Fechar',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: _erro != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          'Não foi possível gerar o PDF: $_erro',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              color: Theme.of(context).colorScheme.error),
                        ),
                      ),
                    )
                  : _bytes == null
                      ? const Center(child: CircularProgressIndicator())
                      : PdfPreview(
                          build: (_) async => _bytes!,
                          pdfFileName:
                              'liminar_$safe.pdf',
                          initialPageFormat: PdfPageFormat.a4,
                          canChangePageFormat: false,
                          canChangeOrientation: false,
                          canDebug: false,
                          allowPrinting: true,
                          allowSharing: true,
                          maxPageWidth: 720,
                        ),
            ),
          ],
        ),
      ),
    );
  }
}

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

import '../../modules/gestao_projetos/models/gestao_projetos_models.dart';
import '../../modules/gestao_projetos/services/tap_pdf_export_service.dart';
import '../../modules/usuarios/repositories/usuario_repository.dart';
import '../../theme/pedido_certo_theme.dart';
import '../portal/portal_mapa_fundo.dart';

/// Pré-visualização do TAP antes de imprimir ou compartilhar o PDF.
class TapPdfPreviewScreen extends StatefulWidget {
  const TapPdfPreviewScreen({
    super.key,
    required this.projeto,
    required this.arvore,
    required this.pdfFileName,
  });

  final ProjectModel projeto;
  final ProjectTree? arvore;
  final String pdfFileName;

  @override
  State<TapPdfPreviewScreen> createState() => _TapPdfPreviewScreenState();
}

class _TapPdfPreviewScreenState extends State<TapPdfPreviewScreen> {
  Uint8List? _bytes;
  Object? _erro;

  @override
  void initState() {
    super.initState();
    _gerar();
  }

  Future<void> _gerar() async {
    try {
      final usuarioRepo = UsuarioRepository();
      final p = widget.projeto;
      String? nomePat;
      String? nomeGer;
      if (p.patrocinadorId != null) {
        nomePat =
            (await usuarioRepo.getUsuarioById(p.patrocinadorId!))?.nome;
      } else {
        final m = p.patrocinadorNomeManual?.trim();
        if (m != null && m.isNotEmpty) nomePat = m;
      }
      if (p.gerenteProjetoId != null) {
        nomeGer =
            (await usuarioRepo.getUsuarioById(p.gerenteProjetoId!))?.nome;
      } else {
        final m = p.gerenteProjetoNomeManual?.trim();
        if (m != null && m.isNotEmpty) nomeGer = m;
      }
      final b = await TapPdfExportService.gerar(
        projeto: widget.projeto,
        arvore: widget.arvore,
        nomePatrocinador: nomePat,
        nomeGerente: nomeGer,
      );
      if (mounted) setState(() => _bytes = b);
    } catch (e) {
      if (mounted) setState(() => _erro = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFE8EEF4),
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Pré-visualização do TAP'),
            Text(
              'Revise o documento e use Imprimir ou Compartilhar abaixo.',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w400,
                color: Colors.grey.shade700,
              ),
            ),
          ],
        ),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        foregroundColor: const Color(0xFF0F172A),
        elevation: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: PedidoCertoTheme.borderGray.withValues(alpha: 0.5)),
        ),
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          const IgnorePointer(child: PortalMapaFundo()),
          if (_erro != null)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Não foi possível montar o PDF: $_erro',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            )
          else if (_bytes == null)
            const Center(child: CircularProgressIndicator())
          else
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: PedidoCertoTheme.borderGray.withValues(alpha: 0.45),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: PedidoCertoTheme.brandNavy.withValues(alpha: 0.07),
                        blurRadius: 28,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(13),
                    child: PdfPreview(
                      build: (_) async => _bytes!,
                      pdfFileName: widget.pdfFileName,
                      initialPageFormat: PdfPageFormat.a4,
                      canChangePageFormat: false,
                      canChangeOrientation: false,
                      canDebug: false,
                      allowPrinting: true,
                      allowSharing: true,
                      previewPageMargin: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      scrollViewDecoration: const BoxDecoration(color: Color(0xFFF1F5F9)),
                      actionBarTheme: const PdfActionBarTheme(
                        alignment: WrapAlignment.center,
                        actionSpacing: 20,
                      ),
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

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../../modules/gestao_projetos/services/team_fundo_storage_service.dart';

/// Imagem de fundo do time: envio pelo computador e remoção explícita.
/// A URL fica só no [controller] (preenchida pelo upload); não há colagem manual de link.
class TeamFundoImagemTimeDialogField extends StatefulWidget {
  const TeamFundoImagemTimeDialogField({
    super.key,
    required this.controller,
    required this.textFieldDecoration,
  });

  final TextEditingController controller;
  final InputDecoration textFieldDecoration;

  @override
  State<TeamFundoImagemTimeDialogField> createState() =>
      _TeamFundoImagemTimeDialogFieldState();
}

class _TeamFundoImagemTimeDialogFieldState
    extends State<TeamFundoImagemTimeDialogField> {
  bool _uploading = false;
  final _svc = TeamFundoStorageService();

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onController);
  }

  @override
  void didUpdateWidget(covariant TeamFundoImagemTimeDialogField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onController);
      widget.controller.addListener(_onController);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onController);
    super.dispose();
  }

  void _onController() {
    if (mounted) setState(() {});
  }

  Future<void> _subir() async {
    setState(() => _uploading = true);
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.image,
        allowMultiple: false,
        withData: true,
      );
      if (!mounted) return;
      if (result == null || result.files.isEmpty) {
        setState(() => _uploading = false);
        return;
      }
      final f = result.files.single;
      final bytes = f.bytes;
      if (bytes == null || bytes.isEmpty) {
        setState(() => _uploading = false);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Não foi possível ler o arquivo (tente outro ou menor).'),
            ),
          );
        }
        return;
      }
      final url = await _svc.uploadImagemFundo(bytes, f.name);
      if (!mounted) return;
      widget.controller.text = url;
      setState(() => _uploading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Imagem enviada. Salve o time para aplicar.'),
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() => _uploading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro no upload: $e')),
        );
      }
    }
  }

  void _remover() {
    widget.controller.clear();
  }

  @override
  Widget build(BuildContext context) {
    final dec = widget.textFieldDecoration;
    final url = widget.controller.text.trim();
    final temImagem = url.isNotEmpty;

    return InputDecorator(
      decoration: dec.copyWith(
        hintText: null,
        helperMaxLines: dec.helperMaxLines ?? 3,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (temImagem) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                height: 96,
                width: double.infinity,
                child: Image.network(
                  url,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => ColoredBox(
                    color: Colors.grey.shade300,
                    child: Icon(
                      Icons.broken_image_outlined,
                      color: Colors.grey.shade600,
                      size: 40,
                    ),
                  ),
                  loadingBuilder: (context, child, progress) {
                    if (progress == null) return child;
                    return ColoredBox(
                      color: Colors.grey.shade200,
                      child: const Center(
                        child: SizedBox(
                          width: 28,
                          height: 28,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _uploading ? null : _remover,
                icon: const Icon(Icons.delete_outline, size: 20),
                label: const Text('Remover imagem'),
              ),
            ),
            const SizedBox(height: 4),
          ],
          OutlinedButton.icon(
            onPressed: _uploading ? null : _subir,
            icon: _uploading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.cloud_upload_outlined, size: 20),
            label: Text(_uploading ? 'Enviando...' : 'Subir imagem do computador'),
          ),
        ],
      ),
    );
  }
}

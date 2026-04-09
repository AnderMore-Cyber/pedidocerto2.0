import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../../modules/gestao_projetos/services/team_fundo_storage_service.dart';

/// Campo de URL + botão para enviar imagem ao Supabase Storage e preencher a URL.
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
          content: Text('Imagem enviada. Confira o campo e salve o time.'),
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

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: widget.controller,
          decoration: widget.textFieldDecoration,
          keyboardType: TextInputType.url,
        ),
        const SizedBox(height: 8),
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
    );
  }
}

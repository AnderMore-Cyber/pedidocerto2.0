import 'package:flutter/material.dart';

/// Ícone "?" que abre um diálogo explicando o campo ou o conceito na lista.
class SisLiminarAjudaCampo extends StatelessWidget {
  const SisLiminarAjudaCampo({
    super.key,
    required this.titulo,
    required this.texto,
    this.size = 18,
  });

  final String titulo;
  final String texto;
  final double size;

  static Future<void> mostrar(
    BuildContext context, {
    required String titulo,
    required String texto,
  }) {
    return showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(titulo),
        content: SingleChildScrollView(
          child: Text(texto, style: const TextStyle(height: 1.45)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Fechar'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'O que é isto?',
      icon: Icon(Icons.help_outline, size: size),
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      constraints: BoxConstraints(
        minWidth: size + 10,
        minHeight: size + 10,
      ),
      onPressed: () => mostrar(context, titulo: titulo, texto: texto),
    );
  }
}

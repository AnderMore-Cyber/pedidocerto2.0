import 'package:flutter/material.dart';

import '../modules/sistema/modulo_sistema.dart';

String _rotuloCurtoModulo(String id) {
  switch (id) {
    case ModuloSistema.sigmaH:
      return 'Sigma-H';
    case ModuloSistema.projetosSes:
      return 'Projetos';
    case ModuloSistema.juridicaSes:
      return 'Jurídica';
    case ModuloSistema.pessoasSes:
      return 'Pessoas';
    case ModuloSistema.fluxoIsometrico:
      return 'Fluxos';
    default:
      return ModuloSistema.titulo(id);
  }
}

/// Ao aprovar cadastro pendente: pergunta quais módulos do portal liberar.
/// Devolve os ids selecionados, ou `null` se cancelar.
Future<Set<String>?> mostrarDialogAprovarUsuarioCadastroModulos(
  BuildContext context, {
  required String nomeUsuario,
  required List<String> modulosSolicitados,
}) {
  return showDialog<Set<String>>(
    context: context,
    builder: (ctx) {
      final selecionado = <String, bool>{};
      for (final m in ModuloSistema.todosModulosPortal) {
        if (modulosSolicitados.isNotEmpty) {
          selecionado[m] = modulosSolicitados.contains(m);
        } else {
          selecionado[m] = true;
        }
      }
      return StatefulBuilder(
        builder: (ctx, setS) {
          return AlertDialog(
            title: const Text('Aprovar cadastro'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Selecione os módulos do portal para liberar a «$nomeUsuario»:',
                    style: Theme.of(ctx).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 12),
                  ...ModuloSistema.todosModulosPortal.map(
                    (m) => CheckboxListTile(
                      value: selecionado[m] ?? false,
                      onChanged: (v) {
                        setS(() => selecionado[m] = v ?? false);
                      },
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      secondary: Icon(ModuloSistema.icone(m), size: 22),
                      title: Text(
                        _rotuloCurtoModulo(m),
                        style: Theme.of(ctx).textTheme.titleSmall,
                      ),
                      subtitle: Text(
                        ModuloSistema.titulo(m),
                        style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                              color: Theme.of(ctx).colorScheme.outline,
                            ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () {
                  final escolhidos = selecionado.entries
                      .where((e) => e.value)
                      .map((e) => e.key)
                      .toSet();
                  Navigator.of(ctx).pop(escolhidos);
                },
                child: const Text('Aprovar'),
              ),
            ],
          );
        },
      );
    },
  );
}

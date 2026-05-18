import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../../../../modules/usuarios/models/usuario_model.dart';
import '../../domain/liminar_subpastas.dart';
import '../sis_liminar_theme.dart';

String? _nomeUsuario(List<UsuarioModel> usuarios, String id) {
  for (final u in usuarios) {
    if (u.id != null && u.id == id) return u.nome;
  }
  return null;
}

/// Editor simples da árvore em dois níveis (grupo → folhas) para um setor de pasta.
class SisLiminarSubpastasArvoreEditor extends StatelessWidget {
  const SisLiminarSubpastasArvoreEditor({
    super.key,
    required this.titulo,
    required this.subtitulo,
    required this.ehArvoreAssessor,
    required this.niveis,
    required this.onChanged,
    required this.readOnly,
    required this.usuariosJuridico,
    required this.todosUsuariosParaNome,
  });

  final String titulo;
  final String subtitulo;
  final bool ehArvoreAssessor;

  /// Lista mutável apenas via [onChanged].
  final List<LiminarSubpastaNivel1> niveis;
  final ValueChanged<List<LiminarSubpastaNivel1>> onChanged;
  final bool readOnly;
  final List<UsuarioModel> usuariosJuridico;
  final List<UsuarioModel> todosUsuariosParaNome;

  static const _uuid = Uuid();

  Future<void> _pickUsuario(
    BuildContext context,
    String tituloSheet,
    List<String> jaEscolhidos,
    void Function(String id) onAdd,
  ) async {
    final dispo = usuariosJuridico
        .where((u) =>
            u.id != null && u.id!.isNotEmpty && !jaEscolhidos.contains(u.id))
        .toList();
    if (dispo.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(
            usuariosJuridico.isEmpty
                ? 'Nenhum usuário elegível para adicionar.'
                : 'Todos os usuários já foram adicionados nesta folha.',
            style: const TextStyle(color: Colors.white, height: 1.35),
          ),
        ),
      );
      return;
    }
    final escolhido = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Text(
                tituloSheet,
                style: Theme.of(ctx)
                    .textTheme
                    .titleSmall
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            SizedBox(
              height: 280,
              child: ListView.builder(
                itemCount: dispo.length,
                itemBuilder: (c, i) {
                  final u = dispo[i];
                  return ListTile(
                    title: Text(u.nome),
                    subtitle: u.email != null && u.email!.trim().isNotEmpty
                        ? Text(u.email!,
                            maxLines: 1, overflow: TextOverflow.ellipsis)
                        : null,
                    onTap: () => Navigator.pop(ctx, u.id),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
    if (escolhido != null && escolhido.isNotEmpty) {
      onAdd(escolhido);
    }
  }

  void _setNiveis(List<LiminarSubpastaNivel1> v) => onChanged(List.of(v));

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: SisLiminarTheme.pageBg,
        borderRadius: BorderRadius.circular(SisLiminarTheme.radiusSm),
        border: Border.all(color: SisLiminarTheme.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            titulo,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF0F172A),
                ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitulo,
            style: TextStyle(
              fontSize: 12,
              height: 1.4,
              color: Colors.grey.shade800,
            ),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: readOnly
                  ? null
                  : () {
                      final novo = List<LiminarSubpastaNivel1>.from(niveis)
                        ..add(
                          LiminarSubpastaNivel1(
                            id: _uuid.v4(),
                            titulo: 'Novo grupo',
                            filhos: const [],
                          ),
                        );
                      _setNiveis(novo);
                    },
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Adicionar grupo (nível 1)'),
            ),
          ),
          const SizedBox(height: 12),
          if (niveis.isEmpty)
            Text(
              'Nenhum grupo cadastrado — o módulo usa só os vínculos gerais da pasta.',
              style: TextStyle(
                fontSize: 12,
                fontStyle: FontStyle.italic,
                color: Colors.grey.shade700,
              ),
            )
          else
            ...[
              for (var ni = 0; ni < niveis.length; ni++)
                _cartaoNivel1(context, ni),
            ],
        ],
      ),
    );
  }

  Widget _cartaoNivel1(BuildContext context, int ni) {
    final n1 = niveis[ni];
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: Colors.grey.shade300),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    key: ValueKey('n1-${n1.id}-titulo'),
                    initialValue: n1.titulo,
                    readOnly: readOnly,
                    decoration: const InputDecoration(
                      labelText: 'Grupo (nível 1)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onChanged: readOnly
                        ? null
                        : (t) {
                            final cp = List<LiminarSubpastaNivel1>.from(niveis);
                            cp[ni] = cp[ni].copyWith(titulo: t);
                            _setNiveis(cp);
                          },
                  ),
                ),
                IconButton(
                  tooltip: 'Remover grupo',
                  onPressed: readOnly
                      ? null
                      : () {
                          final cp = List<LiminarSubpastaNivel1>.from(niveis)
                            ..removeAt(ni);
                          _setNiveis(cp);
                        },
                  icon: const Icon(Icons.delete_outline_rounded),
                  color: Colors.red.shade700,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: readOnly
                    ? null
                    : () {
                        final cp = List<LiminarSubpastaNivel1>.from(niveis);
                        final filhos = List<LiminarSubpastaFolha>.from(
                            cp[ni].filhos)
                          ..add(
                            LiminarSubpastaFolha(
                              id: _uuid.v4(),
                              titulo: 'Nova subpasta',
                            ),
                          );
                        cp[ni] = cp[ni].copyWith(filhos: filhos);
                        _setNiveis(cp);
                      },
                icon: const Icon(Icons.post_add_outlined, size: 18),
                label: const Text('Adicionar subpasta (nível 2)'),
              ),
            ),
            const SizedBox(height: 8),
            if (n1.filhos.isEmpty)
              Text(
                'Sem subpastas neste grupo.',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
              )
            else
              for (var fi = 0; fi < n1.filhos.length; fi++)
                _linhaFolha(context, ni, fi),
          ],
        ),
      ),
    );
  }

  Widget _linhaFolha(BuildContext context, int ni, int fi) {
    final folha = niveis[ni].filhos[fi];
    final ids = ehArvoreAssessor
        ? folha.assessoresPastaUsuarioIds
        : folha.responsaveisSetorUsuarioIds;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      key: ValueKey('f-${folha.id}-titulo'),
                      initialValue: folha.titulo,
                      readOnly: readOnly,
                      decoration: const InputDecoration(
                        labelText: 'Subpasta (nível 2)',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      onChanged: readOnly
                          ? null
                          : (t) {
                              final cp = List<LiminarSubpastaNivel1>.from(niveis);
                              final filhos =
                                  List<LiminarSubpastaFolha>.from(cp[ni].filhos);
                              filhos[fi] = filhos[fi].copyWith(titulo: t);
                              cp[ni] = cp[ni].copyWith(filhos: filhos);
                              _setNiveis(cp);
                            },
                    ),
                  ),
                  IconButton(
                    tooltip: 'Remover subpasta',
                    onPressed: readOnly
                        ? null
                        : () {
                            final cp = List<LiminarSubpastaNivel1>.from(niveis);
                            final filhos =
                                List<LiminarSubpastaFolha>.from(cp[ni].filhos)
                                  ..removeAt(fi);
                            cp[ni] = cp[ni].copyWith(filhos: filhos);
                            _setNiveis(cp);
                          },
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                ehArvoreAssessor
                    ? 'Assessores desta subpasta (vazio = herda da pasta)'
                    : 'Responsáveis desta subpasta (vazio = herda do setor)',
                style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final id in ids)
                    InputChip(
                      label: Text(
                        _nomeUsuario(todosUsuariosParaNome, id) ?? id,
                        style: const TextStyle(fontSize: 12),
                      ),
                      onDeleted: readOnly
                          ? null
                          : () {
                              final cp =
                                  List<LiminarSubpastaNivel1>.from(niveis);
                              final filhos =
                                  List<LiminarSubpastaFolha>.from(cp[ni].filhos);
                              final f = filhos[fi];
                              filhos[fi] = ehArvoreAssessor
                                  ? f.copyWith(
                                      assessoresPastaUsuarioIds: [
                                        for (final x in f.assessoresPastaUsuarioIds)
                                          if (x != id) x,
                                      ],
                                    )
                                  : f.copyWith(
                                      responsaveisSetorUsuarioIds: [
                                        for (final x in f.responsaveisSetorUsuarioIds)
                                          if (x != id) x,
                                      ],
                                    );
                              cp[ni] = cp[ni].copyWith(filhos: filhos);
                              _setNiveis(cp);
                            },
                    ),
                ],
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: readOnly
                      ? null
                      : () => _pickUsuario(
                            context,
                            ehArvoreAssessor
                                ? 'Adicionar assessor à subpasta'
                                : 'Adicionar responsável à subpasta',
                            ids,
                            (nid) {
                              final cp =
                                  List<LiminarSubpastaNivel1>.from(niveis);
                              final filhos =
                                  List<LiminarSubpastaFolha>.from(cp[ni].filhos);
                              final f = filhos[fi];
                              filhos[fi] = ehArvoreAssessor
                                  ? f.copyWith(
                                      assessoresPastaUsuarioIds: [
                                        ...f.assessoresPastaUsuarioIds,
                                        nid,
                                      ],
                                    )
                                  : f.copyWith(
                                      responsaveisSetorUsuarioIds: [
                                        ...f.responsaveisSetorUsuarioIds,
                                        nid,
                                      ],
                                    );
                              cp[ni] = cp[ni].copyWith(filhos: filhos);
                              _setNiveis(cp);
                            },
                          ),
                  icon: const Icon(Icons.person_add_alt_1_outlined, size: 18),
                  label: const Text('Adicionar usuário'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

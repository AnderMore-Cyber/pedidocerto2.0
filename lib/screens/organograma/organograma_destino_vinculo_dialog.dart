import 'package:flutter/material.dart';

import '../../modules/unidades_lotacao/models/secretaria_model.dart';
import 'organograma_tree.dart';

/// Destino: sempre [secretariaId]; [setorId] opcional (só para unidades hospitalares).
class DestinoVinculoSecretariaSetor {
  const DestinoVinculoSecretariaSetor({
    required this.secretariaId,
    this.setorId,
  });

  final String secretariaId;
  final String? setorId;
}

Future<DestinoVinculoSecretariaSetor?> showDestinoVinculoSecretariaSetorDialog(
  BuildContext context,
  OrganogramaData data, {
  String title = 'Escolher vínculo',
}) {
  return showDialog<DestinoVinculoSecretariaSetor>(
    context: context,
    builder: (ctx) => _DialogoDestinoVinculo(
      data: data,
      title: title,
    ),
  );
}

class _DialogoDestinoVinculo extends StatefulWidget {
  const _DialogoDestinoVinculo({
    required this.data,
    required this.title,
  });

  final OrganogramaData data;
  final String title;

  @override
  State<_DialogoDestinoVinculo> createState() => _DialogoDestinoVinculoState();
}

class _DialogoDestinoVinculoState extends State<_DialogoDestinoVinculo> {
  final _q = TextEditingController();

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  List<SecretariaModel> get _secretariasFiltradas {
    final lista = widget.data.secretarias;
    final t = _q.text.trim().toLowerCase();
    if (t.isEmpty) return lista;
    return lista.where((s) {
      final nome = s.nome.toLowerCase();
      final sigla = (s.sigla ?? '').toLowerCase();
      return nome.contains(t) || sigla.contains(t);
    }).toList();
  }

  void _pop(DestinoVinculoSecretariaSetor d) {
    Navigator.pop(context, d);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 500,
        height: 460,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _q,
              decoration: const InputDecoration(
                hintText: 'Buscar secretaria por nome ou sigla…',
                prefixIcon: Icon(Icons.search),
                isDense: true,
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: _secretariasFiltradas.isEmpty
                  ? Center(
                      child: Text(
                        'Nenhuma secretaria encontrada.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.outline,
                        ),
                      ),
                    )
                  : ListView.builder(
                      itemCount: _secretariasFiltradas.length,
                      itemBuilder: (context, i) {
                        final s = _secretariasFiltradas[i];
                        if (s.id == null) return const SizedBox.shrink();
                        if (s.isCentroLogisticoOrganograma) {
                          return Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              leading: Icon(Icons.warehouse_outlined,
                                  color: theme.colorScheme.secondary),
                              title: Text(s.nome),
                              subtitle: const Text(
                                'Centro logístico — vínculo apenas à secretaria',
                              ),
                              onTap: () => _pop(DestinoVinculoSecretariaSetor(
                                secretariaId: s.id!,
                              )),
                            ),
                          );
                        }
                        return _BlocoSecretaria(
                          secretaria: s,
                          data: widget.data,
                          onEscolher: _pop,
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
      ],
    );
  }
}

class _BlocoSecretaria extends StatelessWidget {
  const _BlocoSecretaria({
    required this.secretaria,
    required this.data,
    required this.onEscolher,
  });

  final SecretariaModel secretaria;
  final OrganogramaData data;
  final void Function(DestinoVinculoSecretariaSetor) onEscolher;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sid = secretaria.id!;
    final adjuntas = data.adjuntasBySecretaria[sid] ?? [];
    final unidades = data.unidadesBySecretaria[sid] ?? [];

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ExpansionTile(
        leading: Icon(Icons.business_center,
            color: theme.colorScheme.primary, size: 22),
        title: Text(
          secretaria.nome,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: secretaria.sigla != null && secretaria.sigla!.isNotEmpty
            ? Text(secretaria.sigla!)
            : null,
        children: [
          ListTile(
            dense: true,
            leading: const Icon(Icons.account_balance, size: 20),
            title: const Text('Somente esta secretaria'),
            subtitle: const Text(
              'Sem vínculo a setor específico (recomendado para adjuntas)',
            ),
            onTap: () => onEscolher(DestinoVinculoSecretariaSetor(
              secretariaId: sid,
            )),
          ),
          if (adjuntas.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 8, top: 4),
              child: Text(
                'Secretarias adjuntas e setores',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ...adjuntas.map((a) {
            if (a.id == null) return const SizedBox.shrink();
            final setores = data.setoresByAdjunta[a.id!] ?? [];
            if (setores.isEmpty) {
              return ListTile(
                dense: true,
                leading: const Icon(Icons.folder_special_outlined, size: 18),
                title: Text(a.nome, maxLines: 2),
                subtitle: const Text(
                  'Sem setores neste gabinete — toque para vincular à secretaria '
                  '(sem setor organizacional)',
                ),
                trailing: Icon(
                  Icons.arrow_forward_ios,
                  size: 14,
                  color: theme.colorScheme.primary,
                ),
                onTap: () => onEscolher(
                  DestinoVinculoSecretariaSetor(secretariaId: sid),
                ),
              );
            }
            return ExpansionTile(
              key: ValueKey('adj-${a.id}'),
              tilePadding: const EdgeInsets.only(left: 12, right: 8),
              leading: const Icon(Icons.folder_special, size: 20),
              title: Text(
                a.nome,
                style: theme.textTheme.bodyMedium
                    ?.copyWith(fontWeight: FontWeight.w500),
              ),
              children: setores.map((st) {
                if (st.id == null) return const SizedBox.shrink();
                return ListTile(
                  dense: true,
                  contentPadding:
                      const EdgeInsets.only(left: 36, right: 8),
                  leading: Icon(Icons.subdirectory_arrow_right,
                      size: 18, color: theme.colorScheme.tertiary),
                  title: Text(st.nome),
                  subtitle: st.sigla != null && st.sigla!.isNotEmpty
                      ? Text(st.sigla!)
                      : null,
                  onTap: () => onEscolher(DestinoVinculoSecretariaSetor(
                        secretariaId: sid,
                        setorId: st.id,
                      )),
                );
              }).toList(),
            );
          }),
          if (unidades.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 8, top: 8, bottom: 4),
              child: Text(
                'Unidades hospitalares e setores',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ...unidades.map((u) {
            if (u.id == null) return const SizedBox.shrink();
            final setores = data.setoresByUnidade[u.id!] ?? [];
            if (setores.isEmpty) {
              return ListTile(
                dense: true,
                leading: const Icon(Icons.local_hospital_outlined, size: 18),
                title: Text(u.nome, maxLines: 2),
                subtitle: const Text(
                  'Sem setores nesta unidade — toque para vincular à secretaria '
                  '(sem setor organizacional)',
                ),
                trailing: Icon(
                  Icons.arrow_forward_ios,
                  size: 14,
                  color: theme.colorScheme.primary,
                ),
                onTap: () => onEscolher(
                  DestinoVinculoSecretariaSetor(secretariaId: sid),
                ),
              );
            }
            return ExpansionTile(
              key: ValueKey('uni-${u.id}'),
              tilePadding: const EdgeInsets.only(left: 12, right: 8),
              leading: const Icon(Icons.local_hospital, size: 20),
              title: Text(
                u.nome,
                style: theme.textTheme.bodyMedium
                    ?.copyWith(fontWeight: FontWeight.w500),
              ),
              children: setores.map((st) {
                if (st.id == null) return const SizedBox.shrink();
                return ListTile(
                  dense: true,
                  contentPadding:
                      const EdgeInsets.only(left: 36, right: 8),
                  leading: Icon(Icons.subdirectory_arrow_right,
                      size: 18, color: theme.colorScheme.tertiary),
                  title: Text(st.nome),
                  subtitle: st.sigla != null && st.sigla!.isNotEmpty
                      ? Text(st.sigla!)
                      : null,
                  onTap: () => onEscolher(DestinoVinculoSecretariaSetor(
                        secretariaId: sid,
                        setorId: st.id,
                      )),
                );
              }).toList(),
            );
          }),
        ],
      ),
    );
  }
}

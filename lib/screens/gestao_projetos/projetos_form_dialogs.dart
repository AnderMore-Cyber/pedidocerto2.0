import 'package:flutter/material.dart';

import '../../modules/gestao_projetos/models/gestao_projetos_models.dart';
import '../../modules/gestao_projetos/services/projetos_date_bounds_service.dart';
import '../../modules/usuarios/models/usuario_model.dart';
import '../../modules/usuarios/repositories/usuario_repository.dart';

/// Busca um usuário para definir como responsável (etapa, entrega ou tarefa).
Future<UsuarioModel?> showUsuarioResponsavelPicker(
  BuildContext context,
  UsuarioRepository repo,
) async {
  final busca = TextEditingController();
  var resultados = <UsuarioModel>[];
  final picked = await showDialog<UsuarioModel>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setS) {
        return AlertDialog(
          title: const Text('Responsável'),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: busca,
                  decoration: const InputDecoration(
                    labelText: 'Nome, e-mail ou matrícula',
                    prefixIcon: Icon(Icons.search),
                  ),
                  onChanged: (v) async {
                    final r = await repo.buscarUsuariosParaProjetos(v);
                    setS(() => resultados = r);
                  },
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 220,
                  child: resultados.isEmpty
                      ? const Center(child: Text('Digite para buscar.'))
                      : ListView.builder(
                          itemCount: resultados.length,
                          itemBuilder: (_, i) {
                            final u = resultados[i];
                            return ListTile(
                              title: Text(u.nome),
                              subtitle: Text(
                                [u.cargo, u.matricula, u.email]
                                    .whereType<String>()
                                    .where((s) => s.isNotEmpty)
                                    .join(' · '),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              onTap: () {
                                if (u.id != null) Navigator.pop(ctx, u);
                              },
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Fechar')),
          ],
        );
      },
    ),
  );
  busca.dispose();
  return picked;
}

Future<ProjectModel?> showProjetoFormDialog(
  BuildContext context, {
  ProjectModel? existente,
  String? createdBy,
}) async {
  final nome = TextEditingController(text: existente?.nome ?? '');
  final desc = TextEditingController(text: existente?.descricao ?? '');
  final tipo = TextEditingController(text: existente?.tipoProjeto ?? '');
  DateTime ini = existente?.dataInicio ?? DateTime.now();
  DateTime fim = existente?.dataFim ?? DateTime.now().add(const Duration(days: 90));
  String? erro;

  return showDialog<ProjectModel>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (context, setSt) {
        return AlertDialog(
          title: Text(existente == null ? 'Novo projeto' : 'Editar projeto'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nome,
                  decoration: const InputDecoration(labelText: 'Nome'),
                ),
                TextField(
                  controller: desc,
                  decoration: const InputDecoration(labelText: 'Descrição'),
                ),
                TextField(
                  controller: tipo,
                  decoration: const InputDecoration(
                    labelText: 'Tipo (híbrido, TI, obras…)',
                  ),
                ),
                ListTile(
                  title: const Text('Início'),
                  subtitle: Text(_fmt(ini)),
                  onTap: () async {
                    final d = await showDatePicker(
                      context: context,
                      initialDate: ini,
                      firstDate: DateTime(2000),
                      lastDate: DateTime(2100),
                    );
                    if (d != null) {
                      setSt(() {
                        ini = d;
                        erro = ProjetosDateBoundsService.validarIntervalo(
                          inicio: ini,
                          fim: fim,
                          paiInicio: DateTime(2000),
                          paiFim: DateTime(2100),
                          entidade: 'Projeto',
                        );
                      });
                    }
                  },
                ),
                ListTile(
                  title: const Text('Fim'),
                  subtitle: Text(_fmt(fim)),
                  onTap: () async {
                    final d = await showDatePicker(
                      context: context,
                      initialDate: fim,
                      firstDate: DateTime(2000),
                      lastDate: DateTime(2100),
                    );
                    if (d != null) {
                      setSt(() {
                        fim = d;
                        erro = ProjetosDateBoundsService.validarIntervalo(
                          inicio: ini,
                          fim: fim,
                          paiInicio: DateTime(2000),
                          paiFim: DateTime(2100),
                          entidade: 'Projeto',
                        );
                      });
                    }
                  },
                ),
                if (erro != null)
                  Text(erro!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            FilledButton(
              onPressed: () {
                final e = ProjetosDateBoundsService.validarIntervalo(
                  inicio: ini,
                  fim: fim,
                  paiInicio: DateTime(2000),
                  paiFim: DateTime(2100),
                  entidade: 'Projeto',
                );
                if (nome.text.trim().isEmpty) {
                  setSt(() => erro = 'Informe o nome.');
                  return;
                }
                if (e != null) {
                  setSt(() => erro = e);
                  return;
                }
                Navigator.pop(
                  ctx,
                  ProjectModel(
                    id: existente?.id ?? '',
                    nome: nome.text.trim(),
                    descricao: desc.text.trim().isEmpty ? null : desc.text.trim(),
                    tipoProjeto: tipo.text.trim().isEmpty ? null : tipo.text.trim(),
                    dataInicio: ini,
                    dataFim: fim,
                    createdBy: existente?.createdBy ?? createdBy,
                  ),
                );
              },
              child: const Text('Salvar'),
            ),
          ],
        );
      },
    ),
  );
}

Future<ProjectAreaModel?> showAreaFormDialog(
  BuildContext context, {
  required ProjectModel projeto,
  required List<TeamModel> times,
  ProjectAreaModel? existente,
  UsuarioRepository? usuarioRepo,
}) async {
  if (times.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Cadastre um time antes de criar áreas.')),
    );
    return null;
  }
  final nome = TextEditingController(text: existente?.nome ?? '');
  final teamInicial = existente?.teamId;
  String? teamId = (teamInicial != null && times.any((t) => t.id == teamInicial))
      ? teamInicial
      : times.first.id;
  DateTime ini = existente?.dataInicio ?? projeto.dataInicio;
  DateTime fim = existente?.dataFim ?? projeto.dataFim;
  String? erro;
  String? respId = existente?.responsavelId;
  String? respNome = existente?.responsavelNome;

  return showDialog<ProjectAreaModel>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (context, setSt) {
        return AlertDialog(
          title: Text(existente == null ? 'Nova etapa (área)' : 'Editar etapa (área)'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nome,
                  decoration: const InputDecoration(labelText: 'Nome da etapa'),
                ),
                DropdownButtonFormField<String>(
                  initialValue: teamId,
                  decoration: const InputDecoration(labelText: 'Time de execução'),
                  items: times
                      .map((t) => DropdownMenuItem(value: t.id, child: Text(t.nome)))
                      .toList(),
                  onChanged: (v) => setSt(() => teamId = v),
                ),
                if (usuarioRepo != null) ...[
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          'Responsável pela etapa',
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                        if (respNome != null)
                          Chip(
                            label: Text(respNome!, maxLines: 1, overflow: TextOverflow.ellipsis),
                            onDeleted: () => setSt(() {
                              respId = null;
                              respNome = null;
                            }),
                          ),
                        TextButton.icon(
                          onPressed: () async {
                            final u = await showUsuarioResponsavelPicker(context, usuarioRepo);
                            if (u?.id != null) {
                              setSt(() {
                                respId = u!.id;
                                respNome = u.nome;
                              });
                            }
                          },
                          icon: const Icon(Icons.person_search_outlined, size: 18),
                          label: Text(respNome == null ? 'Definir' : 'Alterar'),
                        ),
                      ],
                    ),
                  ),
                ],
                ListTile(
                  title: const Text('Início'),
                  subtitle: Text(_fmt(ini)),
                  onTap: () async {
                    final r = ProjetosDateBoundsService.rangePicker(
                      paiInicio: projeto.dataInicio,
                      paiFim: projeto.dataFim,
                    );
                    final d = await showDatePicker(
                      context: context,
                      initialDate: ProjetosDateBoundsService.clampPick(ini, r.start, r.end),
                      firstDate: r.start,
                      lastDate: r.end,
                    );
                    if (d != null) {
                      setSt(() {
                        ini = d;
                        erro = ProjetosDateBoundsService.validarIntervalo(
                          inicio: ini,
                          fim: fim,
                          paiInicio: projeto.dataInicio,
                          paiFim: projeto.dataFim,
                          entidade: 'Área',
                        );
                      });
                    }
                  },
                ),
                ListTile(
                  title: const Text('Fim'),
                  subtitle: Text(_fmt(fim)),
                  onTap: () async {
                    final r = ProjetosDateBoundsService.rangePicker(
                      paiInicio: projeto.dataInicio,
                      paiFim: projeto.dataFim,
                    );
                    final d = await showDatePicker(
                      context: context,
                      initialDate: ProjetosDateBoundsService.clampPick(fim, r.start, r.end),
                      firstDate: r.start,
                      lastDate: r.end,
                    );
                    if (d != null) {
                      setSt(() {
                        fim = d;
                        erro = ProjetosDateBoundsService.validarIntervalo(
                          inicio: ini,
                          fim: fim,
                          paiInicio: projeto.dataInicio,
                          paiFim: projeto.dataFim,
                          entidade: 'Área',
                        );
                      });
                    }
                  },
                ),
                if (erro != null)
                  Text(erro!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            FilledButton(
              onPressed: () {
                final e = ProjetosDateBoundsService.validarIntervalo(
                  inicio: ini,
                  fim: fim,
                  paiInicio: projeto.dataInicio,
                  paiFim: projeto.dataFim,
                  entidade: 'Área',
                );
                if (nome.text.trim().isEmpty || teamId == null) {
                  setSt(() => erro = 'Preencha nome e time.');
                  return;
                }
                if (e != null) {
                  setSt(() => erro = e);
                  return;
                }
                Navigator.pop(
                  ctx,
                  ProjectAreaModel(
                    id: existente?.id ?? '',
                    projectId: projeto.id,
                    teamId: teamId!,
                    nome: nome.text.trim(),
                    dataInicio: ini,
                    dataFim: fim,
                    responsavelId: respId,
                    responsavelNome: respNome,
                  ),
                );
              },
              child: const Text('Salvar'),
            ),
          ],
        );
      },
    ),
  );
}

Future<ProjectDemandModel?> showDemandaFormDialog(
  BuildContext context, {
  required ProjectAreaModel area,
  ProjectDemandModel? existente,
  UsuarioRepository? usuarioRepo,
}) async {
  final nome = TextEditingController(text: existente?.nome ?? '');
  final desc = TextEditingController(text: existente?.descricao ?? '');
  DemandaTipoRito rito = existente?.tipoRito ?? DemandaTipoRito.agile;
  DateTime ini = existente?.dataInicio ?? area.dataInicio;
  DateTime fim = existente?.dataFim ?? area.dataFim;
  String? erro;
  String? respId = existente?.responsavelId;
  String? respNome = existente?.responsavelNome;

  return showDialog<ProjectDemandModel>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (context, setSt) {
        return AlertDialog(
          title: Text(existente == null ? 'Nova entrega (demanda)' : 'Editar entrega (demanda)'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: nome,
                  decoration: const InputDecoration(labelText: 'Nome da entrega'),
                ),
                TextField(
                  controller: desc,
                  decoration: const InputDecoration(labelText: 'Descrição'),
                ),
                const SizedBox(height: 8),
                Text('Rito', style: Theme.of(context).textTheme.labelLarge),
                SegmentedButton<DemandaTipoRito>(
                  segments: const [
                    ButtonSegment(
                      value: DemandaTipoRito.agile,
                      label: Text('Agile'),
                      icon: Icon(Icons.bolt_outlined),
                    ),
                    ButtonSegment(
                      value: DemandaTipoRito.waterfall,
                      label: Text('Obra'),
                      icon: Icon(Icons.architecture_outlined),
                    ),
                  ],
                  selected: {rito},
                  onSelectionChanged: (s) {
                    if (s.isEmpty) return;
                    setSt(() => rito = s.first);
                  },
                ),
                if (usuarioRepo != null) ...[
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          'Responsável pela entrega',
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                        if (respNome != null)
                          Chip(
                            label: Text(respNome!, maxLines: 1, overflow: TextOverflow.ellipsis),
                            onDeleted: () => setSt(() {
                              respId = null;
                              respNome = null;
                            }),
                          ),
                        TextButton.icon(
                          onPressed: () async {
                            final u = await showUsuarioResponsavelPicker(context, usuarioRepo);
                            if (u?.id != null) {
                              setSt(() {
                                respId = u!.id;
                                respNome = u.nome;
                              });
                            }
                          },
                          icon: const Icon(Icons.person_search_outlined, size: 18),
                          label: Text(respNome == null ? 'Definir' : 'Alterar'),
                        ),
                      ],
                    ),
                  ),
                ],
                ListTile(
                  title: const Text('Início'),
                  subtitle: Text(_fmt(ini)),
                  onTap: () async {
                    final r = ProjetosDateBoundsService.rangePicker(
                      paiInicio: area.dataInicio,
                      paiFim: area.dataFim,
                    );
                    final d = await showDatePicker(
                      context: context,
                      initialDate: ProjetosDateBoundsService.clampPick(ini, r.start, r.end),
                      firstDate: r.start,
                      lastDate: r.end,
                    );
                    if (d != null) {
                      setSt(() {
                        ini = d;
                        erro = ProjetosDateBoundsService.validarIntervalo(
                          inicio: ini,
                          fim: fim,
                          paiInicio: area.dataInicio,
                          paiFim: area.dataFim,
                          entidade: 'Demanda',
                        );
                      });
                    }
                  },
                ),
                ListTile(
                  title: const Text('Fim'),
                  subtitle: Text(_fmt(fim)),
                  onTap: () async {
                    final r = ProjetosDateBoundsService.rangePicker(
                      paiInicio: area.dataInicio,
                      paiFim: area.dataFim,
                    );
                    final d = await showDatePicker(
                      context: context,
                      initialDate: ProjetosDateBoundsService.clampPick(fim, r.start, r.end),
                      firstDate: r.start,
                      lastDate: r.end,
                    );
                    if (d != null) {
                      setSt(() {
                        fim = d;
                        erro = ProjetosDateBoundsService.validarIntervalo(
                          inicio: ini,
                          fim: fim,
                          paiInicio: area.dataInicio,
                          paiFim: area.dataFim,
                          entidade: 'Demanda',
                        );
                      });
                    }
                  },
                ),
                if (erro != null)
                  Text(erro!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            FilledButton(
              onPressed: () {
                final e = ProjetosDateBoundsService.validarIntervalo(
                  inicio: ini,
                  fim: fim,
                  paiInicio: area.dataInicio,
                  paiFim: area.dataFim,
                  entidade: 'Demanda',
                );
                if (nome.text.trim().isEmpty) {
                  setSt(() => erro = 'Informe o nome.');
                  return;
                }
                if (e != null) {
                  setSt(() => erro = e);
                  return;
                }
                Navigator.pop(
                  ctx,
                  ProjectDemandModel(
                    id: existente?.id ?? '',
                    areaId: area.id,
                    nome: nome.text.trim(),
                    descricao: desc.text.trim().isEmpty ? null : desc.text.trim(),
                    tipoRito: rito,
                    dataInicio: ini,
                    dataFim: fim,
                    responsavelId: respId,
                    responsavelNome: respNome,
                  ),
                );
              },
              child: const Text('Salvar'),
            ),
          ],
        );
      },
    ),
  );
}

Future<TaskProjetoModel?> showTarefaFormDialog(
  BuildContext context, {
  required ProjectDemandModel demanda,
  TaskProjetoModel? existente,
  UsuarioRepository? usuarioRepo,
}) async {
  final titulo = TextEditingController(text: existente?.titulo ?? '');
  final desc = TextEditingController(text: existente?.descricao ?? '');
  TaskStatusProjeto st = existente?.status ?? TaskStatusProjeto.aberta;
  DateTime ini = existente?.dataInicio ?? demanda.dataInicio;
  DateTime fim = existente?.dataFim ?? demanda.dataFim;
  String? erro;
  String? respId = existente?.responsavelId;
  String? respNome = existente?.responsavelNome;

  return showDialog<TaskProjetoModel>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (context, setSt) {
        return AlertDialog(
          title: Text(existente == null ? 'Nova tarefa' : 'Editar tarefa'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titulo,
                  decoration: const InputDecoration(labelText: 'Título'),
                ),
                TextField(
                  controller: desc,
                  decoration: const InputDecoration(labelText: 'Descrição'),
                ),
                if (usuarioRepo != null) ...[
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          'Responsável pela tarefa',
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                        if (respNome != null)
                          Chip(
                            label: Text(respNome!, maxLines: 1, overflow: TextOverflow.ellipsis),
                            onDeleted: () => setSt(() {
                              respId = null;
                              respNome = null;
                            }),
                          ),
                        TextButton.icon(
                          onPressed: () async {
                            final u = await showUsuarioResponsavelPicker(context, usuarioRepo);
                            if (u?.id != null) {
                              setSt(() {
                                respId = u!.id;
                                respNome = u.nome;
                              });
                            }
                          },
                          icon: const Icon(Icons.person_search_outlined, size: 18),
                          label: Text(respNome == null ? 'Definir' : 'Alterar'),
                        ),
                      ],
                    ),
                  ),
                ],
                DropdownButtonFormField<TaskStatusProjeto>(
                  initialValue: st,
                  decoration: const InputDecoration(labelText: 'Status'),
                  items: TaskStatusProjeto.values
                      .map(
                        (s) => DropdownMenuItem(
                          value: s,
                          child: Text(_rotuloStatusTarefa(s)),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => setSt(() => st = v ?? TaskStatusProjeto.aberta),
                ),
                ListTile(
                  title: const Text('Início'),
                  subtitle: Text(_fmt(ini)),
                  onTap: () async {
                    final r = ProjetosDateBoundsService.rangePicker(
                      paiInicio: demanda.dataInicio,
                      paiFim: demanda.dataFim,
                    );
                    final d = await showDatePicker(
                      context: context,
                      initialDate: ProjetosDateBoundsService.clampPick(ini, r.start, r.end),
                      firstDate: r.start,
                      lastDate: r.end,
                    );
                    if (d != null) {
                      setSt(() {
                        ini = d;
                        erro = ProjetosDateBoundsService.validarIntervalo(
                          inicio: ini,
                          fim: fim,
                          paiInicio: demanda.dataInicio,
                          paiFim: demanda.dataFim,
                          entidade: 'Tarefa',
                        );
                      });
                    }
                  },
                ),
                ListTile(
                  title: const Text('Fim'),
                  subtitle: Text(_fmt(fim)),
                  onTap: () async {
                    final r = ProjetosDateBoundsService.rangePicker(
                      paiInicio: demanda.dataInicio,
                      paiFim: demanda.dataFim,
                    );
                    final d = await showDatePicker(
                      context: context,
                      initialDate: ProjetosDateBoundsService.clampPick(fim, r.start, r.end),
                      firstDate: r.start,
                      lastDate: r.end,
                    );
                    if (d != null) {
                      setSt(() {
                        fim = d;
                        erro = ProjetosDateBoundsService.validarIntervalo(
                          inicio: ini,
                          fim: fim,
                          paiInicio: demanda.dataInicio,
                          paiFim: demanda.dataFim,
                          entidade: 'Tarefa',
                        );
                      });
                    }
                  },
                ),
                if (erro != null)
                  Text(erro!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            FilledButton(
              onPressed: () {
                final e = ProjetosDateBoundsService.validarIntervalo(
                  inicio: ini,
                  fim: fim,
                  paiInicio: demanda.dataInicio,
                  paiFim: demanda.dataFim,
                  entidade: 'Tarefa',
                );
                if (titulo.text.trim().isEmpty) {
                  setSt(() => erro = 'Informe o título.');
                  return;
                }
                if (e != null) {
                  setSt(() => erro = e);
                  return;
                }
                Navigator.pop(
                  ctx,
                  TaskProjetoModel(
                    id: existente?.id ?? '',
                    demandId: demanda.id,
                    titulo: titulo.text.trim(),
                    descricao: desc.text.trim().isEmpty ? null : desc.text.trim(),
                    status: st,
                    dataInicio: ini,
                    dataFim: fim,
                    responsavelId: respId,
                    responsavelNome: respNome,
                  ),
                );
              },
              child: const Text('Salvar'),
            ),
          ],
        );
      },
    ),
  );
}

String _fmt(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

String _rotuloStatusTarefa(TaskStatusProjeto s) {
  switch (s) {
    case TaskStatusProjeto.aberta:
      return 'Aberta';
    case TaskStatusProjeto.emAndamento:
      return 'Em andamento';
    case TaskStatusProjeto.concluida:
      return 'Concluída';
  }
}

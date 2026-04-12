import 'package:flutter/material.dart';

import '../../data/especialidade_medica_repository.dart';
import '../../data/sigtap_procedimento_custom_repository.dart';
import '../../domain/liminar_atendimento_item.dart';
import 'liminar_sigtap_busca_dialog.dart';

/// Especialidades cujo [EspecialidadeMedica.focoPrincipal] combina com a faixa escolhida
/// (`adulto` / `pediatrica` / `neonatal`) ou é `todas`.
List<EspecialidadeMedica> filtrarEspecialidadesPorFaixaEtaria(
  List<EspecialidadeMedica> todas,
  FaixaEtariaConsulta faixa,
) {
  final alvo = faixa.dbValue;
  final out = todas.where((e) {
    final f = e.focoPrincipal.toLowerCase().trim();
    if (f == 'todas') return true;
    return f == alvo;
  }).toList();
  out.sort((a, b) => a.nome.compareTo(b.nome));
  return out;
}

/// Seção do formulário de liminar: múltiplos itens (SIGTAP, consulta, cirurgia, fora SIGTAP).
class LiminarAtendimentoItensEditor extends StatefulWidget {
  const LiminarAtendimentoItensEditor({
    super.key,
    required this.itens,
    required this.onChanged,
    this.operadorId,
    /// Quando não nula, o modal Consulta usa esta faixa e o dropdown fica bloqueado.
    this.faixaConsultaTravada,
  });

  final List<LiminarAtendimentoItem> itens;
  final ValueChanged<List<LiminarAtendimentoItem>> onChanged;
  final String? operadorId;
  final FaixaEtariaConsulta? faixaConsultaTravada;

  @override
  State<LiminarAtendimentoItensEditor> createState() => _LiminarAtendimentoItensEditorState();
}

class _LiminarAtendimentoItensEditorState extends State<LiminarAtendimentoItensEditor> {
  late List<LiminarAtendimentoItem> _local;
  final _espRepo = EspecialidadeMedicaRepository();
  List<EspecialidadeMedica> _especialidades = [];
  bool _carregandoEsp = true;
  String? _erroEsp;

  @override
  void initState() {
    super.initState();
    _local = List.from(widget.itens);
    _carregarEsp();
  }

  @override
  void didUpdateWidget(covariant LiminarAtendimentoItensEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.itens != widget.itens) {
      _local = List.from(widget.itens);
    }
  }

  Future<void> _carregarEsp() async {
    try {
      final list = await _espRepo.listarOrdenadas();
      if (mounted) {
        setState(() {
          _especialidades = list;
          _carregandoEsp = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _carregandoEsp = false;
          _erroEsp = '$e';
        });
      }
    }
  }

  void _notify() => widget.onChanged(List.from(_local));

  Future<void> _abrirMenuAdicionar() async {
    final op = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.medical_information_outlined),
              title: const Text('Realização de procedimento (SIGTAP)'),
              subtitle: const Text('Busca avançada com código oficial'),
              onTap: () => Navigator.pop(ctx, 'sigtap'),
            ),
            ListTile(
              leading: const Icon(Icons.person_search_outlined),
              title: const Text('Consulta'),
              subtitle: const Text('Faixa etária e especialidade compatível'),
              onTap: () => Navigator.pop(ctx, 'consulta'),
            ),
            ListTile(
              leading: const Icon(Icons.content_cut_outlined),
              title: const Text('Realização de cirurgia'),
              subtitle: const Text('Ex.: bariátrica, ortopédica…'),
              onTap: () => Navigator.pop(ctx, 'cirurgia'),
            ),
            ListTile(
              leading: const Icon(Icons.playlist_add_outlined),
              title: const Text('Procedimento fora do SIGTAP'),
              subtitle: const Text('Cadastro complementar quando não houver código'),
              onTap: () => Navigator.pop(ctx, 'custom'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || op == null) return;

    switch (op) {
      case 'sigtap':
        final p = await showLiminarSigtapBuscaDialog(context);
        if (p != null && mounted) {
          setState(() {
            _local.add(
              LiminarAtendimentoItem.procedimentoSigtap(
                coProcedimento: p.coProcedimento,
                noProcedimento: p.noProcedimento,
              ),
            );
          });
          _notify();
        }
        break;
      case 'consulta':
        await _dialogConsulta();
        break;
      case 'cirurgia':
        await _dialogCirurgia();
        break;
      case 'custom':
        await _dialogCustom();
        break;
    }
  }

  Future<void> _dialogConsulta() async {
    if (_especialidades.isEmpty && _erroEsp != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Não foi possível carregar especialidades: $_erroEsp')),
      );
      return;
    }
    final travada = widget.faixaConsultaTravada;
    FaixaEtariaConsulta faixa = travada ?? FaixaEtariaConsulta.adulto;
    var filtradas = filtrarEspecialidadesPorFaixaEtaria(_especialidades, faixa);
    EspecialidadeMedica? sel = filtradas.isNotEmpty ? filtradas.first : null;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          void aoMudarFaixa(FaixaEtariaConsulta nova) {
            if (travada != null) return;
            final lista = filtrarEspecialidadesPorFaixaEtaria(_especialidades, nova);
            final atual = sel;
            EspecialidadeMedica? proxima;
            if (atual != null) {
              try {
                proxima = lista.firstWhere((e) => e.id == atual.id);
              } catch (_) {
                proxima = lista.isNotEmpty ? lista.first : null;
              }
            } else {
              proxima = lista.isNotEmpty ? lista.first : null;
            }
            setS(() {
              faixa = nova;
              filtradas = lista;
              sel = proxima;
            });
          }

          return AlertDialog(
            title: const Text('Consulta'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_carregandoEsp)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else ...[
                    if (travada != null) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.green.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.green.shade200),
                        ),
                        child: Text(
                          'Faixa etária definida pelo paciente (data de nascimento ou classificação '
                          'da liminar) — ${travada.labelPt}. Não é possível alterar aqui.',
                          style: TextStyle(fontSize: 12, height: 1.35, color: Colors.grey.shade900),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ] else
                      Text(
                        'Primeiro escolha a faixa etária; a lista de especialidades mostra apenas as '
                        'compatíveis (e as de atuação em todas as idades).',
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                      ),
                    if (travada == null) const SizedBox(height: 12),
                    DropdownButtonFormField<FaixaEtariaConsulta>(
                      key: ValueKey<FaixaEtariaConsulta>(faixa),
                      initialValue: faixa,
                      decoration: const InputDecoration(
                        labelText: 'Faixa etária atendida *',
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        for (final f in FaixaEtariaConsulta.values)
                          DropdownMenuItem(value: f, child: Text(f.labelPt)),
                      ],
                      onChanged: travada != null
                          ? null
                          : (v) {
                              if (v != null) aoMudarFaixa(v);
                            },
                    ),
                    const SizedBox(height: 12),
                    if (filtradas.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(
                          'Não há especialidades cadastradas para esta faixa etária.',
                          style: TextStyle(color: Colors.orange.shade900, fontSize: 13),
                        ),
                      )
                    else
                      DropdownButtonFormField<EspecialidadeMedica>(
                        key: ValueKey<String>('${faixa.dbValue}_${sel?.id ?? 'x'}'),
                        initialValue: sel,
                        decoration: const InputDecoration(
                          labelText: 'Especialidade *',
                          border: OutlineInputBorder(),
                        ),
                        items: [
                          for (final e in filtradas)
                            DropdownMenuItem(
                              value: e,
                              child: Text(
                                e.focoPrincipal == 'todas'
                                    ? '${e.nome} · todas idades'
                                    : e.nome,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (v) => setS(() => sel = v),
                      ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
              FilledButton(
                onPressed: (sel == null || filtradas.isEmpty) ? null : () => Navigator.pop(ctx, true),
                child: const Text('Adicionar'),
              ),
            ],
          );
        },
      ),
    );
    if (ok == true && mounted) {
      final escolhida = sel;
      if (escolhida == null) return;
      setState(() {
        _local.add(
          LiminarAtendimentoItem.consulta(
            especialidadeId: escolhida.id,
            especialidadeNome: escolhida.nome,
            faixa: faixa,
          ),
        );
      });
      _notify();
    }
  }

  Future<void> _dialogCirurgia() async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cirurgia'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(
            labelText: 'Descrição *',
            hintText: 'Ex.: Bariátrica',
            border: OutlineInputBorder(),
          ),
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () {
              if (ctrl.text.trim().isEmpty) return;
              Navigator.pop(ctx, true);
            },
            child: const Text('Adicionar'),
          ),
        ],
      ),
    );
    final t = ctrl.text.trim();
    ctrl.dispose();
    if (ok == true && t.isNotEmpty && mounted) {
      setState(() => _local.add(LiminarAtendimentoItem.cirurgia(descricao: t)));
      _notify();
    }
  }

  Future<void> _dialogCustom() async {
    final ctrl = TextEditingController();
    var salvar = true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Procedimento fora do SIGTAP'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: ctrl,
                decoration: const InputDecoration(
                  labelText: 'Nome do procedimento *',
                  border: OutlineInputBorder(),
                ),
                autofocus: true,
                textCapitalization: TextCapitalization.sentences,
              ),
              const SizedBox(height: 12),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Salvar no cadastro para reutilizar'),
                value: salvar,
                onChanged: (v) => setS(() => salvar = v ?? true),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(
              onPressed: () {
                if (ctrl.text.trim().isEmpty) return;
                Navigator.pop(ctx, true);
              },
              child: const Text('Adicionar'),
            ),
          ],
        ),
      ),
    );
    final nome = ctrl.text.trim();
    ctrl.dispose();
    if (ok != true || nome.isEmpty || !mounted) return;

    String? cid;
    if (salvar) {
      try {
        final repo = SigtapProcedimentoCustomRepository();
        final r = await repo.criar(nome: nome, createdBy: widget.operadorId);
        cid = r.id;
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Não foi possível salvar no cadastro: $e. Item adicionado só nesta liminar.')),
          );
        }
      }
    }
    setState(() {
      _local.add(LiminarAtendimentoItem.procedimentoCustom(nome: nome, customId: cid));
    });
    _notify();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              'Itens solicitados *',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
            ),
            const Spacer(),
            TextButton.icon(
              onPressed: _abrirMenuAdicionar,
              icon: const Icon(Icons.add_circle_outline, size: 20),
              label: const Text('Adicionar'),
            ),
          ],
        ),
        Text(
          'Inclua quantos forem necessários: procedimentos SIGTAP, consultas por especialidade, '
          'cirurgias ou procedimentos que não existem na tabela oficial.',
          style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
        ),
        const SizedBox(height: 8),
        if (_local.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey.shade400),
              borderRadius: BorderRadius.circular(8),
              color: Colors.grey.shade100,
            ),
            child: Text(
              'Nenhum item. Toque em Adicionar.',
              style: TextStyle(color: Colors.grey.shade700),
            ),
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final i in _local)
                InputChip(
                  label: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 280),
                    child: Text(
                      i.displayLabel,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  onDeleted: () {
                    setState(() => _local.remove(i));
                    _notify();
                  },
                ),
            ],
          ),
      ],
    );
  }
}

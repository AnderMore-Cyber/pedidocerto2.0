import 'package:flutter/material.dart';

import '../../data/liminares_repository.dart';
import '../../domain/liminar_comarca_vara_tjmt.dart';
import '../sis_liminar_theme.dart';

/// Cadastro e manutenção das tabelas `liminar_comarcas_tjmt` e `liminar_varas_tjmt` (Supabase).
class SisLiminarTjmtComarcasVarasPage extends StatefulWidget {
  const SisLiminarTjmtComarcasVarasPage({super.key, required this.repo});

  final LiminaresRepository repo;

  @override
  State<SisLiminarTjmtComarcasVarasPage> createState() =>
      _SisLiminarTjmtComarcasVarasPageState();
}

class _SisLiminarTjmtComarcasVarasPageState
    extends State<SisLiminarTjmtComarcasVarasPage> {
  bool _carregando = true;
  String? _erro;
  List<LiminarComarcaTjmt> _comarcas = [];
  LiminarComarcaTjmt? _selecionada;
  List<LiminarVaraTjmt> _varas = [];
  bool _varasCarregando = false;
  List<LiminarContagemPorComarcaVara> _contagemJv = [];

  @override
  void initState() {
    super.initState();
    _recarregarComarcas();
    _recarregarContagemLiminares();
  }

  void _recarregarContagemLiminares() {
    setState(() {
      _contagemJv = widget.repo.contagemLiminaresAgrupadaComarcaVara();
    });
  }

  int _liminaresNaComarca(LiminarComarcaTjmt c) {
    final r = c.rotulo;
    var n = 0;
    for (final x in _contagemJv) {
      if (x.comarca == r) n += x.total;
    }
    return n;
  }

  int _liminaresNaVara(LiminarComarcaTjmt c, LiminarVaraTjmt v) {
    final r = c.rotulo;
    for (final x in _contagemJv) {
      if (x.comarca == r && x.vara == v.nome.trim()) return x.total;
    }
    return 0;
  }

  Future<void> _recarregarComarcas() async {
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      final list = await widget.repo.listarComarcasTjMt();
      if (!mounted) return;
      LiminarComarcaTjmt? sel = _selecionada;
      if (sel != null) {
        try {
          sel = list.firstWhere((c) => c.id == sel!.id);
        } catch (_) {
          sel = list.isNotEmpty ? list.first : null;
        }
      } else if (list.isNotEmpty) {
        sel = list.first;
      }
      setState(() {
        _comarcas = list;
        _selecionada = sel;
        _carregando = false;
      });
      if (sel != null) await _carregarVaras(sel);
    } catch (e) {
      if (mounted) {
        setState(() {
          _carregando = false;
          _erro = e.toString();
        });
      }
    }
  }

  Future<void> _carregarVaras(LiminarComarcaTjmt c) async {
    setState(() => _varasCarregando = true);
    try {
      final v = await widget.repo.listarVarasTjMtPorComarca(
        c.id,
        codigoTjmt: c.codigo,
      );
      if (!mounted) return;
      setState(() {
        _varas = v;
        _varasCarregando = false;
      });
    } catch (_) {
      if (mounted) setState(() => _varasCarregando = false);
    }
  }

  void _snack(String msg, {bool erro = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor:
            erro ? SisLiminarTheme.danger : SisLiminarTheme.sidebarBg,
        content: Text(
          msg,
          style: TextStyle(
            color: erro ? Colors.white : SisLiminarTheme.onDark,
            height: 1.35,
          ),
        ),
      ),
    );
  }

  Future<void> _dialogComarca({LiminarComarcaTjmt? existente}) async {
    final codigoCtrl = TextEditingController(
      text: existente != null ? '${existente.codigo}' : '',
    );
    final nomeCtrl = TextEditingController(text: existente?.nome ?? '');
    final ordemCtrl = TextEditingController(
      text: existente != null ? '${existente.codigo}' : '',
    );
    var categoria = existente?.categoria ?? 'entrancia_unica';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(existente == null ? 'Nova comarca' : 'Editar comarca'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: codigoCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Código TJMT (1–85)',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: nomeCtrl,
                    decoration: const InputDecoration(labelText: 'Nome'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: ordemCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Ordem na lista (sort_order)',
                      helperText: 'Costuma coincidir com o código',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Categoria',
                      style: Theme.of(ctx).textTheme.labelLarge,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilterChip(
                        label: const Text('Entrância única'),
                        selected: categoria == 'entrancia_unica',
                        onSelected: (_) => setLocal(
                          () => categoria = 'entrancia_unica',
                        ),
                      ),
                      FilterChip(
                        label: const Text('Comarca não instalada'),
                        selected: categoria == 'comarca_nao_instalada',
                        onSelected: (_) => setLocal(
                          () => categoria = 'comarca_nao_instalada',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Salvar'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;

    final cod = int.tryParse(codigoCtrl.text.trim());
    final ord = int.tryParse(ordemCtrl.text.trim());
    if (cod == null || cod < 1 || cod > 85) {
      _snack('Código inválido (use 1–85).', erro: true);
      return;
    }
    final sort = ord ?? cod;
    final nome = nomeCtrl.text.trim();
    if (nome.isEmpty) {
      _snack('Nome obrigatório.', erro: true);
      return;
    }

    try {
      if (existente == null) {
        await widget.repo.inserirComarcaTjmt(
          codigo: cod,
          nome: nome,
          categoria: categoria,
          sortOrder: sort,
        );
        _snack('Comarca incluída.');
      } else {
        final rotuloAntes = existente.rotulo;
        final nova = await widget.repo.atualizarComarcaTjmt(
          id: existente.id,
          codigo: cod,
          nome: nome,
          categoria: categoria,
          sortOrder: sort,
        );
        _snack('Comarca atualizada.');
        if (rotuloAntes != nova.rotulo) {
          final n = await widget.repo.propagarRenomeacaoComarcaEmLiminares(
            rotuloAnterior: rotuloAntes,
            rotuloNovo: nova.rotulo,
          );
          if (mounted && n > 0) {
            _snack(
              'Texto de comarca alinhado em $n liminar(es) com a nova nomenclatura.',
            );
          }
        }
      }
      await _recarregarComarcas();
      _recarregarContagemLiminares();
    } catch (e) {
      _snack('Erro ao gravar comarca: $e', erro: true);
    }
  }

  Future<void> _confirmarExcluirComarca(LiminarComarcaTjmt c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Excluir comarca'),
        content: Text(
          'Excluir «${c.rotulo}»? Todas as varas vinculadas serão removidas '
          '(cascata no banco). Liminares já cadastradas mantêm texto de comarca/vara.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: SisLiminarTheme.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await widget.repo.excluirComarcaTjmt(c.id);
      _snack('Comarca excluída.');
      if (_selecionada?.id == c.id) _selecionada = null;
      await _recarregarComarcas();
      _recarregarContagemLiminares();
    } catch (e) {
      _snack('Erro ao excluir: $e', erro: true);
    }
  }

  Future<void> _dialogVara({LiminarVaraTjmt? existente}) async {
    final c = _selecionada;
    if (c == null) return;

    final nomeCtrl = TextEditingController(text: existente?.nome ?? '');
    final ordemCtrl = TextEditingController(
      text: existente != null
          ? '${existente.sortOrder}'
          : '${_proximaOrdemVara()}',
    );
    final endCtrl = TextEditingController(text: existente?.endereco ?? '');
    final cidadeCtrl =
        TextEditingController(text: existente?.cidadeUfCep ?? '');
    final telCtrl = TextEditingController(text: existente?.telefones ?? '');
    final emailCtrl = TextEditingController(text: existente?.email ?? '');
    final horCtrl =
        TextEditingController(text: existente?.horarioFuncionamento ?? '');
    final holder = _PlantaoVaraHolder(existente?.ehPlantao ?? false);

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(existente == null ? 'Nova vara' : 'Editar vara'),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: nomeCtrl,
                    decoration: const InputDecoration(labelText: 'Nome da vara'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: ordemCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Ordem (sort_order)',
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Vara de plantão'),
                    subtitle: const Text(
                      'Destaque operacional nas listagens e cadastros.',
                    ),
                    value: holder.ehPlantao,
                    onChanged: (v) =>
                        setLocal(() => holder.ehPlantao = v),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: endCtrl,
                    decoration: const InputDecoration(labelText: 'Endereço'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: cidadeCtrl,
                    decoration:
                        const InputDecoration(labelText: 'Cidade / UF / CEP'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: telCtrl,
                    decoration: const InputDecoration(labelText: 'Telefones'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: emailCtrl,
                    decoration: const InputDecoration(labelText: 'E-mail'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: horCtrl,
                    maxLines: 2,
                    decoration:
                        const InputDecoration(labelText: 'Horário de funcionamento'),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Salvar'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;

    final ord = int.tryParse(ordemCtrl.text.trim());
    if (ord == null) {
      _snack('Ordem inválida.', erro: true);
      return;
    }
    final nome = nomeCtrl.text.trim();
    if (nome.isEmpty) {
      _snack('Nome da vara obrigatório.', erro: true);
      return;
    }

    try {
      if (existente == null) {
        await widget.repo.inserirVaraTjmt(
          comarcaId: c.id,
          nome: nome,
          sortOrder: ord,
          endereco: endCtrl.text,
          cidadeUfCep: cidadeCtrl.text,
          telefones: telCtrl.text,
          email: emailCtrl.text,
          horarioFuncionamento: horCtrl.text,
          ehPlantao: holder.ehPlantao,
        );
        _snack('Vara incluída.');
      } else {
        final nomeAntigo = existente.nome.trim();
        await widget.repo.atualizarVaraTjmt(
          LiminarVaraTjmt(
            id: existente.id,
            comarcaId: c.id,
            nome: nome,
            sortOrder: ord,
            endereco: endCtrl.text.trim().isEmpty ? null : endCtrl.text.trim(),
            cidadeUfCep:
                cidadeCtrl.text.trim().isEmpty ? null : cidadeCtrl.text.trim(),
            telefones:
                telCtrl.text.trim().isEmpty ? null : telCtrl.text.trim(),
            email: emailCtrl.text.trim().isEmpty ? null : emailCtrl.text.trim(),
            horarioFuncionamento:
                horCtrl.text.trim().isEmpty ? null : horCtrl.text.trim(),
            ehPlantao: holder.ehPlantao,
          ),
        );
        _snack('Vara atualizada.');
        if (nomeAntigo != nome.trim()) {
          final n = await widget.repo.propagarRenomeacaoVaraEmLiminares(
            comarcaRotulo: c.rotulo,
            nomeVaraAnterior: nomeAntigo,
            nomeVaraNovo: nome.trim(),
          );
          if (mounted && n > 0) {
            _snack(
              'Nome da vara alinhado em $n liminar(es) com a nova nomenclatura.',
            );
          }
        }
      }
      await _carregarVaras(c);
      _recarregarContagemLiminares();
    } catch (e) {
      _snack('Erro ao gravar vara: $e', erro: true);
    }
  }

  int _proximaOrdemVara() {
    if (_varas.isEmpty) return 1;
    return _varas.map((v) => v.sortOrder).reduce((a, b) => a > b ? a : b) + 1;
  }

  Future<void> _confirmarExcluirVara(LiminarVaraTjmt v) async {
    final c = _selecionada;
    if (c == null) return;
    final nLim = widget.repo.contarLiminaresComComarcaVaraTexto(
      comarcaRotulo: c.rotulo,
      varaNome: v.nome,
    );
    if (nLim > 0) {
      _snack(
        'Não é possível excluir: $nLim liminar(es) citam esta vara '
        '(comarca «${c.rotulo}» / «${v.nome}»). Ajuste ou transfira os processos antes.',
        erro: true,
      );
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Excluir vara'),
        content: Text('Remover «${v.nome}»?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: SisLiminarTheme.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await widget.repo.excluirVaraTjmt(comarcaId: c.id, varaId: v.id);
      _snack('Vara excluída.');
      await _carregarVaras(c);
      _recarregarContagemLiminares();
    } catch (e) {
      _snack('Erro ao excluir: $e', erro: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SisLiminarTheme.pageBg,
      appBar: AppBar(
        title: const Text('Comarcas e varas (TJMT)'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        elevation: 0,
      ),
      body: _carregando
          ? const Center(child: CircularProgressIndicator())
          : _erro != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'Não foi possível carregar: $_erro',
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                      child: _painelDashboardContagem(),
                    ),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (ctx, c) {
                          final narrow = c.maxWidth < 900;
                          final comarcasPainel = _painelComarcas(narrow);
                          final varasPainel = _painelVaras(narrow);
                          if (narrow) {
                            return SingleChildScrollView(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  comarcasPainel,
                                  const SizedBox(height: 20),
                                  varasPainel,
                                ],
                              ),
                            );
                          }
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              SizedBox(width: 360, child: comarcasPainel),
                              const VerticalDivider(width: 1),
                              Expanded(child: varasPainel),
                            ],
                          );
                        },
                      ),
                    ),
                  ],
                ),
    );
  }

  Widget _painelComarcas(bool narrow) {
    return Material(
      color: SisLiminarTheme.surface,
      elevation: 0,
      borderRadius: BorderRadius.circular(SisLiminarTheme.radiusMd),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Comarcas (${_comarcas.length})',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                ),
                IconButton(
                  tooltip: 'Atualizar',
                  onPressed: _recarregarComarcas,
                  icon: const Icon(Icons.refresh),
                ),
                FilledButton.icon(
                  onPressed: () => _dialogComarca(),
                  icon: const Icon(Icons.add, size: 20),
                  label: const Text('Nova'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Dados em liminar_comarcas_tjmt. Alterações refletem nos '
              'cadastros de liminar após recarregar listas.',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
            ),
            const SizedBox(height: 12),
            narrow
                ? SizedBox(
                    height: 320,
                    child: ListView.builder(
                      itemCount: _comarcas.length,
                      itemBuilder: (ctx, i) => _tileComarca(_comarcas[i]),
                    ),
                  )
                : Expanded(
                    child: ListView.builder(
                      itemCount: _comarcas.length,
                      itemBuilder: (ctx, i) => _tileComarca(_comarcas[i]),
                    ),
                  ),
          ],
        ),
      ),
    );
  }

  Widget _tileComarca(LiminarComarcaTjmt c) {
    final sel = _selecionada?.id == c.id;
    final nCom = _liminaresNaComarca(c);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      color: sel
          ? SisLiminarTheme.primaryBlue.withValues(alpha: 0.08)
          : SisLiminarTheme.surface,
      child: ListTile(
        title: Text(c.rotulo, maxLines: 2, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          '${c.categoria == 'comarca_nao_instalada' ? 'Comarca não instalada' : 'Entrância única'}'
          ' · ${nCom > 0 ? '$nCom liminar(es)' : 'sem liminares'}',
          style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
        ),
        selected: sel,
        onTap: () {
          setState(() => _selecionada = c);
          _carregarVaras(c);
        },
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.edit_outlined, size: 20),
              onPressed: () => _dialogComarca(existente: c),
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline,
                  size: 20, color: SisLiminarTheme.danger),
              onPressed: () => _confirmarExcluirComarca(c),
            ),
          ],
        ),
      ),
    );
  }

  Widget _painelDashboardContagem() {
    final total =
        _contagemJv.fold<int>(0, (acc, e) => acc + e.total);
    final sorted = [..._contagemJv]..sort((a, b) {
        final c = a.comarca.compareTo(b.comarca);
        if (c != 0) return c;
        return a.vara.compareTo(b.vara);
      });
    return Material(
      color: SisLiminarTheme.surface,
      elevation: 0,
      borderRadius: BorderRadius.circular(SisLiminarTheme.radiusMd),
      child: ExpansionTile(
        initiallyExpanded: true,
        tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        childrenPadding: const EdgeInsets.only(left: 8, right: 8, bottom: 12),
        title: Row(
          children: [
            Expanded(
              child: Text(
                'Quantitativo de liminares por comarca e vara',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
            ),
            IconButton(
              tooltip: 'Atualizar totais',
              onPressed: _recarregarContagemLiminares,
              icon: const Icon(Icons.analytics_outlined, size: 22),
            ),
          ],
        ),
        subtitle: Text(
          '$total liminar(es) · ${sorted.length} combinação(ões) comarca/vara '
          '(texto nos cadastros)',
          style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
        ),
        children: [
          if (sorted.isEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'Nenhuma liminar com comarca e vara preenchidos, '
                'ou repositório sem dados.',
                style: TextStyle(color: Colors.grey.shade700),
              ),
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 280),
              child: Scrollbar(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: sorted.length,
                  itemBuilder: (ctx, i) {
                    final e = sorted[i];
                    return ListTile(
                      dense: true,
                      visualDensity: VisualDensity.compact,
                      title: Text(
                        e.comarca,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        e.vara,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: Chip(
                        label: Text('${e.total}'),
                        padding: EdgeInsets.zero,
                        visualDensity: VisualDensity.compact,
                      ),
                    );
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _listaVarasCorpo(bool narrow) {
    final comSel = _selecionada;
    final conteudo = _varas.isEmpty
        ? Center(
            child: Text(
              'Nenhuma vara no banco para esta comarca. '
              'Inclua uma ou verifique o Supabase.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade700),
            ),
          )
        : ListView.builder(
            itemCount: _varas.length,
            itemBuilder: (ctx, i) {
              final v = _varas[i];
              final nVar = comSel != null
                  ? _liminaresNaVara(comSel, v)
                  : 0;
              final linhas = <String>[
                if (v.ehPlantao) 'Plantão',
                if (nVar > 0) '$nVar liminar(es)' else 'sem liminares',
                if (v.email != null && v.email!.trim().isNotEmpty)
                  v.email!.trim(),
              ];
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text(
                    '${v.sortOrder}. ${v.nome}',
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    linhas.join(' · '),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.edit_outlined, size: 20),
                        onPressed: () => _dialogVara(existente: v),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline,
                            size: 20, color: SisLiminarTheme.danger),
                        onPressed: () => _confirmarExcluirVara(v),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
    if (narrow) {
      return SizedBox(height: 420, child: conteudo);
    }
    return Expanded(child: conteudo);
  }

  Widget _painelVaras(bool narrow) {
    final c = _selecionada;
    return Material(
      color: SisLiminarTheme.surface,
      elevation: 0,
      borderRadius: BorderRadius.circular(SisLiminarTheme.radiusMd),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: c == null
            ? const Center(
                child: Text('Selecione uma comarca à esquerda.'),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Varas — ${c.rotulo}',
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                      ),
                      FilledButton.icon(
                        onPressed: _varasCarregando ? null : () => _dialogVara(),
                        icon: const Icon(Icons.add, size: 20),
                        label: const Text('Nova vara'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Tabela liminar_varas_tjmt. Ordem única por comarca.',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                  ),
                  const SizedBox(height: 12),
                  if (_varasCarregando)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else
                    _listaVarasCorpo(narrow),
                ],
              ),
      ),
    );
  }
}

class _PlantaoVaraHolder {
  _PlantaoVaraHolder(this.ehPlantao);
  bool ehPlantao;
}

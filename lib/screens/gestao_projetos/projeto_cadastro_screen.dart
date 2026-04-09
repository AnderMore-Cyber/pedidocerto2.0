import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../modules/gestao_projetos/models/gestao_projetos_models.dart';
import '../../modules/gestao_projetos/repositories/gestao_projetos_repository.dart';
import '../../modules/gestao_projetos/services/projetos_date_bounds_service.dart';
import '../../modules/usuarios/models/usuario_model.dart';
import '../../modules/usuarios/repositories/usuario_repository.dart';
import '../../theme/pedido_certo_theme.dart';

String _fmtData(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

/// Cadastro / edição do Termo de Abertura + equipe RACI (abas).
class ProjetoCadastroScreen extends StatefulWidget {
  const ProjetoCadastroScreen({
    super.key,
    this.projetoExistente,
    this.createdBy,
  });

  final ProjectModel? projetoExistente;
  final String? createdBy;

  @override
  State<ProjetoCadastroScreen> createState() => _ProjetoCadastroScreenState();
}

class _ProjetoCadastroScreenState extends State<ProjetoCadastroScreen>
    with SingleTickerProviderStateMixin {
  final _repo = GestaoProjetosRepository();
  final _usuarioRepo = UsuarioRepository();

  late TabController _tabs;

  late TextEditingController _nome;
  late TextEditingController _descricao;
  late TextEditingController _orgao;
  late TextEditingController _justificativa;
  late TextEditingController _objetivos;
  late TextEditingController _escopo;
  late TextEditingController _orcamento;
  late TextEditingController _alinhamento;
  late TextEditingController _sei;
  late TextEditingController _pncp;

  TipoProjetoPublico? _tipo;
  StatusProjetoPublico _status = StatusProjetoPublico.rascunho;
  DateTime _ini = DateTime.now();
  DateTime _fim = DateTime.now().add(const Duration(days: 90));

  String? _patrocinadorId;
  String? _gerenteId;
  String? _patrocinadorLabel;
  String? _gerenteLabel;

  String _projetoId = '';
  final List<ProjetoRiscoInicial> _riscos = [];
  List<ProjectTeamMemberModel> _equipe = [];
  bool _carregando = false;
  String? _erroForm;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
    final p = widget.projetoExistente;
    _nome = TextEditingController(text: p?.nome ?? '');
    _descricao = TextEditingController(text: p?.descricao ?? '');
    _orgao = TextEditingController(text: p?.orgaoUnidade ?? '');
    _justificativa = TextEditingController(text: p?.justificativa ?? '');
    _objetivos = TextEditingController(text: p?.objetivos ?? '');
    _escopo = TextEditingController(text: p?.escopo ?? '');
    _orcamento = TextEditingController(
      text: p?.orcamentoEstimado != null ? p!.orcamentoEstimado!.toStringAsFixed(2) : '',
    );
    _alinhamento = TextEditingController(text: p?.alinhamentoEstrategico ?? '');
    _sei = TextEditingController(text: p?.seiNumeroProcesso ?? '');
    _pncp = TextEditingController(text: p?.pncpIdentificador ?? '');
    if (p != null) {
      _projetoId = p.id;
      _tipo = TipoProjetoPublico.fromDb(p.tipoProjeto);
      _status = p.status;
      _ini = p.dataInicio;
      _fim = p.dataFim;
      _patrocinadorId = p.patrocinadorId;
      _gerenteId = p.gerenteProjetoId;
      _riscos.addAll(p.riscosIniciais);
      _carregarEquipe();
      _carregarNomesResponsaveis();
    }
  }

  Future<void> _carregarNomesResponsaveis() async {
    if (_patrocinadorId != null) {
      final u = await _usuarioRepo.getUsuarioById(_patrocinadorId!);
      if (mounted) setState(() => _patrocinadorLabel = u?.nome);
    }
    if (_gerenteId != null) {
      final u = await _usuarioRepo.getUsuarioById(_gerenteId!);
      if (mounted) setState(() => _gerenteLabel = u?.nome);
    }
  }

  Future<void> _carregarEquipe() async {
    if (_projetoId.isEmpty) return;
    setState(() => _carregando = true);
    try {
      final list = await _repo.listarEquipeProjeto(_projetoId);
      if (mounted) setState(() => _equipe = list);
    } catch (_) {
      if (mounted) setState(() => _equipe = []);
    } finally {
      if (mounted) setState(() => _carregando = false);
    }
  }

  @override
  void dispose() {
    _tabs.dispose();
    _nome.dispose();
    _descricao.dispose();
    _orgao.dispose();
    _justificativa.dispose();
    _objetivos.dispose();
    _escopo.dispose();
    _orcamento.dispose();
    _alinhamento.dispose();
    _sei.dispose();
    _pncp.dispose();
    super.dispose();
  }

  ProjectModel _montarModelo() {
    double? orc;
    final o = _orcamento.text.trim().replaceAll(',', '.');
    if (o.isNotEmpty) orc = double.tryParse(o);

    return ProjectModel(
      id: _projetoId,
      nome: _nome.text.trim(),
      descricao: _descricao.text.trim().isEmpty ? null : _descricao.text.trim(),
      tipoProjeto: _tipo?.dbValue,
      dataInicio: _ini,
      dataFim: _fim,
      createdBy: widget.projetoExistente?.createdBy ?? widget.createdBy,
      orgaoUnidade: _orgao.text.trim().isEmpty ? null : _orgao.text.trim(),
      justificativa: _justificativa.text.trim().isEmpty ? null : _justificativa.text.trim(),
      objetivos: _objetivos.text.trim().isEmpty ? null : _objetivos.text.trim(),
      escopo: _escopo.text.trim().isEmpty ? null : _escopo.text.trim(),
      orcamentoEstimado: orc,
      patrocinadorId: _patrocinadorId,
      gerenteProjetoId: _gerenteId,
      alinhamentoEstrategico: _alinhamento.text.trim().isEmpty ? null : _alinhamento.text.trim(),
      riscosIniciais: List<ProjetoRiscoInicial>.from(_riscos),
      status: _status,
      seiNumeroProcesso: _sei.text.trim().isEmpty ? null : _sei.text.trim(),
      pncpIdentificador: _pncp.text.trim().isEmpty ? null : _pncp.text.trim(),
    );
  }

  Future<void> _salvarProjeto() async {
    setState(() {
      _erroForm = null;
    });
    final nome = _nome.text.trim();
    if (nome.isEmpty) {
      setState(() => _erroForm = 'Informe o nome do projeto.');
      return;
    }
    final val = ProjetosDateBoundsService.validarIntervalo(
      inicio: _ini,
      fim: _fim,
      paiInicio: DateTime(2000),
      paiFim: DateTime(2100),
      entidade: 'Projeto',
    );
    if (val != null) {
      setState(() => _erroForm = val);
      return;
    }

    final m = _montarModelo();
    try {
      if (_projetoId.isEmpty) {
        final id = await _repo.criarProjeto(m);
        if (!mounted) return;
        setState(() => _projetoId = id);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Projeto cadastrado. Você pode incluir a equipe na segunda aba.')),
        );
      } else {
        await _repo.atualizarProjeto(m.copyWith(id: _projetoId));
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Projeto atualizado.')));
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao salvar: $e')),
      );
    }
  }

  Future<void> _escolherUsuario({required bool patrocinador}) async {
    final busca = TextEditingController();
    List<UsuarioModel> resultados = [];
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          return AlertDialog(
            title: Text(patrocinador ? 'Patrocinador' : 'Gerente do projeto'),
            content: SizedBox(
              width: 400,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: busca,
                    decoration: const InputDecoration(
                      labelText: 'Buscar por nome, CPF, cargo ou e-mail',
                      prefixIcon: Icon(Icons.search),
                    ),
                    onChanged: (v) async {
                      final r = await _usuarioRepo.buscarUsuariosParaProjetos(v);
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
                                  [u.cargo, u.documento, u.email].whereType<String>().where((s) => s.isNotEmpty).join(' · '),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                onTap: () {
                                  if (u.id == null) return;
                                  setState(() {
                                    if (patrocinador) {
                                      _patrocinadorId = u.id;
                                      _patrocinadorLabel = u.nome;
                                    } else {
                                      _gerenteId = u.id;
                                      _gerenteLabel = u.nome;
                                    }
                                  });
                                  Navigator.pop(ctx);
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
  }

  Future<void> _dialogNovoMembro() async {
    if (_projetoId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Salve o projeto na primeira aba antes de adicionar a equipe.')),
      );
      return;
    }
    final busca = TextEditingController();
    UsuarioModel? escolhido;
    final papel = TextEditingController(text: 'Membro');
    final portaria = TextEditingController();
    final obs = TextEditingController();
    RaciCodigo raci = RaciCodigo.i;
    DateTime? dataDes;
    List<UsuarioModel> resultados = [];

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          return AlertDialog(
            title: const Text('Adicionar à equipe'),
            content: SingleChildScrollView(
              child: SizedBox(
                width: 420,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: busca,
                      decoration: const InputDecoration(
                        labelText: 'Buscar usuário',
                        prefixIcon: Icon(Icons.person_search),
                      ),
                      onChanged: (v) async {
                        final r = await _usuarioRepo.buscarUsuariosParaProjetos(v);
                        setS(() {
                          resultados = r;
                          escolhido = null;
                        });
                      },
                    ),
                    const SizedBox(height: 8),
                    if (escolhido != null)
                      ListTile(
                        dense: true,
                        title: Text(escolhido!.nome, style: const TextStyle(fontWeight: FontWeight.w600)),
                      ),
                    SizedBox(
                      height: 120,
                      child: resultados.isEmpty
                          ? const SizedBox.shrink()
                          : ListView.builder(
                              itemCount: resultados.length,
                              itemBuilder: (_, i) {
                                final u = resultados[i];
                                return ListTile(
                                  dense: true,
                                  title: Text(u.nome),
                                  onTap: () => setS(() => escolhido = u),
                                );
                              },
                            ),
                    ),
                    TextField(
                      controller: papel,
                      decoration: const InputDecoration(labelText: 'Papel / função'),
                    ),
                    DropdownButtonFormField<RaciCodigo>(
                      value: raci,
                      decoration: const InputDecoration(labelText: 'RACI (principal)'),
                      items: RaciCodigo.values
                          .map(
                            (r) => DropdownMenuItem(
                              value: r,
                              child: Text('${r.dbValue} — ${_raciNome(r)}'),
                            ),
                          )
                          .toList(),
                      onChanged: (v) => setS(() => raci = v ?? RaciCodigo.i),
                    ),
                    ListTile(
                      title: const Text('Data da designação'),
                      subtitle: Text(dataDes == null ? 'Opcional' : _fmtData(dataDes!)),
                      onTap: () async {
                        final d = await showDatePicker(
                          context: ctx,
                          initialDate: dataDes ?? DateTime.now(),
                          firstDate: DateTime(2000),
                          lastDate: DateTime(2100),
                        );
                        if (d != null) setS(() => dataDes = d);
                      },
                    ),
                    TextField(
                      controller: portaria,
                      decoration: const InputDecoration(labelText: 'Portaria / ato de designação'),
                    ),
                    TextField(
                      controller: obs,
                      decoration: const InputDecoration(labelText: 'Observações'),
                      maxLines: 2,
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
              FilledButton(
                onPressed: () {
                  if (escolhido?.id == null) return;
                  Navigator.pop(ctx, true);
                },
                child: const Text('Incluir'),
              ),
            ],
          );
        },
      ),
    );

    if (ok != true || escolhido?.id == null) {
      busca.dispose();
      papel.dispose();
      portaria.dispose();
      obs.dispose();
      return;
    }

    final papelStr = papel.text.trim().isEmpty ? 'Membro' : papel.text.trim();
    final portStr = portaria.text.trim();
    final obsStr = obs.text.trim();
    final raciFinal = raci;
    final dataFinal = dataDes;
    final uSel = escolhido!;
    busca.dispose();
    papel.dispose();
    portaria.dispose();
    obs.dispose();

    final m = ProjectTeamMemberModel(
      id: '',
      projectId: _projetoId,
      usuarioId: uSel.id!,
      papel: papelStr,
      raciCodigo: raciFinal,
      dataDesignacao: dataFinal,
      portariaDesignacao: portStr.isEmpty ? null : portStr,
      observacoes: obsStr.isEmpty ? null : obsStr,
      usuarioNome: uSel.nome,
    );
    try {
      await _repo.adicionarMembroProjeto(m);
      await _carregarEquipe();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Membro adicionado.')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível adicionar (duplicado ou permissão): $e')),
        );
      }
    }
  }

  String _raciNome(RaciCodigo r) {
    switch (r) {
      case RaciCodigo.r:
        return 'Responsible';
      case RaciCodigo.a:
        return 'Accountable';
      case RaciCodigo.c:
        return 'Consulted';
      case RaciCodigo.i:
        return 'Informed';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.projetoExistente == null ? 'Novo projeto' : 'Editar projeto'),
        bottom: TabBar(
          controller: _tabs,
          tabs: const [
            Tab(icon: Icon(Icons.description_outlined), text: 'Termo de abertura'),
            Tab(icon: Icon(Icons.groups_outlined), text: 'Equipe RACI'),
          ],
        ),
        actions: [
          TextButton.icon(
            onPressed: _salvarProjeto,
            icon: const Icon(Icons.save_outlined),
            label: const Text('Salvar projeto'),
          ),
        ],
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          _abaTermo(),
          _abaEquipe(),
        ],
      ),
    );
  }

  Widget _abaTermo() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_erroForm != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(_erroForm!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                ),
              TextField(
                controller: _nome,
                decoration: const InputDecoration(labelText: 'Nome do projeto *', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _descricao,
                decoration: const InputDecoration(labelText: 'Descrição resumida', border: OutlineInputBorder()),
                maxLines: 2,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<TipoProjetoPublico>(
                decoration: const InputDecoration(labelText: 'Tipo de projeto', border: OutlineInputBorder()),
                value: _tipo,
                items: TipoProjetoPublico.values
                    .map(
                      (t) => DropdownMenuItem(
                        value: t,
                        child: Text(TipoProjetoPublico.label(t)),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setState(() => _tipo = v),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<StatusProjetoPublico>(
                decoration: const InputDecoration(labelText: 'Status', border: OutlineInputBorder()),
                value: _status,
                items: StatusProjetoPublico.values
                    .map(
                      (s) => DropdownMenuItem(
                        value: s,
                        child: Text(StatusProjetoPublico.labelPt(s)),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setState(() => _status = v ?? StatusProjetoPublico.rascunho),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _orgao,
                decoration: const InputDecoration(
                  labelText: 'Órgão / unidade demandante',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: ListTile(
                      title: const Text('Prazo início *'),
                      subtitle: Text(_fmtData(_ini)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                        side: BorderSide(color: Colors.grey.shade400),
                      ),
                      onTap: () async {
                        final d = await showDatePicker(
                          context: context,
                          initialDate: _ini,
                          firstDate: DateTime(2000),
                          lastDate: DateTime(2100),
                        );
                        if (d != null) setState(() => _ini = d);
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ListTile(
                      title: const Text('Prazo término *'),
                      subtitle: Text(_fmtData(_fim)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                        side: BorderSide(color: Colors.grey.shade400),
                      ),
                      onTap: () async {
                        final d = await showDatePicker(
                          context: context,
                          initialDate: _fim,
                          firstDate: DateTime(2000),
                          lastDate: DateTime(2100),
                        );
                        if (d != null) setState(() => _fim = d);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _orcamento,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                decoration: const InputDecoration(
                  labelText: 'Orçamento estimado (R\$)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _escolherUsuario(patrocinador: true),
                      icon: const Icon(Icons.person_outline),
                      label: Text(_patrocinadorLabel ?? 'Patrocinador (buscar)'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _escolherUsuario(patrocinador: false),
                      icon: const Icon(Icons.manage_accounts_outlined),
                      label: Text(_gerenteLabel ?? 'Gerente do projeto (buscar)'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text('Justificativa', style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 8),
              TextField(
                controller: _justificativa,
                maxLines: 4,
                decoration: const InputDecoration(border: OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              Text('Objetivos', style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 8),
              TextField(
                controller: _objetivos,
                maxLines: 4,
                decoration: const InputDecoration(border: OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              Text('Escopo', style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 8),
              TextField(
                controller: _escopo,
                maxLines: 4,
                decoration: const InputDecoration(border: OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              Text('Alinhamento estratégico', style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 8),
              TextField(
                controller: _alinhamento,
                maxLines: 3,
                decoration: const InputDecoration(border: OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Text('Riscos iniciais', style: Theme.of(context).textTheme.titleSmall),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: () => setState(() => _riscos.add(ProjetoRiscoInicial(descricao: ''))),
                    icon: const Icon(Icons.add),
                    label: const Text('Adicionar risco'),
                  ),
                ],
              ),
              ...List.generate(_riscos.length, (i) {
                final r = _riscos[i];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextFormField(
                          key: ValueKey('risco_$i'),
                          initialValue: r.descricao,
                          decoration: InputDecoration(
                            labelText: 'Risco ${i + 1}',
                            border: const OutlineInputBorder(),
                          ),
                          onChanged: (v) => _riscos[i] = ProjetoRiscoInicial(descricao: v, tipo: r.tipo),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline, color: PedidoCertoTheme.errorRed),
                        onPressed: () {
                          setState(() {
                            _riscos.removeAt(i);
                          });
                        },
                      ),
                    ],
                  ),
                );
              }),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _sei,
                      decoration: const InputDecoration(
                        labelText: 'Nº processo SEI (futura integração)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _pncp,
                      decoration: const InputDecoration(
                        labelText: 'Identificador PNCP (futura integração)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _abaEquipe() {
    if (_projetoId.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Salve o projeto na aba "Termo de abertura" para cadastrar a equipe e a matriz RACI.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade700),
          ),
        ),
      );
    }
    if (_carregando) {
      return const Center(child: CircularProgressIndicator());
    }
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              FilledButton.icon(
                onPressed: _dialogNovoMembro,
                icon: const Icon(Icons.person_add_alt_1),
                label: const Text('Adicionar membro'),
              ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SingleChildScrollView(
              child: DataTable(
                headingRowColor: WidgetStateProperty.all(Colors.grey.shade100),
                columns: const [
                  DataColumn(label: Text('Nome')),
                  DataColumn(label: Text('Papel')),
                  DataColumn(label: Text('RACI')),
                  DataColumn(label: Text('Portaria')),
                  DataColumn(label: Text('Designação')),
                  DataColumn(label: Text('Ações')),
                ],
                rows: _equipe.map((m) {
                  return DataRow(
                    cells: [
                      DataCell(Text(m.usuarioNome ?? m.usuarioId)),
                      DataCell(Text(m.papel)),
                      DataCell(Text(m.raciCodigo.dbValue)),
                      DataCell(Text(m.portariaDesignacao ?? '—')),
                      DataCell(Text(m.dataDesignacao != null ? _fmtData(m.dataDesignacao!) : '—')),
                      DataCell(
                        IconButton(
                          icon: const Icon(Icons.delete_outline, size: 20),
                          onPressed: () async {
                            final ok = await showDialog<bool>(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                title: const Text('Remover membro?'),
                                actions: [
                                  TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Não')),
                                  FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Sim')),
                                ],
                              ),
                            );
                            if (ok == true && m.id.isNotEmpty) {
                              try {
                                await _repo.removerMembroProjeto(m.id);
                                await _carregarEquipe();
                              } catch (e) {
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
                                }
                              }
                            }
                          },
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

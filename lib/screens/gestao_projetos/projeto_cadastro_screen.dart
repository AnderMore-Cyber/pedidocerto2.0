import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../modules/gestao_projetos/models/gestao_projetos_models.dart';
import '../../modules/gestao_projetos/repositories/gestao_projetos_repository.dart';
import '../../modules/gestao_projetos/services/projetos_date_bounds_service.dart';
import '../../modules/usuarios/models/usuario_model.dart';
import '../../modules/usuarios/repositories/usuario_repository.dart';
import '../../theme/pedido_certo_theme.dart';
import 'projetos_form_dialogs.dart';

String _fmtData(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

String? _fmtDataHora(DateTime? d) {
  if (d == null) return null;
  return DateFormat('dd/MM/yyyy HH:mm', 'pt_BR').format(d.toLocal());
}

/// Cadastro / edição do Termo de Abertura + plano (etapas → entregas → tarefas) + equipe RACI.
class ProjetoCadastroScreen extends StatefulWidget {
  const ProjetoCadastroScreen({
    super.key,
    this.projetoExistente,
    this.createdBy,
    this.embedded = false,
    this.usuarioLogado,
  });

  final ProjectModel? projetoExistente;
  final String? createdBy;

  /// Quando true, omitir AppBar (uso dentro do [SesProjetosShell]).
  final bool embedded;

  /// Usuário da sessão: registro do TAP (nome, cargo, matrícula, unidade) e trilha de aprovação.
  final UsuarioModel? usuarioLogado;

  @override
  State<ProjetoCadastroScreen> createState() => _ProjetoCadastroScreenState();
}

class _ProjetoCadastroScreenState extends State<ProjetoCadastroScreen>
    with SingleTickerProviderStateMixin {
  final _repo = GestaoProjetosRepository();
  final _usuarioRepo = UsuarioRepository();

  late TabController _tabs;

  /// Última versão persistida (inclui snapshot do TAP e trilha).
  ProjectModel? _projetoSalvo;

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

  List<TeamModel> _times = [];
  ProjectTree? _planoArvore;
  bool _planoCarregando = false;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
    final p = widget.projetoExistente;
    _projetoSalvo = p;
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
      _carregarPlano();
    }
  }

  bool get _podeEditarPlanoNoTap =>
      _status == StatusProjetoPublico.rascunho || _status == StatusProjetoPublico.emAnalise;

  Future<void> _carregarPlano() async {
    if (_projetoId.isEmpty) return;
    setState(() => _planoCarregando = true);
    try {
      final results = await Future.wait([
        _repo.listarTimes(),
        _repo.carregarArvoreProjeto(_projetoId),
      ]);
      if (!mounted) return;
      setState(() {
        _times = results[0] as List<TeamModel>;
        _planoArvore = results[1] as ProjectTree?;
        _planoCarregando = false;
      });
    } catch (_) {
      if (mounted) setState(() => _planoCarregando = false);
    }
  }

  Future<void> _recarregarProjetoDoServidor() async {
    if (_projetoId.isEmpty) return;
    final novo = await _repo.getProjetoPorId(_projetoId);
    if (!mounted || novo == null) return;
    setState(() {
      _projetoSalvo = novo;
      _status = novo.status;
      _patrocinadorId = novo.patrocinadorId;
      _gerenteId = novo.gerenteProjetoId;
    });
    await _carregarNomesResponsaveis();
    await _carregarPlano();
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

    final prev = _projetoSalvo ?? widget.projetoExistente;
    final u = widget.usuarioLogado;

    String? tapNome = prev?.tapRegistroNome;
    String? tapCargo = prev?.tapRegistroCargo;
    String? tapMat = prev?.tapRegistroMatricula;
    String? tapUni = prev?.tapRegistroUnidade;
    DateTime? tapEm = prev?.tapRegistroEm;
    final tapEnv = prev?.tapEnviadoEm;
    final tapApv = prev?.tapAprovadoEm;
    final tapApvPor = prev?.tapAprovadoPor;

    if (tapNome == null && u != null) {
      tapNome = u.nome;
      tapCargo = u.cargo;
      tapMat = u.matricula;
      tapUni = u.unidadeLotacao;
      tapEm = DateTime.now().toUtc();
    }

    return ProjectModel(
      id: _projetoId,
      nome: _nome.text.trim(),
      descricao: _descricao.text.trim().isEmpty ? null : _descricao.text.trim(),
      tipoProjeto: _tipo?.dbValue,
      dataInicio: _ini,
      dataFim: _fim,
      createdBy: widget.projetoExistente?.createdBy ?? widget.createdBy ?? prev?.createdBy,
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
      tapRegistroNome: tapNome,
      tapRegistroCargo: tapCargo,
      tapRegistroMatricula: tapMat,
      tapRegistroUnidade: tapUni,
      tapRegistroEm: tapEm,
      tapEnviadoEm: tapEnv,
      tapAprovadoEm: tapApv,
      tapAprovadoPor: tapApvPor,
    );
  }

  /// Retorna `true` se persistiu com sucesso.
  Future<bool> _salvarProjeto() async {
    setState(() {
      _erroForm = null;
    });
    final nome = _nome.text.trim();
    if (nome.isEmpty) {
      setState(() => _erroForm = 'Informe o nome do projeto.');
      return false;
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
      return false;
    }

    final m = _montarModelo();
    try {
      if (_projetoId.isEmpty) {
        final id = await _repo.criarProjeto(m);
        if (!mounted) return false;
        final novo = await _repo.getProjetoPorId(id);
        setState(() {
          _projetoId = id;
          _projetoSalvo = novo;
          if (novo != null) _status = novo.status;
        });
        await _carregarEquipe();
        await _carregarPlano();
        if (!mounted) return false;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('TAP gravado. Inclua o plano executivo e a equipe nas demais abas.'),
          ),
        );
        return true;
      } else {
        await _repo.atualizarProjeto(m.copyWith(id: _projetoId));
        if (!mounted) return false;
        final novo = await _repo.getProjetoPorId(_projetoId);
        if (novo != null) {
          setState(() {
            _projetoSalvo = novo;
            _status = novo.status;
          });
        }
        await _carregarPlano();
        if (!mounted) return false;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('TAP atualizado.')));
        return true;
      }
    } catch (e) {
      if (!mounted) return false;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao salvar: $e')),
      );
      return false;
    }
  }

  Future<void> _enviarTapParaAnalise() async {
    if (_projetoId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Salve o TAP antes de enviar para análise.')),
      );
      return;
    }
    if (_patrocinadorId == null || _gerenteId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Defina patrocinador e gestor do projeto no termo.')),
      );
      return;
    }
    if (_planoArvore == null || _planoArvore!.areas.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Inclua pelo menos uma etapa no plano executivo (aba Plano).'),
        ),
      );
      return;
    }
    if (_status != StatusProjetoPublico.rascunho) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Somente TAP em rascunho pode ser enviado para análise.')),
      );
      return;
    }
    final ok = await _salvarProjeto();
    if (!mounted || !ok) return;
    try {
      await _repo.enviarTapParaAnalise(_projetoId);
      await _recarregarProjetoDoServidor();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('TAP enviado para análise do patrocinador.')),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro: $e')));
      }
    }
  }

  Future<void> _aprovarTapEIniciarExecucao() async {
    final u = widget.usuarioLogado;
    if (_projetoId.isEmpty || u?.id == null) return;
    final pode = u!.id == _patrocinadorId || u.adminModuloProjetos;
    if (!pode) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Apenas o patrocinador cadastrado (ou administrador do módulo) pode aprovar o TAP.'),
        ),
      );
      return;
    }
    if (_status != StatusProjetoPublico.emAnalise) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('O TAP precisa estar em análise para ser aprovado.')),
      );
      return;
    }
    try {
      await _repo.aprovarTapIniciarExecucao(_projetoId, u.id!);
      await _recarregarProjetoDoServidor();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('TAP aprovado. Projeto em execução.')),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro: $e')));
      }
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
                      initialValue: raci,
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
    final tabBar = TabBar(
      controller: _tabs,
      isScrollable: true,
      tabs: const [
        Tab(icon: Icon(Icons.description_outlined), text: 'Termo'),
        Tab(icon: Icon(Icons.account_tree_outlined), text: 'Plano'),
        Tab(icon: Icon(Icons.groups_outlined), text: 'Equipe RACI'),
      ],
    );
    final view = TabBarView(
      controller: _tabs,
      children: [
        _abaTermo(),
        _abaPlano(),
        _abaEquipe(),
      ],
    );

    if (widget.embedded) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Material(
            color: Theme.of(context).colorScheme.surface,
            child: Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Row(
                children: [
                  Expanded(child: tabBar),
                  TextButton.icon(
                    onPressed: _salvarProjeto,
                    icon: const Icon(Icons.save_outlined, size: 20),
                    label: const Text('Salvar'),
                  ),
                ],
              ),
            ),
          ),
          Expanded(child: view),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.projetoExistente == null ? 'Novo projeto' : 'Editar projeto'),
        bottom: TabBar(
          controller: _tabs,
          tabs: const [
            Tab(icon: Icon(Icons.description_outlined), text: 'Termo'),
            Tab(icon: Icon(Icons.account_tree_outlined), text: 'Plano'),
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
      body: view,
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
              _cardRegistroTap(),
              const SizedBox(height: 12),
              _cardGovernancaInstitucional(),
              const SizedBox(height: 16),
              _fluxoAprovacaoTap(),
              const SizedBox(height: 20),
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
                initialValue: _tipo,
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
                initialValue: _status,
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

  Widget _cardRegistroTap() {
    final p = _projetoSalvo;
    final nome = p?.tapRegistroNome;
    final em = _fmtDataHora(p?.tapRegistroEm);
    if (widget.usuarioLogado == null && nome == null) {
      return const SizedBox.shrink();
    }
    return Card(
      elevation: 0,
      color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.badge_outlined, size: 20, color: Theme.of(context).colorScheme.primary),
                const SizedBox(width: 8),
                Text(
                  'Registro do cadastro do TAP',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              nome != null
                  ? 'Gravado em nome de $nome.'
                  : 'Após o primeiro salvamento, constará nome, cargo, matrícula e unidade de quem cadastrou.',
              style: TextStyle(color: Colors.grey.shade800, height: 1.35),
            ),
            if (nome != null) ...[
              const SizedBox(height: 8),
              _linhaInfoRegistro('Cargo', p?.tapRegistroCargo ?? '—'),
              _linhaInfoRegistro('Matrícula', p?.tapRegistroMatricula ?? '—'),
              _linhaInfoRegistro('Unidade', p?.tapRegistroUnidade ?? '—'),
              _linhaInfoRegistro('Data e hora do cadastro', em ?? '—'),
            ],
          ],
        ),
      ),
    );
  }

  Widget _linhaInfoRegistro(String rotulo, String valor) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 160,
            child: Text(rotulo, style: TextStyle(color: Colors.grey.shade700, fontSize: 13)),
          ),
          Expanded(child: Text(valor, style: const TextStyle(fontWeight: FontWeight.w500))),
        ],
      ),
    );
  }

  Widget _cardGovernancaInstitucional() {
    return ExpansionTile(
      initiallyExpanded: false,
      title: Text(
        'Governança e papéis (setor público)',
        style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
      ),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Text(
            'Patrocinador e alta gestão: autoridade política e orçamentária; aprova o TAP e alinha ao PPA.\n\n'
            'Gestor do projeto: coordena prazos, riscos e comunicação com a equipe e normas de contratação.\n\n'
            'Equipe técnica e parceiros: execução (servidores ou contratos licitados), reporte ao gestor.\n\n'
            'Órgãos de controle: Controladoria, Jurídico, TCE/TCU e MP — transparência e legalidade.\n\n'
            'Stakeholders: órgãos e conselhos impactados; consulta na abertura.\n\n'
            'Beneficiário final: cidadão ou servidor usuário; requisitos levantados na fase de abertura.',
            style: TextStyle(color: Colors.grey.shade800, height: 1.45, fontSize: 13.5),
          ),
        ),
      ],
    );
  }

  Widget _fluxoAprovacaoTap() {
    final enviar = _status == StatusProjetoPublico.rascunho && _projetoId.isNotEmpty;
    final u = widget.usuarioLogado;
    final podeAprovar = u != null &&
        _status == StatusProjetoPublico.emAnalise &&
        _projetoId.isNotEmpty &&
        (u.id == _patrocinadorId || u.adminModuloProjetos);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Trilha do TAP',
          style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (enviar)
              FilledButton.tonalIcon(
                onPressed: _enviarTapParaAnalise,
                icon: const Icon(Icons.send_outlined, size: 20),
                label: const Text('Enviar para análise do patrocinador'),
              ),
            if (podeAprovar)
              FilledButton.icon(
                onPressed: _aprovarTapEIniciarExecucao,
                icon: const Icon(Icons.verified_outlined, size: 20),
                label: const Text('Aprovar TAP e iniciar o projeto'),
              ),
          ],
        ),
        if (_projetoSalvo?.tapEnviadoEm != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'Enviado para análise em ${_fmtDataHora(_projetoSalvo!.tapEnviadoEm) ?? '—'}',
              style: TextStyle(color: Colors.grey.shade700, fontSize: 12),
            ),
          ),
        if (_projetoSalvo?.tapAprovadoEm != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'TAP aprovado em ${_fmtDataHora(_projetoSalvo!.tapAprovadoEm) ?? '—'}',
              style: TextStyle(color: Colors.grey.shade700, fontSize: 12),
            ),
          ),
      ],
    );
  }

  ProjectModel _projetoParaPlano() => _montarModelo().copyWith(id: _projetoId.isEmpty ? '' : _projetoId);

  Future<void> _snack(Object e) async {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro: $e')));
  }

  Widget _abaPlano() {
    if (_projetoId.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Salve o termo na primeira aba para montar etapas, entregas e tarefas.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade700),
          ),
        ),
      );
    }
    if (_planoCarregando) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_times.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Cadastre um time em Gestão de times antes de vincular etapas.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade700),
          ),
        ),
      );
    }
    final tree = _planoArvore;
    final projeto = _projetoParaPlano();
    final podeEditar = _podeEditarPlanoNoTap;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        if (!podeEditar)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              'Plano liberado para acompanhamento no workspace. Edição ampliada pelo fluxo do projeto após aprovação.',
              style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
            ),
          ),
        Text(
          'Hierarquia: etapa (área) → entrega (demanda) → tarefa. Cada nível pode ter responsável.',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey.shade700),
        ),
        const SizedBox(height: 12),
        if (podeEditar)
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.tonalIcon(
              onPressed: () async {
                final a = await showAreaFormDialog(
                  context,
                  projeto: projeto,
                  times: _times,
                  usuarioRepo: _usuarioRepo,
                );
                if (a == null) return;
                try {
                  await _repo.criarArea(a);
                  await _carregarPlano();
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Etapa criada.')),
                    );
                  }
                } catch (e) {
                  await _snack(e);
                }
              },
              icon: const Icon(Icons.add, size: 20),
              label: const Text('Nova etapa'),
            ),
          ),
        const SizedBox(height: 8),
        if (tree == null || tree.areas.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              podeEditar ? 'Nenhuma etapa ainda. Use "Nova etapa".' : 'Sem etapas cadastradas.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade600),
            ),
          )
        else
          ...tree.areas.map((at) => _tilePlanoEtapa(projeto, at, podeEditar)),
      ],
    );
  }

  Widget _tilePlanoEtapa(ProjectModel projeto, ProjectAreaTree at, bool podeEditar) {
    final a = at.area;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ExpansionTile(
        leading: const Icon(Icons.view_timeline_outlined),
        title: Text(a.nome, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          'Etapa · ${_fmtData(a.dataInicio)} — ${_fmtData(a.dataFim)}'
          '${a.teamNome != null ? ' · ${a.teamNome}' : ''}'
          '${a.responsavelNome != null ? ' · Resp.: ${a.responsavelNome}' : ''}',
          style: const TextStyle(fontSize: 12),
        ),
        childrenPadding: const EdgeInsetsDirectional.only(start: 8),
        children: [
          if (podeEditar)
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.only(right: 8, bottom: 4),
                child: Wrap(
                  spacing: 8,
                  children: [
                    TextButton(
                      onPressed: () async {
                        final m = await showAreaFormDialog(
                          context,
                          projeto: projeto,
                          times: _times,
                          existente: a,
                          usuarioRepo: _usuarioRepo,
                        );
                        if (m == null) return;
                        try {
                          await _repo.atualizarArea(m);
                          await _carregarPlano();
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Etapa atualizada.')),
                            );
                          }
                        } catch (e) {
                          await _snack(e);
                        }
                      },
                      child: const Text('Editar etapa'),
                    ),
                    TextButton(
                      onPressed: () async {
                        final d = await showDemandaFormDialog(
                          context,
                          area: a,
                          usuarioRepo: _usuarioRepo,
                        );
                        if (d == null) return;
                        try {
                          await _repo.criarDemanda(d);
                          await _carregarPlano();
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Entrega criada.')),
                            );
                          }
                        } catch (e) {
                          await _snack(e);
                        }
                      },
                      child: const Text('Nova entrega'),
                    ),
                  ],
                ),
              ),
            ),
          ...at.demands.map((dt) => _tilePlanoEntrega(a, dt, podeEditar)),
          if (at.demands.isEmpty)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text('Sem entregas.', style: TextStyle(color: Colors.grey)),
            ),
        ],
      ),
    );
  }

  Widget _tilePlanoEntrega(ProjectAreaModel area, ProjectDemandTree dt, bool podeEditar) {
    final d = dt.demand;
    final rito = d.tipoRito == DemandaTipoRito.agile ? 'Agile' : 'Obra';
    return ExpansionTile(
      leading: Icon(
        d.tipoRito == DemandaTipoRito.agile ? Icons.bolt_outlined : Icons.architecture_outlined,
        size: 22,
      ),
      title: Text(d.nome, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        'Entrega · $rito · ${_fmtData(d.dataInicio)} — ${_fmtData(d.dataFim)}'
        '${d.responsavelNome != null ? ' · Resp.: ${d.responsavelNome}' : ''}',
        style: const TextStyle(fontSize: 12),
      ),
      childrenPadding: const EdgeInsetsDirectional.only(start: 8),
      children: [
        if (podeEditar)
          Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.only(right: 8, bottom: 4),
              child: Wrap(
                spacing: 8,
                children: [
                  TextButton(
                    onPressed: () async {
                      final m = await showDemandaFormDialog(
                        context,
                        area: area,
                        existente: d,
                        usuarioRepo: _usuarioRepo,
                      );
                      if (m == null) return;
                      try {
                        await _repo.atualizarDemanda(m);
                        await _carregarPlano();
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Entrega atualizada.')),
                          );
                        }
                      } catch (e) {
                        await _snack(e);
                      }
                    },
                    child: const Text('Editar entrega'),
                  ),
                  TextButton(
                    onPressed: () async {
                      final tk = await showTarefaFormDialog(
                        context,
                        demanda: d,
                        usuarioRepo: _usuarioRepo,
                      );
                      if (tk == null) return;
                      try {
                        await _repo.criarTarefa(tk);
                        await _carregarPlano();
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Tarefa criada.')),
                          );
                        }
                      } catch (e) {
                        await _snack(e);
                      }
                    },
                    child: const Text('Nova tarefa'),
                  ),
                ],
              ),
            ),
          ),
        ...dt.tasks.map((tk) => _linhaPlanoTarefa(d, tk, podeEditar)),
        if (dt.tasks.isEmpty)
          const Padding(
            padding: EdgeInsets.all(12),
            child: Text('Nenhuma tarefa.', style: TextStyle(color: Colors.grey)),
          ),
      ],
    );
  }

  Widget _linhaPlanoTarefa(ProjectDemandModel demanda, TaskProjetoModel tk, bool podeEditar) {
    return ListTile(
      dense: true,
      leading: const Icon(Icons.task_alt_outlined, size: 20),
      title: Text(tk.titulo),
      subtitle: Text(
        '${_fmtData(tk.dataInicio)} — ${_fmtData(tk.dataFim)}'
        '${tk.responsavelNome != null ? ' · ${tk.responsavelNome}' : ''}',
      ),
      trailing: podeEditar
          ? IconButton(
              icon: const Icon(Icons.edit_outlined, size: 20),
              onPressed: () async {
                final m = await showTarefaFormDialog(
                  context,
                  demanda: demanda,
                  existente: tk,
                  usuarioRepo: _usuarioRepo,
                );
                if (m == null) return;
                try {
                  await _repo.atualizarTarefa(m);
                  await _carregarPlano();
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Tarefa atualizada.')),
                    );
                  }
                } catch (e) {
                  await _snack(e);
                }
              },
            )
          : null,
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

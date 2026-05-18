import 'package:flutter/material.dart';

import '../../../../modules/usuarios/models/usuario_model.dart';
import '../../data/liminares_repository.dart';
import '../../domain/liminar_comarca_vara_tjmt.dart';
import '../../domain/sis_liminar_visibilidade.dart';
import '../sis_liminar_theme.dart';

double? _parseCoordGrauDecimal(String? raw) {
  final t = raw?.trim().replaceAll(',', '.');
  if (t == null || t.isEmpty) return null;
  return double.tryParse(t);
}

/// Cadastro e manutenção das tabelas `liminar_comarcas_tjmt` e `liminar_varas_tjmt` (Supabase).
class SisLiminarTjmtComarcasVarasPage extends StatefulWidget {
  const SisLiminarTjmtComarcasVarasPage({
    super.key,
    required this.repo,
    this.usuarioLogado,
  });

  final LiminaresRepository repo;

  /// Usuário autenticado (permissão de varas: admin global ou gerente do módulo).
  final UsuarioModel? usuarioLogado;

  @override
  State<SisLiminarTjmtComarcasVarasPage> createState() =>
      _SisLiminarTjmtComarcasVarasPageState();
}

class _SisLiminarTjmtComarcasVarasPageState
    extends State<SisLiminarTjmtComarcasVarasPage> {
  bool get _podeGerenciarVaras =>
      usuarioPodeGerenciarVarasTjmtSisLiminar(widget.usuarioLogado);

  bool _carregando = true;
  String? _erro;
  List<LiminarComarcaTjmt> _comarcas = [];
  LiminarComarcaTjmt? _selecionada;
  List<LiminarVaraTjmt> _varas = [];
  bool _varasCarregando = false;
  List<LiminarContagemPorComarcaVara> _contagemJv = [];
  final _buscaComarca = TextEditingController();
  final _buscaVara = TextEditingController();
  final _buscaPainelJv = TextEditingController();

  @override
  void dispose() {
    _buscaComarca.dispose();
    _buscaVara.dispose();
    _buscaPainelJv.dispose();
    super.dispose();
  }

  List<LiminarComarcaTjmt> get _comarcasFiltradas {
    final q = _buscaComarca.text.trim().toLowerCase();
    if (q.isEmpty) return _comarcas;
    return _comarcas
        .where(
          (c) =>
              c.rotulo.toLowerCase().contains(q) ||
              c.nome.toLowerCase().contains(q) ||
              c.categoria.toLowerCase().contains(q) ||
              '${c.codigo}'.contains(q),
        )
        .toList();
  }

  List<LiminarVaraTjmt> get _varasFiltradas {
    final q = _buscaVara.text.trim().toLowerCase();
    if (q.isEmpty) return _varas;
    return _varas
        .where(
          (v) =>
              v.nome.toLowerCase().contains(q) ||
              '${v.sortOrder}'.contains(q) ||
              (v.email ?? '').toLowerCase().contains(q) ||
              (v.endereco ?? '').toLowerCase().contains(q) ||
              (v.telefones ?? '').toLowerCase().contains(q),
        )
        .toList();
  }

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
        _buscaVara.clear();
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

  Future<void> _dialogCoordenadasComarca(LiminarComarcaTjmt c) async {
    if (!_podeGerenciarVaras) {
      _snack(
        'Coordenadas da comarca: apenas administrador do sistema ou gerente '
        'do módulo SisLiminar.',
        erro: true,
      );
      return;
    }
    final latCtrl = TextEditingController(
      text: c.latitude != null ? '${c.latitude}' : '',
    );
    final lngCtrl = TextEditingController(
      text: c.longitude != null ? '${c.longitude}' : '',
    );
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Mapa — ${c.rotulo}'),
        content: SizedBox(
          width: 400,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Coordenadas da sede da comarca (WGS84). No Looker Studio use '
                  '«liminares_com_geo» com tipo geográfico Latitude/Longitude em '
                  'map_latitude e map_longitude — não use a dimensão comarca como '
                  'localização (Sinop, Rio Branco, Canarana etc. têm homónimos fora de MT). '
                  'Para geocódigo por texto no mapa use map_localidade_texto_completo '
                  '(«Cidade, Mato Grosso, Brasil») ou map_localidade_cidade / '
                  'map_localidade_estado / map_localidade_pais. '
                  'A vara, quando tiver ponto próprio, sobrepõe este centro.',
                  style: TextStyle(fontSize: 13, color: Colors.grey.shade800),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: latCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Latitude',
                    hintText: '-15,5989',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: lngCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Longitude',
                    hintText: '-56,0949',
                  ),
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
    );
    final latRaw = latCtrl.text;
    final lngRaw = lngCtrl.text;
    latCtrl.dispose();
    lngCtrl.dispose();
    if (ok != true || !mounted) return;

    final lat = _parseCoordGrauDecimal(latRaw);
    final lng = _parseCoordGrauDecimal(lngRaw);
    if ((lat == null) != (lng == null)) {
      _snack(
        'Informe latitude e longitude juntos, ou deixe os dois vazios para limpar.',
        erro: true,
      );
      return;
    }

    try {
      await widget.repo.atualizarCoordenadasComarcaTjmt(
        id: c.id,
        latitude: lat,
        longitude: lng,
      );
      _snack(lat == null ? 'Coordenadas da comarca removidas.' : 'Coordenadas salvas.');
      await _recarregarComarcas();
    } catch (e) {
      _snack('Erro ao salvar coordenadas: $e', erro: true);
    }
  }

  Future<void> _dialogVara({LiminarVaraTjmt? existente}) async {
    final c = _selecionada;
    if (c == null) return;
    if (!_podeGerenciarVaras) {
      _snack(
        'Inclusão, edição e exclusão de varas são permitidas apenas para '
        'administradores do sistema ou gerentes do módulo SisLiminar.',
        erro: true,
      );
      return;
    }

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
    final latCtrl = TextEditingController(
      text: existente?.latitude != null ? '${existente!.latitude}' : '',
    );
    final lngCtrl = TextEditingController(
      text: existente?.longitude != null ? '${existente!.longitude}' : '',
    );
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
                    decoration: const InputDecoration(
                      labelText: 'Nome da vara',
                      helperText:
                          'Se alterar o nome, as liminares que citam esta vara nesta comarca '
                          'terão o texto da vara atualizado automaticamente.',
                    ),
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
                  const SizedBox(height: 14),
                  Text(
                    'Localização no mapa (Looker Studio)',
                    style: Theme.of(ctx).textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: latCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                      signed: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Latitude (opcional)',
                      helperText: 'Graus decimais WGS84, ex.: -15,5989',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: lngCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                      signed: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Longitude (opcional)',
                      helperText: 'Ex.: -56,0949. Use com latitude; vazio em ambos limpa.',
                    ),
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
    final latRaw = latCtrl.text;
    final lngRaw = lngCtrl.text;
    latCtrl.dispose();
    lngCtrl.dispose();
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

    final latV = _parseCoordGrauDecimal(latRaw);
    final lngV = _parseCoordGrauDecimal(lngRaw);
    if ((latV == null) != (lngV == null)) {
      _snack(
        'Latitude e longitude devem vir juntos, ou deixe os dois vazios.',
        erro: true,
      );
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
          latitude: latV,
          longitude: lngV,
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
            latitude: latV,
            longitude: lngV,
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
    if (!_podeGerenciarVaras) {
      _snack(
        'Exclusão de varas: apenas administrador do sistema ou gerente do módulo.',
        erro: true,
      );
      return;
    }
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
                              SizedBox(width: 440, child: comarcasPainel),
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
                    'Comarcas (${_comarcasFiltradas.length}${_comarcas.length != _comarcasFiltradas.length ? '/${_comarcas.length}' : ''})',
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
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Catálogo TJMT em liminar_comarcas_tjmt — apenas consulta e seleção '
              '(nova comarca, edição e exclusão não estão disponíveis nesta tela). '
              'Coordenadas da comarca (ícone de mapa): centro para Looker quando a vara '
              'não tem latitude/longitude. Varas: endereço + coordenadas opcionais no '
              'cadastro da vara; manutenção para administrador ou gerente do módulo.',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _buscaComarca,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                isDense: true,
                hintText: 'Buscar comarca (nome, código, categoria…)',
                prefixIcon: const Icon(Icons.search, size: 22),
                border: OutlineInputBorder(
                  borderRadius:
                      BorderRadius.circular(SisLiminarTheme.radiusMd),
                ),
                suffixIcon: _buscaComarca.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Limpar',
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _buscaComarca.clear();
                          setState(() {});
                        },
                      ),
              ),
            ),
            const SizedBox(height: 12),
            narrow
                ? SizedBox(
                    height: 320,
                    child: ListView.builder(
                      itemCount: _comarcasFiltradas.length,
                      itemBuilder: (ctx, i) =>
                          _tileComarca(_comarcasFiltradas[i]),
                    ),
                  )
                : Expanded(
                    child: ListView.builder(
                      itemCount: _comarcasFiltradas.length,
                      itemBuilder: (ctx, i) =>
                          _tileComarca(_comarcasFiltradas[i]),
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
        title: Text(
          c.rotulo,
          softWrap: true,
          maxLines: 8,
        ),
        subtitle: Text(
          '${c.categoria == 'comarca_nao_instalada' ? 'Comarca não instalada' : 'Entrância única'}'
          '${c.temCoordenadasMapa ? ' · Mapa (centro comarca)' : ''}'
          ' · ${nCom > 0 ? '$nCom liminar(es)' : 'sem liminares'}',
          softWrap: true,
          maxLines: 4,
          style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
        ),
        trailing: _podeGerenciarVaras
            ? IconButton(
                tooltip: 'Coordenadas da comarca para mapa (Looker)',
                icon: Icon(
                  c.temCoordenadasMapa ? Icons.map : Icons.map_outlined,
                  color: c.temCoordenadasMapa
                      ? SisLiminarTheme.primaryBlue
                      : Colors.grey.shade600,
                ),
                onPressed: () => _dialogCoordenadasComarca(c),
              )
            : null,
        selected: sel,
        onTap: () {
          setState(() => _selecionada = c);
          _carregarVaras(c);
        },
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
    final qJv = _buscaPainelJv.text.trim().toLowerCase();
    final sortedFiltrado = qJv.isEmpty
        ? sorted
        : sorted
            .where(
              (e) =>
                  e.comarca.toLowerCase().contains(qJv) ||
                  e.vara.toLowerCase().contains(qJv),
            )
            .toList();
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
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: TextField(
              controller: _buscaPainelJv,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                isDense: true,
                hintText:
                    'Filtrar quantitativo (texto em comarca ou vara)…',
                prefixIcon: const Icon(Icons.search, size: 20),
                border: OutlineInputBorder(
                  borderRadius:
                      BorderRadius.circular(SisLiminarTheme.radiusMd),
                ),
                suffixIcon: _buscaPainelJv.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.clear, size: 20),
                        onPressed: () {
                          _buscaPainelJv.clear();
                          setState(() {});
                        },
                      ),
              ),
            ),
          ),
          if (sorted.isEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'Nenhuma liminar com comarca e vara preenchidos, '
                'ou repositório sem dados.',
                style: TextStyle(color: Colors.grey.shade700),
              ),
            )
          else if (sortedFiltrado.isEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'Nenhuma combinação comarca/vara corresponde à busca.',
                style: TextStyle(color: Colors.grey.shade700),
              ),
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 280),
              child: Scrollbar(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: sortedFiltrado.length,
                  itemBuilder: (ctx, i) {
                    final e = sortedFiltrado[i];
                    return ListTile(
                      dense: true,
                      visualDensity: VisualDensity.compact,
                      title: Text(
                        e.comarca,
                        maxLines: 3,
                        softWrap: true,
                      ),
                      subtitle: Text(
                        e.vara,
                        maxLines: 6,
                        softWrap: true,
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
    final varasLista = _varasFiltradas;
    final conteudo = varasLista.isEmpty
        ? Center(
            child: Text(
              _varas.isEmpty
                  ? 'Nenhuma vara no banco para esta comarca. '
                      'Inclua uma ou verifique o Supabase.'
                  : 'Nenhuma vara corresponde à busca.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade700),
            ),
          )
        : ListView.builder(
            itemCount: varasLista.length,
            itemBuilder: (ctx, i) {
              final v = varasLista[i];
              final nVar = comSel != null
                  ? _liminaresNaVara(comSel, v)
                  : 0;
              final linhas = <String>[
                if (v.ehPlantao) 'Plantão',
                if (v.endereco != null && v.endereco!.trim().isNotEmpty)
                  v.endereco!.trim(),
                if (v.cidadeUfCep != null && v.cidadeUfCep!.trim().isNotEmpty)
                  v.cidadeUfCep!.trim(),
                if (v.temCoordenadasMapa)
                  'Lat/long mapa: ${v.latitude}, ${v.longitude}',
                if (nVar > 0) '$nVar liminar(es)' else 'sem liminares',
                if (v.email != null && v.email!.trim().isNotEmpty)
                  v.email!.trim(),
              ];
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  isThreeLine: true,
                  title: Text(
                    '${v.sortOrder}. ${v.nome}',
                    softWrap: true,
                    maxLines: 12,
                  ),
                  subtitle: Text(
                    linhas.join('\n'),
                    maxLines: 10,
                    softWrap: true,
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: _podeGerenciarVaras
                            ? 'Editar vara'
                            : 'Edição restrita a administrador ou gerente do módulo',
                        icon: const Icon(Icons.edit_outlined, size: 20),
                        onPressed: _podeGerenciarVaras
                            ? () => _dialogVara(existente: v)
                            : null,
                      ),
                      if (nVar == 0)
                        IconButton(
                          tooltip: _podeGerenciarVaras
                              ? 'Excluir vara'
                              : 'Exclusão restrita a administrador ou gerente do módulo',
                          icon: const Icon(Icons.delete_outline,
                              size: 20, color: SisLiminarTheme.danger),
                          onPressed: _podeGerenciarVaras
                              ? () => _confirmarExcluirVara(v)
                              : null,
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
                      Tooltip(
                        message: _podeGerenciarVaras
                            ? 'Incluir nova vara nesta comarca'
                            : 'Apenas administrador do sistema ou gerente do módulo SisLiminar '
                                'podem incluir varas.',
                        child: FilledButton.icon(
                          onPressed: _varasCarregando || !_podeGerenciarVaras
                              ? null
                              : () => _dialogVara(),
                          icon: const Icon(Icons.add, size: 20),
                          label: const Text('Nova vara'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Tabela liminar_varas_tjmt. Ordem única por comarca. '
                    'Exclusão só aparece quando não há liminar com esta vara nesta comarca. '
                    '${_podeGerenciarVaras ? '' : 'Nesta sessão a manutenção de varas está só leitura (perfil sem permissão).'}',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _buscaVara,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      isDense: true,
                      hintText:
                          'Buscar vara (nome, ordem, contato, endereço…)',
                      prefixIcon: const Icon(Icons.search, size: 22),
                      border: OutlineInputBorder(
                        borderRadius:
                            BorderRadius.circular(SisLiminarTheme.radiusMd),
                      ),
                      suffixIcon: _buscaVara.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Limpar',
                              icon: const Icon(Icons.clear),
                              onPressed: () {
                                _buscaVara.clear();
                                setState(() {});
                              },
                            ),
                    ),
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

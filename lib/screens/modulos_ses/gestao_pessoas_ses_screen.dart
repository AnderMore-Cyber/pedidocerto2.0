import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../modules/sistema/modulo_sistema.dart';
import '../../modules/usuarios/models/usuario_model.dart';
import '../../modules/usuarios/repositories/usuario_repository.dart';
import '../../theme/pedido_certo_theme.dart';
import '../../widgets/constrained_content.dart';
import '../organograma/organograma_screen.dart';
import 'colaborador_detalhe_ses_screen.dart';

/// Filtro associado a cada cartão de indicador (lista ao clicar).
enum _KpiFiltro {
  todosCadastros,
  contratos90Dias,
  pendentesPerfil,
  solicitacoesModuloPessoas,
}

/// Gestão de pessoas SES-MT — KPIs, gráficos e tabela (modelo painel administrativo).
class GestaoPessoasSesScreen extends StatefulWidget {
  const GestaoPessoasSesScreen({
    super.key,
    required this.onVoltarAoPortal,
    required this.onLogout,
    this.usuarioLogado,
    this.onAbrirAdmin,
  });

  final VoidCallback onVoltarAoPortal;
  final VoidCallback onLogout;
  final UsuarioModel? usuarioLogado;
  final VoidCallback? onAbrirAdmin;

  @override
  State<GestaoPessoasSesScreen> createState() => _GestaoPessoasSesScreenState();
}

class _GestaoPessoasSesScreenState extends State<GestaoPessoasSesScreen> {
  final _repo = UsuarioRepository();
  final _busca = TextEditingController();
  List<UsuarioModel> _usuarios = [];
  bool _carregando = true;
  String? _erro;
  int _aba = 0;

  static const _abas = [
    'Distribuição por Departamento',
    'Contratos',
    'Status dos Colaboradores',
  ];

  static const _coresPie = [
    Color(0xFF3B82F6),
    Color(0xFF22C55E),
    Color(0xFFF97316),
    Color(0xFFEF4444),
    Color(0xFF8B5CF6),
  ];

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  @override
  void dispose() {
    _busca.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      final lista = await _repo.getUsuarios();
      if (mounted) {
        setState(() {
          _usuarios = lista..sort((a, b) => a.nome.compareTo(b.nome));
          _carregando = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _erro = e.toString();
          _carregando = false;
        });
      }
    }
  }

  int _contratosVencendoEmDias(int dias) {
    final limite = DateTime.now().add(Duration(days: dias));
    return _usuarios.where((u) {
      final d = u.dataVencimentoContrato;
      if (d == null) return false;
      return !d.isBefore(DateTime.now()) && !d.isAfter(limite);
    }).length;
  }

  int get _pendentesPerfil =>
      _usuarios.where((u) => u.isPendenteAprovacao).length;

  int get _solicitacoesModulo => _usuarios
      .where((u) => u.modulosSolicitados.contains(ModuloSistema.pessoasSes))
      .length;

  List<UsuarioModel> _listaFiltradaKpi(_KpiFiltro filtro) {
    switch (filtro) {
      case _KpiFiltro.todosCadastros:
        return List<UsuarioModel>.from(_usuarios);
      case _KpiFiltro.contratos90Dias:
        final limite = DateTime.now().add(const Duration(days: 90));
        final hoje = DateTime.now();
        final lista = _usuarios.where((u) {
          final d = u.dataVencimentoContrato;
          if (d == null) return false;
          return !d.isBefore(hoje) && !d.isAfter(limite);
        }).toList();
        lista.sort((a, b) {
          final da = a.dataVencimentoContrato;
          final db = b.dataVencimentoContrato;
          if (da == null) return 1;
          if (db == null) return -1;
          return da.compareTo(db);
        });
        return lista;
      case _KpiFiltro.pendentesPerfil:
        return _usuarios.where((u) => u.isPendenteAprovacao).toList();
      case _KpiFiltro.solicitacoesModuloPessoas:
        return _usuarios
            .where(
                (u) => u.modulosSolicitados.contains(ModuloSistema.pessoasSes))
            .toList();
    }
  }

  String _tituloPainelKpi(_KpiFiltro filtro) {
    switch (filtro) {
      case _KpiFiltro.todosCadastros:
        return 'Todos os colaboradores na base';
      case _KpiFiltro.contratos90Dias:
        return 'Contratos com vencimento em até 90 dias';
      case _KpiFiltro.pendentesPerfil:
        return 'Cadastros pendentes de aprovação';
      case _KpiFiltro.solicitacoesModuloPessoas:
        return 'Pedidos de acesso ao módulo Pessoas';
    }
  }

  String _subtituloLinhaKpi(UsuarioModel u, _KpiFiltro filtro) {
    final fmt = DateFormat('dd/MM/yyyy');
    switch (filtro) {
      case _KpiFiltro.todosCadastros:
        return [
          if (u.email != null && u.email!.isNotEmpty) u.email!,
          if (u.cargo != null && u.cargo!.isNotEmpty) u.cargo!,
        ].join(' · ');
      case _KpiFiltro.contratos90Dias:
        final d = u.dataVencimentoContrato;
        final v = d != null ? 'Vence em ${fmt.format(d)}' : 'Sem data';
        return [u.email ?? '—', v].join(' · ');
      case _KpiFiltro.pendentesPerfil:
        return u.email ?? 'Sem e-mail';
      case _KpiFiltro.solicitacoesModuloPessoas:
        return u.email ?? 'Sem e-mail';
    }
  }

  Future<void> _mostrarPainelKpi(_KpiFiltro filtro) async {
    final lista = _listaFiltradaKpi(filtro);
    final titulo = _tituloPainelKpi(filtro);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) {
        final screenH = MediaQuery.of(context).size.height;
        final listHeight = (screenH * 0.52).clamp(220.0, 520.0);
        return Dialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 8, 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              titulo,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF111827),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${lista.length} registro(s)',
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.grey.shade600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.of(ctx).pop(),
                        tooltip: 'Fechar',
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                SizedBox(
                  height: listHeight,
                  child: lista.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              'Nenhum colaborador neste indicador.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Colors.grey.shade600),
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          itemCount: lista.length,
                          separatorBuilder: (_, __) => Divider(
                            height: 1,
                            color: Colors.grey.shade200,
                          ),
                          itemBuilder: (context, i) {
                            final u = lista[i];
                            return ListTile(
                              title: Text(
                                u.nome,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                              subtitle: Text(
                                _subtituloLinhaKpi(u, filtro),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey.shade700,
                                ),
                              ),
                              trailing: TextButton.icon(
                                onPressed: () {
                                  Navigator.of(ctx).pop();
                                  _abrirDetalhe(u);
                                },
                                icon: const Icon(Icons.visibility_outlined,
                                    size: 18),
                                label: const Text('Ver'),
                                style: TextButton.styleFrom(
                                  foregroundColor: PedidoCertoTheme.primaryBlue,
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _departamento(UsuarioModel u) {
    final s = u.setorLotacao?.trim();
    if (s != null && s.isNotEmpty) return s;
    final un = u.unidadeLotacao?.trim();
    if (un != null && un.isNotEmpty) return un;
    return 'Outros';
  }

  List<UsuarioModel> get _filtrados {
    final q = _busca.text.trim().toLowerCase();
    if (q.isEmpty) return _usuarios;
    return _usuarios.where((u) {
      final nome = u.nome.toLowerCase();
      final email = (u.email ?? '').toLowerCase();
      final cargo = (u.cargo ?? '').toLowerCase();
      return nome.contains(q) || email.contains(q) || cargo.contains(q);
    }).toList();
  }

  Map<String, int> _contagemDepartamentos() {
    final m = <String, int>{};
    for (final u in _usuarios) {
      final d = _departamento(u);
      m[d] = (m[d] ?? 0) + 1;
    }
    return m;
  }

  /// Top departamentos + "Outros" para o gráfico de pizza.
  List<MapEntry<String, int>> _fatiasDepartamento() {
    final m = _contagemDepartamentos();
    final list = m.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    if (list.length <= 5) return list;
    final top = list.take(4).toList();
    final resto = list.skip(4).fold<int>(0, (s, e) => s + e.value);
    if (resto > 0) {
      top.add(MapEntry('Outros', resto));
    }
    return top;
  }

  int _vencimentosNoMes(DateTime mesInicio) {
    final inicio = DateTime(mesInicio.year, mesInicio.month, 1);
    final fim = DateTime(mesInicio.year, mesInicio.month + 1, 0);
    return _usuarios.where((u) {
      final d = u.dataVencimentoContrato;
      if (d == null) return false;
      return !d.isBefore(inicio) && !d.isAfter(fim);
    }).length;
  }

  List<DateTime> get _seisMeses {
    final now = DateTime.now();
    return List.generate(
      6,
      (i) => DateTime(now.year, now.month + i, 1),
    );
  }

  Map<String, int> _contagemStatus() {
    const chaves = ['Ativo', 'Férias', 'Afastado', 'Inativo'];
    final map = {for (final k in chaves) k: 0};
    for (final u in _usuarios.where((x) => !x.isPendenteAprovacao)) {
      final label = _rotuloStatusColaborador(u);
      if (map.containsKey(label)) {
        map[label] = map[label]! + 1;
      } else {
        map['Ativo'] = map['Ativo']! + 1;
      }
    }
    return map;
  }

  String _rotuloStatusColaborador(UsuarioModel u) {
    final s = (u.situacao ?? 'Ativo').toLowerCase();
    if (s.contains('férias') || s.contains('ferias')) return 'Férias';
    if (s.contains('afast')) return 'Afastado';
    if (s.contains('inativ')) return 'Inativo';
    return 'Ativo';
  }

  String _rotuloStatusExibicao(UsuarioModel u) {
    if (u.isPendenteAprovacao) return 'Pendente';
    return u.situacao?.trim().isNotEmpty == true ? u.situacao! : 'Ativo';
  }

  Color _corStatusBadge(UsuarioModel u) {
    final s = _rotuloStatusExibicao(u).toLowerCase();
    if (s.contains('pendente')) return const Color(0xFFFBBF24);
    if (s.contains('férias') || s.contains('ferias')) {
      return const Color(0xFF818CF8);
    }
    if (s.contains('afast')) return const Color(0xFFFB923C);
    if (s.contains('inativ')) return const Color(0xFF9CA3AF);
    return const Color(0xFF22C55E);
  }

  void _abrirOrganogramaInstitucional() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (ctx) => OrganogramaScreen(
          usuarioLogado: widget.usuarioLogado,
          onAbrirMeusDados: null,
          onSair: widget.onLogout,
          onBack: () => Navigator.of(ctx).pop(),
        ),
      ),
    );
  }

  Future<void> _abrirDetalhe(UsuarioModel u) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (ctx) => ColaboradorDetalheSesScreen(
          usuario: u,
          onVoltar: () => Navigator.of(ctx).pop(),
          onLogout: widget.onLogout,
          viewer: widget.usuarioLogado,
        ),
      ),
    );
    if (mounted) await _carregar();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF3F4F6),
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: widget.onVoltarAoPortal,
          tooltip: 'Portal de módulos',
        ),
        title: const Text('Gestão de Pessoas — SES-MT'),
        backgroundColor: PedidoCertoTheme.white,
        foregroundColor: const Color(0xFF1F2937),
        elevation: 0,
        actions: [
          if (widget.onAbrirAdmin != null)
            TextButton.icon(
              onPressed: widget.onAbrirAdmin,
              icon: const Icon(Icons.admin_panel_settings_outlined, size: 20),
              label: const Text('Administração'),
            ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _carregando ? null : _carregar,
          ),
        ],
      ),
      body: _carregando
          ? const Center(child: CircularProgressIndicator())
          : _erro != null
              ? Center(child: SelectableText(_erro!))
              : ConstrainedContent(
                  maxWidth: 1100,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Material(
                          color: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: BorderSide(color: Colors.grey.shade300),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: _abrirOrganogramaInstitucional,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 14),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: PedidoCertoTheme.primaryBlue
                                          .withValues(alpha: 0.09),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: const Icon(
                                      Icons.account_tree_outlined,
                                      color: PedidoCertoTheme.primaryBlue,
                                      size: 24,
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Organograma institucional',
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleSmall
                                              ?.copyWith(
                                                fontWeight: FontWeight.w700,
                                                color: const Color(0xFF111827),
                                              ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          'Governo, secretarias, unidades e setores (Macro Sigma-H)',
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall
                                              ?.copyWith(
                                                color: Colors.grey.shade600,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(Icons.chevron_right,
                                      color: Colors.grey.shade400),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              'Indicadores',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleSmall
                                  ?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: const Color(0xFF374151),
                                    letterSpacing: 0.2,
                                  ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'o que cada número representa',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(
                                      color: Colors.grey.shade500,
                                      fontWeight: FontWeight.w500,
                                    ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _buildKpiRow(context),
                        const SizedBox(height: 8),
                        Text(
                          'Férias e outros afastamentos poderão ser integrados quando houver campos dedicados no cadastro.',
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: Colors.grey.shade600,
                                    fontStyle: FontStyle.italic,
                                  ),
                        ),
                        const SizedBox(height: 20),
                        _buildTabBar(),
                        const SizedBox(height: 16),
                        _buildChartCard(context),
                        const SizedBox(height: 28),
                        _buildTabelaSection(context),
                      ],
                    ),
                  ),
                ),
    );
  }

  Widget _buildKpiRow(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final w = c.maxWidth;
        final n = w >= 1000 ? 4 : (w >= 520 ? 2 : 1);
        const gap = 12.0;
        final tileW = n == 4
            ? (w - gap * 3) / 4
            : n == 2
                ? (w - gap) / 2
                : w;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            SizedBox(
              width: tileW,
              child: _KpiCardPro(
                onTap: () => _mostrarPainelKpi(_KpiFiltro.todosCadastros),
                categoria: 'Cadastro',
                titulo: 'Colaboradores na base',
                valor: '${_usuarios.length}',
                dica: 'Total de perfis cadastrados no sistema.',
                tooltip: 'Contagem de todos os usuários retornados pela base, '
                    'independentemente de estarem ativos ou pendentes de aprovação.',
                icone: Icons.groups_2_outlined,
                corFaixa: const Color(0xFF3B82F6),
                corIcone: const Color(0xFF1D4ED8),
                fundoIcone: const Color(0xFFDBEAFE),
              ),
            ),
            SizedBox(
              width: tileW,
              child: _KpiCardPro(
                onTap: () => _mostrarPainelKpi(_KpiFiltro.contratos90Dias),
                categoria: 'Contratos',
                titulo: 'Vencimento em 90 dias',
                valor: '${_contratosVencendoEmDias(90)}',
                dica: 'Contratos com data de término no trimestre.',
                tooltip:
                    'Quantidade de colaboradores cuja data de vencimento do '
                    'contrato cai entre hoje e os próximos 90 dias.',
                icone: Icons.warning_amber_rounded,
                corFaixa: const Color(0xFFF97316),
                corIcone: const Color(0xFFC2410C),
                fundoIcone: const Color(0xFFFFEDD5),
              ),
            ),
            SizedBox(
              width: tileW,
              child: _KpiCardPro(
                onTap: () => _mostrarPainelKpi(_KpiFiltro.pendentesPerfil),
                categoria: 'Aprovação',
                titulo: 'Cadastro pendente',
                valor: '$_pendentesPerfil',
                dica: 'Aguardando análise no Macro Sigma-H.',
                tooltip:
                    'Usuários com perfil “pendente de aprovação” que ainda '
                    'não foram liberados por um administrador.',
                icone: Icons.hourglass_empty_rounded,
                corFaixa: const Color(0xFFEAB308),
                corIcone: const Color(0xFFA16207),
                fundoIcone: const Color(0xFFFEF9C3),
              ),
            ),
            SizedBox(
              width: tileW,
              child: _KpiCardPro(
                onTap: () =>
                    _mostrarPainelKpi(_KpiFiltro.solicitacoesModuloPessoas),
                categoria: 'Módulo Pessoas',
                titulo: 'Pedidos de acesso',
                valor: '$_solicitacoesModulo',
                dica: 'Solicitações de adesão a este módulo.',
                tooltip:
                    'Colaboradores que pediram liberação específica para o '
                    'módulo Gestão de Pessoas (ainda em análise).',
                icone: Icons.forward_to_inbox_rounded,
                corFaixa: const Color(0xFF22C55E),
                corIcone: const Color(0xFF15803D),
                fundoIcone: const Color(0xFFD1FAE5),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildTabBar() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFE5E7EB),
        borderRadius: BorderRadius.circular(10),
      ),
      child: LayoutBuilder(
        builder: (context, c) {
          final narrow = c.maxWidth < 520;
          if (narrow) {
            return Column(
              children: List.generate(_abas.length, (i) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: _tabButton(i, fullWidth: true),
                );
              }),
            );
          }
          return Row(
            children: [
              for (var i = 0; i < _abas.length; i++) ...[
                Expanded(child: _tabButton(i)),
                if (i < _abas.length - 1) const SizedBox(width: 6),
              ],
            ],
          );
        },
      ),
    );
  }

  static const _iconesAba = [
    Icons.pie_chart_outline_rounded,
    Icons.show_chart_rounded,
    Icons.bar_chart_rounded,
  ];

  Widget _tabButton(int i, {bool fullWidth = false}) {
    final sel = _aba == i;
    return Material(
      color: sel ? Colors.white : Colors.transparent,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: () => setState(() => _aba = i),
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          child: Row(
            mainAxisAlignment:
                fullWidth ? MainAxisAlignment.start : MainAxisAlignment.center,
            mainAxisSize: fullWidth ? MainAxisSize.max : MainAxisSize.min,
            children: [
              Icon(
                _iconesAba[i],
                size: 18,
                color: sel
                    ? PedidoCertoTheme.primaryBlue
                    : const Color(0xFF9CA3AF),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  _abas[i],
                  textAlign: fullWidth ? TextAlign.start : TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: sel ? FontWeight.w700 : FontWeight.w500,
                    color:
                        sel ? const Color(0xFF111827) : const Color(0xFF6B7280),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildChartCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE5E7EB)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _tituloGrafico(),
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: Color(0xFF111827),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _subtituloGrafico(),
            style: TextStyle(
              fontSize: 12,
              height: 1.35,
              color: Colors.grey.shade600,
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 260,
            child: _aba == 0
                ? _graficoPizza()
                : _aba == 1
                    ? _graficoLinha()
                    : _graficoBarras(),
          ),
        ],
      ),
    );
  }

  String _tituloGrafico() {
    switch (_aba) {
      case 0:
        return 'Colaboradores por departamento';
      case 1:
        return 'Vencimentos e renovações de contratos';
      default:
        return 'Situação dos colaboradores';
    }
  }

  String _subtituloGrafico() {
    switch (_aba) {
      case 0:
        return 'Proporção pelo setor ou unidade de lotação. A legenda ao lado '
            'mostra o nome e o percentual de cada fatia.';
      case 1:
        return 'Linha vermelha: contratos que vencem em cada mês. '
            'Linha verde: renovações (quando houver registro no sistema).';
      default:
        return 'Distribuição pela situação funcional informada no cadastro '
            '(pendentes de perfil não entram neste gráfico).';
    }
  }

  Widget _graficoPizza() {
    final fatias = _fatiasDepartamento();
    if (fatias.isEmpty) {
      return const Center(child: Text('Sem dados para exibir'));
    }
    final total = fatias.fold<int>(0, (s, e) => s + e.value);
    final pie = PieChart(
      PieChartData(
        sectionsSpace: 2,
        centerSpaceRadius: 36,
        sections: List.generate(fatias.length, (i) {
          final e = fatias[i];
          final pct = total > 0 ? (e.value * 100 / total).round() : 0;
          return PieChartSectionData(
            color: _coresPie[i % _coresPie.length],
            value: e.value.toDouble(),
            title: '$pct%',
            radius: 52,
            titleStyle: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          );
        }),
      ),
    );
    final legenda = ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: fatias.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, i) {
        final e = fatias[i];
        final pct = total > 0 ? (e.value * 100 / total).round() : 0;
        return Row(
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: _coresPie[i % _coresPie.length],
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                e.key,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12),
              ),
            ),
            Text(
              '$pct%',
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
            ),
          ],
        );
      },
    );
    return LayoutBuilder(
      builder: (context, c) {
        if (c.maxWidth < 420) {
          return Column(
            children: [
              SizedBox(height: 200, child: pie),
              const SizedBox(height: 16),
              legenda,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(flex: 2, child: pie),
            const SizedBox(width: 16),
            Expanded(flex: 2, child: legenda),
          ],
        );
      },
    );
  }

  Widget _graficoLinha() {
    final meses = _seisMeses;
    final fmt = DateFormat('MMM', 'pt_BR');
    final aVencer = meses.map((m) => _vencimentosNoMes(m).toDouble()).toList();
    const renovados = <double>[0, 0, 0, 0, 0, 0];

    final maxY = [
      ...aVencer,
      ...renovados,
    ].reduce((a, b) => a > b ? a : b);
    final top = maxY < 5 ? 5.0 : maxY * 1.2;

    return LineChart(
      LineChartData(
        minX: 0,
        maxX: 5,
        minY: 0,
        maxY: top,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: top > 10 ? 5 : 1,
          getDrawingHorizontalLine: (_) => const FlLine(
            color: Color(0xFFE5E7EB),
            strokeWidth: 1,
            dashArray: [4, 4],
          ),
        ),
        titlesData: FlTitlesData(
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              interval: 1,
              reservedSize: 28,
              getTitlesWidget: (v, _) {
                final i = v.round().clamp(0, 5);
                return Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    fmt.format(meses[i]).replaceAll('.', ''),
                    style:
                        const TextStyle(fontSize: 11, color: Color(0xFF6B7280)),
                  ),
                );
              },
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 28,
              interval: top > 10 ? 5 : 1,
              getTitlesWidget: (v, meta) => Text(
                v.toInt().toString(),
                style: const TextStyle(fontSize: 10, color: Color(0xFF6B7280)),
              ),
            ),
          ),
          topTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        borderData: FlBorderData(show: false),
        lineBarsData: [
          LineChartBarData(
            spots: List.generate(6, (i) => FlSpot(i.toDouble(), aVencer[i])),
            isCurved: true,
            color: const Color(0xFFEF4444),
            barWidth: 3,
            dotData: const FlDotData(show: true),
          ),
          LineChartBarData(
            spots: List.generate(6, (i) => FlSpot(i.toDouble(), renovados[i])),
            isCurved: true,
            color: const Color(0xFF22C55E),
            barWidth: 3,
            dotData: const FlDotData(show: true),
          ),
        ],
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipItems: (spots) {
              return spots.asMap().entries.map((entry) {
                final s = entry.value;
                final mes = fmt
                    .format(meses[s.x.toInt().clamp(0, 5)])
                    .replaceAll('.', '');
                final label = entry.key == 0 ? 'A vencer' : 'Renovados';
                return LineTooltipItem(
                  '$mes\n$label: ${s.y.toInt()}',
                  const TextStyle(color: Colors.white, fontSize: 12),
                );
              }).toList();
            },
          ),
        ),
      ),
    );
  }

  Widget _graficoBarras() {
    final map = _contagemStatus();
    const ordem = ['Ativo', 'Férias', 'Afastado', 'Inativo'];
    final vals = ordem.map((k) => map[k]!.toDouble()).toList();
    final maxY = vals.reduce((a, b) => a > b ? a : b);
    final top = maxY < 5 ? 5.0 : maxY * 1.15;

    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        maxY: top,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: top > 20 ? 10 : 5,
          getDrawingHorizontalLine: (_) => const FlLine(
            color: Color(0xFFE5E7EB),
            strokeWidth: 1,
            dashArray: [4, 4],
          ),
        ),
        titlesData: FlTitlesData(
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 32,
              getTitlesWidget: (v, _) {
                final i = v.toInt().clamp(0, 3);
                return Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    ordem[i],
                    style:
                        const TextStyle(fontSize: 11, color: Color(0xFF6B7280)),
                  ),
                );
              },
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 28,
              interval: top > 20 ? 10 : 5,
              getTitlesWidget: (v, _) => Text(
                v.toInt().toString(),
                style: const TextStyle(fontSize: 10, color: Color(0xFF6B7280)),
              ),
            ),
          ),
          topTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        borderData: FlBorderData(show: false),
        barGroups: List.generate(4, (i) {
          return BarChartGroupData(
            x: i,
            barRods: [
              BarChartRodData(
                toY: vals[i],
                color: const Color(0xFF3B82F6),
                width: 28,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(4)),
              ),
            ],
          );
        }),
      ),
    );
  }

  Widget _buildTabelaSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Colaboradores na base',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
                color: const Color(0xFF111827),
              ),
        ),
        const SizedBox(height: 4),
        Text(
          'Lista deste painel — use a busca para localizar por nome, e-mail ou cargo.',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Colors.grey.shade600,
              ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _busca,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'Buscar por nome, email ou cargo...',
            hintStyle: TextStyle(color: Colors.grey.shade500, fontSize: 14),
            prefixIcon: Icon(Icons.search, color: Colors.grey.shade500),
            filled: true,
            fillColor: Colors.white,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(
                  color: PedidoCertoTheme.primaryBlue, width: 1.5),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE5E7EB)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: LayoutBuilder(
            builder: (context, c) {
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minWidth: c.maxWidth),
                  child: DataTable(
                    headingRowColor: WidgetStateProperty.all(
                      const Color(0xFFF9FAFB),
                    ),
                    dataRowMinHeight: 52,
                    dataRowMaxHeight: 80,
                    headingRowHeight: 44,
                    horizontalMargin: 16,
                    columnSpacing: 20,
                    columns: const [
                      DataColumn(
                        label: Text(
                          'NOME',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 11,
                            letterSpacing: 0.5,
                            color: Color(0xFF374151),
                          ),
                        ),
                      ),
                      DataColumn(
                        label: Text(
                          'EMAIL',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 11,
                            letterSpacing: 0.5,
                            color: Color(0xFF374151),
                          ),
                        ),
                      ),
                      DataColumn(
                        label: Text(
                          'CARGO',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 11,
                            letterSpacing: 0.5,
                            color: Color(0xFF374151),
                          ),
                        ),
                      ),
                      DataColumn(
                        label: Text(
                          'DEPARTAMENTO',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 11,
                            letterSpacing: 0.5,
                            color: Color(0xFF374151),
                          ),
                        ),
                      ),
                      DataColumn(
                        label: Text(
                          'CONTRATO',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 11,
                            letterSpacing: 0.5,
                            color: Color(0xFF374151),
                          ),
                        ),
                      ),
                      DataColumn(
                        label: Text(
                          'STATUS',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 11,
                            letterSpacing: 0.5,
                            color: Color(0xFF374151),
                          ),
                        ),
                      ),
                      DataColumn(
                        label: Text(
                          'AÇÕES',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 11,
                            letterSpacing: 0.5,
                            color: Color(0xFF374151),
                          ),
                        ),
                      ),
                    ],
                    rows: _filtrados.map((u) {
                      final fmt = DateFormat('dd/MM/yyyy');
                      return DataRow(
                        cells: [
                          DataCell(
                            Text(
                              u.nome,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                                color: Color(0xFF111827),
                              ),
                            ),
                          ),
                          DataCell(
                            Text(
                              u.email ?? '—',
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.grey.shade700,
                              ),
                            ),
                          ),
                          DataCell(
                            Text(
                              u.cargo ?? '—',
                              style: const TextStyle(fontSize: 13),
                            ),
                          ),
                          DataCell(
                            Text(
                              _departamento(u),
                              style: const TextStyle(fontSize: 13),
                            ),
                          ),
                          DataCell(
                            Column(
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  u.regimeContrato ?? 'Contrato',
                                  style: const TextStyle(fontSize: 12),
                                ),
                                if (u.dataVencimentoContrato != null)
                                  Text(
                                    'Até: ${fmt.format(u.dataVencimentoContrato!)}',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          DataCell(
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color:
                                    _corStatusBadge(u).withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                _rotuloStatusExibicao(u),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: _corStatusBadge(u),
                                ),
                              ),
                            ),
                          ),
                          DataCell(
                            TextButton.icon(
                              onPressed: () => _abrirDetalhe(u),
                              icon: const Icon(Icons.visibility_outlined,
                                  size: 18),
                              label: const Text('Ver'),
                              style: TextButton.styleFrom(
                                foregroundColor: PedidoCertoTheme.primaryBlue,
                              ),
                            ),
                          ),
                        ],
                      );
                    }).toList(),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _KpiCardPro extends StatelessWidget {
  const _KpiCardPro({
    required this.onTap,
    required this.categoria,
    required this.titulo,
    required this.valor,
    required this.dica,
    required this.tooltip,
    required this.icone,
    required this.corFaixa,
    required this.corIcone,
    required this.fundoIcone,
  });

  final VoidCallback onTap;
  final String categoria;
  final String titulo;
  final String valor;
  final String dica;
  final String tooltip;
  final IconData icone;
  final Color corFaixa;
  final Color corIcone;
  final Color fundoIcone;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: '$tooltip\n\nClique para ver a lista.',
      waitDuration: const Duration(milliseconds: 450),
      child: Material(
        color: Colors.white,
        elevation: 1,
        shadowColor: Colors.black.withValues(alpha: 0.08),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: Color(0xFFE5E7EB)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          hoverColor: PedidoCertoTheme.primaryBlue.withValues(alpha: 0.04),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(width: 5, color: corFaixa),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(9),
                          decoration: BoxDecoration(
                            color: fundoIcone,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(icone, size: 22, color: corIcone),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                categoria.toUpperCase(),
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.6,
                                  color: Colors.grey.shade500,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                titulo,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  height: 1.2,
                                  color: Color(0xFF111827),
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                valor,
                                style: const TextStyle(
                                  fontSize: 26,
                                  fontWeight: FontWeight.w800,
                                  height: 1,
                                  color: Color(0xFF111827),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                dica,
                                style: TextStyle(
                                  fontSize: 11,
                                  height: 1.25,
                                  color: Colors.grey.shade600,
                                ),
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'Ver lista',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: PedidoCertoTheme.primaryBlue,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../modules/usuarios/models/usuario_model.dart';
import '../../../../modules/usuarios/repositories/usuario_repository.dart';
import '../../data/liminares_repository.dart';
import '../../data/sis_liminar_acesso_efetivo.dart';
import '../../data/sis_liminar_perfil_operador_efetivo.dart';
import '../../domain/sis_liminar_perfil_operador.dart';
import '../../domain/liminar_assessoramento_kpis.dart';
import '../../domain/liminar_assessoramento_pastas.dart';
import '../../domain/liminar_models.dart';
import '../../domain/liminar_rules.dart';
import '../../domain/sis_liminar_visibilidade.dart';
import '../sis_liminar_theme.dart';
import 'sis_liminar_pasta_equipe_page.dart';

Future<({List<LiminarSetor> setores, List<UsuarioModel> usuarios})> _painelSetoresUsuarios(
  LiminaresRepository repo,
) async {
  final setores = await repo.listarSetoresLiminar(apenasAtivos: true);
  final usuarios = await UsuarioRepository().getUsuarios();
  return (setores: setores, usuarios: usuarios);
}

String? _nomeUsuarioPainel(List<UsuarioModel> usuarios, String? id) {
  if (id == null || id.trim().isEmpty) return null;
  for (final u in usuarios) {
    if (u.id != null && u.id == id) return u.nome;
  }
  return null;
}

/// Painel tático: KPIs das pastas de assessoramento (1–5) e setores de referência.
class SisLiminarPainelAssessoramentoPage extends StatelessWidget {
  const SisLiminarPainelAssessoramentoPage({
    super.key,
    required this.repo,
    required this.onAbrirLiminar,
    this.usuarioLogado,
    required this.acesso,
  });

  final LiminaresRepository repo;
  final void Function(String liminarId) onAbrirLiminar;
  final UsuarioModel? usuarioLogado;
  final SisLiminarAcessoEfetivo acesso;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final todos = repo.all;
    final alertas = repo.alertas;
    final moedaResumo = NumberFormat.currency(locale: 'pt_BR', symbol: r'R$ ');
    final w = MediaQuery.sizeOf(context).width;
    final pad = w < 600 ? 12.0 : 20.0;

    return ColoredBox(
      color: SisLiminarTheme.pageBg,
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1400),
          child: FutureBuilder(
            future: _painelSetoresUsuarios(repo),
            builder: (context, snap) {
              final data = snap.data;
              final setores = data?.setores ?? const <LiminarSetor>[];
              final usuarios = data?.usuarios ?? const <UsuarioModel>[];
              final veTodas = acesso.veTodasAsPastas;
              final vinculo =
                  acesso.pastasVinculoUsuario(usuarioLogado?.id, setores);
              Set<int>? pastasOvAlertas;
              if (!veTodas) {
                if (vinculo.isNotEmpty) pastasOvAlertas = vinculo;
              }

              late final List<Liminar> liminaresEscopo;
              late final Set<String>? liminarIdsEscopoAlertas;
              if (veTodas) {
                liminaresEscopo = todos;
                liminarIdsEscopoAlertas = null;
              } else if (vinculo.isEmpty) {
                liminaresEscopo = const [];
                liminarIdsEscopoAlertas = <String>{};
              } else {
                liminaresEscopo = todos.where((l) {
                  return pastasAssessoramentoParaLiminar(l)
                      .any((p) => vinculo.contains(p.numero));
                }).toList();
                liminarIdsEscopoAlertas = {
                  for (final l in liminaresEscopo)
                    if (l.id.trim().isNotEmpty) l.id.trim(),
                };
              }

              final kpisFull = computeKpisPastasAssessoramento(
                liminares: liminaresEscopo,
                alertas: alertas,
                liminarIdsEscopoAlertas: liminarIdsEscopoAlertas,
                usuarioIdAlertas: usuarioLogado?.id,
                administradorVeTodasPastasAlertas: acesso.veTodasAsPastas,
                setoresAlertas: setores,
                perfilOperadorAlertas: acesso.perfilOperador,
                pastasPermitidasOverrideAlertas: pastasOvAlertas,
              );
              final kpis = veTodas
                  ? kpisFull
                  : kpisFull
                      .where((k) => vinculo.contains(k.pasta.numero))
                      .toList();

              final carteiraAbertaGeral = liminaresEscopo
                  .where((l) => !l.isCumprida)
                  .fold<double>(0, (s, l) => s + (l.valorCausa ?? 0));
              final emAbertoGeral =
                  kpis.fold<int>(0, (s, k) => s + k.emAberto);
              final cols = w > 1200
                  ? 3
                  : w > 760
                      ? 2
                      : 1;

              return SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(pad, 16, pad, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Painel tático de assessoramento por pasta',
                      style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Carteira, filas por competência (1–5), risco operacional e CNJ prioritários — visão para gestores e alta gestão.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: Colors.grey.shade800,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _faixaDistribuicaoGlobalKpis(theme, kpis),
                    const SizedBox(height: 12),
                    Material(
                      color: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                        side: BorderSide(color: SisLiminarTheme.sidebarActive.withValues(alpha: 0.25)),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        child: Wrap(
                          spacing: 20,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.account_balance_wallet_outlined,
                                    size: 18, color: SisLiminarTheme.sidebarBg),
                                const SizedBox(width: 8),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      veTodas
                                          ? 'Carteira em aberto (todas as pastas)'
                                          : 'Carteira em aberto (suas pastas)',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.grey.shade700,
                                      ),
                                    ),
                                    Text(
                                      moedaResumo.format(carteiraAbertaGeral),
                                      style: theme.textTheme.titleMedium?.copyWith(
                                        fontWeight: FontWeight.w900,
                                        color: SisLiminarTheme.sidebarBg,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.folder_open_outlined,
                                    size: 18, color: Colors.orange.shade800),
                                const SizedBox(width: 8),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      veTodas
                                          ? 'Liminares em aberto (situação agregada)'
                                          : 'Liminares em aberto (suas pastas)',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.grey.shade700,
                                      ),
                                    ),
                                    Text(
                                      '$emAbertoGeral',
                                      style: theme.textTheme.titleMedium?.copyWith(
                                        fontWeight: FontWeight.w900,
                                        color: Colors.orange.shade900,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            Text(
                              'Status por pasta usa a mesma regra da ficha (cumprida só com todas as pastas OK).',
                              style: TextStyle(fontSize: 11, color: Colors.grey.shade600, height: 1.3),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Cada pasta agrupa tipos de pedido na liminar. Ao cadastrar, são gerados alertas por pasta '
                      'afetada, com o setor de referência para encaminhamento. Os números abaixo refletem as '
                      'liminares carregadas neste momento. O setor exibido usa o cadastro de setores (pasta '
                      'vinculada) e, na Pasta 5, fallbacks configuráveis.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: Colors.grey.shade800,
                        height: 1.4,
                      ),
                    ),
                    FutureBuilder<SisLiminarPerfilOperador?>(
                      future: SisLiminarPerfilOperadorEfetivo.paraUsuario(usuarioLogado),
                      builder: (context, snapPerfil) {
                        final comPasta = setores.where((s) => s.assessoramentoPasta != null).length;
                        return Padding(
                          padding: const EdgeInsets.only(top: 14),
                          child: Material(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            elevation: 1,
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Icon(Icons.hub_outlined, color: SisLiminarTheme.sidebarBg, size: 26),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Papéis e setores competentes',
                                          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          snapPerfil.data == null
                                              ? 'Use o menu no rodapé para escolher Gerente (módulo liminares), Administrativo, Assessor ou Responsável pelo setor; '
                                                  'ou peça ao administrador o perfil Gerente do módulo em Configurações. '
                                                  'Na abertura da liminar, o assessor da pasta registra leitura; '
                                                  'o responsável do setor (por pasta) registra o recebimento.'
                                              : 'Seu perfil agora: ${snapPerfil.data!.labelPt}. '
                                                  '$comPasta setor(es) com pasta (1–5) vinculada no cadastro de setores.',
                                          style: theme.textTheme.bodySmall?.copyWith(
                                            color: Colors.grey.shade800,
                                            height: 1.4,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                    if (snap.connectionState == ConnectionState.waiting) ...[
                      const SizedBox(height: 24),
                      const Center(child: Padding(
                        padding: EdgeInsets.all(24),
                        child: CircularProgressIndicator(),
                      )),
                    ] else ...[
                      const SizedBox(height: 20),
                      if (kpis.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 20),
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 420),
                              child: Text(
                                !veTodas && vinculo.isEmpty
                                    ? 'Nenhuma pasta de assessoramento está vinculada ao seu usuário. '
                                        'Peça ao gerente do módulo ou ao administrador para incluí-lo como '
                                        'assessor da pasta ou responsável do setor em Configurações → Setores.'
                                    : 'Não há liminares no escopo das suas pastas no momento.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  height: 1.4,
                                  color: Colors.grey.shade800,
                                ),
                              ),
                            ),
                          ),
                        )
                      else
                        LayoutBuilder(
                          builder: (context, c) {
                            final cross = cols;
                            const gap = 12.0;
                            final wc = (c.maxWidth - gap * (cross - 1)) / cross;
                            return Wrap(
                              spacing: gap,
                              runSpacing: gap,
                              children: [
                                for (var i = 0; i < kpis.length; i++)
                                  SizedBox(
                                    width: wc,
                                    child: _PastaKpiCard(
                                      kpi: kpis[i],
                                      repo: repo,
                                      setores: setores,
                                      onAbrirLiminar: onAbrirLiminar,
                                      onExplorarPasta: () {
                                        if (!usuarioPodeAcessarPastaSisLiminar(
                                          usuario: usuarioLogado,
                                          pasta: kpis[i].pasta,
                                          setores: setores,
                                          veTodasOverride: acesso.veTodasAsPastas,
                                          vinculoPastasOverride: acesso
                                              .pastasVinculoUsuario(
                                                  usuarioLogado?.id, setores),
                                        )) {
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                            const SnackBar(
                                              content: Text(
                                                'Sem permissão para abrir esta pasta.',
                                              ),
                                            ),
                                          );
                                          return;
                                        }
                                        Navigator.of(context).push<void>(
                                          MaterialPageRoute<void>(
                                            builder: (ctx) =>
                                                SisLiminarPastaEquipePage(
                                              repo: repo,
                                              pasta: kpis[i].pasta,
                                              onAbrirLiminar: onAbrirLiminar,
                                              usuarioLogado: usuarioLogado,
                                              acessoPastas: acesso,
                                              contextoAbertura:
                                                  SisLiminarPastaEquipeContexto
                                                      .equipeCompleta,
                                              setoresTitulosPastas: setores,
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                              ],
                            );
                          },
                        ),
                      const SizedBox(height: 24),
                      if (veTodas || vinculo.isNotEmpty)
                        _legendaSetores(
                          theme,
                          setores,
                          usuarios,
                          apenasPastasNumeros: veTodas ? null : vinculo,
                        ),
                    ],
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _legendaSetores(
    ThemeData theme,
    List<LiminarSetor> setores,
    List<UsuarioModel> usuarios, {
    Set<int>? apenasPastasNumeros,
  }) {
    final pastasLoop = apenasPastasNumeros == null
        ? PastaAssessoramento.values
        : PastaAssessoramento.values
            .where((p) => apenasPastasNumeros.contains(p.numero));
    return Material(
      color: Colors.white,
      elevation: 1,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Setores de referência (encaminhamento)',
              style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            for (final p in pastasLoop)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 88,
                      child: Text(
                        p.tipoBadge,
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        () {
                          LiminarSetor? setorPasta() {
                            for (final s in setores) {
                              if (s.ativo && s.assessoramentoPasta == p.numero) {
                                return s;
                              }
                            }
                            return null;
                          }

                          final sp = setorPasta();
                          String? nomesIds(List<String> ids) {
                            if (ids.isEmpty) return null;
                            final partes = <String>[];
                            for (final id in ids) {
                              final n = _nomeUsuarioPainel(usuarios, id);
                              if (n != null && n.isNotEmpty) partes.add(n);
                            }
                            return partes.isEmpty ? null : partes.join(', ');
                          }

                          final na = sp == null ? null : nomesIds(sp.assessoresPastaUsuarioIds);
                          final nr = sp == null ? null : nomesIds(sp.responsaveisSetorUsuarioIds);
                          final base = PastaAssessoramentoRef.fromEnum(p).tituloParaExibicao(setores);
                          final extra = <String>[];
                          if (na != null && na.isNotEmpty) {
                            extra.add('Assessor pasta: $na');
                          }
                          if (nr != null && nr.isNotEmpty) {
                            extra.add('Resp. setor: $nr');
                          }
                          if (extra.isEmpty) return base;
                          return '$base · ${extra.join(' · ')}';
                        }(),
                        style: TextStyle(fontSize: 13, height: 1.35, color: Colors.grey.shade800),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            Text(
              'Configure por pasta o setor (sigla), o usuário assessor da pasta e o responsável do setor '
              'em Configurações → Setores das pastas. '
              'No Supabase, a view `vw_liminar_kpis_alertas_pasta` agrega alertas por pasta para BI.',
              style: TextStyle(fontSize: 12, height: 1.35, color: Colors.grey.shade600),
            ),
          ],
        ),
      ),
    );
  }

  /// Faixa executiva: proporção das situações somando o escopo de pastas visíveis no painel.
  Widget _faixaDistribuicaoGlobalKpis(
    ThemeData theme,
    List<PastaAssessoramentoKpi> kpis,
  ) {
    var aCumprir = 0;
    var emCumprimento = 0;
    var cumpridas = 0;
    var atrasadas = 0;
    var aguardando = 0;
    for (final k in kpis) {
      aCumprir += k.aCumprir;
      emCumprimento += k.emCumprimento;
      cumpridas += k.cumpridas;
      atrasadas += k.atrasadas;
      aguardando += k.aguardandoManifestacao;
    }
    final total =
        aCumprir + emCumprimento + cumpridas + atrasadas + aguardando;

    Widget legenda(String rotulo, int n, Color cor) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: cor,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            '$rotulo: $n',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Colors.grey.shade800,
            ),
          ),
        ],
      );
    }

    return Material(
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: SisLiminarTheme.sidebarActive.withValues(alpha: 0.22),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.pie_chart_outline,
                    size: 20, color: SisLiminarTheme.sidebarBg),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Distribuição tática das situações (agregado das pastas no escopo)',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              total == 0
                  ? 'Sem liminares com situação computada neste recorte.'
                  : 'Proporção entre a cumprir, em cumprimento, cumpridas, atrasadas e aguardando manifestação — mesma regra da ficha.',
              style: TextStyle(
                fontSize: 11,
                height: 1.35,
                color: Colors.grey.shade700,
              ),
            ),
            const SizedBox(height: 10),
            if (total == 0)
              Container(
                height: 12,
                decoration: BoxDecoration(
                  color: Colors.grey.shade200,
                  borderRadius: BorderRadius.circular(6),
                ),
              )
            else
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: SizedBox(
                  height: 14,
                  child: Row(
                    children: [
                      if (aCumprir > 0)
                        Expanded(
                          flex: aCumprir,
                          child: ColoredBox(
                            color: Colors.blue.shade600,
                          ),
                        ),
                      if (emCumprimento > 0)
                        Expanded(
                          flex: emCumprimento,
                          child: ColoredBox(
                            color: Colors.orange.shade700,
                          ),
                        ),
                      if (cumpridas > 0)
                        Expanded(
                          flex: cumpridas,
                          child: ColoredBox(
                            color: Colors.green.shade600,
                          ),
                        ),
                      if (atrasadas > 0)
                        Expanded(
                          flex: atrasadas,
                          child: ColoredBox(
                            color: Colors.red.shade700,
                          ),
                        ),
                      if (aguardando > 0)
                        Expanded(
                          flex: aguardando,
                          child: ColoredBox(
                            color: Colors.purple.shade700,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 14,
              runSpacing: 8,
              children: [
                legenda('A cumprir', aCumprir, Colors.blue.shade600),
                legenda('Em cumprimento', emCumprimento, Colors.orange.shade700),
                legenda('Cumpridas', cumpridas, Colors.green.shade600),
                legenda('Atrasadas', atrasadas, Colors.red.shade700),
                legenda('Aguard. manif.', aguardando, Colors.purple.shade700),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PastaKpiCard extends StatelessWidget {
  const _PastaKpiCard({
    required this.kpi,
    required this.repo,
    required this.setores,
    required this.onAbrirLiminar,
    required this.onExplorarPasta,
  });

  final PastaAssessoramentoKpi kpi;
  final LiminaresRepository repo;
  final List<LiminarSetor> setores;
  final void Function(String liminarId) onAbrirLiminar;
  final VoidCallback onExplorarPasta;

  @override
  Widget build(BuildContext context) {
    final p = kpi.pasta;
    final theme = Theme.of(context);
    final agora = DateTime.now();
    final conj = repo.all.where((l) => pastasAssessoramentoParaLiminar(l).contains(p)).toList()
      ..sort((a, b) => _compareLiminarPorUrgencia(a, b, agora));
    final lims = conj.take(4).toList();
    final naoC = conj.where((l) => !l.isCumprida).toList();
    final nUrg = naoC
        .where(
          (l) =>
              l.prioridade == PrioridadeLiminar.emergencia ||
              l.prioridade == PrioridadeLiminar.urgencia ||
              l.urgencia,
        )
        .length;
    final nDpAlta = naoC
        .where(
          (l) =>
              l.prioridadeDpEstadual == PrioridadeDpEstadual.p0 ||
              l.prioridadeDpEstadual == PrioridadeDpEstadual.p1,
        )
        .length;
    final nAtraso = naoC
        .where((l) => statusParaExibicao(l, agora) == StatusLiminar.atrasada)
        .length;
    final valorAberto = naoC.fold<double>(
      0,
      (s, l) => s + (l.valorCausa ?? 0),
    );
    final moeda = NumberFormat.currency(locale: 'pt_BR', symbol: r'R$ ');

    return Material(
      elevation: 1,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: SisLiminarTheme.primaryBlue.withValues(alpha: 0.12),
                  child: Text(
                    '${p.numero}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: SisLiminarTheme.primaryBlue,
                      fontSize: 13,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p.tituloParaExibicao(setores),
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      Text(
                        'Ref.: ${p.setorEncaminhamentoResolvido(setores)}',
                        style: TextStyle(fontSize: 10, color: Colors.grey.shade700),
                      ),
                    ],
                  ),
                ),
                if (kpi.alertasNaoLidosDestaPasta > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${kpi.alertasNaoLidosDestaPasta} alerta(s)',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: Colors.red.shade800,
                      ),
                    ),
                  ),
              ],
            ),
            if (naoC.isNotEmpty && (nUrg > 0 || nDpAlta > 0 || nAtraso > 0)) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 4,
                runSpacing: 4,
                children: [
                  if (nUrg > 0) _kpiPillResumo('Prioridade alta', nUrg, Colors.deepOrange.shade800),
                  if (nDpAlta > 0) _kpiPillResumo('DP P0/P1', nDpAlta, Colors.red.shade800),
                  if (nAtraso > 0) _kpiPillResumo('Em atraso', nAtraso, SisLiminarTheme.danger),
                ],
              ),
            ],
            const SizedBox(height: 8),
            Text(
              'Valor em aberto (carteira)',
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 2),
            Text(
              moeda.format(valorAberto),
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: SisLiminarTheme.sidebarBg,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _statBox(
                    theme,
                    '${kpi.liminaresDistintas}',
                    'Total',
                    SisLiminarTheme.primaryBlue,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: _statBox(
                    theme,
                    '${kpi.emAberto}',
                    'Abertas',
                    Colors.orange.shade800,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: _statBox(
                    theme,
                    '${kpi.novasUltimos30Dias}',
                    'Novas 30d',
                    Colors.teal.shade800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'Situação (regra das pastas)',
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                _chipStatusCompact('A cumprir', kpi.aCumprir, Colors.blue.shade700),
                _chipStatusCompact('Em cumpr.', kpi.emCumprimento, Colors.orange.shade800),
                _chipStatusCompact('Cumpridas', kpi.cumpridas, Colors.green.shade800),
                _chipStatusCompact('Atrasadas', kpi.atrasadas, Colors.red.shade800),
                _chipStatusCompact('Aguard. manif.', kpi.aguardandoManifestacao, Colors.purple.shade800),
              ],
            ),
            if (lims.isNotEmpty) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Icon(Icons.gavel_outlined, size: 14, color: Colors.grey.shade700),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      'CNJ (processos mais urgentes)',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              SizedBox(
                height: 168,
                child: ListView.separated(
                  padding: EdgeInsets.zero,
                  physics: const ClampingScrollPhysics(),
                  itemCount: lims.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 6),
                  itemBuilder: (context, i) {
                    final l = lims[i];
                    return _MiniProcessoRow(
                      l: l,
                      agora: agora,
                      onTap: () => onAbrirLiminar(l.id),
                    );
                  },
                ),
              ),
            ] else ...[
              const SizedBox(height: 8),
              Text(
                'Nenhuma liminar nesta pasta no momento.',
                style: TextStyle(fontSize: 11, color: Colors.grey.shade600, fontStyle: FontStyle.italic),
              ),
            ],
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: onExplorarPasta,
                icon: const Icon(Icons.groups_2_outlined, size: 18),
                label: const Text('Assessores, responsáveis e processos desta pasta'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statBox(ThemeData theme, String valor, String rotulo, Color accent) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: accent.withValues(alpha: 0.25)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        child: Column(
          children: [
            Text(valor, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900, color: accent)),
            Text(rotulo, style: TextStyle(fontSize: 10, color: Colors.grey.shade800, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }

  Widget _chipStatusCompact(String label, int n, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.22)),
      ),
      child: Text(
        '$label: $n',
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color),
      ),
    );
  }
}

/// Ordena por: não cumpridas primeiro; semáforo do prazo (vermelho → amarelo → verde); DP (P0…P3); prazo mais próximo.
int _compareLiminarPorUrgencia(Liminar a, Liminar b, DateTime agora) {
  final ac = a.isCumprida ? 1 : 0;
  final bc = b.isCumprida ? 1 : 0;
  if (ac != bc) return ac.compareTo(bc);
  const order = <String, int>{'vermelho': 0, 'amarelo': 1, 'verde': 2};
  final oa = order[semaforoPrazo(a.prazoFinal, agora)] ?? 2;
  final ob = order[semaforoPrazo(b.prazoFinal, agora)] ?? 2;
  if (oa != ob) return oa.compareTo(ob);
  final da = _pesoDp(a.prioridadeDpEstadual);
  final db = _pesoDp(b.prioridadeDpEstadual);
  if (da != db) return da.compareTo(db);
  if (a.prioridade.diasUteisPadrao != b.prioridade.diasUteisPadrao) {
    return a.prioridade.diasUteisPadrao.compareTo(b.prioridade.diasUteisPadrao);
  }
  final pa = a.prazoFinal;
  final pb = b.prazoFinal;
  if (pa == null && pb == null) return 0;
  if (pa == null) return 1;
  if (pb == null) return -1;
  return pa.compareTo(pb);
}

int _pesoDp(PrioridadeDpEstadual p) {
  switch (p) {
    case PrioridadeDpEstadual.p0:
      return 0;
    case PrioridadeDpEstadual.p1:
      return 1;
    case PrioridadeDpEstadual.p2:
      return 2;
    case PrioridadeDpEstadual.p3:
      return 3;
  }
}

String _textoPrazoLiminar(Liminar l, DateTime agora) {
  if (l.isCumprida) return 'Situação: cumprida';
  final d = duracaoAtePrazo(l.prazoFinal, agora);
  if (d == null) return 'Prazo final não definido';
  if (d.isNegative) {
    final hAbs = d.inHours.abs();
    if (hAbs < 48) return 'Prazo vencido · há ${hAbs}h';
    return 'Prazo vencido · há ${d.inDays.abs()}d';
  }
  final dias = d.inDays;
  final horas = d.inHours.remainder(24);
  if (dias == 0) return 'Restam ${horas}h até o fim do prazo';
  return 'Restam ${dias}d ${horas}h até o fim do prazo';
}

Widget _kpiPillResumo(String label, int n, Color c) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: c.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: c.withValues(alpha: 0.35)),
    ),
    child: Text(
      '$label: $n',
      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: c),
    ),
  );
}

Color _corBarraPrazo(Liminar l, DateTime agora) {
  if (l.isCumprida) return Colors.grey.shade500;
  if (l.prazoFinal == null) return Colors.blueGrey.shade300;
  switch (semaforoPrazo(l.prazoFinal, agora)) {
    case 'vermelho':
      return Colors.red.shade600;
    case 'amarelo':
      return Colors.amber.shade800;
    default:
      return Colors.green.shade600;
  }
}

Color _corPrioridadeCadastro(PrioridadeLiminar p) {
  switch (p) {
    case PrioridadeLiminar.emergencia:
      return Colors.red.shade900;
    case PrioridadeLiminar.urgencia:
      return Colors.deepOrange.shade800;
    case PrioridadeLiminar.eletivo:
      return Colors.blueGrey.shade700;
  }
}

Widget _chipEtiqueta(String texto, Color fg) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    decoration: BoxDecoration(
      color: fg.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(6),
      border: Border.all(color: fg.withValues(alpha: 0.35)),
    ),
    child: Text(
      texto,
      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: fg),
    ),
  );
}

class _MiniProcessoRow extends StatelessWidget {
  const _MiniProcessoRow({
    required this.l,
    required this.agora,
    required this.onTap,
  });

  final Liminar l;
  final DateTime agora;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final pj = l.processoJudicial.trim();
    final sig = l.processoSigadoc.trim();
    final primary = l.numeroParaCartoesLista;
    final String? outraRef = pj.isNotEmpty && sig.isNotEmpty && pj != sig
        ? (primary == pj ? sig : pj)
        : null;
    final bar = _corBarraPrazo(l, agora);
    final prazoTxt = _textoPrazoLiminar(l, agora);
    final sem = l.isCumprida
        ? 'cumprida'
        : (l.prazoFinal == null ? 'indef' : semaforoPrazo(l.prazoFinal, agora));
    final iconCor = l.isCumprida
        ? Colors.grey.shade700
        : l.prazoFinal == null
            ? Colors.blueGrey.shade600
            : sem == 'vermelho'
                ? Colors.red.shade800
                : sem == 'amarelo'
                    ? Colors.amber.shade900
                    : Colors.green.shade800;

    return Material(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(width: 4, color: bar),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(8, 8, 4, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            primary,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w900,
                              color: Colors.blueGrey.shade900,
                              height: 1.2,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            outraRef != null
                                ? '$outraRef · ${l.nomePacientesParaListagens}'
                                : l.nomePacientesParaListagens,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11, color: Colors.grey.shade800),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 4,
                            runSpacing: 4,
                            children: [
                              _chipEtiqueta(
                                l.naturezaEnum.labelPt,
                                l.naturezaEnum == NaturezaLiminar.extrajudicial
                                    ? Colors.deepPurple.shade900
                                    : Colors.blue.shade900,
                              ),
                              _chipEtiqueta(l.prioridade.labelPt, _corPrioridadeCadastro(l.prioridade)),
                              _chipEtiqueta('DP ${l.prioridadeDpEstadual.dbValue}', Colors.blueGrey.shade800),
                              if (l.urgencia) _chipEtiqueta('Urgência', Colors.red.shade900),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Icon(Icons.schedule, size: 14, color: iconCor),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  prazoTxt,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.grey.shade900,
                                  ),
                                ),
                              ),
                              Icon(Icons.chevron_right, size: 18, color: Colors.grey.shade600),
                            ],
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

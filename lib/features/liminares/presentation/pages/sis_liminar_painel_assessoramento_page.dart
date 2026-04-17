import 'package:flutter/material.dart';

import '../../data/liminares_repository.dart';
import '../../data/sis_liminar_perfil_operador_prefs.dart';
import '../../domain/sis_liminar_perfil_operador.dart';
import '../../domain/liminar_assessoramento_kpis.dart';
import '../../domain/liminar_assessoramento_pastas.dart';
import '../../domain/liminar_models.dart';
import '../sis_liminar_theme.dart';

/// Painel tático: KPIs das pastas de assessoramento (1–5) e setores de referência.
class SisLiminarPainelAssessoramentoPage extends StatelessWidget {
  const SisLiminarPainelAssessoramentoPage({
    super.key,
    required this.repo,
    required this.onAbrirLiminar,
  });

  final LiminaresRepository repo;
  final void Function(String liminarId) onAbrirLiminar;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final todos = repo.all;
    final alertas = repo.alertas;
    final kpis = computeKpisPastasAssessoramento(liminares: todos, alertas: alertas);
    final w = MediaQuery.sizeOf(context).width;
    final pad = w < 600 ? 12.0 : 20.0;
    final cols = w > 1200
        ? 3
        : w > 760
            ? 2
            : 1;

    return ColoredBox(
      color: SisLiminarTheme.pageBg,
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1400),
          child: FutureBuilder<List<LiminarSetor>>(
            future: repo.listarSetoresLiminar(apenasAtivos: true),
            builder: (context, snap) {
              final setores = snap.data ?? const <LiminarSetor>[];
              return SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(pad, 16, pad, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Pastas de assessoramento',
                      style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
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
                      future: SisLiminarPerfilOperadorPrefs.getPerfil(),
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
                                              ? 'Use o menu no rodapé para escolher Gestor, Administrativo, Assessor ou Responsável pelo setor. '
                                                  'Assessor e Responsável pelo setor habilitam o registro automático de leitura ao abrir uma liminar.'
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
                      LayoutBuilder(
                        builder: (context, c) {
                          final cross = cols;
                          return GridView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: cross,
                              mainAxisSpacing: 14,
                              crossAxisSpacing: 14,
                              childAspectRatio: cross >= 3 ? 1.15 : (cross == 2 ? 1.05 : 1.0),
                            ),
                            itemCount: kpis.length,
                            itemBuilder: (ctx, i) => _PastaKpiCard(
                              kpi: kpis[i],
                              repo: repo,
                              setores: setores,
                              onAbrirLiminar: onAbrirLiminar,
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 24),
                      _legendaSetores(theme, setores),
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

  Widget _legendaSetores(ThemeData theme, List<LiminarSetor> setores) {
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
            for (final p in PastaAssessoramento.values)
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
                        '${p.tituloAmigavel} → ${p.setorEncaminhamentoResolvido(setores)}',
                        style: TextStyle(fontSize: 13, height: 1.35, color: Colors.grey.shade800),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            Text(
              'Configure qual setor responde por cada pasta em Configurações → Setores competentes. '
              'No Supabase, a view `vw_liminar_kpis_alertas_pasta` agrega alertas por pasta para BI.',
              style: TextStyle(fontSize: 12, height: 1.35, color: Colors.grey.shade600),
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
  });

  final PastaAssessoramentoKpi kpi;
  final LiminaresRepository repo;
  final List<LiminarSetor> setores;
  final void Function(String liminarId) onAbrirLiminar;

  @override
  Widget build(BuildContext context) {
    final p = kpi.pasta;
    final theme = Theme.of(context);
    final lims = repo.all
        .where((l) => pastasAssessoramentoParaLiminar(l).contains(p))
        .take(4)
        .toList();

    return Material(
      elevation: 1,
      borderRadius: BorderRadius.circular(14),
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: SisLiminarTheme.primaryBlue.withValues(alpha: 0.12),
                  child: Text(
                    '${p.numero}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: SisLiminarTheme.primaryBlue,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p.tituloAmigavel,
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      Text(
                        'Ref.: ${p.setorEncaminhamentoResolvido(setores)}',
                        style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
                      ),
                    ],
                  ),
                ),
                if (kpi.alertasNaoLidosDestaPasta > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${kpi.alertasNaoLidosDestaPasta} alerta(s)',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Colors.red.shade800,
                      ),
                    ),
                  ),
              ],
            ),
            const Divider(height: 20),
            _miniKpi('Liminares (esta pasta)', '${kpi.liminaresDistintas}', theme),
            _miniKpi('Em aberto', '${kpi.emAberto}', theme),
            _miniKpi('Novas (30 dias)', '${kpi.novasUltimos30Dias}', theme),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _chipStatus('A cumprir', kpi.aCumprir, Colors.blue.shade700),
                _chipStatus('Em cumprimento', kpi.emCumprimento, Colors.orange.shade800),
                _chipStatus('Cumpridas', kpi.cumpridas, Colors.green.shade800),
                _chipStatus('Atrasadas', kpi.atrasadas, Colors.red.shade800),
                _chipStatus('Aguard. manifest.', kpi.aguardandoManifestacao, Colors.purple.shade800),
              ],
            ),
            if (lims.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text('Exemplos recentes', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
              const SizedBox(height: 4),
              ...lims.map(
                (l) => ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    l.processoSigadoc,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    l.nomePaciente,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
                  ),
                  trailing: const Icon(Icons.chevron_right, size: 20),
                  onTap: () => onAbrirLiminar(l.id),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _miniKpi(String label, String value, ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Expanded(child: Text(label, style: TextStyle(fontSize: 12, color: Colors.grey.shade800))),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
        ],
      ),
    );
  }

  Widget _chipStatus(String label, int n, Color color) {
    if (n <= 0) return const SizedBox.shrink();
    return Chip(
      label: Text('$label: $n', style: TextStyle(fontSize: 11, color: color)),
      backgroundColor: color.withValues(alpha: 0.08),
      padding: EdgeInsets.zero,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      visualDensity: VisualDensity.compact,
    );
  }
}

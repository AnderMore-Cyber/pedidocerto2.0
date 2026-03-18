import 'package:flutter/material.dart';

import '../theme/pedido_certo_theme.dart';

/// Cards de KPI para a tela inicial (estilo dashboard).
/// Se [onKpiTap] for informado, os cards ficam clicáveis e navegam ao rota correspondente.
class DashboardKpis extends StatelessWidget {
  const DashboardKpis({
    super.key,
    required this.totalUnidades,
    required this.totalUsuarios,
    this.onlineCount,
    this.ultimosAcessos,
    this.loading = false,
    this.totalDfd = 0,
    this.totalAtas = 0,
    this.totalFornecedores = 0,
    this.totalEquipamentos = 0,
    this.totalMedicamentos = 0,
    this.totalProcedimentos = 0,
    this.onKpiTap,
  });

  final int totalUnidades;
  final int totalUsuarios;
  final int? onlineCount;
  final List<String>? ultimosAcessos;
  final bool loading;
  final int totalDfd;
  final int totalAtas;
  final int totalFornecedores;
  final int totalEquipamentos;
  final int totalMedicamentos;
  final int totalProcedimentos;
  /// Chamado ao tocar em um card; recebe o id da rota (ex: 'unidades', 'dfd') ou null se o card não navega.
  final void Function(String? routeId)? onKpiTap;

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Padding(
        padding: EdgeInsets.all(32),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    const spacing = 12.0;
    const horizontalPadding = 20.0;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: horizontalPadding, vertical: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Visão geral',
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF111827),
                ),
          ),
          const SizedBox(height: 4),
          Text(
            'Resumo do sistema Pedido Certo',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: PedidoCertoTheme.labelGray,
                ),
          ),
          const SizedBox(height: 20),
          LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              final crossAxisCount = width > 1200
                  ? 5
                  : width > 960
                      ? 4
                      : width > 640
                          ? 3
                          : width > 400
                              ? 2
                              : 1;
              // Em telas estreitas (celular) células mais altas para evitar overflow
              final aspectRatio = width < 400
                  ? 1.15
                  : width < 640
                      ? 1.35
                      : 1.65;
              return GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: crossAxisCount,
                mainAxisSpacing: spacing,
                crossAxisSpacing: spacing,
                childAspectRatio: aspectRatio,
                children: [
                  _KpiCard(
                    title: 'Unidades hospitalares',
                    value: '$totalUnidades',
                    subtitle: 'cadastradas',
                    icon: Icons.business,
                    color: PedidoCertoTheme.primaryBlue,
                    onTap: onKpiTap != null ? () => onKpiTap!('unidades') : null,
                  ),
                  _KpiCard(
                    title: 'Usuários do sistema',
                    value: '$totalUsuarios',
                    subtitle: 'total',
                    icon: Icons.people,
                    color: PedidoCertoTheme.tealAccent,
                    onTap: onKpiTap != null ? () => onKpiTap!('usuarios') : null,
                  ),
                  _KpiCard(
                    title: 'Online agora',
                    value: onlineCount != null ? '$onlineCount' : '—',
                    subtitle: onlineCount != null ? 'usuários' : 'em breve',
                    icon: Icons.wifi,
                    color: PedidoCertoTheme.successGreen,
                    isPlaceholder: onlineCount == null,
                    onTap: onKpiTap != null ? () => onKpiTap!('usuarios') : null,
                  ),
                  _KpiCard(
                    title: 'Últimos acessos',
                    value: ultimosAcessos != null
                        ? '${ultimosAcessos!.length > 10 ? 10 : ultimosAcessos!.length}'
                        : '—',
                    subtitle: ultimosAcessos != null ? 'últimos 10' : 'em breve',
                    icon: Icons.history,
                    color: PedidoCertoTheme.warningOrange,
                    isPlaceholder: ultimosAcessos == null,
                    onTap: onKpiTap != null ? () => onKpiTap!('usuarios') : null,
                  ),
                  _KpiCard(
                    title: 'DFD',
                    value: '$totalDfd',
                    subtitle: 'registrados',
                    icon: Icons.assignment_outlined,
                    color: const Color(0xFF5C6BC0),
                    onTap: onKpiTap != null ? () => onKpiTap!('dfd') : null,
                  ),
                  _KpiCard(
                    title: 'Atas',
                    value: '$totalAtas',
                    subtitle: 'cadastradas',
                    icon: Icons.gavel,
                    color: const Color(0xFF7E57C2),
                    onTap: onKpiTap != null ? () => onKpiTap!('atas') : null,
                  ),
                  _KpiCard(
                    title: 'Fornecedores',
                    value: '$totalFornecedores',
                    subtitle: 'cadastrados',
                    icon: Icons.store,
                    color: const Color(0xFF546E7A),
                    onTap: onKpiTap != null ? () => onKpiTap!('fornecedores') : null,
                  ),
                  _KpiCard(
                    title: 'Equipamentos (RENEM)',
                    value: '$totalEquipamentos',
                    subtitle: 'registrados',
                    icon: Icons.precision_manufacturing,
                    color: const Color(0xFF00838F),
                    onTap: onKpiTap != null ? () => onKpiTap!('renem') : null,
                  ),
                  _KpiCard(
                    title: 'Medicamentos (CATMED)',
                    value: '$totalMedicamentos',
                    subtitle: 'registrados',
                    icon: Icons.medication,
                    color: const Color(0xFF00695C),
                    onTap: onKpiTap != null ? () => onKpiTap!('catmed') : null,
                  ),
                  _KpiCard(
                    title: 'Procedimentos (SIGTAP)',
                    value: '$totalProcedimentos',
                    subtitle: 'registrados',
                    icon: Icons.medical_services_outlined,
                    color: const Color(0xFF2E7D32),
                    onTap: onKpiTap != null ? () => onKpiTap!('sigtap') : null,
                  ),
                ],
              );
            },
          ),
          if (ultimosAcessos != null && ultimosAcessos!.isNotEmpty) ...[
            const SizedBox(height: 24),
            Text(
              'Últimos usuários que acessaram',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF111827),
                  ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Builder(
                builder: (context) {
                  final lista10 = ultimosAcessos!.take(10).toList();
                  return ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: lista10.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, i) {
                      final nome = lista10[i];
                      return ListTile(
                        leading: CircleAvatar(
                          backgroundColor: PedidoCertoTheme.primaryBlue.withValues(alpha: 0.12),
                          child: Text(
                            nome.isNotEmpty ? nome[0].toUpperCase() : '?',
                            style: const TextStyle(
                              color: PedidoCertoTheme.primaryBlue,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        title: Text(nome),
                      );
                    },
                  );
                },
              ),
            ),
          ] else ...[
            const SizedBox(height: 24),
            Text(
              'Últimos usuários que acessaram',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF111827),
                  ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Center(
                  child: Text(
                    'Indicador em breve',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: PedidoCertoTheme.labelGray,
                        ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _KpiCard extends StatefulWidget {
  const _KpiCard({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.color,
    this.isPlaceholder = false,
    this.onTap,
  });

  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color color;
  final bool isPlaceholder;
  final VoidCallback? onTap;

  @override
  State<_KpiCard> createState() => _KpiCardState();
}

class _KpiCardState extends State<_KpiCard> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    final canHover = widget.onTap != null;
    final isHover = canHover && _hovering;

    final card = Card(
      elevation: isHover ? 6 : 0,
      shadowColor: isHover ? widget.color.withValues(alpha: 0.25) : null,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(PedidoCertoTheme.radiusCard),
        side: BorderSide(
          color: isHover
              ? widget.color.withValues(alpha: 0.5)
              : PedidoCertoTheme.borderGray,
          width: isHover ? 1.5 : 1,
        ),
      ),
      color: isHover ? widget.color.withValues(alpha: 0.04) : null,
      child: LayoutBuilder(
        builder: (context, cardConstraints) {
          final isNarrow = cardConstraints.maxWidth < 160 ||
              cardConstraints.maxHeight < 100;
          final padding = isNarrow ? 10.0 : 16.0;
          final iconSize = isNarrow ? 20.0 : 24.0;
          final valueFontSize = isNarrow ? 20.0 : null;
          return Padding(
            padding: EdgeInsets.all(padding),
            child: Column(
              mainAxisSize: MainAxisSize.max,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: EdgeInsets.all(isNarrow ? 6 : 8),
                      decoration: BoxDecoration(
                        color: widget.color.withValues(
                            alpha: isHover ? 0.2 : 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        widget.icon,
                        size: iconSize,
                        color: widget.color,
                      ),
                    ),
                    const Spacer(),
                    if (widget.isPlaceholder)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: PedidoCertoTheme.labelGray
                              .withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'Em breve',
                          style: Theme.of(context)
                              .textTheme
                              .labelSmall
                              ?.copyWith(
                                color: PedidoCertoTheme.labelGray,
                                fontWeight: FontWeight.w500,
                              ),
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                        ),
                      )
                    else
                      Flexible(
                        child: Text(
                          widget.subtitle,
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(
                                  color: PedidoCertoTheme.labelGray),
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      widget.value,
                      style: Theme.of(context)
                          .textTheme
                          .headlineMedium
                          ?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: widget.isPlaceholder
                                ? PedidoCertoTheme.labelGray
                                    .withValues(alpha: 0.8)
                                : const Color(0xFF111827),
                            fontSize: valueFontSize,
                          ),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  widget.title,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: const Color(0xFF374151),
                        fontSize: isNarrow ? 12 : null,
                      ),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 2,
                ),
              ],
            ),
          );
        },
      ),
    );

    if (widget.onTap != null) {
      return MouseRegion(
        onEnter: (_) => setState(() => _hovering = true),
        onExit: (_) => setState(() => _hovering = false),
        cursor: SystemMouseCursors.click,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: widget.onTap,
            borderRadius: BorderRadius.circular(PedidoCertoTheme.radiusCard),
            child: card,
          ),
        ),
      );
    }
    return card;
  }
}

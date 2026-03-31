import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../theme/pedido_certo_theme.dart';

/// Cards de KPI para a tela inicial (estilo dashboard).
/// Se [onKpiTap] for informado, os cards ficam clicáveis e navegam ao rota correspondente.
class DashboardKpis extends StatelessWidget {
  const DashboardKpis({
    super.key,
    required this.totalUnidades,
    required this.totalUsuarios,
    this.onlineCount,
    this.onlineTopNomes,
    this.totalPatrimonio = 0,
    this.totalPatrimonioEmGalpoes = 0,
    this.totalPatrimonioTransferencia = 0,
    this.loading = false,
    this.totalDfd = 0,
    this.totalAtas = 0,
    this.totalOrdensFornecimento = 0,
    this.totalFornecedores = 0,
    this.totalEquipamentos = 0,
    this.totalMedicamentos = 0,
    this.totalProcedimentos = 0,
    this.onKpiTap,
  });

  final int totalUnidades;
  final int totalUsuarios;
  final int? onlineCount;
  final List<String>? onlineTopNomes;
  /// Itens em patrimônio (importação consolidada + manuais por unidade).
  final int totalPatrimonio;
  /// Subconjunto em galpão CELAD (`galpao_id` preenchido).
  final int totalPatrimonioEmGalpoes;
  /// Itens com destino CNES diferente da unidade da localização (SIGLA).
  final int totalPatrimonioTransferencia;
  final bool loading;
  final int totalDfd;
  final int totalAtas;
  /// OF cadastradas no sistema (tabela ordens_fornecimento).
  final int totalOrdensFornecimento;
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
    final totalCatalogo =
        totalEquipamentos + totalMedicamentos + totalProcedimentos;
    final formatador = NumberFormat.decimalPattern('pt_BR');
    String n(int valor) => formatador.format(valor);
    String p(int parte, int total) {
      if (total <= 0) return '0%';
      final perc = (parte / total) * 100;
      return '${perc.toStringAsFixed(1).replaceAll('.', ',')}%';
    }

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
            'Resumo do sistema Macro Sigma-H',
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
                    value: n(totalUnidades),
                    subtitle: 'base assistencial',
                    detail: 'total cadastrado',
                    icon: Icons.business,
                    color: PedidoCertoTheme.primaryBlue,
                    onTap: onKpiTap != null ? () => onKpiTap!('unidades') : null,
                  ),
                  _KpiCard(
                    title: 'Usuários do sistema',
                    value: n(totalUsuarios),
                    subtitle: 'base de acesso',
                    detail: 'usuários cadastrados',
                    icon: Icons.people,
                    color: PedidoCertoTheme.tealAccent,
                    onTap: onKpiTap != null ? () => onKpiTap!('usuarios') : null,
                  ),
                  _KpiCard(
                    title: 'Online agora',
                    value: onlineCount != null ? n(onlineCount!) : '—',
                    subtitle: onlineCount != null
                        ? '${p(onlineCount!, totalUsuarios)} da base'
                        : 'sincronizando',
                    detail: onlineCount != null ? 'atualização contínua' : null,
                    icon: Icons.wifi,
                    color: PedidoCertoTheme.successGreen,
                    isPlaceholder: onlineCount == null,
                    hoverMessage: (onlineTopNomes != null && onlineTopNomes!.isNotEmpty)
                        ? 'Online (top 10):\n${onlineTopNomes!.take(10).map((n) => '• $n').join('\n')}'
                        : null,
                    onTap: onKpiTap != null ? () => onKpiTap!('usuarios-online') : null,
                  ),
                  _KpiCard(
                    title: 'Patrimônio',
                    value: n(totalPatrimonio),
                    subtitle: 'planilha consolidada',
                    detail: totalPatrimonioEmGalpoes > 0
                        ? '${n(totalPatrimonioEmGalpoes)} em CELAD / galpões · toque para CSV/XLSX'
                        : 'toque para subir CSV/XLSX',
                    icon: Icons.inventory_2_outlined,
                    color: PedidoCertoTheme.warningOrange,
                    onTap: onKpiTap != null ? () => onKpiTap!('patrimonio-consolidado') : null,
                  ),
                  _KpiCard(
                    title: 'Em transferência entre unidades',
                    value: n(totalPatrimonioTransferencia),
                    subtitle: 'planilha consolidada',
                    detail: totalPatrimonio > 0
                        ? '${p(totalPatrimonioTransferencia, totalPatrimonio)} do patrimônio · toque para filtrar'
                        : 'destino CNES ≠ unidade da localização',
                    icon: Icons.swap_horiz,
                    color: const Color(0xFF1565C0),
                    onTap: onKpiTap != null
                        ? () => onKpiTap!('patrimonio-transferencias')
                        : null,
                  ),
                  _KpiCard(
                    title: 'DFD',
                    value: n(totalDfd),
                    subtitle: 'demandas formais',
                    detail: 'documentos cadastrados',
                    icon: Icons.assignment_outlined,
                    color: const Color(0xFF5C6BC0),
                    onTap: onKpiTap != null ? () => onKpiTap!('dfd') : null,
                  ),
                  _KpiCard(
                    title: 'Atas',
                    value: n(totalAtas),
                    subtitle: 'registro de preços',
                    detail: 'atas vigentes/cadastradas',
                    icon: Icons.gavel,
                    color: const Color(0xFF7E57C2),
                    onTap: onKpiTap != null ? () => onKpiTap!('atas') : null,
                  ),
                  _KpiCard(
                    title: 'OF e estoque',
                    value: n(totalOrdensFornecimento),
                    subtitle: 'execução da ata',
                    detail: 'emissão, recebimento e quarentena',
                    icon: Icons.local_shipping_outlined,
                    color: const Color(0xFF5E35B1),
                    onTap: onKpiTap != null
                        ? () => onKpiTap!('logistica-of-estoque')
                        : null,
                  ),
                  _KpiCard(
                    title: 'Fornecedores',
                    value: n(totalFornecedores),
                    subtitle: 'base de compras',
                    detail: 'fornecedores ativos no banco',
                    icon: Icons.store,
                    color: const Color(0xFF546E7A),
                    onTap: onKpiTap != null ? () => onKpiTap!('fornecedores') : null,
                  ),
                  _KpiCard(
                    title: 'Equipamentos (RENEM)',
                    value: n(totalEquipamentos),
                    subtitle: 'catálogo técnico',
                    detail: '${p(totalEquipamentos, totalCatalogo)} do catálogo',
                    icon: Icons.precision_manufacturing,
                    color: const Color(0xFF00838F),
                    onTap: onKpiTap != null ? () => onKpiTap!('renem') : null,
                  ),
                  _KpiCard(
                    title: 'Medicamentos (CATMED)',
                    value: n(totalMedicamentos),
                    subtitle: 'catálogo técnico',
                    detail: '${p(totalMedicamentos, totalCatalogo)} do catálogo',
                    icon: Icons.medication,
                    color: const Color(0xFF00695C),
                    onTap: onKpiTap != null ? () => onKpiTap!('catmed') : null,
                  ),
                  _KpiCard(
                    title: 'Procedimentos (SIGTAP)',
                    value: n(totalProcedimentos),
                    subtitle: 'catálogo técnico',
                    detail: '${p(totalProcedimentos, totalCatalogo)} do catálogo',
                    icon: Icons.medical_services_outlined,
                    color: const Color(0xFF2E7D32),
                    onTap: onKpiTap != null ? () => onKpiTap!('sigtap') : null,
                  ),
                ],
              );
            },
          ),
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
    this.detail,
    this.hoverMessage,
    this.isPlaceholder = false,
    this.onTap,
  });

  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color color;
  final String? detail;
  final String? hoverMessage;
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
          final valueFontSize = isNarrow ? 20.0 : null;
          return Padding(
            padding: EdgeInsets.all(padding),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Positioned(
                  right: -8,
                  bottom: -12,
                  child: Icon(
                    widget.icon,
                    size: isNarrow ? 70 : 92,
                    color: widget.color.withValues(alpha: isHover ? 0.14 : 0.10),
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.max,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (widget.isPlaceholder)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: PedidoCertoTheme.labelGray.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'Em breve',
                              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: PedidoCertoTheme.labelGray,
                                    fontWeight: FontWeight.w500,
                                  ),
                            ),
                          )
                        else
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: widget.color.withValues(alpha: 0.10),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              widget.subtitle,
                              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: widget.color.withValues(alpha: 0.95),
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          widget.value,
                          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: widget.isPlaceholder
                                    ? PedidoCertoTheme.labelGray.withValues(alpha: 0.8)
                                    : const Color(0xFF111827),
                                fontSize: valueFontSize,
                              ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.title,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: const Color(0xFF374151),
                            fontWeight: FontWeight.w600,
                            fontSize: isNarrow ? 12 : null,
                          ),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 2,
                    ),
                    if (widget.detail != null && widget.detail!.trim().isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        widget.detail!,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: PedidoCertoTheme.labelGray,
                            ),
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                      ),
                    ],
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );

    if (widget.onTap != null) {
      final clickableCard = MouseRegion(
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
      if (widget.hoverMessage != null && widget.hoverMessage!.trim().isNotEmpty) {
        return Tooltip(
          message: widget.hoverMessage!,
          waitDuration: const Duration(milliseconds: 300),
          showDuration: const Duration(seconds: 6),
          child: clickableCard,
        );
      }
      return clickableCard;
    }
    return card;
  }
}

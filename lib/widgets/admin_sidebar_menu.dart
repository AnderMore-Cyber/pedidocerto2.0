import 'package:flutter/material.dart';

import '../theme/pedido_certo_theme.dart';

/// Item do menu lateral: folha ([onTap]) ou pai com [subItems] (submenu expansível).
class SidebarMenuItem {
  const SidebarMenuItem({
    required this.id,
    required this.label,
    required this.icon,
    this.onTap,
    this.subItems,
    this.visible = true,
  });

  final String id;
  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final List<SidebarMenuItem>? subItems;
  final bool visible;

  bool get isSubmenuParent => subItems != null && subItems!.isNotEmpty;
}

/// Bloco de menu com título e itens (podendo ser expansível).
class SidebarMenuBlock {
  const SidebarMenuBlock({
    required this.title,
    required this.items,
    this.icon,
  });

  final String title;
  final List<SidebarMenuItem> items;
  final IconData? icon;
}

/// Menu lateral do administrador com blocos e submenus (ex.: APIs).
/// Suporta modo expandido (com labels) e recolhido (só ícones) para responsividade.
class AdminSidebarMenu extends StatefulWidget {
  const AdminSidebarMenu({
    super.key,
    required this.selectedId,
    required this.menuBlocks,
    required this.userName,
    required this.userEmail,
    required this.onConfiguracoesUsuario,
    required this.onSair,
    this.appTitle = 'Macro Sigma-H',
    this.expanded = true,
    this.onToggleExpand,
    this.onVoltarAoPortal,
  });

  /// Quando o painel Sigma-H foi aberto a partir do portal de módulos.
  final VoidCallback? onVoltarAoPortal;

  final String? selectedId;
  final List<SidebarMenuBlock> menuBlocks;
  final String userName;
  final String userEmail;
  final VoidCallback onConfiguracoesUsuario;
  final VoidCallback onSair;
  final String appTitle;
  final bool expanded;
  final VoidCallback? onToggleExpand;

  static const double sidebarWidth = 280;
  static const double sidebarWidthCollapsed = 56;

  @override
  State<AdminSidebarMenu> createState() => _AdminSidebarMenuState();
}

class _AdminSidebarMenuState extends State<AdminSidebarMenu> {
  /// IDs de seções com submenu abertas (ex.: 'admin-apis').
  final Set<String> _expandedSubmenus = {};

  @override
  void didUpdateWidget(AdminSidebarMenu oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedId != widget.selectedId && widget.selectedId != null) {
      _ensureParentExpandedForSelection(widget.selectedId!);
    }
  }

  @override
  void initState() {
    super.initState();
    if (widget.selectedId != null) {
      _ensureParentExpandedForSelection(widget.selectedId!);
    }
  }

  void _ensureParentExpandedForSelection(String id) {
    for (final block in widget.menuBlocks) {
      for (final item in block.items) {
        if (item.isSubmenuParent) {
          for (final sub in item.subItems!) {
            if (sub.id == id) {
              _expandedSubmenus.add(item.id);
            }
          }
        }
      }
    }
  }

  void _showApisPopup(BuildContext context, SidebarMenuItem parent) {
    final subs = parent.subItems!.where((e) => e.visible).toList();
    final box = context.findRenderObject() as RenderBox?;
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
    final pos = RelativeRect.fromRect(
      Rect.fromPoints(
        box!.localToGlobal(Offset.zero, ancestor: overlay),
        box.localToGlobal(box.size.bottomRight(Offset.zero), ancestor: overlay),
      ),
      Offset.zero & overlay.size,
    );
    showMenu<String>(
      context: context,
      position: pos,
      color: PedidoCertoTheme.brandNavy,
      items: [
        for (final sub in subs)
          PopupMenuItem<String>(
            value: sub.id,
            child: Row(
              children: [
                Icon(sub.icon, size: 20, color: Colors.white70),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(sub.label, style: const TextStyle(color: Colors.white)),
                ),
              ],
            ),
          ),
      ],
    ).then((id) {
      if (id == null) return;
      for (final sub in subs) {
        if (sub.id == id) {
          sub.onTap?.call();
          break;
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final expanded = widget.expanded;
    final width = expanded ? AdminSidebarMenu.sidebarWidth : AdminSidebarMenu.sidebarWidthCollapsed;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeInOut,
      width: width,
      decoration: BoxDecoration(
        color: PedidoCertoTheme.brandNavy,
        border: Border(
          right: BorderSide(color: PedidoCertoTheme.brandGreen.withValues(alpha: 0.25)),
        ),
      ),
      clipBehavior: Clip.hardEdge,
      child: Column(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(expanded ? 20 : 5, 24, expanded ? 12 : 5, 20),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: Image.asset(
                    PedidoCertoTheme.logoAsset,
                    width: expanded ? 40 : 28,
                    height: expanded ? 40 : 28,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => Container(
                      width: expanded ? 40 : 28,
                      height: expanded ? 40 : 28,
                      alignment: Alignment.center,
                      color: PedidoCertoTheme.brandGreen.withValues(alpha: 0.35),
                      child: Text(
                        'Σ',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: expanded ? 16 : 12,
                        ),
                      ),
                    ),
                  ),
                ),
                if (expanded) ...[
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      widget.appTitle,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (widget.onToggleExpand != null)
                    IconButton(
                      icon: const Icon(Icons.chevron_left, color: Colors.white70),
                      onPressed: widget.onToggleExpand,
                      tooltip: 'Recolher menu',
                    ),
                ] else ...[
                  const SizedBox(width: 4),
                  if (widget.onToggleExpand != null)
                    IconButton(
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
                      icon: const Icon(Icons.menu, color: Colors.white70, size: 18),
                      onPressed: widget.onToggleExpand,
                      tooltip: 'Expandir menu',
                    ),
                ],
              ],
            ),
          ),
          const Divider(height: 1, color: Colors.white24),
          if (widget.onVoltarAoPortal != null)
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: widget.onVoltarAoPortal,
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: expanded ? 12 : 5,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.apps_outlined,
                        color: Colors.white.withValues(alpha: 0.95),
                        size: expanded ? 22 : 20,
                      ),
                      if (expanded) ...[
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Portal de módulos',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.95),
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          Expanded(
            child: ListView(
              padding: EdgeInsets.symmetric(vertical: 12, horizontal: expanded ? 0 : 5),
              children: [
                for (final block in widget.menuBlocks) ...[
                  if (expanded && block.title.trim().isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                      child: Text(
                        block.title.toUpperCase(),
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.6),
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                  ...block.items.where((e) => e.visible).map((item) {
                    if (item.isSubmenuParent) {
                      return _buildSubmenuParent(context, item, expanded);
                    }
                    return _buildLeafItem(item, expanded);
                  }),
                ],
              ],
            ),
          ),
          const Divider(height: 1, color: Colors.white24),
          Padding(
            padding: EdgeInsets.all(expanded ? 16 : 5),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Builder(
                  builder: (context) {
                    final configRow = Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: widget.onConfiguracoesUsuario,
                        borderRadius: BorderRadius.circular(8),
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            vertical: 10,
                            horizontal: expanded ? 12 : 5,
                          ),
                          child: Row(
                            mainAxisAlignment: expanded ? MainAxisAlignment.start : MainAxisAlignment.center,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              CircleAvatar(
                                radius: expanded ? 18 : 14,
                                backgroundColor: PedidoCertoTheme.brandGreen.withValues(alpha: 0.35),
                                child: Text(
                                  widget.userName.isNotEmpty ? widget.userName[0].toUpperCase() : '?',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                    fontSize: expanded ? 16 : 12,
                                  ),
                                ),
                              ),
                              if (expanded) ...[
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        widget.userName,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w500,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      Text(
                                        'Configuração do usuário',
                                        style: TextStyle(
                                          color: Colors.white.withValues(alpha: 0.7),
                                          fontSize: 12,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                                const Icon(
                                  Icons.settings_outlined,
                                  size: 20,
                                  color: Colors.white70,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    );
                    return expanded
                        ? configRow
                        : Tooltip(message: 'Configuração do usuário', child: configRow);
                  },
                ),
                const SizedBox(height: 8),
                if (expanded)
                  OutlinedButton.icon(
                    onPressed: widget.onSair,
                    icon: const Icon(Icons.logout, size: 18),
                    label: const Text('Sair'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white70,
                      side: const BorderSide(color: Colors.white24),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                  )
                else
                  Tooltip(
                    message: 'Sair',
                    child: IconButton(
                      onPressed: widget.onSair,
                      icon: const Icon(Icons.logout, color: Colors.white70, size: 22),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLeafItem(SidebarMenuItem item, bool expanded) {
    final isSelected = widget.selectedId == item.id;
    final row = Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: item.onTap,
        child: Container(
          color: isSelected ? PedidoCertoTheme.brandGreen.withValues(alpha: 0.22) : null,
          padding: EdgeInsets.symmetric(horizontal: expanded ? 16 : 6, vertical: 10),
          child: Row(
            mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: expanded ? MainAxisAlignment.start : MainAxisAlignment.center,
            children: [
              Icon(
                item.icon,
                size: 20,
                color: isSelected ? PedidoCertoTheme.brandGreen : Colors.white70,
              ),
              if (expanded) ...[
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    item.label,
                    style: TextStyle(
                      color: isSelected ? Colors.white : Colors.white70,
                      fontSize: 14,
                      fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
    return expanded ? row : Tooltip(message: item.label, child: row);
  }

  Widget _buildSubmenuParent(BuildContext context, SidebarMenuItem item, bool expanded) {
    final subs = item.subItems!.where((e) => e.visible).toList();
    if (subs.isEmpty) return const SizedBox.shrink();
    final childSelected = subs.any((s) => s.id == widget.selectedId);
    final isOpen = _expandedSubmenus.contains(item.id);

    if (!expanded) {
      final row = Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _showApisPopup(context, item),
          child: Container(
            color: childSelected ? PedidoCertoTheme.brandGreen.withValues(alpha: 0.18) : null,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
            child: Icon(
              item.icon,
              size: 20,
              color: childSelected ? PedidoCertoTheme.brandGreen : Colors.white70,
            ),
          ),
        ),
      );
      return Tooltip(message: item.label, child: row);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () {
              setState(() {
                if (_expandedSubmenus.contains(item.id)) {
                  _expandedSubmenus.remove(item.id);
                } else {
                  _expandedSubmenus.add(item.id);
                }
              });
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              child: Row(
                children: [
                  Icon(
                    item.icon,
                    size: 20,
                    color: childSelected ? PedidoCertoTheme.brandGreen : Colors.white70,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      item.label,
                      style: TextStyle(
                        color: childSelected ? Colors.white : Colors.white70,
                        fontSize: 14,
                        fontWeight: childSelected ? FontWeight.w600 : FontWeight.w500,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Icon(
                    isOpen ? Icons.expand_less : Icons.expand_more,
                    color: Colors.white54,
                    size: 22,
                  ),
                ],
              ),
            ),
          ),
        ),
        if (isOpen)
          ...subs.map((sub) {
            final sel = widget.selectedId == sub.id;
            return Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: sub.onTap,
                child: Container(
                  color: sel ? PedidoCertoTheme.brandGreen.withValues(alpha: 0.28) : null,
                  padding: const EdgeInsets.fromLTRB(44, 8, 16, 8),
                  child: Row(
                    children: [
                      Icon(sub.icon, size: 18, color: sel ? PedidoCertoTheme.brandGreen : Colors.white60),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          sub.label,
                          style: TextStyle(
                            color: sel ? Colors.white : Colors.white60,
                            fontSize: 13,
                            fontWeight: sel ? FontWeight.w600 : FontWeight.normal,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
      ],
    );
  }
}

import 'package:flutter/material.dart';

import '../../modules/sistema/modulo_sistema.dart';
import '../../widgets/usuario_perfil_avatar.dart';

/// Fundo e marca alinhados ao mock «Portal Institucional SES-MT».
class PortalInstitucionalTheme {
  PortalInstitucionalTheme._();

  static const Color sidebarBg = Color(0xFF0B1120);
  static const Color sidebarMuted = Color(0xFF94A3B8);
  static const Color sidebarActiveBg = Color(0xFF1D4ED8);
  static const Color pageBg = Color(0xFFF8FAFC);
  static const Color textPrimary = Color(0xFF1E293B);
  static const Color accentBlue = Color(0xFF2563EB);
  static const double sidebarWidth = 268;
}

/// Layout principal: sidebar + área útil (responsive + drawer mobile).
class PortalInstitucionalShell extends StatelessWidget {
  const PortalInstitucionalShell({
    super.key,
    required this.narrow,
    required this.sidebar,
    required this.child,
    this.scaffoldKey,
  });

  final bool narrow;
  final Widget sidebar;
  final Widget child;
  final GlobalKey<ScaffoldState>? scaffoldKey;

  @override
  Widget build(BuildContext context) {
    if (narrow) {
      return Scaffold(
        key: scaffoldKey,
        drawer: Drawer(
          width: PortalInstitucionalTheme.sidebarWidth,
          shape: const RoundedRectangleBorder(),
          backgroundColor: PortalInstitucionalTheme.sidebarBg,
          child: sidebar,
        ),
        body: Material(
          color: PortalInstitucionalTheme.pageBg,
          child: child,
        ),
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: PortalInstitucionalTheme.sidebarWidth,
          child: Material(
            color: PortalInstitucionalTheme.sidebarBg,
            child: sidebar,
          ),
        ),
        Expanded(
          child: Material(
            color: PortalInstitucionalTheme.pageBg,
            child: child,
          ),
        ),
      ],
    );
  }
}

class PortalSidebarContent extends StatelessWidget {
  const PortalSidebarContent({
    super.key,
    required this.nome,
    required this.subtituloPerfil,
    required this.onInicio,
    required this.onMeusAcessos,
    required this.fotoPublicUrl,
    required this.onSair,
    this.dense = false,
  });

  final String nome;
  final String subtituloPerfil;
  final VoidCallback onInicio;
  final VoidCallback onMeusAcessos;
  final String? fotoPublicUrl;
  final VoidCallback onSair;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding:
                EdgeInsets.fromLTRB(dense ? 16 : 20, dense ? 12 : 20, 16, 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.grid_view_rounded,
                      color: Colors.white, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Portal Institucional',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: dense ? 15 : 16,
                          color: Colors.white,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'SES - MATO GROSSO',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.6,
                          color: PortalInstitucionalTheme.sidebarMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Text(
              'MENU PRINCIPAL',
              style: TextStyle(
                fontSize: 10,
                letterSpacing: 1.35,
                fontWeight: FontWeight.w700,
                color: PortalInstitucionalTheme.sidebarMuted
                    .withValues(alpha: 0.85),
              ),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                _SidebarNavPill(
                  icon: Icons.grid_view_rounded,
                  label: 'Início',
                  selected: true,
                  onTap: onInicio,
                ),
                const SizedBox(height: 6),
                _SidebarNavPill(
                  icon: Icons.key_outlined,
                  label: 'Meus Acessos',
                  selected: false,
                  onTap: onMeusAcessos,
                ),
              ],
            ),
          ),
          const Divider(height: 1, thickness: 0.5, color: Color(0xFF1E293B)),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                UsuarioPerfilAvatar(
                  nome: nome,
                  fotoPublicUrl: fotoPublicUrl,
                  radius: 22,
                  backgroundColor: PortalInstitucionalTheme.sidebarActiveBg
                      .withValues(alpha: 0.55),
                  initialsColor: Colors.white,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        nome,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtituloPerfil,
                        style: TextStyle(
                          fontSize: 11,
                          color: PortalInstitucionalTheme.sidebarMuted
                              .withValues(alpha: 0.95),
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Sair',
                  onPressed: onSair,
                  icon: Icon(Icons.logout_rounded,
                      color: Colors.white.withValues(alpha: 0.75)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SidebarNavPill extends StatelessWidget {
  const _SidebarNavPill({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bg = selected
        ? PortalInstitucionalTheme.sidebarActiveBg
        : Colors.transparent;
    final fg = selected ? Colors.white : PortalInstitucionalTheme.sidebarMuted;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        hoverColor: Colors.white.withValues(alpha: 0.06),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Icon(icon, size: 20, color: fg),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: fg,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Barra superior institucional: menu (mobile) + data + QR (desktop).
class PortalInstitucionalTopBar extends StatelessWidget {
  const PortalInstitucionalTopBar({
    super.key,
    required this.dataTitulo,
    required this.layoutEstreito,
    this.onQr,
    this.onAbrirMenu,
  });

  final String dataTitulo;

  /// True em viewport mobile / sem sidebar fixa — exibe hamburger.
  final bool layoutEstreito;
  final VoidCallback? onQr;
  final VoidCallback? onAbrirMenu;

  @override
  Widget build(BuildContext context) {
    final qrBtn = onQr != null
        ? IconButton(
            tooltip: 'QR Code',
            onPressed: onQr,
            icon: Icon(Icons.qr_code_2_rounded, color: Colors.grey.shade800),
          )
        : null;

    final padding = EdgeInsets.fromLTRB(
      layoutEstreito ? 12 : 24,
      layoutEstreito ? 10 : 20,
      layoutEstreito ? 12 : 24,
      layoutEstreito ? 8 : 12,
    );

    if (layoutEstreito) {
      return Container(
        color: PortalInstitucionalTheme.pageBg,
        padding: padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                if (onAbrirMenu != null)
                  Material(
                    color: const Color(0xFFEEF2F7),
                    borderRadius: BorderRadius.circular(12),
                    child: IconButton(
                      tooltip: 'Abrir menu',
                      onPressed: onAbrirMenu,
                      icon: Icon(Icons.menu_rounded,
                          color: Colors.grey.shade900, size: 22),
                    ),
                  ),
                if (onAbrirMenu != null && qrBtn != null) ...[
                  const SizedBox(width: 12),
                  qrBtn,
                ],
                if (onAbrirMenu == null && qrBtn != null) qrBtn,
              ],
            ),
            const SizedBox(height: 8),
            Text(
              dataTitulo,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade700,
                height: 1.35,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      color: PortalInstitucionalTheme.pageBg,
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Text(
              dataTitulo,
              textAlign: TextAlign.start,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade700,
                height: 1.35,
              ),
            ),
          ),
          if (qrBtn != null) qrBtn,
        ],
      ),
    );
  }
}

class PortalHeroBanner extends StatelessWidget {
  const PortalHeroBanner({
    super.key,
    required this.primeiroNome,
    required this.mensagemPerfil,
    required this.totalSolicitacoes,
    required this.onVerSolicitacoes,
    this.dense = false,
  });

  final String primeiroNome;
  final String mensagemPerfil;
  final int totalSolicitacoes;
  final VoidCallback onVerSolicitacoes;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.fromLTRB(
          dense ? 12 : 24, dense ? 2 : 4, dense ? 12 : 24, 16),
      padding: EdgeInsets.all(dense ? 22 : 28),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF2563EB),
            Color(0xFF4338CA),
            Color(0xFF312E81),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: PortalInstitucionalTheme.accentBlue.withValues(alpha: 0.35),
            blurRadius: 24,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Olá, $primeiroNome! 👋',
            style: TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: dense ? 26 : 32,
              color: Colors.white,
              letterSpacing: -0.6,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            mensagemPerfil,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.92),
              height: 1.45,
              fontSize: dense ? 14 : 15,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 22),
          FilledButton.icon(
            onPressed: onVerSolicitacoes,
            style: FilledButton.styleFrom(
              foregroundColor: PortalInstitucionalTheme.accentBlue,
              backgroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(30),
              ),
            ),
            icon: Icon(Icons.shield_outlined,
                size: 18, color: Colors.orange.shade800),
            label: Text(
              totalSolicitacoes > 0
                  ? 'Ver solicitações ($totalSolicitacoes)'
                  : 'Ver solicitações',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}

String portalPrimeiroNome(String nomeCompleto) {
  final n = nomeCompleto.trim();
  if (n.isEmpty) return 'você';
  return n.split(RegExp(r'\s+')).first;
}

/// Subtítulo exibido no cartão conforme texto do mock.
String portalCopiaSubtituloModulo(String moduloId) {
  switch (moduloId) {
    case ModuloSistema.juridicaSes:
      return 'Contencioso, assessoria e liminares com trâmite integrado aos setores institucionais.';
    case ModuloSistema.sigmaH:
      return 'Painel hospitalar integrado, gestão de unidades, atas de registros de preços e integrações logísticas.';
    case ModuloSistema.projetosSes:
      return 'Acompanhamento de metas corporativas, indicadores chave (KPIs) e projetos prioritários da Secretaria.';
    case ModuloSistema.pessoasSes:
      return 'Gestão de pessoas, folhas, escalas e indicadores das equipes de saúde.';
    case ModuloSistema.fluxoIsometrico:
      return 'Mapeamento de processos institucionais, fluxogramas Sim/Não e persistência no seu perfil.';
    default:
      return ModuloSistema.subtitulo(moduloId);
  }
}

String portalTituloModuloPainel(String moduloId) {
  switch (moduloId) {
    case ModuloSistema.projetosSes:
      return 'Projetos Estratégicos';
    default:
      return ModuloSistema.titulo(moduloId);
  }
}

Color portalCorAcentoModulo(String moduloId) {
  switch (moduloId) {
    case ModuloSistema.juridicaSes:
      return const Color(0xFF2563EB);
    case ModuloSistema.sigmaH:
      return const Color(0xFF059669);
    case ModuloSistema.projetosSes:
      return const Color(0xFF7C3AED);
    case ModuloSistema.pessoasSes:
      return const Color(0xFFEA580C);
    case ModuloSistema.fluxoIsometrico:
      return const Color(0xFFDB2777);
    default:
      return PortalInstitucionalTheme.accentBlue;
  }
}

/// Estado de manutenção exibido no cartão do portal.
enum PortalModuloCardManutencao {
  nenhum,
  bloqueadoUsuario,
  adminComAviso,
}

/// Cartão com destaque hover (desktop) igual ao mock.
class PortalDashboardModuloCard extends StatefulWidget {
  const PortalDashboardModuloCard({
    super.key,
    required this.titulo,
    required this.descricao,
    required this.icon,
    required this.corAcento,
    required this.ribbonLabel,
    required this.onTap,
    this.modoManutencaoPortal = PortalModuloCardManutencao.nenhum,
    this.textoManutencao,
  });

  final String titulo;
  final String descricao;
  final IconData icon;
  final Color corAcento;
  final String? ribbonLabel;
  final VoidCallback onTap;
  final PortalModuloCardManutencao modoManutencaoPortal;
  final String? textoManutencao;

  @override
  State<PortalDashboardModuloCard> createState() =>
      _PortalDashboardModuloCardState();
}

class _PortalDashboardModuloCardState extends State<PortalDashboardModuloCard> {
  bool _hover = false;

  void _hoverIn(bool v) {
    setState(() => _hover = v);
  }

  @override
  Widget build(BuildContext context) {
    final bloqueado = widget.modoManutencaoPortal ==
        PortalModuloCardManutencao.bloqueadoUsuario;
    final avisoAdmin = widget.modoManutencaoPortal ==
        PortalModuloCardManutencao.adminComAviso;
    final h = _hover && !bloqueado;
    final corBase = bloqueado ? Colors.grey.shade600 : widget.corAcento;
    final bordaDestaque = corBase
        .withValues(alpha: h ? 1 : (widget.ribbonLabel != null ? 0.55 : 0.12));
    final double borWidth = h ? 2.2 : (widget.ribbonLabel != null ? 1.85 : 1.0);
    final iconSolidBg = h;
    final titleColor = bloqueado
        ? Colors.grey.shade700
        : (h ? widget.corAcento : PortalInstitucionalTheme.textPrimary);

    return MouseRegion(
      onEnter: (_) => _hoverIn(true),
      onExit: (_) => _hoverIn(false),
      cursor: bloqueado
          ? SystemMouseCursors.basic
          : SystemMouseCursors.click,
      child: Opacity(
        opacity: bloqueado ? 0.92 : 1,
        child: Material(
          color: Colors.white,
          elevation: h ? 4 : 0,
          shadowColor: Colors.black26,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            onTap: widget.onTap,
            borderRadius: BorderRadius.circular(16),
            child: Ink(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: bordaDestaque, width: borWidth),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: h ? 0.12 : 0.045),
                    blurRadius: h ? 22 : 14,
                    offset: Offset(0, h ? 12 : 6),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(15),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 20, 16, 18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (avisoAdmin) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFF7ED),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: const Color(0xFFF59E0B)
                                      .withValues(alpha: 0.5),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.engineering_outlined,
                                      size: 18,
                                      color: Colors.orange.shade800),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Em manutenção para demais usuários — você (admin global) mantém acesso.',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        height: 1.3,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.orange.shade900,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                          ],
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 160),
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  color: iconSolidBg
                                      ? corBase
                                      : corBase.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                alignment: Alignment.center,
                                child: Icon(
                                  bloqueado
                                      ? Icons.construction_outlined
                                      : widget.icon,
                                  size: 26,
                                  color: iconSolidBg ? Colors.white : corBase,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      widget.titulo,
                                      style: TextStyle(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 16,
                                        letterSpacing: -0.25,
                                        color: titleColor,
                                        height: 1.25,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      widget.descricao,
                                      style: TextStyle(
                                        fontSize: 13,
                                        height: 1.45,
                                        color: Colors.grey.shade600,
                                        fontWeight: FontWeight.w500,
                                      ),
                                      maxLines: 4,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          if (bloqueado &&
                              (widget.textoManutencao ?? '').trim().isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFEF2F2),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: const Color(0xFFEF4444)
                                      .withValues(alpha: 0.35),
                                ),
                              ),
                              child: Text(
                                widget.textoManutencao!.trim(),
                                style: TextStyle(
                                  fontSize: 12.5,
                                  height: 1.4,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.red.shade900,
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 16),
                          Text(
                            bloqueado
                                ? 'Indisponível — toque para detalhes'
                                : 'Acessar sistema →',
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 13,
                              color: corBase.withValues(alpha: h ? 1 : 0.92),
                            ),
                          ),
                        ],
                      ),
                    ),
                  if ((widget.ribbonLabel ?? '').isNotEmpty)
                    Positioned(
                      top: 12,
                      right: -6,
                      child: Transform.rotate(
                        angle: 0,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                PortalInstitucionalTheme.accentBlue,
                                PortalInstitucionalTheme.accentBlue
                                    .withValues(alpha: 0.88),
                              ],
                            ),
                            borderRadius: const BorderRadius.only(
                                topLeft: Radius.circular(6),
                                bottomLeft: Radius.circular(6)),
                            boxShadow: [
                              BoxShadow(
                                color: PortalInstitucionalTheme.accentBlue
                                    .withValues(alpha: 0.35),
                                blurRadius: 8,
                                offset: const Offset(-2, 2),
                              ),
                            ],
                          ),
                          child: Text(
                            widget.ribbonLabel!.toUpperCase(),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 8.5,
                              letterSpacing: 0.85,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        ),
      ),
    );
  }
}

class PortalAdministracaoTile extends StatefulWidget {
  const PortalAdministracaoTile({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  State<PortalAdministracaoTile> createState() =>
      _PortalAdministracaoTileState();
}

class _PortalAdministracaoTileState extends State<PortalAdministracaoTile> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    const acento = Color(0xFF64748B);
    final h = _hover;
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      cursor: SystemMouseCursors.click,
      child: Material(
        color: Colors.white,
        elevation: h ? 4 : 0,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: widget.onTap,
          borderRadius: BorderRadius.circular(16),
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: acento.withValues(alpha: h ? 0.95 : 0.28),
                width: h ? 2.2 : 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: h ? 0.1 : 0.04),
                  blurRadius: h ? 22 : 14,
                  offset: Offset(0, h ? 12 : 6),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 20, 16, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: h ? acento : acento.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          Icons.admin_panel_settings_outlined,
                          size: 26,
                          color: h ? Colors.white : acento,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Administração',
                              style: TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 16,
                                letterSpacing: -0.25,
                                color: h
                                    ? acento
                                    : PortalInstitucionalTheme.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Usuários, permissões globais, auditoria e integrações institucionais.',
                              style: TextStyle(
                                fontSize: 13,
                                height: 1.45,
                                color: Colors.grey.shade600,
                                fontWeight: FontWeight.w500,
                              ),
                              maxLines: 4,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Acessar sistema →',
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 13,
                      color: acento.withValues(alpha: h ? 1 : 0.92),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

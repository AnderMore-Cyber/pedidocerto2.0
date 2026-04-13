import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../modules/sistema/modulo_sistema.dart';
import '../../modules/usuarios/models/usuario_model.dart';
import '../../theme/pedido_certo_theme.dart';
import '../../widgets/constrained_content.dart';
import '../modulos_ses/gestao_pessoas_ses_screen.dart';
import '../gestao_projetos/gestao_projetos_ses_screen.dart';
import '../gestao_juridica/gestao_juridica_ses_screen.dart';
import '../../modules/audit/services/audit_log_service.dart';
import '../../modules/usuarios/repositories/usuario_repository.dart';
import '../profile/atualizar_dados_screen.dart';
import '../usuarios/usuarios_screen.dart';
import '../admin/aprovacao_modulos_admin_screen.dart';
import 'portal_mapa_fundo.dart';
import '../../config/web_push_config.dart';
import '../../modules/notificacoes/repositories/web_push_subscription_repository.dart';
import '../../services/pwa_portal/pwa_portal_support.dart';
import '../../services/web_push/web_push_browser.dart';

bool _podeAdministrarModuloSes(UsuarioModel? u, String moduloId) {
  if (u == null) return false;
  if (u.isAdministrador) return true;
  return u.ehAdministradorModulo(moduloId);
}

/// Após login: escolha do bloco principal (Macro Sigma-H ou módulos SES-MT).
class PortalModulosScreen extends StatefulWidget {
  const PortalModulosScreen({
    super.key,
    required this.usuarioLogado,
    required this.onSair,
    this.onPerfilAtualizado,
  });

  final UsuarioModel? usuarioLogado;
  final VoidCallback onSair;
  final VoidCallback? onPerfilAtualizado;

  @override
  State<PortalModulosScreen> createState() => _PortalModulosScreenState();
}

class _PortalModulosScreenState extends State<PortalModulosScreen> {
  final _repo = UsuarioRepository();
  ({int projetos, int juridica, int pessoas})? _resumoSolicitacoes;
  List<UsuarioModel> _aniversariantesMes = [];
  bool _carregandoAniv = true;

  @override
  void initState() {
    super.initState();
    if (kIsWeb) {
      PwaPortalSupport.instance.startListening(() {
        if (mounted) setState(() {});
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _carregarResumoNotificacoesAdmin();
      _carregarAniversariantes();
    });
  }

  Future<void> _carregarAniversariantes() async {
    setState(() => _carregandoAniv = true);
    try {
      final list = await _repo.getAniversariantesDoMes();
      if (mounted) setState(() => _aniversariantesMes = list);
    } catch (_) {
      if (mounted) setState(() => _aniversariantesMes = []);
    } finally {
      if (mounted) setState(() => _carregandoAniv = false);
    }
  }

  @override
  void dispose() {
    if (kIsWeb) {
      PwaPortalSupport.instance.dispose();
    }
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant PortalModulosScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.usuarioLogado?.id != oldWidget.usuarioLogado?.id) {
      _carregarResumoNotificacoesAdmin();
      _carregarAniversariantes();
    }
  }

  bool get _ehAlgumTipoAdmin {
    final u = widget.usuarioLogado;
    if (u == null) return false;
    return u.isAdministrador ||
        u.adminModuloProjetos ||
        u.adminModuloJuridica ||
        u.adminModuloPessoas;
  }

  int _pendentesRelevantesParaBanner() {
    final u = widget.usuarioLogado;
    final r = _resumoSolicitacoes;
    if (u == null || r == null) return 0;
    if (u.isAdministrador) return r.projetos + r.juridica + r.pessoas;
    var n = 0;
    if (u.adminModuloProjetos) n += r.projetos;
    if (u.adminModuloJuridica) n += r.juridica;
    if (u.adminModuloPessoas) n += r.pessoas;
    return n;
  }

  Future<void> _carregarResumoNotificacoesAdmin() async {
    if (!_ehAlgumTipoAdmin) {
      if (mounted) setState(() => _resumoSolicitacoes = null);
      return;
    }
    try {
      final r = await _repo.getResumoSolicitacoesPendentesModulosSes();
      if (mounted) setState(() => _resumoSolicitacoes = r);
    } catch (_) {
      if (mounted) {
        setState(
          () => _resumoSolicitacoes = (projetos: 0, juridica: 0, pessoas: 0),
        );
      }
    }
  }

  void _abrirEscolhaFilaAprovacoes(BuildContext context) {
    final u = widget.usuarioLogado;
    final r = _resumoSolicitacoes;
    if (u == null || r == null) return;

    void open(String moduloId) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (ctx) => AprovacaoModulosAdminScreen(
            moduloId: moduloId,
            usuarioLogado: u,
            onConcluido: () {
              widget.onPerfilAtualizado?.call();
              _carregarResumoNotificacoesAdmin();
            },
          ),
        ),
      );
    }

    if (u.isAdministrador) {
      final filas = <({String id, String titulo, int n})>[];
      if (r.projetos > 0) {
        filas.add((
          id: ModuloSistema.projetosSes,
          titulo: ModuloSistema.titulo(ModuloSistema.projetosSes),
          n: r.projetos,
        ));
      }
      if (r.juridica > 0) {
        filas.add((
          id: ModuloSistema.juridicaSes,
          titulo: ModuloSistema.titulo(ModuloSistema.juridicaSes),
          n: r.juridica,
        ));
      }
      if (r.pessoas > 0) {
        filas.add((
          id: ModuloSistema.pessoasSes,
          titulo: ModuloSistema.titulo(ModuloSistema.pessoasSes),
          n: r.pessoas,
        ));
      }
      if (filas.isEmpty) return;
      if (filas.length == 1) {
        open(filas.first.id);
        return;
      }
      showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (ctx) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Fila de aprovações',
                    style: Theme.of(ctx).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
              ),
              for (final f in filas)
                ListTile(
                  leading: const Icon(Icons.pending_actions_outlined),
                  title: Text(f.titulo),
                  subtitle: Text('${f.n} pendente(s)'),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    open(f.id);
                  },
                ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      );
      return;
    }

    if (u.adminModuloProjetos && r.projetos > 0) {
      open(ModuloSistema.projetosSes);
    } else if (u.adminModuloJuridica && r.juridica > 0) {
      open(ModuloSistema.juridicaSes);
    } else if (u.adminModuloPessoas && r.pessoas > 0) {
      open(ModuloSistema.pessoasSes);
    }
  }

  void _abrirSigma(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (ctx) => UsuariosScreen(
          usuarioLogado: widget.usuarioLogado,
          onSair: widget.onSair,
          onPerfilAtualizado: widget.onPerfilAtualizado,
          onVoltarAoPortal: () => Navigator.of(ctx).pop(),
        ),
      ),
    );
  }

  void _abrirAreaAdministradores(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (ctx) => UsuariosScreen(
          usuarioLogado: widget.usuarioLogado,
          onSair: widget.onSair,
          onPerfilAtualizado: widget.onPerfilAtualizado,
          onVoltarAoPortal: () => Navigator.of(ctx).pop(),
          initialContentMenuId: 'admin-area',
        ),
      ),
    );
  }

  void _abrirProjetos(BuildContext context) {
    Navigator.of(context)
        .push(
          MaterialPageRoute<void>(
            builder: (ctx) => GestaoProjetosSesScreen(
              usuarioLogado: widget.usuarioLogado,
              onVoltarAoPortal: () => Navigator.of(ctx).pop(),
              onAbrirAdmin: _podeAdministrarModuloSes(
                widget.usuarioLogado,
                ModuloSistema.projetosSes,
              )
                  ? () {
                      Navigator.of(ctx).push(
                        MaterialPageRoute<void>(
                          builder: (ctx2) => AprovacaoModulosAdminScreen(
                            moduloId: ModuloSistema.projetosSes,
                            usuarioLogado: widget.usuarioLogado,
                            onConcluido: () {
                              widget.onPerfilAtualizado?.call();
                              _carregarResumoNotificacoesAdmin();
                            },
                          ),
                        ),
                      );
                    }
                  : null,
            ),
          ),
        )
        .then((_) => widget.onPerfilAtualizado?.call());
  }

  void _abrirJuridica(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (ctx) => GestaoJuridicaSesScreen(
          usuarioLogado: widget.usuarioLogado,
          onVoltarAoPortal: () => Navigator.of(ctx).pop(),
          onAbrirAdmin: _podeAdministrarModuloSes(
            widget.usuarioLogado,
            ModuloSistema.juridicaSes,
          )
              ? () {
                  Navigator.of(ctx).push(
                    MaterialPageRoute<void>(
                      builder: (ctx2) => AprovacaoModulosAdminScreen(
                        moduloId: ModuloSistema.juridicaSes,
                        usuarioLogado: widget.usuarioLogado,
                        onConcluido: () {
                          widget.onPerfilAtualizado?.call();
                          _carregarResumoNotificacoesAdmin();
                        },
                      ),
                    ),
                  );
                }
              : null,
        ),
      ),
    );
  }

  void _abrirPessoas(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => GestaoPessoasSesScreen(
          usuarioLogado: widget.usuarioLogado,
          onLogout: widget.onSair,
          onVoltarAoPortal: () => Navigator.of(context).pop(),
          onAbrirAdmin: _podeAdministrarModuloSes(
            widget.usuarioLogado,
            ModuloSistema.pessoasSes,
          )
              ? () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (ctx) => AprovacaoModulosAdminScreen(
                        moduloId: ModuloSistema.pessoasSes,
                        usuarioLogado: widget.usuarioLogado,
                        onConcluido: () {
                          widget.onPerfilAtualizado?.call();
                          _carregarResumoNotificacoesAdmin();
                        },
                      ),
                    ),
                  );
                }
              : null,
        ),
      ),
    );
  }

  Future<void> _onTapModulo(BuildContext context, String id) async {
    final u = widget.usuarioLogado;
    if (u == null || u.id == null) {
      _snack(context, 'Sessão inválida. Entre novamente.');
      return;
    }

    if (id == ModuloSistema.sigmaH) {
      if (!u.temAcessoModulo(ModuloSistema.sigmaH)) {
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Macro Sigma-H'),
            content: const Text(
              'Seu perfil ainda não tem permissão para o Macro Sigma-H. '
              'O acesso é concedido por um administrador após análise do cadastro.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Ok'),
              ),
              FilledButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  _abrirMeusDados(context);
                },
                child: const Text('Meus dados'),
              ),
            ],
          ),
        );
        return;
      }
      _abrirSigma(context);
      return;
    }

    if (!ModuloSistema.modulosSolicitaveisCadastro.contains(id)) return;

    if (u.temAcessoModulo(id)) {
      switch (id) {
        case ModuloSistema.projetosSes:
          _abrirProjetos(context);
          break;
        case ModuloSistema.juridicaSes:
          _abrirJuridica(context);
          break;
        case ModuloSistema.pessoasSes:
          _abrirPessoas(context);
          break;
        default:
          break;
      }
      return;
    }

    if (u.modulosSolicitados.contains(id)) {
      _snack(
        context,
        'Sua solicitação para «${ModuloSistema.titulo(id)}» já está em análise.',
      );
      return;
    }

    final aceita = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ModuloSistema.titulo(id)),
        content: Text(
          'Deseja solicitar acesso a ${ModuloSistema.titulo(id)}? '
          'Os administradores do módulo verão o pedido na fila de aprovações.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Solicitar'),
          ),
        ],
      ),
    );
    if (aceita != true || !context.mounted) return;

    try {
      final antes = await _repo.getUsuarioById(u.id!);
      if (antes == null) throw Exception('Perfil não encontrado.');
      final depois = await _repo.solicitarAcessoModuloSes(
        usuario: antes,
        moduloId: id,
      );
      try {
        await AuditLogService.logUpdate(
          entityName: 'usuarios',
          entityId: u.id,
          oldValue: antes.toJson(),
          newValue: depois.toJson(),
        );
      } catch (_) {}
      widget.onPerfilAtualizado?.call();
      await _carregarResumoNotificacoesAdmin();
      if (!context.mounted) return;
      _snack(
        context,
        'Solicitação registrada. Um administrador pode aprová-la em Permissões ou na fila do módulo.',
      );
    } catch (e) {
      if (context.mounted) {
        _snack(context, 'Não foi possível registrar: $e');
      }
    }
  }

  void _snack(BuildContext context, String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  /// PWA (mobile) + registro Web Push (mobile e desktop, para alertas reais).
  bool _exibirChamadaPortalWeb() {
    if (!kIsWeb) return false;
    final p = PwaPortalSupport.instance;
    final n = p.notificationPermissionLabel;
    if (p.likelyMobileBrowser) {
      if (p.isInstalled) {
        if (n == 'granted') return false;
        if (n == null) return false;
        return true;
      }
      return true;
    }
    if (n == null) return false;
    return n != 'granted';
  }

  Future<void> _onPwaInstall(BuildContext context) async {
    final p = PwaPortalSupport.instance;
    if (p.isIOSWeb) {
      await _mostrarDialogoInstalacaoIos(context);
      return;
    }
    if (p.installPromptReady) {
      final ok = await p.triggerInstallPrompt();
      if (!context.mounted) return;
      if (ok) {
        _snack(
          context,
          'Instalação solicitada. Confirme na janela do navegador.',
        );
      } else {
        _snack(
          context,
          'Use o menu do navegador (⋮) e escolha «Instalar app» ou '
          '«Adicionar à tela inicial».',
        );
      }
      setState(() {});
      return;
    }
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Instalar aplicativo'),
        content: const Text(
          'No Chrome, toque no menu (três pontos) e escolha «Instalar app» ou '
          '«Adicionar à página inicial». Em alguns aparelhos a opção também '
          'aparece na barra de endereço.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Ok'),
          ),
        ],
      ),
    );
  }

  Future<void> _mostrarDialogoInstalacaoIos(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Adicionar à tela inicial'),
        content: const Text(
          'Toque em Compartilhar (quadrado com seta) na barra inferior e escolha '
          '«Adicionar à Tela de Início». No Chrome para iPhone o caminho é o mesmo.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Entendi'),
          ),
        ],
      ),
    );
  }

  Future<void> _onPwaNotifications(BuildContext context) async {
    final p = PwaPortalSupport.instance;
    final r = await p.requestNotificationPermission();
    if (!context.mounted) return;
    if (r == null) {
      _snack(context, 'Este navegador não suporta notificações na web.');
      return;
    }
    if (r == 'granted') {
      if (kIsWeb) {
        if (kWebPushVapidPublicKey.trim().isEmpty) {
          _snack(
            context,
            'Defina WEB_PUSH_VAPID_PUBLIC_KEY no build da web e os secrets VAPID '
            'na função «web-push-notify» do Supabase.',
          );
        } else {
          final sub = await WebPushBrowser.instance
              .subscribe(kWebPushVapidPublicKey);
          if (!context.mounted) return;
          if (sub == null) {
            _snack(
              context,
              'Não foi possível registrar alertas push. Use HTTPS, mantenha o '
              'site na mesma origem e tente de novo.',
            );
          } else {
            try {
              await WebPushSubscriptionRepository()
                  .upsertCurrentUserSubscription(subscription: sub);
              if (!context.mounted) return;
              _snack(
                context,
                'Alertas ativados: você receberá avisos de solicitações e '
                'aprovações de módulos neste aparelho.',
              );
            } catch (e) {
              if (!context.mounted) return;
              _snack(
                context,
                'Permissão ok, mas falhou ao salvar a inscrição: $e',
              );
            }
          }
        }
      }
    } else if (r == 'denied') {
      _snack(
        context,
        'Permissão negada. Altere nas configurações do navegador ou do sistema, '
        'se quiser ativar depois.',
      );
    } else {
      _snack(context, 'Permissão ainda não concedida.');
    }
    setState(() {});
  }

  Future<void> _onRefreshPortal() async {
    await Future.wait<void>([
      _carregarResumoNotificacoesAdmin(),
      _carregarAniversariantes(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final u = widget.usuarioLogado;
    final nome = u?.nome ?? 'Usuário';
    final theme = Theme.of(context);
    final hoje = DateTime.now();
    final dataHoje = DateFormat("EEEE, d 'de' MMMM 'de' y", 'pt_BR').format(hoje);

    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: PedidoCertoTheme.brandNavy.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.account_balance_outlined,
                color: PedidoCertoTheme.brandNavy,
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Portal institucional',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: PedidoCertoTheme.brandNavy,
                      letterSpacing: -0.4,
                    ),
                  ),
                  Text(
                    'Secretaria de Estado de Saúde · Mato Grosso',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: PedidoCertoTheme.labelGray,
                      fontWeight: FontWeight.w500,
                      letterSpacing: 0.15,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        backgroundColor: PedidoCertoTheme.white,
        foregroundColor: const Color(0xFF1F2937),
        elevation: 0,
        scrolledUnderElevation: 0.5,
        surfaceTintColor: Colors.transparent,
        shadowColor: const Color(0x12000000),
        actions: [
          CircleAvatar(
            radius: 18,
            backgroundColor: PedidoCertoTheme.brandNavy.withValues(alpha: 0.12),
            child: Text(
              _iniciaisParaAvatar(nome),
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: PedidoCertoTheme.brandNavy,
              ),
            ),
          ),
          const SizedBox(width: 6),
          TextButton.icon(
            style: TextButton.styleFrom(
              foregroundColor: PedidoCertoTheme.brandNavy,
            ),
            onPressed: () async {
              await _abrirMeusDados(context);
            },
            icon: const Icon(Icons.person_outline, size: 20),
            label: const Text('Meus dados'),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFF1F2937),
                backgroundColor: const Color(0xFFF1F5F9),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              ),
              onPressed: widget.onSair,
              icon: const Icon(Icons.logout_outlined, size: 20),
              label: const Text('Sair'),
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(
            height: 1,
            color: PedidoCertoTheme.borderGray.withValues(alpha: 0.55),
          ),
        ),
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          const Positioned.fill(
            child: IgnorePointer(
              child: PortalMapaFundo(),
            ),
          ),
          ConstrainedContent(
            maxWidth: 1180,
            child: RefreshIndicator(
              onRefresh: _onRefreshPortal,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth >= 960;
                  final aniv = _PortalAniversariantesCard(
                    carregando: _carregandoAniv,
                    aniversariantes: _aniversariantesMes,
                    mesReferencia: hoje,
                  );
                  final colunaPrincipal = <Widget>[
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: PedidoCertoTheme.white,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: PedidoCertoTheme.brandNavy
                                .withValues(alpha: 0.07),
                            blurRadius: 28,
                            offset: const Offset(0, 10),
                          ),
                        ],
                        border: Border.all(
                          color: PedidoCertoTheme.borderGray
                              .withValues(alpha: 0.45),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Bem-vindo(a), $nome',
                              style: theme.textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF0F172A),
                                letterSpacing: -0.5,
                                height: 1.2,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              dataHoje[0].toUpperCase() + dataHoje.substring(1),
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: const Color(0xFF64748B),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              'Acesse os sistemas abaixo conforme o seu perfil. '
                              'Módulos SES-MT podem exigir aprovação prévia; administradores '
                              'globais têm acesso liberado.',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: const Color(0xFF475569),
                                height: 1.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (!wide) ...[
                      const SizedBox(height: 18),
                      aniv,
                    ],
                    if (_exibirChamadaPortalWeb()) ...[
                      const SizedBox(height: 16),
                      Builder(
                        builder: (ctx) {
                          final p = PwaPortalSupport.instance;
                          final mobile = p.likelyMobileBrowser;
                          return _PortalPwaCallout(
                            offerInstall: mobile,
                            installed: p.isInstalled,
                            notifPermission: p.notificationPermissionLabel,
                            title: mobile
                                ? 'App e notificações'
                                : 'Alertas no navegador',
                            description: mobile
                                ? 'Instale o portal na tela inicial e ative os alertas para '
                                    'receber avisos como em um aplicativo.'
                                : 'Ative os alertas para ser notificado quando alguém solicitar '
                                    'acesso a um módulo SES-MT ou quando o seu pedido for aprovado.',
                            onInstall: () => _onPwaInstall(ctx),
                            onNotifications: () =>
                                _onPwaNotifications(ctx),
                          );
                        },
                      ),
                    ],
                    if (u?.isAdministrador == true) ...[
                      const SizedBox(height: 14),
                      _PortalInfoStrip(
                        icon: Icons.verified_user_outlined,
                        iconBg: PedidoCertoTheme.white,
                        borderColor: PedidoCertoTheme.brandNavy
                            .withValues(alpha: 0.14),
                        backgroundColor: PedidoCertoTheme.brandNavy
                            .withValues(alpha: 0.05),
                        textColor: const Color(0xFF1E3A5F),
                        text:
                            'Perfil administrador: todos os módulos estão liberados para este usuário.',
                      ),
                    ],
                    const SizedBox(height: 20),
                    if (_pendentesRelevantesParaBanner() > 0 &&
                        _ehAlgumTipoAdmin &&
                        _resumoSolicitacoes != null) ...[
                      _BannerSolicitacoesPendentes(
                        total: _pendentesRelevantesParaBanner(),
                        onAbrir: () => _abrirEscolhaFilaAprovacoes(context),
                      ),
                      const SizedBox(height: 14),
                    ],
                    if (u?.isAdministrador == true) ...[
                      const _SectionLabel(text: 'Administração'),
                      const SizedBox(height: 12),
                      _AdminDestaqueCard(
                        onTap: () => _abrirAreaAdministradores(context),
                      ),
                      const SizedBox(height: 24),
                    ],
                    const _SectionLabel(text: 'Módulos'),
                    const SizedBox(height: 14),
                    LayoutBuilder(
                      builder: (context, c) {
                        final w = c.maxWidth;
                        final twoCols = w >= 680;
                        const gap = 14.0;
                        final tileW = twoCols ? (w - gap) / 2 : w;
                        return Wrap(
                          spacing: gap,
                          runSpacing: gap,
                          children: [
                            for (final id in ModuloSistema.todosModulosPortal)
                              SizedBox(
                                width: tileW,
                                child: _PortalModuloTile(
                                  moduloId: id,
                                  liberado: u?.temAcessoModulo(id) ?? false,
                                  aguardandoAnalise:
                                      (u?.modulosSolicitados.contains(id) ??
                                              false) &&
                                          !(u?.temAcessoModulo(id) ?? false),
                                  onTap: () => _onTapModulo(context, id),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 32),
                    Center(
                      child: Text(
                        'Macro Sigma-H · SES-MT',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: Colors.grey.shade500,
                          letterSpacing: 0.85,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ];

                  return SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 36),
                    child: wide
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: colunaPrincipal,
                                ),
                              ),
                              const SizedBox(width: 22),
                              SizedBox(
                                width: 300,
                                child: aniv,
                              ),
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: colunaPrincipal,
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

  Future<void> _abrirMeusDados(BuildContext context) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (ctx) => AtualizarDadosScreen(
          podeAcessarPainel: true,
          onIrParaPainel: () => Navigator.of(ctx).pop(),
          onSair: widget.onSair,
          onPerfilAtualizado: widget.onPerfilAtualizado,
        ),
      ),
    );
    await _carregarResumoNotificacoesAdmin();
  }
}

String _iniciaisParaAvatar(String nome) {
  final partes = nome
      .trim()
      .split(RegExp(r'\s+'))
      .where((s) => s.isNotEmpty)
      .take(2)
      .toList();
  if (partes.isEmpty) return '?';
  if (partes.length == 1) {
    final s = partes[0];
    return s.isNotEmpty ? s[0].toUpperCase() : '?';
  }
  final a = partes[0].isNotEmpty ? partes[0][0] : '';
  final b = partes[1].isNotEmpty ? partes[1][0] : '';
  return ('$a$b').toUpperCase();
}

/// Colaboradores com [UsuarioModel.nascimento] no mês corrente (cadastro aprovado).
class _PortalAniversariantesCard extends StatelessWidget {
  const _PortalAniversariantesCard({
    required this.carregando,
    required this.aniversariantes,
    required this.mesReferencia,
  });

  final bool carregando;
  final List<UsuarioModel> aniversariantes;
  final DateTime mesReferencia;

  static const int _maxLista = 14;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final nomeMes = DateFormat.MMMM('pt_BR').format(
      DateTime(mesReferencia.year, mesReferencia.month, 1),
    );
    final tituloMes = nomeMes.isNotEmpty
        ? '${nomeMes[0].toUpperCase()}${nomeMes.substring(1)}'
        : nomeMes;
    final exibir = aniversariantes.length > _maxLista
        ? aniversariantes.sublist(0, _maxLista)
        : aniversariantes;
    final restantes = aniversariantes.length - exibir.length;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: PedidoCertoTheme.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFF8B5CF6).withValues(alpha: 0.2),
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF8B5CF6).withValues(alpha: 0.07),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 14, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        const Color(0xFF8B5CF6).withValues(alpha: 0.2),
                        const Color(0xFF8B5CF6).withValues(alpha: 0.07),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.cake_outlined,
                    color: Color(0xFF6D28D9),
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Aniversariantes do mês',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF0F172A),
                          letterSpacing: -0.2,
                        ),
                      ),
                      Text(
                        tituloMes,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: const Color(0xFF64748B),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (carregando)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 28),
                child: Center(
                  child: SizedBox(
                    width: 28,
                    height: 28,
                    child: CircularProgressIndicator(strokeWidth: 2.4),
                  ),
                ),
              )
            else if (aniversariantes.isEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 4, top: 4),
                child: Text(
                  'Nenhum colaborador com data de nascimento neste mês. '
                  'Datas são preenchidas em «Meus dados» / cadastro de usuários.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: const Color(0xFF64748B),
                    height: 1.45,
                  ),
                ),
              )
            else ...[
              for (final p in exibir)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CircleAvatar(
                        radius: 18,
                        backgroundColor:
                            const Color(0xFF8B5CF6).withValues(alpha: 0.14),
                        child: Text(
                          _iniciaisParaAvatar(p.nome),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF5B21B6),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              p.nome,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF0F172A),
                                height: 1.25,
                              ),
                            ),
                            if (p.cargo != null &&
                                p.cargo!.trim().isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                p.cargo!.trim(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: const Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        DateFormat('d MMM', 'pt_BR').format(p.nascimento!),
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF6D28D9),
                        ),
                      ),
                    ],
                  ),
                ),
              if (restantes > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    'E mais $restantes colaborador(es) neste mês.',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: const Color(0xFF64748B),
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PortalInfoStrip extends StatelessWidget {
  const _PortalInfoStrip({
    required this.icon,
    required this.iconBg,
    required this.borderColor,
    required this.backgroundColor,
    required this.textColor,
    required this.text,
  });

  final IconData icon;
  final Color iconBg;
  final Color borderColor;
  final Color backgroundColor;
  final Color textColor;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: iconBg,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: PedidoCertoTheme.brandNavy.withValues(alpha: 0.08),
                    blurRadius: 8,
                  ),
                ],
              ),
              child: Icon(icon, size: 21, color: PedidoCertoTheme.brandNavy),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                text,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: textColor,
                  fontWeight: FontWeight.w600,
                  height: 1.35,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Convite PWA (mobile) e registro Web Push (mobile e desktop).
class _PortalPwaCallout extends StatelessWidget {
  const _PortalPwaCallout({
    required this.offerInstall,
    required this.installed,
    required this.notifPermission,
    required this.title,
    required this.description,
    required this.onInstall,
    required this.onNotifications,
  });

  final bool offerInstall;
  final bool installed;
  final String? notifPermission;
  final String title;
  final String description;
  final VoidCallback onInstall;
  final VoidCallback onNotifications;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final notifOk = notifPermission == 'granted';
    final notifSupported = notifPermission != null;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFFE0F2FE),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFF7DD3FC).withValues(alpha: 0.9),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: PedidoCertoTheme.white,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.lightBlue.shade200.withValues(alpha: 0.45),
                        blurRadius: 8,
                      ),
                    ],
                  ),
                  child: Icon(
                    offerInstall
                        ? Icons.install_mobile_outlined
                        : Icons.notifications_active_outlined,
                    color: Colors.blue.shade800,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF0C4A6E),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              description,
              style: theme.textTheme.bodySmall?.copyWith(
                color: const Color(0xFF0369A1),
                height: 1.35,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (offerInstall) ...[
                  if (!installed)
                    OutlinedButton.icon(
                      onPressed: onInstall,
                      icon: const Icon(Icons.download_rounded, size: 20),
                      label: const Text('Instalar'),
                    )
                  else
                    Chip(
                      avatar: Icon(
                        Icons.check_circle_outline,
                        size: 18,
                        color: Colors.green.shade700,
                      ),
                      label: const Text('Na tela inicial'),
                      visualDensity: VisualDensity.compact,
                      side: BorderSide(color: Colors.green.shade200),
                      backgroundColor: const Color(0xFFECFDF5),
                    ),
                ],
                if (!notifSupported)
                  Text(
                    'Notificações indisponíveis neste navegador',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: const Color(0xFF64748B),
                    ),
                  )
                else if (!notifOk)
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF0369A1),
                    ),
                    onPressed: onNotifications,
                    icon:
                        const Icon(Icons.notifications_active_outlined, size: 20),
                    label: const Text('Ativar alertas'),
                  )
                else
                  Chip(
                    avatar: Icon(
                      Icons.check_circle_outline,
                      size: 18,
                      color: Colors.green.shade700,
                    ),
                    label: const Text('Alertas ativos'),
                    visualDensity: VisualDensity.compact,
                    side: BorderSide(color: Colors.green.shade200),
                    backgroundColor: const Color(0xFFECFDF5),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _BannerSolicitacoesPendentes extends StatelessWidget {
  const _BannerSolicitacoesPendentes({
    required this.total,
    required this.onAbrir,
  });

  final int total;
  final VoidCallback onAbrir;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final msg = total == 1
        ? 'Há 1 solicitação de acesso aguardando análise.'
        : 'Há $total solicitações de acesso aguardando análise.';
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFFFFF7ED),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.orange.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(Icons.notifications_active_outlined,
                color: Colors.orange.shade800, size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                msg,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: const Color(0xFF9A3412),
                  fontWeight: FontWeight.w600,
                  height: 1.35,
                ),
              ),
            ),
            TextButton(
              onPressed: onAbrir,
              child: const Text('Ver fila'),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 18,
          decoration: BoxDecoration(
            color: PedidoCertoTheme.brandNavy,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 10),
        Text(
          text.toUpperCase(),
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w800,
                color: const Color(0xFF64748B),
                letterSpacing: 1.2,
                fontSize: 11,
              ),
        ),
      ],
    );
  }
}

class _AdminDestaqueCard extends StatelessWidget {
  const _AdminDestaqueCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: PedidoCertoTheme.white,
      elevation: 0,
      shadowColor: const Color(0x1A000000),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        hoverColor: PedidoCertoTheme.successGreen.withValues(alpha: 0.05),
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: PedidoCertoTheme.successGreen.withValues(alpha: 0.35),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: PedidoCertoTheme.successGreen.withValues(alpha: 0.08),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        PedidoCertoTheme.successGreen.withValues(alpha: 0.18),
                        PedidoCertoTheme.successGreen.withValues(alpha: 0.08),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.admin_panel_settings_outlined,
                    size: 26,
                    color: Color(0xFF047857),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Área de Administradores',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF0F172A),
                            ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Usuários, permissões, auditoria e integrações',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: const Color(0xFF64748B),
                              height: 1.35,
                            ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 16,
                  color: Colors.grey.shade400,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Color _corAcentoModulo(String moduloId) {
  switch (moduloId) {
    case ModuloSistema.sigmaH:
      return PedidoCertoTheme.brandNavy;
    case ModuloSistema.projetosSes:
      return const Color(0xFF0E7490);
    case ModuloSistema.juridicaSes:
      return const Color(0xFF047857);
    case ModuloSistema.pessoasSes:
      return const Color(0xFF6D28D9);
    default:
      return PedidoCertoTheme.brandNavy;
  }
}

/// Cartão de módulo com altura confortável e identidade visual por bloco.
class _PortalModuloTile extends StatelessWidget {
  const _PortalModuloTile({
    required this.moduloId,
    required this.liberado,
    required this.aguardandoAnalise,
    required this.onTap,
  });

  final String moduloId;
  final bool liberado;
  final bool aguardandoAnalise;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final titulo = ModuloSistema.titulo(moduloId);
    final subtitulo = ModuloSistema.subtitulo(moduloId);
    final icone = ModuloSistema.icone(moduloId);
    final acento = _corAcentoModulo(moduloId);

    final borderColor =
        liberado ? acento.withValues(alpha: 0.22) : Colors.grey.shade300;

    return Material(
      color: PedidoCertoTheme.white,
      elevation: 0,
      shadowColor: Colors.black26,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        hoverColor: acento.withValues(alpha: 0.04),
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor, width: 1),
            boxShadow: [
              BoxShadow(
                color: acento.withValues(alpha: liberado ? 0.12 : 0.04),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 118),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          acento.withValues(alpha: 0.2),
                          acento.withValues(alpha: 0.08),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      icone,
                      size: 26,
                      color: acento,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              titulo,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                                color: Color(0xFF0F172A),
                                height: 1.2,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              subtitulo,
                              style: TextStyle(
                                fontSize: 12.5,
                                height: 1.35,
                                color: Colors.grey.shade600,
                              ),
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        _StatusModuloChip(
                          liberado: liberado,
                          aguardandoAnalise: aguardandoAnalise,
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Icon(
                      Icons.chevron_right_rounded,
                      size: 22,
                      color: Colors.grey.shade400,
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

class _StatusModuloChip extends StatelessWidget {
  const _StatusModuloChip({
    required this.liberado,
    required this.aguardandoAnalise,
  });

  final bool liberado;
  final bool aguardandoAnalise;

  @override
  Widget build(BuildContext context) {
    if (liberado) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xFFECFDF5),
          borderRadius: BorderRadius.circular(6),
          border:
              Border.all(color: const Color(0xFF6EE7B7).withValues(alpha: 0.6)),
        ),
        child: Text(
          'Disponível',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: Colors.green.shade800,
          ),
        ),
      );
    }
    if (aguardandoAnalise) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF7ED),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: Colors.orange.shade200),
        ),
        child: Text(
          'Em análise',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: Colors.orange.shade900,
          ),
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Text(
        'Sem acesso',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: Colors.grey.shade700,
        ),
      ),
    );
  }
}

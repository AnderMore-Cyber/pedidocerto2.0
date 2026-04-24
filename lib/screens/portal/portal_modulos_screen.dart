import 'dart:async';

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
import 'portal_qr_code_dialog.dart';
import '../../modules/notificacoes/repositories/web_push_subscription_repository.dart';
import '../../services/pwa_portal/pwa_portal_support.dart';
import '../../services/web_push/web_push_browser.dart';
import '../../services/web_push/web_push_vapid_public_key.dart';
import '../../modules/usuarios/services/perfil_foto_storage_service.dart';
import '../../widgets/aniversariantes_mes_calendar_card.dart';
import '../../widgets/usuario_perfil_avatar.dart';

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
  ({int sigmaH, int projetos, int juridica, int pessoas})? _resumoSolicitacoes;
  final GlobalKey<AniversariantesMesCalendarCardState> _anivCalKey =
      GlobalKey<AniversariantesMesCalendarCardState>();
  /// Módulos com push habilitado (`null` no usuário = todos → tratamos como conjunto completo).
  Set<String> _pushModulosNotificacao = {};

  @override
  void initState() {
    super.initState();
    _syncPushModulosNotificacaoFromUsuario();
    if (kIsWeb) {
      PwaPortalSupport.instance.startListening(() {
        if (mounted) setState(() {});
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _carregarResumoNotificacoesAdmin();
    });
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
      _anivCalKey.currentState?.irParaMesCorrente();
      _syncPushModulosNotificacaoFromUsuario();
    } else if (!_mesmoPushPrefs(
      widget.usuarioLogado?.pushNotificationModulos,
      oldWidget.usuarioLogado?.pushNotificationModulos,
    )) {
      _syncPushModulosNotificacaoFromUsuario();
    }
  }

  void _syncPushModulosNotificacaoFromUsuario() {
    final u = widget.usuarioLogado;
    final raw = u?.pushNotificationModulos;
    if (raw == null) {
      _pushModulosNotificacao = ModuloSistema.todosModulosPortal.toSet();
    } else {
      _pushModulosNotificacao = raw.toSet();
    }
  }

  bool _mesmoPushPrefs(List<String>? a, List<String>? b) {
    if (a == null && b == null) return true;
    if (a == null || b == null) return false;
    if (a.length != b.length) return false;
    final sa = [...a]..sort();
    final sb = [...b]..sort();
    for (var i = 0; i < sa.length; i++) {
      if (sa[i] != sb[i]) return false;
    }
    return true;
  }

  Future<void> _persistirPreferenciasPushModulos() async {
    final u = widget.usuarioLogado;
    if (u?.id == null || !mounted) return;
    final todos = ModuloSistema.todosModulosPortal.toSet();
    final sel = {..._pushModulosNotificacao}.intersection(todos);
    final List<String>? salvar;
    if (sel.length == todos.length) {
      salvar = null;
    } else {
      salvar = sel.toList()..sort();
    }
    try {
      final atual = await _repo.getUsuarioById(u!.id!);
      if (atual == null || !mounted) return;
      await _repo.updateUsuario(
        atual.copyWith(pushNotificationModulos: salvar),
      );
      if (!mounted) return;
      widget.onPerfilAtualizado?.call();
    } catch (e) {
      if (mounted) {
        _snack(
          context,
          'Não foi possível salvar preferências de notificação: $e',
        );
        _syncPushModulosNotificacaoFromUsuario();
        setState(() {});
      }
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
    if (u.isAdministrador) {
      return r.sigmaH + r.projetos + r.juridica + r.pessoas;
    }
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
          () => _resumoSolicitacoes =
              (sigmaH: 0, projetos: 0, juridica: 0, pessoas: 0),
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
      if (r.sigmaH > 0) {
        filas.add((
          id: ModuloSistema.sigmaH,
          titulo: ModuloSistema.titulo(ModuloSistema.sigmaH),
          n: r.sigmaH,
        ));
      }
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

    if (!ModuloSistema.modulosSolicitaveisCadastro.contains(id)) return;

    if (u.temAcessoModulo(id)) {
      if (id == ModuloSistema.sigmaH) {
        _abrirSigma(context);
        return;
      }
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

    final textoSolicitacao = id == ModuloSistema.sigmaH
        ? 'Deseja solicitar acesso ao ${ModuloSistema.titulo(id)}? '
            'Um administrador global verá o pedido na fila de aprovações.'
        : 'Deseja solicitar acesso a ${ModuloSistema.titulo(id)}? '
            'Os administradores do módulo verão o pedido na fila de aprovações.';

    final aceita = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ModuloSistema.titulo(id)),
        content: Text(textoSolicitacao),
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
        final vapidPublicKey = (await resolveWebPushVapidPublicKey()).trim();
        if (!context.mounted) return;
        if (vapidPublicKey.isEmpty) {
          _snack(
            context,
            'Defina WEB_PUSH_VAPID_PUBLIC_KEY na Vercel (ou --dart-define no build) '
            'e os secrets VAPID na função «web-push-notify» do Supabase.',
          );
        } else {
          final sub = await WebPushBrowser.instance
              .subscribe(vapidPublicKey);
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
                'Alertas ativados. Ajuste abaixo quais módulos podem enviar '
                'notificações neste aparelho.',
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
    final cal = _anivCalKey.currentState;
    await Future.wait<void>([
      _carregarResumoNotificacoesAdmin(),
      if (cal != null) cal.recarregar(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final u = widget.usuarioLogado;
    final nome = u?.nome ?? 'Usuário';
    final theme = Theme.of(context);
    final hoje = DateTime.now().toLocal();
    final dataHoje = DateFormat("EEEE, d 'de' MMMM 'de' y", 'pt_BR').format(hoje);
    final fotoPublicLogado = () {
      final p = u?.fotoPerfilPath?.trim();
      if (p == null || p.isEmpty) return null;
      return PerfilFotoStorageService().getPublicUrl(p);
    }();

    final dataTitulo =
        dataHoje[0].toUpperCase() + dataHoje.substring(1);
    final pendentesBanner = _pendentesRelevantesParaBanner();
    final exibirFaixaAvisosTopo = (u?.isAdministrador == true) ||
        (pendentesBanner > 0 &&
            _ehAlgumTipoAdmin &&
            _resumoSolicitacoes != null);

    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _PortalInstitucionalAppHeader(
            theme: theme,
            nome: nome,
            dataTitulo: dataTitulo,
            fotoPublicUrl: fotoPublicLogado,
            exibirFaixaAvisos: exibirFaixaAvisosTopo,
            isAdminGlobal: u?.isAdministrador == true,
            pendentesAprovacao: pendentesBanner,
            exibirChipFila: _ehAlgumTipoAdmin && _resumoSolicitacoes != null,
            onQr: () => showPortalQrCodeDialog(context),
            onMeusDados: () => _abrirMeusDados(context),
            onSair: widget.onSair,
            onVerFila: () => _abrirEscolhaFilaAprovacoes(context),
          ),
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                const Positioned.fill(
                  child: IgnorePointer(
                    child: PortalMapaFundo(),
                  ),
                ),
                ConstrainedContent(
                  maxWidth: 1280,
                  expandFullWidth: false,
                  padding: EdgeInsets.zero,
                  child: RefreshIndicator(
                    onRefresh: _onRefreshPortal,
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final w = constraints.maxWidth;
                        final wide = w >= 1000;
                        final padH = w >= 600 ? 20.0 : 12.0;
                        final aniv = AniversariantesMesCalendarCard(
                          key: _anivCalKey,
                          carregarAniversariantes: (ref) =>
                              _repo.getAniversariantesDoMes(referencia: ref),
                          usuarioLogado: u,
                        );
                        final colunaPrincipal = <Widget>[
                          Padding(
                            padding: EdgeInsets.fromLTRB(padH, 16, padH, 0),
                            child: Text(
                              'Acesse os sistemas abaixo conforme o seu perfil. '
                              'Alguns módulos exigem solicitação e aprovação; administradores '
                              'globais têm acesso liberado.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: const Color(0xFF64748B),
                                height: 1.45,
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          if (!wide) ...[
                            Padding(
                              padding: EdgeInsets.symmetric(horizontal: padH),
                              child: aniv,
                            ),
                            const SizedBox(height: 14),
                          ],
                          if (_exibirChamadaPortalWeb()) ...[
                            Padding(
                              padding: EdgeInsets.symmetric(horizontal: padH),
                              child: Builder(
                                builder: (ctx) {
                                  final p = PwaPortalSupport.instance;
                                  final mobile = p.likelyMobileBrowser;
                                  final deviceLabel = p.mobileDeviceLabel;
                                  return _PortalPwaCallout(
                                    offerInstall: mobile,
                                    installed: p.isInstalled,
                                    deviceLabel: deviceLabel,
                                    notifPermission:
                                        p.notificationPermissionLabel,
                                    title: mobile
                                        ? 'App e notificações'
                                        : 'Alertas no navegador',
                                    description: mobile
                                        ? 'Instale o portal na tela inicial e permita alertas para '
                                            'receber avisos como em um aplicativo nativo.'
                                        : 'Ative os alertas para ser notificado quando alguém solicitar '
                                            'acesso a um módulo ou quando o seu pedido for aprovado.',
                                    onInstall: () => _onPwaInstall(ctx),
                                    onNotifications: () =>
                                        _onPwaNotifications(ctx),
                                  );
                                },
                              ),
                            ),
                            const SizedBox(height: 14),
                          ],
                          if (kIsWeb && u?.id != null) ...[
                            Padding(
                              padding: EdgeInsets.symmetric(horizontal: padH),
                              child: _PortalPushModulosCard(
                                notificacoesConcedidas:
                                    PwaPortalSupport.instance
                                            .notificationPermissionLabel ==
                                        'granted',
                                modulosHabilitados: _pushModulosNotificacao,
                                onToggle: (moduloId, habilitar) {
                                  setState(() {
                                    if (habilitar) {
                                      _pushModulosNotificacao.add(moduloId);
                                    } else {
                                      _pushModulosNotificacao.remove(moduloId);
                                    }
                                  });
                                  unawaited(_persistirPreferenciasPushModulos());
                                },
                              ),
                            ),
                            const SizedBox(height: 14),
                          ],
                          Padding(
                            padding: EdgeInsets.symmetric(horizontal: padH),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (u?.isAdministrador == true) ...[
                                  const _SectionLabel(text: 'Administração'),
                                  const SizedBox(height: 12),
                                  _AdminDestaqueCard(
                                    onTap: () =>
                                        _abrirAreaAdministradores(context),
                                  ),
                                  const SizedBox(height: 20),
                                ],
                                const _SectionLabel(text: 'Módulos'),
                                const SizedBox(height: 12),
                                LayoutBuilder(
                                  builder: (context, c) {
                                    final wm = c.maxWidth;
                                    final twoCols = wm >= 620;
                                    const gap = 12.0;
                                    final tileW =
                                        twoCols ? (wm - gap) / 2 : wm;
                                    return Wrap(
                                      spacing: gap,
                                      runSpacing: gap,
                                      children: [
                                        for (final id
                                            in ModuloSistema.todosModulosPortal)
                                          SizedBox(
                                            width: tileW,
                                            child: _PortalModuloTile(
                                              moduloId: id,
                                              liberado: u?.temAcessoModulo(
                                                    id,
                                                  ) ??
                                                  false,
                                              aguardandoAnalise: (u
                                                          ?.modulosSolicitados
                                                          .contains(id) ??
                                                      false) &&
                                                  !(u?.temAcessoModulo(id) ??
                                                      false),
                                              onTap: () =>
                                                  _onTapModulo(context, id),
                                            ),
                                          ),
                                      ],
                                    );
                                  },
                                ),
                                const SizedBox(height: 28),
                                Center(
                                  child: Text(
                                    'Macro Sigma-H · SES-MT',
                                    style:
                                        theme.textTheme.labelSmall?.copyWith(
                                      color: Colors.grey.shade500,
                                      letterSpacing: 0.85,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ];

                        return SingleChildScrollView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(0, 0, 0, 36),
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
                                    const SizedBox(width: 18),
                                    SizedBox(
                                      width: 280,
                                      child: Padding(
                                        padding: const EdgeInsets.only(top: 16),
                                        child: aniv,
                                      ),
                                    ),
                                  ],
                                )
                              : Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: colunaPrincipal,
                                ),
                        );
                      },
                    ),
                  ),
                ),
              ],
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

/// Cabeçalho fixo: institucional, boas-vindas, ações e faixa de avisos (admin / fila).
class _PortalInstitucionalAppHeader extends StatelessWidget {
  const _PortalInstitucionalAppHeader({
    required this.theme,
    required this.nome,
    required this.dataTitulo,
    this.fotoPublicUrl,
    required this.exibirFaixaAvisos,
    required this.isAdminGlobal,
    required this.pendentesAprovacao,
    required this.exibirChipFila,
    required this.onQr,
    required this.onMeusDados,
    required this.onSair,
    required this.onVerFila,
  });

  final ThemeData theme;
  final String nome;
  final String dataTitulo;
  final String? fotoPublicUrl;
  final bool exibirFaixaAvisos;
  final bool isAdminGlobal;
  final int pendentesAprovacao;
  final bool exibirChipFila;
  final VoidCallback onQr;
  final VoidCallback onMeusDados;
  final VoidCallback onSair;
  final VoidCallback onVerFila;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: PedidoCertoTheme.white,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      shadowColor: const Color(0x12000000),
      child: SafeArea(
        bottom: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LayoutBuilder(
              builder: (context, c) {
                final w = c.maxWidth;
                final compactActions = w < 540;
                final hideInstSubtitle = w < 360;
                final welcomeBelow = w < 720;

                final brand = Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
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
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Portal institucional',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: PedidoCertoTheme.brandNavy,
                              letterSpacing: -0.35,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (!hideInstSubtitle)
                            Text(
                              'Secretaria de Estado de Saúde · Mato Grosso',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: PedidoCertoTheme.labelGray,
                                fontWeight: FontWeight.w500,
                                letterSpacing: 0.12,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                        ],
                      ),
                    ),
                  ],
                );

                final welcomeBlock = Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    UsuarioPerfilAvatar(
                      nome: nome,
                      fotoPublicUrl: fotoPublicUrl,
                      radius: 20,
                      backgroundColor: PedidoCertoTheme.brandNavy
                          .withValues(alpha: 0.12),
                      initialsColor: PedidoCertoTheme.brandNavy,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Bem-vindo(a), $nome',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF0F172A),
                              letterSpacing: -0.2,
                              height: 1.2,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            dataTitulo,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: const Color(0xFF64748B),
                              fontWeight: FontWeight.w600,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                );

                final actions = Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'QR Code para acesso ao portal',
                      onPressed: onQr,
                      icon: const Icon(
                        Icons.qr_code_2_rounded,
                        color: PedidoCertoTheme.brandNavy,
                        size: 26,
                      ),
                    ),
                    if (!compactActions) ...[
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          foregroundColor: PedidoCertoTheme.brandNavy,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                        ),
                        onPressed: onMeusDados,
                        icon: const Icon(Icons.person_outline, size: 20),
                        label: const Text('Meus dados'),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: TextButton.icon(
                          style: TextButton.styleFrom(
                            foregroundColor: const Color(0xFF1F2937),
                            backgroundColor: const Color(0xFFF1F5F9),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                          ),
                          onPressed: onSair,
                          icon:
                              const Icon(Icons.logout_outlined, size: 20),
                          label: const Text('Sair'),
                        ),
                      ),
                    ]
                    else
                      Padding(
                        padding: const EdgeInsets.only(right: 4),
                        child: PopupMenuButton<String>(
                          tooltip: 'Menu',
                          icon: const Icon(Icons.more_vert_rounded),
                          onSelected: (v) {
                            if (v == 'dados') onMeusDados();
                            if (v == 'sair') onSair();
                          },
                          itemBuilder: (ctx) => [
                            const PopupMenuItem(
                              value: 'dados',
                              child: ListTile(
                                leading: Icon(Icons.person_outline),
                                title: Text('Meus dados'),
                                contentPadding: EdgeInsets.zero,
                              ),
                            ),
                            const PopupMenuItem(
                              value: 'sair',
                              child: ListTile(
                                leading: Icon(Icons.logout_outlined),
                                title: Text('Sair'),
                                contentPadding: EdgeInsets.zero,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                );

                if (welcomeBelow) {
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: brand),
                            actions,
                          ],
                        ),
                        const SizedBox(height: 12),
                        welcomeBlock,
                      ],
                    ),
                  );
                }

                return Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        flex: 5,
                        child: brand,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 6,
                        child: welcomeBlock,
                      ),
                      actions,
                    ],
                  ),
                );
              },
            ),
            if (exibirFaixaAvisos)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  border: Border(
                    top: BorderSide(
                      color:
                          PedidoCertoTheme.borderGray.withValues(alpha: 0.45),
                    ),
                  ),
                ),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      if (isAdminGlobal)
                        _PortalHeaderAvisoChip(
                          icon: Icons.verified_user_outlined,
                          label:
                              'Perfil administrador: todos os módulos liberados.',
                          backgroundColor: PedidoCertoTheme.brandNavy
                              .withValues(alpha: 0.07),
                          borderColor: PedidoCertoTheme.brandNavy
                              .withValues(alpha: 0.18),
                          foregroundColor: const Color(0xFF1E3A5F),
                        ),
                      if (pendentesAprovacao > 0 && exibirChipFila) ...[
                        if (isAdminGlobal) const SizedBox(width: 8),
                        _PortalHeaderFilaChip(
                          total: pendentesAprovacao,
                          onVerFila: onVerFila,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            Container(
              height: 1,
              color: PedidoCertoTheme.borderGray.withValues(alpha: 0.55),
            ),
          ],
        ),
      ),
    );
  }
}

class _PortalHeaderAvisoChip extends StatelessWidget {
  const _PortalHeaderAvisoChip({
    required this.icon,
    required this.label,
    required this.backgroundColor,
    required this.borderColor,
    required this.foregroundColor,
  });

  final IconData icon;
  final String label;
  final Color backgroundColor;
  final Color borderColor;
  final Color foregroundColor;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Icon(icon, size: 20, color: PedidoCertoTheme.brandNavy),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: foregroundColor,
                        fontWeight: FontWeight.w600,
                        height: 1.3,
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

class _PortalHeaderFilaChip extends StatelessWidget {
  const _PortalHeaderFilaChip({
    required this.total,
    required this.onVerFila,
  });

  final int total;
  final VoidCallback onVerFila;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final msg = total == 1
        ? '1 solicitação aguardando análise'
        : '$total solicitações aguardando análise';
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFFFFF7ED),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.orange.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.notifications_active_outlined,
              color: Colors.orange.shade800,
              size: 20,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                msg,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: const Color(0xFF9A3412),
                  fontWeight: FontWeight.w700,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            TextButton(
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: onVerFila,
              child: const Text('Ver fila'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Convite PWA (mobile) e registro Web Push (mobile e desktop).
class _PortalPushModulosCard extends StatelessWidget {
  const _PortalPushModulosCard({
    required this.notificacoesConcedidas,
    required this.modulosHabilitados,
    required this.onToggle,
  });

  final bool notificacoesConcedidas;
  final Set<String> modulosHabilitados;
  final void Function(String moduloId, bool habilitar) onToggle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFCBD5E1)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.tune_rounded,
                    color: Colors.blue.shade800, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Notificações por módulo',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF0F172A),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              notificacoesConcedidas
                  ? 'Defina de quais módulos deseja receber avisos de solicitação '
                      'e aprovação neste aparelho.'
                  : 'Ative os alertas no cartão acima; em seguida você poderá '
                      'escolher os módulos.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: const Color(0xFF64748B),
                height: 1.35,
              ),
            ),
            const SizedBox(height: 8),
            for (final id in ModuloSistema.todosModulosPortal)
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                dense: true,
                value: modulosHabilitados.contains(id),
                onChanged: notificacoesConcedidas
                    ? (v) => onToggle(id, v)
                    : null,
                title: Text(ModuloSistema.titulo(id)),
                subtitle: Text(
                  ModuloSistema.subtitulo(id),
                  style: const TextStyle(fontSize: 11),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PortalPwaCallout extends StatelessWidget {
  const _PortalPwaCallout({
    required this.offerInstall,
    required this.installed,
    this.deviceLabel,
    required this.notifPermission,
    required this.title,
    required this.description,
    required this.onInstall,
    required this.onNotifications,
  });

  final bool offerInstall;
  final bool installed;
  final String? deviceLabel;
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
            if ((deviceLabel ?? '').isNotEmpty) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(Icons.smartphone_outlined,
                      size: 16, color: Colors.blue.shade900),
                  const SizedBox(width: 6),
                  Text(
                    'Dispositivo: $deviceLabel',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: const Color(0xFF0C4A6E),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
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

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../modules/notificacoes/repositories/web_push_subscription_repository.dart';
import '../modules/sistema/modulo_sistema.dart';
import '../modules/usuarios/models/usuario_model.dart';
import '../modules/usuarios/repositories/usuario_repository.dart';
import '../services/pwa_portal/pwa_portal_support.dart';
import '../services/web_push/web_push_browser.dart';
import '../services/web_push/web_push_vapid_public_key.dart';
import 'portal_notificacoes_web_widgets.dart';

/// PWA, alertas do navegador e preferências de notificação por módulo (apenas web).
class MeusDadosNotificacoesWebSection extends StatefulWidget {
  const MeusDadosNotificacoesWebSection({
    super.key,
    required this.usuario,
    this.onPerfilAtualizado,
  });

  final UsuarioModel? usuario;
  final VoidCallback? onPerfilAtualizado;

  @override
  State<MeusDadosNotificacoesWebSection> createState() =>
      _MeusDadosNotificacoesWebSectionState();
}

class _MeusDadosNotificacoesWebSectionState
    extends State<MeusDadosNotificacoesWebSection> {
  final _repo = UsuarioRepository();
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
  }

  @override
  void didUpdateWidget(covariant MeusDadosNotificacoesWebSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.usuario?.id != oldWidget.usuario?.id) {
      _syncPushModulosNotificacaoFromUsuario();
    } else if (!_mesmoPushPrefs(
      widget.usuario?.pushNotificationModulos,
      oldWidget.usuario?.pushNotificationModulos,
    )) {
      _syncPushModulosNotificacaoFromUsuario();
    }
  }

  void _syncPushModulosNotificacaoFromUsuario() {
    final u = widget.usuario;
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
    final u = widget.usuario;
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
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Não foi possível salvar preferências de notificação: $e'),
          ),
        );
        _syncPushModulosNotificacaoFromUsuario();
        setState(() {});
      }
    }
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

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
          'Instalação solicitada. Confirme na janela do navegador.',
        );
      } else {
        _snack(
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
      _snack('Este navegador não suporta notificações na web.');
      return;
    }
    if (r == 'granted') {
      if (kIsWeb) {
        final vapidPublicKey = (await resolveWebPushVapidPublicKey()).trim();
        if (!context.mounted) return;
        if (vapidPublicKey.isEmpty) {
          _snack(
            'Defina WEB_PUSH_VAPID_PUBLIC_KEY na Vercel (ou --dart-define no build) '
            'e os secrets VAPID na função «web-push-notify» do Supabase.',
          );
        } else {
          final sub = await WebPushBrowser.instance
              .subscribe(vapidPublicKey);
          if (!context.mounted) return;
          if (sub == null) {
            _snack(
              'Não foi possível registrar alertas push. Use HTTPS, mantenha o '
              'site na mesma origem e tente de novo.',
            );
          } else {
            try {
              await WebPushSubscriptionRepository()
                  .upsertCurrentUserSubscription(subscription: sub);
              if (!context.mounted) return;
              _snack(
                'Alertas ativados. Ajuste abaixo quais módulos podem enviar '
                'notificações neste aparelho.',
              );
            } catch (e) {
              if (!context.mounted) return;
              _snack(
                'Permissão ok, mas falhou ao salvar a inscrição: $e',
              );
            }
          }
        }
      }
    } else if (r == 'denied') {
      _snack(
        'Permissão negada. Altere nas configurações do navegador ou do sistema, '
        'se quiser ativar depois.',
      );
    } else {
      _snack('Permissão ainda não concedida.');
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (!kIsWeb) return const SizedBox.shrink();
    if (widget.usuario?.id == null) return const SizedBox.shrink();

    final p = PwaPortalSupport.instance;
    final mobile = p.likelyMobileBrowser;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_exibirChamadaPortalWeb()) ...[
          Builder(
            builder: (ctx) {
              final dev = p.mobileDeviceLabel;
              return PortalPwaCallout(
                offerInstall: mobile,
                installed: p.isInstalled,
                deviceLabel: dev,
                notifPermission: p.notificationPermissionLabel,
                title: mobile
                    ? 'App e notificações'
                    : 'Alertas no navegador',
                description: mobile
                    ? 'Instale o portal na tela inicial e permita alertas para '
                        'receber avisos como em um aplicativo nativo.'
                    : 'Ative os alertas para ser notificado quando alguém solicitar '
                        'acesso a um módulo ou quando o seu pedido for aprovado.',
                onInstall: () => _onPwaInstall(ctx),
                onNotifications: () => _onPwaNotifications(ctx),
              );
            },
          ),
          const SizedBox(height: 12),
        ],
        PortalPushModulosCard(
          notificacoesConcedidas: p.notificationPermissionLabel == 'granted',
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
      ],
    );
  }
}

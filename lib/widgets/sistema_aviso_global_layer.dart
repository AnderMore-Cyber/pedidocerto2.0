import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../app_navigator.dart';
import '../modules/sistema/models/sistema_mensagem_global_model.dart';
import '../modules/sistema/repositories/sistema_mensagem_global_repository.dart';
import '../services/sistema_aviso_global_prefs.dart';

/// Busca o comunicado global e abre um modal central após autenticação.
class SistemaAvisoGlobalLayer extends StatefulWidget {
  const SistemaAvisoGlobalLayer({super.key});

  @override
  State<SistemaAvisoGlobalLayer> createState() =>
      _SistemaAvisoGlobalLayerState();
}

class _SistemaAvisoGlobalLayerState extends State<SistemaAvisoGlobalLayer>
    with WidgetsBindingObserver {
  final _repo = SistemaMensagemGlobalRepository();
  StreamSubscription<AuthState>? _authSub;
  Timer? _poll;
  String? _dispensada; // revisão já vista (mesmo token que [_tokenRevisao])
  bool _dialogAberto = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _iniciar());
    _authSub =
        Supabase.instance.client.auth.onAuthStateChange.listen((_) => _verificar());
    _poll = Timer.periodic(const Duration(minutes: 4), (_) => _verificar());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _authSub?.cancel();
    _poll?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _verificar();
    }
  }

  Future<void> _iniciar() async {
    _dispensada = await SistemaAvisoGlobalPrefs.carregarUltimaRevisaoDispensada();
    await _verificar();
  }

  /// Identificador estável da revisão publicada (alinha ao instante salvo no banco).
  static String _tokenRevisao(SistemaMensagemGlobalModel m) =>
      m.updatedAt.toUtc().millisecondsSinceEpoch.toString();

  bool _deveMostrarParaSessaoAtual(SistemaMensagemGlobalModel row) {
    if (!row.deveExibirAviso) return false;
    final uid = Supabase.instance.client.auth.currentUser?.id;
    if (uid == null || uid.isEmpty) return false;
    final u = uid.toLowerCase();
    if (row.escopoTodos) return true;
    return row.destinatariosIds
        .any((id) => id.toLowerCase() == u);
  }

  Future<void> _verificar() async {
    if (!mounted || _dialogAberto) return;
    if (Supabase.instance.client.auth.currentUser == null) return;
    try {
      final row = await _repo.buscarAtual();
      if (row == null || !_deveMostrarParaSessaoAtual(row)) return;
      final token = _tokenRevisao(row);
      if (_dispensada == token) return;
      await _abrirDialog(row, token);
    } catch (_) {
      // Rede / RLS: não bloquear o app
    }
  }

  Future<void> _abrirDialog(SistemaMensagemGlobalModel row, String token) async {
    final ctx = pedidoCertoNavigatorKey.currentContext;
    if (ctx == null || !ctx.mounted) return;
    _dialogAberto = true;
    final titulo = row.titulo?.trim();
    await showDialog<void>(
      context: ctx,
      barrierDismissible: false,
      barrierColor: Colors.black54,
      builder: (c) {
        return Dialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480, maxHeight: 560),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 20, 22, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(Icons.campaign_outlined,
                          color: Theme.of(c).colorScheme.primary, size: 28),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          titulo != null && titulo.isNotEmpty
                              ? titulo
                              : 'Comunicado do sistema',
                          style: Theme.of(c).textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 360),
                    child: SingleChildScrollView(
                      child: SelectableText(
                        row.corpo.trim(),
                        style: Theme.of(c).textTheme.bodyLarge?.copyWith(
                              height: 1.45,
                            ),
                      ),
                    ),
                  ),
                  if (kIsWeb) ...[
                    const SizedBox(height: 12),
                    Text(
                      'Dica: após atualizações do sistema, use Ctrl+F5 '
                      '(Windows/Linux) ou Cmd+Shift+R (Mac) para recarregar sem cache.',
                      style: Theme.of(c).textTheme.bodySmall?.copyWith(
                            color: Theme.of(c).colorScheme.onSurfaceVariant,
                            height: 1.35,
                          ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed: () async {
                      await SistemaAvisoGlobalPrefs.registrarDispensa(token);
                      if (mounted) {
                        setState(() => _dispensada = token);
                      }
                      if (c.mounted) Navigator.of(c).pop();
                    },
                    child: const Text('Entendi'),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
    _dialogAberto = false;
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

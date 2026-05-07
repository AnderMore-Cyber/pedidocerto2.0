import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/liminares/data/liminares_mock_repository.dart';
import '../../features/liminares/data/liminares_repository.dart';
import '../../features/liminares/data/liminares_supabase_repository.dart';
import '../../features/liminares/data/sis_liminar_suporte_chat_repository.dart';
import '../../features/liminares/presentation/sis_liminar_shell.dart';
import '../../modules/sistema/modulo_sistema.dart';
import '../../services/offline/connectivity_listenable.dart';
import '../../modules/usuarios/models/usuario_model.dart';
import '../../theme/pedido_certo_theme.dart';

/// Entrada do módulo Gestão Jurídica SES-MT — SisLiminar (acompanhamento de liminares).
class GestaoJuridicaSesScreen extends StatefulWidget {
  const GestaoJuridicaSesScreen({
    super.key,
    required this.onVoltarAoPortal,
    this.usuarioLogado,
    this.onAbrirAdmin,
  });

  final VoidCallback onVoltarAoPortal;
  final UsuarioModel? usuarioLogado;
  final VoidCallback? onAbrirAdmin;

  @override
  State<GestaoJuridicaSesScreen> createState() => _GestaoJuridicaSesScreenState();
}

class _GestaoJuridicaSesScreenState extends State<GestaoJuridicaSesScreen> {
  LiminaresRepository? _repo;
  bool _carregando = true;
  bool _recarregandoSupabase = false;
  StreamSubscription<AuthState>? _authSub;
  int _autoRetrySupabase = 0;
  final SisLiminarSuporteChatRepositoryMemory _suporteChat =
      SisLiminarSuporteChatRepositoryMemory();

  void _onConnectivityForSync() {
    if (!pedidoCertoOnline.value) return;
    final r = _repo;
    if (r != null) unawaited(r.syncPendingOfflineOperations());
  }

  void _ouvirAuthParaRecarregar() {
    _authSub?.cancel();
    _authSub =
        Supabase.instance.client.auth.onAuthStateChange.listen((data) {
      final ev = data.event;
      if (ev != AuthChangeEvent.signedIn &&
          ev != AuthChangeEvent.tokenRefreshed &&
          ev != AuthChangeEvent.userUpdated) {
        return;
      }
      if (!mounted) return;
      if (_repo is! LiminaresMockRepository) return;
      unawaited(_recarregarRepoSupabase(silencioso: true));
    });
  }

  /// Após cair no mock, sessão JWT pode restaurar milissegundos depois — tenta de novo poucas vezes.
  Future<void> _agendarAutoRetrySupabase() async {
    if (_autoRetrySupabase >= 4) return;
    _autoRetrySupabase++;
    await Future<void>.delayed(
      Duration(milliseconds: 350 + 250 * _autoRetrySupabase),
    );
    if (!mounted || _repo is! LiminaresMockRepository) return;
    await _recarregarRepoSupabase(silencioso: true);
    if (mounted && _repo is LiminaresMockRepository) {
      await _agendarAutoRetrySupabase();
    }
  }

  Future<void> _recarregarRepoSupabase({bool silencioso = false}) async {
    if (_recarregandoSupabase) return;
    if (!mounted) return;
    setState(() => _recarregandoSupabase = true);
    void onDataChanged() {
      if (mounted) setState(() {});
    }
    LiminaresRepository? criadoMasNaoSubstituido;
    try {
      final r = LiminaresSupabaseRepository(onChanged: onDataChanged);
      criadoMasNaoSubstituido = r;
      await r.init();
      if (!mounted) {
        r.teardownRealtime();
        setState(() => _recarregandoSupabase = false);
        return;
      }
      _repo?.teardownRealtime();
      setState(() {
        _repo = r;
        _recarregandoSupabase = false;
      });
      criadoMasNaoSubstituido = null;
      unawaited(r.syncPendingOfflineOperations());
      if (!silencioso && mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: Text(
              'Conectado ao Supabase — ${r.all.length} liminar(es) carregada(s).',
            ),
          ),
        );
      }
    } catch (e, st) {
      criadoMasNaoSubstituido?.teardownRealtime();
      debugPrint(
        'SisLiminar: nova tentativa Supabase falhou — $e',
      );
      debugPrint('$st');
      if (!mounted) return;
      setState(() => _recarregandoSupabase = false);
      if (!silencioso && mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: Text(
              'Ainda não foi possível ler o Supabase: $e',
            ),
          ),
        );
      }
    }
  }

  @override
  void initState() {
    super.initState();
    ensurePedidoCertoConnectivityHooked();
    pedidoCertoOnline.addListener(_onConnectivityForSync);
    _ouvirAuthParaRecarregar();
    _bootstrapRepo();
  }

  @override
  void dispose() {
    _repo?.teardownRealtime();
    pedidoCertoOnline.removeListener(_onConnectivityForSync);
    _authSub?.cancel();
    super.dispose();
  }

  Future<void> _bootstrapRepo() async {
    void onDataChanged() {
      if (mounted) setState(() {});
    }

    LiminaresRepository? supabaseTentativa;
    try {
      final r = LiminaresSupabaseRepository(onChanged: onDataChanged);
      supabaseTentativa = r;
      await r.init();
      if (!mounted) {
        r.teardownRealtime();
        return;
      }
      setState(() {
        _repo = r;
        _carregando = false;
      });
      supabaseTentativa = null;
      unawaited(r.syncPendingOfflineOperations());
    } catch (e, st) {
      supabaseTentativa?.teardownRealtime();
      debugPrint(
        'SisLiminar: não foi possível carregar liminares do Supabase — '
        'usando conjunto fixo de demonstração (~18 registros). Erro: $e',
      );
      debugPrint('$st');
      final r = LiminaresMockRepository(onChanged: onDataChanged);
      await r.init();
      if (!mounted) return;
      setState(() {
        _repo = r;
        _carregando = false;
      });
      unawaited(r.syncPendingOfflineOperations());
      unawaited(_agendarAutoRetrySupabase());
    }
  }

  bool get _temAcesso {
    final u = widget.usuarioLogado;
    if (u == null) return false;
    return u.temAcessoModulo(ModuloSistema.juridicaSes);
  }

  @override
  Widget build(BuildContext context) {
    final titulo = ModuloSistema.titulo(ModuloSistema.juridicaSes);

    if (!_temAcesso) {
      return Scaffold(
        backgroundColor: const Color(0xFFF0F4F8),
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: widget.onVoltarAoPortal,
            tooltip: 'Portal de módulos',
          ),
          title: Text(titulo),
          backgroundColor: PedidoCertoTheme.white,
          foregroundColor: const Color(0xFF1F2937),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Você não tem acesso a este módulo. Solicite em Meus dados e aguarde a aprovação.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: Colors.grey.shade800, height: 1.4),
            ),
          ),
        ),
      );
    }

    if (_carregando || _repo == null) {
      return Scaffold(
        backgroundColor: const Color(0xFFF0F4F8),
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: widget.onVoltarAoPortal,
            tooltip: 'Portal de módulos',
          ),
          title: Text(titulo),
          backgroundColor: PedidoCertoTheme.white,
          foregroundColor: const Color(0xFF1F2937),
        ),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final mock = _repo!.usaDadosDemonstracaoLocal;

    return SisLiminarShell(
      usuarioLogado: widget.usuarioLogado,
      repo: _repo!,
      suporteChatRepository: _suporteChat,
      onVoltarAoPortal: widget.onVoltarAoPortal,
      onAbrirAdmin: widget.onAbrirAdmin,
      recarregandoSupabase: _recarregandoSupabase,
      onTentarRecarregarSupabase:
          mock ? () => _recarregarRepoSupabase(silencioso: false) : null,
    );
  }
}

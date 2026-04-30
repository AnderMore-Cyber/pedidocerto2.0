import 'dart:async';

import 'package:flutter/material.dart';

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
  final SisLiminarSuporteChatRepositoryMemory _suporteChat =
      SisLiminarSuporteChatRepositoryMemory();

  void _onConnectivityForSync() {
    if (!pedidoCertoOnline.value) return;
    final r = _repo;
    if (r != null) unawaited(r.syncPendingOfflineOperations());
  }

  @override
  void initState() {
    super.initState();
    ensurePedidoCertoConnectivityHooked();
    pedidoCertoOnline.addListener(_onConnectivityForSync);
    _bootstrapRepo();
  }

  @override
  void dispose() {
    pedidoCertoOnline.removeListener(_onConnectivityForSync);
    super.dispose();
  }

  Future<void> _bootstrapRepo() async {
    void onDataChanged() {
      if (mounted) setState(() {});
    }

    try {
      final r = LiminaresSupabaseRepository(onChanged: onDataChanged);
      await r.init();
      if (!mounted) return;
      setState(() {
        _repo = r;
        _carregando = false;
      });
      unawaited(r.syncPendingOfflineOperations());
    } catch (_) {
      final r = LiminaresMockRepository(onChanged: onDataChanged);
      await r.init();
      if (!mounted) return;
      setState(() {
        _repo = r;
        _carregando = false;
      });
      unawaited(r.syncPendingOfflineOperations());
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

    return SisLiminarShell(
      usuarioLogado: widget.usuarioLogado,
      repo: _repo!,
      suporteChatRepository: _suporteChat,
      onVoltarAoPortal: widget.onVoltarAoPortal,
      onAbrirAdmin: widget.onAbrirAdmin,
    );
  }
}

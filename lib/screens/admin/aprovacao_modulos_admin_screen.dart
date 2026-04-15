import 'package:flutter/material.dart';

import '../../modules/sistema/modulo_sistema.dart';
import '../../modules/usuarios/models/usuario_model.dart';
import '../../modules/usuarios/repositories/usuario_repository.dart';
import '../../theme/pedido_certo_theme.dart';
import '../../widgets/constrained_content.dart';

/// Aprovação de pedidos de adesão a um módulo do portal (SES-MT ou Macro Sigma-H — este último só para administrador global).
class AprovacaoModulosAdminScreen extends StatefulWidget {
  const AprovacaoModulosAdminScreen({
    super.key,
    required this.moduloId,
    this.usuarioLogado,
    this.onConcluido,
  });

  final String moduloId;
  final UsuarioModel? usuarioLogado;
  final VoidCallback? onConcluido;

  @override
  State<AprovacaoModulosAdminScreen> createState() =>
      _AprovacaoModulosAdminScreenState();
}

class _AprovacaoModulosAdminScreenState
    extends State<AprovacaoModulosAdminScreen> {
  final _repo = UsuarioRepository();
  List<UsuarioModel> _pendentes = [];
  bool _carregando = true;
  String? _erro;
  final Set<String> _processando = {};

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      final lista = await _repo.getUsuariosPendentesModulo(widget.moduloId);
      if (mounted) {
        setState(() {
          _pendentes = lista;
          _carregando = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _erro = e.toString();
          _carregando = false;
        });
      }
    }
  }

  Future<void> _aprovar(UsuarioModel u) async {
    if (u.id == null) return;
    setState(() => _processando.add(u.id!));
    try {
      await _repo.aprovarAcessoModulo(usuario: u, moduloId: widget.moduloId);
      if (mounted) {
        widget.onConcluido?.call();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Acesso a ${ModuloSistema.titulo(widget.moduloId)} liberado para ${u.nome}.'),
          ),
        );
        await _carregar();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted && u.id != null) {
        setState(() => _processando.remove(u.id!));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final titulo = ModuloSistema.titulo(widget.moduloId);
    final u = widget.usuarioLogado;
    final ehAdmin = (u?.isAdministrador ?? false) ||
        (u?.ehAdministradorModulo(widget.moduloId) ?? false);

    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text('Aprovações — $titulo'),
        backgroundColor: PedidoCertoTheme.white,
        foregroundColor: const Color(0xFF1F2937),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _carregando ? null : _carregar,
          ),
        ],
      ),
      body: !ehAdmin
          ? Center(
              child: ConstrainedContent(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'Apenas administradores deste módulo podem aprovar solicitações.',
                    style: Theme.of(context).textTheme.bodyLarge,
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            )
          : ConstrainedContent(
              child: _carregando
                  ? const Center(child: CircularProgressIndicator())
                  : _erro != null
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: SelectableText(_erro!),
                          ),
                        )
                      : _pendentes.isEmpty
                          ? Center(
                              child: Text(
                                'Nenhuma solicitação pendente para este módulo.',
                                style: Theme.of(context).textTheme.bodyLarge,
                              ),
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.all(20),
                              itemCount: _pendentes.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 8),
                              itemBuilder: (context, i) {
                                final u = _pendentes[i];
                                final id = u.id!;
                                final busy = _processando.contains(id);
                                return Card(
                                  child: ListTile(
                                    title: Text(u.nome),
                                    subtitle: Text(u.email ?? '—'),
                                    trailing: FilledButton(
                                      onPressed: busy
                                          ? null
                                          : () => _aprovar(u),
                                      child: busy
                                          ? const SizedBox(
                                              width: 22,
                                              height: 22,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                              ),
                                            )
                                          : const Text('Aprovar acesso'),
                                    ),
                                  ),
                                );
                              },
                            ),
            ),
    );
  }
}

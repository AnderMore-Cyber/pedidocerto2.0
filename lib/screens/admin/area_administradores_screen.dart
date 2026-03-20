import 'package:flutter/material.dart';

import '../../modules/usuarios/repositories/ultimos_acessos_repository.dart';
import '../../theme/pedido_certo_theme.dart';
import '../../widgets/constrained_content.dart';
import '../../widgets/ultimos_usuarios_widget.dart';

/// Hub central: todas as funções de administrador (menu lateral só aponta para cá).
class AreaAdministradoresScreen extends StatefulWidget {
  const AreaAdministradoresScreen({
    super.key,
    required this.onBack,
    required this.onAbrirFuncao,
  });

  final VoidCallback onBack;
  final void Function(String routeId) onAbrirFuncao;

  @override
  State<AreaAdministradoresScreen> createState() =>
      _AreaAdministradoresScreenState();
}

class _AreaAdministradoresScreenState extends State<AreaAdministradoresScreen> {
  final _ultimosAcessosRepo = UltimosAcessosRepository();
  List<String>? _ultimosAcessos;
  bool _ultimosAcessosLoading = true;

  @override
  void initState() {
    super.initState();
    _carregarUltimosAcessos();
  }

  Future<void> _carregarUltimosAcessos() async {
    setState(() => _ultimosAcessosLoading = true);
    try {
      final list = await _ultimosAcessosRepo.getUltimosAcessos(limit: 10);
      if (mounted) {
        setState(() {
          _ultimosAcessos = list;
          _ultimosAcessosLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _ultimosAcessosLoading = false);
    }
  }

  static const _gestao = <_AdminTileData>[
    _AdminTileData(
      id: 'usuarios',
      titulo: 'Usuários do sistema',
      subtitulo: 'Listagem, filtros, aprovação e perfis',
      icon: Icons.people_outline,
    ),
    _AdminTileData(
      id: 'duplicados',
      titulo: 'Usuários duplicados',
      subtitulo: 'Identificar e tratar cadastros duplicados',
      icon: Icons.group_remove_outlined,
    ),
    _AdminTileData(
      id: 'gabinete-unidades',
      titulo: 'Unidades do Gabinete',
      subtitulo: 'Gestão Hospitalar — unidades vinculadas',
      icon: Icons.business_center_outlined,
    ),
    _AdminTileData(
      id: 'permissoes',
      titulo: 'Permissões dos usuários',
      subtitulo: 'Módulos e acessos por usuário',
      icon: Icons.security_outlined,
    ),
    _AdminTileData(
      id: 'logs',
      titulo: 'Trilha de auditoria',
      subtitulo: 'Registros de alterações no sistema',
      icon: Icons.history,
    ),
    _AdminTileData(
      id: 'cnes-xlsx',
      titulo: 'Atualização dados do CNES em XLSX',
      subtitulo: 'Enviar arquivo .XLSX para sobrescrever tabelas CNES no banco',
      icon: Icons.table_chart_outlined,
    ),
  ];

  static const _apis = <_AdminTileData>[
    _AdminTileData(
      id: 'api-usuarios',
      titulo: 'API de usuários (leitura)',
      subtitulo: 'Documentação e teste do endpoint',
      icon: Icons.api_outlined,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: widget.onBack,
          tooltip: 'Voltar',
        ),
        title: const Text('Área de Administradores'),
        backgroundColor: PedidoCertoTheme.white,
        foregroundColor: const Color(0xFF1F2937),
      ),
      body: ConstrainedContent(
        maxWidth: 900,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LayoutBuilder(
                builder: (context, c) {
                  if (c.maxWidth >= 640) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 1,
                          child: UltimosUsuariosWidget(
                            ultimosAcessos: _ultimosAcessos,
                            loading: _ultimosAcessosLoading,
                          ),
                        ),
                        const SizedBox(width: 24),
                        Expanded(
                          flex: 1,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _introText(context),
                              const SizedBox(height: 24),
                              _secao(context, 'Gestão e segurança', _gestao),
                              const SizedBox(height: 28),
                              _secao(context, 'APIs e integrações', _apis),
                            ],
                          ),
                        ),
                      ],
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      UltimosUsuariosWidget(
                        ultimosAcessos: _ultimosAcessos,
                        loading: _ultimosAcessosLoading,
                      ),
                      const SizedBox(height: 24),
                      _introText(context),
                      const SizedBox(height: 24),
                      _secao(context, 'Gestão e segurança', _gestao),
                      const SizedBox(height: 28),
                      _secao(context, 'APIs e integrações', _apis),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _introText(BuildContext context) {
    return Text(
      'Escolha uma função abaixo. Novas integrações e APIs podem ser adicionadas na seção APIs.',
      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: Colors.grey.shade700,
          ),
    );
  }

  Widget _secao(
      BuildContext context, String titulo, List<_AdminTileData> itens) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          titulo,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: PedidoCertoTheme.primaryBlue,
                letterSpacing: 0.3,
              ),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, c) {
            final w = c.maxWidth;
            final cols = w >= 720 ? 2 : 1;
            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: cols,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: cols == 2 ? 2.4 : 2.2,
              ),
              itemCount: itens.length,
              itemBuilder: (context, i) {
                final t = itens[i];
                return Material(
                  color: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: Colors.grey.shade300),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => widget.onAbrirFuncao(t.id),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 12),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: PedidoCertoTheme.primaryBlue
                                  .withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(t.icon,
                                color: PedidoCertoTheme.primaryBlue, size: 26),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  t.titulo,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 15,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  t.subtitulo,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey.shade600,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          Icon(Icons.chevron_right,
                              color: Colors.grey.shade400),
                        ],
                      ),
                    ),
                  ),
                );
              },
            );
          },
        ),
      ],
    );
  }
}

class _AdminTileData {
  const _AdminTileData({
    required this.id,
    required this.titulo,
    required this.subtitulo,
    required this.icon,
  });

  final String id;
  final String titulo;
  final String subtitulo;
  final IconData icon;
}

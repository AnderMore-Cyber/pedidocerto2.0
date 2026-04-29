import 'package:flutter/material.dart';

import '../../modules/sistema/modulo_sistema.dart';
import '../../modules/usuarios/models/usuario_model.dart';
import '../../theme/pedido_certo_theme.dart';
import '../../widgets/constrained_content.dart';
import 'ses_layout/ses_projetos_shell.dart';
import 'ses_layout/ses_projetos_suprime_snackbar_messenger.dart';

/// Entrada do módulo SES-MT de projetos: shell principal (Painel, Cadastro,
/// Lista, Árvore, Times, …).
///
/// **Acesso:** perfil em [UsuarioModel] — o usuário precisa de `projetos_ses` em
/// [UsuarioModel.modulosLiberados] (concedido após aprovação em **Administração**)
/// ou ser administrador global. Pedidos ficam em [UsuarioModel.modulosSolicitados]
/// (solicitação em **Meus dados**).
class GestaoProjetosSesScreen extends StatelessWidget {
  const GestaoProjetosSesScreen({
    super.key,
    required this.onVoltarAoPortal,
    this.usuarioLogado,
    this.onAbrirAdmin,
  });

  final VoidCallback onVoltarAoPortal;
  final UsuarioModel? usuarioLogado;
  final VoidCallback? onAbrirAdmin;

  bool get _podeEquipes {
    final u = usuarioLogado;
    if (u == null) return false;
    if (u.isAdministrador) return true;
    return u.ehAdministradorModulo(ModuloSistema.projetosSes);
  }

  bool get _temAcessoAoModulo {
    final u = usuarioLogado;
    if (u == null) return false;
    return u.temAcessoModulo(ModuloSistema.projetosSes);
  }

  @override
  Widget build(BuildContext context) {
    final tituloModulo = ModuloSistema.titulo(ModuloSistema.projetosSes);

    if (!_temAcessoAoModulo) {
      return SesProjetosSuprimeSnackbarsMessenger(
        child: Scaffold(
        backgroundColor: const Color(0xFFF0F4F8),
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: onVoltarAoPortal,
            tooltip: 'Portal de módulos',
          ),
          title: Text(tituloModulo),
          backgroundColor: PedidoCertoTheme.white,
          foregroundColor: const Color(0xFF1F2937),
        ),
        body: Center(
          child: ConstrainedContent(
            maxWidth: 420,
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Você não tem acesso a este módulo. Solicite em Meus dados e aguarde '
                'a aprovação de um administrador do Gerenciamento de Projetos.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: Colors.grey.shade800,
                      height: 1.4,
                    ),
              ),
            ),
          ),
        ),
      ),
    );
    }

    return SesProjetosSuprimeSnackbarsMessenger(
      child: SesProjetosShell(
      usuarioLogado: usuarioLogado,
      onVoltarPortal: onVoltarAoPortal,
      onAbrirAdmin: onAbrirAdmin,
      podeGerirEquipes: _podeEquipes,
      ),
    );
  }
}

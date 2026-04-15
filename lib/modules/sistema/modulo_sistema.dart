import 'package:flutter/material.dart';

/// Identificadores dos blocos do portal (Macro Sigma-H + módulos SES-MT).
abstract final class ModuloSistema {
  static const String sigmaH = 'sigma_h';
  static const String projetosSes = 'projetos_ses';
  static const String juridicaSes = 'juridica_ses';
  static const String pessoasSes = 'pessoas_ses';

  /// Módulos que o usuário pode solicitar no portal / «Meus dados» (Macro Sigma-H + SES-MT).
  static const List<String> modulosSolicitaveisCadastro = [
    sigmaH,
    projetosSes,
    juridicaSes,
    pessoasSes,
  ];

  /// Blocos exibidos no portal (ordem fixa).
  static const List<String> todosModulosPortal = [
    sigmaH,
    projetosSes,
    juridicaSes,
    pessoasSes,
  ];

  static String titulo(String id) {
    switch (id) {
      case sigmaH:
        return 'Macro Sigma-H';
      case projetosSes:
        return 'Gerenciamento de Projetos';
      case juridicaSes:
        return 'Gestão Jurídica';
      case pessoasSes:
        return 'Gestão de Pessoas';
      default:
        return id;
    }
  }

  static String subtitulo(String id) {
    switch (id) {
      case sigmaH:
        return 'Painel hospitalar, unidades, atas e integrações atuais';
      case projetosSes:
        return 'Secretaria de Saúde de Mato Grosso';
      case juridicaSes:
        return 'Secretaria de Saúde de Mato Grosso';
      case pessoasSes:
        return 'Secretaria de Saúde de Mato Grosso — equipe e indicadores';
      default:
        return '';
    }
  }

  static IconData icone(String id) {
    switch (id) {
      case sigmaH:
        return Icons.hub_outlined;
      case projetosSes:
        return Icons.folder_special_outlined;
      case juridicaSes:
        return Icons.gavel_outlined;
      case pessoasSes:
        return Icons.groups_outlined;
      default:
        return Icons.widgets_outlined;
    }
  }
}

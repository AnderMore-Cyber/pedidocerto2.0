import 'package:flutter/material.dart';

/// Identificadores dos blocos do portal (Macro Sigma-H + módulos SES-MT).
abstract final class ModuloSistema {
  static const String sigmaH = 'sigma_h';
  static const String projetosSes = 'projetos_ses';
  static const String juridicaSes = 'juridica_ses';
  static const String pessoasSes = 'pessoas_ses';
  static const String fluxoIsometrico = 'fluxo_isometrico';

  /// Módulos que o usuário pode solicitar no portal / «Meus dados» (Macro Sigma-H + SES-MT + fluxo).
  static const List<String> modulosSolicitaveisCadastro = [
    sigmaH,
    projetosSes,
    juridicaSes,
    pessoasSes,
    fluxoIsometrico,
  ];

  /// Blocos exibidos no portal (ordem fixa).
  static const List<String> todosModulosPortal = [
    sigmaH,
    projetosSes,
    juridicaSes,
    pessoasSes,
    fluxoIsometrico,
  ];

  /// Cartões na tela inicial do portal (módulos SES + ferramenta de fluxo isométrico).
  static const List<String> modulosCardInicioPortal = [
    sigmaH,
    projetosSes,
    juridicaSes,
    pessoasSes,
    fluxoIsometrico,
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
      case fluxoIsometrico:
        return 'Fluxo isométrico';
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
      case fluxoIsometrico:
        return 'Diagrama de processos, ligações Sim/Não e persistência no seu perfil';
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
      case fluxoIsometrico:
        return Icons.schema_outlined;
      default:
        return Icons.widgets_outlined;
    }
  }
}

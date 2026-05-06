import 'package:intl/intl.dart';

import 'models/portal_modulo_manutencao_model.dart';

/// Textos de UI para indisponibilidade de módulo no portal.
abstract final class PortalModuloManutencaoTexto {
  static String detalheCompleto(PortalModuloManutencaoModel m) {
    final b = StringBuffer(
      'Este módulo está em manutenção e não pode ser acessado no momento.',
    );
    final msg = m.mensagemOpcional?.trim();
    if (msg != null && msg.isNotEmpty) {
      b.write('\n\n');
      b.write(msg);
    }
    final p = m.previsaoOnlineEm;
    if (p != null) {
      b.write('\n\n');
      b.write('Previsão para ficar online: ');
      b.write(
        DateFormat("dd/MM/yyyy 'às' HH:mm", 'pt_BR').format(p.toLocal()),
      );
      b.write('.');
    }
    return b.toString();
  }

  static String linhaResumoCard(PortalModuloManutencaoModel m) {
    final p = m.previsaoOnlineEm;
    if (p != null) {
      return 'Em manutenção — previsão ${DateFormat('dd/MM/yyyy HH:mm', 'pt_BR').format(p.toLocal())}';
    }
    return 'Módulo em manutenção';
  }
}

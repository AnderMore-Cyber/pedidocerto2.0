import '../../../modules/usuarios/models/usuario_model.dart';
import '../domain/liminar_models.dart';
import '../domain/sis_liminar_perfil_operador.dart';
import '../domain/sis_liminar_simulacao_perfil.dart';
import '../domain/sis_liminar_visibilidade.dart';
import 'sis_liminar_perfil_operador_efetivo.dart';
import 'sis_liminar_simulacao_prefs.dart';

/// Acesso efetivo ao SisLiminar após aplicar perfil do servidor, convidado/alta gestão e simulação (admin).
class SisLiminarAcessoEfetivo {
  const SisLiminarAcessoEfetivo({
    required this.veTodasAsPastas,
    required this.pastasVinculoForcado,
    required this.perfilOperador,
    required this.somenteLeitura,
    required this.menuApenasDashboard,
    required this.simulacaoAtiva,
  });

  /// Quando `true`, atalhos e painéis usam todas as pastas (1–5).
  final bool veTodasAsPastas;

  /// Se não vazio e [veTodasAsPastas] é `false`, substitui o vínculo real (simulação assessor/responsável).
  final Set<int> pastasVinculoForcado;

  final SisLiminarPerfilOperador? perfilOperador;
  final bool somenteLeitura;
  final bool menuApenasDashboard;
  final SisLiminarSimulacaoPerfil simulacaoAtiva;

  Set<int> pastasVinculoUsuario(String? uid, List<LiminarSetor> setores) {
    if (veTodasAsPastas) return {};
    if (pastasVinculoForcado.isNotEmpty) return pastasVinculoForcado;
    return pastasVinculoDiretoUsuario(uid, setores);
  }

  static Future<SisLiminarAcessoEfetivo> resolver(UsuarioModel? usuario) async {
    final sim = await SisLiminarSimulacaoPrefs.getModo();
    final admin = usuario?.isAdministrador == true;

    if (!admin || sim == SisLiminarSimulacaoPerfil.nenhum) {
      final perfil = await SisLiminarPerfilOperadorEfetivo.paraUsuario(usuario);
      final conv = usuarioEhConvidadoSisLiminar(usuario);
      return SisLiminarAcessoEfetivo(
        veTodasAsPastas: usuarioVeTodasPastasSisLiminar(usuario),
        pastasVinculoForcado: const {},
        perfilOperador: perfil,
        somenteLeitura: conv,
        menuApenasDashboard: conv,
        simulacaoAtiva: SisLiminarSimulacaoPerfil.nenhum,
      );
    }

    switch (sim) {
      case SisLiminarSimulacaoPerfil.nenhum:
        final perfil = await SisLiminarPerfilOperadorEfetivo.paraUsuario(usuario);
        return SisLiminarAcessoEfetivo(
          veTodasAsPastas: usuarioVeTodasPastasSisLiminar(usuario),
          pastasVinculoForcado: const {},
          perfilOperador: perfil,
          somenteLeitura: false,
          menuApenasDashboard: false,
          simulacaoAtiva: SisLiminarSimulacaoPerfil.nenhum,
        );
      case SisLiminarSimulacaoPerfil.convidado:
        return SisLiminarAcessoEfetivo(
          veTodasAsPastas: false,
          pastasVinculoForcado: const {},
          perfilOperador: SisLiminarPerfilOperador.gestor,
          somenteLeitura: true,
          menuApenasDashboard: true,
          simulacaoAtiva: sim,
        );
      case SisLiminarSimulacaoPerfil.altaGestao:
      case SisLiminarSimulacaoPerfil.gerente:
        return SisLiminarAcessoEfetivo(
          veTodasAsPastas: true,
          pastasVinculoForcado: const {},
          perfilOperador: SisLiminarPerfilOperador.gestor,
          somenteLeitura: false,
          menuApenasDashboard: false,
          simulacaoAtiva: sim,
        );
      case SisLiminarSimulacaoPerfil.administrativo:
        return SisLiminarAcessoEfetivo(
          veTodasAsPastas: true,
          pastasVinculoForcado: const {},
          perfilOperador: SisLiminarPerfilOperador.administrativo,
          somenteLeitura: false,
          menuApenasDashboard: false,
          simulacaoAtiva: sim,
        );
      case SisLiminarSimulacaoPerfil.assessor:
        return SisLiminarAcessoEfetivo(
          veTodasAsPastas: false,
          pastasVinculoForcado: {1},
          perfilOperador: SisLiminarPerfilOperador.assessor,
          somenteLeitura: false,
          menuApenasDashboard: false,
          simulacaoAtiva: sim,
        );
      case SisLiminarSimulacaoPerfil.responsavelSetor:
        return SisLiminarAcessoEfetivo(
          veTodasAsPastas: false,
          pastasVinculoForcado: {1},
          perfilOperador: SisLiminarPerfilOperador.responsavelSetor,
          somenteLeitura: false,
          menuApenasDashboard: false,
          simulacaoAtiva: sim,
        );
    }
  }
}

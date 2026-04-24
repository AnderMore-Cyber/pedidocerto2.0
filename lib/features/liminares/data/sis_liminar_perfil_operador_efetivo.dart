import '../../../modules/usuarios/models/usuario_model.dart';
import '../domain/sis_liminar_perfil_operador.dart';
import 'sis_liminar_perfil_operador_prefs.dart';

/// Perfil operacional efetivo no SisLiminar: atribuições no servidor (`sis_liminar_*_modulo`)
/// têm precedência sobre a preferência local do rodapé.
class SisLiminarPerfilOperadorEfetivo {
  SisLiminarPerfilOperadorEfetivo._();

  static Future<SisLiminarPerfilOperador?> paraUsuario(UsuarioModel? usuario) async {
    if (usuario?.sisLiminarGerenteModulo == true) {
      return SisLiminarPerfilOperador.gestor;
    }
    if (usuario?.sisLiminarAdministrativoModulo == true) {
      return SisLiminarPerfilOperador.administrativo;
    }
    return SisLiminarPerfilOperadorPrefs.getPerfil();
  }
}

import '../../../modules/usuarios/models/usuario_model.dart';
import 'liminar_models.dart';

final _rxAssessorSetor =
    RegExp(r'^tramite\.pasta\.(\d+)\.assessor_para_setor$');
final _rxSetorAssessor =
    RegExp(r'^tramite\.pasta\.(\d+)\.setor_para_assessor$');

/// Trâmite assessor→setor ou setor→assessor: rótulos que podem receber retificação.
bool detalheTramitePodeSerRetificado(String campo, String rotulo) {
  final r = rotulo.trim();
  if (_rxAssessorSetor.hasMatch(campo)) {
    return r == 'Situação do processo' || r == 'Observação (assessor)';
  }
  if (_rxSetorAssessor.hasMatch(campo)) {
    return r == 'Observação (setor)';
  }
  return false;
}

/// Autor do evento ou gerente do módulo SisLiminar.
bool usuarioPodeRetificarHistoricoTramite({
  required HistoricoAlteracaoLiminar evento,
  required UsuarioModel? usuario,
}) {
  if (usuario == null) return false;
  if (usuario.sisLiminarGerenteModulo) return true;
  final op = usuario.id?.trim();
  final aut = evento.usuarioId?.trim();
  if (op != null &&
      op.isNotEmpty &&
      aut != null &&
      aut.isNotEmpty &&
      op == aut) {
    return true;
  }
  if (aut == null || aut.isEmpty) {
    final a = evento.usuario.trim().toLowerCase();
    final b = usuario.nome.trim().toLowerCase();
    if (a.isNotEmpty && a == b) return true;
  }
  return false;
}

/// Atualiza [LiminarTrilhaPasta] só se este evento for o mais recente daquele tipo na pasta.
bool eventoTramiteEhUltimoDoTipoNaPasta(Liminar l, HistoricoAlteracaoLiminar ev) {
  final m =
      RegExp(r'^tramite\.pasta\.(\d+)\.(assessor_para_setor|setor_para_assessor)$')
          .firstMatch(ev.campo);
  if (m == null) return false;
  final n = int.parse(m.group(1)!);
  final tipo = m.group(2)!;
  final campo = 'tramite.pasta.$n.$tipo';
  DateTime? maxT;
  for (final h in l.historico) {
    if (h.campo == campo) {
      if (maxT == null || h.quando.isAfter(maxT)) maxT = h.quando;
    }
  }
  if (maxT == null) return false;
  return ev.quando.toUtc().millisecondsSinceEpoch ==
      maxT.toUtc().millisecondsSinceEpoch;
}

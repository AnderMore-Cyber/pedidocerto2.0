import 'liminar_assessoramento_pastas.dart';
import 'liminar_models.dart';

/// Papel do autor da mensagem no chat interno da liminar.
enum LiminarChatPapel {
  assessorPasta('assessor_pasta', 'Assessor da pasta'),
  responsavelSetor('responsavel_setor', 'Responsável pelo setor');

  const LiminarChatPapel(this.dbValue, this.labelPt);
  final String dbValue;
  final String labelPt;

  static LiminarChatPapel fromDb(String? s) {
    final v = (s ?? '').trim().toLowerCase();
    if (v == responsavelSetor.dbValue) return LiminarChatPapel.responsavelSetor;
    return LiminarChatPapel.assessorPasta;
  }
}

/// Mensagem persistida em `chat_interno_json` na liminar.
class LiminarMensagemChatInterno {
  LiminarMensagemChatInterno({
    required this.id,
    required this.texto,
    required this.usuarioNome,
    required this.usuarioMatricula,
    required this.quando,
    required this.pastaNumero,
    required this.papel,
  });

  final String id;
  final String texto;
  final String usuarioNome;
  final String usuarioMatricula;
  final DateTime quando;
  final int pastaNumero;
  final LiminarChatPapel papel;

  String get pastaLegenda {
    for (final p in PastaAssessoramento.values) {
      if (p.numero == pastaNumero) return '${p.tipoBadge} · ${p.marcaDaguaAssessoramento}';
    }
    return 'Pasta $pastaNumero';
  }
}

/// Contexto de envio (pasta + papel) derivado do cadastro de setores e do usuário logado.
class LiminarChatContextoEnvio {
  const LiminarChatContextoEnvio({
    required this.pastaNumero,
    required this.papel,
    required this.rotuloCurto,
  });

  final int pastaNumero;
  final LiminarChatPapel papel;
  final String rotuloCurto;
}

/// Lista papéis permitidos para o chat (assessor e/ou responsável por pasta vinculada).
/// [isAdministradorSistema]: pode enviar em qualquer pasta citada na liminar (ambos os papéis).
List<LiminarChatContextoEnvio> listarContextosChatInternoPermitidos({
  required List<LiminarSetor> setores,
  required String? usuarioId,
  required String? meuSetorCompetenteId,
  bool isAdministradorSistema = false,
  List<int>? numerosPastasLiminar,
}) {
  final uid = usuarioId?.trim();
  final sid = meuSetorCompetenteId?.trim();
  final vistos = <String>{};
  final out = <LiminarChatContextoEnvio>[];

  void add(int n, LiminarChatPapel papel, String rotulo) {
    final k = '$n-${papel.dbValue}';
    if (vistos.contains(k)) return;
    vistos.add(k);
    out.add(LiminarChatContextoEnvio(pastaNumero: n, papel: papel, rotuloCurto: rotulo));
  }

  if (isAdministradorSistema &&
      numerosPastasLiminar != null &&
      numerosPastasLiminar.isNotEmpty) {
    for (final n in numerosPastasLiminar.toSet()) {
      PastaAssessoramento? pasta;
      for (final p in PastaAssessoramento.values) {
        if (p.numero == n) {
          pasta = p;
          break;
        }
      }
      if (pasta == null) continue;
      add(
        n,
        LiminarChatPapel.assessorPasta,
        '${pasta.tipoBadge} · ${pasta.marcaDaguaAssessoramento} (admin)',
      );
      add(
        n,
        LiminarChatPapel.responsavelSetor,
        '${pasta.tipoBadge} · ${pasta.marcaDaguaAssessoramento} (admin)',
      );
    }
    return out;
  }

  for (final s in setores) {
    if (!s.ativo) continue;
    final n = s.assessoramentoPasta;
    if (n == null) continue;
    PastaAssessoramento? pasta;
    for (final p in PastaAssessoramento.values) {
      if (p.numero == n) {
        pasta = p;
        break;
      }
    }
    if (pasta == null) continue;
    if (uid != null &&
        uid.isNotEmpty &&
        s.assessoresPastaUsuarioIds.any((x) => x.trim() == uid)) {
      add(n, LiminarChatPapel.assessorPasta, '${pasta.tipoBadge} · ${pasta.marcaDaguaAssessoramento}');
    }
    if (sid != null && sid.isNotEmpty && s.id.trim() == sid) {
      final resp = s.responsaveisSetorUsuarioIds;
      final okResp = resp.isEmpty || (uid != null && uid.isNotEmpty && resp.any((x) => x.trim() == uid));
      if (okResp) {
        add(
          n,
          LiminarChatPapel.responsavelSetor,
          '${pasta.tipoBadge} · ${pasta.marcaDaguaAssessoramento} (${s.sigla.trim()})',
        );
      }
    }
  }
  return out;
}

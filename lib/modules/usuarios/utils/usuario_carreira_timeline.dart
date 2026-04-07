import '../../audit/models/audit_log_model.dart';

/// Evento exibido na linha do tempo de cargo / lotação / regime.
class EventoCarreira {
  const EventoCarreira({
    required this.data,
    required this.tipo,
    this.de,
    required this.para,
  });

  final DateTime data;
  final String tipo;
  final String? de;
  final String para;
}

String _str(Map<String, dynamic> m, String k) {
  final v = m[k];
  if (v == null) return '';
  return v.toString().trim();
}

String _departamentoLabel(Map<String, dynamic> m) {
  final s = _str(m, 'setor_lotacao');
  final u = _str(m, 'unidade_lotacao');
  if (s.isNotEmpty) return s;
  if (u.isNotEmpty) return u;
  return '—';
}

/// Extrai mudanças de cargo, departamento (lotação) e regime a partir dos logs de UPDATE.
List<EventoCarreira> extrairEventosCarreira(List<AuditLogModel> logsAsc) {
  final out = <EventoCarreira>[];
  for (final log in logsAsc) {
    if (log.action != 'UPDATE') continue;
    final o = log.oldValue;
    final n = log.newValue;
    if (o == null || n == null) continue;
    final t = log.createdAt ?? DateTime.now();

    final cOld = _str(o, 'cargo');
    final cNew = _str(n, 'cargo');
    if (cOld != cNew) {
      out.add(
        EventoCarreira(
          data: t,
          tipo: 'Cargo',
          de: cOld.isEmpty ? null : cOld,
          para: cNew.isEmpty ? '—' : cNew,
        ),
      );
    }

    final dOld = _departamentoLabel(o);
    final dNew = _departamentoLabel(n);
    if (dOld != dNew) {
      out.add(
        EventoCarreira(
          data: t,
          tipo: 'Departamento',
          de: dOld == '—' ? null : dOld,
          para: dNew,
        ),
      );
    }

    final rOld = _str(o, 'regime_contrato');
    final rNew = _str(n, 'regime_contrato');
    if (rOld != rNew) {
      out.add(
        EventoCarreira(
          data: t,
          tipo: 'Regime / contrato',
          de: rOld.isEmpty ? null : rOld,
          para: rNew.isEmpty ? '—' : rNew,
        ),
      );
    }
  }
  out.sort((a, b) => a.data.compareTo(b.data));
  return out;
}

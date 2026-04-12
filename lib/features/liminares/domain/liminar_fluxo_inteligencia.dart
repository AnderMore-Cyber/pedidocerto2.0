import 'liminar_fluxo.dart';
import 'liminar_models.dart';
import 'liminar_rules.dart';

/// Liminares ativas com semáforo amarelo ou vermelho (risco de atraso / vencido).
List<Liminar> liminaresComRiscoDeAtraso(List<Liminar> todos, DateTime agora) {
  final out = todos.where((l) {
    if (l.isCumprida) return false;
    final s = semaforoPrazo(l.prazoFinal, agora);
    return s == 'vermelho' || s == 'amarelo';
  }).toList();
  out.sort((a, b) {
    final pa = a.prazoFinal;
    final pb = b.prazoFinal;
    if (pa == null && pb == null) return 0;
    if (pa == null) return 1;
    if (pb == null) return -1;
    return pa.compareTo(pb);
  });
  return out;
}

/// Contagem de liminares “paradas” em cada etapa do fluxo (para o painel estratégico).
Map<String, int> gargalosPorEtapaFluxo(List<Liminar> todos, DateTime agora) {
  final map = <String, int>{};
  for (final l in todos) {
    if (l.isCumprida) continue;
    final etapas = etapasFluxoDe(l, agora);
    for (final e in etapas) {
      if (e.situacao == 'pendente' || e.situacao == 'em_andamento') {
        final k = e.titulo;
        map[k] = (map[k] ?? 0) + 1;
      }
    }
  }
  return map;
}

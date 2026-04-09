import 'liminar_models.dart';

/// Filtra, ordena e pagina em memória (lista já carregada).
PaginatedResult<Liminar> aplicarFiltroLiminares(List<Liminar> source, FiltroLiminaresDto filtro) {
  var list = List<Liminar>.from(source);

  if (filtro.status.isNotEmpty) {
    list = list.where((l) => filtro.status.contains(l.status)).toList();
  }
  if (filtro.comarcas.isNotEmpty) {
    list = list.where((l) => filtro.comarcas.contains(l.comarca)).toList();
  }
  if (filtro.especialidade != null && filtro.especialidade!.isNotEmpty) {
    list = list.where((l) => l.especialidade == filtro.especialidade).toList();
  }
  if (filtro.assessorId != null && filtro.assessorId!.isNotEmpty) {
    list = list.where((l) => l.assessorJuridicoId == filtro.assessorId).toList();
  }
  if (filtro.prioridades.isNotEmpty) {
    list = list.where((l) => filtro.prioridades.contains(l.prioridade)).toList();
  }
  if (filtro.setorCompetente != null && filtro.setorCompetente!.isNotEmpty) {
    list = list.where((l) => l.setorCompetente == filtro.setorCompetente).toList();
  }
  if (filtro.dataRecebimentoInicio != null) {
    list = list.where((l) => !l.dataRecebimento.isBefore(filtro.dataRecebimentoInicio!)).toList();
  }
  if (filtro.dataRecebimentoFim != null) {
    final f = filtro.dataRecebimentoFim!;
    list = list.where((l) => !l.dataRecebimento.isAfter(f)).toList();
  }
  if (filtro.prazoFinalInicio != null || filtro.prazoFinalFim != null) {
    list = list.where((l) {
      final p = l.prazoFinal;
      if (p == null) return false;
      if (filtro.prazoFinalInicio != null && p.isBefore(filtro.prazoFinalInicio!)) return false;
      if (filtro.prazoFinalFim != null && p.isAfter(filtro.prazoFinalFim!)) return false;
      return true;
    }).toList();
  }
  final q = filtro.buscaTexto?.trim().toLowerCase();
  if (q != null && q.isNotEmpty) {
    list = list.where((l) {
      return l.processoSigadoc.toLowerCase().contains(q) ||
          l.nomePaciente.toLowerCase().contains(q) ||
          l.processoJudicial.toLowerCase().contains(q);
    }).toList();
  }

  final col = filtro.sortColumn;
  if (col != null) {
    list.sort((a, b) {
      int c = 0;
      switch (col) {
        case 'sigadoc':
          c = a.processoSigadoc.compareTo(b.processoSigadoc);
          break;
        case 'paciente':
          c = a.nomePaciente.compareTo(b.nomePaciente);
          break;
        case 'prazo':
          c = (a.prazoFinal ?? DateTime(1900)).compareTo(b.prazoFinal ?? DateTime(1900));
          break;
        default:
          c = 0;
      }
      return filtro.sortAsc ? c : -c;
    });
  }

  final total = list.length;
  final start = filtro.page * filtro.pageSize;
  final end = (start + filtro.pageSize).clamp(0, total);
  final slice = start < total ? list.sublist(start, end) : <Liminar>[];

  return PaginatedResult(items: slice, total: total, page: filtro.page, pageSize: filtro.pageSize);
}

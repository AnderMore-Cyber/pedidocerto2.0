import 'liminar_atendimento_item.dart';
import 'liminar_assessoramento_pastas.dart';
import 'liminar_models.dart';

bool _liminarTemEspecialidadeFiltro(Liminar l, String esp) {
  if (l.especialidade == esp) return true;
  final partes = l.especialidade.split(';').map((s) => s.trim()).where((s) => s.isNotEmpty);
  if (partes.contains(esp)) return true;
  for (final i in l.atendimentoItens) {
    if (_itemConsultaComEspecialidade(i, esp)) return true;
  }
  return false;
}

bool _itemConsultaComEspecialidade(LiminarAtendimentoItem item, String filtroEspecialidade) {
  if (item.tipo != LiminarAtendimentoTipo.consulta) return false;
  return item.especialidadeNome == filtroEspecialidade;
}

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
    final esp = filtro.especialidade!;
    list = list.where((l) => _liminarTemEspecialidadeFiltro(l, esp)).toList();
  }
  if (filtro.assessorId != null && filtro.assessorId!.isNotEmpty) {
    list = list.where((l) => l.assessorJuridicoId == filtro.assessorId).toList();
  }
  if (filtro.prioridades.isNotEmpty) {
    list = list.where((l) => filtro.prioridades.contains(l.prioridade)).toList();
  }
  if (filtro.apenasPrioridadeSecretarioSaude != null) {
    final somente = filtro.apenasPrioridadeSecretarioSaude!;
    list = list.where((l) => l.ligadaSecretarioSaudeMt == somente).toList();
  }
  if (filtro.processoJudicialTexto != null &&
      filtro.processoJudicialTexto!.trim().isNotEmpty) {
    final q = filtro.processoJudicialTexto!.trim().toLowerCase();
    list = list.where((l) => l.processoJudicial.toLowerCase().contains(q)).toList();
  }
  if (filtro.pacienteTexto != null && filtro.pacienteTexto!.trim().isNotEmpty) {
    final q = filtro.pacienteTexto!.trim().toLowerCase();
    list = list.where((l) => l.nomePaciente.toLowerCase().contains(q)).toList();
  }
  if (filtro.protocoloRegistroTexto != null &&
      filtro.protocoloRegistroTexto!.trim().isNotEmpty) {
    final q = filtro.protocoloRegistroTexto!.trim().toLowerCase();
    list = list.where((l) {
      final p = l.protocoloRegistro?.trim().toLowerCase() ?? '';
      return p.contains(q);
    }).toList();
  }
  if (filtro.varaTexto != null && filtro.varaTexto!.trim().isNotEmpty) {
    final q = filtro.varaTexto!.trim().toLowerCase();
    list = list.where((l) => l.vara.toLowerCase().contains(q)).toList();
  }
  if (filtro.pastaAssessoramentoNumero != null) {
    final pastaNumero = filtro.pastaAssessoramentoNumero!;
    list = list.where((l) {
      return pastasAssessoramentoParaLiminar(l).any((p) => p.numero == pastaNumero);
    }).toList();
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
          l.processoJudicial.toLowerCase().contains(q) ||
          (l.protocoloRegistro ?? '').toLowerCase().contains(q) ||
          l.especialidade.toLowerCase().contains(q) ||
          l.procedimento.toLowerCase().contains(q) ||
          l.atendimentoItens.any((i) => i.displayLabel.toLowerCase().contains(q));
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

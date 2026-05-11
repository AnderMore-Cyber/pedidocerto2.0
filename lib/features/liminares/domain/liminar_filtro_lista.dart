import 'liminar_atendimento_item.dart';
import 'liminar_assessoramento_pastas.dart';
import 'liminar_componente_pedido_inferencia.dart';
import 'liminar_models.dart';
import 'liminar_patrono_normalizacao.dart';
import 'liminar_rules.dart';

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

Map<String, String> _mapNomesUsuariosLower(Map<String, String> m) {
  final out = <String, String>{};
  for (final e in m.entries) {
    final k = e.key.trim();
    if (k.isEmpty) continue;
    out[k] = e.value.trim().toLowerCase();
  }
  return out;
}

void _ordenarListaLiminarPrioridadeOperacional(List<Liminar> list, DateTime agora) {
  int grupo(StatusLiminar s) {
    if (s == StatusLiminar.atrasada) return 0;
    if (s == StatusLiminar.cumprida) return 2;
    return 1;
  }

  list.sort((a, b) {
    final sa = statusParaExibicao(a, agora);
    final sb = statusParaExibicao(b, agora);
    final ga = grupo(sa);
    final gb = grupo(sb);
    if (ga != gb) return ga.compareTo(gb);
    final pa = a.prazoFinal;
    final pb = b.prazoFinal;
    if (pa == null && pb == null) {
      return a.processoJudicial.toLowerCase().compareTo(b.processoJudicial.toLowerCase());
    }
    if (pa == null) return 1;
    if (pb == null) return -1;
    final c = pa.compareTo(pb);
    if (c != 0) return c;
    return a.processoJudicial.toLowerCase().compareTo(b.processoJudicial.toLowerCase());
  });
}

/// Palavras separadas por espaço: **todas** devem aparecer em algum trecho do pedido
/// (itens + especialidade/procedimento da liminar). Case-insensitive.
List<String> _tokensFiltroTexto(String raw) {
  return raw
      .trim()
      .toLowerCase()
      .split(RegExp(r'\s+'))
      .where((s) => s.isNotEmpty)
      .toList(growable: false);
}

bool _haystackContemTodosTokens(String haystackLower, List<String> tokens) {
  for (final t in tokens) {
    if (!haystackLower.contains(t)) return false;
  }
  return true;
}

/// Extração defensiva de strings aninhadas (home care, busca por leito, etc.).
Iterable<String> _valoresTextoBuscaRecursive(dynamic v) sync* {
  if (v == null) return;
  if (v is String) {
    final s = v.trim();
    if (s.isNotEmpty) yield s;
    return;
  }
  if (v is num) {
    yield v.toString();
    return;
  }
  if (v is bool) {
    yield v ? 'true' : 'false';
    return;
  }
  if (v is Map) {
    for (final e in v.values) {
      yield* _valoresTextoBuscaRecursive(e);
    }
    return;
  }
  if (v is List) {
    for (final e in v) {
      yield* _valoresTextoBuscaRecursive(e);
    }
  }
}

/// Tudo que pode servir de “palavra de referência” em um item de atendimento.
Iterable<String> _fragmentosTextoItemAtendimento(LiminarAtendimentoItem i) sync* {
  yield i.displayLabel;
  yield categoriaExibicaoLiminarItem(i);
  yield detalheDescricaoLiminarItem(i);
  yield i.tipo.dbValue;
  final co = i.coProcedimento?.trim();
  if (co != null && co.isNotEmpty) yield co;
  final no = i.noProcedimento?.trim();
  if (no != null && no.isNotEmpty) yield no;
  final cid = i.customProcedimentoId?.trim();
  if (cid != null && cid.isNotEmpty) yield cid;
  final cn = i.customProcedimentoNome?.trim();
  if (cn != null && cn.isNotEmpty) yield cn;
  final eid = i.especialidadeId?.trim();
  if (eid != null && eid.isNotEmpty) yield eid;
  final en = i.especialidadeNome?.trim();
  if (en != null && en.isNotEmpty) yield en;
  final faixa = i.faixaConsulta;
  if (faixa != null) {
    yield faixa.labelPt;
    yield faixa.dbValue;
  }
  final cir = i.cirurgiaDescricao?.trim();
  if (cir != null && cir.isNotEmpty) yield cir;
  final acA = i.acolhimentoAreaTitulo?.trim();
  if (acA != null && acA.isNotEmpty) yield acA;
  final acS = i.acolhimentoSubitem?.trim();
  if (acS != null && acS.isNotEmpty) yield acS;
  final cmS = i.catmedCodigoSiag?.trim();
  if (cmS != null && cmS.isNotEmpty) yield cmS;
  final cmD = i.catmedDescritivo?.trim();
  if (cmD != null && cmD.isNotEmpty) yield cmD;
  final matC = i.catmatCodigoItem?.trim();
  if (matC != null && matC.isNotEmpty) yield matC;
  final matD = i.catmatDescricaoItem?.trim();
  if (matD != null && matD.isNotEmpty) yield matD;
  final pdmC = i.catmatCodigoPdm?.trim();
  if (pdmC != null && pdmC.isNotEmpty) yield pdmC;
  final pdmN = i.catmatNomePdm?.trim();
  if (pdmN != null && pdmN.isNotEmpty) yield pdmN;
  final ncm = i.catmatCodigoNcm?.trim();
  if (ncm != null && ncm.isNotEmpty) yield ncm;
  yield* _valoresTextoBuscaRecursive(i.homeCareJson);
  yield* _valoresTextoBuscaRecursive(i.buscaLeitoJson);
}

/// Inclui **todos** os itens (ativos e históricos) e campos aninhados dos JSONs.
String _haystackCompletoPedidosLiminar(Liminar l) {
  final buf = StringBuffer()
    ..write(l.especialidade)
    ..write(' ')
    ..write(l.procedimento);
  for (final i in l.atendimentoItens) {
    buf.write(' ');
    buf.write(_fragmentosTextoItemAtendimento(i).join(' '));
  }
  return buf.toString().toLowerCase();
}

bool _liminarItensContemTrecho(Liminar l, String rawQuery) {
  final tokens = _tokensFiltroTexto(rawQuery);
  if (tokens.isEmpty) return false;
  return _haystackContemTodosTokens(_haystackCompletoPedidosLiminar(l), tokens);
}

bool _liminarPastasCitadasContemTrecho(
  Liminar l,
  String q,
  List<LiminarSetor> setoresTitulos,
) {
  for (final p in pastasAssessoramentoParaLiminar(l)) {
    if ('p${p.numero}'.toLowerCase().contains(q)) return true;
    if (p.marcaDaguaAssessoramento.toLowerCase().contains(q)) return true;
    if (p.tituloAmigavel.toLowerCase().contains(q)) return true;
    if (p.tituloParaExibicao(setoresTitulos).toLowerCase().contains(q)) {
      return true;
    }
  }
  return false;
}

bool _liminarAssessorNomeContem(Liminar l, String q, Map<String, String> idParaNomeLower) {
  if (l.assessorJuridicoNome.toLowerCase().contains(q)) return true;
  for (final t in l.fluxoPastas) {
    final id = t.assessorDirecionadoUsuarioId?.trim() ?? '';
    if (id.isEmpty) continue;
    final n = idParaNomeLower[id] ?? '';
    if (n.contains(q)) return true;
  }
  return false;
}

bool _liminarResponsavelNomeContem(Liminar l, String q, Map<String, String> idParaNomeLower) {
  final tn = l.tecnicoResponsavelNome?.trim().toLowerCase() ?? '';
  if (tn.contains(q)) return true;
  for (final t in l.fluxoPastas) {
    for (final idRaw in t.tramiteUltimoEnvioDestinatariosResponsavelIds) {
      final id = idRaw.trim();
      if (id.isEmpty) continue;
      final n = idParaNomeLower[id] ?? '';
      if (n.contains(q)) return true;
    }
  }
  return false;
}

/// Aplica os mesmos critérios de [aplicarFiltroLiminares], sem paginar (útil para totais e exportação).
///
/// Ordenação final: **atrasadas** primeiro (por [Liminar.prazoFinal] crescente), depois as demais não cumpridas,
/// **cumpridas** por último — sempre pelo [statusParaExibicao] atual.
List<Liminar> filtrarEOrdenarLiminares(List<Liminar> source, FiltroLiminaresDto filtro) {
  var list = List<Liminar>.from(source);
  final agoraFiltro = DateTime.now();

  if (filtro.status.isNotEmpty) {
    list = list
        .where((l) => filtro.status.contains(statusParaExibicao(l, agoraFiltro)))
        .toList();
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
  if (filtro.processoInicialTexto != null &&
      filtro.processoInicialTexto!.trim().isNotEmpty) {
    final q = filtro.processoInicialTexto!.trim().toLowerCase();
    list = list.where((l) {
      final p = l.processoInicial?.trim().toLowerCase() ?? '';
      return p.contains(q);
    }).toList();
  }
  if (filtro.chipPedidoCategoria != null &&
      filtro.chipPedidoCategoria!.trim().isNotEmpty) {
    final chip = filtro.chipPedidoCategoria!.trim();
    list =
        list.where((l) => componentesPedidoEfetivosLiminar(l).contains(chip)).toList();
  }
  if (filtro.patronoTituloExato != null &&
      filtro.patronoTituloExato!.trim().isNotEmpty) {
    final sel = filtro.patronoTituloExato!.trim();
    list = list.where((l) {
      final n = normalizarPatronoLiminarArmazenado(l.patrono);
      return n != null && n == sel;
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
  if (filtro.pastaBuscaTexto != null && filtro.pastaBuscaTexto!.trim().isNotEmpty) {
    final q = filtro.pastaBuscaTexto!.trim().toLowerCase();
    list = list
        .where((l) =>
            _liminarPastasCitadasContemTrecho(l, q, filtro.setoresTitulosPastas))
        .toList();
  }
  if (filtro.itensContemTexto != null && filtro.itensContemTexto!.trim().isNotEmpty) {
    final q = filtro.itensContemTexto!.trim();
    list = list.where((l) => _liminarItensContemTrecho(l, q)).toList();
  }
  final idNomeLower = _mapNomesUsuariosLower(filtro.nomesUsuariosPorId);
  if (filtro.assessorNomeContemTexto != null &&
      filtro.assessorNomeContemTexto!.trim().isNotEmpty) {
    final q = filtro.assessorNomeContemTexto!.trim().toLowerCase();
    list = list.where((l) => _liminarAssessorNomeContem(l, q, idNomeLower)).toList();
  }
  if (filtro.responsavelNomeContemTexto != null &&
      filtro.responsavelNomeContemTexto!.trim().isNotEmpty) {
    final q = filtro.responsavelNomeContemTexto!.trim().toLowerCase();
    list = list.where((l) => _liminarResponsavelNomeContem(l, q, idNomeLower)).toList();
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
  final tokensBusca = _tokensFiltroTexto(filtro.buscaTexto ?? '');
  if (tokensBusca.isNotEmpty) {
    list = list.where((l) {
      final nomesList = l.nomePacientesParaListagens.toLowerCase();
      final hay = [
        l.processoSigadoc.toLowerCase(),
        l.nomePaciente.toLowerCase(),
        nomesList,
        l.processoJudicial.toLowerCase(),
        (l.processoInicial ?? '').toLowerCase(),
        (l.protocoloRegistro ?? '').toLowerCase(),
        (normalizarPatronoLiminarArmazenado(l.patrono) ?? l.patrono ?? '').toLowerCase(),
        componentesPedidoEfetivosLiminar(l).join(' ').toLowerCase(),
        l.especialidade.toLowerCase(),
        l.procedimento.toLowerCase(),
        l.comarca.toLowerCase(),
        l.vara.toLowerCase(),
        _haystackCompletoPedidosLiminar(l),
      ].join(' ');
      return _haystackContemTodosTokens(hay, tokensBusca);
    }).toList();
  }

  final agoraOrd = DateTime.now();
  if (filtro.sortColumn != null && filtro.sortColumn!.trim().isNotEmpty) {
    final col = filtro.sortColumn;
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
  } else {
    _ordenarListaLiminarPrioridadeOperacional(list, agoraOrd);
  }

  return list;
}

/// Filtra, ordena e pagina em memória (lista já carregada).
PaginatedResult<Liminar> aplicarFiltroLiminares(List<Liminar> source, FiltroLiminaresDto filtro) {
  final list = filtrarEOrdenarLiminares(source, filtro);
  final total = list.length;
  final start = filtro.page * filtro.pageSize;
  final end = (start + filtro.pageSize).clamp(0, total);
  final slice = start < total ? list.sublist(start, end) : <Liminar>[];

  return PaginatedResult(items: slice, total: total, page: filtro.page, pageSize: filtro.pageSize);
}

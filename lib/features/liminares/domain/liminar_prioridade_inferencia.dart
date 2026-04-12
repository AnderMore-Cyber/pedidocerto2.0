import 'liminar_atendimento_item.dart';
import 'liminar_models.dart';

// -----------------------------------------------------------------------------
// Referência: classificação compatível com Portaria MS 2048/2002, regulação SUS,
// risco e judicialização — implementação heurística local (sem LLM).
// -----------------------------------------------------------------------------

/// Resposta no formato sugerido para APIs / logs (espelha o JSON do prompt).
class ClassificacaoPrioridadeJson {
  const ClassificacaoPrioridadeJson({
    required this.classificacao,
    required this.palavrasChaveEncontradas,
    required this.justificativaCurta,
  });

  final String classificacao;
  final List<String> palavrasChaveEncontradas;
  final String justificativaCurta;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'classificacao': classificacao,
        'palavras_chave_encontradas': palavrasChaveEncontradas,
        'justificativa_curta': justificativaCurta,
      };
}

/// Resultado da análise automática de prioridade (SUS / processo judicial).
class PrioridadeInferidaResult {
  const PrioridadeInferidaResult({
    required this.prioridade,
    required this.textoExplicativo,
    required this.motivos,
    required this.jsonResumo,
  });

  final PrioridadeLiminar prioridade;
  final String textoExplicativo;
  final List<String> motivos;
  final ClassificacaoPrioridadeJson jsonResumo;
}

/// Classifica usando itens solicitados + texto livre (CID, fatos, petição).
PrioridadeInferidaResult inferirPrioridadePorItens(
  List<LiminarAtendimentoItem> itens, {
  String? contextoClinicoAdicional,
}) {
  final corpus = _montarCorpus(itens, contextoClinicoAdicional);

  if (corpus.trim().isEmpty) {
    const p = PrioridadeLiminar.eletivo;
    final json = ClassificacaoPrioridadeJson(
      classificacao: p.labelPt,
      palavrasChaveEncontradas: const [],
      justificativaCurta:
          'Sem itens solicitados nem texto clínico; mantida sugestão Eletivo até preencher dados.',
    );
    return PrioridadeInferidaResult(
      prioridade: p,
      jsonResumo: json,
      motivos: const ['Nenhum dado para analisar'],
      textoExplicativo: _montarTextoExplicativo(
        p,
        itens,
        const [],
        json,
        contextoClinicoAdicional,
      ),
    );
  }

  final n = _normalizar(corpus);
  final em = _coletarMatches(n, _kEmergencia);
  final ur = _coletarMatches(n, _kUrgencia);
  final el = _coletarMatches(n, _kEletivo);

  var p = _resolverConflito(em, ur, el);
  final palavras = <String>{...em, ...ur, ...el}.toList();

  if (_contemAlgum(n, _kVulnerabilidade)) {
    final antes = p;
    p = _subirUmNivel(p);
    if (p != antes) {
      palavras.add('vulnerabilidade (gestante/criança/idoso/comorbidades)');
    }
  }

  // Sinais genéricos de gravidade elevam um nível se ainda não emergência
  if (p != PrioridadeLiminar.emergencia && _contemAlgum(n, _kElevacaoGravidade)) {
    p = _subirUmNivel(p);
    palavras.add('termos de gravidade aguda/iminente');
  }

  final json = ClassificacaoPrioridadeJson(
    classificacao: p.labelPt,
    palavrasChaveEncontradas: palavras.take(12).toList(),
    justificativaCurta: _justificativaCurta(p, em, ur, el),
  );

  final motivos = <String>[];
  if (em.isNotEmpty) motivos.add('Emergência: termos de risco iminente (${em.take(4).join(', ')}${em.length > 4 ? '…' : ''})');
  if (ur.isNotEmpty && p != PrioridadeLiminar.emergencia) {
    motivos.add('Urgência: agravamento ou prazo curto (${ur.take(3).join(', ')}${ur.length > 3 ? '…' : ''})');
  }
  if (el.isNotEmpty && p == PrioridadeLiminar.eletivo) {
    motivos.add('Eletivo: quadro estável ou programado (${el.take(3).join(', ')}${el.length > 3 ? '…' : ''})');
  }
  if (motivos.isEmpty) {
    motivos.add('Sem palavras-chave específicas; aplicado padrão conservador (Urgência).');
  }

  return PrioridadeInferidaResult(
    prioridade: p,
    jsonResumo: json,
    motivos: motivos,
    textoExplicativo: _montarTextoExplicativo(p, itens, motivos, json, contextoClinicoAdicional),
  );
}

String _montarCorpus(List<LiminarAtendimentoItem> itens, String? extra) {
  final b = StringBuffer();
  for (final i in itens) {
    b.writeln(i.displayLabel);
    if (i.tipo == LiminarAtendimentoTipo.procedimentoSigtap) {
      b.writeln('${i.noProcedimento ?? ''} ${i.coProcedimento ?? ''}');
    }
    if (i.tipo == LiminarAtendimentoTipo.consulta) {
      b.writeln(
        'consulta especialidade ${i.especialidadeNome ?? ''} faixa ${i.faixaConsulta?.labelPt ?? ''}',
      );
    }
  }
  if (extra != null && extra.trim().isNotEmpty) {
    b.writeln(extra);
  }
  return b.toString();
}

PrioridadeLiminar _resolverConflito(List<String> em, List<String> ur, List<String> el) {
  if (em.isNotEmpty) return PrioridadeLiminar.emergencia;
  if (ur.isNotEmpty) return PrioridadeLiminar.urgencia;
  if (el.isNotEmpty) return PrioridadeLiminar.eletivo;
  return PrioridadeLiminar.urgencia;
}

PrioridadeLiminar _subirUmNivel(PrioridadeLiminar p) {
  return switch (p) {
    PrioridadeLiminar.eletivo => PrioridadeLiminar.urgencia,
    PrioridadeLiminar.urgencia => PrioridadeLiminar.emergencia,
    PrioridadeLiminar.emergencia => PrioridadeLiminar.emergencia,
  };
}

String _justificativaCurta(
  PrioridadeLiminar p,
  List<String> em,
  List<String> ur,
  List<String> el,
) {
  return switch (p) {
    PrioridadeLiminar.emergencia =>
      em.isNotEmpty ? 'Detectados indícios de risco iminente (${em.first}).' : 'Classificação Emergência por regras agregadas.',
    PrioridadeLiminar.urgencia => ur.isNotEmpty
        ? 'Detectada necessidade de resposta em horas/dias (${ur.first}).'
        : 'Sem critérios eletivos claros; mantida Urgência como padrão seguro.',
    PrioridadeLiminar.eletivo =>
      el.isNotEmpty ? 'Quadro compatível com fila regulada (${el.first}).' : 'Perfil programável/estável.',
  };
}

String _montarTextoExplicativo(
  PrioridadeLiminar p,
  List<LiminarAtendimentoItem> itens,
  List<String> motivos,
  ClassificacaoPrioridadeJson json,
  String? contextoExtra,
) {
  final texto = StringBuffer()
    ..writeln(_textoBase(p))
    ..writeln()
    ..writeln('Análise unificada (itens + texto clínico/CID), critérios tipo Portaria 2048/2002 e regulação:')
    ..writeln()
    ..writeln('Itens solicitados:')
    ..writeln(itens.isEmpty ? '—' : itens.map((e) => '• ${e.displayLabel}').join('\n'));
  if (contextoExtra != null && contextoExtra.trim().isNotEmpty) {
    texto
      ..writeln()
      ..writeln('Texto adicional (CID / clínica / fatos):')
      ..writeln(contextoExtra.trim());
  }
  texto
    ..writeln()
    ..writeln('Resumo estruturado:')
    ..writeln('• Classificação: ${json.classificacao}')
    ..writeln('• Palavras-chave: ${json.palavrasChaveEncontradas.isEmpty ? '—' : json.palavrasChaveEncontradas.join(', ')}')
    ..writeln('• Justificativa: ${json.justificativaCurta}')
    ..writeln();
  if (motivos.isNotEmpty) {
    texto.writeln('Detalhamento:');
    for (final m in motivos) {
      texto.writeln('• $m');
    }
    texto.writeln();
  }
  texto.write(_textoContextoJudicial(p));
  return texto.toString().trim();
}

List<String> _coletarMatches(String normalizado, List<String> chaves) {
  final out = <String>[];
  for (final k in chaves) {
    final nk = _normalizar(k);
    if (nk.isEmpty) continue;
    if (normalizado.contains(nk)) {
      out.add(k.trim());
    }
  }
  return out;
}

String _normalizar(String s) {
  var x = s.toLowerCase();
  const map = {
    'á': 'a',
    'à': 'a',
    'ã': 'a',
    'â': 'a',
    'ä': 'a',
    'é': 'e',
    'è': 'e',
    'ê': 'e',
    'í': 'i',
    'ì': 'i',
    'î': 'i',
    'ó': 'o',
    'ò': 'o',
    'õ': 'o',
    'ô': 'o',
    'ú': 'u',
    'ù': 'u',
    'û': 'u',
    'ç': 'c',
  };
  for (final e in map.entries) {
    x = x.replaceAll(e.key, e.value);
  }
  return x;
}

bool _contemAlgum(String normalizado, List<String> chaves) {
  for (final k in chaves) {
    if (normalizado.contains(_normalizar(k))) return true;
  }
  return false;
}

/// EMERGÊNCIA — risco iminente (minutos/horas).
const _kEmergencia = [
  'risco iminente de morte',
  'risco imediato de obito',
  'morte iminente',
  'parada cardiorrespiratoria',
  'pcr ',
  ' choque ',
  'choque septico',
  'choque hipovolemico',
  'choque cardiogenico',
  'infarto agudo do miocardio',
  'iam em evolucao',
  'angina instavel',
  'avc ',
  'acidente vascular cerebral',
  'avc isquemico em janela',
  'hemorragia cerebral',
  'hemorragia grave',
  'sangramento macico',
  'hemorragia digestiva alta',
  'hemorragia pos-parto',
  'trauma grave',
  'politrauma',
  'tce grave',
  'fratura exposta',
  'trauma craniano com rebaixamento',
  'insuficiencia respiratoria aguda grave',
  'saturacao baixa grave',
  'ventilacao imediata',
  'queimadura extensa',
  'queimadura de vias aereas',
  'obstrucao de vias aereas',
  'corpo estranho em via aerea',
  'eclampsia',
  'descolamento de placenta',
  'hemorragia obstetrica grave',
  'sepse grave',
  'meningite com sinais de alarme',
  'lesao irreversivel',
  'suporte vital imediato',
  'risco de morte imediato',
  'infarto',
  'edema agudo de pulmao',
  'tamponamento cardiaco',
  'aneurisma roto',
  'emergencia hipertensiva',
  'reanimacao cardiopulmonar',
];

/// URGÊNCIA — horas a poucos dias, sem risco iminente equivalente à emergência.
const _kUrgencia = [
  'dor intensa',
  'dor grave',
  'eva 8',
  'eva 9',
  'eva 10',
  'dor refrataria',
  'fratura recente',
  ' femur',
  'femur ',
  ' quadril',
  'quadril ',
  ' coluna',
  'luxacao',
  'luxação',
  'infecção grave',
  'infeccao grave',
  'abscesso profundo',
  'celulite extensa',
  'pielonefrite aguda',
  'descompensacao de insuficiencia cardiaca',
  'descompensacao respiratoria',
  'colica renal intensa',
  'crise de asma',
  'crise convulsiva',
  'sangramento moderado',
  'tumor com risco de obstrucao',
  'obstrucao intestinal parcial',
  'complicacao pos-operatoria',
  'ferida com risco de infeccao grave',
  'radiculopatia',
  'deficit neurologico leve',
  'em ate 48h',
  'em ate 72h',
  'ate 48 horas',
  'ate 72 horas',
  'risco de piora em dias',
  'sofrimento intenso',
  'internacao',
  'internação',
  'quimioterapia',
  'radioterapia',
  'hemodialise',
  'hemodiálise',
  'apendicite',
  'colecistite aguda',
  'pneumonia grave',
  'peritonite',
  'perfuracao',
  'obstrucao intestinal',
];

/// ELETIVO — fila regulada, estável.
const _kEletivo = [
  'hernia inguinal redutivel',
  'hernia sem complicacao',
  'hérnia inguinal redutível',
  'artrose',
  'protese de quadril',
  'prótese de quadril',
  'protese de joelho',
  'cirurgia de catarata',
  'catarata',
  'varizes sem ulcera',
  'varizes sem úlcera',
  'cirurgia bariatrica sem complicacao',
  'doenca cronica estavel',
  'doença crônica estável',
  'hipertensao controlada',
  'hipertensão controlada',
  'diabetes controlado',
  'exame de rotina',
  'screening',
  'colonoscopia preventiva',
  'cirurgia plastica reparadora programada',
  'fisioterapia',
  'tumor em estagio inicial sem obstrucao',
  'procedimento programado',
  'fila de espera',
  'sem urgencia',
  'sem urgência',
  'estavel',
  'estável',
  'cronico compensado',
  'crônico compensado',
  'aguarda regulacao',
  'aguarda regulação',
  'eletiv',
  'programad',
  'agendad',
  'acompanhamento ambulatorial',
  'check-up',
  'rastreamento',
  'bariátrica',
  'bariatrica',
];

/// Gestante, criança, idoso, comorbidades — sobe um nível (regra 3 do prompt).
const _kVulnerabilidade = [
  'gestante',
  'gravida',
  'grávida',
  'puerpera',
  'puérpera',
  'idoso',
  'idos ',
  'crianca',
  'criança',
  'lactente',
  'neonato',
  'adolescente',
  'comorbidade',
  'multiplas patologias',
  'múltiplas patologias',
];

/// Reforço de gravidade (regra 4).
const _kElevacaoGravidade = [
  'risco iminente',
  'iminente',
  ' imediato',
  'imediato ',
  'grave ',
  ' grave',
  'agudo ',
  ' agudo',
];

String _textoBase(PrioridadeLiminar p) {
  return switch (p) {
    PrioridadeLiminar.emergencia =>
      'Emergência — risco imediato de morte ou lesão irreparável; espera-se atendimento em minutos ou poucas horas. '
          'No processo judicial contra a Secretaria de Saúde, essa classificação costuma favorecer tutela de urgência '
          '(liminar) e cumprimento acelerado, inclusive em rede complementar quando o SUS não responde a tempo.',
    PrioridadeLiminar.urgencia =>
      'Urgência — necessidade de atendimento rápido (horas ou poucos dias), sem risco iminente equivalente à emergência. '
          'Também é comum obter liminar, em geral com prazo um pouco mais amplo que na emergência.',
    PrioridadeLiminar.eletivo =>
      'Eletivo — procedimento ou cuidado programável, sem risco imediato à vida. '
          'O juiz tende a não determinar “furar fila” como em casos graves: costuma manter regulação e fila de espera, '
          'com prazos que o CNJ admite como razoáveis (ordem de centenas de dias para muitos eletivos). '
          'O processo discute o direito ao tratamento, mas sem prioridade máxima automática.',
  };
}

String _textoContextoJudicial(PrioridadeLiminar p) {
  switch (p) {
    case PrioridadeLiminar.emergencia:
    case PrioridadeLiminar.urgencia:
      return '\nObservação: a classificação clínica e de regulação da Secretaria (ou perícia/juiz) prevalece em sede de defesa; '
          'classificar eletivo como emergência pode ser impugnado pela Fazenda. Em conflito entre campos, priorizam-se sinais de risco de morte ou gravidade aguda.';
    case PrioridadeLiminar.eletivo:
      return '\nObservação: se a situação real for mais grave do que os textos descrevem, altere manualmente para Urgência ou Emergência.';
  }
}

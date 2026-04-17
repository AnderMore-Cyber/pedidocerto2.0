/// Formulário estruturado **Home Care** (equipe, medicamentos, nutrição, materiais,
/// equipamentos, checklist) — serializado em [LiminarAtendimentoItem.homeCareJson].
class LiminarHomeCareForm {
  LiminarHomeCareForm({
    required this.equipe,
    required this.medicamentos,
    required this.nutricao,
    required this.materiais,
    required this.equipamentos,
    required this.checklist,
  });

  static const int schemaVersion = 1;

  final List<HomeCareEquipeLinha> equipe;
  final List<HomeCareMedicamentoLinha> medicamentos;
  final List<HomeCareNutricaoLinha> nutricao;
  final List<HomeCareMaterialLinha> materiais;
  final List<HomeCareEquipamentoLinha> equipamentos;
  final HomeCareChecklist checklist;

  factory LiminarHomeCareForm.padrao() {
    return LiminarHomeCareForm(
      equipe: [],
      medicamentos: [HomeCareMedicamentoLinha()],
      nutricao: [
        HomeCareNutricaoLinha(
          tipoItem: 'Dieta Principal',
          opcoesTipo: ['Enteral', 'Parenteral'],
        ),
        HomeCareNutricaoLinha(tipoItem: 'Fórmula Especial'),
        HomeCareNutricaoLinha(tipoItem: 'Suplementação'),
        HomeCareNutricaoLinha(tipoItem: 'Água / Hidratação'),
      ],
      materiais: [
        HomeCareMaterialLinha(
          categoria: 'Vias Aéreas',
          itensReferencia: 'Filtros, Cânulas, Sondas Aspiração',
        ),
        HomeCareMaterialLinha(
          categoria: 'Higiene',
          itensReferencia: 'Fraldas, Luvas, Gaze, Álcool 70%',
        ),
        HomeCareMaterialLinha(
          categoria: 'Vascular',
          itensReferencia: 'Seringas, Agulhas, Equipos, Soro',
        ),
        HomeCareMaterialLinha(
          categoria: 'Curativos',
          itensReferencia: 'Coberturas, Fitas, Antissépticos',
        ),
      ],
      equipamentos: [
        HomeCareEquipamentoLinha(
          equipamento: 'Cama Hospitalar',
          modeloReferencia: 'Manual ou Elétrica',
          permiteTipoCama: true,
        ),
        HomeCareEquipamentoLinha(
          equipamento: 'Ventilador (AC-05)',
          modeloReferencia: 'Microprocessado c/ Bateria',
        ),
        HomeCareEquipamentoLinha(
          equipamento: 'Aspirador',
          modeloReferencia: 'Portátil',
        ),
        HomeCareEquipamentoLinha(
          equipamento: 'Bomba de Infusão',
          modeloReferencia: 'Dieta ou Medicação',
        ),
        HomeCareEquipamentoLinha(
          equipamento: 'Oxigênio Backup',
          modeloReferencia: 'Cilindro ou Concentrador',
        ),
      ],
      checklist: HomeCareChecklist(),
    );
  }

  factory LiminarHomeCareForm.fromJson(Map<String, dynamic> m) {
    final v = m['v'];
    if (v is! int || v != schemaVersion) {
      return LiminarHomeCareForm.padrao();
    }
    return LiminarHomeCareForm(
      equipe: (m['equipe'] as List<dynamic>? ?? [])
          .map((e) => HomeCareEquipeLinha.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      medicamentos: (m['medicamentos'] as List<dynamic>? ?? [])
          .map((e) => HomeCareMedicamentoLinha.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      nutricao: (m['nutricao'] as List<dynamic>? ?? [])
          .map((e) => HomeCareNutricaoLinha.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      materiais: (m['materiais'] as List<dynamic>? ?? [])
          .map((e) => HomeCareMaterialLinha.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      equipamentos: (m['equipamentos'] as List<dynamic>? ?? [])
          .map((e) => HomeCareEquipamentoLinha.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      checklist: HomeCareChecklist.fromJson(
        Map<String, dynamic>.from(m['checklist'] as Map? ?? {}),
      ),
    );
  }

  Map<String, dynamic> toJson() => {
        'v': schemaVersion,
        'equipe': equipe.map((e) => e.toJson()).toList(),
        'medicamentos': medicamentos.map((e) => e.toJson()).toList(),
        'nutricao': nutricao.map((e) => e.toJson()).toList(),
        'materiais': materiais.map((e) => e.toJson()).toList(),
        'equipamentos': equipamentos.map((e) => e.toJson()).toList(),
        'checklist': checklist.toJson(),
      };

  /// Texto para a coluna Descrição da tabela de itens (resumo legível).
  String resumoParaLista() {
    final buf = StringBuffer('Home Care — ');
    final nEq = equipe.length;
    buf.write(nEq == 0 ? 'Equipe: (não informada)' : 'Equipe: $nEq profissional(is)');
    final med = medicamentos.where((e) => (e.medicamento ?? '').trim().isNotEmpty).length;
    if (med > 0) buf.write(' · $med medicamento(s)');
    final eqInst = equipamentos.where((e) => e.instalado).length;
    if (eqInst > 0) buf.write(' · $eqInst equip. instalado(s)');
    final chk = [
      checklist.prontuarioDisponivel,
      checklist.residuosColetaAtiva,
      checklist.remocao24hAmbulancia,
      checklist.aprovacaoSesInstalacoes,
    ].where((x) => x).length;
    if (chk > 0) buf.write(' · checklist $chk/4');
    return buf.toString();
  }
}

/// Profissões e frequências sugeridas para o cronograma (apenas cargo + frequência, sem nome/conselho).
abstract final class HomeCareEquipeCatalogo {
  static const List<String> profissoes = [
    'Médico',
    'Enfermeiro',
    'Téc. Enfermagem',
    'Fisioterapeuta',
    'Fonoaudiólogo',
    'Psicólogo',
    'Assistente Social',
    'Nutricionista',
    'Terapeuta Ocupacional',
    'Farmacêutico',
  ];

  static const List<String> frequenciasPrevistas = [
    '24h (7 dias/semana)',
    '12h (7 dias/semana)',
    '1 vez / dia (7x/semana)',
    '2 vezes / dia',
    '3 vezes / semana',
    '2 vezes / semana',
    '1 vez / semana',
    '1 a 2 vezes / semana',
    '1 vez / quinzena',
    '1 vez / mês',
    '1 vez / bimestre',
    'Sob demanda',
  ];

  static List<String> opcoesProfissaoComValorLegado(String cargo) {
    final out = List<String>.from(profissoes);
    final t = cargo.trim();
    if (t.isNotEmpty && !out.contains(t)) out.add(t);
    return out;
  }

  static List<String> opcoesFrequenciaComValorLegado(String freq) {
    final out = List<String>.from(frequenciasPrevistas);
    final t = freq.trim();
    if (t.isNotEmpty && !out.contains(t)) out.add(t);
    return out;
  }
}

class HomeCareEquipeLinha {
  HomeCareEquipeLinha({
    required this.cargo,
    required this.frequenciaPrevista,
  });

  final String cargo;
  final String frequenciaPrevista;

  Map<String, dynamic> toJson() => {
        'cargo': cargo,
        'frequencia_prevista': frequenciaPrevista,
      };

  factory HomeCareEquipeLinha.fromJson(Map<String, dynamic> m) => HomeCareEquipeLinha(
        cargo: m['cargo']?.toString() ?? '',
        frequenciaPrevista: m['frequencia_prevista']?.toString() ?? '',
      );
}

/// Posologia / frequência padronizada (lista fechada no formulário; texto legado entra como opção extra).
abstract final class HomeCareMedicamentoCatalogo {
  static const List<String> posologiaFrequenciasPadrao = [
    'Uso contínuo (24 h)',
    '4/4 h',
    '6/6 h',
    '8/8 h',
    '12/12 h',
    '24/24 h',
    '1× ao dia',
    '2× ao dia',
    '3× ao dia',
    '4× ao dia',
    '5× ao dia',
    '6× ao dia',
    'Em jejum',
    'Antes das refeições',
    'Após as refeições',
    'Ao deitar',
    'Ao acordar',
    'Dose única',
    'SOS / se necessário (PRN)',
    '1× por semana',
    '2× por semana',
    '3× por semana',
    'Quinzenal (1× a cada 15 dias)',
    'Mensal',
    'Dias alternados',
    'Conforme prescrição médica',
  ];

  static List<String?> opcoesPosologiaComValorLegado(String? valorAtual) {
    final out = List<String>.from(posologiaFrequenciasPadrao);
    final t = valorAtual?.trim() ?? '';
    if (t.isNotEmpty && !out.contains(t)) out.insert(0, t);
    return <String?>[null, ...out];
  }
}

class HomeCareMedicamentoLinha {
  HomeCareMedicamentoLinha({
    this.medicamento,
    this.posologiaFrequencia,
    this.medicamentoFonte,
    this.catmedCodigoSiag,
    this.sigtapCoProcedimento,
  });

  final String? medicamento;
  final String? posologiaFrequencia;
  /// `catmed` ou `sigtap` quando o nome veio da busca unificada.
  final String? medicamentoFonte;
  final String? catmedCodigoSiag;
  final String? sigtapCoProcedimento;

  Map<String, dynamic> toJson() => {
        if (medicamento != null && medicamento!.trim().isNotEmpty) 'medicamento': medicamento,
        if (posologiaFrequencia != null && posologiaFrequencia!.trim().isNotEmpty)
          'posologia': posologiaFrequencia,
        if (medicamentoFonte != null && medicamentoFonte!.trim().isNotEmpty)
          'med_fonte': medicamentoFonte,
        if ((medicamentoFonte ?? '').trim() == 'manual_nao_padronizado') 'med_revisao_tecnica': true,
        if (catmedCodigoSiag != null && catmedCodigoSiag!.trim().isNotEmpty)
          'catmed_codigo_siag': catmedCodigoSiag,
        if (sigtapCoProcedimento != null && sigtapCoProcedimento!.trim().isNotEmpty)
          'sigtap_co_procedimento': sigtapCoProcedimento,
      };

  factory HomeCareMedicamentoLinha.fromJson(Map<String, dynamic> m) {
    var fonte = m['med_fonte']?.toString();
    if (fonte == null || fonte.isEmpty) {
      if (m['med_revisao_tecnica'] == true) fonte = 'manual_nao_padronizado';
    }
    return HomeCareMedicamentoLinha(
      medicamento: m['medicamento']?.toString(),
      posologiaFrequencia: m['posologia']?.toString(),
      medicamentoFonte: fonte,
      catmedCodigoSiag: m['catmed_codigo_siag']?.toString(),
      sigtapCoProcedimento: m['sigtap_co_procedimento']?.toString(),
    );
  }
}

class HomeCareNutricaoLinha {
  HomeCareNutricaoLinha({
    required this.tipoItem,
    this.opcoesTipo = const [],
    this.dietaEnteralOuParenteral,
    this.especificacaoMarca,
    this.volumeFrequencia,
  });

  final String tipoItem;
  final List<String> opcoesTipo;
  /// Quando [opcoesTipo] não vazio: "Enteral" ou "Parenteral".
  final String? dietaEnteralOuParenteral;
  final String? especificacaoMarca;
  final String? volumeFrequencia;

  Map<String, dynamic> toJson() => {
        'tipo': tipoItem,
        if (dietaEnteralOuParenteral != null && dietaEnteralOuParenteral!.trim().isNotEmpty)
          'dieta_tipo': dietaEnteralOuParenteral,
        if (especificacaoMarca != null && especificacaoMarca!.trim().isNotEmpty)
          'especificacao': especificacaoMarca,
        if (volumeFrequencia != null && volumeFrequencia!.trim().isNotEmpty)
          'volume_freq': volumeFrequencia,
      };

  factory HomeCareNutricaoLinha.fromJson(Map<String, dynamic> m) {
    final tipo = m['tipo']?.toString() ?? '';
    return HomeCareNutricaoLinha(
      tipoItem: tipo,
      opcoesTipo: tipo == 'Dieta Principal' ? const ['Enteral', 'Parenteral'] : const [],
      dietaEnteralOuParenteral: m['dieta_tipo']?.toString(),
      especificacaoMarca: m['especificacao']?.toString(),
      volumeFrequencia: m['volume_freq']?.toString(),
    );
  }
}

class HomeCareMaterialLinha {
  HomeCareMaterialLinha({
    required this.categoria,
    this.itensReferencia = '',
    this.qtdEstimadaMes,
  });

  final String categoria;
  final String itensReferencia;
  final String? qtdEstimadaMes;

  Map<String, dynamic> toJson() => {
        'categoria': categoria,
        if (itensReferencia.trim().isNotEmpty) 'itens_ref': itensReferencia,
        if (qtdEstimadaMes != null && qtdEstimadaMes!.trim().isNotEmpty) 'qtd_mes': qtdEstimadaMes,
      };

  factory HomeCareMaterialLinha.fromJson(Map<String, dynamic> m) => HomeCareMaterialLinha(
        categoria: m['categoria']?.toString() ?? '',
        itensReferencia: m['itens_ref']?.toString() ?? '',
        qtdEstimadaMes: m['qtd_mes']?.toString(),
      );
}

class HomeCareEquipamentoLinha {
  HomeCareEquipamentoLinha({
    required this.equipamento,
    required this.modeloReferencia,
    this.permiteTipoCama = false,
    this.camaManual = false,
    this.camaEletrica = false,
    this.modeloLivre,
    this.instalado = false,
  });

  final String equipamento;
  final String modeloReferencia;
  final bool permiteTipoCama;
  final bool camaManual;
  final bool camaEletrica;
  final String? modeloLivre;
  final bool instalado;

  Map<String, dynamic> toJson() => {
        'equipamento': equipamento,
        'modelo_ref': modeloReferencia,
        if (permiteTipoCama) 'permite_tipo_cama': true,
        if (permiteTipoCama) ...{
          'cama_manual': camaManual,
          'cama_eletrica': camaEletrica,
        },
        if (modeloLivre != null && modeloLivre!.trim().isNotEmpty) 'modelo_livre': modeloLivre,
        'instalado': instalado,
      };

  factory HomeCareEquipamentoLinha.fromJson(Map<String, dynamic> m) =>
      HomeCareEquipamentoLinha(
        equipamento: m['equipamento']?.toString() ?? '',
        modeloReferencia: m['modelo_ref']?.toString() ?? '',
        permiteTipoCama: m['permite_tipo_cama'] == true ||
            m['equipamento']?.toString() == 'Cama Hospitalar',
        camaManual: m['cama_manual'] == true,
        camaEletrica: m['cama_eletrica'] == true,
        modeloLivre: m['modelo_livre']?.toString(),
        instalado: m['instalado'] == true,
      );
}

class HomeCareChecklist {
  HomeCareChecklist({
    this.prontuarioDisponivel = false,
    this.residuosColetaAtiva = false,
    this.remocao24hAmbulancia = false,
    this.aprovacaoSesInstalacoes = false,
    this.observacao,
  });

  final bool prontuarioDisponivel;
  final bool residuosColetaAtiva;
  final bool remocao24hAmbulancia;
  final bool aprovacaoSesInstalacoes;
  final String? observacao;

  Map<String, dynamic> toJson() => {
        'prontuario': prontuarioDisponivel,
        'residuos': residuosColetaAtiva,
        'remocao_24h': remocao24hAmbulancia,
        'aprovacao_ses': aprovacaoSesInstalacoes,
        if (observacao != null && observacao!.trim().isNotEmpty) 'obs': observacao,
      };

  factory HomeCareChecklist.fromJson(Map<String, dynamic> m) => HomeCareChecklist(
        prontuarioDisponivel: m['prontuario'] == true,
        residuosColetaAtiva: m['residuos'] == true,
        remocao24hAmbulancia: m['remocao_24h'] == true,
        aprovacaoSesInstalacoes: m['aprovacao_ses'] == true,
        observacao: m['obs']?.toString(),
      );
}

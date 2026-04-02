/// Valores oficiais do PDF **Relatório Custos Hosp. Janeiro a Dezembro de 2025**
/// (referência SES-MT — 9 hospitais). Usado no Painel Tático consolidado quando o
/// [anoCompetencia] é 2025 e as unidades no escopo correspondem aos hospitais
/// do relatório (por nome).
class RelatorioCustosHospitalaresSgs2025 {
  RelatorioCustosHospitalaresSgs2025._();

  static const int anoCompetencia = 2025;

  /// Totais oficiais (linhas TOTAL COM RH / TOTAL SEM RH do PDF).
  static const double totalGeralComRhOficial = 1279531615.58;
  static const double totalGeralSemRhOficial = 819611749.20;
  static const double mediaMensalComRhOficial = 106627634.63;
  static const double mediaMensalSemRhOficial = 68300979.10;

  /// Soma das 9 linhas hospitalares (jan..dez) — bate com o total oficial.
  static const List<double> mensaisAgregadosComRh = [
    111546551.05,
    93552331.33,
    101674324.37,
    95588563.63,
    111707143.91,
    98584471.28,
    104384960.55,
    112088838.55,
    95401109.80,
    122864430.18,
    123706583.80,
    108432307.13,
  ];

  static const List<double> mensaisAgregadosSemRh = [
    71147334.52,
    63894355.41,
    68876311.36,
    62476357.89,
    72784368.92,
    61461339.39,
    62695640.78,
    66306269.40,
    65581050.51,
    77463315.72,
    75994767.72,
    70930637.58,
  ];

  static String _norm(String s) {
    var t = s.trim().toLowerCase();
    t = t
        .replaceAll('á', 'a')
        .replaceAll('à', 'a')
        .replaceAll('â', 'a')
        .replaceAll('ã', 'a')
        .replaceAll('é', 'e')
        .replaceAll('ê', 'e')
        .replaceAll('í', 'i')
        .replaceAll('ó', 'o')
        .replaceAll('ô', 'o')
        .replaceAll('õ', 'o')
        .replaceAll('ú', 'u')
        .replaceAll('ç', 'c');
    return t;
  }

  /// Identifica o hospital do relatório de referência a partir do nome cadastrado.
  static String? chaveHospital(String nomeUnidade) {
    final n = _norm(nomeUnidade);
    if (n.contains('alta floresta')) return _kAltaFloresta;
    if (n.contains('caceres')) {
      if (n.contains('anexo')) return _kCaceresAnexoI;
      // Nome principal costuma não trazer a palavra "sede".
      return _kCaceresSede;
    }
    if (n.contains('colider')) return _kColider;
    if (n.contains('rondonopolis')) return _kRondonopolis;
    if (n.contains('sinop')) return _kSinop;
    if (n.contains('sorriso')) return _kSorriso;
    if (n.contains('metropolitano')) return _kMetropolitano;
    if (n.contains('santa casa')) return _kSantaCasa;
    return null;
  }

  static const String _kAltaFloresta = 'alta_floresta';
  static const String _kCaceresSede = 'caceres_sede';
  static const String _kCaceresAnexoI = 'caceres_anexo_i';
  static const String _kColider = 'colider';
  static const String _kRondonopolis = 'rondonopolis';
  static const String _kSinop = 'sinop';
  static const String _kSorriso = 'sorriso';
  static const String _kMetropolitano = 'metropolitano';
  static const String _kSantaCasa = 'santa_casa';

  /// Siglas comuns no cadastro (Gabinete) → chave do relatório PDF.
  static const Map<String, String> _siglaParaChave = {
    'hrafas': 'alta_floresta',
    'hrcac': 'caceres_sede',
    'hrcol': 'colider',
    'hrroo': 'rondonopolis',
    'hrsin': 'sinop',
    'hrsor': 'sorriso',
    'hesc': 'santa_casa',
    'hem': 'metropolitano',
    'anexo': 'caceres_anexo_i',
  };

  static final Map<String, HospitalSgs2025Linha> _porChave = {
    _kAltaFloresta: HospitalSgs2025Linha(
      chave: _kAltaFloresta,
      nomePdf: 'Hospital Regional Alta Floresta',
      mensaisComRh: [
        8517030.00,
        6455677.60,
        6811714.67,
        6718137.23,
        7519443.16,
        6982728.30,
        8167546.46,
        6449869.62,
        6284136.91,
        8713158.78,
        8185278.02,
        9238082.43,
      ],
      mensaisSemRh: [
        6469150.41,
        5030336.68,
        5080405.18,
        4912302.16,
        5286685.18,
        4774103.05,
        5151047.66,
        4433487.33,
        4929720.71,
        6597934.57,
        6098207.44,
        7436104.64,
      ],
    ),
    _kCaceresSede: HospitalSgs2025Linha(
      chave: _kCaceresSede,
      nomePdf: 'Hospital Regional Cáceres Sede',
      mensaisComRh: [
        14899352.42,
        12247124.45,
        13157555.46,
        13387601.05,
        17272259.94,
        16416836.31,
        14292785.87,
        15719813.05,
        13182351.27,
        14750846.87,
        18927823.41,
        13942163.93,
      ],
      mensaisSemRh: [
        8137352.47,
        7303669.62,
        7803974.11,
        7730809.58,
        9216206.98,
        8600740.96,
        7572239.87,
        8461938.67,
        7811859.95,
        7917332.56,
        10190598.90,
        8297273.18,
      ],
    ),
    _kCaceresAnexoI: HospitalSgs2025Linha(
      chave: _kCaceresAnexoI,
      nomePdf: 'Hospital Regional Cáceres Anexo I',
      mensaisComRh: [
        6908699.67,
        5436779.95,
        5997815.33,
        6927412.08,
        6985074.48,
        7064581.36,
        6736294.42,
        7426487.84,
        6043888.71,
        8183259.57,
        8535123.65,
        7165702.71,
      ],
      mensaisSemRh: [
        4068984.69,
        3763311.21,
        4341723.35,
        4303805.72,
        4885659.35,
        5070429.45,
        4206719.91,
        4145942.98,
        4376977.39,
        4969222.94,
        5246084.09,
        5126930.96,
      ],
    ),
    _kColider: HospitalSgs2025Linha(
      chave: _kColider,
      nomePdf: 'Hospital Regional Colíder',
      mensaisComRh: [
        7906068.69,
        6195553.26,
        6869767.27,
        6737288.40,
        8158446.99,
        7633087.41,
        7869795.95,
        9300348.20,
        7111088.03,
        9367098.68,
        9018535.52,
        7832620.23,
      ],
      mensaisSemRh: [
        4693130.30,
        3696743.88,
        4265453.28,
        4221845.13,
        4631481.00,
        4511615.80,
        4696502.14,
        4863026.24,
        4574347.87,
        6238975.78,
        5160718.11,
        4830286.26,
      ],
    ),
    _kRondonopolis: HospitalSgs2025Linha(
      chave: _kRondonopolis,
      nomePdf: 'Hospital Regional Rondonópolis',
      mensaisComRh: [
        15424313.91,
        11864725.77,
        12754307.74,
        12644483.57,
        13120718.69,
        13091837.84,
        15130701.12,
        15123428.51,
        12862098.42,
        17883201.34,
        18581445.36,
        15088992.49,
      ],
      mensaisSemRh: [
        5936305.06,
        5180873.56,
        5391122.49,
        5850060.41,
        5668351.97,
        5590720.46,
        5606240.08,
        5900310.05,
        5975986.36,
        7428262.48,
        7526389.58,
        6763373.62,
      ],
    ),
    _kSinop: HospitalSgs2025Linha(
      chave: _kSinop,
      nomePdf: 'Hospital Regional Sinop',
      mensaisComRh: [
        8555859.07,
        7723963.89,
        8421314.77,
        8297465.03,
        8727325.98,
        8513592.91,
        8568293.77,
        9906856.84,
        8216228.88,
        10840132.50,
        11350311.36,
        9395983.55,
      ],
      mensaisSemRh: [
        5989811.26,
        5878250.62,
        6283453.72,
        6141251.57,
        6367295.97,
        6519610.52,
        6528334.37,
        7022529.18,
        6546568.82,
        7489191.79,
        8219278.68,
        7104403.18,
      ],
    ),
    _kSorriso: HospitalSgs2025Linha(
      chave: _kSorriso,
      nomePdf: 'Hospital Regional de Sorriso',
      mensaisComRh: [
        11219395.55,
        9792378.64,
        10306669.83,
        10316362.79,
        10802279.86,
        10460863.83,
        10762158.95,
        11740778.48,
        10376103.80,
        11789310.00,
        13572478.61,
        11091392.68,
      ],
      mensaisSemRh: [
        7110314.97,
        6519089.15,
        6775988.15,
        6768297.46,
        6820105.40,
        6937894.21,
        6862978.15,
        6848179.88,
        6941450.56,
        7423760.31,
        8101351.96,
        7140398.30,
      ],
    ),
    _kMetropolitano: HospitalSgs2025Linha(
      chave: _kMetropolitano,
      nomePdf: 'Hospital Estadual Metropolitano',
      mensaisComRh: [
        14116785.40,
        15374192.13,
        16005154.68,
        10355060.44,
        16034532.41,
        9646219.28,
        10385090.06,
        16479684.95,
        13424394.80,
        17083240.87,
        15524057.43,
        16776032.00,
      ],
      mensaisSemRh: [
        8747686.25,
        11103579.58,
        11146081.90,
        5828287.41,
        10953734.20,
        4274705.11,
        4251669.01,
        9474668.47,
        9238402.54,
        10541462.01,
        9654195.84,
        10025857.68,
      ],
    ),
    _kSantaCasa: HospitalSgs2025Linha(
      chave: _kSantaCasa,
      nomePdf: 'Hospital Estadual Santa Casa',
      mensaisComRh: [
        23999046.34,
        18461935.64,
        21350024.62,
        20204753.04,
        23087062.40,
        18774724.04,
        22472293.95,
        19941571.06,
        17900818.98,
        24254181.57,
        20011530.44,
        17901337.11,
      ],
      mensaisSemRh: [
        19994599.11,
        15418501.11,
        17788109.18,
        16719698.45,
        18954848.87,
        15181519.83,
        17819909.59,
        15156186.60,
        15185736.31,
        18857173.28,
        15797943.12,
        14206009.76,
      ],
    ),
  };

  /// Ordem das linhas do PDF «TOTAL COM RH» (9 hospitais SES-MT).
  static const List<String> _ordemChavesOficiais = [
    'alta_floresta',
    'caceres_sede',
    'caceres_anexo_i',
    'colider',
    'rondonopolis',
    'sinop',
    'sorriso',
    'metropolitano',
    'santa_casa',
  ];

  /// As 9 linhas do relatório oficial (mesmos totais do PDF SES).
  static List<HospitalSgs2025Linha> linhasOficiais9() {
    return _ordemChavesOficiais.map((k) => _porChave[k]!).toList();
  }

  /// Rótulo de coluna como no PDF (ex.: jan/25).
  static String etiquetaMesColuna(int anoCompetencia, int mesIndex) {
    const abr = [
      'jan', 'fev', 'mar', 'abr', 'mai', 'jun',
      'jul', 'ago', 'set', 'out', 'nov', 'dez',
    ];
    final yy = (anoCompetencia % 100).toString().padLeft(2, '0');
    return '${abr[mesIndex]}/$yy';
  }

  /// Soma mês a mês de todas as linhas (linha TOTAL do PDF).
  static List<double> somarMensaisColunas(
    List<HospitalSgs2025Linha> linhas,
    bool comRh,
  ) {
    final acc = List<double>.filled(12, 0);
    for (final h in linhas) {
      final m = comRh ? h.mensaisComRh : h.mensaisSemRh;
      for (var i = 0; i < 12; i++) {
        acc[i] += m[i];
      }
    }
    return acc;
  }

  /// Total anual consolidado (soma dos 12 meses após empilhar as linhas).
  ///
  /// Mesma base do rodapé «TOTAL COM RH / SEM RH» da tabela, do bloco «Totais apurados»
  /// e da coluna «% do total». Não usar [totalGeralComRhOficial] em paralelo — evita
  /// divergência visual entre o quadro de totais e a soma das linhas da tabela.
  static double totalAnualConsolidadoLinhas(
    List<HospitalSgs2025Linha> linhas,
    bool comRh,
  ) {
    return somarMensaisColunas(linhas, comRh)
        .fold<double>(0, (a, b) => a + b);
  }

  /// Siglas usadas no PDF / gabinete para exportação.
  static String siglaOficialRelatorio(String chave) {
    switch (chave) {
      case 'alta_floresta':
        return 'HRAFAS';
      case 'caceres_sede':
        return 'HRCAC';
      case 'caceres_anexo_i':
        return 'ANEXO';
      case 'colider':
        return 'HRCOL';
      case 'rondonopolis':
        return 'HRROO';
      case 'sinop':
        return 'HRSIN';
      case 'sorriso':
        return 'HRSOR';
      case 'metropolitano':
        return 'HEM';
      case 'santa_casa':
        return 'HESC';
      default:
        return chave.toUpperCase();
    }
  }

  /// Tenta sigla e, em seguida, o nome (para bater com o cadastro real).
  static String? chaveHospitalPorCadastro(String? sigla, String nomeUnidade) {
    final s = sigla?.trim();
    if (s != null && s.isNotEmpty) {
      final nk = _norm(s);
      final porSigla = _siglaParaChave[nk];
      if (porSigla != null) return porSigla;
    }
    return chaveHospital(nomeUnidade);
  }

  /// Linha do relatório de referência para o nome de unidade informado, se reconhecido.
  static HospitalSgs2025Linha? linhaPorNomeUnidade(String nomeUnidade) {
    final k = chaveHospital(nomeUnidade);
    if (k == null) return null;
    return _porChave[k];
  }

  /// Preferir em telas com [UnidadeHospitalarModel] (nome + sigla).
  static HospitalSgs2025Linha? linhaPorCadastro(String? sigla, String nome) {
    final k = chaveHospitalPorCadastro(sigla, nome);
    if (k == null) return null;
    return _porChave[k];
  }

  /// `true` quando [linhas] contém exatamente os 9 hospitais do PDF (chaves
  /// distintas), permitindo usar totais/médias oficiais do relatório.
  static bool coberturaCompletaPdf(List<HospitalSgs2025Linha> linhas) {
    if (linhas.length != _porChave.length) return false;
    final keys = linhas.map((e) => e.chave).toSet();
    return keys.length == _porChave.length && keys.containsAll(_porChave.keys);
  }

  /// Agrega [linhas] (escopo selecionado). Se [usarTotaisOficiais] e houver
  /// cobertura completa dos 9 hospitais, usa os totais/médias do PDF.
  static DadosAgregadosSgs2025 agregar(
    List<HospitalSgs2025Linha> linhas,
    bool comRh, {
    bool usarTotaisOficiais = false,
  }) {
    assert(linhas.isNotEmpty);
    final mensais = List<double>.filled(12, 0);
    for (final h in linhas) {
      final m = comRh ? h.mensaisComRh : h.mensaisSemRh;
      for (var i = 0; i < 12; i++) {
        mensais[i] += m[i];
      }
    }
    final total = mensais.fold<double>(0, (a, b) => a + b);
    final media = total / 12.0;
    if (usarTotaisOficiais && coberturaCompletaPdf(linhas)) {
      return DadosAgregadosSgs2025(
        mensais: comRh ? mensaisAgregadosComRh : mensaisAgregadosSemRh,
        totalGeral: comRh ? totalGeralComRhOficial : totalGeralSemRhOficial,
        mediaMensal: comRh ? mediaMensalComRhOficial : mediaMensalSemRhOficial,
      );
    }
    return DadosAgregadosSgs2025(
      mensais: mensais,
      totalGeral: total,
      mediaMensal: media,
    );
  }
}

/// Uma linha hospitalar do PDF (custos mensais COM RH e SEM RH).
class HospitalSgs2025Linha {
  HospitalSgs2025Linha({
    required this.chave,
    required this.nomePdf,
    required this.mensaisComRh,
    required this.mensaisSemRh,
  });

  final String chave;
  final String nomePdf;
  final List<double> mensaisComRh;
  final List<double> mensaisSemRh;

  double totalAnual(bool comRh) {
    final m = comRh ? mensaisComRh : mensaisSemRh;
    return m.fold<double>(0, (a, b) => a + b);
  }
}

class DadosAgregadosSgs2025 {
  DadosAgregadosSgs2025({
    required this.mensais,
    required this.totalGeral,
    required this.mediaMensal,
  });

  final List<double> mensais;
  final double totalGeral;
  final double mediaMensal;
}

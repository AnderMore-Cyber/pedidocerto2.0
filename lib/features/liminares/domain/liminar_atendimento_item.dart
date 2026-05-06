import 'package:uuid/uuid.dart';

import 'liminar_busca_leito.dart';
import 'liminar_faixa_etaria.dart';
import 'liminar_home_care_form.dart';

/// Tipo de linha solicitada na liminar (evidência do que foi deferido).
enum LiminarAtendimentoTipo {
  procedimentoSigtap,
  procedimentoCustom,
  consulta,
  cirurgia,
  acolhimento,
  medicamentoCatmed,
  medicamentoSigtap,
  /// Medicamento cadastrado manualmente (fora CATMED/SIGTAP) — requer revisão técnica.
  medicamentoManualRevisao,
  /// Insumo / material (cadastro manual ou legado com código CATMAT).
  insumoCatmat,
  homeCare,
  /// Busca por leito (CNES) — pasta 2 ATCRUE.
  buscaLeito,
  /// Transferência hospitalar — pasta 2 ATCRUE (Procedimento).
  transferenciaHospitalar,
}

/// Faixa etária informada em consultas (independente do foco da especialidade no catálogo).
enum FaixaEtariaConsulta {
  adulto,
  pediatrica,
  neonatal,
}

extension FaixaEtariaConsultaX on FaixaEtariaConsulta {
  String get labelPt {
    switch (this) {
      case FaixaEtariaConsulta.adulto:
        return 'Adulto';
      case FaixaEtariaConsulta.pediatrica:
        return 'Pediátrica';
      case FaixaEtariaConsulta.neonatal:
        return 'Neonatal';
    }
  }

  String get dbValue {
    switch (this) {
      case FaixaEtariaConsulta.adulto:
        return 'adulto';
      case FaixaEtariaConsulta.pediatrica:
        return 'pediatrica';
      case FaixaEtariaConsulta.neonatal:
        return 'neonatal';
    }
  }

  static FaixaEtariaConsulta? fromDb(String? v) {
    if (v == null || v.isEmpty) return null;
    switch (v.toLowerCase()) {
      case 'adulto':
        return FaixaEtariaConsulta.adulto;
      case 'pediatrica':
      case 'pediátrica':
        return FaixaEtariaConsulta.pediatrica;
      case 'neonatal':
        return FaixaEtariaConsulta.neonatal;
      default:
        return null;
    }
  }
}

/// Faixa do modal **Consulta** alinhada ao paciente (DN ou faixa da liminar/cadastro).
/// Retorna `null` se o usuário deve escolher manualmente no dropdown.
FaixaEtariaConsulta? faixaConsultaTravadaParaPaciente({
  required DateTime referencia,
  DateTime? pacienteDataNascimento,
  FaixaEtariaLiminar? faixaCadastroOuLiminarSemDn,
}) {
  if (pacienteDataNascimento != null) {
    final n = DateTime(
      pacienteDataNascimento.year,
      pacienteDataNascimento.month,
      pacienteDataNascimento.day,
    );
    final r = DateTime(referencia.year, referencia.month, referencia.day);
    if (!r.isBefore(n)) {
      final dias = r.difference(n).inDays;
      if (dias < 28) return FaixaEtariaConsulta.neonatal;
    }
    final idade = FaixaEtariaLiminar.idadeNaData(pacienteDataNascimento, referencia);
    if (idade < 0) return FaixaEtariaConsulta.adulto;
    if (idade < 18) return FaixaEtariaConsulta.pediatrica;
    return FaixaEtariaConsulta.adulto;
  }
  if (faixaCadastroOuLiminarSemDn != null) {
    switch (faixaCadastroOuLiminarSemDn) {
      case FaixaEtariaLiminar.crianca:
      case FaixaEtariaLiminar.adolescente:
        return FaixaEtariaConsulta.pediatrica;
      case FaixaEtariaLiminar.adulto:
      case FaixaEtariaLiminar.idoso:
        return FaixaEtariaConsulta.adulto;
    }
  }
  return null;
}

extension LiminarAtendimentoTipoX on LiminarAtendimentoTipo {
  String get dbValue {
    switch (this) {
      case LiminarAtendimentoTipo.procedimentoSigtap:
        return 'procedimento_sigtap';
      case LiminarAtendimentoTipo.procedimentoCustom:
        return 'procedimento_custom';
      case LiminarAtendimentoTipo.consulta:
        return 'consulta';
      case LiminarAtendimentoTipo.cirurgia:
        return 'cirurgia';
      case LiminarAtendimentoTipo.acolhimento:
        return 'acolhimento';
      case LiminarAtendimentoTipo.medicamentoCatmed:
        return 'medicamento_catmed';
      case LiminarAtendimentoTipo.medicamentoSigtap:
        return 'medicamento_sigtap';
      case LiminarAtendimentoTipo.medicamentoManualRevisao:
        return 'medicamento_manual_revisao';
      case LiminarAtendimentoTipo.insumoCatmat:
        return 'insumo_catmat';
      case LiminarAtendimentoTipo.homeCare:
        return 'home_care';
      case LiminarAtendimentoTipo.buscaLeito:
        return 'busca_leito';
      case LiminarAtendimentoTipo.transferenciaHospitalar:
        return 'transferencia_hospitalar';
    }
  }

  static LiminarAtendimentoTipo? fromDb(String? v) {
    if (v == null || v.isEmpty) return null;
    switch (v) {
      case 'procedimento_sigtap':
        return LiminarAtendimentoTipo.procedimentoSigtap;
      case 'procedimento_custom':
        return LiminarAtendimentoTipo.procedimentoCustom;
      case 'consulta':
        return LiminarAtendimentoTipo.consulta;
      case 'cirurgia':
        return LiminarAtendimentoTipo.cirurgia;
      case 'acolhimento':
        return LiminarAtendimentoTipo.acolhimento;
      case 'medicamento_catmed':
        return LiminarAtendimentoTipo.medicamentoCatmed;
      case 'medicamento_sigtap':
        return LiminarAtendimentoTipo.medicamentoSigtap;
      case 'medicamento_manual_revisao':
        return LiminarAtendimentoTipo.medicamentoManualRevisao;
      case 'insumo_catmat':
        return LiminarAtendimentoTipo.insumoCatmat;
      case 'home_care':
        return LiminarAtendimentoTipo.homeCare;
      case 'busca_leito':
        return LiminarAtendimentoTipo.buscaLeito;
      case 'transferencia_hospitalar':
        return LiminarAtendimentoTipo.transferenciaHospitalar;
      default:
        return null;
    }
  }
}

/// Item persistido em `liminares.atendimento_itens_json`.
class LiminarAtendimentoItem {
  LiminarAtendimentoItem({
    required this.id,
    required this.tipo,
    /// Quando `false`, o item não entra na competência atual (ex.: após transferência para outra pasta).
    this.competenciaAtiva = true,
    /// Quando preenchido (1–5), sobrescreve a pasta de competência padrão do [tipo].
    this.pastaCompetenciaNumero,
    this.coProcedimento,
    this.noProcedimento,
    this.customProcedimentoId,
    this.customProcedimentoNome,
    this.especialidadeId,
    this.especialidadeNome,
    this.faixaConsulta,
    this.cirurgiaDescricao,
    this.acolhimentoAreaTitulo,
    this.acolhimentoSubitem,
    this.catmedCodigoSiag,
    this.catmedDescritivo,
    this.catmatCodigoItem,
    this.catmatDescricaoItem,
    this.catmatCodigoPdm,
    this.catmatNomePdm,
    this.catmatCodigoNcm,
    this.homeCareJson,
    this.buscaLeitoJson,
  });

  final String id;
  final LiminarAtendimentoTipo tipo;
  /// Quando `false`, mantido só para histórico após [copyNovaCompetenciaNaPasta].
  final bool competenciaAtiva;
  /// Pasta de assessoramento efetiva (1–5); `null` = derivar do [tipo].
  final int? pastaCompetenciaNumero;
  final String? coProcedimento;
  final String? noProcedimento;
  final String? customProcedimentoId;
  final String? customProcedimentoNome;
  final String? especialidadeId;
  final String? especialidadeNome;
  final FaixaEtariaConsulta? faixaConsulta;
  final String? cirurgiaDescricao;
  /// Quando [tipo] é [LiminarAtendimentoTipo.acolhimento].
  final String? acolhimentoAreaTitulo;
  final String? acolhimentoSubitem;
  /// Quando [tipo] é [LiminarAtendimentoTipo.medicamentoCatmed] ou [LiminarAtendimentoTipo.medicamentoManualRevisao].
  final String? catmedCodigoSiag;
  final String? catmedDescritivo;
  /// Quando [tipo] é [LiminarAtendimentoTipo.insumoCatmat] — código CATMAT (legado); vazio em cadastro só por texto.
  final String? catmatCodigoItem;
  final String? catmatDescricaoItem;
  final String? catmatCodigoPdm;
  final String? catmatNomePdm;
  final String? catmatCodigoNcm;
  /// Quando [tipo] é [LiminarAtendimentoTipo.homeCare] — payload [LiminarHomeCareForm].
  final Map<String, dynamic>? homeCareJson;
  /// Quando [tipo] é [LiminarAtendimentoTipo.buscaLeito] — payload [LiminarBuscaLeitoSelecao].
  final Map<String, dynamic>? buscaLeitoJson;

  LiminarHomeCareForm? get homeCareForm {
    if (tipo != LiminarAtendimentoTipo.homeCare || homeCareJson == null) return null;
    try {
      return LiminarHomeCareForm.fromJson(Map<String, dynamic>.from(homeCareJson!));
    } catch (_) {
      return null;
    }
  }

  LiminarBuscaLeitoSelecao? get buscaLeitoSelecao {
    if (tipo != LiminarAtendimentoTipo.buscaLeito || buscaLeitoJson == null) return null;
    try {
      return LiminarBuscaLeitoSelecao.fromJson(Map<String, dynamic>.from(buscaLeitoJson!));
    } catch (_) {
      return null;
    }
  }

  String get displayLabel {
    switch (tipo) {
      case LiminarAtendimentoTipo.procedimentoSigtap:
        final c = coProcedimento ?? '';
        final n = noProcedimento ?? '';
        if (c.isEmpty) return n;
        return 'SIGTAP $c — $n';
      case LiminarAtendimentoTipo.procedimentoCustom:
        return 'Fora SIGTAP: ${customProcedimentoNome ?? '—'}';
      case LiminarAtendimentoTipo.consulta:
        final faixa = faixaConsulta?.labelPt ?? '';
        final esp = especialidadeNome ?? '—';
        return faixa.isEmpty ? 'Consulta: $esp' : 'Consulta: $esp · $faixa';
      case LiminarAtendimentoTipo.cirurgia:
        return 'Cirurgia: ${cirurgiaDescricao ?? '—'}';
      case LiminarAtendimentoTipo.acolhimento:
        final a = acolhimentoAreaTitulo ?? '';
        final s = acolhimentoSubitem ?? '';
        if (a.isEmpty) return 'Acolhimento: $s';
        return 'Acolhimento: $a — $s';
      case LiminarAtendimentoTipo.medicamentoCatmed:
        final c = catmedCodigoSiag ?? '';
        final d = catmedDescritivo ?? '';
        if (c.isEmpty) return 'Medicamento (CATMED): $d';
        return 'Medicamento (CATMED) SIAG $c — $d';
      case LiminarAtendimentoTipo.medicamentoSigtap:
        final co = coProcedimento ?? '';
        final no = noProcedimento ?? '';
        if (co.isEmpty) return 'Medicamento (SIGTAP): $no';
        return 'Medicamento (SIGTAP) $co — $no';
      case LiminarAtendimentoTipo.medicamentoManualRevisao:
        return 'Medicamento (não padronizado — revisão): ${catmedDescritivo ?? '—'}';
      case LiminarAtendimentoTipo.insumoCatmat:
        final c = catmatCodigoItem ?? '';
        final d = (catmatDescricaoItem ?? '').trim();
        if (c.isEmpty) return 'Insumo: $d';
        return 'Insumo $c — ${d.isEmpty ? '—' : d}';
      case LiminarAtendimentoTipo.homeCare:
        final f = homeCareForm;
        if (f != null) return f.resumoParaLista();
        return 'Home Care — formulário';
      case LiminarAtendimentoTipo.buscaLeito:
        final s = buscaLeitoSelecao;
        if (s != null) return s.linhaResumo;
        return 'Busca por leito (CNES)';
      case LiminarAtendimentoTipo.transferenciaHospitalar:
        final n = customProcedimentoNome?.trim();
        if (n == null || n.isEmpty) return 'Transferência hospitalar';
        return 'Transferência hospitalar: $n';
    }
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'tipo': tipo.dbValue,
      if (!competenciaAtiva) 'competencia_ativa': false,
      if (pastaCompetenciaNumero != null &&
          pastaCompetenciaNumero! >= 1 &&
          pastaCompetenciaNumero! <= 99)
        'pasta_competencia_numero': pastaCompetenciaNumero,
      if (coProcedimento != null) 'co_procedimento': coProcedimento,
      if (noProcedimento != null) 'no_procedimento': noProcedimento,
      if (customProcedimentoId != null) 'custom_procedimento_id': customProcedimentoId,
      if (customProcedimentoNome != null) 'custom_procedimento_nome': customProcedimentoNome,
      if (especialidadeId != null) 'especialidade_id': especialidadeId,
      if (especialidadeNome != null) 'especialidade_nome': especialidadeNome,
      if (faixaConsulta != null) 'faixa_consulta': faixaConsulta!.dbValue,
      if (cirurgiaDescricao != null) 'cirurgia_descricao': cirurgiaDescricao,
      if (acolhimentoAreaTitulo != null) 'acolhimento_area': acolhimentoAreaTitulo,
      if (acolhimentoSubitem != null) 'acolhimento_subitem': acolhimentoSubitem,
      if (catmedCodigoSiag != null) 'catmed_codigo_siag': catmedCodigoSiag,
      if (catmedDescritivo != null) 'catmed_descritivo': catmedDescritivo,
      if (catmatCodigoItem != null) 'catmat_codigo_item': catmatCodigoItem,
      if (catmatDescricaoItem != null) 'catmat_descricao_item': catmatDescricaoItem,
      if (catmatCodigoPdm != null) 'catmat_codigo_pdm': catmatCodigoPdm,
      if (catmatNomePdm != null) 'catmat_nome_pdm': catmatNomePdm,
      if (catmatCodigoNcm != null) 'catmat_codigo_ncm': catmatCodigoNcm,
      if (tipo == LiminarAtendimentoTipo.medicamentoManualRevisao)
        'medicamento_revisao_tecnica': true,
      if (homeCareJson != null) 'home_care': homeCareJson,
      if (tipo == LiminarAtendimentoTipo.buscaLeito && buscaLeitoJson != null)
        'busca_leito': buscaLeitoJson,
    };
  }

  factory LiminarAtendimentoItem.fromJson(Map<String, dynamic> m) {
    final tipo = LiminarAtendimentoTipoX.fromDb(m['tipo']?.toString()) ??
        LiminarAtendimentoTipo.procedimentoSigtap;
    var id = m['id']?.toString() ?? '';
    if (id.isEmpty) id = const Uuid().v4();
    final pcRaw = m['pasta_competencia_numero'];
    final pc = pcRaw is int ? pcRaw : int.tryParse(pcRaw?.toString() ?? '');
    final pastaOk = pc != null && pc >= 1 && pc <= 99 ? pc : null;
    final ca = m['competencia_ativa'];
    final ativa = ca == null ? true : ca == true;
    return LiminarAtendimentoItem(
      id: id,
      tipo: tipo,
      competenciaAtiva: ativa,
      pastaCompetenciaNumero: pastaOk,
      coProcedimento: m['co_procedimento']?.toString(),
      noProcedimento: m['no_procedimento']?.toString(),
      customProcedimentoId: m['custom_procedimento_id']?.toString(),
      customProcedimentoNome: m['custom_procedimento_nome']?.toString(),
      especialidadeId: m['especialidade_id']?.toString(),
      especialidadeNome: m['especialidade_nome']?.toString(),
      faixaConsulta: FaixaEtariaConsultaX.fromDb(m['faixa_consulta']?.toString()),
      cirurgiaDescricao: m['cirurgia_descricao']?.toString(),
      acolhimentoAreaTitulo: m['acolhimento_area']?.toString(),
      acolhimentoSubitem: m['acolhimento_subitem']?.toString(),
      catmedCodigoSiag: m['catmed_codigo_siag']?.toString(),
      catmedDescritivo: m['catmed_descritivo']?.toString(),
      catmatCodigoItem: m['catmat_codigo_item']?.toString(),
      catmatDescricaoItem: m['catmat_descricao_item']?.toString(),
      catmatCodigoPdm: m['catmat_codigo_pdm']?.toString(),
      catmatNomePdm: m['catmat_nome_pdm']?.toString(),
      catmatCodigoNcm: m['catmat_codigo_ncm']?.toString(),
      homeCareJson: m['home_care'] is Map
          ? Map<String, dynamic>.from(m['home_care'] as Map)
          : null,
      buscaLeitoJson: m['busca_leito'] is Map
          ? Map<String, dynamic>.from(m['busca_leito'] as Map)
          : null,
    );
  }

  /// Redireciona o item para outra pasta de assessoramento (1–5), p.ex. após transferência registrada no fluxo.
  /// Mantém o mesmo [id]; congela a linha na pasta de origem após transferência.
  LiminarAtendimentoItem copyMarcandoCompetenciaInativa() {
    return LiminarAtendimentoItem(
      id: id,
      tipo: tipo,
      competenciaAtiva: false,
      pastaCompetenciaNumero: pastaCompetenciaNumero,
      coProcedimento: coProcedimento,
      noProcedimento: noProcedimento,
      customProcedimentoId: customProcedimentoId,
      customProcedimentoNome: customProcedimentoNome,
      especialidadeId: especialidadeId,
      especialidadeNome: especialidadeNome,
      faixaConsulta: faixaConsulta,
      cirurgiaDescricao: cirurgiaDescricao,
      acolhimentoAreaTitulo: acolhimentoAreaTitulo,
      acolhimentoSubitem: acolhimentoSubitem,
      catmedCodigoSiag: catmedCodigoSiag,
      catmedDescritivo: catmedDescritivo,
      catmatCodigoItem: catmatCodigoItem,
      catmatDescricaoItem: catmatDescricaoItem,
      catmatCodigoPdm: catmatCodigoPdm,
      catmatNomePdm: catmatNomePdm,
      catmatCodigoNcm: catmatCodigoNcm,
      homeCareJson: homeCareJson,
      buscaLeitoJson: buscaLeitoJson,
    );
  }

  /// Nova linha ativa na pasta de destino (novo [id]).
  LiminarAtendimentoItem copyNovaCompetenciaNaPasta(int pastaNumero) {
    assert(pastaNumero >= 1 && pastaNumero <= 99);
    return LiminarAtendimentoItem(
      id: const Uuid().v4(),
      tipo: tipo,
      competenciaAtiva: true,
      pastaCompetenciaNumero: pastaNumero,
      coProcedimento: coProcedimento,
      noProcedimento: noProcedimento,
      customProcedimentoId: customProcedimentoId,
      customProcedimentoNome: customProcedimentoNome,
      especialidadeId: especialidadeId,
      especialidadeNome: especialidadeNome,
      faixaConsulta: faixaConsulta,
      cirurgiaDescricao: cirurgiaDescricao,
      acolhimentoAreaTitulo: acolhimentoAreaTitulo,
      acolhimentoSubitem: acolhimentoSubitem,
      catmedCodigoSiag: catmedCodigoSiag,
      catmedDescritivo: catmedDescritivo,
      catmatCodigoItem: catmatCodigoItem,
      catmatDescricaoItem: catmatDescricaoItem,
      catmatCodigoPdm: catmatCodigoPdm,
      catmatNomePdm: catmatNomePdm,
      catmatCodigoNcm: catmatCodigoNcm,
      homeCareJson: homeCareJson,
      buscaLeitoJson: buscaLeitoJson,
    );
  }

  LiminarAtendimentoItem copyWithPastaCompetencia(int pastaNumero) {
    assert(pastaNumero >= 1 && pastaNumero <= 99);
    return LiminarAtendimentoItem(
      id: id,
      tipo: tipo,
      competenciaAtiva: competenciaAtiva,
      pastaCompetenciaNumero: pastaNumero,
      coProcedimento: coProcedimento,
      noProcedimento: noProcedimento,
      customProcedimentoId: customProcedimentoId,
      customProcedimentoNome: customProcedimentoNome,
      especialidadeId: especialidadeId,
      especialidadeNome: especialidadeNome,
      faixaConsulta: faixaConsulta,
      cirurgiaDescricao: cirurgiaDescricao,
      acolhimentoAreaTitulo: acolhimentoAreaTitulo,
      acolhimentoSubitem: acolhimentoSubitem,
      catmedCodigoSiag: catmedCodigoSiag,
      catmedDescritivo: catmedDescritivo,
      catmatCodigoItem: catmatCodigoItem,
      catmatDescricaoItem: catmatDescricaoItem,
      catmatCodigoPdm: catmatCodigoPdm,
      catmatNomePdm: catmatNomePdm,
      catmatCodigoNcm: catmatCodigoNcm,
      homeCareJson: homeCareJson,
      buscaLeitoJson: buscaLeitoJson,
    );
  }

  factory LiminarAtendimentoItem.procedimentoSigtap({
    required String coProcedimento,
    required String noProcedimento,
  }) {
    return LiminarAtendimentoItem(
      id: const Uuid().v4(),
      tipo: LiminarAtendimentoTipo.procedimentoSigtap,
      coProcedimento: coProcedimento,
      noProcedimento: noProcedimento,
    );
  }

  factory LiminarAtendimentoItem.procedimentoCustom({
    required String nome,
    String? customId,
  }) {
    return LiminarAtendimentoItem(
      id: const Uuid().v4(),
      tipo: LiminarAtendimentoTipo.procedimentoCustom,
      customProcedimentoId: customId,
      customProcedimentoNome: nome,
    );
  }

  factory LiminarAtendimentoItem.consulta({
    required String especialidadeId,
    required String especialidadeNome,
    required FaixaEtariaConsulta faixa,
  }) {
    return LiminarAtendimentoItem(
      id: const Uuid().v4(),
      tipo: LiminarAtendimentoTipo.consulta,
      especialidadeId: especialidadeId,
      especialidadeNome: especialidadeNome,
      faixaConsulta: faixa,
    );
  }

  factory LiminarAtendimentoItem.cirurgia({required String descricao}) {
    return LiminarAtendimentoItem(
      id: const Uuid().v4(),
      tipo: LiminarAtendimentoTipo.cirurgia,
      cirurgiaDescricao: descricao,
    );
  }

  factory LiminarAtendimentoItem.acolhimento({
    required String areaTitulo,
    required String subitem,
  }) {
    return LiminarAtendimentoItem(
      id: const Uuid().v4(),
      tipo: LiminarAtendimentoTipo.acolhimento,
      acolhimentoAreaTitulo: areaTitulo,
      acolhimentoSubitem: subitem,
    );
  }

  factory LiminarAtendimentoItem.medicamentoCatmed({
    required String codigoSiag,
    required String descricao,
  }) {
    return LiminarAtendimentoItem(
      id: const Uuid().v4(),
      tipo: LiminarAtendimentoTipo.medicamentoCatmed,
      catmedCodigoSiag: codigoSiag,
      catmedDescritivo: descricao,
    );
  }

  factory LiminarAtendimentoItem.medicamentoSigtap({
    required String coProcedimento,
    required String noProcedimento,
  }) {
    return LiminarAtendimentoItem(
      id: const Uuid().v4(),
      tipo: LiminarAtendimentoTipo.medicamentoSigtap,
      coProcedimento: coProcedimento,
      noProcedimento: noProcedimento,
    );
  }

  factory LiminarAtendimentoItem.medicamentoManualNaoPadronizado({required String descricao}) {
    return LiminarAtendimentoItem(
      id: const Uuid().v4(),
      tipo: LiminarAtendimentoTipo.medicamentoManualRevisao,
      catmedDescritivo: descricao.trim(),
    );
  }

  factory LiminarAtendimentoItem.homeCareForm(LiminarHomeCareForm form) {
    return LiminarAtendimentoItem(
      id: const Uuid().v4(),
      tipo: LiminarAtendimentoTipo.homeCare,
      homeCareJson: form.toJson(),
    );
  }

  factory LiminarAtendimentoItem.buscaLeito(LiminarBuscaLeitoSelecao selecao) {
    return LiminarAtendimentoItem(
      id: const Uuid().v4(),
      tipo: LiminarAtendimentoTipo.buscaLeito,
      buscaLeitoJson: selecao.toJson(),
    );
  }

  factory LiminarAtendimentoItem.transferenciaHospitalar({String? descricao}) {
    final d = descricao?.trim();
    return LiminarAtendimentoItem(
      id: const Uuid().v4(),
      tipo: LiminarAtendimentoTipo.transferenciaHospitalar,
      customProcedimentoNome: (d == null || d.isEmpty) ? null : d,
    );
  }

  factory LiminarAtendimentoItem.insumoCatmat({
    String codigoItem = '',
    required String descricaoItem,
    String? codigoPdm,
    String? nomePdm,
    String? codigoNcm,
  }) {
    final c = codigoItem.trim();
    return LiminarAtendimentoItem(
      id: const Uuid().v4(),
      tipo: LiminarAtendimentoTipo.insumoCatmat,
      catmatCodigoItem: c.isEmpty ? null : c,
      catmatDescricaoItem: descricaoItem.trim(),
      catmatCodigoPdm: codigoPdm?.trim().isEmpty ?? true ? null : codigoPdm!.trim(),
      catmatNomePdm: nomePdm?.trim().isEmpty ?? true ? null : nomePdm!.trim(),
      catmatCodigoNcm: codigoNcm?.trim().isEmpty ?? true ? null : codigoNcm!.trim(),
    );
  }
}

/// Duplicidade de insumo na mesma liminar: mesmo código (legado) ou mesma descrição (manual).
bool liminarItensInsumoMesmaChave(LiminarAtendimentoItem a, LiminarAtendimentoItem b) {
  if (a.tipo != LiminarAtendimentoTipo.insumoCatmat ||
      b.tipo != LiminarAtendimentoTipo.insumoCatmat) {
    return false;
  }
  final ca = (a.catmatCodigoItem ?? '').trim();
  final cb = (b.catmatCodigoItem ?? '').trim();
  if (ca.isNotEmpty && cb.isNotEmpty) return ca == cb;
  if (ca.isNotEmpty || cb.isNotEmpty) return false;
  return (a.catmatDescricaoItem ?? '').trim().toLowerCase() ==
      (b.catmatDescricaoItem ?? '').trim().toLowerCase();
}

/// Rótulo da coluna **Categoria** (alinhado ao que se pede na liminar / natureza do item).
String categoriaExibicaoLiminarItem(LiminarAtendimentoItem item) {
  switch (item.tipo) {
    case LiminarAtendimentoTipo.medicamentoCatmed:
    case LiminarAtendimentoTipo.medicamentoSigtap:
    case LiminarAtendimentoTipo.medicamentoManualRevisao:
      return 'Medicamento';
    case LiminarAtendimentoTipo.insumoCatmat:
      return 'Insumos';
    case LiminarAtendimentoTipo.procedimentoSigtap:
    case LiminarAtendimentoTipo.procedimentoCustom:
      return 'Procedimento';
    case LiminarAtendimentoTipo.acolhimento:
      return 'Acolhimento';
    case LiminarAtendimentoTipo.consulta:
      return 'Consulta';
    case LiminarAtendimentoTipo.cirurgia:
      return 'Cirurgia';
    case LiminarAtendimentoTipo.homeCare:
      return 'Home Care';
    case LiminarAtendimentoTipo.buscaLeito:
      return 'Busca por leito';
    case LiminarAtendimentoTipo.transferenciaHospitalar:
      return 'Transferência hospitalar';
  }
}

/// Ordenação na tabela única: mesma ordem dos chips principais + tipos complementares.
int ordemCategoriaLiminarItem(LiminarAtendimentoItem item) {
  switch (item.tipo) {
    case LiminarAtendimentoTipo.medicamentoCatmed:
    case LiminarAtendimentoTipo.medicamentoSigtap:
    case LiminarAtendimentoTipo.medicamentoManualRevisao:
      return 0;
    case LiminarAtendimentoTipo.insumoCatmat:
      return 1;
    case LiminarAtendimentoTipo.procedimentoSigtap:
    case LiminarAtendimentoTipo.procedimentoCustom:
    case LiminarAtendimentoTipo.buscaLeito:
    case LiminarAtendimentoTipo.transferenciaHospitalar:
      return 2;
    case LiminarAtendimentoTipo.homeCare:
      return 3;
    case LiminarAtendimentoTipo.acolhimento:
      return 4;
    case LiminarAtendimentoTipo.consulta:
      return 20;
    case LiminarAtendimentoTipo.cirurgia:
      return 21;
  }
}

/// Texto da coluna **Descrição** (sem repetir o nome da categoria).
String detalheDescricaoLiminarItem(LiminarAtendimentoItem i) {
  switch (i.tipo) {
    case LiminarAtendimentoTipo.medicamentoCatmed:
      final c = i.catmedCodigoSiag ?? '';
      final d = i.catmedDescritivo ?? '';
      return 'CATMED · SIAG $c — $d';
    case LiminarAtendimentoTipo.medicamentoSigtap:
      final co = i.coProcedimento ?? '';
      final no = i.noProcedimento ?? '';
      return 'SIGTAP (medicamento) · $co — $no';
    case LiminarAtendimentoTipo.medicamentoManualRevisao:
      return 'Não padronizado (revisão técnica) · ${i.catmedDescritivo ?? '—'}';
    case LiminarAtendimentoTipo.insumoCatmat:
      final c = i.catmatCodigoItem ?? '';
      final ncm = i.catmatCodigoNcm;
      final tail = i.catmatDescricaoItem ?? '';
      if (c.isEmpty) {
        final parts = <String>[];
        if (tail.isNotEmpty) parts.add(tail);
        if (ncm != null && ncm.isNotEmpty) parts.add('NCM $ncm');
        return parts.isEmpty ? '—' : parts.join(' · ');
      }
      final ncmTxt = (ncm != null && ncm.isNotEmpty) ? ' · NCM $ncm' : '';
      return '$c$ncmTxt — $tail';
    case LiminarAtendimentoTipo.procedimentoSigtap:
      final co = i.coProcedimento ?? '';
      final no = i.noProcedimento ?? '';
      if (co.isEmpty) return no;
      return '$co — $no';
    case LiminarAtendimentoTipo.procedimentoCustom:
      return i.customProcedimentoNome ?? '—';
    case LiminarAtendimentoTipo.consulta:
      final faixa = i.faixaConsulta?.labelPt ?? '';
      final esp = i.especialidadeNome ?? '—';
      return faixa.isEmpty ? esp : '$esp · $faixa';
    case LiminarAtendimentoTipo.cirurgia:
      return i.cirurgiaDescricao ?? '—';
    case LiminarAtendimentoTipo.acolhimento:
      final a = i.acolhimentoAreaTitulo ?? '';
      final s = i.acolhimentoSubitem ?? '';
      if (a.isEmpty) return s;
      return '$a — $s';
    case LiminarAtendimentoTipo.homeCare:
      final f = i.homeCareForm;
      if (f != null) return f.resumoParaLista();
      return 'Home Care — (dados indisponíveis)';
    case LiminarAtendimentoTipo.buscaLeito:
      final s = i.buscaLeitoSelecao;
      if (s != null) return s.linhaResumo;
      return 'Busca por leito — (dados indisponíveis)';
    case LiminarAtendimentoTipo.transferenciaHospitalar:
      final t = i.customProcedimentoNome?.trim();
      return (t == null || t.isEmpty) ? '—' : t;
  }
}

List<LiminarAtendimentoItem> liminarItensCompetenciaAtivos(
  List<LiminarAtendimentoItem> itens,
) {
  return [for (final i in itens) if (i.competenciaAtiva) i];
}

List<LiminarAtendimentoItem> parseAtendimentoItensJson(dynamic v) {
  if (v == null) return [];
  if (v is! List) return [];
  final out = <LiminarAtendimentoItem>[];
  for (final e in v) {
    if (e is! Map) continue;
    try {
      out.add(LiminarAtendimentoItem.fromJson(Map<String, dynamic>.from(e)));
    } catch (_) {}
  }
  return out;
}

List<Map<String, dynamic>> atendimentoItensToJson(List<LiminarAtendimentoItem> items) {
  return items.map((e) => e.toJson()).toList();
}

/// Texto da coluna `especialidade` (somente consultas).
String resumoEspecialidadesColuna(List<LiminarAtendimentoItem> items) {
  final nomes = items
      .where((e) => e.competenciaAtiva)
      .where((e) => e.tipo == LiminarAtendimentoTipo.consulta)
      .map((e) => e.especialidadeNome?.trim())
      .where((s) => s != null && s.isNotEmpty)
      .cast<String>()
      .toSet()
      .toList()
    ..sort();
  return nomes.join('; ');
}

/// Texto da coluna `procedimento` (todos os itens, legível em listagem).
String resumoProcedimentosColuna(List<LiminarAtendimentoItem> items) {
  final ativos = liminarItensCompetenciaAtivos(items);
  if (ativos.isEmpty) return '';
  return ativos.map((e) => e.displayLabel).join(' | ');
}

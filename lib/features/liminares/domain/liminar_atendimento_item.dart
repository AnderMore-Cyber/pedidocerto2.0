import 'package:uuid/uuid.dart';

import 'liminar_faixa_etaria.dart';

/// Tipo de linha solicitada na liminar (evidência do que foi deferido).
enum LiminarAtendimentoTipo {
  procedimentoSigtap,
  procedimentoCustom,
  consulta,
  cirurgia,
  acolhimento,
  medicamentoCatmed,
  medicamentoSigtap,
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
  });

  final String id;
  final LiminarAtendimentoTipo tipo;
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
  /// Quando [tipo] é [LiminarAtendimentoTipo.medicamentoCatmed].
  final String? catmedCodigoSiag;
  final String? catmedDescritivo;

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
    }
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'tipo': tipo.dbValue,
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
    };
  }

  factory LiminarAtendimentoItem.fromJson(Map<String, dynamic> m) {
    final tipo = LiminarAtendimentoTipoX.fromDb(m['tipo']?.toString()) ??
        LiminarAtendimentoTipo.procedimentoSigtap;
    var id = m['id']?.toString() ?? '';
    if (id.isEmpty) id = const Uuid().v4();
    return LiminarAtendimentoItem(
      id: id,
      tipo: tipo,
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
}

/// Rótulo da coluna **Categoria** (alinhado ao que se pede na liminar / natureza do item).
String categoriaExibicaoLiminarItem(LiminarAtendimentoItem item) {
  switch (item.tipo) {
    case LiminarAtendimentoTipo.medicamentoCatmed:
    case LiminarAtendimentoTipo.medicamentoSigtap:
      return 'Medicamento';
    case LiminarAtendimentoTipo.procedimentoSigtap:
    case LiminarAtendimentoTipo.procedimentoCustom:
      return 'Procedimento';
    case LiminarAtendimentoTipo.acolhimento:
      return 'Acolhimento';
    case LiminarAtendimentoTipo.consulta:
      return 'Consulta';
    case LiminarAtendimentoTipo.cirurgia:
      return 'Cirurgia';
  }
}

/// Ordenação na tabela única: mesma ordem dos chips principais + tipos complementares.
int ordemCategoriaLiminarItem(LiminarAtendimentoItem item) {
  switch (item.tipo) {
    case LiminarAtendimentoTipo.medicamentoCatmed:
    case LiminarAtendimentoTipo.medicamentoSigtap:
      return 0;
    case LiminarAtendimentoTipo.procedimentoSigtap:
    case LiminarAtendimentoTipo.procedimentoCustom:
      return 1;
    case LiminarAtendimentoTipo.acolhimento:
      return 3;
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
  }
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
  if (items.isEmpty) return '';
  return items.map((e) => e.displayLabel).join(' | ');
}

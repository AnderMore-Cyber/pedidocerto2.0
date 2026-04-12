import 'package:uuid/uuid.dart';

import 'liminar_faixa_etaria.dart';

/// Tipo de linha solicitada na liminar (evidência do que foi deferido).
enum LiminarAtendimentoTipo {
  procedimentoSigtap,
  procedimentoCustom,
  consulta,
  cirurgia,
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

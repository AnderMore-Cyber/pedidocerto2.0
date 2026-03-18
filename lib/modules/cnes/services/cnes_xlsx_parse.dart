import 'package:flutter/foundation.dart';
import 'package:spreadsheet_decoder/spreadsheet_decoder.dart';

/// Colunas por aba (ordem idêntica ao XLSX CNES).
const cnesSheetColumns = <String, List<String>>{
  'CNES_LEITOS': [
    'ano', 'mes', 'codigo_cnes', 'estabelecimento_nome', 'estabelecimento_municipio_codigo',
    'estabelecimento_municipio_nome', 'estabelecimento_regional', 'estabelecimento_macrorregiao',
    'estabelecimento_microrregiao', 'tipo_unidade', 'esfera_administrativa', 'atividade', 'natureza',
    'tipo_leito', 'especialidade', 'especialidade2', 'qtd_existente', 'qtd_sus',
  ],
  'CNES_ESTABELECIMENTOS_NOVO': [
    'ano', 'codigo_cnes', 'codigo_cnes2', 'estabelecimento_nome', 'estabelecimento_municipio_codigo',
    'estabelecimento_municipio_nome', 'estabelecimento_regional', 'estabelecimento_macrorregiao',
    'estabelecimento_microrregiao', 'vinculo_sus', 'tipo_gestao', 'esfera_administrativa', 'atividade',
    'natureza', 'clientela', 'tipo_unidade', 'turno_atendimento', 'nivel_hierarquia', 'tipo_prestador',
    'cpf_cnpj', 'razao_social', 'endereco', 'numero', 'complemento', 'bairro', 'cep', 'telefone', 'fax',
    'email', 'alvara_numero', 'alvara_data_expedicao',
    'atendimento_prestado_internacao_sus', 'atendimento_prestado_internacao_particular',
    'atendimento_prestado_internacao_seguro_proprio', 'atendimento_prestado_internacao_seguro_terceiros',
    'atendimento_prestado_ambulatorio_sus', 'atendimento_prestado_ambulatorio_particular',
    'atendimento_prestado_ambulatorio_seguro_proprio', 'atendimento_prestado_ambulatorio_seguro_terceiros',
    'atendimento_prestado_sadt_sus', 'atendimento_prestado_sadt_particular',
    'atendimento_prestado_sadt_seguro_proprio', 'atendimento_prestado_sadt_seguro_terceiros',
    'atendimento_prestado_urgencia_sus', 'atendimento_prestado_urgencia_particular',
    'atendimento_prestado_urgencia_seguro_proprio', 'atendimento_prestado_urgencia_seguro_terceiros',
    'atendimento_prestado_outros_sus', 'atendimento_prestado_outros_particular',
    'atendimento_prestado_outros_seguro_proprio', 'atendimento_prestado_outros_seguro_terceiros',
    'atendimento_prestado_vigilancia_sus', 'atendimento_prestado_vigilancia_particular',
    'atendimento_prestado_vigilancia_seguro_proprio', 'atendimento_prestado_vigilancia_seguro_terceiros',
    'atendimento_prestado_regulacao_sus', 'atendimento_prestado_regulacao_particular',
    'atendimento_prestado_regulacao_seguro_proprio', 'atendimento_prestado_regulacao_seguro_terceiros',
    'situacao_unidade', 'data_inclusao', 'data_exclusao', 'unidade_sentinela_pactuada_saude_trabalhador',
    'qtd_estabelecimento',
  ],
  'CNES_EQUIPAMENTOS_NOVO': [
    'ano', 'codigo_cnes', 'estabelecimento_nome', 'estabelecimento_municipio_codigo',
    'estabelecimento_municipio_nome', 'estabelecimento_regional', 'estabelecimento_macrorregiao',
    'estabelecimento_microrregiao', 'tipo_unidade', 'esfera_administrativa', 'equipamento_grupo',
    'equipamento_tipo', 'indicado_sus', 'qtd_existente', 'qtd_uso',
  ],
  'CNES_EQUIPESATENCAOBASICA_NOVO': [
    'ano', 'codigo_cnes', 'estabelecimento_nome', 'estabelecimento_municipio_codigo',
    'estabelecimento_municipio_nome', 'estabelecimento_regional', 'estabelecimento_macrorregiao',
    'estabelecimento_microrregiao', 'tipo_unidade', 'esfera_administrativa', 'equipe_tipo_codigo',
    'equipe_tipo', 'equipe_nome', 'area_nome', 'segmento_nome', 'segmento_tipo',
    'equipe_atende_populacao_assistida_quilombolas', 'equipe_atende_populacao_assistida_assentados',
    'equipe_atende_populacao_assistida_geral', 'equipe_atende_populacao_assistida_escola',
    'equipe_atende_populacao_assistida_indigena', 'equipe_atende_populacao_assistida_pronasci',
    'equipe_data_ativacao', 'equipe_data_desativacao', 'equipe_motivo_desativacao', 'equipe_tipo_desativacao',
    'qtd_equipes',
  ],
  'CNES_SERVICOCLASSIFICACAO_NOVO': [
    'ano', 'codigo_cnes', 'estabelecimento_nome', 'estabelecimento_municipio_codigo',
    'estabelecimento_municipio_nome', 'estabelecimento_regional', 'estabelecimento_macrorregiao',
    'estabelecimento_microrregiao', 'tipo_unidade', 'esfera_administrativa', 'servico_nome',
    'classificacao_nome', 'classificacao_tipo', 'ambulatorial_sus', 'ambulatorial_nao_sus',
    'hospitalar_sus', 'hospitalar_nao_sus', 'qtd_servico_classificacao',
  ],
};

const cnesSheetToTable = <String, String>{
  'CNES_LEITOS': 'cnes_leitos',
  'CNES_ESTABELECIMENTOS_NOVO': 'cnes_estabelecimentos_novo',
  'CNES_EQUIPAMENTOS_NOVO': 'cnes_equipamentos_novo',
  'CNES_EQUIPESATENCAOBASICA_NOVO': 'cnes_equipesatencaobasica_novo',
  'CNES_SERVICOCLASSIFICACAO_NOVO': 'cnes_servicoclassificacao_novo',
};

String _cell(dynamic v) {
  if (v == null) return '';
  if (v is num) return v.toString();
  return v.toString().trim();
}

/// Normaliza CodigoCNES para bater com CNES da unidade (evita "2604434.0" no banco).
String _normalizeCodigoCnes(String value) {
  final s = value.trim();
  if (s.isEmpty) return s;
  final n = int.tryParse(s);
  if (n != null) return n.toString();
  final d = double.tryParse(s);
  if (d != null) return d.toInt().toString();
  return s;
}

/// Parse pesado: roda em isolate no desktop/mobile; na Web roda na mesma thread.
Map<String, List<Map<String, String>>> parseCnesXlsxBytes(Uint8List bytes) {
  final decoder = SpreadsheetDecoder.decodeBytes(bytes);
  final nameMap = <String, String>{};
  for (final k in decoder.tables.keys) {
    nameMap[k.toUpperCase().trim()] = k;
  }
  final out = <String, List<Map<String, String>>>{};
  for (final entry in cnesSheetColumns.entries) {
    final sheetName = entry.key;
    final cols = entry.value;
    final actual = nameMap[sheetName.toUpperCase()];
    if (actual == null) continue;
    final rows = decoder.tables[actual]!.rows;
    if (rows.length <= 1) continue;
    final list = <Map<String, String>>[];
    for (var r = 1; r < rows.length; r++) {
      final row = rows[r];
      final map = <String, String>{};
      for (var c = 0; c < cols.length; c++) {
        final raw = c < row.length ? _cell(row[c]) : '';
        map[cols[c]] = cols[c] == 'codigo_cnes' ? _normalizeCodigoCnes(raw) : raw;
      }
      list.add(map);
    }
    out[sheetName] = list;
  }
  return out;
}

/// Decodifica fora da UI thread quando não é Web.
Future<Map<String, List<Map<String, String>>>> parseCnesXlsxAsync(Uint8List bytes) async {
  if (kIsWeb) {
    return parseCnesXlsxBytes(bytes);
  }
  return compute(parseCnesXlsxBytes, bytes);
}

import '../domain/liminar_comarca_vara_tjmt.dart';

LiminarComarcaTjmt comarcaTjmtFromRow(Map<String, dynamic> row) {
  return LiminarComarcaTjmt(
    id: row['id']?.toString() ?? '',
    codigo: (row['codigo'] as num).toInt(),
    nome: row['nome']?.toString() ?? '',
    categoria: row['categoria']?.toString() ?? 'entrancia_unica',
    latitude: _coordTjmtFromRow(row['latitude']),
    longitude: _coordTjmtFromRow(row['longitude']),
  );
}

double? _coordTjmtFromRow(dynamic v) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString());
}

LiminarVaraTjmt varaTjmtFromRow(Map<String, dynamic> row) {
  return LiminarVaraTjmt(
    id: row['id']?.toString() ?? '',
    comarcaId: row['comarca_id']?.toString() ?? '',
    nome: row['nome']?.toString() ?? '',
    sortOrder: (row['sort_order'] as num?)?.toInt() ?? 0,
    endereco: row['endereco']?.toString(),
    cidadeUfCep: row['cidade_uf_cep']?.toString(),
    telefones: row['telefones']?.toString(),
    email: row['email']?.toString(),
    horarioFuncionamento: row['horario_funcionamento']?.toString(),
    // Coluna opcional até migração: `ALTER TABLE liminar_varas_tjmt ADD COLUMN IF NOT EXISTS eh_plantao boolean NOT NULL DEFAULT false;`
    ehPlantao: row['eh_plantao'] == true,
    latitude: _coordTjmtFromRow(row['latitude']),
    longitude: _coordTjmtFromRow(row['longitude']),
  );
}

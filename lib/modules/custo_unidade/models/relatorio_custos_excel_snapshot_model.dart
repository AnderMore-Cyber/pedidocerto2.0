/// Snapshot persistido do relatório de custos hospitalares (Excel).
class RelatorioCustosExcelSnapshotModel {
  const RelatorioCustosExcelSnapshotModel({
    this.id,
    required this.usuarioId,
    required this.titulo,
    this.nomeArquivo,
    this.abaSelecionada,
    this.linhaResumoIndex,
    required this.arquivoBase64,
    this.updatedAt,
  });

  final String? id;
  final String usuarioId;
  final String titulo;
  final String? nomeArquivo;
  final String? abaSelecionada;
  final int? linhaResumoIndex;
  final String arquivoBase64;
  final DateTime? updatedAt;

  factory RelatorioCustosExcelSnapshotModel.fromJson(Map<String, dynamic> json) {
    return RelatorioCustosExcelSnapshotModel(
      id: json['id'] as String?,
      usuarioId: json['usuario_id'] as String,
      titulo: (json['titulo'] as String?) ?? '',
      nomeArquivo: json['nome_arquivo'] as String?,
      abaSelecionada: json['aba_selecionada'] as String?,
      linhaResumoIndex: json['linha_resumo_index'] as int?,
      arquivoBase64: json['arquivo_base64'] as String,
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'].toString())
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      'usuario_id': usuarioId,
      'titulo': titulo,
      'nome_arquivo': nomeArquivo,
      'aba_selecionada': abaSelecionada,
      'linha_resumo_index': linhaResumoIndex,
      'arquivo_base64': arquivoBase64,
    };
  }
}

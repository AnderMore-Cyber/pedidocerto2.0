/// Mensagem do chat institucional de suporte ao SisLiminar (texto puro).
class SisLiminarSuporteMensagem {
  const SisLiminarSuporteMensagem({
    required this.id,
    required this.criadoEm,
    required this.autorNome,
    this.autorMatricula,
    this.autorId,
    required this.texto,
    required this.ehRespostaAdministrador,
  });

  final String id;
  final DateTime criadoEm;
  final String autorNome;
  final String? autorMatricula;
  final String? autorId;
  final String texto;
  final bool ehRespostaAdministrador;
}

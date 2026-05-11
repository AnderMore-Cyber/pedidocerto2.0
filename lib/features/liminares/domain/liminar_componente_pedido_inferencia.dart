import 'liminar_assessoramento_pastas.dart';
import 'liminar_atendimento_item.dart';
import 'liminar_models.dart';

/// Categorias efetivas alinhadas ao cadastro («O que se pede na liminar»): coluna [Liminar.componente]
/// ∪ inferência pelos itens de atendimento (mesma lógica do formulário).
Set<String> componentesPedidoEfetivosLiminar(Liminar l) {
  final out = <String>{};
  final raw = l.componente?.trim() ?? '';
  if (raw.isNotEmpty) {
    for (final p in raw.split('·')) {
      final t = p.trim();
      if (t.isNotEmpty) {
        out.add(t);
      }
    }
  }
  for (final i in l.atendimentoItens) {
    switch (i.tipo) {
      case LiminarAtendimentoTipo.medicamentoCatmed:
      case LiminarAtendimentoTipo.medicamentoSigtap:
      case LiminarAtendimentoTipo.medicamentoManualRevisao:
        out.add(LiminarComponenteChipLabels.medicamento);
      case LiminarAtendimentoTipo.procedimentoSigtap:
      case LiminarAtendimentoTipo.procedimentoCustom:
      case LiminarAtendimentoTipo.cirurgia:
        out.add(LiminarComponenteChipLabels.procedimento);
      case LiminarAtendimentoTipo.consulta:
        out.add(LiminarComponenteChipLabels.especialidadeMedica);
      case LiminarAtendimentoTipo.acolhimento:
        out.add(LiminarComponenteChipLabels.acolhimento);
      case LiminarAtendimentoTipo.homeCare:
        out.add(LiminarComponenteChipLabels.homeCare);
      case LiminarAtendimentoTipo.insumoCatmat:
        out.add(LiminarComponenteChipLabels.insumos);
      case LiminarAtendimentoTipo.buscaLeito:
        out.add(LiminarComponenteChipLabels.buscaLeito);
      case LiminarAtendimentoTipo.transferenciaHospitalar:
        out.add(LiminarComponenteChipLabels.transferenciaHospitalar);
    }
  }
  return out;
}

/// Ordem de chips no cadastro (filtro e UI).
const List<String> kChipsPedidoLiminarOrdemCadastro = [
  LiminarComponenteChipLabels.medicamento,
  LiminarComponenteChipLabels.insumos,
  LiminarComponenteChipLabels.procedimento,
  LiminarComponenteChipLabels.buscaLeito,
  LiminarComponenteChipLabels.transferenciaHospitalar,
  LiminarComponenteChipLabels.homeCare,
  LiminarComponenteChipLabels.acolhimento,
  LiminarComponenteChipLabels.especialidadeMedica,
];

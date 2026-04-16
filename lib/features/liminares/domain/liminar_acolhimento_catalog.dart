/// Catálogo institucional: áreas de Acolhimento e subitens (cadastro de liminar).
class LiminarAcolhimentoArea {
  const LiminarAcolhimentoArea({
    required this.titulo,
    required this.itens,
  });

  final String titulo;
  final List<String> itens;
}

/// Ordem fixa conforme fluxo assistencial (nível 1 → nível 2).
const kLiminarAcolhimentoCatalog = <LiminarAcolhimentoArea>[
  LiminarAcolhimentoArea(
    titulo: 'Reabilitação Neurológica Adulto',
    itens: [
      'Lesões encefálicas adquiridas',
      'Miopatias, polineuropatias congênitas ou adquiridas',
      'Mielite transversa',
      'Lesões medulares',
      'Lesões e/ou malformações do sistema nervoso central',
      'Doenças degenerativas',
      'Deficiências múltiplas',
    ],
  ),
  LiminarAcolhimentoArea(
    titulo:
        'Reabilitação Infantil e Transtorno do Espectro Autista - TEA',
    itens: [
      'Suspeita ou diagnóstico de atraso no desenvolvimento associado às patologias atendidas',
      'Paralisia Cerebral com ou sem deficiência intelectual',
      'Lesões Encefálicas Adquiridas',
      'Miopatias',
      'Polineuropatias congênitas ou adquiridas',
      'Lesões Medulares congênitas ou adquiridas',
      'Lesões e/ou Malformações do sistema nervoso central',
      'Doenças degenerativas',
      'Deficiência intelectual leve e moderada',
      'Deficiências múltiplas',
      'Deficiência auditiva',
      'Patologias osteoarticulares e amputação do esqueleto apendicular',
      'Síndromes genéticas com ou sem deficiência intelectual',
      'Transtorno do Espectro do Autismo - TEA',
    ],
  ),
  LiminarAcolhimentoArea(
    titulo: 'Reabilitação Ortopédica',
    itens: [
      'Pós-Operatório Ortopédico e Traumático Geral',
      'Adolescente com alteração postural moderada ou grave sendo classificada de acordo com exame de imagem e ângulo de COBB',
      'Espondilite anquilosante',
      'Discopatia da coluna com radiação para membros inferiores e/ou superiores (hérnia de disco, espondilolistese)',
      'Fibromialgia',
      'Amputação do esqueleto apendicular',
      'Artrogripose',
    ],
  ),
  LiminarAcolhimentoArea(
    titulo: 'Reabilitação Respiratória',
    itens: [
      'Doença pulmonar obstrutiva crônica (DPOC)',
      'Asma brônquica',
      'Bronquiectasias',
      'Fibrose cística',
      'Doença pulmonar intersticial',
      'Sequelas de tuberculose pulmonar',
      'Hipertensão pulmonar',
      'Pré e pós-operatório de neoplasia do pulmão, de cirurgia torácica e transplante pulmonar',
    ],
  ),
  LiminarAcolhimentoArea(
    titulo: 'Saúde da Mama',
    itens: [
      'Terapia Individual e grupal',
    ],
  ),
  LiminarAcolhimentoArea(
    titulo: 'Nutrição',
    itens: [
      'Atendimentos — Consulta individualizada',
      'Atendimentos — Terapia Nutricional oral e enteral',
      'Serviços — Obesidades',
      'Serviços — Diabetes mellitus',
      'Serviços — Dislipidemias',
      'Serviços — Nefropatias',
      'Serviços — Desnutrição',
      'Serviços — Cardiopatias (Hipertensão Arterial)',
      'Serviços — Doenças neurológicas: adulto e infantil',
      'Serviços — Complicação do Aparelho Digestório',
      'Serviços — Câncer',
    ],
  ),
  LiminarAcolhimentoArea(
    titulo: 'Especialidades Médicas',
    itens: [
      'Consultas individuais',
      'Aplicação de Botox',
    ],
  ),
  LiminarAcolhimentoArea(
    titulo: 'Serviço Social',
    itens: [
      'Atendimento individual ou familiar',
      'Orientações para acesso aos direitos sociais',
      'Encaminhamentos para Atenção Básica em Saúde, Centros de Referência da Assistência Social',
      'Avaliação social',
      'Organização do serviço de transporte sanitário às pessoas com deficiência',
      'Inserção de usuários em reabilitação no transporte sanitário',
    ],
  ),
  LiminarAcolhimentoArea(
    titulo: 'Serviços Complementares em Reabilitação',
    itens: [
      'Bexiga neurogênica',
      'Acupuntura',
      'Hidroterapia',
      'Comunicação Alternativa',
      'Casa Terapêutica',
      'Arte terapia',
    ],
  ),
  LiminarAcolhimentoArea(
    titulo: 'Saúde Auditiva',
    itens: [
      'Consultas médicas com otorrino',
      'Avaliação com Serviço Social e fonoaudiólogas',
      'Exames de audiometria e Impedanciometria',
      'Moldes',
      'Testes',
      'Concessão de próteses auditivas',
      'Adaptação de AASI',
      'Reabilitação auditiva',
    ],
  ),
  LiminarAcolhimentoArea(
    titulo: 'Serviço de Oficina Ortopédica',
    itens: [
      'Exóprotese do esqueleto apendicular',
      'Exóprotese mamária',
      'Órtese para o tronco e para esqueleto apendicular',
      'Meio auxiliar de locomoção ou deambulação como muletas, bengalas, andador, cadeira de rodas simples (adulto e infantil) e motorizadas (adulto) e cadeira de banho (adulto)',
      'Sapatos ortopédicos',
      'Banhitas',
    ],
  ),
];

int contarItensAcolhimento(Map<String, Set<String>> map) {
  var n = 0;
  for (final s in map.values) {
    n += s.length;
  }
  return n;
}

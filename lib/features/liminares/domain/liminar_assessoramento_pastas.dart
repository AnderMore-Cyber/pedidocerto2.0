import 'liminar_atendimento_item.dart';
import 'liminar_models.dart';

/// Rótulos dos chips em «O que se pede na liminar» — alinhados a [sis_liminar_nova_liminar_dialog].
abstract final class LiminarComponenteChipLabels {
  static const medicamento = 'Medicamento';
  static const insumos = 'Insumos';
  static const procedimento = 'Procedimento';
  static const buscaLeito = 'Busca por leito';
  /// Encaminhamento à Pasta 2 · Procedimento (ATCRUE), como busca por leito.
  static const transferenciaHospitalar = 'Transferência Hospitalar';
  static const homeCare = 'Home Care';
  static const acolhimento = 'Acolhimento';
  static const especialidadeMedica = 'Especialidade Médica';
}

/// Pastas de assessoramento (competência por tipo de pedido na liminar).
enum PastaAssessoramento {
  pasta1(
    1,
    'Medicamentos e Insumos',
    'SAF',
  ),
  pasta2(
    2,
    'Procedimento',
    'ATCRUE',
  ),
  pasta3(
    3,
    'Home Care',
    'HOME CARE',
  ),
  pasta4(
    4,
    'Acolhimento',
    'CRIDAC',
  ),
  pasta5(
    5,
    'Especialidade Médica',
    'NAJ',
  );

  const PastaAssessoramento(this.numero, this.tituloAmigavel, this.setorResponsavelEncaminhamento);

  final int numero;
  final String tituloAmigavel;
  /// Setor responsável por responder ao encaminhamento desta pasta (referência operacional).
  final String setorResponsavelEncaminhamento;

  /// Marca d'água / sigla no dashboard (SAF, ATCRUE, HOME CARE, CRIDAC, NAJ).
  String get marcaDaguaAssessoramento => setorResponsavelEncaminhamento;

  /// Badge em [AlertaLiminar.tipoBadge] (filtro na tela de alertas).
  String get tipoBadge => 'Pasta $numero';

  String tituloAlertaNovoCadastro() =>
      'Nova liminar · Pasta $numero ($tituloAmigavel)';

  /// Siglas usadas só como fallback para Pasta 5 quando nenhum setor está marcado com [LiminarSetor.assessoramentoPasta] == 5.
  static const _siglasFallbackPasta5 = ['NAJ', 'UNIJUR', 'DPE', 'DPMT', 'MPMT', 'CEJUSC'];

  /// Resolve o setor de encaminhamento: cadastro dedicado (`assessoramento_pasta` == [numero]), depois fallback Pasta 5, senão texto padrão.
  String setorEncaminhamentoResolvido(List<LiminarSetor> setores) {
    LiminarSetor? firstWherePasta(int n) {
      for (final s in setores) {
        if (!s.ativo) continue;
        if (s.assessoramentoPasta == n) return s;
      }
      return null;
    }

    final dedicado = firstWherePasta(numero);
    if (dedicado != null) return dedicado.sigla.trim();

    if (this == PastaAssessoramento.pasta5) {
      for (final sig in _siglasFallbackPasta5) {
        for (final s in setores) {
          if (s.ativo && s.sigla.toUpperCase() == sig) return s.sigla.trim();
        }
      }
    }

    return setorResponsavelEncaminhamento;
  }

  String mensagemAlertaNovoCadastro({
    required String refIdentificacaoLiminar,
    required String nomePaciente,
    List<LiminarSetor> setores = const [],
    String? objetoNestaCompetencia,
  }) {
    final ref = refIdentificacaoLiminar.trim();
    final n = nomePaciente.trim();
    final setor = setorEncaminhamentoResolvido(setores);
    final obj = objetoNestaCompetencia?.trim();
    final trechoObj = (obj != null && obj.isNotEmpty)
        ? ' Objeto(s) nesta pasta: $obj.'
        : '';
    return 'Cadastro cita objetos da competência desta pasta.$trechoObj Referência: $ref · Paciente: $n. '
        'Setor de referência para encaminhamento: $setor.';
  }
}

/// Pasta adicional cadastrada em Configurações (número ≥ 6).
class LiminarPastaExtra {
  LiminarPastaExtra({
    required this.numero,
    required this.titulo,
    required this.sigla,
  });

  final int numero;
  final String titulo;
  final String sigla;

  Map<String, dynamic> toJson() => {
        'numero': numero,
        'titulo': titulo,
        'sigla': sigla,
      };

  factory LiminarPastaExtra.fromJson(Map<String, dynamic> m) {
    final nRaw = m['numero'];
    final numOk = nRaw is int ? nRaw : int.tryParse(nRaw?.toString() ?? '') ?? 0;
    return LiminarPastaExtra(
      numero: numOk,
      titulo: m['titulo']?.toString() ?? '',
      sigla: m['sigla']?.toString() ?? '',
    );
  }
}

/// Catálogo em memória: pastas 1–5 (enum) + extras (Configurações).
class LiminarPastasCatalog {
  LiminarPastasCatalog._();

  static List<LiminarPastaExtra> _extras = [];

  /// Sobrescreve título/sigla exibidos das pastas 1–5 (preferência local).
  static final Map<int, LiminarPastaExtra> _padraoOverridePorNumero = {};

  static List<LiminarPastaExtra> get extras => List.unmodifiable(_extras);

  static void setExtras(List<LiminarPastaExtra> list) {
    _extras = [...list]..sort((a, b) => a.numero.compareTo(b.numero));
  }

  /// Apenas números 1–5 com [LiminarPastaExtra.titulo] não vazio.
  static void setPadraoOverrides(List<LiminarPastaExtra> list) {
    _padraoOverridePorNumero
      ..clear()
      ..addEntries(
        [
          for (final e in list)
            if (e.numero >= 1 &&
                e.numero <= 5 &&
                e.titulo.trim().isNotEmpty)
              MapEntry(
                e.numero,
                LiminarPastaExtra(
                  numero: e.numero,
                  titulo: e.titulo.trim(),
                  sigla: e.sigla.trim(),
                ),
              ),
        ],
      );
  }

  static LiminarPastaExtra? padraoOverride(int numero) =>
      _padraoOverridePorNumero[numero];

  static List<LiminarPastaExtra> get padraoOverridesOrdenadas {
    final out = _padraoOverridePorNumero.values.toList()
      ..sort((a, b) => a.numero.compareTo(b.numero));
    return List.unmodifiable(out);
  }

  /// Próximo número livre a partir de 6 (só reserva pastas 1–5 fixas).
  static int proximoNumeroDisponivel() {
    return proximoNumeroExtraDisponivel(const {});
  }

  /// Próximo número de pasta extra (≥ 6), evitando colisão com 1–5 fixas e com pastas
  /// já atribuídas a setores no servidor (`ocupadasPorSetores`).
  ///
  /// **Não** reserva números só porque existem entradas em prefs locais: o cadastro no
  /// browser não deve «consumir» um número se o Supabase ainda não tem setor naquela pasta.
  static int proximoNumeroExtraDisponivel(Set<int> ocupadasPorSetores) {
    final used = <int>{
      for (final p in PastaAssessoramento.values) p.numero,
      ...ocupadasPorSetores,
    };
    var n = 6;
    while (used.contains(n)) {
      n++;
      if (n > 999) return 6;
    }
    return n;
  }

  static PastaAssessoramentoRef? refPorNumero(int? n) {
    if (n == null || n < 1) return null;
    for (final p in PastaAssessoramento.values) {
      if (p.numero == n) return PastaAssessoramentoRef.fromEnum(p);
    }
    for (final e in _extras) {
      if (e.numero == n) {
        return PastaAssessoramentoRef.extra(
          numero: e.numero,
          titulo: e.titulo,
          sigla: e.sigla,
        );
      }
    }
    return null;
  }

  /// Pastas 1–5 + extras, ordenadas por número.
  static List<PastaAssessoramentoRef> todasOrdenadas() {
    final out = <PastaAssessoramentoRef>[
      for (final p in PastaAssessoramento.values)
        PastaAssessoramentoRef.fromEnum(p),
      for (final e in _extras)
        PastaAssessoramentoRef.extra(
          numero: e.numero,
          titulo: e.titulo,
          sigla: e.sigla,
        ),
    ];
    out.sort((a, b) => a.numero.compareTo(b.numero));
    return out;
  }
}

/// Referência unificada à pasta (fixa 1–5 ou cadastro adicional).
class PastaAssessoramentoRef {
  const PastaAssessoramentoRef._({
    required this.numero,
    required this.tituloAmigavel,
    required String setorResponsavelEncaminhamento,
    PastaAssessoramento? builtin,
  })  : _siglaPadraoH = setorResponsavelEncaminhamento,
        _builtin = builtin;

  factory PastaAssessoramentoRef.fromEnum(PastaAssessoramento p) {
    final o = LiminarPastasCatalog.padraoOverride(p.numero);
    final tit = (o != null && o.titulo.trim().isNotEmpty)
        ? o.titulo.trim()
        : p.tituloAmigavel;
    final sig = (o != null && o.sigla.trim().isNotEmpty)
        ? o.sigla.trim()
        : p.setorResponsavelEncaminhamento;
    return PastaAssessoramentoRef._(
      numero: p.numero,
      tituloAmigavel: tit,
      setorResponsavelEncaminhamento: sig,
      builtin: p,
    );
  }

  factory PastaAssessoramentoRef.extra({
    required int numero,
    required String titulo,
    required String sigla,
  }) {
    return PastaAssessoramentoRef._(
      numero: numero,
      tituloAmigavel: titulo.trim().isEmpty ? 'Pasta $numero' : titulo.trim(),
      setorResponsavelEncaminhamento:
          sigla.trim().isEmpty ? '—' : sigla.trim(),
      builtin: null,
    );
  }

  final int numero;
  final String tituloAmigavel;
  final String _siglaPadraoH;
  final PastaAssessoramento? _builtin;

  PastaAssessoramento? get enumValueOrNull => _builtin;

  /// Alinhado ao enum: marca d'água / sigla padrão.
  String get marcaDaguaAssessoramento => _siglaPadraoH;

  String get setorResponsavelEncaminhamento => _siglaPadraoH;

  String get tipoBadge => 'Pasta $numero';

  String tituloAlertaNovoCadastro() =>
      'Nova liminar · Pasta $numero ($tituloAmigavel)';

  /// Nome nas telas e relatórios: [LiminarSetor.descricao] do setor ativo com [LiminarSetor.assessoramentoPasta]
  /// igual a [numero], se preenchida; senão [tituloAmigavel].
  String tituloParaExibicao(List<LiminarSetor> setores) {
    for (final s in setores) {
      if (!s.ativo) continue;
      if (s.assessoramentoPasta == numero) {
        final d = s.descricao.trim();
        if (d.isNotEmpty) return d;
        break;
      }
    }
    return tituloAmigavel;
  }

  String setorEncaminhamentoResolvido(List<LiminarSetor> setores) {
    if (_builtin != null) {
      return _builtin!.setorEncaminhamentoResolvido(setores);
    }
    for (final s in setores) {
      if (!s.ativo) continue;
      if (s.assessoramentoPasta == numero) return s.sigla.trim();
    }
    return _siglaPadraoH;
  }

  String mensagemAlertaNovoCadastro({
    required String refIdentificacaoLiminar,
    required String nomePaciente,
    List<LiminarSetor> setores = const [],
    String? objetoNestaCompetencia,
  }) {
    final ref = refIdentificacaoLiminar.trim();
    final n = nomePaciente.trim();
    final setor = setorEncaminhamentoResolvido(setores);
    final obj = objetoNestaCompetencia?.trim();
    final trechoObj = (obj != null && obj.isNotEmpty)
        ? ' Objeto(s) nesta pasta: $obj.'
        : '';
    return 'Cadastro cita objetos da competência desta pasta.$trechoObj Referência: $ref · Paciente: $n. '
        'Setor de referência para encaminhamento: $setor.';
  }

  @override
  bool operator ==(Object other) =>
      other is PastaAssessoramentoRef && other.numero == numero;

  @override
  int get hashCode => numero.hashCode;
}

/// Pastas citadas na liminar (`fluxoPastas`), sem repetir número.
Set<int> numerosPastasCitadasLiminar(Liminar liminar) => {
      for (final t in liminar.fluxoPastas) t.pasta.numero,
    };

/// Setor competente da liminar no cadastro de [LiminarSetor] (id gravado ou casamento por sigla).
LiminarSetor? liminarSetorCompetenteResolvido({
  required Liminar liminar,
  required List<LiminarSetor> setores,
}) {
  final sid = liminar.setorCompetenteId?.trim();
  if (sid != null && sid.isNotEmpty) {
    for (final s in setores) {
      if (s.id.trim() == sid) return s;
    }
  }
  final rotulo = (liminar.setorCompetente ?? '').trim();
  if (rotulo.isEmpty) return null;
  final rl = rotulo.toLowerCase();
  for (final s in setores) {
    if (!s.ativo) continue;
    final sig = s.sigla.trim().toLowerCase();
    if (sig.isEmpty) continue;
    if (rl == sig ||
        rl.contains('($sig)') ||
        rl.startsWith('$sig ') ||
        rl.endsWith(' $sig')) {
      return s;
    }
  }
  return null;
}

/// Responsáveis operacionais do setor competente ([LiminarSetor.responsaveisSetorUsuarioIds]).
Set<String> usuarioIdsResponsaveisSetorCompetenteLiminar({
  required Liminar liminar,
  required List<LiminarSetor> setores,
}) {
  final s = liminarSetorCompetenteResolvido(liminar: liminar, setores: setores);
  if (s == null) return {};
  return {
    for (final id in s.responsaveisSetorUsuarioIds)
      if (id.trim().isNotEmpty) id.trim(),
  };
}

/// UUIDs (`usuarios.id`) em [LiminarSetor.assessoresPastaUsuarioIds] para cada pasta citada,
/// usando apenas setores **ativos** com [LiminarSetor.assessoramentoPasta] correspondente.
///
/// Útil para listas restritas aos assessores **designados** na pasta (ex.: redistribuição).
/// Retorno vazio se não houver trilhas ou se o cadastro não tiver vínculos para aquelas pastas.
Set<String> usuarioIdsAssessoresDesignadosNasPastasDaLiminar({
  required Liminar liminar,
  required List<LiminarSetor> setores,
}) {
  final nums = numerosPastasCitadasLiminar(liminar);
  if (nums.isEmpty) return {};
  final out = <String>{};
  for (final n in nums) {
    for (final s in setores) {
      if (!s.ativo) continue;
      if (s.assessoramentoPasta != n) continue;
      for (final id in s.assessoresPastaUsuarioIds) {
        final t = id.trim();
        if (t.isNotEmpty) out.add(t);
      }
      break;
    }
  }
  return out;
}

/// UUIDs em [LiminarSetor.responsaveisSetorUsuarioIds] para cada **pasta citada** na liminar (`fluxoPastas`),
/// via setor ativo com [LiminarSetor.assessoramentoPasta] igual ao número da pasta (ex.: Pasta 1 → SAF).
///
/// É a fonte preferida para «técnico responsável pelo setor» ligado à competência citada no caso.
Set<String> usuarioIdsResponsaveisSetorNasPastasCitadasDaLiminar({
  required Liminar liminar,
  required List<LiminarSetor> setores,
}) {
  final nums = numerosPastasCitadasLiminar(liminar);
  if (nums.isEmpty) return {};
  final out = <String>{};
  for (final n in nums) {
    for (final s in setores) {
      if (!s.ativo) continue;
      if (s.assessoramentoPasta != n) continue;
      for (final id in s.responsaveisSetorUsuarioIds) {
        final t = id.trim();
        if (t.isNotEmpty) out.add(t);
      }
      break;
    }
  }
  return out;
}

/// Texto curto para UI: «Pasta 1 (SAF), Pasta 2 (ATCRUE)».
String rotuloPastasCitadasLiminarParaUi(Liminar liminar) {
  final nums = numerosPastasCitadasLiminar(liminar).toList()..sort();
  if (nums.isEmpty) return '';
  final parts = <String>[];
  for (final n in nums) {
    final r = LiminarPastasCatalog.refPorNumero(n);
    parts.add(r != null
        ? 'Pasta ${r.numero} (${r.marcaDaguaAssessoramento})'
        : 'Pasta $n');
  }
  return parts.join(', ');
}

/// Destinatários do alerta «nova liminar nesta pasta»: só o assessor **direcionado** no cadastro.
/// Quando a pasta está em «definir depois» ou sem UUID, usa [usuarioIdsQuandoSemAssessorDirecionado]
/// (gerentes/alta gestão/admin jurídico — consultados no repositório).
Set<String> destinatariosAlertaNovaLiminarNaPasta({
  required PastaAssessoramentoRef pasta,
  required Map<int, String> assessorPastaDirecionadoUsuarioId,
  required Set<int> pastasDefinirAssessorDepois,
  required Set<String> usuarioIdsQuandoSemAssessorDirecionado,
}) {
  final u = <String>{};
  final n = pasta.numero;
  if (!pastasDefinirAssessorDepois.contains(n)) {
    final id = assessorPastaDirecionadoUsuarioId[n]?.trim();
    if (id != null && id.isNotEmpty) u.add(id);
  }
  if (u.isEmpty) {
    u.addAll(usuarioIdsQuandoSemAssessorDirecionado);
  }
  return u;
}

/// Quem recebe alerta quando o assessor envia ao setor: responsáveis citados ou todo o vínculo do setor na pasta.
List<String> destinatariosAlertaEnvioAssessorAoSetor({
  required bool visivelTodoSetor,
  required List<String> destinatariosExplicitosIds,
  required List<String> responsaveisSetorIds,
  required List<String> assessoresPastaIds,
}) {
  final out = <String>{};
  if (visivelTodoSetor) {
    for (final id in responsaveisSetorIds) {
      final t = id.trim();
      if (t.isNotEmpty) out.add(t);
    }
    for (final id in assessoresPastaIds) {
      final t = id.trim();
      if (t.isNotEmpty) out.add(t);
    }
  } else {
    for (final id in destinatariosExplicitosIds) {
      final t = id.trim();
      if (t.isNotEmpty) out.add(t);
    }
  }
  return out.toList();
}

/// Linhas para `insert` em `liminar_alertas` — assessor encaminhou ao setor responsável.
List<Map<String, dynamic>> liminarAlertasEnvioAssessorAoSetorSupabaseRows({
  required String liminarId,
  required PastaAssessoramentoRef pasta,
  required String refIdentificacaoLiminar,
  required String nomePaciente,
  required NaturezaLiminar natureza,
  required String setorSigla,
  required List<String> destinatariosUsuarioIds,
}) {
  if (destinatariosUsuarioIds.isEmpty) return [];
  final extrajudicial = natureza == NaturezaLiminar.extrajudicial;
  final prefixoTitulo = extrajudicial ? '[EXTRAJUDICIAL] ' : '';
  final prefixoMsg =
      extrajudicial ? 'IMPORTANTE — Liminar EXTRAJUDICIAL (sem processo judicial CNJ). ' : '';
  final sig = setorSigla.trim();
  final titulo =
      '$prefixoTitulo${pasta.tipoBadge}: encaminhamento ao setor ($sig)';
  final msg = '$prefixoMsg'
      'O assessor da pasta (${pasta.tituloAmigavel}) enviou dados ao setor $sig. '
      'Referência: ${refIdentificacaoLiminar.trim()} · Paciente: ${nomePaciente.trim()}. '
      'Abra a liminar na aba «Fluxo e trâmites das pastas».';
  return [
    for (final raw in destinatariosUsuarioIds.toSet())
      if (raw.trim().isNotEmpty)
        <String, dynamic>{
          'liminar_id': liminarId,
          'tipo_badge': pasta.tipoBadge,
          'titulo': titulo,
          'mensagem': msg,
          'lido': false,
          'usuario_destino_id': raw.trim(),
        },
  ];
}

/// Assessores da pasta e responsáveis pelos setores vinculados a [p] (`usuarios.id`).
///
/// **Legado:** notificações passavam a incluir todos os assessores do setor na pasta.
/// Preferir [destinatariosAlertaNovaLiminarNaPasta] com assessor direcionado no cadastro.
@Deprecated('Use destinatariosAlertaNovaLiminarNaPasta / assessor na trilha.')
Set<String> usuarioIdsNotificacaoPasta(
  PastaAssessoramentoRef p,
  List<LiminarSetor> setores,
) {
  final u = <String>{};
  for (final s in setores) {
    if (!s.ativo) continue;
    if (s.assessoramentoPasta != p.numero) continue;
    for (final id in s.assessoresPastaUsuarioIds) {
      final t = id.trim();
      if (t.isNotEmpty) u.add(t);
    }
    for (final id in s.responsaveisSetorUsuarioIds) {
      final t = id.trim();
      if (t.isNotEmpty) u.add(t);
    }
  }
  return u;
}

/// Pasta de assessoramento correspondente ao tipo do item (1:1), salvo [LiminarAtendimentoItem.pastaCompetenciaNumero].
PastaAssessoramentoRef pastaAssessoramentoDoItem(LiminarAtendimentoItem i) {
  final o = i.pastaCompetenciaNumero;
  if (o != null && o >= 1) {
    final r = LiminarPastasCatalog.refPorNumero(o);
    if (r != null) return r;
  }
  switch (i.tipo) {
    case LiminarAtendimentoTipo.medicamentoCatmed:
    case LiminarAtendimentoTipo.medicamentoSigtap:
    case LiminarAtendimentoTipo.medicamentoManualRevisao:
    case LiminarAtendimentoTipo.insumoCatmat:
      return PastaAssessoramentoRef.fromEnum(PastaAssessoramento.pasta1);
    case LiminarAtendimentoTipo.procedimentoSigtap:
    case LiminarAtendimentoTipo.procedimentoCustom:
    case LiminarAtendimentoTipo.cirurgia:
    case LiminarAtendimentoTipo.buscaLeito:
    case LiminarAtendimentoTipo.transferenciaHospitalar:
      return PastaAssessoramentoRef.fromEnum(PastaAssessoramento.pasta2);
    case LiminarAtendimentoTipo.homeCare:
      return PastaAssessoramentoRef.fromEnum(PastaAssessoramento.pasta3);
    case LiminarAtendimentoTipo.acolhimento:
      return PastaAssessoramentoRef.fromEnum(PastaAssessoramento.pasta4);
    case LiminarAtendimentoTipo.consulta:
      return PastaAssessoramentoRef.fromEnum(PastaAssessoramento.pasta5);
  }
}

void _adicionarPorItem(LiminarAtendimentoItem i, Set<PastaAssessoramentoRef> out) {
  if (!i.competenciaAtiva) return;
  final o = i.pastaCompetenciaNumero;
  if (o != null && o >= 1) {
    final r = LiminarPastasCatalog.refPorNumero(o);
    if (r != null) {
      out.add(r);
      return;
    }
  }
  switch (i.tipo) {
    case LiminarAtendimentoTipo.medicamentoCatmed:
    case LiminarAtendimentoTipo.medicamentoSigtap:
    case LiminarAtendimentoTipo.medicamentoManualRevisao:
    case LiminarAtendimentoTipo.insumoCatmat:
      out.add(PastaAssessoramentoRef.fromEnum(PastaAssessoramento.pasta1));
      break;
    case LiminarAtendimentoTipo.procedimentoSigtap:
    case LiminarAtendimentoTipo.procedimentoCustom:
    case LiminarAtendimentoTipo.cirurgia:
    case LiminarAtendimentoTipo.buscaLeito:
    case LiminarAtendimentoTipo.transferenciaHospitalar:
      out.add(PastaAssessoramentoRef.fromEnum(PastaAssessoramento.pasta2));
      break;
    case LiminarAtendimentoTipo.homeCare:
      out.add(PastaAssessoramentoRef.fromEnum(PastaAssessoramento.pasta3));
      break;
    case LiminarAtendimentoTipo.acolhimento:
      out.add(PastaAssessoramentoRef.fromEnum(PastaAssessoramento.pasta4));
      break;
    case LiminarAtendimentoTipo.consulta:
      out.add(PastaAssessoramentoRef.fromEnum(PastaAssessoramento.pasta5));
      break;
  }
}

void _adicionarPorComponenteGravado(String? componente, Set<PastaAssessoramentoRef> out) {
  if (componente == null || componente.trim().isEmpty) return;
  final partes = componente.split('·').map((e) => e.trim()).where((e) => e.isNotEmpty);
  for (final p in partes) {
    if (p == LiminarComponenteChipLabels.medicamento || p == LiminarComponenteChipLabels.insumos) {
      out.add(PastaAssessoramentoRef.fromEnum(PastaAssessoramento.pasta1));
    }
    if (p == LiminarComponenteChipLabels.procedimento ||
        p == LiminarComponenteChipLabels.buscaLeito ||
        p == LiminarComponenteChipLabels.transferenciaHospitalar) {
      out.add(PastaAssessoramentoRef.fromEnum(PastaAssessoramento.pasta2));
    }
    if (p == LiminarComponenteChipLabels.homeCare) {
      out.add(PastaAssessoramentoRef.fromEnum(PastaAssessoramento.pasta3));
    }
    if (p == LiminarComponenteChipLabels.acolhimento) {
      out.add(PastaAssessoramentoRef.fromEnum(PastaAssessoramento.pasta4));
    }
    if (p == LiminarComponenteChipLabels.especialidadeMedica) {
      out.add(PastaAssessoramentoRef.fromEnum(PastaAssessoramento.pasta5));
    }
  }
}

/// Pastas aplicáveis a partir dos itens de atendimento e, se não houver itens,
/// do campo `componente` gravado na liminar (ex.: legado antes de `atendimento_itens_json`).
///
/// Com itens cadastrados, só entram pastas onde ainda existe pedido — após transferir
/// competência entre pastas, a pasta de origem deixa de aparecer em fluxos e trâmites.
Set<PastaAssessoramentoRef> pastasAssessoramentoParaLiminar(Liminar l) {
  final out = <PastaAssessoramentoRef>{};
  for (final i in l.atendimentoItens) {
    _adicionarPorItem(i, out);
  }
  if (out.isNotEmpty) return out;
  _adicionarPorComponenteGravado(l.componente, out);
  return out;
}

/// Pastas adicionais (≥ 6) vindas das preferências locais fundidas com números
/// já usados em liminares carregadas (fluxo ou competência), para o catálogo
/// reconhecer tudo o que existe na base em memória.
List<LiminarPastaExtra> mergePastasExtrasComUsoNasLiminares(
  List<LiminarPastaExtra> preferencias,
  Iterable<Liminar> liminares,
) {
  final byNum = <int, LiminarPastaExtra>{};
  for (final l in liminares) {
    final ns = <int>{
      ...numerosPastasCitadasLiminar(l),
      for (final p in pastasAssessoramentoParaLiminar(l)) p.numero,
    };
    for (final n in ns) {
      if (n < 6) continue;
      byNum.putIfAbsent(
        n,
        () => LiminarPastaExtra(numero: n, titulo: 'Pasta $n', sigla: ''),
      );
    }
  }
  for (final e in preferencias) {
    if (e.numero >= 6) {
      byNum[e.numero] = e;
    }
  }
  final out = byNum.values.toList()
    ..sort((a, b) => a.numero.compareTo(b.numero));
  return out;
}

/// Liminar «usa» a pasta se ela aparece no fluxo persistido ou na competência derivada.
bool liminarRegistraUsoDaPastaNumero(Liminar liminar, int pastaNumero) {
  if (pastaNumero < 1) return false;
  if (numerosPastasCitadasLiminar(liminar).contains(pastaNumero)) {
    return true;
  }
  return pastasAssessoramentoParaLiminar(liminar)
      .any((p) => p.numero == pastaNumero);
}

int contarLiminaresQueRegistramPastaNumero(
  Iterable<Liminar> liminares,
  int pastaNumero,
) {
  var c = 0;
  for (final l in liminares) {
    if (liminarRegistraUsoDaPastaNumero(l, pastaNumero)) c++;
  }
  return c;
}

/// Cor ARGB para faixa do histórico/PDF por pasta.
int corPrimariaHistoricoPorPastaNumero(int? pastaNumero) {
  if (pastaNumero == null || pastaNumero < 1) {
    return 0xFF334155;
  }
  if (pastaNumero <= 5) {
    return switch (pastaNumero) {
      1 => 0xFF9333EA,
      2 => 0xFF0F766E,
      3 => 0xFF4F46E5,
      4 => 0xFFEA580C,
      5 => 0xFF64748B,
      _ => 0xFF334155,
    };
  }
  const extras = <int>[
    0xFF0D9488,
    0xFFB45309,
    0xFF7E22CE,
    0xFF0369A1,
    0xFFBE123C,
    0xFF4D7C0F,
  ];
  return extras[(pastaNumero - 6) % extras.length];
}

/// Durante o cadastro (antes de existir [Liminar] persistida com `componente`).
Set<PastaAssessoramentoRef> pastasAssessoramentoParaCadastroDto(LiminarCadastroDto dto) {
  final out = <PastaAssessoramentoRef>{};
  for (final i in dto.atendimentoItens) {
    _adicionarPorItem(i, out);
  }
  _adicionarPorComponenteGravado(dto.componente, out);
  return out;
}

/// Mesma regra que [pastasAssessoramentoParaLiminar], a partir de listas soltas (ex.: mock ao transferir item).
Set<PastaAssessoramentoRef> pastasAssessoramentoParaItensEComponente(
  List<LiminarAtendimentoItem> itens,
  String? componente,
) {
  final out = <PastaAssessoramentoRef>{};
  for (final i in itens) {
    _adicionarPorItem(i, out);
  }
  if (out.isNotEmpty) return out;
  _adicionarPorComponenteGravado(componente, out);
  return out;
}

/// Linhas para `insert` em `liminar_alertas` (Supabase).
List<Map<String, dynamic>> liminarAlertasPastasAssessoramentoSupabaseRows({
  required String liminarId,
  required String refIdentificacaoLiminar,
  required String nomePaciente,
  required Set<PastaAssessoramentoRef> pastas,
  List<LiminarSetor> setores = const [],
  LiminarCadastroDto? dtoResumoObjeto,
  required Map<int, String> assessorPastaDirecionadoUsuarioId,
  required Set<int> pastasDefinirAssessorDepois,
  required Set<String> usuarioIdsQuandoSemAssessorDirecionado,
}) {
  if (pastas.isEmpty) return [];
  final out = <Map<String, dynamic>>[];
  for (final p in pastas) {
    final objeto = dtoResumoObjeto == null
        ? null
        : resumoObjetosPedidosNaCadastroDto(dtoResumoObjeto, p);
    final base = <String, dynamic>{
      'liminar_id': liminarId,
      'tipo_badge': p.tipoBadge,
      'titulo': p.tituloAlertaNovoCadastro(),
      'mensagem': p.mensagemAlertaNovoCadastro(
        refIdentificacaoLiminar: refIdentificacaoLiminar,
        nomePaciente: nomePaciente,
        setores: setores,
        objetoNestaCompetencia: objeto,
      ),
      'lido': false,
    };
    final uids = destinatariosAlertaNovaLiminarNaPasta(
      pasta: p,
      assessorPastaDirecionadoUsuarioId: assessorPastaDirecionadoUsuarioId,
      pastasDefinirAssessorDepois: pastasDefinirAssessorDepois,
      usuarioIdsQuandoSemAssessorDirecionado: usuarioIdsQuandoSemAssessorDirecionado,
    );
    for (final uid in uids) {
      final t = uid.trim();
      if (t.isEmpty) continue;
      out.add({
        ...base,
        'usuario_destino_id': t,
      });
    }
  }
  return out;
}

/// Alertas ao concluir transferência de competência de um item para [pastaDestino].
List<Map<String, dynamic>> liminarAlertasTransferenciaCompetenciaItemSupabaseRows({
  required String liminarId,
  required PastaAssessoramentoRef pastaDestino,
  required String refIdentificacaoLiminar,
  required String nomePaciente,
  required String itemResumo,
  required String usuarioTransferiuNome,
  String? assessorPastaDestinoUsuarioId,
  required Set<String> usuarioIdsQuandoSemAssessorDirecionado,
}) {
  final titulo = 'Competência transferida · ${pastaDestino.tipoBadge}';
  final msg =
      '${refIdentificacaoLiminar.trim()} — ${nomePaciente.trim()}: o item «${itemResumo.trim()}» passou a esta pasta '
      '(transferência registrada por ${usuarioTransferiuNome.trim()}).';
  final base = <String, dynamic>{
    'liminar_id': liminarId,
    'tipo_badge': pastaDestino.tipoBadge,
    'titulo': titulo,
    'mensagem': msg,
    'lido': false,
  };
  final uids = <String>{};
  final aid = assessorPastaDestinoUsuarioId?.trim();
  if (aid != null && aid.isNotEmpty) uids.add(aid);
  if (uids.isEmpty) uids.addAll(usuarioIdsQuandoSemAssessorDirecionado);
  return [
    for (final uid in uids)
      if (uid.trim().isNotEmpty)
        <String, dynamic>{
          ...base,
          'usuario_destino_id': uid.trim(),
        },
  ];
}

/// Número da pasta conforme [AlertaLiminar.tipoBadge], ex.: `Pasta 1`.
int? numeroPastaPorTipoBadge(String tipoBadge) {
  final t = tipoBadge.trim();
  final m = RegExp(r'Pasta\s+(\d+)', caseSensitive: false).firstMatch(t);
  if (m != null) {
    final n = int.tryParse(m.group(1)!);
    if (n != null && n >= 1 && n <= 99) return n;
  }
  for (final p in PastaAssessoramento.values) {
    if (p.tipoBadge == t) return p.numero;
  }
  return null;
}

/// Texto do(s) objeto(s) pedido(s) **nesta** competência (alertas, POP, listagens por pasta).
String resumoObjetosPedidosNaPasta(Liminar l, PastaAssessoramentoRef pasta) {
  final itens = l.atendimentoItens.where((i) {
    if (!i.competenciaAtiva) return false;
    return pastaAssessoramentoDoItem(i) == pasta;
  }).toList();
  if (itens.isNotEmpty) {
    return resumoProcedimentosColuna(itens).trim();
  }
  final cobre = pastasAssessoramentoParaLiminar(l);
  if (!cobre.contains(pasta)) return '';
  if (cobre.length == 1) {
    final p = l.procedimento.trim();
    if (p.isNotEmpty) return p;
    return NaturezaLiminar.fromDb(l.natureza).labelPt;
  }
  return '';
}

/// Resumo de pedidos para uma pasta usando os mesmos dados do cadastro novo (persistência antes do [Liminar] completo).
String resumoObjetosPedidosNaCadastroDto(
    LiminarCadastroDto dto, PastaAssessoramentoRef pasta,) {
  final itens = dto.atendimentoItens.where((i) {
    if (!i.competenciaAtiva) return false;
    return pastaAssessoramentoDoItem(i) == pasta;
  }).toList();
  if (itens.isNotEmpty) {
    return resumoProcedimentosColuna(itens).trim();
  }
  final cobre = pastasAssessoramentoParaCadastroDto(dto);
  if (!cobre.contains(pasta)) return '';
  if (cobre.length == 1) {
    return dto.natureza.labelPt;
  }
  return '';
}

/// Pastas de competência citadas na liminar (fichas, alertas «Fluxo», impressão resumida).
String textoResumoPastasCitadas(Liminar l) {
  final pastas = pastasAssessoramentoParaLiminar(l).toList()
    ..sort((a, b) => a.numero.compareTo(b.numero));
  if (pastas.isEmpty) return '';
  return pastas
      .map((p) =>
          '${p.tipoBadge} (${p.marcaDaguaAssessoramento}) · ${p.tituloAmigavel}')
      .join('; ');
}

/// Objeto do pedido em toda a liminar (itens ativos + fallback do cadastro resumido).
String resumoObjetoPedidoLiminarIntegral(Liminar l) {
  final r = resumoProcedimentosColuna(l.atendimentoItens).trim();
  if (r.isNotEmpty) return r;
  final esp = l.especialidade.trim();
  final proc = l.procedimento.trim();
  if (esp.isNotEmpty || proc.isNotEmpty) {
    final parts = <String>[];
    if (esp.isNotEmpty) parts.add('Especialidade: $esp');
    if (proc.isNotEmpty) parts.add('Procedimento: $proc');
    return parts.join(' · ');
  }
  final cobre = pastasAssessoramentoParaLiminar(l);
  if (cobre.length == 1) {
    return NaturezaLiminar.fromDb(l.natureza).labelPt;
  }
  return '';
}

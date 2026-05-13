import 'liminar_faixa_etaria.dart';
import 'liminar_models.dart';

/// Filtro por sexo nos chips do banco de pacientes.
enum PacienteFiltroKpiSexo {
  todos,
  masculino,
  feminino,
  naoInformado,
}

/// Filtro por faixa etária (idade pela DN ou faixa cadastral sem DN).
enum PacienteFiltroKpiFaixa {
  todos,
  crianca,
  adolescente,
  adulto,
  idoso,
  /// Sem data de nascimento e sem faixa etária informada no cadastro.
  cadastroIncompleto,
}

/// Contagens para o painel KPI (sempre sobre o mesmo recorte: busca em texto ou todos).
class LiminarPacientesKpiResumo {
  const LiminarPacientesKpiResumo({
    required this.total,
    required this.masculino,
    required this.feminino,
    required this.sexoNaoInformado,
    required this.crianca,
    required this.adolescente,
    required this.adulto,
    required this.idoso,
    required this.cadastroIncompleto,
  });

  final int total;
  final int masculino;
  final int feminino;
  final int sexoNaoInformado;
  final int crianca;
  final int adolescente;
  final int adulto;
  final int idoso;
  final int cadastroIncompleto;

  static LiminarPacientesKpiResumo calcular(Iterable<LiminarPaciente> pacientes) {
    final list = pacientes is List<LiminarPaciente>
        ? pacientes
        : List<LiminarPaciente>.from(pacientes);
    var m = 0, f = 0, ni = 0;
    var cr = 0, adol = 0, ad = 0, id = 0, inc = 0;
    for (final p in list) {
      final sx = p.sexo.trim().toUpperCase();
      if (sx == 'M') {
        m++;
      } else if (sx == 'F') {
        f++;
      } else {
        ni++;
      }

      final faixa = _faixaParaKpi(p);
      switch (faixa) {
        case _KpiFaixaInterna.crianca:
          cr++;
          break;
        case _KpiFaixaInterna.adolescente:
          adol++;
          break;
        case _KpiFaixaInterna.adulto:
          ad++;
          break;
        case _KpiFaixaInterna.idoso:
          id++;
          break;
        case _KpiFaixaInterna.incompleto:
          inc++;
          break;
      }
    }
    return LiminarPacientesKpiResumo(
      total: list.length,
      masculino: m,
      feminino: f,
      sexoNaoInformado: ni,
      crianca: cr,
      adolescente: adol,
      adulto: ad,
      idoso: id,
      cadastroIncompleto: inc,
    );
  }

  /// JSON para integração / cópia na UI (apenas tipos serializáveis).
  Map<String, dynamic> toJson() => <String, dynamic>{
        'total': total,
        'masculino': masculino,
        'feminino': feminino,
        'sexo_nao_informado': sexoNaoInformado,
        'crianca': crianca,
        'adolescente': adolescente,
        'adulto': adulto,
        'idoso': idoso,
        'cadastro_incompleto_sem_dn_faixa': cadastroIncompleto,
      };
}

enum _KpiFaixaInterna { crianca, adolescente, adulto, idoso, incompleto }

_KpiFaixaInterna _faixaParaKpi(LiminarPaciente p) {
  final ref = DateTime.now();
  if (p.dataNascimento != null) {
    final i = FaixaEtariaLiminar.inferirPorDataNascimento(p.dataNascimento!, ref);
    switch (i) {
      case FaixaEtariaLiminar.crianca:
        return _KpiFaixaInterna.crianca;
      case FaixaEtariaLiminar.adolescente:
        return _KpiFaixaInterna.adolescente;
      case FaixaEtariaLiminar.adulto:
        return _KpiFaixaInterna.adulto;
      case FaixaEtariaLiminar.idoso:
        return _KpiFaixaInterna.idoso;
    }
  }
  final cad = p.faixaEtariaCadastroSemDn;
  if (cad == null) return _KpiFaixaInterna.incompleto;
  switch (cad) {
    case FaixaEtariaLiminar.crianca:
      return _KpiFaixaInterna.crianca;
    case FaixaEtariaLiminar.adolescente:
      return _KpiFaixaInterna.adolescente;
    case FaixaEtariaLiminar.adulto:
      return _KpiFaixaInterna.adulto;
    case FaixaEtariaLiminar.idoso:
      return _KpiFaixaInterna.idoso;
  }
}

/// Aplica filtros dos chips sobre o recorte já carregado (busca + universo).
bool liminarPacientePassaFiltrosKpi(
  LiminarPaciente p, {
  required PacienteFiltroKpiSexo sexo,
  required PacienteFiltroKpiFaixa faixa,
}) {
  if (sexo != PacienteFiltroKpiSexo.todos) {
    final sx = p.sexo.trim().toUpperCase();
    final ok = switch (sexo) {
      PacienteFiltroKpiSexo.todos => true,
      PacienteFiltroKpiSexo.masculino => sx == 'M',
      PacienteFiltroKpiSexo.feminino => sx == 'F',
      PacienteFiltroKpiSexo.naoInformado => sx != 'M' && sx != 'F',
    };
    if (!ok) return false;
  }
  if (faixa != PacienteFiltroKpiFaixa.todos) {
    final internal = _faixaParaKpi(p);
    final ok = switch (faixa) {
      PacienteFiltroKpiFaixa.todos => true,
      PacienteFiltroKpiFaixa.crianca => internal == _KpiFaixaInterna.crianca,
      PacienteFiltroKpiFaixa.adolescente =>
        internal == _KpiFaixaInterna.adolescente,
      PacienteFiltroKpiFaixa.adulto => internal == _KpiFaixaInterna.adulto,
      PacienteFiltroKpiFaixa.idoso => internal == _KpiFaixaInterna.idoso,
      PacienteFiltroKpiFaixa.cadastroIncompleto =>
        internal == _KpiFaixaInterna.incompleto,
    };
    if (!ok) return false;
  }
  return true;
}

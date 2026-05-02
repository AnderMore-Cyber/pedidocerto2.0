import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../../../modules/usuarios/models/usuario_model.dart';
import '../../../../modules/usuarios/repositories/usuario_repository.dart';
import '../../data/liminares_repository.dart';
import '../../domain/liminar_assessoramento_pastas.dart';
import '../../domain/liminar_atendimento_item.dart';
import '../../domain/liminar_busca_normalizar.dart';
import '../../domain/liminar_fluxo_pasta.dart';
import '../../domain/liminar_models.dart';
import '../../domain/liminar_rules.dart';
import '../../domain/sis_liminar_visibilidade.dart';
import '../../data/sis_liminar_acesso_efetivo.dart';
import '../sis_liminar_theme.dart';
import '../widgets/sis_liminar_ajuda_campo.dart';

/// Origem da abertura: define se a tela foca assessores, responsáveis ou a equipe completa.
enum SisLiminarPastaEquipeContexto {
  /// Painel de assessoramento / rotas sem atalho: mostra setor, responsáveis e assessores.
  equipeCompleta,
  /// Menu lateral «Pastas» (vínculo como assessor da pasta).
  focoAssessoresPasta,
  /// Menu lateral «Setores» (vínculo como responsável pelo setor).
  focoResponsaveisSetor,
}

String? _nomeUsuario(List<UsuarioModel> usuarios, String? id) {
  if (id == null || id.isEmpty) return null;
  for (final u in usuarios) {
    if (u.id == id) return u.nome;
  }
  return null;
}

LiminarTrilhaPasta? _trilhaPara(Liminar l, PastaAssessoramento pasta) {
  for (final t in l.fluxoPastas) {
    if (t.pasta == pasta) return t;
  }
  return null;
}

/// Chave estável para agrupar: id do assessor ou buckets especiais.
String _chaveAgrupamento(Liminar l, PastaAssessoramento pasta) {
  final t = _trilhaPara(l, pasta);
  if (t == null) return '__sem__';
  if (t.definirAssessorPastaDepois) return '__definir__';
  final id = t.assessorDirecionadoUsuarioId?.trim();
  if (id != null && id.isNotEmpty) return id;
  return '__sem__';
}

String _rotuloAgrupamento(String chave, List<UsuarioModel> usuarios) {
  switch (chave) {
    case '__definir__':
      return 'Definir assessor depois';
    case '__sem__':
      return 'Sem direcionamento no cadastro';
    default:
      return _nomeUsuario(usuarios, chave) ?? chave;
  }
}

String _resumoObjetoLiminar(Liminar l) {
  final itens = resumoProcedimentosColuna(l.atendimentoItens).trim();
  if (itens.isNotEmpty) {
    return itens.length > 220 ? '${itens.substring(0, 217)}…' : itens;
  }
  final p = l.procedimento.trim();
  if (p.isNotEmpty) return p;
  return NaturezaLiminar.fromDb(l.natureza).labelPt;
}

/// Carga de trabalho nesta competência (`statusParaExibicao`).
class _KpiCargaCompetencia {
  const _KpiCargaCompetencia({
    required this.total,
    required this.cumpridas,
    required this.emAtraso,
  });

  final int total;
  final int cumpridas;
  final int emAtraso;

  int get percentualCumpridas =>
      total <= 0 ? 0 : ((100 * cumpridas / total).round());
}

_KpiCargaCompetencia _kpisLiminarLista(
    Iterable<Liminar> lista, DateTime agora,) {
  var total = 0;
  var cumpridas = 0;
  var atrasadas = 0;
  for (final l in lista) {
    total++;
    final st = statusParaExibicao(l, agora);
    if (st == StatusLiminar.cumprida) cumpridas++;
    if (st == StatusLiminar.atrasada) atrasadas++;
  }
  return _KpiCargaCompetencia(
    total: total,
    cumpridas: cumpridas,
    emAtraso: atrasadas,
  );
}

List<Liminar> _liminaresDirecionadasAoAssessor(
  List<Liminar> liminares,
  PastaAssessoramento pasta,
  String usuarioId,
) =>
    liminares.where((l) => _chaveAgrupamento(l, pasta) == usuarioId).toList();

/// Indica que a competência já envolveu o setor (além do assessor), para KPI de responsáveis
/// quando não há citação explícita no último envio.
bool _setorJaEngajadoNaTrilha(LiminarTrilhaPasta t) {
  if (t.encaminhouAoSetorEm != null) return true;
  if (t.tramiteUltimoEnvioAoSetorEm != null) return true;
  if (t.setorRecebeuEm != null) return true;
  if (t.setorManifestouEm != null) return true;
  final p = t.tramitePendencia?.trim().toLowerCase();
  if (p == 'setor') return true;
  return false;
}

/// Filas do responsável: somente quando ele é destinatário explícito no último envio ao setor.
/// Sem destinatários explícitos, a carga «do setor» fica só no bloco consolidado acima — não se
/// replica em cada cartão (evita o mesmo total para todos os responsáveis). Exceção: se só há
/// um responsável cadastrado, a fila compartilhada conta para ele.
List<Liminar> _liminaresNaFilaDoResponsavelSetor(
  List<Liminar> recorte,
  PastaAssessoramento pasta,
  String usuarioId,
  LiminarSetor? setorPasta,
) {
  if (setorPasta == null) return const [];
  final uid = usuarioId.trim();
  if (uid.isEmpty) return const [];
  final idsCad = setorPasta.responsaveisSetorUsuarioIds
      .map((x) => x.trim())
      .where((x) => x.isNotEmpty)
      .toList();
  if (!idsCad.contains(uid)) return const [];

  final out = <Liminar>[];
  for (final l in recorte) {
    final t = _trilhaPara(l, pasta);
    if (t == null) continue;
    final dest = t.tramiteUltimoEnvioDestinatariosResponsavelIds
        .map((x) => x.trim())
        .where((x) => x.isNotEmpty)
        .toSet();

    final bool conta;
    if (dest.isNotEmpty) {
      conta = dest.contains(uid);
    } else if (idsCad.length == 1 && idsCad.first == uid) {
      final setorMobilizado = t.tramiteUltimoEnvioVisivelTodosSetor != false ||
          _setorJaEngajadoNaTrilha(t);
      conta = setorMobilizado;
    } else {
      conta = false;
    }
    if (conta) out.add(l);
  }
  return out;
}

Widget _kpiNumerosCompetenciaLeitura(
  _KpiCargaCompetencia k, {
  bool compactar = false,
  WrapAlignment wrapAlignment = WrapAlignment.start,
}) {
  final fsTitulo = compactar ? 8.5 : 10.0;
  final fsValor = compactar ? 12.0 : 14.0;
  Widget statChip(String titulo, String valor, Color cor) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compactar ? 6 : 10,
        vertical: compactar ? 4 : 6,
      ),
      decoration: BoxDecoration(
        color: cor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: cor.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            titulo,
            style: TextStyle(
              fontSize: fsTitulo,
              fontWeight: FontWeight.w600,
              color: Colors.grey.shade700,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            valor,
            style: TextStyle(
              fontSize: fsValor,
              fontWeight: FontWeight.w800,
              color: cor.withValues(alpha: 0.95),
            ),
          ),
        ],
      ),
    );
  }

  final gap = compactar ? 6.0 : 10.0;
  return Wrap(
    spacing: gap,
    runSpacing: compactar ? 4 : gap,
    alignment: wrapAlignment,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      statChip('Total', '${k.total}', SisLiminarTheme.primaryBlue),
      statChip('Cumpridas', '${k.cumpridas}', SisLiminarTheme.success),
      statChip('Em atraso', '${k.emAtraso}', SisLiminarTheme.danger),
      statChip(
          '% cumpr.', '${k.percentualCumpridas}%', Colors.blueGrey.shade700),
    ],
  );
}

int? _diasAtrasoCorridos(Liminar l, DateTime agora) {
  final pf = l.prazoFinal;
  if (pf == null) return null;
  final hoje = DateTime(agora.year, agora.month, agora.day);
  final fim = DateTime(pf.year, pf.month, pf.day);
  if (!hoje.isAfter(fim)) return null;
  return hoje.difference(fim).inDays;
}

/// Dias corridos até o fim do dia do prazo (0 = vence hoje). `null` se vencido ou sem data.
int? _diasRestantesCorridos(Liminar l, DateTime agora) {
  final pf = l.prazoFinal;
  if (pf == null) return null;
  final hoje = DateTime(agora.year, agora.month, agora.day);
  final fim = DateTime(pf.year, pf.month, pf.day);
  if (hoje.isAfter(fim)) return null;
  return fim.difference(hoje).inDays;
}

/// Esta pasta já registrou cumprimento nesta competência; ainda há outra pasta no fluxo sem cumprimento.
bool _competenciaPastaCumpridaAguardaOutras(
  Liminar l,
  PastaAssessoramento pasta,
) {
  if (l.fluxoPastas.isEmpty) return false;
  final t = _trilhaPara(l, pasta);
  if (t == null ||
      t.situacaoCumprimento != SituacaoGeralLiminar.cumprido) {
    return false;
  }
  for (final tr in l.fluxoPastas) {
    if (tr.situacaoCumprimento != SituacaoGeralLiminar.cumprido) {
      return true;
    }
  }
  return false;
}

Widget _pillSeloPrazo({
  required String texto,
  required Color bg,
  required Color border,
  required Color fg,
}) {
  return Container(
    constraints: const BoxConstraints(maxWidth: 280),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(6),
      border: Border.all(color: border),
    ),
    child: Text(
      texto,
      textAlign: TextAlign.right,
      maxLines: 4,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        color: fg,
      ),
    ),
  );
}

/// Selo ao lado do processo: estado de cumprimento (pasta/global), depois atraso ou dias restantes.
Widget? _seloDiasPrazoLiminar(
  Liminar l,
  DateTime agora,
  PastaAssessoramento pasta,
) {
  final st = statusParaExibicao(l, agora);

  if (st == StatusLiminar.cumprida) {
    return _pillSeloPrazo(
      texto: 'Liminar cumprida',
      bg: Colors.green.shade50,
      border: Colors.green.shade200,
      fg: Colors.green.shade900,
    );
  }

  if (_competenciaPastaCumpridaAguardaOutras(l, pasta)) {
    return _pillSeloPrazo(
      texto:
          'Competência desta pasta cumprida — aguardando outras competências',
      bg: Colors.indigo.shade50,
      border: Colors.indigo.shade200,
      fg: Colors.indigo.shade900,
    );
  }

  if (st == StatusLiminar.emCumprimento) {
    return _pillSeloPrazo(
      texto: 'Em cumprimento',
      bg: Colors.blue.shade50,
      border: Colors.blue.shade200,
      fg: Colors.blue.shade900,
    );
  }

  if (_diasAtrasoCorridos(l, agora) case final d?) {
    return _pillSeloPrazo(
      texto: '$d dia(s) em atraso',
      bg: Colors.red.shade50,
      border: Colors.red.shade200,
      fg: Colors.red.shade900,
    );
  }

  final pf = l.prazoFinal;
  if (pf == null) return null;
  final rest = _diasRestantesCorridos(l, agora);
  if (rest == null) return null;
  final sem = semaforoPrazo(pf, agora);
  final Color bg;
  final Color border;
  final Color fg;
  switch (sem) {
    case 'vermelho':
      bg = Colors.orange.shade50;
      border = Colors.orange.shade200;
      fg = Colors.orange.shade900;
      break;
    case 'amarelo':
      bg = Colors.amber.shade50;
      border = Colors.amber.shade200;
      fg = Colors.amber.shade900;
      break;
    default:
      bg = Colors.green.shade50;
      border = Colors.green.shade200;
      fg = Colors.green.shade900;
  }
  final texto =
      rest == 0 ? 'Vence hoje' : '$rest dia(s) restantes';
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(6),
      border: Border.all(color: border),
    ),
    child: Text(
      texto,
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        color: fg,
      ),
    ),
  );
}

/// Último marco ou comunicação registrada **nesta pasta** (assessor da pasta vs responsável do setor).
({DateTime quando, String papelPt, String resumoPt, String? operadorNome})?
    _ultimaMovimentacaoNaPasta(
  Liminar l,
  PastaAssessoramento pasta,
) {
  LiminarTrilhaPasta? trilha;
  for (final t in l.fluxoPastas) {
    if (t.pasta.numero == pasta.numero) {
      trilha = t;
      break;
    }
  }
  final candidatos =
      <({DateTime q, String papel, String resumo, String? operador})>[];
  void add(DateTime? dt, String papel, String resumo, [String? operador]) {
    if (dt == null) return;
    final r = resumo.trim();
    candidatos.add((
      q: dt,
      papel: papel,
      resumo: r.isEmpty ? 'Registro no sistema' : r,
      operador: operador?.trim().isEmpty ?? true ? null : operador!.trim(),
    ));
  }

  if (trilha != null) {
    final t = trilha;
    add(t.assessorVisualizouEm, 'Assessor da pasta',
        'Leitura / abertura pelo assessor da pasta');
    add(t.encaminhouAoSetorEm, 'Assessor da pasta', 'Encaminhamento ao setor');
    add(t.informouAssessorDaPastaEm, 'Assessor da pasta',
        'Definição / informação do assessor da pasta');
    add(t.tramiteUltimoEnvioAoSetorEm, 'Assessor da pasta',
        'Envio ao setor (trâmite)');
    add(t.tramiteSolicitacaoAoAssessorEm, 'Responsável do setor',
        'Solicitação ao assessor (trâmite)');
    add(t.setorRecebeuEm, 'Responsável do setor',
        'Setor registrou recebimento');
    add(t.setorManifestouEm, 'Responsável do setor', 'Manifestação do setor');
    add(t.retornouAoAssessorEm, 'Responsável do setor',
        'Devolução ao assessor da pasta');
    add(t.tramiteUltimoRetornoAoAssessorEm, 'Responsável do setor',
        'Retorno ao assessor (trâmite)');
    add(t.fornecerRegistradoEm, 'Responsável do setor',
        'Registro operacional (fornecimento / estoque)');
    add(t.certidaoGeradaOperacionalEm, 'Responsável do setor',
        'Certidão operacional');
    add(t.manifestacaoAutosSpaEm, 'Responsável do setor',
        'Manifestação nos autos');
    add(t.cotacaoPrivadaEm, 'Responsável do setor', 'Cotação rede privada');
    add(t.empenhoRegistradoEm, 'Responsável do setor', 'Empenho registrado');
    add(t.depositoRegistradoEm, 'Responsável do setor', 'Depósito registrado');
    add(t.desfechoPacienteEm, 'Responsável do setor', 'Desfecho do paciente');
    add(t.manifestacaoCumprimentoParcialEm, 'Responsável do setor',
        'Manifestação de cumprimento parcial');
    add(t.cumprimentoRegistradoEm, 'Responsável do setor',
        'Cumprimento registrado nesta pasta');
    for (final c in t.comunicacaoLog) {
      final papel = c.papel.toLowerCase().trim() == 'assessor'
          ? 'Assessor da pasta'
          : 'Responsável do setor';
      var txt = c.texto.trim();
      if (txt.length > 100) txt = '${txt.substring(0, 97)}…';
      add(c.quando, papel, txt.isEmpty ? 'Comunicação registrada' : txt,
          c.usuarioNome);
    }
  }

  final prefix = 'tramite.pasta.${pasta.numero}.';
  for (final h in l.historico) {
    final campo = h.campo;
    if (campo.startsWith(prefix)) {
      final papel = _papelUltimaMovPorCampoHistorico(campo);
      var vn = h.valorNovo.trim();
      if (vn.length > 120) vn = '${vn.substring(0, 117)}…';
      add(h.quando, papel, vn.isEmpty ? campo : vn, h.usuario);
    }
  }

  if (candidatos.isEmpty) return null;
  candidatos.sort((a, b) => a.q.compareTo(b.q));
  final u = candidatos.last;
  return (
    quando: u.q,
    papelPt: u.papel,
    resumoPt: u.resumo,
    operadorNome: u.operador,
  );
}

String _papelUltimaMovPorCampoHistorico(String campo) {
  final c = campo.toLowerCase();
  if (c.contains('setor_para_assessor') ||
      c.contains('setor_inicio_sem_envio')) {
    return 'Responsável do setor';
  }
  if (c.contains('notificar_assessor') ||
      c.contains('assessor_para_setor') ||
      c.contains('envio_assessor')) {
    return 'Assessor da pasta';
  }
  return 'Responsável do setor';
}

Widget _iconeAlertaPrazoLiminar(
  Liminar l,
  DateTime agora,
  PastaAssessoramento pasta,
) {
  final st = statusParaExibicao(l, agora);
  if (st == StatusLiminar.cumprida) {
    return Tooltip(
      message: 'Liminar cumprida',
      child: Icon(Icons.check_circle_outline,
          color: Colors.green.shade700, size: 26),
    );
  }
  if (_competenciaPastaCumpridaAguardaOutras(l, pasta)) {
    return Tooltip(
      message:
          'Competência desta pasta cumprida — aguardando outras competências',
      child: Icon(Icons.hourglass_bottom,
          color: Colors.indigo.shade700, size: 26),
    );
  }
  if (st == StatusLiminar.emCumprimento) {
    return Tooltip(
      message: 'Em cumprimento',
      child:
          Icon(Icons.sync, color: Colors.blue.shade700, size: 26),
    );
  }
  final pf = l.prazoFinal;
  if (pf == null) {
    return Tooltip(
      message: 'Prazo não informado',
      child: Icon(Icons.help_outline, color: Colors.grey.shade600, size: 26),
    );
  }
  if (st == StatusLiminar.atrasada) {
    return const Tooltip(
      message: 'Prazo vencido — liminar em atraso',
      child: Text('💀', style: TextStyle(fontSize: 22, height: 1)),
    );
  }
  final sem = semaforoPrazo(pf, agora);
  if (sem == 'vermelho') {
    return Tooltip(
      message: 'Prazo vence em até 24 horas',
      child: Icon(Icons.warning_amber_rounded,
          color: Colors.red.shade700, size: 28),
    );
  }
  if (sem == 'amarelo') {
    return Tooltip(
      message: 'Prazo nos próximos dias — atenção',
      child: Icon(Icons.notification_important_outlined,
          color: Colors.orange.shade800, size: 26),
    );
  }
  return Tooltip(
    message: 'Dentro do prazo',
    child: Icon(Icons.info_outline_rounded,
        color: Colors.blueGrey.shade600, size: 24),
  );
}

enum _FiltroPrazo { todos, venceEm7Dias, vencidas }

/// Tela ao aprofundar uma pasta no painel: equipe, direcionamento e liminares (visão gerencial).
class SisLiminarPastaEquipePage extends StatefulWidget {
  const SisLiminarPastaEquipePage({
    super.key,
    required this.repo,
    required this.pasta,
    required this.onAbrirLiminar,
    this.incorporadaNoShell = false,
    this.usuarioLogado,
    this.acessoPastas,
    this.contextoAbertura = SisLiminarPastaEquipeContexto.equipeCompleta,
  });

  final LiminaresRepository repo;
  final PastaAssessoramento pasta;
  final void Function(String liminarId) onAbrirLiminar;

  /// Quando verdadeiro, não exibe [Scaffold]/AppBar (conteúdo embutido no [SisLiminarShell]).
  final bool incorporadaNoShell;

  /// Para checagem de acesso por pasta (assessor/responsável vs gerente/admin).
  final UsuarioModel? usuarioLogado;

  /// Vínculo e visão ampla após simulação (admin) ou perfil efetivo.
  final SisLiminarAcessoEfetivo? acessoPastas;

  /// Pastas (assessor) vs Setores (responsável) no shell alteram o recorte da equipe exibida.
  final SisLiminarPastaEquipeContexto contextoAbertura;

  @override
  State<SisLiminarPastaEquipePage> createState() =>
      _SisLiminarPastaEquipePageState();
}

class _SisLiminarPastaEquipePageState extends State<SisLiminarPastaEquipePage> {
  final _busca = TextEditingController();
  final _buscaEquipe = TextEditingController();
  StatusLiminar? _filtroStatus;
  _FiltroPrazo _filtroPrazo = _FiltroPrazo.todos;
  String? _filtroAssessorChave;

  /// Natureza no cadastro: quando verdadeiro, todo o recorte (painel, equipe, lista) usa só extrajudiciais.
  bool _filtroSomenteExtrajudicial = false;

  static const int _kLimPorPaginaListaPasta = 25;

  /// Lista agrupada por assessor (abaixo dos filtros): página 0-based.
  int _paginaListaPastaEquipe = 0;

  @override
  void dispose() {
    _busca.dispose();
    _buscaEquipe.dispose();
    super.dispose();
  }

  bool _passaPrazo(Liminar l, DateTime agora) {
    switch (_filtroPrazo) {
      case _FiltroPrazo.todos:
        return true;
      case _FiltroPrazo.vencidas:
        return statusParaExibicao(l, agora) == StatusLiminar.atrasada;
      case _FiltroPrazo.venceEm7Dias:
        final pf = l.prazoFinal;
        if (pf == null) return false;
        final hoje = DateTime(agora.year, agora.month, agora.day);
        final lim = hoje.add(const Duration(days: 7));
        final d = DateTime(pf.year, pf.month, pf.day);
        return !d.isBefore(hoje) && !d.isAfter(lim);
    }
  }

  /// Busca, prazo, direcionamento e natureza (cadastro) — **sem** filtro de status (para KPIs estáveis).
  List<Liminar> _filtrarExcetoStatus(List<Liminar> todos, DateTime agora) {
    final q = _busca.text.trim().toLowerCase();
    var out = todos;
    if (q.isNotEmpty) {
      out = out.where((l) {
        final pj = l.processoJudicial.trim().toLowerCase();
        final ps = l.processoSigadoc.trim().toLowerCase();
        final np = l.nomePacientesParaListagens.trim().toLowerCase();
        return pj.contains(q) || ps.contains(q) || np.contains(q);
      }).toList();
    }
    out = out.where((l) => _passaPrazo(l, agora)).toList();
    if (_filtroAssessorChave != null && _filtroAssessorChave!.isNotEmpty) {
      out = out
          .where(
              (l) => _chaveAgrupamento(l, widget.pasta) == _filtroAssessorChave)
          .toList();
    }
    if (_filtroSomenteExtrajudicial) {
      out = out
          .where((l) =>
              NaturezaLiminar.fromDb(l.natureza) ==
              NaturezaLiminar.extrajudicial)
          .toList();
    }
    return out;
  }

  List<Liminar> _aplicarFiltroStatusSomente(
      List<Liminar> lista, DateTime agora) {
    if (_filtroStatus == null) return lista;
    return lista
        .where((l) => statusParaExibicao(l, agora) == _filtroStatus)
        .toList();
  }

  void _limparFiltroStatus() {
    setState(() {
      _filtroStatus = null;
      _paginaListaPastaEquipe = 0;
    });
  }

  void _alternarFiltroStatusChip(StatusLiminar status) {
    setState(() {
      _paginaListaPastaEquipe = 0;
      if (_filtroStatus == status) {
        _filtroStatus = null;
      } else {
        _filtroStatus = status;
      }
    });
  }

  String _textoIntroEncaminhamento() {
    switch (widget.contextoAbertura) {
      case SisLiminarPastaEquipeContexto.focoAssessoresPasta:
        return 'Aberta pelo menu Pastas (vínculo como assessor da competência). '
            'Só são listados os assessores e a carga vinculada ao direcionamento no cadastro da liminar — '
            'é a mesma lógica da pasta que o assessor usa para ver o que está com ele.';
      case SisLiminarPastaEquipeContexto.focoResponsaveisSetor:
        return 'Aberta pelo menu Setores (vínculo como responsável). '
            'O bloco superior consolida o setor; cada responsável mostra apenas liminares em que foi '
            'indicado como destinatário no encaminhamento ao setor. Itens só «visíveis ao setor» sem '
            'nome aparecem no total consolidado, sem repetir o mesmo número em cada pessoa.';
      case SisLiminarPastaEquipeContexto.equipeCompleta:
        return 'Notificações ao salvar/enviar usam assessores e responsáveis cadastrados no setor. '
            'Abaixo: total do setor, fila por responsável (quando há destinatário explícito) e por assessor '
            '(direcionamento no cadastro).';
    }
  }

  Widget _kpiChipInterativo({
    required String titulo,
    required int valor,
    required Color cor,
    required bool selecionado,
    required VoidCallback onTap,
    bool habilitado = true,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: habilitado ? onTap : null,
        borderRadius: BorderRadius.circular(8),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          decoration: BoxDecoration(
            color: cor.withValues(alpha: selecionado ? 0.22 : 0.12),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: cor.withValues(alpha: selecionado ? 0.9 : 0.35),
              width: selecionado ? 2 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                titulo,
                style: TextStyle(
                  fontSize: 9.5,
                  color: Colors.grey.shade800,
                  fontWeight:
                      selecionado ? FontWeight.w800 : FontWeight.w500,
                ),
              ),
              Text(
                '$valor',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: selecionado
                      ? cor.withValues(alpha: 0.95)
                      : Colors.black87,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final df = DateFormat('dd/MM/yyyy', 'pt_BR');
    final dfDataHora = DateFormat('dd/MM/yyyy HH:mm', 'pt_BR');
    final agora = DateTime.now();

    final corpo = FutureBuilder<
          ({
            List<LiminarSetor> setores,
            List<UsuarioModel> usuarios,
          })>(
        future: () async {
          final setores =
              await widget.repo.listarSetoresLiminar(apenasAtivos: true);
          final usuarios = await UsuarioRepository().getUsuarios();
          return (setores: setores, usuarios: usuarios);
        }(),
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final setores = snap.data!.setores;
          final usuarios = snap.data!.usuarios;
          final focoAss = widget.contextoAbertura ==
              SisLiminarPastaEquipeContexto.focoAssessoresPasta;
          final focoResp = widget.contextoAbertura ==
              SisLiminarPastaEquipeContexto.focoResponsaveisSetor;
          final u = widget.usuarioLogado;
          final acc = widget.acessoPastas;
          final somenteLeitura = acc?.somenteLeitura ?? false;
          if (u != null &&
              !usuarioPodeAcessarPastaSisLiminar(
                usuario: u,
                pasta: widget.pasta,
                setores: setores,
                veTodasOverride: acc?.veTodasAsPastas,
                vinculoPastasOverride: acc?.pastasVinculoUsuario(u.id, setores),
              )) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.lock_outline,
                          size: 48, color: Colors.orange.shade800),
                      const SizedBox(height: 16),
                      Text(
                        'Acesso restrito',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleLarge
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Esta pasta (${widget.pasta.tipoBadge}) só pode ser aberta por '
                        'administrador do sistema, gerente do módulo SisLiminar ou por '
                        'quem está vinculado como assessor da pasta ou responsável do setor em Configurações.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          height: 1.45,
                          color: Colors.grey.shade800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }
          final setorPasta = () {
            for (final s in setores) {
              if (s.ativo && s.assessoramentoPasta == widget.pasta.numero) {
                return s;
              }
            }
            return null;
          }();

          final liminaresBase = widget.repo.all
              .where((l) =>
                  pastasAssessoramentoParaLiminar(l).contains(widget.pasta))
              .toList()
            ..sort((a, b) => _compareUrg(a, b, agora));

          final recorteParaKpis = _filtrarExcetoStatus(liminaresBase, agora);
          final filtradas =
              _aplicarFiltroStatusSomente(recorteParaKpis, agora);

          final porChave = <String, List<Liminar>>{};
          for (final l in filtradas) {
            final k = _chaveAgrupamento(l, widget.pasta);
            porChave.putIfAbsent(k, () => []).add(l);
          }
          final chavesOrdenadas = porChave.keys.toList()
            ..sort((a, b) => _rotuloAgrupamento(a, usuarios)
                .toLowerCase()
                .compareTo(_rotuloAgrupamento(b, usuarios).toLowerCase()));

          final ordenadasListaCompleta = <Liminar>[
            for (final ch in chavesOrdenadas)
              ..._ordenarLiminaresNoGrupoDaPasta(porChave[ch]!, agora),
          ];
          final totalListaCards = ordenadasListaCompleta.length;
          final numPaginasLista = totalListaCards == 0
              ? 1
              : ((totalListaCards - 1) ~/ _kLimPorPaginaListaPasta) + 1;
          final pagIdxLista = totalListaCards == 0
              ? 0
              : _paginaListaPastaEquipe.clamp(0, numPaginasLista - 1);
          if (pagIdxLista != _paginaListaPastaEquipe) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) {
                setState(() => _paginaListaPastaEquipe = pagIdxLista);
              }
            });
          }
          final iniLista = pagIdxLista * _kLimPorPaginaListaPasta;
          final sliceLista = totalListaCards == 0
              ? <Liminar>[]
              : ordenadasListaCompleta.sublist(
                  iniLista,
                  (iniLista + _kLimPorPaginaListaPasta) > totalListaCards
                      ? totalListaCards
                      : iniLista + _kLimPorPaginaListaPasta,
                );

          final porChavePagina = <String, List<Liminar>>{};
          for (final l in sliceLista) {
            final k = _chaveAgrupamento(l, widget.pasta);
            porChavePagina.putIfAbsent(k, () => []).add(l);
          }
          final chavesPagina = porChavePagina.keys.toList()
            ..sort((a, b) => _rotuloAgrupamento(a, usuarios).toLowerCase().compareTo(
                  _rotuloAgrupamento(b, usuarios).toLowerCase(),
                ));

          var nAtraso = 0;
          var nCump = 0;
          var nEm = 0;
          var nAg = 0;
          var nACumprir = 0;
          for (final l in recorteParaKpis) {
            switch (statusParaExibicao(l, agora)) {
              case StatusLiminar.atrasada:
                nAtraso++;
                break;
              case StatusLiminar.cumprida:
                nCump++;
                break;
              case StatusLiminar.emCumprimento:
                nEm++;
                break;
              case StatusLiminar.aguardandoManifestacao:
                nAg++;
                break;
              case StatusLiminar.aCumprir:
                nACumprir++;
                break;
            }
          }

          final chavesOpcoes = <String>{};
          for (final l in liminaresBase) {
            chavesOpcoes.add(_chaveAgrupamento(l, widget.pasta));
          }

          final kpCargaSetorNaCompetencia =
              _kpisLiminarLista(recorteParaKpis, agora);

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1480),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (somenteLeitura)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Material(
                          color: Colors.blueGrey.shade50,
                          borderRadius: BorderRadius.circular(10),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 10),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(Icons.visibility_outlined,
                                    size: 22, color: Colors.blueGrey.shade800),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'Modo somente leitura: buscas e filtros estão desativados. '
                                    'Você pode abrir processos apenas para consulta.',
                                    style: TextStyle(
                                      fontSize: 12,
                                      height: 1.35,
                                      color: Colors.blueGrey.shade900,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            'Encaminhamento e equipe',
                            style: theme.textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                        ),
                        SisLiminarAjudaCampo(
                          titulo: 'Encaminhamento e equipe',
                          texto:
                              'Mostra quem acompanha esta competência (pasta) no fluxo das liminares: '
                              'assessores jurídicos direcionados no cadastro e responsáveis pela unidade/setor '
                              'quando o processo é encaminhado ao setor. Os números refletem busca, '
                              'natureza (cadastro), filtro de prazo e direcionamento desta tela, '
                              'alinhados à lista de processos abaixo.',
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _textoIntroEncaminhamento(),
                      style: TextStyle(
                          fontSize: 12,
                          height: 1.4,
                          color: Colors.grey.shade800),
                    ),
                    const SizedBox(height: 16),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: LayoutBuilder(
                          builder: (context, c) {
                            final wide = c.maxWidth > 920;

                            final assessoresVisiveis = setorPasta == null
                                ? const <String>[]
                                : setorPasta.assessoresPastaUsuarioIds
                                    .where((uid) =>
                                        liminarFraseContemTokensBusca(
                                        _nomeUsuario(usuarios, uid) ?? '',
                                        _buscaEquipe.text))
                                    .toList();

                            final responsaveisVisiveis = setorPasta == null
                                ? const <String>[]
                                : setorPasta.responsaveisSetorUsuarioIds
                                    .where((uid) =>
                                        liminarFraseContemTokensBusca(
                                        _nomeUsuario(usuarios, uid) ??
                                            uid,
                                        _buscaEquipe.text))
                                    .toList();

                            final colunaSetorEresponsaveis = Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Setor de referência: ${widget.pasta.setorEncaminhamentoResolvido(setores)}',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700),
                                ),
                                if (setorPasta != null) ...[
                                  const SizedBox(height: 8),
                                  Text(
                                    'Sigla: ${setorPasta.sigla} · ${setorPasta.descricao}',
                                    style: TextStyle(
                                        fontSize: 13,
                                        color: Colors.grey.shade800),
                                  ),
                                ] else ...[
                                  const SizedBox(height: 8),
                                  Text(
                                    'Não há setor com pasta ${widget.pasta.numero} no cadastro — use Configurações → Setores.',
                                    style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey.shade700),
                                  ),
                                ],
                                const SizedBox(height: 12),
                                Text(
                                  'Setor · carga nesta competência (busca, natureza, prazo e direcionamento)',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.blueGrey.shade800,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                _kpiNumerosCompetenciaLeitura(
                                  kpCargaSetorNaCompetencia,
                                ),
                                const SizedBox(height: 14),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'Responsáveis do setor · fila explícita no encaminhamento',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 12,
                                          color: Colors.teal.shade900,
                                        ),
                                      ),
                                    ),
                                    SisLiminarAjudaCampo(
                                      titulo: 'Responsáveis do setor',
                                      texto:
                                          'Gestores vinculados ao setor desta pasta em Configurações. '
                                          'O KPI individual só inclui liminares em que esta pessoa foi marcada como '
                                          'destinatária no encaminhamento ao setor; o bloco «Setor» acima consolida toda a pasta.',
                                      size: 17,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Cada cartão mostra só processos em que este responsável foi indicado como '
                                  'destinatário no trâmite ao setor. O consolidado de toda a pasta continua no bloco do setor acima.',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    height: 1.35,
                                    color: Colors.grey.shade600,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                if (setorPasta == null)
                                  Text(
                                    'Cadastre o setor para listar os responsáveis com KPI aqui.',
                                    style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey.shade700),
                                  )
                                else if (setorPasta.responsaveisSetorUsuarioIds
                                    .isEmpty)
                                  Text(
                                    'Nenhum responsável cadastrado para este setor nesta pasta — '
                                    'configure em Configurações do SisLiminar.',
                                    style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.orange.shade900),
                                  )
                                else if (responsaveisVisiveis.isEmpty)
                                  Text(
                                    'Nenhum responsável corresponde à pesquisa.',
                                    style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey.shade600),
                                  )
                                else
                                  for (var i = 0;
                                      i < responsaveisVisiveis.length;
                                      i++) ...[
                                    Material(
                                      color: Colors.grey.shade50,
                                      borderRadius: BorderRadius.circular(10),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 12, vertical: 8),
                                        child: Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.center,
                                          children: [
                                            Expanded(
                                              flex: 5,
                                              child: Row(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.center,
                                                children: [
                                                  Icon(
                                                    Icons.engineering_outlined,
                                                    size: 20,
                                                    color:
                                                        Colors.teal.shade900,
                                                  ),
                                                  const SizedBox(width: 8),
                                                  Expanded(
                                                    child: Text(
                                                      _nomeUsuario(
                                                              usuarios,
                                                              responsaveisVisiveis[
                                                                  i]) ??
                                                          responsaveisVisiveis[
                                                              i],
                                                      style: const TextStyle(
                                                        fontWeight:
                                                            FontWeight.w800,
                                                        fontSize: 14,
                                                      ),
                                                      maxLines: 2,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              flex: 6,
                                              child: Align(
                                                alignment:
                                                    Alignment.centerRight,
                                                child:
                                                    _kpiNumerosCompetenciaLeitura(
                                                  _kpisLiminarLista(
                                                    _liminaresNaFilaDoResponsavelSetor(
                                                      recorteParaKpis,
                                                      widget.pasta,
                                                      responsaveisVisiveis[i],
                                                      setorPasta,
                                                    ),
                                                    agora,
                                                  ),
                                                  compactar: true,
                                                  wrapAlignment:
                                                      WrapAlignment.end,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    if (i <
                                        responsaveisVisiveis.length - 1)
                                      const SizedBox(height: 6),
                                  ],
                              ],
                            );

                            final colunaAssessores = Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'Assessores da pasta · carga no mesmo recorte da lista',
                                        style: TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 12,
                                            color: Colors.indigo.shade900),
                                      ),
                                    ),
                                    SisLiminarAjudaCampo(
                                      titulo: 'Assessores da pasta',
                                      texto:
                                          'Usuários jurídicos direcionados nesta competência no cadastro da liminar. '
                                          'Os números mostram quantos processos do recorte atual estão atribuídos a '
                                          'cada assessor pelo campo de direcionamento — o mesmo recorte dos filtros '
                                          'abaixo (busca, natureza, prazo e direcionamento).',
                                      size: 17,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                if (setorPasta == null)
                                  Text(
                                    'Após configurar o setor com esta competência em Configurações, '
                                    'os assessores com KPI aparecem aqui.',
                                    style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey.shade700),
                                  )
                                else if (setorPasta
                                    .assessoresPastaUsuarioIds.isEmpty)
                                  Text(
                                    'Nenhum assessor vinculado ao setor desta pasta — configure em '
                                    'Configurações do SisLiminar.',
                                    style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.orange.shade900),
                                  )
                                else if (assessoresVisiveis.isEmpty)
                                  Text(
                                    'Nenhum assessor corresponde à pesquisa.',
                                    style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey.shade600),
                                  )
                                else
                                  for (var i = 0;
                                      i < assessoresVisiveis.length;
                                      i++) ...[
                                    Material(
                                      color: Colors.grey.shade50,
                                      borderRadius: BorderRadius.circular(10),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 12, vertical: 8),
                                        child: Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.center,
                                          children: [
                                            Expanded(
                                              flex: 5,
                                              child: Row(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.center,
                                                children: [
                                                  Icon(
                                                    Icons
                                                        .person_search_outlined,
                                                    size: 20,
                                                    color: Colors
                                                        .indigo.shade800,
                                                  ),
                                                  const SizedBox(width: 8),
                                                  Expanded(
                                                    child: Text(
                                                      _nomeUsuario(
                                                              usuarios,
                                                              assessoresVisiveis[
                                                                  i]) ??
                                                          assessoresVisiveis[i],
                                                      style: const TextStyle(
                                                        fontWeight:
                                                            FontWeight.w800,
                                                        fontSize: 14,
                                                      ),
                                                      maxLines: 2,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              flex: 6,
                                              child: Align(
                                                alignment:
                                                    Alignment.centerRight,
                                                child:
                                                    _kpiNumerosCompetenciaLeitura(
                                                  _kpisLiminarLista(
                                                    _liminaresDirecionadasAoAssessor(
                                                      recorteParaKpis,
                                                      widget.pasta,
                                                      assessoresVisiveis[i],
                                                    ),
                                                    agora,
                                                  ),
                                                  compactar: true,
                                                  wrapAlignment:
                                                      WrapAlignment.end,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    if (i < assessoresVisiveis.length - 1)
                                      const SizedBox(height: 6),
                                  ],
                              ],
                            );

                            final campoBuscaEncaminhamento = TextField(
                              controller: _buscaEquipe,
                              readOnly: somenteLeitura,
                              decoration: InputDecoration(
                                labelText: focoAss
                                    ? 'Pesquisar assessores da pasta'
                                    : focoResp
                                        ? 'Pesquisar responsáveis do setor'
                                        : 'Pesquisar assessores ou responsáveis do setor',
                                hintText:
                                    'Várias palavras em qualquer ordem (ignora acentos)',
                                prefixIcon: const Icon(Icons.search),
                                border: const OutlineInputBorder(),
                                isDense: true,
                                suffixIcon: !somenteLeitura &&
                                        _buscaEquipe.text.isNotEmpty
                                    ? IconButton(
                                        tooltip: 'Limpar',
                                        icon: const Icon(Icons.clear),
                                        onPressed: () {
                                          _buscaEquipe.clear();
                                          setState(() {});
                                        },
                                      )
                                    : null,
                              ),
                              onChanged:
                                  somenteLeitura ? null : (_) => setState(() {}),
                            );

                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                campoBuscaEncaminhamento,
                                const SizedBox(height: 12),
                                if (wide)
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      if (!focoAss)
                                        Expanded(
                                          flex: 5,
                                          child: colunaSetorEresponsaveis,
                                        ),
                                      if (!focoAss && !focoResp)
                                        const SizedBox(width: 20),
                                      if (!focoResp)
                                        Expanded(
                                          flex: 7,
                                          child: colunaAssessores,
                                        ),
                                    ],
                                  )
                                else
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      if (!focoAss) colunaSetorEresponsaveis,
                                      if (!focoAss && !focoResp)
                                        const SizedBox(height: 14),
                                      if (!focoResp) colunaAssessores,
                                    ],
                                  ),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            'Painel da competência',
                            style: theme.textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                        ),
                        SisLiminarAjudaCampo(
                          titulo: 'Painel da competência',
                          texto:
                              'Resumo por status das liminares desta pasta, usando a mesma busca, natureza (cadastro), '
                              'filtro de prazo e direcionamento (sem o filtro de status). Toque num bloco para '
                              'restringir a lista abaixo àquele status; «Total» remove o filtro de status.',
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      somenteLeitura
                          ? 'Painel informativo: em modo leitura os filtros por status estão desativados. '
                              'Contagem com busca, natureza, prazo e direcionamento (${recorteParaKpis.length} de '
                              '${liminaresBase.length} nesta pasta).'
                          : 'Toque em um bloco para filtrar por status — o mesmo filtro do menu «Status» abaixo. '
                              'Os números do painel usam busca, natureza, prazo e direcionamento, sem o filtro de status '
                              '(${recorteParaKpis.length} de ${liminaresBase.length} nesta pasta).',
                      style:
                          TextStyle(fontSize: 12, color: Colors.grey.shade700),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _kpiChipInterativo(
                          titulo: 'Total',
                          valor: recorteParaKpis.length,
                          cor: SisLiminarTheme.primaryBlue,
                          selecionado: _filtroStatus == null,
                          habilitado: !somenteLeitura,
                          onTap: _limparFiltroStatus,
                        ),
                        _kpiChipInterativo(
                          titulo: 'Atrasadas',
                          valor: nAtraso,
                          cor: SisLiminarTheme.danger,
                          selecionado: _filtroStatus ==
                              StatusLiminar.atrasada,
                          habilitado: !somenteLeitura,
                          onTap: () => _alternarFiltroStatusChip(
                              StatusLiminar.atrasada),
                        ),
                        _kpiChipInterativo(
                          titulo: 'A cumprir',
                          valor: nACumprir,
                          cor: SisLiminarTheme.warning,
                          selecionado:
                              _filtroStatus == StatusLiminar.aCumprir,
                          habilitado: !somenteLeitura,
                          onTap: () => _alternarFiltroStatusChip(
                              StatusLiminar.aCumprir),
                        ),
                        _kpiChipInterativo(
                          titulo: 'Em cumprimento',
                          valor: nEm,
                          cor: SisLiminarTheme.purple,
                          selecionado: _filtroStatus ==
                              StatusLiminar.emCumprimento,
                          habilitado: !somenteLeitura,
                          onTap: () => _alternarFiltroStatusChip(
                              StatusLiminar.emCumprimento),
                        ),
                        _kpiChipInterativo(
                          titulo: 'Cumpridas',
                          valor: nCump,
                          cor: SisLiminarTheme.success,
                          selecionado:
                              _filtroStatus == StatusLiminar.cumprida,
                          habilitado: !somenteLeitura,
                          onTap: () => _alternarFiltroStatusChip(
                              StatusLiminar.cumprida),
                        ),
                        _kpiChipInterativo(
                          titulo: 'Aguard. manifestação',
                          valor: nAg,
                          cor: Colors.blueGrey,
                          selecionado: _filtroStatus ==
                              StatusLiminar.aguardandoManifestacao,
                          habilitado: !somenteLeitura,
                          onTap: () => _alternarFiltroStatusChip(
                              StatusLiminar.aguardandoManifestacao),
                        ),
                      ],
                    ),
                    if (_filtroStatus != null) ...[
                      const SizedBox(height: 10),
                      Material(
                        color: SisLiminarTheme.primaryBlue.withValues(
                            alpha: 0.07),
                        borderRadius: BorderRadius.circular(8),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 8),
                          child: Row(
                            children: [
                              const Icon(Icons.filter_alt_outlined,
                                  size: 18,
                                  color: SisLiminarTheme.primaryBlue),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Filtro de status: ${_filtroStatus!.labelPt}. '
                                  'Altere também pelo menu «Status» abaixo. '
                                  'Toque de novo no mesmo bloco do painel ou em «Total» para limpar.',
                                  style: TextStyle(
                                    fontSize: 12,
                                    height: 1.35,
                                    color: Colors.grey.shade800,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              if (!somenteLeitura)
                                TextButton(
                                  onPressed: _limparFiltroStatus,
                                  child: const Text('Limpar status'),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    TextField(
                      controller: _busca,
                      readOnly: somenteLeitura,
                      decoration: const InputDecoration(
                        labelText: 'Buscar (paciente, SES-PRO, CNJ)',
                        prefixIcon: Icon(Icons.search),
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      onChanged: somenteLeitura
                          ? null
                          : (_) => setState(() {
                                _paginaListaPastaEquipe = 0;
                              }),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<StatusLiminar?>(
                            key: ValueKey<StatusLiminar?>(_filtroStatus),
                            initialValue: _filtroStatus,
                            decoration: const InputDecoration(
                              labelText: 'Status',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                            items: [
                              const DropdownMenuItem<StatusLiminar?>(
                                value: null,
                                child: Text('Todos os status'),
                              ),
                              for (final s in StatusLiminar.values)
                                DropdownMenuItem(
                                  value: s,
                                  child: Text(s.labelPt),
                                ),
                            ],
                            onChanged: somenteLeitura
                                ? null
                                : (v) => setState(() {
                                      _filtroStatus = v;
                                      _paginaListaPastaEquipe = 0;
                                    }),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: DropdownButtonFormField<_FiltroPrazo>(
                            initialValue: _filtroPrazo,
                            decoration: const InputDecoration(
                              labelText: 'Prazo',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                            items: const [
                              DropdownMenuItem(
                                value: _FiltroPrazo.todos,
                                child: Text('Todos'),
                              ),
                              DropdownMenuItem(
                                value: _FiltroPrazo.venceEm7Dias,
                                child: Text('Vence em até 7 dias'),
                              ),
                              DropdownMenuItem(
                                value: _FiltroPrazo.vencidas,
                                child: Text('Atrasadas (vencidas)'),
                              ),
                            ],
                            onChanged: somenteLeitura
                                ? null
                                : (v) {
                                    if (v != null) {
                                      setState(() {
                                        _filtroPrazo = v;
                                        _paginaListaPastaEquipe = 0;
                                      });
                                    }
                                  },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String?>(
                      initialValue: _filtroAssessorChave,
                      decoration: const InputDecoration(
                        labelText: 'Direcionamento (cadastro)',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('Todos'),
                        ),
                        for (final c in chavesOpcoes.toList()
                          ..sort((a, b) => _rotuloAgrupamento(a, usuarios)
                              .compareTo(_rotuloAgrupamento(b, usuarios))))
                          DropdownMenuItem(
                            value: c,
                            child: Text(_rotuloAgrupamento(c, usuarios)),
                          ),
                      ],
                      onChanged: somenteLeitura
                          ? null
                          : (v) => setState(() {
                                _filtroAssessorChave = v;
                                _paginaListaPastaEquipe = 0;
                              }),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<bool>(
                      initialValue: _filtroSomenteExtrajudicial,
                      decoration: const InputDecoration(
                        labelText: 'Natureza (cadastro)',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      items: const [
                        DropdownMenuItem<bool>(
                          value: false,
                          child: Text('Todas (judicial e extrajudicial)'),
                        ),
                        DropdownMenuItem<bool>(
                          value: true,
                          child: Text('Apenas extrajudiciais'),
                        ),
                      ],
                      onChanged: somenteLeitura
                          ? null
                          : (v) {
                              if (v == null) return;
                              setState(() {
                                _filtroSomenteExtrajudicial = v;
                                _paginaListaPastaEquipe = 0;
                              });
                            },
                    ),
                    const SizedBox(height: 20),
                    Text(
                      focoResp
                          ? 'Liminares nesta pasta (${filtradas.length})'
                          : 'Liminares por assessor direcionado (${filtradas.length})',
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    if (filtradas.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        totalListaCards <= _kLimPorPaginaListaPasta
                            ? 'Lista paginada: até $_kLimPorPaginaListaPasta cartões por página (todas visíveis nesta página).'
                            : 'Lista paginada: até $_kLimPorPaginaListaPasta por página · '
                                'mostrando ${sliceLista.length} na página ${pagIdxLista + 1} de $numPaginasLista.',
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.35,
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    if (filtradas.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(
                          liminaresBase.isEmpty
                              ? 'Nenhuma liminar com itens desta pasta no momento.'
                              : 'Nenhum resultado com os filtros atuais.',
                          style: TextStyle(color: Colors.grey.shade600),
                        ),
                      )
                    else ...[
                      for (final ch in chavesPagina) ...[
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6, top: 10),
                          child: Row(
                            children: [
                              Icon(Icons.folder_shared_outlined,
                                  size: 18, color: Colors.indigo.shade800),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _rotuloAgrupamento(ch, usuarios),
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 14),
                                ),
                              ),
                              Text(
                                (() {
                                  final tot = porChave[ch]?.length ?? 0;
                                  final vis =
                                      porChavePagina[ch]?.length ?? 0;
                                  return vis >= tot
                                      ? '$tot'
                                      : '$vis / $tot';
                                })(),
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Colors.grey.shade700,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        for (final l in _ordenarLiminaresNoGrupoDaPasta(
                            porChavePagina[ch]!, agora))
                          Builder(
                            builder: (ctx) {
                              final destaque =
                                  liminarEmDestaqueAtencaoAssessorNaPasta(
                                      l, widget.pasta);
                              return Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            elevation: destaque ? 1.5 : 0,
                            color: destaque ? Colors.amber.shade50 : null,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                              side: destaque
                                  ? BorderSide(
                                      color: Colors.amber.shade700, width: 2)
                                  : BorderSide(
                                      color: Colors.black12.withValues(
                                          alpha: 0.06),
                                    ),
                            ),
                            child: InkWell(
                              onTap: () => widget.onAbrirLiminar(l.id),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 10),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _iconeAlertaPrazoLiminar(l, agora, widget.pasta),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  l.processoJudicial
                                                          .trim()
                                                          .isEmpty
                                                      ? l.processoSigadoc
                                                      : l.processoJudicial,
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w800,
                                                    fontSize: 15,
                                                  ),
                                                ),
                                              ),
                                              if (_seloDiasPrazoLiminar(
                                                      l,
                                                      agora,
                                                      widget.pasta)
                                                  case final selo?) ...[
                                                const SizedBox(width: 8),
                                                selo,
                                              ],
                                            ],
                                          ),
                                          if (destaque) ...[
                                            const SizedBox(height: 6),
                                            Align(
                                              alignment: Alignment.centerLeft,
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 8,
                                                        vertical: 4),
                                                decoration: BoxDecoration(
                                                  color: Colors.amber.shade200
                                                      .withValues(alpha: 0.55),
                                                  borderRadius:
                                                      BorderRadius.circular(6),
                                                  border: Border.all(
                                                      color: Colors
                                                          .amber.shade800),
                                                ),
                                                child: Text(
                                                  'Aguarda ação do assessor nesta pasta',
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w800,
                                                    color: Colors.amber.shade900,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                          if (l.protocoloRegistro
                                                  ?.trim()
                                                  .isNotEmpty ==
                                              true) ...[
                                            const SizedBox(height: 6),
                                            Text(
                                              'Protocolo de registro',
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                                color: Colors.grey.shade600,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Row(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.center,
                                              children: [
                                                Expanded(
                                                  child: SelectableText(
                                                    l.protocoloRegistro!.trim(),
                                                    style: TextStyle(
                                                      fontSize: 13,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      color:
                                                          Colors.grey.shade900,
                                                    ),
                                                  ),
                                                ),
                                                IconButton(
                                                  tooltip: 'Copiar protocolo',
                                                  visualDensity:
                                                      VisualDensity.compact,
                                                  padding: EdgeInsets.zero,
                                                  constraints:
                                                      const BoxConstraints(
                                                    minWidth: 34,
                                                    minHeight: 34,
                                                  ),
                                                  icon: Icon(
                                                    Icons.copy_outlined,
                                                    size: 18,
                                                    color:
                                                        Colors.grey.shade700,
                                                  ),
                                                  onPressed: () {
                                                    Clipboard.setData(
                                                      ClipboardData(
                                                        text: l.protocoloRegistro!
                                                            .trim(),
                                                      ),
                                                    );
                                                    ScaffoldMessenger.of(ctx)
                                                        .showSnackBar(
                                                      const SnackBar(
                                                        content: Text(
                                                          'Protocolo copiado',
                                                        ),
                                                        behavior:
                                                            SnackBarBehavior
                                                                .floating,
                                                        duration: Duration(
                                                          seconds: 2,
                                                        ),
                                                      ),
                                                    );
                                                  },
                                                ),
                                              ],
                                            ),
                                          ],
                                          const SizedBox(height: 4),
                                          Text(
                                            '${l.nomePacientesParaListagens} · Comarca ${l.comarca.trim()}',
                                            style:
                                                const TextStyle(fontSize: 13),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            'Objeto: ${_resumoObjetoLiminar(l)}',
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 12,
                                              height: 1.35,
                                              color: Colors.grey.shade800,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            'Prazo ${l.prazoFinal != null ? df.format(l.prazoFinal!) : "—"} · '
                                            '${statusParaExibicao(l, agora).labelPt} · '
                                            'Prioridade ${l.prioridade.labelPt}',
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: Colors.grey.shade700,
                                            ),
                                          ),
                                          if (_ultimaMovimentacaoNaPasta(
                                                  l, widget.pasta)
                                              case final mov?) ...[
                                            const SizedBox(height: 6),
                                            Text(
                                              'Última movimentação (${mov.papelPt}'
                                              '${mov.operadorNome != null ? ' · ${mov.operadorNome}' : ''}): '
                                              '${dfDataHora.format(mov.quando.toLocal())} · ${mov.resumoPt}',
                                              maxLines: 3,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 11,
                                                height: 1.35,
                                                fontWeight: FontWeight.w600,
                                                color: Colors.indigo.shade900,
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                    Icon(Icons.chevron_right,
                                        color: Colors.grey.shade600),
                                  ],
                                ),
                              ),
                            ),
                          );
                            },
                          ),
                      ],
                      if (filtradas.isNotEmpty && numPaginasLista > 1)
                        Padding(
                          padding: const EdgeInsets.only(top: 14, bottom: 4),
                          child: Wrap(
                            alignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              IconButton(
                                tooltip: 'Página anterior',
                                onPressed: pagIdxLista > 0
                                    ? () => setState(
                                        () => _paginaListaPastaEquipe =
                                            pagIdxLista - 1,
                                      )
                                    : null,
                                icon: const Icon(Icons.chevron_left),
                              ),
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 8),
                                child: Text(
                                  'Página ${pagIdxLista + 1} de $numPaginasLista',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                    color: Colors.grey.shade800,
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: 'Próxima página',
                                onPressed: pagIdxLista < numPaginasLista - 1
                                    ? () => setState(
                                        () => _paginaListaPastaEquipe =
                                            pagIdxLista + 1,
                                      )
                                    : null,
                                icon: const Icon(Icons.chevron_right),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
    );

    if (widget.incorporadaNoShell) {
      return ColoredBox(
        color: SisLiminarTheme.pageBg,
        child: corpo,
      );
    }
    return Scaffold(
      backgroundColor: SisLiminarTheme.pageBg,
      appBar: AppBar(
        title:
            Text('${widget.pasta.tipoBadge} · ${widget.pasta.tituloAmigavel}'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
      ),
      body: corpo,
    );
  }

  List<Liminar> _ordenarLiminaresNoGrupoDaPasta(
    List<Liminar> itens,
    DateTime agora,
  ) {
    return List<Liminar>.from(itens)
      ..sort((a, b) {
        final da =
            liminarEmDestaqueAtencaoAssessorNaPasta(a, widget.pasta);
        final db =
            liminarEmDestaqueAtencaoAssessorNaPasta(b, widget.pasta);
        if (da != db) return da ? -1 : 1;
        return _compareUrg(a, b, agora);
      });
  }

  int _compareUrg(Liminar a, Liminar b, DateTime agora) {
    final sa = statusParaExibicao(a, agora);
    final sb = statusParaExibicao(b, agora);
    if (sa == StatusLiminar.atrasada && sb != StatusLiminar.atrasada) return -1;
    if (sb == StatusLiminar.atrasada && sa != StatusLiminar.atrasada) return 1;
    final pa = a.prazoFinal;
    final pb = b.prazoFinal;
    if (pa != null && pb != null) return pa.compareTo(pb);
    return 0;
  }
}

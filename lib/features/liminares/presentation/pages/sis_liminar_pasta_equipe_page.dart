import 'package:flutter/material.dart';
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

/// Selo ao lado do processo: atraso (vermelho) ou dias restantes / vence hoje (cores do semáforo).
Widget? _seloDiasPrazoLiminar(Liminar l, DateTime agora) {
  if (_diasAtrasoCorridos(l, agora) case final d?) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: Colors.red.shade200),
      ),
      child: Text(
        '$d dia(s) em atraso',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: Colors.red.shade900,
        ),
      ),
    );
  }
  final st = statusParaExibicao(l, agora);
  if (st == StatusLiminar.cumprida) return null;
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

Widget _iconeAlertaPrazoLiminar(Liminar l, DateTime agora) {
  final st = statusParaExibicao(l, agora);
  if (st == StatusLiminar.cumprida) {
    return Tooltip(
      message: 'Cumprida',
      child: Icon(Icons.check_circle_outline,
          color: Colors.green.shade700, size: 26),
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

  /// Busca, prazo e direcionamento — **sem** filtro de status (para KPIs estáveis).
  List<Liminar> _filtrarExcetoStatus(List<Liminar> todos, DateTime agora) {
    final q = _busca.text.trim().toLowerCase();
    var out = todos;
    if (q.isNotEmpty) {
      out = out.where((l) {
        final pj = l.processoJudicial.trim().toLowerCase();
        final ps = l.processoSigadoc.trim().toLowerCase();
        final np = l.nomePaciente.trim().toLowerCase();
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
    setState(() => _filtroStatus = null);
  }

  void _alternarFiltroStatusChip(StatusLiminar status) {
    setState(() {
      if (_filtroStatus == status) {
        _filtroStatus = null;
      } else {
        _filtroStatus = status;
      }
    });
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
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
                  fontSize: 11,
                  color: Colors.grey.shade800,
                  fontWeight:
                      selecionado ? FontWeight.w800 : FontWeight.w500,
                ),
              ),
              Text(
                '$valor',
                style: TextStyle(
                  fontSize: 20,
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
                    Text(
                      'Encaminhamento e equipe',
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'As notificações ao salvar/enviar consideram os assessores vinculados ao setor da pasta. '
                      'No cadastro da liminar é possível direcionar um assessor por pasta; abaixo as liminares '
                      'aparecem agrupadas por esse direcionamento.',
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
                            final cabecalhoSetor = Column(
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
                                ] else
                                  Text(
                                    'Não há setor com pasta ${widget.pasta.numero} no cadastro — use Configurações → Setores.',
                                    style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey.shade700),
                                  ),
                              ],
                            );
                            if (setorPasta == null) {
                              return cabecalhoSetor;
                            }
                            final assessoresVisiveis = setorPasta
                                .assessoresPastaUsuarioIds
                                .where((uid) => liminarFraseContemTokensBusca(
                                    _nomeUsuario(usuarios, uid) ?? '',
                                    _buscaEquipe.text))
                                .toList();
                            final responsaveisVisiveis = setorPasta
                                .responsaveisSetorUsuarioIds
                                .where((uid) => liminarFraseContemTokensBusca(
                                    _nomeUsuario(usuarios, uid) ?? '',
                                    _buscaEquipe.text))
                                .toList();
                            final colunaEquipe = Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                TextField(
                                  controller: _buscaEquipe,
                                  readOnly: somenteLeitura,
                                  decoration: InputDecoration(
                                    labelText:
                                        'Pesquisar assessores / responsáveis',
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
                                  onChanged: somenteLeitura
                                      ? null
                                      : (_) => setState(() {}),
                                ),
                                const SizedBox(height: 12),
                                if (setorPasta
                                    .assessoresPastaUsuarioIds.isNotEmpty) ...[
                                  Text(
                                    'Assessores cadastrados na pasta (setores)',
                                    style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 12,
                                        color: Colors.indigo.shade900),
                                  ),
                                  const SizedBox(height: 4),
                                  if (assessoresVisiveis.isEmpty)
                                    Text(
                                      'Nenhum nome corresponde à pesquisa.',
                                      style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey.shade600),
                                    )
                                  else
                                    for (final uid in assessoresVisiveis)
                                      ListTile(
                                        dense: true,
                                        contentPadding: EdgeInsets.zero,
                                        leading: const Icon(
                                            Icons.person_search_outlined,
                                            size: 20),
                                        title: Text(
                                            _nomeUsuario(usuarios, uid) ??
                                                uid),
                                      ),
                                ] else
                                  Text(
                                    'Nenhum assessor vinculado ao setor desta pasta — configure em Configurações do SisLiminar.',
                                    style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.orange.shade900),
                                  ),
                                if (setorPasta.responsaveisSetorUsuarioIds
                                    .isNotEmpty) ...[
                                  const SizedBox(height: 8),
                                  Text(
                                    'Responsáveis do setor',
                                    style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 12,
                                        color: Colors.teal.shade900),
                                  ),
                                  if (responsaveisVisiveis.isEmpty &&
                                      _buscaEquipe.text.trim().isNotEmpty)
                                    Text(
                                      'Nenhum responsável corresponde à pesquisa.',
                                      style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey.shade600),
                                    )
                                  else
                                    for (final uid in responsaveisVisiveis)
                                      ListTile(
                                        dense: true,
                                        contentPadding: EdgeInsets.zero,
                                        leading: const Icon(
                                            Icons.engineering_outlined,
                                            size: 20),
                                        title: Text(
                                            _nomeUsuario(usuarios, uid) ??
                                                uid),
                                      ),
                                ],
                              ],
                            );
                            if (wide) {
                              return Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(flex: 5, child: cabecalhoSetor),
                                  const SizedBox(width: 20),
                                  Expanded(flex: 7, child: colunaEquipe),
                                ],
                              );
                            }
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                cabecalhoSetor,
                                const SizedBox(height: 14),
                                colunaEquipe,
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'Painel da competência',
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      somenteLeitura
                          ? 'Painel informativo: em modo leitura os filtros por status estão desativados. '
                              'Contagem com busca, prazo e direcionamento (${recorteParaKpis.length} de '
                              '${liminaresBase.length} nesta pasta).'
                          : 'Toque em um bloco para filtrar por status — o mesmo filtro do menu «Status» abaixo. '
                              'Os números do painel usam busca, prazo e direcionamento, sem o filtro de status '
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
                          : (_) => setState(() {}),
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
                                : (v) => setState(() => _filtroStatus = v),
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
                                      setState(() => _filtroPrazo = v);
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
                          : (v) => setState(() => _filtroAssessorChave = v),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'Liminares por assessor direcionado (${filtradas.length})',
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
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
                    else
                      for (final ch in chavesOrdenadas) ...[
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
                                '${porChave[ch]?.length ?? 0}',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Colors.grey.shade700,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        for (final l in (List<Liminar>.from(porChave[ch]!)
                          ..sort((a, b) {
                            final da = liminarEmDestaqueAtencaoAssessorNaPasta(
                                a, widget.pasta);
                            final db = liminarEmDestaqueAtencaoAssessorNaPasta(
                                b, widget.pasta);
                            if (da != db) return da ? -1 : 1;
                            return _compareUrg(a, b, agora);
                          })))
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
                                    _iconeAlertaPrazoLiminar(l, agora),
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
                                                      l, agora)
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
                                          const SizedBox(height: 4),
                                          Text(
                                            '${l.nomePaciente} · Comarca ${l.comarca.trim()}',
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

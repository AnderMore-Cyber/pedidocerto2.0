import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/gestures.dart';
import 'package:intl/intl.dart';

import '../../../../modules/usuarios/models/usuario_model.dart';
import '../../../../modules/usuarios/repositories/usuario_repository.dart';
import '../../data/liminares_repository.dart';
import '../../data/sis_liminar_acesso_efetivo.dart';
import '../../domain/liminar_assessoramento_pastas.dart';
import '../../domain/liminar_componente_pedido_inferencia.dart';
import '../../domain/liminar_fluxo_pasta.dart';
import '../../domain/liminar_filtro_lista.dart';
import '../../domain/liminar_atendimento_item.dart';
import '../../domain/liminar_models.dart';
import '../../domain/liminar_dashboard_metrics.dart';
import '../../domain/liminar_rules.dart';
import '../../domain/sis_liminar_perfil_operador.dart';
import '../../domain/sis_liminar_visibilidade.dart';
import '../sis_liminar_nova_liminar_dialog.dart';
import '../sis_liminar_theme.dart';
import '../widgets/liminar_patrono_picker_dialog.dart';
import '../widgets/liminar_processo_sigadoc_label.dart';
import '../widgets/sis_liminar_ajuda_campo.dart';

/// Fundo da linha/card de totais «Resumo (filtrado)» — visível à parte das linhas de dados.
const Color _kResumoFiltradoFundo = Color(0xFFDBE7FB);
const Color _kResumoFiltradoBordaTop = Color(0xFF6B9BD6);

class SisLiminarListaPage extends StatefulWidget {
  const SisLiminarListaPage({
    super.key,
    required this.repo,
    this.usuarioLogado,
    this.perfilSisLiminar,
    required this.onAbrirLiminar,
    this.somenteLeitura = false,
    this.acessoPastas,
  });

  final LiminaresRepository repo;
  final UsuarioModel? usuarioLogado;

  /// Papel no SisLiminar (menu Administração): restringe a lista para assessor / responsável.
  final SisLiminarPerfilOperador? perfilSisLiminar;
  final void Function(String liminarId) onAbrirLiminar;
  final bool somenteLeitura;
  final SisLiminarAcessoEfetivo? acessoPastas;

  @override
  State<SisLiminarListaPage> createState() => _SisLiminarListaPageState();
}

class _SisLiminarListaPageState extends State<SisLiminarListaPage> {
  late final Future<(List<LiminarSetor>, List<UsuarioModel>)>
      _cargaSetoresEUsuarios;

  final _filtroProcessoJudicial = TextEditingController();
  final _filtroPaciente = TextEditingController();
  final _filtroProtocoloRegistro = TextEditingController();
  final _filtroProcessoInicial = TextEditingController();
  final _filtroBuscaAvancada = TextEditingController();
  final _filtroItensPedido = TextEditingController();
  final _filtroPastaTexto = TextEditingController();
  final _filtroAssessorNome = TextEditingController();
  final _filtroResponsavelNome = TextEditingController();
  final Set<StatusLiminar> _statusSel = {};
  String? _comarca;
  String? _vara;
  String? _prioridade;
  bool? _prioridadeSecretarioSaude;
  int? _pastaCitadaNumero;
  String? _chipPedidoFiltro;
  String? _patronoTituloFiltro;
  int _page = 0;
  static const int _pageSize = 20;

  /// Só monta a tabela (e o recorte pesado com filtros) após pedido explícito — evita carregar milhares de linhas ao abrir.
  bool _resultadosListaAtivos = false;

  /// Setores carregados (para `getLiminares` após exclusão, com os mesmos títulos de pasta da lista).
  List<LiminarSetor> _setoresListaSnapshot = const [];

  /// Último mapa id→nome da lista de usuários (para filtros de assessor/responsável sem async no `getLiminares` após excluir).
  Map<String, String> _nomesUsuariosFiltroSnapshot = const {};

  @override
  void initState() {
    super.initState();
    _cargaSetoresEUsuarios = _fetchSetoresEUsuariosLista();
    _cargaSetoresEUsuarios.then((d) {
      if (!mounted) return;
      setState(() => _setoresListaSnapshot = d.$1);
    });
  }

  Future<(List<LiminarSetor>, List<UsuarioModel>)>
      _fetchSetoresEUsuariosLista() async {
    final setores = await widget.repo.listarSetoresLiminar(apenasAtivos: true);
    final usuarios = await UsuarioRepository().getUsuarios();
    return (setores, usuarios);
  }

  String? _nomeUsuarioLista(List<UsuarioModel> usuarios, String id) {
    final q = id.trim();
    if (q.isEmpty) return null;
    for (final u in usuarios) {
      if ((u.id ?? '').trim() == q) {
        final n = u.nome.trim();
        return n.isEmpty ? null : n;
      }
    }
    return null;
  }

  static final _df = DateFormat('dd/MM/yyyy', 'pt_BR');
  static final _moeda = NumberFormat.currency(locale: 'pt_BR', symbol: r'R$ ');
  static final NumberFormat _pctKpiFmt = () {
    final f = NumberFormat.percentPattern('pt_BR');
    f.minimumFractionDigits = 1;
    f.maximumFractionDigits = 2;
    return f;
  }();

  @override
  void dispose() {
    _filtroProcessoJudicial.dispose();
    _filtroPaciente.dispose();
    _filtroProtocoloRegistro.dispose();
    _filtroProcessoInicial.dispose();
    _filtroBuscaAvancada.dispose();
    _filtroItensPedido.dispose();
    _filtroPastaTexto.dispose();
    _filtroAssessorNome.dispose();
    _filtroResponsavelNome.dispose();
    super.dispose();
  }

  void _ativarListagemComFiltrosAtuais() {
    setState(() {
      _resultadosListaAtivos = true;
      _page = 0;
    });
  }

  String _jsonIndicadoresRecorte(
    List<Liminar> recorte,
    DateTime agora, {
    required String escopoIndicadores,
  }) {
    final dm = computeDashboardMetrics(recorte, agora);
    final n = recorte.length;
    double pct(int c) => n == 0 ? 0.0 : (100 * c / n);
    final situacoes = <String, Map<String, Object>>{};
    for (final s in StatusLiminar.values) {
      final c = dm.porStatus[s] ?? 0;
      situacoes[s.name] = {
        'count': c,
        'pct': double.parse(pct(c).toStringAsFixed(4)),
      };
    }
    final map = <String, Object?>{
      'total_no_recorte': n,
      'valor_causa_total': dm.valorCausaTotalRecorte,
      'por_situacao': situacoes,
      'escopo_indicadores': escopoIndicadores,
      'gerado_em': agora.toIso8601String(),
    };
    return const JsonEncoder.withIndent('  ').convert(map);
  }

  FiltroLiminaresDto _filtroDto({
    required int page,
    required int pageSize,
    required List<LiminarSetor> setoresTitulosPastas,
    bool ignorarFiltroStatusParaKpi = false,
  }) {
    final q = _filtroBuscaAvancada.text.trim();
    final qIt = _filtroItensPedido.text.trim();
    final qPast = _filtroPastaTexto.text.trim();
    final qAss = _filtroAssessorNome.text.trim();
    final qResp = _filtroResponsavelNome.text.trim();
    return FiltroLiminaresDto(
      status: ignorarFiltroStatusParaKpi
          ? const []
          : (_statusSel.isEmpty ? [] : _statusSel.toList()),
      comarcas: _comarca != null && _comarca!.isNotEmpty ? [_comarca!] : [],
      prioridades: _prioridade == null
          ? []
          : [
              PrioridadeLiminar.values.firstWhere(
                (e) => e.dbValue == _prioridade,
                orElse: () => PrioridadeLiminar.eletivo,
              ),
            ],
      apenasPrioridadeSecretarioSaude: _prioridadeSecretarioSaude,
      processoJudicialTexto: _filtroProcessoJudicial.text,
      pacienteTexto: _filtroPaciente.text,
      protocoloRegistroTexto: _filtroProtocoloRegistro.text,
      processoInicialTexto: _filtroProcessoInicial.text,
      chipPedidoCategoria: _chipPedidoFiltro,
      patronoTituloExato: _patronoTituloFiltro,
      varaTexto: _vara,
      pastaAssessoramentoNumero: _pastaCitadaNumero,
      pastaBuscaTexto: qPast.isEmpty ? null : qPast,
      itensContemTexto: qIt.isEmpty ? null : qIt,
      assessorNomeContemTexto: qAss.isEmpty ? null : qAss,
      responsavelNomeContemTexto: qResp.isEmpty ? null : qResp,
      nomesUsuariosPorId: _nomesUsuariosFiltroSnapshot,
      buscaTexto: q.isEmpty ? null : q,
      page: page,
      pageSize: pageSize,
      setoresTitulosPastas: setoresTitulosPastas,
    );
  }

  FiltroLiminaresDto _filtro(List<LiminarSetor> setoresTitulosPastas) =>
      _filtroDto(
        page: _page,
        pageSize: _pageSize,
        setoresTitulosPastas: setoresTitulosPastas,
      );

  /// Varas distintas já presentes no recorte; se [comarcaRotulo] não for nulo, só liminares dessa comarca.
  List<String> _varasFiltradasPorComarca(String? comarcaRotulo) {
    final src = widget.repo.all;
    final Iterable<Liminar> base =
        comarcaRotulo == null || comarcaRotulo.isEmpty
            ? src
            : src.where((l) => l.comarca == comarcaRotulo);
    final set = <String>{};
    for (final l in base) {
      final v = l.vara.trim();
      if (v.isNotEmpty) set.add(v);
    }
    final out = set.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return out;
  }

  String _cnjExibicao(Liminar l) {
    final t = l.processoJudicial.trim();
    return t.isEmpty ? '—' : t;
  }

  Color _kpiCorStatus(StatusLiminar s) {
    switch (s) {
      case StatusLiminar.cumprida:
        return SisLiminarTheme.success;
      case StatusLiminar.atrasada:
        return SisLiminarTheme.danger;
      case StatusLiminar.emCumprimento:
      case StatusLiminar.emCumprimentoParcial:
        return SisLiminarTheme.warning;
      case StatusLiminar.aguardandoManifestacao:
        return SisLiminarTheme.purple;
      case StatusLiminar.aCumprir:
        return SisLiminarTheme.sidebarActive;
    }
  }

  /// KPIs sobre [recorte]: com a lista ativa, alinha-se aos filtros; antes de carregar a tabela, só visibilidade por perfil.
  Widget _kpiRecorteEstrategico(
    ThemeData theme,
    List<Liminar> recorte,
    DateTime agora, {
    VoidCallback? onCopiarJson,
  }) {
    const ordemStatus = [
      StatusLiminar.atrasada,
      StatusLiminar.cumprida,
      StatusLiminar.aCumprir,
      StatusLiminar.emCumprimento,
      StatusLiminar.emCumprimentoParcial,
      StatusLiminar.aguardandoManifestacao,
    ];
    final nTotal = recorte.length;
    final contagem = <StatusLiminar, int>{
      for (final s in StatusLiminar.values) s: 0,
    };
    for (final l in recorte) {
      final s = statusParaExibicao(l, agora);
      contagem[s] = (contagem[s] ?? 0) + 1;
    }

    void aoFiltrarPorStatus(StatusLiminar s) {
      setState(() {
        if (_statusSel.length == 1 && _statusSel.contains(s)) {
          _statusSel.clear();
          _resultadosListaAtivos = false;
        } else {
          _resultadosListaAtivos = true;
          _statusSel
            ..clear()
            ..add(s);
        }
        _page = 0;
      });
    }

    Widget cartaoTotal({required bool compacto}) {
      final ativo = _statusSel.isEmpty;
      return DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              SisLiminarTheme.sidebarActive.withValues(alpha: 0.14),
              SisLiminarTheme.sidebarActive.withValues(alpha: 0.05),
            ],
          ),
          borderRadius: BorderRadius.circular(SisLiminarTheme.radiusMd),
          border: Border.all(
            color: SisLiminarTheme.sidebarActive
                .withValues(alpha: ativo ? 0.95 : 0.35),
            width: ativo ? (compacto ? 2 : 2.5) : 1,
          ),
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: compacto ? 10 : 14,
            vertical: compacto ? 6 : 10,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Text(
                    'Total no recorte',
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: theme.colorScheme.onSurfaceVariant,
                      fontSize: compacto ? 11.5 : null,
                    ),
                  ),
                  SizedBox(width: compacto ? 4 : 6),
                  SisLiminarAjudaCampo(
                    titulo: 'Indicadores estratégicos',
                    texto:
                        '«Total no recorte» é só informativo (não abre a lista). Antes de carregar a tabela, as contagens '
                        'refletem só a sua visibilidade de perfil (assessor, responsável ou pasta). Depois de «Listar com filtros '
                        'atuais» ou ao tocar num indicador de situação, o recorte passa a incluir também os filtros avançados. '
                        'Toque num indicador para filtrar por situação; toque de novo no mesmo para limpar esse filtro — '
                        'a lista deixa de ser exibida até você listar de novo ou escolher outra situação. '
                        'O status é na data atual, como na coluna «Status».',
                    size: compacto ? 14 : 16,
                  ),
                ],
              ),
              SizedBox(height: compacto ? 2 : 4),
              Text(
                '$nTotal',
                style: (compacto
                        ? theme.textTheme.titleLarge
                        : theme.textTheme.headlineMedium)
                    ?.copyWith(
                  fontWeight: FontWeight.w900,
                  color: SisLiminarTheme.sidebarActive,
                  letterSpacing: -0.5,
                ),
              ),
            ],
          ),
        ),
      );
    }

    Widget cartaoStatus(StatusLiminar s, {required bool compacto}) {
      final cor = _kpiCorStatus(s);
      final c = contagem[s] ?? 0;
      final p = nTotal == 0 ? 0.0 : c / nTotal;
      final selecionado = _statusSel.length == 1 && _statusSel.contains(s);
      return Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(SisLiminarTheme.radiusMd),
          onTap: () => aoFiltrarPorStatus(s),
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: compacto ? 88 : 118),
            child: Ink(
              padding: EdgeInsets.symmetric(
                horizontal: compacto ? 8 : 12,
                vertical: compacto ? 5 : 8,
              ),
              decoration: BoxDecoration(
                color: cor.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(SisLiminarTheme.radiusMd),
                border: Border.all(
                  color: selecionado ? cor : cor.withValues(alpha: 0.38),
                  width: selecionado ? (compacto ? 2 : 2.5) : 1,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    s.labelPt,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: cor,
                      height: compacto ? 1.05 : 1.15,
                      fontSize: compacto ? 10.5 : null,
                    ),
                  ),
                  SizedBox(height: compacto ? 1 : 2),
                  Text(
                    '$c',
                    style: (compacto
                            ? theme.textTheme.titleSmall
                            : theme.textTheme.titleMedium)
                        ?.copyWith(
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    nTotal == 0 ? '—' : _pctKpiFmt.format(p),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                      fontSize: compacto ? 10 : null,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final somaValorCausaExibicao = () {
      if (_statusSel.isEmpty) {
        return recorte.fold<double>(
          0,
          (s, l) => s + (l.valorCausa ?? 0),
        );
      }
      var t = 0.0;
      for (final l in recorte) {
        final st = statusParaExibicao(l, agora);
        if (!_statusSel.contains(st)) continue;
        t += l.valorCausa ?? 0;
      }
      return t;
    }();

    final rotuloValorCausaKpi = _statusSel.isEmpty
        ? 'Valor da causa'
        : _statusSel.length == 1
            ? 'Valor (${_statusSel.first.labelPt})'
            : 'Valor (${_statusSel.length} situações)';
    final textoAjudaValorCausaKpi = _statusSel.isEmpty
        ? 'Soma do valor da causa de todas as liminares deste recorte (mesmos filtros dos indicadores, '
            'sem filtro por situação na lista). Toque num indicador de situação para ver só o total daquele grupo.'
        : 'Soma do valor da causa apenas das liminares na(s) situação(ões) selecionada(s) nos indicadores — '
            'o mesmo critério aplicado à tabela abaixo. Toque de novo no mesmo indicador de situação para limpar o filtro '
            'e voltar ao valor de todo o recorte.';

    Widget cartaoValorCausaRecorte({required bool compacto}) {
      return Container(
        padding: EdgeInsets.symmetric(
          horizontal: compacto ? 8 : 12,
          vertical: compacto ? 5 : 8,
        ),
        constraints: BoxConstraints(
          minWidth: compacto ? 100 : 120,
          maxWidth: compacto ? double.infinity : 200,
        ),
        decoration: BoxDecoration(
          color: SisLiminarTheme.sidebarActive.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(SisLiminarTheme.radiusMd),
          border: Border.all(
            color: SisLiminarTheme.sidebarActive.withValues(alpha: 0.45),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    rotuloValorCausaKpi,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: SisLiminarTheme.sidebarActive,
                      height: compacto ? 1.05 : 1.15,
                      fontSize: compacto ? 10.5 : null,
                    ),
                  ),
                ),
                SizedBox(width: compacto ? 2 : 4),
                SisLiminarAjudaCampo(
                  titulo: 'Valor da causa (recorte)',
                  texto: textoAjudaValorCausaKpi,
                  size: compacto ? 14 : 16,
                ),
              ],
            ),
            SizedBox(height: compacto ? 2 : 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                _moeda.format(somaValorCausaExibicao),
                maxLines: 1,
                style: (compacto
                        ? theme.textTheme.titleSmall
                        : theme.textTheme.titleMedium)
                    ?.copyWith(
                  fontWeight: FontWeight.w900,
                  color: SisLiminarTheme.sidebarBg,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Material(
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(SisLiminarTheme.radiusMd),
        side: BorderSide(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, c) {
          final usarKpiEmpilhado = c.maxWidth < 1040;
          final compacto = c.maxWidth < 900;

          /// Faixa horizontal (scroll) só em painéis muito largos; caso contrário [Wrap] em duas+ linhas.
          Widget faixaStatusEVAlor({required bool usarScrollHorizontal}) {
            final statusEwValor = [
              for (final s in ordemStatus) cartaoStatus(s, compacto: compacto),
              cartaoValorCausaRecorte(compacto: compacto),
            ];
            if (usarScrollHorizontal) {
              return ScrollConfiguration(
                behavior: ScrollConfiguration.of(context).copyWith(
                  dragDevices: {
                    PointerDeviceKind.touch,
                    PointerDeviceKind.mouse,
                    PointerDeviceKind.trackpad,
                    PointerDeviceKind.stylus,
                    PointerDeviceKind.unknown,
                  },
                ),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  clipBehavior: Clip.hardEdge,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (var i = 0; i < statusEwValor.length; i++) ...[
                          if (i > 0) SizedBox(width: compacto ? 6 : 8),
                          statusEwValor[i],
                        ],
                      ],
                    ),
                  ),
                ),
              );
            }
            return Wrap(
              spacing: compacto ? 6 : 8,
              runSpacing: compacto ? 6 : 8,
              alignment: WrapAlignment.start,
              crossAxisAlignment: WrapCrossAlignment.start,
              children: statusEwValor,
            );
          }

          return Padding(
            padding: EdgeInsets.all(compacto ? 8 : 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Indicadores do recorte',
                        style: (compacto
                                ? theme.textTheme.labelLarge
                                : theme.textTheme.titleSmall)
                            ?.copyWith(
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    if (onCopiarJson != null)
                      IconButton(
                        tooltip: 'Copiar indicadores (JSON)',
                        icon: const Icon(Icons.copy_all_outlined, size: 22),
                        onPressed: onCopiarJson,
                        visualDensity: VisualDensity.compact,
                      ),
                  ],
                ),
                SizedBox(height: compacto ? 6 : 10),
                if (usarKpiEmpilhado) ...[
                  cartaoTotal(compacto: compacto),
                  SizedBox(height: compacto ? 6 : 10),
                  faixaStatusEVAlor(usarScrollHorizontal: false),
                ] else
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 2, child: cartaoTotal(compacto: compacto)),
                      SizedBox(width: compacto ? 8 : 10),
                      Expanded(
                        flex: 6,
                        child: faixaStatusEVAlor(
                          usarScrollHorizontal: true,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  String _fmtPrazo(DateTime? d) => d == null ? '—' : _df.format(d);

  /// Dias corridos após o fim do dia do [Liminar.prazoFinal], quando vencido.
  /// O prazo final é derivado da data/hora de recebimento e prioridades (regras SUS/DP).
  int? _diasAtrasoSobrePrazoFinal(Liminar l, DateTime agora) {
    final pf = l.prazoFinal;
    if (pf == null) return null;
    final fim = DateTime(pf.year, pf.month, pf.day);
    final hoje = DateTime(agora.year, agora.month, agora.day);
    if (!hoje.isAfter(fim)) return null;
    return hoje.difference(fim).inDays;
  }

  Widget _celulaPrazoLista(Liminar l, DateTime agora) {
    final dias = _diasAtrasoSobrePrazoFinal(l, agora);
    final st = statusParaExibicao(l, agora);
    final mostrarAtraso =
        dias != null && dias > 0 && st == StatusLiminar.atrasada;
    final textoAtraso = Tooltip(
      message:
          'Dias corridos após o prazo final. O prazo é calculado a partir da data e hora '
          'de recebimento da liminar e das prioridades clínica e DP estadual.',
      child: Text(
        '$dias ${dias == 1 ? 'dia' : 'dias'} em atraso',
        style: const TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
          color: SisLiminarTheme.danger,
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          _fmtPrazo(l.prazoFinal),
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        if (mostrarAtraso) ...[
          const SizedBox(height: 2),
          textoAtraso,
        ],
      ],
    );
  }

  InputDecoration _decFiltroComAjuda({
    required String label,
    required String tituloAjuda,
    required String textoAjuda,
  }) {
    return InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
      isDense: true,
      suffixIcon: SisLiminarAjudaCampo(
          titulo: tituloAjuda, texto: textoAjuda, size: 18),
    );
  }

  static const Color _dropdownZebraClaro = Colors.white;
  static const Color _dropdownZebraEscuro = Color(0xFFF1F5F9);

  InputDecoration _decFiltroComAjudaELupa({
    required String label,
    required String tituloAjuda,
    required String textoAjuda,
    required VoidCallback onBuscaAvancada,
  }) {
    return InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
      isDense: true,
      suffixIcon: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Busca avançada',
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.all(8),
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            icon: Icon(Icons.search, size: 20, color: Colors.grey.shade800),
            onPressed: onBuscaAvancada,
          ),
          SisLiminarAjudaCampo(
            titulo: tituloAjuda,
            texto: textoAjuda,
            size: 18,
          ),
        ],
      ),
    );
  }

  Widget _dropdownItemZebrado(int indice, Widget child) {
    return ColoredBox(
      color: indice.isEven ? _dropdownZebraClaro : _dropdownZebraEscuro,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: child,
      ),
    );
  }

  List<DropdownMenuItem<String?>> _itensDropdownComarca(List<String> comarcas) {
    return [
      DropdownMenuItem<String?>(
        value: null,
        child: _dropdownItemZebrado(
          0,
          Row(
            children: [
              const Expanded(child: Text('Todas')),
              Icon(Icons.search, size: 18, color: Colors.grey.shade700),
            ],
          ),
        ),
      ),
      ...comarcas.asMap().entries.map((e) {
        final i = e.key + 1;
        final texto = e.value;
        return DropdownMenuItem<String?>(
          value: texto,
          child: _dropdownItemZebrado(
            i,
            Text(
              texto,
              maxLines: 4,
              softWrap: true,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        );
      }),
    ];
  }

  List<DropdownMenuItem<String?>> _itensDropdownVara(List<String> varas) {
    return [
      DropdownMenuItem<String?>(
        value: null,
        child: _dropdownItemZebrado(
          0,
          Row(
            children: [
              const Expanded(child: Text('Todas')),
              Icon(Icons.search, size: 18, color: Colors.grey.shade700),
            ],
          ),
        ),
      ),
      ...varas.asMap().entries.map((e) {
        final i = e.key + 1;
        final texto = e.value;
        return DropdownMenuItem<String?>(
          value: texto,
          child: _dropdownItemZebrado(
            i,
            Text(
              texto,
              maxLines: 6,
              softWrap: true,
              overflow: TextOverflow.fade,
            ),
          ),
        );
      }),
    ];
  }

  Future<void> _abrirBuscaListaString({
    required String titulo,
    required List<String> opcoes,
    required void Function(String? valor) onEscolhido,
  }) async {
    final busca = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setLocal) {
            final q = busca.text.trim().toLowerCase();
            final filtradas = q.isEmpty
                ? opcoes
                : opcoes.where((e) => e.toLowerCase().contains(q)).toList();
            final altura = math.min(
              460.0,
              MediaQuery.sizeOf(ctx).height * 0.62,
            );
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.only(
                  left: 16,
                  right: 16,
                  bottom: 16 + MediaQuery.viewInsetsOf(ctx).bottom,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      titulo,
                      style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: busca,
                      decoration: InputDecoration(
                        hintText: 'Digite para filtrar na lista…',
                        prefixIcon: const Icon(Icons.search),
                        border: OutlineInputBorder(
                          borderRadius:
                              BorderRadius.circular(SisLiminarTheme.radiusMd),
                        ),
                        isDense: true,
                      ),
                      onChanged: (_) => setLocal(() {}),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: altura,
                      child: Scrollbar(
                        child: ListView.builder(
                          itemCount: filtradas.length + 1,
                          itemBuilder: (_, i) {
                            final strip = i.isEven
                                ? _dropdownZebraClaro
                                : _dropdownZebraEscuro;
                            if (i == 0) {
                              return Material(
                                color: strip,
                                child: ListTile(
                                  title: Row(
                                    children: [
                                      const Expanded(child: Text('Todas')),
                                      Icon(Icons.search,
                                          size: 18,
                                          color: Colors.grey.shade700),
                                    ],
                                  ),
                                  onTap: () {
                                    Navigator.pop(ctx);
                                    onEscolhido(null);
                                  },
                                ),
                              );
                            }
                            final item = filtradas[i - 1];
                            return Material(
                              color: strip,
                              child: ListTile(
                                title: Text(
                                  item,
                                  maxLines: 8,
                                  softWrap: true,
                                ),
                                onTap: () {
                                  Navigator.pop(ctx);
                                  onEscolhido(item);
                                },
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
    busca.dispose();
  }

  DataColumn _dataColAjuda(
    String label,
    String tituloAjuda,
    String textoAjuda, {
    bool numeric = false,
  }) {
    return DataColumn(
      numeric: numeric,
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              maxLines: 2,
            ),
          ),
          SisLiminarAjudaCampo(
            titulo: tituloAjuda,
            texto: textoAjuda,
            size: 16,
          ),
        ],
      ),
    );
  }

  Color _corStatus(StatusLiminar s) {
    switch (s) {
      case StatusLiminar.cumprida:
        return const Color(0xFF059669);
      case StatusLiminar.atrasada:
        return const Color(0xFFDC2626);
      case StatusLiminar.emCumprimento:
        return const Color(0xFF2563EB);
      case StatusLiminar.emCumprimentoParcial:
        return const Color(0xFFE65100);
      case StatusLiminar.aguardandoManifestacao:
        return const Color(0xFF7C3AED);
      case StatusLiminar.aCumprir:
        return const Color(0xFF64748B);
    }
  }

  Widget _chipStatus(StatusLiminar s) {
    final c = _corStatus(s);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.withValues(alpha: 0.35)),
      ),
      child: Text(
        s.labelPt,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: c,
        ),
      ),
    );
  }

  Future<void> _confirmarExcluirLiminar(Liminar l) async {
    if (!usuarioPodeExcluirLiminarNoSisLiminar(
      usuario: widget.usuarioLogado,
      liminar: l,
    )) {
      return;
    }
    final idProc = _cnjExibicao(l) != '—' ? _cnjExibicao(l) : l.processoSigadoc;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Excluir liminar'),
        content: Text(
          'Excluir permanentemente o processo $idProc (${l.nomePaciente})?\n\n'
          'Esta ação não pode ser desfeita.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await widget.repo.excluirLiminar(l.id);
      if (!mounted) return;
      final restante =
          widget.repo.getLiminares(_filtro(_setoresListaSnapshot));
      if (restante.items.isEmpty && _page > 0) {
        setState(() => _page--);
      } else {
        setState(() {});
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Liminar excluída.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao excluir: $e')),
      );
    }
  }

  Future<void> _abrirNovaLiminar() async {
    await showNovaLiminarDialog(
      context,
      repo: widget.repo,
      usuarioLogado: widget.usuarioLogado,
      onCadastrado: () {
        if (!mounted) return;
        setState(() {
          _resultadosListaAtivos = true;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Liminar cadastrada com sucesso.')),
        );
      },
      onAbrirLiminarExistente: widget.onAbrirLiminar,
    );
  }

  Widget _celulaPrioridade(Liminar l, {bool compacta = false}) {
    Widget badge({
      required String texto,
      required Color fundo,
      required Color borda,
      required Color corTexto,
    }) {
      return Tooltip(
        message: texto,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 120),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: fundo,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: borda),
          ),
          child: Text(
            texto,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: corTexto,
              height: 1.15,
            ),
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
            softWrap: false,
          ),
        ),
      );
    }

    return ClipRect(
      child: Wrap(
        spacing: 6,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            l.prioridade.labelPt,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
          if (l.urgencia || l.prioridade == PrioridadeLiminar.emergencia) ...[
            badge(
              texto: 'Urgência',
              fundo: Colors.orange.shade50,
              borda: Colors.orange.shade200,
              corTexto: Colors.orange.shade900,
            ),
          ],
          if (l.ligadaSecretarioSaudeMt)
            badge(
              texto:
                  compacta ? 'Sec. Saúde (MT)' : 'Prioridade Sec. Saúde (MT)',
              fundo: const Color(0xFFFFF1EB),
              borda: const Color(0xFFFED7C3),
              corTexto: const Color(0xFFB93815),
            ),
        ],
      ),
    );
  }

  Widget _acoesLinha(Liminar l) {
    if (widget.somenteLeitura) {
      return IconButton(
        icon: const Icon(Icons.visibility_outlined, size: 20),
        tooltip: 'Abrir (somente leitura)',
        onPressed: () => widget.onAbrirLiminar(l.id),
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          icon: const Icon(Icons.visibility_outlined, size: 20),
          tooltip: 'Abrir',
          onPressed: () => widget.onAbrirLiminar(l.id),
        ),
        if (usuarioPodeExcluirLiminarNoSisLiminar(
          usuario: widget.usuarioLogado,
          liminar: l,
        ))
          IconButton(
            icon: Icon(Icons.delete_outline,
                size: 20, color: Colors.red.shade700),
            tooltip: NaturezaLiminar.fromDb(l.natureza) ==
                    NaturezaLiminar.extrajudicial
                ? 'Excluir (cadastrante ou administrador do sistema)'
                : 'Excluir (apenas administrador do sistema)',
            onPressed: () => _confirmarExcluirLiminar(l),
          ),
      ],
    );
  }

  /// Sob o CNJ: assessor (global ou direcionado por pasta) e responsável do setor (campo, trâmite ou cadastro).
  Widget _linhaAssessorEResponsavelSetorSobCnj(
    BuildContext context,
    Liminar l,
    List<LiminarSetor> setores,
    List<UsuarioModel> usuarios, {
    required double fontSize,
  }) {
    final theme = Theme.of(context);
    final baseStyle = TextStyle(
      fontSize: fontSize,
      height: 1.25,
      color: theme.colorScheme.onSurfaceVariant,
    );

    final nomeG = l.assessorJuridicoNome.trim();
    final temNomeG = nomeG.isNotEmpty && nomeG != '—';
    final idG = l.assessorJuridicoId.trim();

    late final Widget linhaAssessor;
    if (temNomeG) {
      linhaAssessor = Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: 'Assessor: ',
              style: baseStyle.copyWith(fontWeight: FontWeight.w600),
            ),
            TextSpan(
              text: nomeG,
              style: baseStyle.copyWith(
                fontWeight: FontWeight.w800,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.88),
              ),
            ),
          ],
        ),
      );
    } else if (idG.isNotEmpty) {
      linhaAssessor = Text(
        'Assessor: ID $idG',
        style: baseStyle.copyWith(
          fontWeight: FontWeight.w600,
          fontStyle: FontStyle.italic,
        ),
      );
    } else {
      final partes = <String>[];
      for (final t in l.fluxoPastas) {
        final aid = t.assessorDirecionadoUsuarioId?.trim();
        if (aid == null || aid.isEmpty) continue;
        final n = _nomeUsuarioLista(usuarios, aid);
        partes.add('P${t.pasta.numero}: ${n ?? aid}');
      }
      if (partes.isNotEmpty) {
        linhaAssessor = Text(
          'Assessor (pasta): ${partes.join(' · ')}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: baseStyle.copyWith(
            fontWeight: FontWeight.w700,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.88),
          ),
        );
      } else {
        linhaAssessor = Text(
          'Sem assessor responsável',
          style: baseStyle.copyWith(
            color: theme.colorScheme.error.withValues(alpha: 0.92),
            fontWeight: FontWeight.w800,
          ),
        );
      }
    }

    final nt = (l.tecnicoResponsavelNome ?? '').trim();
    final temNt = nt.isNotEmpty && nt != '—';
    final idT = (l.tecnicoResponsavelId ?? '').trim();

    late final Widget linhaResp;
    if (temNt) {
      linhaResp = Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: 'Resp. setor: ',
              style: baseStyle.copyWith(fontWeight: FontWeight.w600),
            ),
            TextSpan(
              text: nt,
              style: baseStyle.copyWith(
                fontWeight: FontWeight.w800,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.85),
              ),
            ),
          ],
        ),
      );
    } else if (idT.isNotEmpty) {
      linhaResp = Text(
        'Resp. setor: ID $idT',
        style: baseStyle.copyWith(
          fontWeight: FontWeight.w600,
          fontStyle: FontStyle.italic,
        ),
      );
    } else {
      final tram = responsaveisCitadosUltimoEnvioTrilhasLiminar(l);
      if (tram.isNotEmpty) {
        final nomes =
            tram.map((id) => _nomeUsuarioLista(usuarios, id) ?? id).join(', ');
        linhaResp = Text(
          'Resp. setor (trâmite): $nomes',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: baseStyle.copyWith(fontWeight: FontWeight.w700),
        );
      } else {
        final idsCfg = usuarioIdsResponsaveisSetorNasPastasCitadasDaLiminar(
          liminar: l,
          setores: setores,
        );
        if (idsCfg.isNotEmpty) {
          final nomesCfg = idsCfg
              .take(4)
              .map((id) => _nomeUsuarioLista(usuarios, id) ?? id)
              .join(', ');
          final suf = idsCfg.length > 4 ? '…' : '';
          linhaResp = Text(
            'Resp. setor (cadastro): $nomesCfg$suf',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: baseStyle.copyWith(fontWeight: FontWeight.w600),
          );
        } else {
          linhaResp = Text(
            'Sem responsável do setor',
            style: baseStyle.copyWith(
              color: Colors.deepOrange.shade800,
              fontWeight: FontWeight.w800,
            ),
          );
        }
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        linhaAssessor,
        SizedBox(height: fontSize > 12 ? 3 : 2),
        linhaResp,
      ],
    );
  }

  bool _listaLiminarEmAtraso(Liminar l, DateTime agora) =>
      !l.isCumprida && statusParaExibicao(l, agora) == StatusLiminar.atrasada;

  /// Fundo da linha na lista conforme [statusParaExibicao] (atrasada / cumprida).
  Color? _corFundoLinhaListaPorStatus(Liminar l, DateTime agora) {
    final st = statusParaExibicao(l, agora);
    if (st == StatusLiminar.atrasada) {
      return Colors.red.shade200.withValues(alpha: 0.58);
    }
    if (st == StatusLiminar.cumprida) {
      return Colors.green.shade100.withValues(alpha: 0.88);
    }
    return null;
  }

  /// Texto para lista (uma linha): primeiro item ou resumo + contagem.
  String _resumoItensLiminarUmaLinha(Liminar l, {required int maxChars}) {
    final ativos = liminarItensCompetenciaAtivos(l.atendimentoItens);
    if (ativos.isEmpty) {
      if (l.especialidade.trim().isNotEmpty &&
          l.procedimento.trim().isNotEmpty) {
        return '${l.especialidade.trim()} · ${l.procedimento.trim()}';
      }
      if (l.especialidade.trim().isNotEmpty) return l.especialidade.trim();
      if (l.procedimento.trim().isNotEmpty) return l.procedimento.trim();
      return '—';
    }
    ativos.sort((a, b) {
      final oa = ordemCategoriaLiminarItem(a);
      final ob = ordemCategoriaLiminarItem(b);
      if (oa != ob) return oa.compareTo(ob);
      return a.id.compareTo(b.id);
    });
    if (ativos.length == 1) {
      var t = ativos.single.displayLabel;
      if (t.length > maxChars) t = '${t.substring(0, maxChars - 1)}…';
      return t;
    }
    var a = ativos.first.displayLabel;
    if (a.length > maxChars - 18) {
      a = '${a.substring(0, maxChars - 19)}…';
    }
    return '$a · +${ativos.length - 1} outro(s)';
  }

  /// Duas linhas curtas + tooltip com a lista completa (tabela).
  String _resumoItensLiminarCelula(Liminar l) {
    final ativos = liminarItensCompetenciaAtivos(l.atendimentoItens);
    if (ativos.isEmpty) {
      if (l.especialidade.trim().isNotEmpty ||
          l.procedimento.trim().isNotEmpty) {
        final p = <String>[];
        if (l.especialidade.trim().isNotEmpty) {
          p.add('Especialidade: ${l.especialidade.trim()}');
        }
        if (l.procedimento.trim().isNotEmpty) {
          p.add('Procedimento: ${l.procedimento.trim()}');
        }
        return p.join('\n');
      }
      return '—';
    }
    ativos.sort((a, b) {
      final oa = ordemCategoriaLiminarItem(a);
      final ob = ordemCategoriaLiminarItem(b);
      if (oa != ob) return oa.compareTo(ob);
      return a.id.compareTo(b.id);
    });
    const maxLinhas = 2;
    const maxChars = 86;
    final buf = StringBuffer();
    for (var i = 0; i < ativos.length && i < maxLinhas; i++) {
      if (i > 0) buf.writeln();
      var t = '• ${ativos[i].displayLabel}';
      if (t.length > maxChars) t = '${t.substring(0, maxChars - 1)}…';
      buf.write(t);
    }
    if (ativos.length > maxLinhas) {
      buf.writeln();
      buf.write('+ ${ativos.length - maxLinhas} outro(s)');
    }
    return buf.toString();
  }

  String _tooltipCompletoItensLiminar(Liminar l) {
    final ativos = liminarItensCompetenciaAtivos(l.atendimentoItens);
    if (ativos.isEmpty) {
      if (l.especialidade.trim().isNotEmpty ||
          l.procedimento.trim().isNotEmpty) {
        return _resumoItensLiminarCelula(l);
      }
      return 'Nenhum item detalhado no cadastro.';
    }
    ativos.sort((a, b) {
      final oa = ordemCategoriaLiminarItem(a);
      final ob = ordemCategoriaLiminarItem(b);
      if (oa != ob) return oa.compareTo(ob);
      return a.id.compareTo(b.id);
    });
    return ativos.map((e) => '• ${e.displayLabel}').join('\n');
  }

  Widget _celulaItensSolicitadosLista(
    Liminar l,
    DateTime agora,
    ThemeData theme,
  ) {
    final atraso = _listaLiminarEmAtraso(l, agora);
    final texto = _resumoItensLiminarCelula(l);
    return Tooltip(
      message: _tooltipCompletoItensLiminar(l),
      child: Text(
        texto,
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 11.5,
          height: 1.25,
          color: atraso ? Colors.red.shade900 : theme.colorScheme.onSurface,
          fontWeight: atraso ? FontWeight.w800 : FontWeight.w500,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final agora = DateTime.now();
    final comarcas = widget.repo.comarcasDistintas;
    final varasFiltro = _varasFiltradasPorComarca(_comarca);

    return FutureBuilder<(List<LiminarSetor>, List<UsuarioModel>)>(
      future: _cargaSetoresEUsuarios,
      builder: (context, snapAux) {
        final temAux = snapAux.hasData;
        final setoresList = snapAux.data?.$1 ?? const <LiminarSetor>[];
        final usuariosList = snapAux.data?.$2 ?? const <UsuarioModel>[];
        _nomesUsuariosFiltroSnapshot = {
          for (final u in usuariosList)
            if ((u.id ?? '').trim().isNotEmpty) (u.id!).trim(): u.nome.trim(),
        };
        final listagemAtiva = _resultadosListaAtivos;
        final restringe = widget.usuarioLogado?.isAdministrador != true &&
            !perfilVeLiminarIntegral(widget.perfilSisLiminar) &&
            temAux;
        final pastasOv = widget.acessoPastas != null &&
                widget.acessoPastas!.pastasVinculoForcado.isNotEmpty
            ? widget.acessoPastas!.pastasVinculoForcado
            : null;
        bool liminarNoRecortePerfil(Liminar l) =>
            liminarVisivelParaPerfilOperador(
              perfil: widget.perfilSisLiminar,
              usuarioId: widget.usuarioLogado?.id,
              liminar: l,
              setores: setoresList,
              pastasPermitidasOverride: pastasOv,
              usuario: widget.usuarioLogado,
            );

        final visiveisSoloPerfil = restringe && temAux
            ? widget.repo.all.where(liminarNoRecortePerfil).toList()
            : List<Liminar>.from(widget.repo.all);

        late final PaginatedResult<Liminar> res;
        late final List<Liminar> todosFiltrados;
        late final List<Liminar> todosFiltradosKpi;
        late final List<Liminar> visiveisRecorte;
        late final double somaValorCausaRecorte;

        if (!listagemAtiva) {
          res = PaginatedResult<Liminar>(
            items: const [],
            total: 0,
            page: 0,
            pageSize: _pageSize,
          );
          todosFiltrados = const [];
          todosFiltradosKpi = const [];
          visiveisRecorte = const [];
          somaValorCausaRecorte = 0;
        } else {
          res = widget.repo.getLiminares(_filtro(setoresList));
          final filtroSemPagina = _filtroDto(
            page: 0,
            pageSize: 2000000000,
            setoresTitulosPastas: setoresList,
          );
          todosFiltrados =
              filtrarEOrdenarLiminares(widget.repo.all, filtroSemPagina);
          todosFiltradosKpi = filtrarEOrdenarLiminares(
            widget.repo.all,
            _filtroDto(
              page: 0,
              pageSize: 2000000000,
              setoresTitulosPastas: setoresList,
              ignorarFiltroStatusParaKpi: true,
            ),
          );
          visiveisRecorte = restringe && temAux
              ? todosFiltrados.where(liminarNoRecortePerfil).toList()
              : todosFiltrados;
          somaValorCausaRecorte = visiveisRecorte.fold<double>(
              0, (s, l) => s + (l.valorCausa ?? 0));
        }

        final visiveisRecorteKpi = !listagemAtiva
            ? visiveisSoloPerfil
            : (restringe && temAux
                ? todosFiltradosKpi.where(liminarNoRecortePerfil).toList()
                : todosFiltradosKpi);

        final itemsMostrados = listagemAtiva
            ? (restringe
                ? res.items.where(liminarNoRecortePerfil).toList()
                : res.items)
            : const <Liminar>[];
        if (widget.usuarioLogado?.isAdministrador != true &&
            !perfilVeLiminarIntegral(widget.perfilSisLiminar) &&
            snapAux.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                    child: _kpiRecorteEstrategico(
                      theme,
                      visiveisRecorteKpi,
                      agora,
                      onCopiarJson: () async {
                        final escopo = listagemAtiva
                            ? 'lista_com_filtros_avancados'
                            : 'somente_visibilidade_perfil';
                        final json = _jsonIndicadoresRecorte(
                          visiveisRecorteKpi,
                          agora,
                          escopoIndicadores: escopo,
                        );
                        await Clipboard.setData(ClipboardData(text: json));
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Indicadores copiados (JSON).',
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  Flexible(
                    flex: 1,
                    fit: FlexFit.loose,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      child: Material(
                        color: Colors.white,
                        elevation: 0,
                        shadowColor: Colors.black26,
                        shape: RoundedRectangleBorder(
                          borderRadius:
                              BorderRadius.circular(SisLiminarTheme.radiusMd),
                          side: BorderSide(
                            color: theme.colorScheme.outlineVariant
                                .withValues(alpha: 0.5),
                          ),
                        ),
                        child: ExpansionTile(
                        tilePadding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 12),
                        title: Row(
                          children: [
                            const Icon(
                              Icons.tune_rounded,
                              size: 20,
                              color: SisLiminarTheme.sidebarActive,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Filtros avançados',
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            const SisLiminarAjudaCampo(
                              titulo: 'Filtros avançados',
                              texto:
                                  'A lista não carrega sozinha ao abrir a página: use «Listar com filtros atuais» abaixo '
                                  'ou toque num indicador de situação em «Indicadores do recorte». Os campos restringem '
                                  'processo judicial, processo inicial (quando cadastrado), patrono, tipo de pedido '
                                  '(«O que se pede» nos mesmos moldes dos chips), paciente, itens, pasta (menu e texto), '
                                  'assessor e responsável, comarca, vara e prioridades. Para filtrar por situação (status), '
                                  'use os indicadores acima. Todos os critérios se acumulam (E lógico). A pesquisa ampla '
                                  'varre ainda CNJ, SES-PRO, especialidade e textos gerais, mais processo inicial, patrono '
                                  'e categorias inferidas.',
                            ),
                          ],
                        ),
                        children: [
                          LayoutBuilder(
                            builder: (ctx, _) {
                              final painelCampos = Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(16, 0, 16, 16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    LayoutBuilder(
                                      builder: (context, c) {
                                        return Wrap(
                                          spacing: 12,
                                          runSpacing: 8,
                                          children: [
                                            SizedBox(
                                              width: c.maxWidth > 500
                                                  ? 220
                                                  : double.infinity,
                                              child: TextFormField(
                                                controller:
                                                    _filtroProcessoJudicial,
                                                decoration: _decFiltroComAjuda(
                                                  label:
                                                      'Processo judicial (CNJ)',
                                                  tituloAjuda:
                                                      'Processo judicial (CNJ)',
                                                  textoAjuda:
                                                      'Número único do processo na Justiça (padrão CNJ). O filtro localiza '
                                                      'qualquer processo cujo número contenha o texto digitado.',
                                                ),
                                                onChanged: (_) =>
                                                    setState(() => _page = 0),
                                              ),
                                            ),
                                            SizedBox(
                                              width: c.maxWidth > 500
                                                  ? 220
                                                  : double.infinity,
                                              child: TextFormField(
                                                controller: _filtroPaciente,
                                                decoration: _decFiltroComAjuda(
                                                  label: 'Paciente',
                                                  tituloAjuda: 'Paciente',
                                                  textoAjuda:
                                                      'Nome da pessoa vinculada à liminar. Busca por trecho do nome.',
                                                ),
                                                onChanged: (_) =>
                                                    setState(() => _page = 0),
                                              ),
                                            ),
                                            SizedBox(
                                              width: c.maxWidth > 500
                                                  ? 260
                                                  : double.infinity,
                                              child: TextFormField(
                                                controller:
                                                    _filtroProtocoloRegistro,
                                                decoration: _decFiltroComAjuda(
                                                  label:
                                                      'Protocolo de registro',
                                                  tituloAjuda:
                                                      'Protocolo de registro',
                                                  textoAjuda:
                                                      'Código interno atribuído no cadastro da liminar (ex.: REG-SES-LIM-…). '
                                                      'Busca por qualquer trecho do protocolo.',
                                                ),
                                                onChanged: (_) =>
                                                    setState(() => _page = 0),
                                              ),
                                            ),
                                            SizedBox(
                                              width: c.maxWidth > 500
                                                  ? 260
                                                  : double.infinity,
                                              child: TextFormField(
                                                controller:
                                                    _filtroProcessoInicial,
                                                decoration: _decFiltroComAjuda(
                                                  label:
                                                      'Processo inicial (CNJ)',
                                                  tituloAjuda:
                                                      'Processo inicial (CNJ)',
                                                  textoAjuda:
                                                      'Número do processo inicial, quando informado no cadastro. '
                                                      'Busca por qualquer trecho do número.',
                                                ),
                                                onChanged: (_) =>
                                                    setState(() => _page = 0),
                                              ),
                                            ),
                                            SizedBox(
                                              width: c.maxWidth > 500
                                                  ? double.infinity
                                                  : double.infinity,
                                              child: TextFormField(
                                                controller:
                                                    _filtroBuscaAvancada,
                                                decoration: _decFiltroComAjuda(
                                                  label:
                                                      'Pesquisa ampla (recorte)',
                                                  tituloAjuda: 'Pesquisa ampla',
                                                  textoAjuda:
                                                      'Várias palavras separadas por espaço: todas precisam aparecer em '
                                                      'algum lugar do recorte (CNJ, SES-PRO, paciente, protocolo, processo inicial, '
                                                      'patrono, categorias do pedido (chips inferidos ou gravados no cadastro), '
                                                      'especialidade, procedimento, comarca, vara e pedido completo — '
                                                      'códigos SIGTAP/CATMED/CATMAT, descrições, Home Care, busca por leito, '
                                                      'itens já inativos na pasta). Cumulativo com os demais filtros.',
                                                ),
                                                onChanged: (_) =>
                                                    setState(() => _page = 0),
                                              ),
                                            ),
                                            SizedBox(
                                              width: c.maxWidth > 500
                                                  ? 200
                                                  : double.infinity,
                                              child: DropdownButtonFormField<
                                                  String?>(
                                                key: ValueKey<String?>(
                                                    'filtro_comarca_$_comarca'),
                                                initialValue: _comarca,
                                                isExpanded: true,
                                                menuMaxHeight: 420,
                                                decoration:
                                                    _decFiltroComAjudaELupa(
                                                  label: 'Comarca',
                                                  tituloAjuda: 'Comarca',
                                                  textoAjuda:
                                                      'Circunscrição judiciária onde o processo tramita. Restringe a lista '
                                                      'à comarca escolhida. Ao alterar a comarca, a lista de varas é limitada '
                                                      'às varas já registradas nessa comarca no sistema. A lupa abre busca '
                                                      'com filtro textual sobre todas as comarcas.',
                                                  onBuscaAvancada: () =>
                                                      _abrirBuscaListaString(
                                                    titulo:
                                                        'Busca avançada — Comarca',
                                                    opcoes: comarcas,
                                                    onEscolhido: (v) {
                                                      setState(() {
                                                        _comarca = v;
                                                        _vara = null;
                                                        _page = 0;
                                                      });
                                                    },
                                                  ),
                                                ),
                                                items: _itensDropdownComarca(
                                                    comarcas),
                                                onChanged: (v) => setState(() {
                                                  _comarca = v;
                                                  _vara = null;
                                                  _page = 0;
                                                }),
                                              ),
                                            ),
                                            SizedBox(
                                              width: c.maxWidth > 500
                                                  ? 280
                                                  : double.infinity,
                                              child: DropdownButtonFormField<
                                                  String?>(
                                                key: ValueKey<String?>(
                                                    'filtro_vara_$_comarca|$_vara'),
                                                initialValue: _vara,
                                                isExpanded: true,
                                                menuMaxHeight: 480,
                                                decoration:
                                                    _decFiltroComAjudaELupa(
                                                  label: 'Vara',
                                                  tituloAjuda: 'Vara',
                                                  textoAjuda:
                                                      'Unidade judicial específica dentro da comarca (ex.: 1ª Vara Cível). '
                                                      'Com uma comarca selecionada, só aparecem varas já usadas nessa comarca. '
                                                      'Filtra processos distribuídos na vara escolhida. A lupa abre busca com filtro.',
                                                  onBuscaAvancada: () =>
                                                      _abrirBuscaListaString(
                                                    titulo:
                                                        'Busca avançada — Vara',
                                                    opcoes: varasFiltro,
                                                    onEscolhido: (v) {
                                                      setState(() {
                                                        _vara = v;
                                                        _page = 0;
                                                      });
                                                    },
                                                  ),
                                                ),
                                                items: _itensDropdownVara(
                                                    varasFiltro),
                                                onChanged: (v) => setState(() {
                                                  _vara = v;
                                                  _page = 0;
                                                }),
                                              ),
                                            ),
                                            SizedBox(
                                              width: c.maxWidth > 500
                                                  ? 180
                                                  : double.infinity,
                                              child: DropdownButtonFormField<
                                                  String?>(
                                                key: ValueKey<String?>(
                                                    'filtro_pri_$_prioridade'),
                                                initialValue: _prioridade,
                                                isExpanded: true,
                                                decoration: _decFiltroComAjuda(
                                                  label: 'Prioridade',
                                                  tituloAjuda: 'Prioridade',
                                                  textoAjuda:
                                                      'Grau de urgência cadastrado na liminar (ex.: urgência, eletivo).',
                                                ),
                                                items: [
                                                  const DropdownMenuItem<
                                                      String?>(
                                                    value: null,
                                                    child: Text('Todas'),
                                                  ),
                                                  ...PrioridadeLiminar.values
                                                      .map(
                                                    (p) => DropdownMenuItem<
                                                        String?>(
                                                      value: p.dbValue,
                                                      child: Text(p.labelPt),
                                                    ),
                                                  ),
                                                ],
                                                onChanged: (v) => setState(() {
                                                  _prioridade = v;
                                                  _page = 0;
                                                }),
                                              ),
                                            ),
                                            SizedBox(
                                              width: c.maxWidth > 500
                                                  ? 210
                                                  : double.infinity,
                                              child: DropdownButtonFormField<
                                                  bool?>(
                                                key: ValueKey(
                                                    'filtro_secs_$_prioridadeSecretarioSaude'),
                                                initialValue:
                                                    _prioridadeSecretarioSaude,
                                                isExpanded: true,
                                                decoration: _decFiltroComAjuda(
                                                  label:
                                                      'Prioridade Sec. Saúde',
                                                  tituloAjuda:
                                                      'Prioridade secretário(a) de saúde',
                                                  textoAjuda:
                                                      'Indica se a liminar foi marcada com prioridade definida pela '
                                                      'secretaria de saúde (critério institucional de gestão).',
                                                ),
                                                items: const [
                                                  DropdownMenuItem<bool?>(
                                                    value: null,
                                                    child: Text('Todas'),
                                                  ),
                                                  DropdownMenuItem<bool?>(
                                                    value: true,
                                                    child: Text(
                                                        'Somente com prioridade'),
                                                  ),
                                                  DropdownMenuItem<bool?>(
                                                    value: false,
                                                    child: Text(
                                                        'Somente sem prioridade'),
                                                  ),
                                                ],
                                                onChanged: (v) => setState(() {
                                                  _prioridadeSecretarioSaude =
                                                      v;
                                                  _page = 0;
                                                }),
                                              ),
                                            ),
                                            SizedBox(
                                              width: c.maxWidth > 500
                                                  ? 220
                                                  : double.infinity,
                                              child:
                                                  DropdownButtonFormField<int?>(
                                                key: ValueKey(
                                                    'filtro_pasta_$_pastaCitadaNumero'),
                                                initialValue:
                                                    _pastaCitadaNumero,
                                                isExpanded: true,
                                                decoration: _decFiltroComAjuda(
                                                  label: 'Pasta citada',
                                                  tituloAjuda:
                                                      'Pasta de assessoramento',
                                                  textoAjuda:
                                                      'Competência temática (ex.: medicamentos, NAJ) em que a liminar possui '
                                                      'itens ou trâmite. Filtra processos que citam aquela pasta.',
                                                ),
                                                items: [
                                                  const DropdownMenuItem<int?>(
                                                    value: null,
                                                    child: Text('Todas'),
                                                  ),
                                                  ...PastaAssessoramento.values
                                                      .map(
                                                    (p) =>
                                                        DropdownMenuItem<int?>(
                                                      value: p.numero,
                                                      child: Text(
                                                        'P${p.numero} · ${p.marcaDaguaAssessoramento}',
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                                onChanged: (v) => setState(() {
                                                  _pastaCitadaNumero = v;
                                                  _page = 0;
                                                }),
                                              ),
                                            ),
                                            SizedBox(
                                              width: c.maxWidth > 500
                                                  ? 240
                                                  : double.infinity,
                                              child: TextFormField(
                                                controller: _filtroPastaTexto,
                                                decoration: _decFiltroComAjuda(
                                                  label: 'Pasta (texto livre)',
                                                  tituloAjuda:
                                                      'Pasta — texto livre',
                                                  textoAjuda:
                                                      'Trecho em sigla (ex.: SAF), nome da pasta ou número (P1). '
                                                      'Cumulativo com «Pasta citada» e demais filtros.',
                                                ),
                                                onChanged: (_) =>
                                                    setState(() => _page = 0),
                                              ),
                                            ),
                                            SizedBox(
                                              width: c.maxWidth > 500
                                                  ? 300
                                                  : double.infinity,
                                              child: TextFormField(
                                                controller: _filtroItensPedido,
                                                decoration: _decFiltroComAjuda(
                                                  label: 'Itens do pedido',
                                                  tituloAjuda:
                                                      'Itens do pedido',
                                                  textoAjuda:
                                                      'Busca em todo o pedido de atendimento: descrições, códigos (SIGTAP, '
                                                      'SIAG/CATMED, CATMAT, NCM, PDM), especialidade da consulta, Home Care, '
                                                      'busca por leito, transferência — inclusive itens com competência '
                                                      'já encerrada na pasta. Várias palavras (espaço): todas devem '
                                                      'aparecer em algum trecho. Cumulativo com os demais filtros.',
                                                ),
                                                onChanged: (_) =>
                                                    setState(() => _page = 0),
                                              ),
                                            ),
                                            SizedBox(
                                              width: c.maxWidth > 500
                                                  ? 240
                                                  : double.infinity,
                                              child:
                                                  DropdownButtonFormField<
                                                      String?>(
                                                key: ValueKey<String?>(
                                                  'filtro_chip_pedido_$_chipPedidoFiltro',
                                                ),
                                                initialValue: _chipPedidoFiltro,
                                                isExpanded: true,
                                                menuMaxHeight: 440,
                                                decoration: _decFiltroComAjuda(
                                                  label: 'Tipo de pedido (chip)',
                                                  tituloAjuda:
                                                      'O que se pede na liminar',
                                                  textoAjuda:
                                                      'Mesmas categorias do cadastro («Medicamento», «Insumos», etc.). '
                                                      'Considera rótulos gravados nos pedidos por pasta e os tipos '
                                                      'inferidos dos itens de atendimento (como nos chips da tela nova liminar).',
                                                ),
                                                items: [
                                                  const DropdownMenuItem<
                                                      String?>(
                                                    value: null,
                                                    child: Text('Todas'),
                                                  ),
                                                  ...kChipsPedidoLiminarOrdemCadastro
                                                      .map(
                                                    (chip) =>
                                                        DropdownMenuItem<
                                                            String?>(
                                                      value: chip,
                                                      child: Text(chip),
                                                    ),
                                                  ),
                                                ],
                                                onChanged: (v) => setState(() {
                                                  _chipPedidoFiltro = v;
                                                  _page = 0;
                                                }),
                                              ),
                                            ),
                                            SizedBox(
                                              width: c.maxWidth > 500
                                                  ? 220
                                                  : double.infinity,
                                              child:
                                                  DropdownButtonFormField<
                                                      String?>(
                                                key: ValueKey<String?>(
                                                  'filtro_patrono_$_patronoTituloFiltro',
                                                ),
                                                initialValue:
                                                    _patronoTituloFiltro,
                                                isExpanded: true,
                                                menuMaxHeight: 380,
                                                decoration: _decFiltroComAjuda(
                                                  label: 'Patrono',
                                                  tituloAjuda: 'Patrono',
                                                  textoAjuda:
                                                      'Patrono institucional cadastrado na liminar. Opções nos mesmos '
                                                      'rótulos do formulário de cadastro (inclui legados reconhecidos '
                                                      'pela mesma normalização).',
                                                ),
                                                items: [
                                                  const DropdownMenuItem<
                                                      String?>(
                                                    value: null,
                                                    child: Text('Todas'),
                                                  ),
                                                  ...kPatronoOpcoesLiminar.map(
                                                    (op) {
                                                      final tit = formatoTituloPatronoOpcaoLista(
                                                          op);
                                                      return DropdownMenuItem<
                                                          String?>(
                                                        value: tit,
                                                        child: Text(tit),
                                                      );
                                                    },
                                                  ),
                                                ],
                                                onChanged: (v) => setState(() {
                                                  _patronoTituloFiltro = v;
                                                  _page = 0;
                                                }),
                                              ),
                                            ),
                                            SizedBox(
                                              width: c.maxWidth > 500
                                                  ? 240
                                                  : double.infinity,
                                              child: TextFormField(
                                                controller: _filtroAssessorNome,
                                                decoration: _decFiltroComAjuda(
                                                  label: 'Assessor (nome)',
                                                  tituloAjuda: 'Assessor',
                                                  textoAjuda:
                                                      'Trecho no assessor principal ou nos assessores por pasta '
                                                      '(UUIDs resolvidos pela lista de usuários). Cumulativo.',
                                                ),
                                                onChanged: (_) =>
                                                    setState(() => _page = 0),
                                              ),
                                            ),
                                            SizedBox(
                                              width: c.maxWidth > 500
                                                  ? 260
                                                  : double.infinity,
                                              child: TextFormField(
                                                controller:
                                                    _filtroResponsavelNome,
                                                decoration: _decFiltroComAjuda(
                                                  label: 'Responsável (nome)',
                                                  tituloAjuda: 'Responsável',
                                                  textoAjuda:
                                                      'Trecho no técnico responsável ou nos destinatários responsáveis '
                                                      'na trilha. Cumulativo.',
                                                ),
                                                onChanged: (_) =>
                                                    setState(() => _page = 0),
                                              ),
                                            ),
                                          ],
                                        );
                                      },
                                    ),
                                  ],
                                ),
                              );
                              final alturaPainel =
                                  MediaQuery.sizeOf(ctx).height;
                              final maxH = (alturaPainel * 0.42)
                                  .clamp(220.0, 520.0);
                              return ConstrainedBox(
                                constraints: BoxConstraints(maxHeight: maxH),
                                child: SingleChildScrollView(
                                  child: painelCampos,
                                ),
                              );
                            },
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: FilledButton.icon(
                                onPressed: _ativarListagemComFiltrosAtuais,
                                icon: const Icon(Icons.search_rounded),
                                label: const Text('Listar com filtros atuais'),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: !listagemAtiva
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(32),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.filter_alt_outlined,
                                    size: 56,
                                    color: Colors.grey.shade400,
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    'Lista ainda não carregada',
                                    style:
                                        theme.textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: Colors.grey.shade800,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Use «Listar com filtros atuais» nos filtros avançados ou toque num indicador '
                                    'de situação (um por vez) para carregar a lista. Se limpar o indicador de situação '
                                    '(toque de novo no mesmo), a tabela esvazia até um novo pedido.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: Colors.grey.shade600,
                                      height: 1.4,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : itemsMostrados.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(32),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.inbox_outlined,
                                    size: 56,
                                    color: Colors.grey.shade400,
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    'Nenhuma liminar encontrada',
                                    style:
                                        theme.textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: Colors.grey.shade800,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Ajuste os filtros ou cadastre uma nova liminar.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: Colors.grey.shade600,
                                      height: 1.4,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : LayoutBuilder(
                            builder: (context, c) {
                              /// Evita `Expanded` + `ListView` com altura residual ~0 quando os KPI
                              /// ocupam quase toda a viewport (lista «some» até arrastar).
                              if (c.maxWidth < 900) {
                                return ScrollConfiguration(
                                  behavior:
                                      ScrollConfiguration.of(context).copyWith(
                                    dragDevices: {
                                      PointerDeviceKind.touch,
                                      PointerDeviceKind.mouse,
                                      PointerDeviceKind.trackpad,
                                      PointerDeviceKind.stylus,
                                      PointerDeviceKind.unknown,
                                    },
                                  ),
                                  child: SingleChildScrollView(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        ListView.separated(
                                          shrinkWrap: true,
                                          physics:
                                              const NeverScrollableScrollPhysics(),
                                          padding: const EdgeInsets.fromLTRB(
                                              16, 0, 16, 8),
                                          itemCount: itemsMostrados.length,
                                          separatorBuilder: (_, __) =>
                                              const SizedBox(height: 10),
                                          itemBuilder: (context, i) {
                                            final l = itemsMostrados[i];
                                            final st =
                                                statusParaExibicao(l, agora);
                                            final fundoLinha =
                                                _corFundoLinhaListaPorStatus(
                                                    l, agora);
                                            final emAtraso =
                                                st == StatusLiminar.atrasada;
                                            final cumprida =
                                                st == StatusLiminar.cumprida;
                                            return Material(
                                              color: fundoLinha ?? Colors.white,
                                              elevation: 0,
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(
                                                        SisLiminarTheme
                                                            .radiusMd),
                                                side: BorderSide(
                                                  color: emAtraso
                                                      ? Colors.red.shade400
                                                          .withValues(
                                                              alpha: 0.9)
                                                      : cumprida
                                                          ? Colors
                                                              .green.shade600
                                                              .withValues(
                                                                  alpha: 0.48)
                                                          : theme.colorScheme
                                                              .outlineVariant
                                                              .withValues(
                                                                  alpha: 0.45),
                                                  width: emAtraso ? 1.5 : 1,
                                                ),
                                              ),
                                              child: InkWell(
                                                borderRadius:
                                                    BorderRadius.circular(
                                                        SisLiminarTheme
                                                            .radiusMd),
                                                onTap: () =>
                                                    widget.onAbrirLiminar(l.id),
                                                child: Padding(
                                                  padding:
                                                      const EdgeInsets.all(14),
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Row(
                                                        crossAxisAlignment:
                                                            CrossAxisAlignment
                                                                .start,
                                                        children: [
                                                          Column(
                                                            crossAxisAlignment:
                                                                CrossAxisAlignment
                                                                    .start,
                                                            children: [
                                                              if (l
                                                                  .isPreliminar)
                                                                Padding(
                                                                  padding:
                                                                      const EdgeInsets
                                                                          .only(
                                                                          bottom:
                                                                              6),
                                                                  child: Chip(
                                                                    label: Text(
                                                                      CategoriaRegistroLiminar
                                                                          .preliminar
                                                                          .labelPtUi,
                                                                      style: const TextStyle(
                                                                          fontSize:
                                                                              11),
                                                                    ),
                                                                    visualDensity:
                                                                        VisualDensity
                                                                            .compact,
                                                                    padding:
                                                                        EdgeInsets
                                                                            .zero,
                                                                    backgroundColor: Colors
                                                                        .blueGrey
                                                                        .shade100,
                                                                  ),
                                                                ),
                                                              _chipStatus(st),
                                                            ],
                                                          ),
                                                          const SizedBox(
                                                              width: 10),
                                                          Expanded(
                                                            child: Column(
                                                              crossAxisAlignment:
                                                                  CrossAxisAlignment
                                                                      .start,
                                                              children: [
                                                                Text(
                                                                  'Processo judicial (CNJ)',
                                                                  style:
                                                                      TextStyle(
                                                                    fontSize:
                                                                        11,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w600,
                                                                    color: Colors
                                                                        .grey
                                                                        .shade600,
                                                                  ),
                                                                ),
                                                                const SizedBox(
                                                                    height: 2),
                                                                SelectableText(
                                                                  _cnjExibicao(
                                                                      l),
                                                                  style:
                                                                      const TextStyle(
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w800,
                                                                    fontSize:
                                                                        15,
                                                                  ),
                                                                ),
                                                                const SizedBox(
                                                                    height: 4),
                                                                _linhaAssessorEResponsavelSetorSobCnj(
                                                                  context,
                                                                  l,
                                                                  setoresList,
                                                                  usuariosList,
                                                                  fontSize:
                                                                      12.5,
                                                                ),
                                                                if (l
                                                                    .processoSigadoc
                                                                    .trim()
                                                                    .isNotEmpty) ...[
                                                                  const SizedBox(
                                                                      height:
                                                                          6),
                                                                  Text(
                                                                    'SES-PRO',
                                                                    style:
                                                                        TextStyle(
                                                                      fontSize:
                                                                          11,
                                                                      fontWeight:
                                                                          FontWeight
                                                                              .w600,
                                                                      color: Colors
                                                                          .grey
                                                                          .shade600,
                                                                    ),
                                                                  ),
                                                                  const SizedBox(
                                                                      height:
                                                                          2),
                                                                  LiminarProcessoSigadocLabel(
                                                                    l.processoSigadoc,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w700,
                                                                  ),
                                                                ],
                                                              ],
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                      const Divider(height: 20),
                                                      Text(
                                                        l.nomePacientesParaListagens,
                                                        style: const TextStyle(
                                                          fontWeight:
                                                              FontWeight.w600,
                                                        ),
                                                      ),
                                                      if (l.sexoPaciente ==
                                                              'M' ||
                                                          l.sexoPaciente == 'F')
                                                        Text(
                                                          l.sexoPaciente == 'M'
                                                              ? 'Masculino'
                                                              : 'Feminino',
                                                          style: TextStyle(
                                                            fontSize: 12,
                                                            color: Colors
                                                                .grey.shade700,
                                                          ),
                                                        ),
                                                      const SizedBox(height: 8),
                                                      Wrap(
                                                        spacing: 12,
                                                        runSpacing: 6,
                                                        children: [
                                                          _kvMini(
                                                            'Item do pedido',
                                                            _resumoItensLiminarUmaLinha(
                                                              l,
                                                              maxChars: 92,
                                                            ),
                                                            destaqueAtraso:
                                                                emAtraso,
                                                            tooltipValor:
                                                                _tooltipCompletoItensLiminar(
                                                                    l),
                                                          ),
                                                          Column(
                                                            crossAxisAlignment:
                                                                CrossAxisAlignment
                                                                    .start,
                                                            children: [
                                                              Text(
                                                                'Prazo',
                                                                style:
                                                                    TextStyle(
                                                                  fontSize: 10,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w600,
                                                                  color: Colors
                                                                      .grey
                                                                      .shade600,
                                                                ),
                                                              ),
                                                              _celulaPrazoLista(
                                                                  l, agora),
                                                            ],
                                                          ),
                                                          _kvMini(
                                                            'Prioridade',
                                                            l.prioridade
                                                                .labelPt,
                                                          ),
                                                          _kvMini(
                                                              'Vara', l.vara),
                                                          _kvMini(
                                                            'Comarca',
                                                            l.comarca,
                                                          ),
                                                        ],
                                                      ),
                                                      const SizedBox(
                                                          height: 10),
                                                      Row(
                                                        children: [
                                                          const Spacer(),
                                                          _acoesLinha(l),
                                                        ],
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            );
                                          },
                                        ),
                                        Padding(
                                          padding: const EdgeInsets.fromLTRB(
                                              16, 0, 16, 88),
                                          child: Material(
                                            color: _kResumoFiltradoFundo,
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(
                                                      SisLiminarTheme.radiusMd),
                                              side: BorderSide(
                                                color: _kResumoFiltradoBordaTop
                                                    .withValues(alpha: 0.55),
                                                width: 1.5,
                                              ),
                                            ),
                                            elevation: 0,
                                            shadowColor: Colors.transparent,
                                            child: Padding(
                                              padding: const EdgeInsets.all(14),
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    'Resumo do recorte filtrado',
                                                    style: theme
                                                        .textTheme.titleSmall
                                                        ?.copyWith(
                                                      fontWeight:
                                                          FontWeight.w900,
                                                      color: SisLiminarTheme
                                                          .sidebarBg,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 6),
                                                  Text(
                                                    !listagemAtiva
                                                        ? 'Carregue a lista para ver o resumo do recorte filtrado.'
                                                        : visiveisRecorte
                                                                .isEmpty
                                                            ? 'Nenhum registro no recorte.'
                                                            : '${visiveisRecorte.length} liminar(es) · Total valor da causa: ${_moeda.format(somaValorCausaRecorte)}',
                                                    style: TextStyle(
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      height: 1.35,
                                                      color: theme.colorScheme
                                                          .onSurface,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              }
                              final tableMinW =
                                  math.max(c.maxWidth - 32, 1180).toDouble();
                              return ScrollConfiguration(
                                behavior:
                                    const MaterialScrollBehavior().copyWith(
                                  dragDevices: {
                                    PointerDeviceKind.touch,
                                    PointerDeviceKind.mouse,
                                    PointerDeviceKind.trackpad,
                                    PointerDeviceKind.stylus,
                                    PointerDeviceKind.unknown,
                                  },
                                ),
                                child: Scrollbar(
                                  child: SingleChildScrollView(
                                    padding: const EdgeInsets.fromLTRB(
                                        16, 0, 16, 88),
                                    scrollDirection: Axis.vertical,
                                    child: SingleChildScrollView(
                                      scrollDirection: Axis.horizontal,
                                      child: ConstrainedBox(
                                        constraints: BoxConstraints(
                                          minWidth: tableMinW,
                                        ),
                                        child: DataTable(
                                          showCheckboxColumn: false,
                                          // CNJ + assessor + SES-PRO (opcional).
                                          dataRowMinHeight: 84,
                                          dataRowMaxHeight: 128,
                                          headingRowColor:
                                              WidgetStateProperty.all(
                                            SisLiminarTheme.sidebarBg
                                                .withValues(alpha: 0.06),
                                          ),
                                          headingTextStyle: theme
                                              .textTheme.labelLarge
                                              ?.copyWith(
                                            fontWeight: FontWeight.w800,
                                            color: theme.colorScheme.onSurface,
                                          ),
                                          columns: [
                                            _dataColAjuda(
                                              'Status',
                                              'Status',
                                              'Situação atual (prazo, cumprimentos e trâmites). A tabela prioriza atrasadas e deixa cumpridas por último.',
                                            ),
                                            _dataColAjuda(
                                              'Processo judicial (CNJ)',
                                              'Processo judicial (CNJ)',
                                              'Número CNJ, assessor e responsável pelo setor quando aplicável, e SES-PRO.',
                                            ),
                                            _dataColAjuda(
                                              'Item do pedido',
                                              'Item do pedido',
                                              'Resumo dos itens com competência ativa. Passe o cursor para a lista completa.',
                                            ),
                                            _dataColAjuda(
                                              'Prazo',
                                              'Prazo',
                                              'Data limite de referência ao cumprimento (derivada da data/hora de recebimento '
                                                  'e prioridades). Quando a situação é «Atrasada», mostra também quantos dias '
                                                  'corridos já passaram após esse prazo.',
                                            ),
                                            _dataColAjuda(
                                              'Prioridade',
                                              'Prioridade',
                                              'Urgência cadastrada.',
                                            ),
                                            _dataColAjuda(
                                              'Vara',
                                              'Vara',
                                              'Órgão julgador.',
                                            ),
                                            _dataColAjuda(
                                              'Ações',
                                              'Ações',
                                              'Abrir ficha ou operações do perfil.',
                                            ),
                                          ],
                                          rows: [
                                            for (final l in itemsMostrados)
                                              DataRow(
                                                color: () {
                                                  final c =
                                                      _corFundoLinhaListaPorStatus(
                                                          l, agora);
                                                  return c != null
                                                      ? WidgetStatePropertyAll(
                                                          c)
                                                      : null;
                                                }(),
                                                onSelectChanged: (_) =>
                                                    widget.onAbrirLiminar(l.id),
                                                cells: [
                                                  DataCell(
                                                    Column(
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .start,
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      children: [
                                                        if (l.isPreliminar)
                                                          Padding(
                                                            padding:
                                                                const EdgeInsets
                                                                    .only(
                                                                    bottom: 6),
                                                            child: Chip(
                                                              label: Text(
                                                                CategoriaRegistroLiminar
                                                                    .preliminar
                                                                    .labelPtUi,
                                                                style:
                                                                    const TextStyle(
                                                                        fontSize:
                                                                            10),
                                                              ),
                                                              visualDensity:
                                                                  VisualDensity
                                                                      .compact,
                                                              padding:
                                                                  EdgeInsets
                                                                      .zero,
                                                              materialTapTargetSize:
                                                                  MaterialTapTargetSize
                                                                      .shrinkWrap,
                                                              backgroundColor:
                                                                  Colors
                                                                      .blueGrey
                                                                      .shade100,
                                                            ),
                                                          ),
                                                        _chipStatus(
                                                            statusParaExibicao(
                                                                l, agora)),
                                                      ],
                                                    ),
                                                  ),
                                                  DataCell(
                                                    InkWell(
                                                      onTap: () => widget
                                                          .onAbrirLiminar(l.id),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              4),
                                                      child: Padding(
                                                        padding:
                                                            const EdgeInsets
                                                                .symmetric(
                                                          vertical: 4,
                                                        ),
                                                        child: Column(
                                                          crossAxisAlignment:
                                                              CrossAxisAlignment
                                                                  .start,
                                                          mainAxisSize:
                                                              MainAxisSize.min,
                                                          children: [
                                                            Text(
                                                              _cnjExibicao(l),
                                                              style: TextStyle(
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w700,
                                                                fontSize: 13,
                                                                color: theme
                                                                    .colorScheme
                                                                    .primary,
                                                                decoration:
                                                                    TextDecoration
                                                                        .underline,
                                                                decorationColor: theme
                                                                    .colorScheme
                                                                    .primary
                                                                    .withValues(
                                                                        alpha:
                                                                            0.4),
                                                              ),
                                                            ),
                                                            const SizedBox(
                                                                height: 4),
                                                            _linhaAssessorEResponsavelSetorSobCnj(
                                                              context,
                                                              l,
                                                              setoresList,
                                                              usuariosList,
                                                              fontSize: 11.5,
                                                            ),
                                                            if (l
                                                                .processoSigadoc
                                                                .trim()
                                                                .isNotEmpty) ...[
                                                              const SizedBox(
                                                                  height: 4),
                                                              LiminarProcessoSigadocLabel(
                                                                l.processoSigadoc,
                                                                style:
                                                                    TextStyle(
                                                                  fontSize:
                                                                      11.5,
                                                                  height: 1.2,
                                                                  color: theme
                                                                      .colorScheme
                                                                      .onSurfaceVariant,
                                                                ),
                                                              ),
                                                            ],
                                                          ],
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                  DataCell(
                                                    ConstrainedBox(
                                                      constraints:
                                                          const BoxConstraints(
                                                              maxWidth: 300),
                                                      child:
                                                          _celulaItensSolicitadosLista(
                                                        l,
                                                        agora,
                                                        theme,
                                                      ),
                                                    ),
                                                  ),
                                                  DataCell(_celulaPrazoLista(
                                                      l, agora)),
                                                  DataCell(
                                                    ConstrainedBox(
                                                      constraints:
                                                          const BoxConstraints(
                                                              maxWidth: 200),
                                                      child: _celulaPrioridade(
                                                          l,
                                                          compacta: true),
                                                    ),
                                                  ),
                                                  DataCell(
                                                    ConstrainedBox(
                                                      constraints:
                                                          const BoxConstraints(
                                                              maxWidth: 420),
                                                      child: Text(
                                                        l.vara,
                                                        maxLines: 5,
                                                        softWrap: true,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                      ),
                                                    ),
                                                  ),
                                                  DataCell(_acoesLinha(l)),
                                                ],
                                              ),
                                            DataRow(
                                              color:
                                                  const WidgetStatePropertyAll(
                                                      _kResumoFiltradoFundo),
                                              cells: [
                                                const DataCell(
                                                  Text(
                                                    'Resumo (filtrado)',
                                                    style: TextStyle(
                                                      fontWeight:
                                                          FontWeight.w900,
                                                      color: SisLiminarTheme
                                                          .sidebarBg,
                                                    ),
                                                  ),
                                                ),
                                                DataCell(
                                                  Text(
                                                    !listagemAtiva
                                                        ? 'Carregue a lista para ver o resumo filtrado.'
                                                        : visiveisRecorte
                                                                .isEmpty
                                                            ? '—'
                                                            : '${visiveisRecorte.length} liminar(es)\n'
                                                                'Valor causa: ${_moeda.format(somaValorCausaRecorte)}',
                                                    style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      height: 1.25,
                                                    ),
                                                  ),
                                                ),
                                                const DataCell(Text('—')),
                                                const DataCell(Text('—')),
                                                const DataCell(Text('—')),
                                                const DataCell(Text('—')),
                                                const DataCell(Text('—')),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                  Material(
                    color: theme.colorScheme.surfaceContainerHighest
                        .withValues(alpha: 0.5),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 10),
                      child: Row(
                        children: [
                          Builder(
                            builder: (context) {
                              if (!listagemAtiva) {
                                return Text(
                                  'Lista ainda não carregada · Use filtros e «Listar com filtros atuais» ou um indicador de situação.',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                );
                              }
                              final total = res.total;
                              final totalPaginas = total <= 0
                                  ? 1
                                  : math.max(
                                      1,
                                      ((total + _pageSize - 1) / _pageSize)
                                          .floor(),
                                    );
                              final rotulo = restringe
                                  ? 'Nesta página: ${itemsMostrados.length} (visão ${widget.perfilSisLiminar?.labelPt ?? '—'}) · '
                                      'Página ${_page + 1} de $totalPaginas · $_pageSize por página'
                                  : 'Total: $total · Página ${_page + 1} de $totalPaginas · $_pageSize por página';
                              return Text(
                                rotulo,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              );
                            },
                          ),
                          const Spacer(),
                          TextButton(
                            onPressed: listagemAtiva && _page > 0
                                ? () => setState(() => _page--)
                                : null,
                            child: const Text('Anterior'),
                          ),
                          TextButton(
                            onPressed: listagemAtiva &&
                                    (_page + 1) * _pageSize < res.total
                                ? () => setState(() => _page++)
                                : null,
                            child: const Text('Próxima'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (!widget.somenteLeitura)
              Positioned(
                right: 20,
                bottom: 72,
                child: FloatingActionButton.extended(
                  onPressed: _abrirNovaLiminar,
                  backgroundColor: SisLiminarTheme.sidebarBg,
                  foregroundColor: Colors.white,
                  icon: const Icon(Icons.add),
                  label: const Text('Nova liminar'),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _kvMini(
    String k,
    String v, {
    bool destaqueAtraso = false,
    String? tooltipValor,
  }) {
    final estiloValor = TextStyle(
      fontSize: 12,
      fontWeight: destaqueAtraso ? FontWeight.w800 : FontWeight.w600,
      color: destaqueAtraso ? Colors.red.shade900 : null,
    );
    final valorCh = Text(
      v,
      style: estiloValor,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          k,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: Colors.grey.shade600,
          ),
        ),
        if (tooltipValor != null && tooltipValor.trim().isNotEmpty)
          Tooltip(
            message: tooltipValor,
            child: valorCh,
          )
        else
          valorCh,
      ],
    );
  }
}

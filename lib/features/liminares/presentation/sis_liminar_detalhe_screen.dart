import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../modules/usuarios/models/usuario_model.dart';
import '../../../modules/usuarios/repositories/usuario_repository.dart';
import '../data/liminares_repository.dart';
import '../data/sis_liminar_perfil_operador_efetivo.dart';
import '../domain/liminar_faixa_etaria.dart';
import '../domain/liminar_fluxo_pasta.dart';
import '../domain/liminar_atendimento_item.dart';
import '../domain/liminar_assessoramento_pastas.dart';
import '../domain/liminar_models.dart';
import '../domain/paciente_classificacao_etaria_vinculo_liminar.dart';
import '../domain/liminar_rules.dart';
import '../domain/sis_liminar_perfil_operador.dart';
import '../domain/sis_liminar_visibilidade.dart';
import 'liminar_incluir_item_extra_dialog.dart';
import 'liminar_redistribuir_assessor_dialog.dart';
import 'liminar_tecnico_responsavel_setor_dialog.dart';
import 'liminar_trocar_vara_comarca_dialog.dart';
import 'registrar_cumprimento_sheet.dart';
import 'sis_liminar_nova_liminar_dialog.dart';
import 'sis_liminar_pdf_preview_dialog.dart';
import 'sis_liminar_theme.dart';
import 'widgets/liminar_processo_sigadoc_label.dart';
import 'widgets/sis_liminar_detalhe_chat_panel.dart';
import 'widgets/sis_liminar_historico_timeline.dart';
import 'widgets/sis_liminar_tramites_pastas_panel.dart';

class SisLiminarDetalheScreen extends StatefulWidget {
  const SisLiminarDetalheScreen({
    super.key,
    required this.liminarId,
    required this.repo,
    required this.onChanged,
    this.usuarioLogado,
    this.meuSetorCompetenteId,
    this.perfilSisLiminar,
    this.somenteLeitura = false,
    this.pastasPermitidasOverride,
  });

  final String liminarId;
  final LiminaresRepository repo;
  final VoidCallback onChanged;
  final UsuarioModel? usuarioLogado;
  final String? meuSetorCompetenteId;

  /// Papel no módulo (menu Administração no shell).
  final SisLiminarPerfilOperador? perfilSisLiminar;

  /// Convidado / simulação: sem ações de edição ou trâmite.
  final bool somenteLeitura;

  /// Simulação assessor/responsável: recorte de pastas sem vínculo real no cadastro.
  final Set<int>? pastasPermitidasOverride;

  @override
  State<SisLiminarDetalheScreen> createState() =>
      _SisLiminarDetalheScreenState();
}

class _SisLiminarDetalheScreenState extends State<SisLiminarDetalheScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tab;
  late Future<List<LiminarPaciente>> _cargaPacientes;

  Future<List<LiminarPaciente>> _carregarPacientesDaLiminar(Liminar? lim) async {
    if (lim == null) return [];
    final ids = lim.pacientesIdsEfetivos;
    if (ids.isEmpty) return [];
    final results =
        await Future.wait(ids.map(widget.repo.pacienteLiminarPorId));
    final out = <LiminarPaciente>[];
    for (final p in results) {
      if (p != null) out.add(p);
    }
    return out;
  }

  /// Setores + cadastro de usuários (para exibir nomes do direcionamento por pasta / destinatários do trâmite).
  late Future<(List<LiminarSetor>, List<UsuarioModel>)> _cargaSetoresEUsuarios;

  /// Só o bloco prazo final + itens do topo: pode recolher para as abas ganharem altura.
  bool _faixaPrazoItensTopoExpandida = true;

  /// Bloco acima das abas (CNJ, ações, pacientes, comarca/vara, faixa de prazo).
  bool _cabecalhoAcimaDasAbasExpandido = true;

  String _judHeaderLiminar(Liminar l) {
    final pj = l.processoJudicial.trim();
    if (pj.isEmpty) {
      return '— (${NaturezaLiminar.fromDb(l.natureza) == NaturezaLiminar.extrajudicial ? 'extrajudicial' : 'não informado'})';
    }
    return pj;
  }

  Future<(List<LiminarSetor>, List<UsuarioModel>)> _fetchSetoresEUsuarios() async {
    final setores = await widget.repo.listarSetoresLiminar(apenasAtivos: true);
    final usuarios = await UsuarioRepository().getUsuarios();
    return (setores, usuarios);
  }

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 5, vsync: this);
    _cargaSetoresEUsuarios = _fetchSetoresEUsuarios();
    final l0 = widget.repo.getById(widget.liminarId);
    _cargaPacientes = _carregarPacientesDaLiminar(l0);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        await widget.repo.refreshLiminarCache(widget.liminarId);
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content:
                  Text('Não foi possível atualizar os dados da liminar: $e'),
            ),
          );
        }
      }
      if (!widget.somenteLeitura) {
        try {
          final perfilOp = await SisLiminarPerfilOperadorEfetivo.paraUsuario(
              widget.usuarioLogado);
          await widget.repo.registrarAberturaFluxoSeAplicavel(
            widget.liminarId,
            usuarioId: widget.usuarioLogado?.id,
            usuarioNome: widget.usuarioLogado?.nome.trim().isNotEmpty == true
                ? widget.usuarioLogado!.nome.trim()
                : 'Usuário',
            setorOperadorCompetenteId: widget.meuSetorCompetenteId,
            perfilOperadorLiminar: perfilOp,
          );
        } catch (_) {
          // Não bloqueia a ficha se o registro de abertura falhar (ex.: offline).
        }
      }
      if (mounted) {
        final l1 = widget.repo.getById(widget.liminarId);
        _cargaPacientes = _carregarPacientesDaLiminar(l1);
        widget.onChanged();
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.repo.getById(widget.liminarId);
    if (l == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Liminar')),
        body: const Center(child: Text('Registro não encontrado.')),
      );
    }

    return FutureBuilder<(List<LiminarSetor>, List<UsuarioModel>)>(
      future: _cargaSetoresEUsuarios,
      builder: (context, snapSetores) {
        if (snapSetores.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapSetores.hasError) {
          return Scaffold(
            appBar: AppBar(title: const Text('Liminar')),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'Não foi possível carregar setores e usuários.\n${snapSetores.error}',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () {
                        setState(() {
                          _cargaSetoresEUsuarios = _fetchSetoresEUsuarios();
                        });
                      },
                      child: const Text('Tentar novamente'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }
        final data = snapSetores.data!;
        final setores = data.$1;
        final usuarios = data.$2;
        if (!liminarVisivelParaPerfilOperador(
          perfil: widget.perfilSisLiminar,
          usuarioId: widget.usuarioLogado?.id,
          liminar: l,
          setores: setores,
          pastasPermitidasOverride: widget.pastasPermitidasOverride,
          usuario: widget.usuarioLogado,
        )) {
          return Scaffold(
            appBar: AppBar(title: const Text('Liminar')),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Esta liminar não está na sua competência (${widget.perfilSisLiminar?.labelPt ?? 'perfil'}). '
                  'Somente gerentes do módulo e administrativos ou assessores/responsáveis das pastas citadas podem abri-la.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey.shade800, height: 1.4),
                ),
              ),
            ),
          );
        }
        return _corpoDetalhe(context, l, setores, usuarios);
      },
    );
  }

  /// Affordance visual na barra cinza: bloco recolhível para liberar área das abas.
  Widget _leadingRecolherExpander(bool expandido) {
    final fg = Colors.blueGrey.shade800;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: Colors.blueGrey.shade400.withValues(alpha: 0.55),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 3,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Icon(
        expandido ? Icons.unfold_less : Icons.unfold_more,
        size: 22,
        color: fg,
        semanticLabel: expandido
            ? 'Recolher este bloco para ver melhor o conteúdo abaixo'
            : 'Expandir este bloco',
      ),
    );
  }

  Widget _corpoDetalhe(
    BuildContext context,
    Liminar l,
    List<LiminarSetor> setoresCache,
    List<UsuarioModel> usuariosCadastro,
  ) {
    final visaoIntegral = perfilVeLiminarIntegral(widget.perfilSisLiminar);
    final pastasVis = pastasVisiveisNaLiminar(
      perfil: widget.perfilSisLiminar,
      usuarioId: widget.usuarioLogado?.id,
      liminar: l,
      setores: setoresCache,
      pastasPermitidasOverride: widget.pastasPermitidasOverride,
    );

    final df = DateFormat('dd/MM/yyyy', 'pt_BR');
    final agora = DateTime.now();

    return Scaffold(
      backgroundColor: SisLiminarTheme.pageBg,
      appBar: AppBar(
        title: const Text('Liminares'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              // Sem Expanded: o topo usa a altura real do conteúdo e empurra o TabBar.
              // Teto evita engolir o painel das abas quando o cabeçalho é enorme.
              final headerCap = constraints.maxHeight * 0.58;
              return ConstrainedBox(
                constraints: BoxConstraints(maxHeight: headerCap),
                child: ListView(
                  shrinkWrap: true,
                  physics: const ClampingScrollPhysics(),
                  padding: EdgeInsets.zero,
                  children: [
                      Material(
                        color: Colors.blueGrey.shade50,
                        elevation: 0,
                        child: InkWell(
                          onTap: () => setState(() {
                            _cabecalhoAcimaDasAbasExpandido =
                                !_cabecalhoAcimaDasAbasExpandido;
                          }),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 10),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                _leadingRecolherExpander(
                                    _cabecalhoAcimaDasAbasExpandido),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    _cabecalhoAcimaDasAbasExpandido
                                        ? 'Recolher dados acima das abas (processo, pacientes, ações e prazo)'
                                        : 'Expandir dados da liminar acima das abas',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.blueGrey.shade900,
                                      height: 1.25,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (!_cabecalhoAcimaDasAbasExpandido)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(
                                  SisLiminarTheme.radiusMd),
                              border: Border.all(
                                color: Theme.of(context)
                                    .colorScheme
                                    .outlineVariant
                                    .withValues(alpha: 0.45),
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: SelectableText(
                                [
                                  _judHeaderLiminar(l),
                                  statusParaExibicao(l, agora).labelPt,
                                  l.nomePacientesParaListagens.trim(),
                                  if (l.comarca.trim().isNotEmpty)
                                    l.comarca.trim(),
                                ].join(' · '),
                                style: TextStyle(
                                  fontSize: 13,
                                  height: 1.35,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.grey.shade900,
                                ),
                              ),
                            ),
                          ),
                        ),
                      if (_cabecalhoAcimaDasAbasExpandido) ...[
                      if (!visaoIntegral) ...[
                        Material(
                          color: Colors.indigo.shade50,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(Icons.info_outline,
                                    color: Colors.indigo.shade800, size: 20),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'Visão por competência: exibindo apenas as pastas e itens do seu perfil. '
                                    'Gerente do módulo e administrativo veem a liminar completa.',
                                    style: TextStyle(
                                        fontSize: 12,
                                        height: 1.35,
                                        color: Colors.grey.shade900),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                      FutureBuilder<List<LiminarPaciente>>(
                        future: _cargaPacientes,
                        builder: (context, snap) {
                          if (snap.connectionState != ConnectionState.done) {
                            return const SizedBox.shrink();
                          }
                          final lista = snap.data ?? const <LiminarPaciente>[];
                          final algumDesalinhado = lista.any((p) {
                            if (p.dataNascimento == null) return false;
                            return liminarFaixaDesalinhadaComDataNascimento(
                              dataNascimentoPaciente: p.dataNascimento!,
                              faixaEtariaPersistidaNaLiminar: l.faixaEtaria,
                              dataRecebimentoLiminar: l.dataRecebimento,
                            );
                          });
                          if (!algumDesalinhado) {
                            return const SizedBox.shrink();
                          }
                          return Material(
                            color: Colors.amber.shade50,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 10),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(Icons.warning_amber_rounded,
                                      color: Colors.amber.shade900),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      lista.length > 1
                                          ? 'A faixa etária registrada nesta liminar pode estar incorreta para um ou mais pacientes: '
                                              'com as datas de nascimento, o esperado na data de recebimento seria outra classificação. '
                                              'Revise o cadastro e corrija se necessário (novo registro ou ajuste futuro no processo).'
                                          : 'A faixa etária registrada nesta liminar pode estar incorreta: com a data de nascimento '
                                              'do paciente, o esperado na data de recebimento seria outra classificação. '
                                              'Revise o cadastro e corrija se necessário (novo registro ou ajuste futuro no processo).',
                                      style: TextStyle(
                                          fontSize: 12,
                                          height: 1.35,
                                          color: Colors.grey.shade900),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                      Material(
                        color: Colors.white,
                        elevation: 1,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
                          child: LayoutBuilder(
                            builder: (context, c) {
                              final narrow = c.maxWidth < 800;
                              final judHeader = l.processoJudicial
                                      .trim()
                                      .isEmpty
                                  ? '— (${NaturezaLiminar.fromDb(l.natureza) == NaturezaLiminar.extrajudicial ? 'extrajudicial' : 'não informado'})'
                                  : l.processoJudicial.trim();
                              final statusExLocal = statusParaExibicao(l, agora);
                              final badges = <Widget>[
                                _badge(
                                  statusExLocal.labelPt,
                                  statusExLocal == StatusLiminar.atrasada
                                      ? Colors.red
                                      : statusExLocal ==
                                              StatusLiminar.emCumprimentoParcial
                                          ? Colors.deepOrange
                                          : Colors.blue,
                                ),
                                if (l.cumprimentoParcial)
                                  _badge('Cumprida parcialmente',
                                      Colors.teal.shade700),
                                if (l.urgencia ||
                                    l.prioridade ==
                                        PrioridadeLiminar.emergencia)
                                  _badge('Urgência', Colors.orange),
                              ];
                              final acoes = widget.somenteLeitura
                                  ? <Widget>[
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                            vertical: 6),
                                        child: Row(
                                          children: [
                                            Icon(Icons.visibility_outlined,
                                                size: 18,
                                                color: Colors.blueGrey.shade700),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                'Modo somente leitura — sem edição ou tramitação.',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color:
                                                      Colors.blueGrey.shade800,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ]
                                  : _acoesTopo(context, l,
                                      setoresCache: setoresCache,
                                      visaoIntegral: visaoIntegral);
                              final varaTxt = l.vara.trim();
                              final comarcaTxt = l.comarca.trim();

                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'Processo judicial (CNJ)',
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color: Colors.grey.shade700,
                                                letterSpacing: 0.2,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            SelectableText(
                                              judHeader,
                                              style: const TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w700,
                                                height: 1.2,
                                                letterSpacing: -0.2,
                                              ),
                                            ),
                                            if (l.processoSigadoc
                                                .trim()
                                                .isNotEmpty) ...[
                                              const SizedBox(height: 2),
                                              Row(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    'Protocolo administrativo: ',
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      color:
                                                          Colors.grey.shade600,
                                                      height: 1.2,
                                                    ),
                                                  ),
                                                  Expanded(
                                                    child:
                                                        LiminarProcessoSigadocLabel(
                                                      l.processoSigadoc,
                                                      style: const TextStyle(
                                                        fontSize: 12,
                                                        height: 1.2,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                      if (!narrow) ...[
                                        const SizedBox(width: 8),
                                        Wrap(
                                          spacing: 6,
                                          runSpacing: 4,
                                          alignment: WrapAlignment.end,
                                          children: badges,
                                        ),
                                        const SizedBox(width: 8),
                                        Wrap(
                                          spacing: 6,
                                          runSpacing: 4,
                                          alignment: WrapAlignment.end,
                                          children: acoes,
                                        ),
                                      ],
                                    ],
                                  ),
                                  if (narrow) ...[
                                    const SizedBox(height: 6),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 4,
                                      children: badges,
                                    ),
                                    const SizedBox(height: 6),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 6,
                                      children: acoes,
                                    ),
                                  ],
                                  const SizedBox(height: 6),
                                  FutureBuilder<List<LiminarPaciente>>(
                                    future: _cargaPacientes,
                                    builder: (context, snap) {
                                      final ids =
                                          l.pacientesIdsCoerentesComEspelhoNomes;
                                      final carregando = snap.connectionState !=
                                          ConnectionState.done;
                                      final porId = <String, LiminarPaciente>{
                                        for (final p in snap.data ?? [])
                                          if (p.id.trim().isNotEmpty) p.id: p,
                                      };

                                      if (ids.isEmpty) {
                                        if (l.nomePaciente.trim().isEmpty) {
                                          return Text(
                                            'Nenhum paciente vinculado.',
                                            style: TextStyle(
                                              fontSize: 13,
                                              color: Colors.grey.shade700,
                                            ),
                                          );
                                        }
                                        return _linhaPacienteEspelhoLiminar(
                                            context, l);
                                      }

                                      return Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          Text(
                                            ids.length > 1
                                                ? 'Pacientes'
                                                : 'Paciente',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: Colors.grey.shade700,
                                              letterSpacing: 0.2,
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          for (var i = 0; i < ids.length; i++) ...[
                                            _cartaoPacienteCabecalho(
                                              context,
                                              liminar: l,
                                              pacienteId: ids[i],
                                              paciente: porId[ids[i]],
                                              ordem: i + 1,
                                              total: ids.length,
                                              carregando: carregando,
                                            ),
                                            if (i < ids.length - 1)
                                              const SizedBox(height: 8),
                                          ],
                                        ],
                                      );
                                    },
                                  ),
                                  if (comarcaTxt.isNotEmpty ||
                                      varaTxt.isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    if (comarcaTxt.isNotEmpty)
                                      Text(
                                        comarcaTxt,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.grey.shade800,
                                          height: 1.2,
                                        ),
                                      ),
                                    if (varaTxt.isNotEmpty)
                                      Theme(
                                        data: Theme.of(context).copyWith(
                                          dividerColor: Colors.transparent,
                                        ),
                                        child: ExpansionTile(
                                          tilePadding: EdgeInsets.zero,
                                          childrenPadding:
                                              const EdgeInsets.only(bottom: 6),
                                          title: Text(
                                            'Vara',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w800,
                                              color: Colors.grey.shade700,
                                            ),
                                          ),
                                          subtitle: Text(
                                            varaTxt,
                                            maxLines: 3,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 11,
                                              height: 1.25,
                                              color: Colors.grey.shade600,
                                            ),
                                          ),
                                          children: [
                                            SelectableText(
                                              varaTxt,
                                              style: TextStyle(
                                                fontSize: 11,
                                                height: 1.35,
                                                color: Colors.grey.shade800,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                  ],
                                ],
                              );
                            },
                          ),
                        ),
                      ),
                      Material(
                        color: Colors.blueGrey.shade50,
                        child: InkWell(
                          onTap: () => setState(() =>
                              _faixaPrazoItensTopoExpandida =
                                  !_faixaPrazoItensTopoExpandida),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 7),
                            child: Row(
                              children: [
                                _leadingRecolherExpander(
                                    _faixaPrazoItensTopoExpandida),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    _faixaPrazoItensTopoExpandida
                                        ? 'Recolher prazo final e itens solicitados (as abas ganham altura)'
                                        : 'Mostrar prazo final e itens solicitados',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.blueGrey.shade900,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        ),
                      if (_faixaPrazoItensTopoExpandida)
                        _faixaPrazoFinalEItensSolicitados(
                          context,
                          l,
                          setoresCache,
                          pastasVis,
                          visaoIntegral,
                          df,
                          agora,
                          ladoALado: constraints.maxWidth >= 900,
                        ),
                    ],
                  ],
                ),
            );
            },
          ),
          Material(
            color: Colors.white,
            elevation: 0,
            child: TabBar(
              controller: _tab,
              isScrollable: true,
              labelColor: SisLiminarTheme.primaryBlue,
              tabAlignment: TabAlignment.start,
              labelPadding: const EdgeInsets.symmetric(horizontal: 16),
              tabs: const [
                Tab(text: 'Dados processuais'),
                Tab(text: 'Classificação'),
                Tab(text: 'Fluxo e trâmites das pastas'),
                Tab(text: 'Comunicação'),
                Tab(text: 'Histórico'),
              ],
            ),
          ),
          Expanded(
            flex: 6,
            child: ListenableBuilder(
              listenable: _tab,
              builder: (context, _) {
                // TabBarView (PageView) costuma falhar no web: aba em branco / jank.
                // Só monta o painel da aba ativa e força expandir na área disponível.
                final Widget painel = switch (_tab.index) {
                  0 => _tabDados(l, df, agora, usuariosCadastro),
                  1 => _tabClass(l, pastasVis, setoresCache, visaoIntegral),
                  2 => _tabFluxo(l, pastasVis, visaoIntegral, setoresCache),
                  3 => _tabChat(l),
                  4 => _tabHist(l, pastasVis, visaoIntegral, setoresCache),
                  _ => const SizedBox.shrink(),
                };
                return SizedBox.expand(child: painel);
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmarExcluirLiminar(BuildContext context, Liminar l) async {
    if (!usuarioPodeExcluirLiminarNoSisLiminar(
      usuario: widget.usuarioLogado,
      liminar: l,
    )) {
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Excluir liminar'),
        content: Text(
          'Excluir permanentemente o processo ${l.processoSigadoc} (${l.nomePaciente})?\n\n'
          'Esta ação não pode ser desfeita.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      await widget.repo.excluirLiminar(l.id);
      widget.onChanged();
      if (context.mounted) Navigator.of(context).pop();
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao excluir: $e')),
        );
      }
    }
  }

  static const EdgeInsets _paddingBotoesTopo =
      EdgeInsets.symmetric(horizontal: 10, vertical: 6);

  List<Widget> _acoesTopo(
    BuildContext context,
    Liminar l, {
    required List<LiminarSetor> setoresCache,
    required bool visaoIntegral,
  }) {
    const labelStyle = TextStyle(fontSize: 12);
    final podeExcluir = usuarioPodeExcluirLiminarNoSisLiminar(
      usuario: widget.usuarioLogado,
      liminar: l,
    );
    final temPastas = l.fluxoPastas.isNotEmpty;
    return [
      if (!temPastas)
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: SisLiminarTheme.success,
            visualDensity: VisualDensity.compact,
            padding: _paddingBotoesTopo,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          onPressed: l.isCumprida
              ? null
              : () {
                  showRegistrarCumprimentoSheet(
                    context: context,
                    liminar: l,
                    repo: widget.repo,
                    usuarioRegistroNome: widget.usuarioLogado?.nome,
                    onConcluido: () {
                      widget.onChanged();
                      setState(() {});
                    },
                  );
                },
          icon: const Icon(Icons.check_circle_outline, size: 18),
          label: const Text('Registrar cumprimento', style: labelStyle),
        )
      else
        Tooltip(
          message:
              'Com pastas citadas, o cumprimento é registrado em cada pasta na aba «Fluxo e trâmites das pastas competentes».',
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: _paddingBotoesTopo,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            onPressed: () => setState(() => _tab.index = 2),
            icon: const Icon(Icons.folder_open, size: 18),
            label: const Text('Cumprimento por pasta', style: labelStyle),
          ),
        ),
      if (visaoIntegral) ...[
        OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: _paddingBotoesTopo,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            onPressed: () {
              showEditarLiminarDialog(
                context,
                repo: widget.repo,
                liminar: l,
                usuarioLogado: widget.usuarioLogado,
                onEditado: () {
                  widget.onChanged();
                  setState(() {});
                },
              );
            },
            icon: const Icon(Icons.edit, size: 18),
            label: const Text('Editar', style: labelStyle)),
        OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: _paddingBotoesTopo,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            onPressed: () {
              showLiminarTrocarVaraComarcaDialog(
                context: context,
                repo: widget.repo,
                liminar: l,
                usuarioLogado: widget.usuarioLogado,
                onConcluido: () {
                  widget.onChanged();
                  setState(() {});
                },
              );
            },
            icon: const Icon(Icons.account_balance_outlined, size: 18),
            label: const Text('Comarca/vara', style: labelStyle)),
        OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: _paddingBotoesTopo,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            onPressed: () {
              showLiminarRedistribuirAssessorDialog(
                context: context,
                repo: widget.repo,
                liminar: l,
                usuarioLogado: widget.usuarioLogado,
                onConcluido: () {
                  widget.onChanged();
                  setState(() {});
                },
              );
            },
            icon: const Icon(Icons.swap_horiz, size: 18),
            label: const Text('Assessor jurídico', style: labelStyle)),
        OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: _paddingBotoesTopo,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            onPressed: () {
              showLiminarIncluirItemExtraDialog(
                context: context,
                repo: widget.repo,
                liminar: l,
                usuarioLogado: widget.usuarioLogado,
                setoresTitulosPastas: setoresCache,
                onConcluido: () {
                  widget.onChanged();
                  setState(() {});
                },
              );
            },
            icon: const Icon(Icons.playlist_add, size: 18),
            label: const Text('Incluir item', style: labelStyle)),
        OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: _paddingBotoesTopo,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            onPressed: () async {
              await widget.repo.refreshLiminarCache(l.id);
              if (!context.mounted) return;
              final atual = widget.repo.getById(l.id) ?? l;
              showLiminarPdfPreviewDialog(
                context,
                liminar: atual,
                usuarioLogado: widget.usuarioLogado,
                setoresTitulosPastas: setoresCache,
              );
            },
            icon: const Icon(Icons.print, size: 18),
            label: const Text('Imprimir', style: labelStyle)),
        if (podeExcluir)
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.red.shade800,
              visualDensity: VisualDensity.compact,
              padding: _paddingBotoesTopo,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            onPressed: () => _confirmarExcluirLiminar(context, l),
            icon: const Icon(Icons.delete_outline, size: 18),
            label: const Text('Excluir', style: labelStyle),
          ),
      ] else ...[
        Tooltip(
          message:
              'Edição integral e impressão completa: gerente do módulo ou administrativo. '
              'Exclusão: administrador do sistema; em extrajudiciais, também quem realizou o cadastro.',
          child:
              Icon(Icons.lock_outline, size: 20, color: Colors.grey.shade600),
        ),
        if (podeExcluir)
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.red.shade800,
              visualDensity: VisualDensity.compact,
              padding: _paddingBotoesTopo,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            onPressed: () => _confirmarExcluirLiminar(context, l),
            icon: const Icon(Icons.delete_outline, size: 18),
            label: const Text('Excluir', style: labelStyle),
          ),
      ],
    ];
  }

  Widget _cartaoPacienteCabecalho(
    BuildContext context, {
    required Liminar liminar,
    required String pacienteId,
    required LiminarPaciente? paciente,
    required int ordem,
    required int total,
    required bool carregando,
  }) {
    final cls = liminar.pacientesClassEtariaPorPacienteId[pacienteId] ??
        (paciente != null
            ? PacienteClassificacaoEtariaVinculoLiminar.inferir(
                dataNascimento: paciente.dataNascimento,
                dataReferencia: liminar.dataRecebimento,
              )
            : PacienteClassificacaoEtariaVinculoLiminar.adulto);
    final nome = paciente?.nomeCompleto ??
        (carregando ? 'Carregando paciente…' : 'Paciente não encontrado');
    final subt = _subtituloDocsPacienteCabecalho(paciente, carregando);
    final linha2 = paciente == null
        ? subt
        : '${paciente.sexo == 'M' ? 'Masculino' : 'Feminino'} · $subt';

    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: Colors.grey.shade300),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (total > 1)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  'Paciente $ordem de $total',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Colors.grey.shade600,
                  ),
                ),
              ),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SelectableText(
                  nome,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    height: 1.2,
                  ),
                ),
                _chipClassificacaoEtariaVinculo(cls),
              ],
            ),
            const SizedBox(height: 6),
            SelectableText(
              linha2,
              style: TextStyle(
                fontSize: 13,
                color: Colors.grey.shade800,
                height: 1.2,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chipClassificacaoEtariaVinculo(
      PacienteClassificacaoEtariaVinculoLiminar c) {
    final isCrianca =
        c == PacienteClassificacaoEtariaVinculoLiminar.crianca;
    final color =
        isCrianca ? Colors.deepPurple.shade700 : Colors.blueGrey.shade700;
    return Chip(
      avatar: Icon(
        isCrianca ? Icons.child_care_outlined : Icons.person_outline,
        size: 16,
        color: color,
      ),
      label: Text(
        c.labelPt,
        style: TextStyle(fontSize: 12, color: color),
      ),
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      labelPadding: const EdgeInsets.only(right: 6),
      backgroundColor: color.withValues(alpha: 0.08),
      side: BorderSide(color: color.withValues(alpha: 0.35)),
    );
  }

  String _subtituloDocsPacienteCabecalho(
      LiminarPaciente? paciente, bool carregando) {
    if (paciente == null) {
      return carregando ? '…' : '—';
    }
    final cpf = _formatarCpfCabecalheLiminar(paciente.cpfDigitos);
    final cns = _formatarCnsCabecalheLiminar(paciente.cnsDigitos);
    final parts = <String>[];
    if (cpf != null) parts.add(cpf);
    if (cns != null) parts.add('CNS $cns');
    if (parts.isEmpty &&
        paciente.cpfCns != null &&
        paciente.cpfCns!.trim().isNotEmpty) {
      parts.add(paciente.cpfCns!.trim());
    }
    if (parts.isEmpty) parts.add('sem CPF/CNS');
    return parts.join(' · ');
  }

  String? _formatarCpfCabecalheLiminar(String? digitos) {
    final d = digitos?.replaceAll(RegExp(r'\D'), '') ?? '';
    if (d.length != 11) {
      if (d.isEmpty) return null;
      return d;
    }
    return '${d.substring(0, 3)}.${d.substring(3, 6)}.${d.substring(6, 9)}-${d.substring(9)}';
  }

  String? _formatarCnsCabecalheLiminar(String? digitos) {
    final d = digitos?.replaceAll(RegExp(r'\D'), '') ?? '';
    if (d.length != 15) {
      if (d.isEmpty) return null;
      return d;
    }
    return '${d.substring(0, 3)} ${d.substring(3, 7)} ${d.substring(7, 11)} ${d.substring(11)}';
  }

  Widget _linhaPacienteEspelhoLiminar(BuildContext context, Liminar l) {
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SelectableText(
          l.nomePacientesParaListagens,
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 14,
            height: 1.2,
          ),
        ),
        if (l.cpfCns != null && l.cpfCns!.trim().isNotEmpty)
          SelectableText(
            '· ${l.cpfCns}',
            style: TextStyle(
              fontSize: 13,
              color: Colors.grey.shade800,
            ),
          ),
        if (l.sexoPaciente == 'M' || l.sexoPaciente == 'F')
          Chip(
            avatar: Icon(
              l.sexoPaciente == 'M' ? Icons.male : Icons.female,
              size: 16,
              color: l.sexoPaciente == 'M'
                  ? Colors.blue.shade800
                  : Colors.pink.shade700,
            ),
            label: Text(
              l.sexoPaciente == 'M' ? 'Masculino' : 'Feminino',
              style: const TextStyle(fontSize: 12),
            ),
            visualDensity: VisualDensity.compact,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            labelPadding: const EdgeInsets.only(right: 6),
          ),
      ],
    );
  }

  Widget _badge(String t, Color c) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
          color: c.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(20)),
      child: Text(
        t,
        style: TextStyle(
          color: c,
          fontWeight: FontWeight.w700,
          fontSize: 11,
          height: 1.1,
        ),
      ),
    );
  }

  /// Prazo final em destaque + itens do pedido e pasta competente (topo da ficha).
  Widget _faixaPrazoFinalEItensSolicitados(
    BuildContext context,
    Liminar l,
    List<LiminarSetor> setoresCache,
    Set<int> pastasVis,
    bool visaoIntegral,
    DateFormat df,
    DateTime agora, {
    bool ladoALado = false,
  }) {
    final theme = Theme.of(context);
    final itensVis = visaoIntegral
        ? liminarItensCompetenciaAtivos(l.atendimentoItens)
        : filtrarItensPorPastas(l.atendimentoItens, pastasVis);
    final itensOrdenados = List<LiminarAtendimentoItem>.from(itensVis)
      ..sort((a, b) {
        final pa = pastaAssessoramentoDoItem(a).numero;
        final pb = pastaAssessoramentoDoItem(b).numero;
        final c0 = pa.compareTo(pb);
        if (c0 != 0) return c0;
        return a.id.compareTo(b.id);
      });

    final boxPrazo = DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(SisLiminarTheme.radiusMd),
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.45),
        ),
        boxShadow: SisLiminarTheme.cardShadow,
      ),
      child: _painelPrazoFinalDestaque(context, l, theme, df, agora,
          compacto: ladoALado),
    );

    Widget? boxItens;
    if (itensOrdenados.isNotEmpty) {
      boxItens = DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(SisLiminarTheme.radiusMd),
          border: Border.all(
            color: theme.colorScheme.outlineVariant.withValues(alpha: 0.45),
          ),
          boxShadow: SisLiminarTheme.cardShadow,
        ),
        child: _painelItensSolicitadosTopo(
          context,
          liminar: l,
          itens: itensOrdenados,
          setoresCache: setoresCache,
          theme: theme,
          compacto: ladoALado,
          visaoIntegral: visaoIntegral,
          agora: agora,
        ),
      );
    } else if (l.especialidade.trim().isNotEmpty ||
        l.procedimento.trim().isNotEmpty) {
      boxItens = DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(SisLiminarTheme.radiusMd),
          border: Border.all(
            color: theme.colorScheme.outlineVariant.withValues(alpha: 0.35),
          ),
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(ladoALado ? 10 : 14, ladoALado ? 8 : 12,
              ladoALado ? 10 : 14, ladoALado ? 8 : 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.inventory_2_outlined,
                size: 18,
                color: SisLiminarTheme.sidebarActive,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Itens (cadastro resumido)',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.2,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 2),
                    if (l.especialidade.trim().isNotEmpty)
                      Text('Especialidade: ${l.especialidade.trim()}',
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.3,
                            color: Colors.grey.shade800,
                          )),
                    if (l.procedimento.trim().isNotEmpty)
                      Text('Procedimento: ${l.procedimento.trim()}',
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.3,
                            color: Colors.grey.shade800,
                          )),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Material(
      color: SisLiminarTheme.pageBg,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
        child: (ladoALado && boxItens != null)
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 5, child: boxPrazo),
                  const SizedBox(width: 8),
                  Expanded(flex: 7, child: boxItens),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  boxPrazo,
                  if (boxItens != null) ...[
                    const SizedBox(height: 8),
                    boxItens,
                  ],
                ],
              ),
      ),
    );
  }

  Widget _painelPrazoFinalDestaque(
    BuildContext context,
    Liminar l,
    ThemeData theme,
    DateFormat df,
    DateTime agora, {
    bool compacto = false,
  }) {
    final pad = EdgeInsets.fromLTRB(compacto ? 10 : 14, compacto ? 8 : 12,
        compacto ? 10 : 14, compacto ? 8 : 12);
    if (l.isCumprida && l.prazoFinal != null) {
      return Padding(
        padding: pad,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.event_available_outlined,
                color: Colors.green.shade800, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Prazo final (referência)',
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: Colors.grey.shade800,
                      )),
                  const SizedBox(height: 2),
                  Text(
                    df.format(l.prazoFinal!),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                    ),
                  ),
                  Text('Liminar cumprida',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.green.shade800,
                        fontWeight: FontWeight.w600,
                      )),
                ],
              ),
            ),
          ],
        ),
      );
    }
    if (l.prazoFinal == null) {
      return Padding(
        padding: pad,
        child: Row(
          children: [
            Icon(Icons.event_busy_outlined,
                size: 22, color: Colors.grey.shade600),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Prazo final ainda não definido para esta liminar.',
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.grey.shade800,
                  height: 1.35,
                ),
              ),
            ),
          ],
        ),
      );
    }
    final pf = l.prazoFinal!;
    final dur = duracaoAtePrazo(pf, agora);
    final vencido = dur != null && dur.isNegative;
    final sem = semaforoPrazo(pf, agora);
    final borda = vencido
        ? Colors.red.shade300
        : (sem == 'amarelo' ? Colors.amber.shade400 : Colors.green.shade300);
    return Container(
      decoration: BoxDecoration(
        border: Border(left: BorderSide(color: borda, width: compacto ? 3 : 4)),
        borderRadius: const BorderRadius.horizontal(
          right: Radius.circular(SisLiminarTheme.radiusMd),
        ),
      ),
      child: Padding(
        padding: pad,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              vencido
                  ? Icons.warning_amber_rounded
                  : (sem == 'amarelo' ? Icons.schedule : Icons.event_outlined),
              color: vencido
                  ? Colors.red.shade800
                  : (sem == 'amarelo' ? Colors.amber.shade900 : null),
              size: compacto ? 20 : 24,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Prazo final',
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: Colors.grey.shade800,
                      fontSize: compacto ? 11 : null,
                    ),
                  ),
                  const SizedBox(height: 2),
                  SelectableText(
                    df.format(pf),
                    style: TextStyle(
                      fontSize: compacto ? 17 : 20,
                      fontWeight: FontWeight.w800,
                      height: 1.15,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Chip(
                        label: Text(
                          rotuloPrazoSemaforoExibicao(pf, agora),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        visualDensity: VisualDensity.compact,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        side: BorderSide(
                          color: vencido
                              ? Colors.red.shade200
                              : theme.colorScheme.outlineVariant
                                  .withValues(alpha: 0.4),
                        ),
                        backgroundColor: vencido
                            ? Colors.red.shade50
                            : theme.colorScheme.surfaceContainerHighest
                                .withValues(alpha: 0.35),
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                      ),
                    ],
                  ),
                  if (vencido) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Prazo vencido — em atraso; providências imediatas.',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.red.shade900,
                        fontWeight: FontWeight.w600,
                        height: 1.3,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (dur != null)
              Builder(
                builder: (context) {
                  if (vencido) {
                    final tAtraso = -dur;
                    return Text(
                      '${tAtraso.inDays}d · ${tAtraso.inHours - tAtraso.inDays * 24}h em atraso',
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: Colors.red.shade800,
                      ),
                    );
                  }
                  return Text(
                    'Faltam\n${dur.inDays}d ${(dur.inHours - dur.inDays * 24).clamp(0, 23)}h',
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey.shade700,
                      height: 1.2,
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _painelItensSolicitadosTopo(
    BuildContext context, {
    required Liminar liminar,
    required List<LiminarAtendimentoItem> itens,
    required List<LiminarSetor> setoresCache,
    required ThemeData theme,
    bool compacto = false,
    required bool visaoIntegral,
    required DateTime agora,
  }) {
    final p = EdgeInsets.fromLTRB(compacto ? 10 : 14, compacto ? 8 : 12,
        compacto ? 10 : 14, compacto ? 8 : 12);
    return Padding(
      padding: p,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                padding: EdgeInsets.all(compacto ? 4 : 6),
                decoration: BoxDecoration(
                  color: SisLiminarTheme.sidebarActive.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Icons.list_alt_rounded,
                  size: compacto ? 16 : 18,
                  color: SisLiminarTheme.sidebarActive,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Itens solicitados e pasta competente',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                    fontSize: compacto ? 12.5 : null,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: compacto ? 6 : 10),
          Text(
            'A competência ativa de cada item aparece na pasta indicada. '
            'Assessores e responsáveis pelo setor podem transferir o item para outra pasta pelo ícone ao lado da sigla. '
            'Quando o processo está em atraso, o fundo da linha do item fica em destaque.',
            style: TextStyle(
              fontSize: compacto ? 10.5 : 11.5,
              height: 1.25,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          SizedBox(height: compacto ? 6 : 8),
          Builder(
            builder: (context) {
              final sepH = compacto ? 4.0 : 6.0;
              final rowEst = compacto ? 58.0 : 76.0;
              final cap = compacto ? 200.0 : 260.0;
              final natural =
                  rowEst * itens.length + sepH * (itens.length - 1) + 2;
              final maxH = math.min(cap, natural < 48.0 ? 48.0 : natural);
              return ConstrainedBox(
                constraints: BoxConstraints(maxHeight: maxH),
                child: ListView.separated(
                  shrinkWrap: true,
                  physics: natural > cap
                      ? const ClampingScrollPhysics()
                      : const NeverScrollableScrollPhysics(),
                  itemCount: itens.length,
                  separatorBuilder: (_, __) => SizedBox(height: sepH),
                  itemBuilder: (context, i) => _linhaItemComPasta(
                    context,
                    liminar: liminar,
                    item: itens[i],
                    setoresCache: setoresCache,
                    theme: theme,
                    compacto: compacto,
                    visaoIntegral: visaoIntegral,
                    agora: agora,
                  ),
                ),
              );
            },
          ),
          if (visaoIntegral) ...[
            Builder(
              builder: (context) {
                final histComp = liminar.atendimentoItens
                    .where((i) => !i.competenciaAtiva)
                    .toList();
                if (histComp.isEmpty) return const SizedBox.shrink();
                return Padding(
                  padding: EdgeInsets.only(top: compacto ? 8 : 10),
                  child: Theme(
                    data: theme.copyWith(dividerColor: Colors.transparent),
                    child: ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      childrenPadding: const EdgeInsets.only(bottom: 4),
                      title: Text(
                        'Histórico de competência (itens transferidos)',
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      children: [
                        for (final hi in histComp)
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              hi.displayLabel,
                              style: const TextStyle(fontSize: 12.5),
                            ),
                            subtitle: Text(
                              'Pasta ${pastaAssessoramentoDoItem(hi).numero} · competência anterior',
                              style: TextStyle(
                                fontSize: 11,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _linhaItemComPasta(
    BuildContext context, {
    required Liminar liminar,
    required LiminarAtendimentoItem item,
    required List<LiminarSetor> setoresCache,
    required ThemeData theme,
    bool compacto = false,
    required bool visaoIntegral,
    required DateTime agora,
  }) {
    final podeTransferir = !widget.somenteLeitura &&
        !liminar.isCumprida &&
        usuarioPodeTransferirCompetenciaDoItem(
          perfil: widget.perfilSisLiminar,
          usuarioId: widget.usuarioLogado?.id,
          setores: setoresCache,
          item: item,
          pastasPermitidasOverride: widget.pastasPermitidasOverride,
        );
    final p = pastaAssessoramentoDoItem(item);
    final setorRef = p.setorEncaminhamentoResolvido(setoresCache);
    final itemEmAtraso = !liminar.isCumprida &&
        statusParaExibicao(liminar, agora) == StatusLiminar.atrasada;
    final fundoLinha = itemEmAtraso
        ? Colors.red.shade50.withValues(alpha: 0.92)
        : theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.3);
    final bordaEsquerda = itemEmAtraso
        ? BorderSide(color: Colors.red.shade400, width: compacto ? 3 : 4)
        : BorderSide.none;
    final corBadgeNumero = itemEmAtraso
        ? Colors.red.shade800
        : SisLiminarTheme.sidebarBg;
    final fundoBadge = itemEmAtraso
        ? Colors.red.shade100.withValues(alpha: 0.85)
        : SisLiminarTheme.sidebarActive.withValues(alpha: 0.15);
    return Container(
      decoration: BoxDecoration(
        color: fundoLinha,
        borderRadius: BorderRadius.circular(compacto ? 8 : 10),
        border: Border(
          left: bordaEsquerda,
        ),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
            horizontal: compacto ? 8 : 10, vertical: compacto ? 5 : 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: compacto ? 12 : 14,
              backgroundColor: fundoBadge,
              child: Text(
                '${p.numero}',
                style: TextStyle(
                  fontSize: compacto ? 10 : 11,
                  fontWeight: FontWeight.w800,
                  color: corBadgeNumero,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.displayLabel,
                    maxLines: compacto ? 2 : null,
                    overflow:
                        compacto ? TextOverflow.ellipsis : TextOverflow.clip,
                    style: TextStyle(
                      fontSize: compacto ? 12 : 13.5,
                      fontWeight: FontWeight.w600,
                      height: 1.25,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Pasta ${p.numero} · ${p.tituloParaExibicao(setoresCache)} — ref. $setorRef',
                    maxLines: compacto ? 1 : null,
                    overflow:
                        compacto ? TextOverflow.ellipsis : TextOverflow.clip,
                    style: TextStyle(
                      fontSize: compacto ? 10.5 : 11.5,
                      color: theme.colorScheme.onSurfaceVariant,
                      height: 1.2,
                    ),
                  ),
                  if (itemEmAtraso) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Em atraso — prazo da liminar vencido',
                      style: TextStyle(
                        fontSize: compacto ? 10 : 10.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.red.shade800,
                        height: 1.15,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Tooltip(
              message:
                  '${p.tipoBadge} · ${p.tituloParaExibicao(setoresCache)} · Setor ref.: $setorRef\n'
                  'Tramitação: use o ícone → para mover a competência do item para outra pasta.',
              child: Chip(
                avatar: Icon(
                  Icons.account_balance,
                  size: 16,
                  color: theme.colorScheme.primary,
                ),
                label: Text(
                  setorRef,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 2),
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
            if (podeTransferir) ...[
              const SizedBox(width: 4),
              IconButton(
                tooltip: 'Transferir item para outra pasta',
                icon: Icon(Icons.swap_horiz_rounded,
                    size: compacto ? 20 : 22, color: SisLiminarTheme.sidebarBg),
                onPressed: () => _abrirTransferirItemOutraPasta(
                  context,
                  liminar: liminar,
                  item: item,
                  setoresCache: setoresCache,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _abrirTransferirItemOutraPasta(
    BuildContext context, {
    required Liminar liminar,
    required LiminarAtendimentoItem item,
    required List<LiminarSetor> setoresCache,
  }) async {
    final orig = pastaAssessoramentoDoItem(item);
    final destinos = [
      for (final pa in PastaAssessoramento.values)
        if (pa.numero != orig.numero) pa,
    ];
    if (destinos.isEmpty) return;
    var destNum = destinos.first.numero;
    final jusCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) {
          return AlertDialog(
            title: const Text('Transferir item para outra pasta'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    item.displayLabel,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Competência atual: Pasta ${orig.numero} · ${orig.tituloParaExibicao(setoresCache)}',
                    style: TextStyle(fontSize: 13, color: Colors.grey.shade800),
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<int>(
                    initialValue: destNum,
                    decoration: const InputDecoration(
                      labelText: 'Pasta de destino',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: [
                      for (final pa in destinos)
                        DropdownMenuItem(
                          value: pa.numero,
                          child: Text(
                            'Pasta ${pa.numero} · ${PastaAssessoramentoRef.fromEnum(pa).tituloParaExibicao(setoresCache)} (${pa.marcaDaguaAssessoramento})',
                          ),
                        ),
                    ],
                    onChanged: (v) {
                      if (v != null) setSt(() => destNum = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: jusCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Justificativa *',
                      border: OutlineInputBorder(),
                      alignLabelWithHint: true,
                    ),
                    maxLines: 4,
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Transferir'),
              ),
            ],
          );
        },
      ),
    );
    final j = jusCtrl.text.trim();
    jusCtrl.dispose();
    if (ok != true || !context.mounted) return;
    if (j.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Informe a justificativa.')),
      );
      return;
    }
    try {
      await widget.repo.transferirItemAtendimentoParaPasta(
        liminarId: liminar.id,
        itemId: item.id,
        pastaDestinoNumero: destNum,
        justificativa: j,
        usuarioNome: widget.usuarioLogado?.nome.trim().isNotEmpty == true
            ? widget.usuarioLogado!.nome.trim()
            : 'Usuário',
        usuarioMatricula: widget.usuarioLogado?.matricula?.trim(),
      );
      await widget.repo.refreshLiminarCache(liminar.id);
      if (!context.mounted) return;
      widget.onChanged();
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Item transferido. Registro no histórico.')),
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e')),
        );
      }
    }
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

  /// Linha «Assessor jurídico» na grade de dados: nome, ausência explícita e transferência (gestão).
  Widget _linhaValorAssessorJuridico(
    BuildContext context,
    Liminar l,
    List<UsuarioModel> usuarios,
  ) {
    final podeGerenciar =
        usuarioPodeDesignarOuTransferirAssessorTecnicoLiminar(
                usuario: widget.usuarioLogado,
                perfil: widget.perfilSisLiminar) &&
            !widget.somenteLeitura;
    final nomeBruto = l.assessorJuridicoNome.trim();
    final temNomeUtil =
        nomeBruto.isNotEmpty && nomeBruto != '—';
    final id = l.assessorJuridicoId.trim();
    final temId = id.isNotEmpty;

    final pastasAssessor = <Widget>[];
    for (final t in l.fluxoPastas) {
      final aid = t.assessorDirecionadoUsuarioId?.trim();
      if (aid == null || aid.isEmpty) continue;
      final rotulo =
          'Pasta ${t.pasta.numero} (${t.pasta.marcaDaguaAssessoramento})';
      final nome = _nomeUsuarioLista(usuarios, aid);
      pastasAssessor.add(
        SelectableText(
          '$rotulo: ${nome ?? 'ID $aid'}',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
      );
    }
    final temAssessorPorPasta = pastasAssessor.isNotEmpty;

    void abrirRedistribuicao() {
      showLiminarRedistribuirAssessorDialog(
        context: context,
        repo: widget.repo,
        liminar: l,
        usuarioLogado: widget.usuarioLogado,
        onConcluido: () {
          widget.onChanged();
          setState(() {});
        },
      );
    }

    final jaTemAssessor = temNomeUtil || temId || temAssessorPorPasta;
    final botAcaoAssessor = TextButton.icon(
      style: TextButton.styleFrom(
        foregroundColor: SisLiminarTheme.primaryBlue,
        visualDensity: VisualDensity.compact,
        padding: const EdgeInsets.only(top: 4),
      ),
      onPressed: abrirRedistribuicao,
      icon: Icon(
        jaTemAssessor ? Icons.swap_horiz : Icons.person_add_alt_1,
        size: 18,
      ),
      label: Text(
        jaTemAssessor
            ? 'Transferir competência para outro assessor'
            : 'Designar assessor jurídico',
      ),
    );

    if (temNomeUtil) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SelectableText(
            nomeBruto,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          if (podeGerenciar) botAcaoAssessor,
        ],
      );
    }

    if (temId) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SelectableText(
            'Há vínculo de usuário (ID), mas o nome não está preenchido nesta liminar: $id',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: Colors.grey.shade800,
            ),
          ),
          if (podeGerenciar) botAcaoAssessor,
        ],
      );
    }

    if (temAssessorPorPasta) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ...pastasAssessor,
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'O registro global «Assessor jurídico» desta liminar está vazio; acima, o assessor direcionado por pasta (cadastro / trâmite).',
              style: TextStyle(
                fontSize: 11,
                height: 1.35,
                color: Colors.grey.shade700,
              ),
            ),
          ),
          if (podeGerenciar) botAcaoAssessor,
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.deepOrange.shade50,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.deepOrange.shade200),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.person_off_outlined,
                  size: 22, color: Colors.deepOrange.shade900),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Nenhum assessor jurídico designado para esta liminar.',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: Colors.deepOrange.shade900,
                    height: 1.3,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (podeGerenciar) botAcaoAssessor,
      ],
    );
  }

  /// Linha «Técnico responsável pelo setor» — designar ou trocar (mesmo perfil que o assessor).
  Widget _linhaValorTecnicoResponsavelSetor(
    BuildContext context,
    Liminar l,
    List<UsuarioModel> usuarios,
  ) {
    final podeGerenciar =
        usuarioPodeDesignarOuTransferirAssessorTecnicoLiminar(
                usuario: widget.usuarioLogado,
                perfil: widget.perfilSisLiminar) &&
            !widget.somenteLeitura;
    final nomeBruto = (l.tecnicoResponsavelNome ?? '').trim();
    final temNomeUtil = nomeBruto.isNotEmpty && nomeBruto != '—';
    final id = (l.tecnicoResponsavelId ?? '').trim();
    final temId = id.isNotEmpty;

    final idsTramite = responsaveisCitadosUltimoEnvioTrilhasLiminar(l);
    final linhasTramite = <Widget>[];
    for (final rid in idsTramite) {
      final nome = _nomeUsuarioLista(usuarios, rid);
      linhasTramite.add(
        SelectableText(
          nome ?? 'ID $rid',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
      );
    }
    final temDoTramite = linhasTramite.isNotEmpty;
    final jaTem = temNomeUtil || temId || temDoTramite;

    void abrirDialogo() {
      showLiminarTecnicoResponsavelSetorDialog(
        context: context,
        repo: widget.repo,
        liminar: l,
        usuarioLogado: widget.usuarioLogado,
        onConcluido: () {
          widget.onChanged();
          setState(() {});
        },
      );
    }

    final botAcao = TextButton.icon(
      style: TextButton.styleFrom(
        foregroundColor: SisLiminarTheme.primaryBlue,
        visualDensity: VisualDensity.compact,
        padding: const EdgeInsets.only(top: 4),
      ),
      onPressed: abrirDialogo,
      icon: Icon(
        jaTem ? Icons.swap_horiz : Icons.engineering_outlined,
        size: 18,
      ),
      label: Text(
        jaTem
            ? 'Transferir para outro técnico responsável (setor)'
            : 'Designar técnico responsável (setor)',
      ),
    );

    if (temNomeUtil) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SelectableText(
            nomeBruto,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          if (podeGerenciar) botAcao,
        ],
      );
    }

    if (temId) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SelectableText(
            'Há vínculo de usuário (ID), mas o nome não está preenchido nesta liminar: $id',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: Colors.grey.shade800,
            ),
          ),
          if (podeGerenciar) botAcao,
        ],
      );
    }

    if (temDoTramite) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Citados no último envio ao setor (trâmite)',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: Colors.grey.shade700,
            ),
          ),
          const SizedBox(height: 4),
          ...linhasTramite,
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'O campo «Técnico responsável pelo setor» desta liminar ainda não foi preenchido; acima, destinatários explícitos no trâmite.',
              style: TextStyle(
                fontSize: 11,
                height: 1.35,
                color: Colors.grey.shade700,
              ),
            ),
          ),
          if (podeGerenciar) botAcao,
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.deepOrange.shade50,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.deepOrange.shade200),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.engineering_outlined,
                  size: 22, color: Colors.deepOrange.shade900),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Nenhum técnico responsável pelo setor competente foi designado para esta liminar.',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: Colors.deepOrange.shade900,
                    height: 1.3,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (podeGerenciar) botAcao,
      ],
    );
  }

  Widget _tabDados(
    Liminar l,
    DateFormat df,
    DateTime agora,
    List<UsuarioModel> usuarios,
  ) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: LayoutBuilder(
        builder: (context, c) {
          final n = c.maxWidth > 1000 ? 3 : (c.maxWidth > 600 ? 2 : 1);
          Widget cell(
            String k,
            String v, {
            bool expansivelSeLongo = false,
            int limiteChars = 200,
            Widget? valorOverride,
          }) {
            if (valorOverride != null) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      k,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    valorOverride,
                  ],
                ),
              );
            }
            final t = v.trim();
            if (t.isEmpty) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(k,
                        style: TextStyle(
                            fontSize: 12, color: Colors.grey.shade600)),
                    const Text('—', style: TextStyle(fontWeight: FontWeight.w600)),
                  ],
                ),
              );
            }
            final longo = expansivelSeLongo && t.length > limiteChars;
            if (!longo) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(k,
                        style: TextStyle(
                            fontSize: 12, color: Colors.grey.shade600)),
                    SelectableText(t,
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                  ],
                ),
              );
            }
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Theme(
                data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  initiallyExpanded: false,
                  title: Text(
                    k,
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade700,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  subtitle: Text(
                    t,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      height: 1.3,
                    ),
                  ),
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: SelectableText(
                        t,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }
          final dtf = DateFormat('dd/MM/yyyy HH:mm:ss', 'pt_BR');
          final judTxt = l.processoJudicial.trim().isEmpty
              ? '— (${NaturezaLiminar.fromDb(l.natureza) == NaturezaLiminar.extrajudicial ? 'extrajudicial' : 'não informado'})'
              : l.processoJudicial;
          final pastasCitadasGrid = textoResumoPastasCitadas(l);
          final objetoIntegralGrid = resumoObjetoPedidoLiminarIntegral(l);
          final items = [
            if (l.protocoloRegistro != null &&
                l.protocoloRegistro!.trim().isNotEmpty)
              cell('Protocolo de registro', l.protocoloRegistro!.trim()),
            cell('Vara', l.vara, expansivelSeLongo: true),
            cell('Comarca', l.comarca),
            cell('Natureza', NaturezaLiminar.fromDb(l.natureza).labelPt),
            if (l.numeroOficio != null && l.numeroOficio!.trim().isNotEmpty)
              cell('Número do ofício', l.numeroOficio!.trim()),
            cell(
                'Valor da causa',
                NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$ ')
                    .format(l.valorCausa ?? 0)),
            cell('Patrono', l.patrono ?? '—'),
            cell('Data/hora recebimento', dtf.format(l.dataRecebimento)),
            if (l.registradoEm != null)
              cell('Data/hora do registro', dtf.format(l.registradoEm!)),
            if (l.registranteNome != null &&
                l.registranteNome!.trim().isNotEmpty)
              cell(
                'Cadastrado por',
                l.registranteMatricula != null &&
                        l.registranteMatricula!.trim().isNotEmpty
                    ? '${l.registranteNome!.trim()} · mat. ${l.registranteMatricula!.trim()}'
                    : l.registranteNome!.trim(),
              ),
            cell('Meio', l.meioRecebimento),
            cell('Situação geral (agregada)', l.situacaoGeral.labelPt),
            if (l.fluxoPastas.isNotEmpty)
              cell(
                'Cumprimento por pasta / setor de referência',
                textoResumoCumprimentoPastas(l.fluxoPastas),
                expansivelSeLongo: true,
              ),
            cell('Processo apenso', l.processoApenso ?? '—'),
            if (l.processoInicial != null && l.processoInicial!.trim().isNotEmpty)
              cell('Processo inicial', l.processoInicial!.trim()),
            cell(
              'Assessor jurídico',
              '',
              valorOverride: _linhaValorAssessorJuridico(context, l, usuarios),
            ),
            cell(
              'Técnico responsável pelo setor',
              '',
              valorOverride: _linhaValorTecnicoResponsavelSetor(context, l, usuarios),
            ),
            cell('Setor competente', l.setorCompetente ?? '—'),
            if (l.enviadaAssessorEm != null)
              cell('Envio ao assessor (fluxo)',
                  dtf.format(l.enviadaAssessorEm!)),
            if (l.dataRecebimentoAssessor != null)
              cell('Recebimento assessor',
                  dtf.format(l.dataRecebimentoAssessor!)),
            if (l.setorRecebeuEncaminhamentoEm != null)
              cell('Recebimento pelo setor',
                  dtf.format(l.setorRecebeuEncaminhamentoEm!)),
            cell(
              'Status de fase (classificação)',
              l.classificacaoStatus?.labelPt ?? '—',
            ),
            if (l.classificacaoSituacao != null)
              cell('Situação (natureza)', l.classificacaoSituacao!.labelPt),
            if (l.classificacaoSituacaoComplemento != null &&
                l.classificacaoSituacaoComplemento!.trim().isNotEmpty)
              cell(
                'Complemento da situação',
                l.classificacaoSituacaoComplemento!.trim(),
                expansivelSeLongo: true,
              ),
          ];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _destaqueProcessoJudicialCnj(judTxt),
              const SizedBox(height: 8),
              if (pastasCitadasGrid.isNotEmpty || objetoIntegralGrid.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius:
                          BorderRadius.circular(SisLiminarTheme.radiusMd),
                      border: Border.all(
                        color: Theme.of(context)
                            .colorScheme
                            .outlineVariant
                            .withValues(alpha: 0.5),
                      ),
                    ),
                    child: Theme(
                      data: Theme.of(context)
                          .copyWith(dividerColor: Colors.transparent),
                      child: ExpansionTile(
                        initiallyExpanded: true,
                        tilePadding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 4),
                        childrenPadding:
                            const EdgeInsets.fromLTRB(14, 0, 14, 12),
                        title: Text(
                          'Pastas citadas e objeto do pedido',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: Colors.grey.shade900,
                          ),
                        ),
                        subtitle: Text(
                          'Recolher libera espaço para a grade de dados processuais abaixo.',
                          style: TextStyle(
                            fontSize: 11,
                            height: 1.25,
                            color: Colors.grey.shade600,
                          ),
                        ),
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (pastasCitadasGrid.isNotEmpty) ...[
                                Text(
                                  'Pastas citadas',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.grey.shade700,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                SelectableText(
                                  pastasCitadasGrid,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    height: 1.35,
                                  ),
                                ),
                              ],
                              if (pastasCitadasGrid.isNotEmpty &&
                                  objetoIntegralGrid.isNotEmpty)
                                const SizedBox(height: 14),
                              if (objetoIntegralGrid.isNotEmpty) ...[
                                Text(
                                  'Objeto da liminar',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.grey.shade700,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                SelectableText(
                                  objetoIntegralGrid,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    height: 1.35,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              Wrap(
                spacing: 16,
                runSpacing: 16,
                children: items.map(
                  (w) {
                    final mw = c.maxWidth;
                    final colW = !mw.isFinite || mw <= 0
                        ? 280.0
                        : math.max(
                            140.0,
                            (mw - 32 - (n - 1) * 16) / n,
                          );
                    return SizedBox(
                      width: colW,
                      child: w,
                    );
                  },
                ).toList(),
              ),
            ],
          );
        },
      ),
    );
  }

  /// Destaque do número CNJ na aba Dados processuais (campo principal da ficha).
  Widget _destaqueProcessoJudicialCnj(String judTxt) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: SisLiminarTheme.sidebarActive.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(SisLiminarTheme.radiusMd),
        border: Border.all(
          color: SisLiminarTheme.sidebarActive.withValues(alpha: 0.28),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.gavel_outlined,
                  size: 20,
                  color: SisLiminarTheme.sidebarActive,
                ),
                const SizedBox(width: 8),
                Text(
                  'Processo judicial (CNJ)',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Colors.grey.shade800,
                    letterSpacing: 0.15,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SelectableText(
              judTxt,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                height: 1.25,
                letterSpacing: -0.2,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tabClass(
    Liminar l,
    Set<int> pastasVis,
    List<LiminarSetor> setoresCache,
    bool visaoIntegral,
  ) {
    final todasPastas = pastasAssessoramentoParaLiminar(l);
    final pastasTab = visaoIntegral
        ? todasPastas
        : todasPastas.where((p) => pastasVis.contains(p.numero)).toList();
    final itensClass = visaoIntegral
        ? l.atendimentoItens
        : filtrarItensPorPastas(l.atendimentoItens, pastasVis);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 24,
            runSpacing: 16,
            children: [
              _kv('Prioridade (clínica / SUS)', l.prioridade.labelPt),
              _kv('Prioridade DP estadual', l.prioridadeDpEstadual.tituloLinha),
              if (l.prioridadeDpEstadual == PrioridadeDpEstadual.p0 &&
                  l.prioridadeDpP0Horas != null)
                _kv('Prazo P0 (horas)', '${l.prioridadeDpP0Horas} h corridas'),
              if (itensClass.isEmpty && l.atendimentoItens.isEmpty) ...[
                _kv('Especialidade', l.especialidade),
                _kv('Procedimento', l.procedimento),
              ],
              _kv('Componente', l.componente ?? '—'),
              _kv(
                'Faixa etária',
                FaixaEtariaLiminar.labelParaExibicao(l.faixaEtaria) ??
                    l.faixaEtaria ??
                    '—',
              ),
              _kv('Representante', l.representante ?? '—'),
            ],
          ),
          if (pastasTab.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              'Pastas de assessoramento (competência)',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 13,
                color: Colors.grey.shade900,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final p in pastasTab)
                  Chip(
                    avatar: CircleAvatar(
                      backgroundColor: Colors.indigo.shade100,
                      foregroundColor: Colors.indigo.shade900,
                      maxRadius: 14,
                      child: Text(
                        '${p.numero}',
                        style: const TextStyle(
                            fontSize: 11, fontWeight: FontWeight.w800),
                      ),
                    ),
                    label: Text(
                      '${p.tituloParaExibicao(setoresCache)} — ref. ${p.setorEncaminhamentoResolvido(setoresCache)}',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
              ],
            ),
          ],
          _painelResumoOperacionalClassificacao(l, pastasVis, visaoIntegral),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.teal.shade50,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.teal.shade200),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.flag_outlined,
                        size: 18, color: Colors.teal.shade800),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l.prioridadeDpEstadual.tituloLinha,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                          color: _corDpEstadualDetalhe(l.prioridadeDpEstadual),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  l.prioridadeDpEstadual.descricaoDetalhada,
                  style: TextStyle(
                      fontSize: 12, height: 1.4, color: Colors.grey.shade900),
                ),
              ],
            ),
          ),
          if (itensClass.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              'Itens solicitados',
              style: TextStyle(
                  fontWeight: FontWeight.w700, color: Colors.grey.shade800),
            ),
            const SizedBox(height: 8),
            ...itensClass.map(
              (i) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.chevron_right,
                        size: 18, color: Colors.grey.shade600),
                    Expanded(
                        child: Text(i.displayLabel,
                            style:
                                const TextStyle(fontWeight: FontWeight.w500))),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 20),
          _caixaInfo('Situação atual', l.situacaoAtual),
          const SizedBox(height: 12),
          _caixaInfo('Andamento', l.andamento),
        ],
      ),
    );
  }

  /// Resumo operacional (SAF / vaga SUS) — o trâmite assessor ↔ setor está na aba de fluxo.
  Widget _painelResumoOperacionalClassificacao(
    Liminar l,
    Set<int> pastasVis,
    bool visaoIntegral,
  ) {
    if (l.fluxoPastas.isEmpty) return const SizedBox.shrink();
    var trilhas = l.fluxoPastas
        .where(
          (t) =>
              pastaComFluxoOperacionalSaf(t.pasta) ||
              pastaComFluxoOperacionalVagaSus(t.pasta),
        )
        .toList();
    if (!visaoIntegral) {
      trilhas =
          trilhas.where((t) => pastasVis.contains(t.pasta.numero)).toList();
    }
    if (trilhas.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        Text(
          'Resumo operacional (SAF / vaga SUS)',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 13,
            color: Colors.grey.shade900,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Botões e registros desta linha ficam na aba «Fluxo e trâmites das pastas competentes».',
          style: TextStyle(
              fontSize: 11, height: 1.35, color: Colors.grey.shade700),
        ),
        const SizedBox(height: 8),
        ...trilhas.map(
          (t) => Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${t.pasta.tipoBadge} · ${t.pasta.marcaDaguaAssessoramento}',
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 12),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    t.setorRecebeuEm == null
                        ? 'Aguardando o setor registrar recebimento / abertura nesta pasta.'
                        : (rotuloFluxoOperacionalResumo(t).isEmpty
                            ? 'Acompanhe na aba «Fluxo e trâmites das pastas competentes».'
                            : rotuloFluxoOperacionalResumo(t)),
                    style: TextStyle(
                        fontSize: 12,
                        height: 1.35,
                        color: Colors.grey.shade900),
                  ),
                  if (t.informouAssessorDaPastaEm != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Assessor da pasta informado (desfecho clínico) — ver alertas.',
                      style: TextStyle(
                          fontSize: 11, color: Colors.indigo.shade900),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _kv(String k, String v) => SizedBox(
        width: 200,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(k,
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
            Text(v, style: const TextStyle(fontWeight: FontWeight.w600)),
          ],
        ),
      );

  Widget _caixaInfo(String t, String v) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: Colors.grey.shade100, borderRadius: BorderRadius.circular(8)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(t,
              style: TextStyle(
                  fontWeight: FontWeight.w600, color: Colors.grey.shade800)),
          const SizedBox(height: 4),
          Text(v),
        ],
      ),
    );
  }

  Widget _tabFluxo(
    Liminar l,
    Set<int> pastasVis,
    bool visaoIntegral,
    List<LiminarSetor> setoresCache,
  ) {
    final agora = DateTime.now();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
          child: _painelRiscoMini(context, l, agora),
        ),
        Expanded(
          child: _SisLiminarFluxoPastasSubAbas(
            key: ValueKey<String>(l.id),
            liminar: l,
            repo: widget.repo,
            onChanged: () {
              widget.onChanged();
              setState(() {});
            },
            usuarioLogado: widget.usuarioLogado,
            meuSetorCompetenteId: widget.meuSetorCompetenteId,
            pastasVis: pastasVis,
            visaoIntegral: visaoIntegral,
            somenteLeitura: widget.somenteLeitura,
            setoresTitulosPastas: setoresCache,
          ),
        ),
      ],
    );
  }

  Widget _tabChat(Liminar l) {
    return SisLiminarDetalheChatPanel(
      liminar: l,
      repo: widget.repo,
      onSent: () {
        widget.onChanged();
        setState(() {});
      },
      usuarioLogado: widget.usuarioLogado,
      meuSetorCompetenteId: widget.meuSetorCompetenteId,
      somenteLeitura: widget.somenteLeitura,
    );
  }

  Widget _painelRiscoMini(BuildContext context, Liminar l, DateTime agora) {
    if (l.isCumprida || l.prazoFinal == null) return const SizedBox.shrink();
    final sem = semaforoPrazo(l.prazoFinal, agora);
    final dur = duracaoAtePrazo(l.prazoFinal, agora);
    Color cor;
    String msg;
    if (sem == 'vermelho') {
      cor = Colors.red.shade800;
      msg = dur != null && dur.isNegative
          ? 'Prazo vencido — providências urgentes.'
          : 'Menos de 24h para o prazo final — risco alto de atraso na entrega.';
    } else if (sem == 'amarelo') {
      cor = Colors.amber.shade900;
      final h = dur?.inHours ?? 0;
      msg =
          'Prazo em janela de atenção (cerca de ${h}h até o fim do dia do prazo) — acompanhar para concluir a tempo.';
    } else {
      cor = Colors.green.shade800;
      msg = 'Prazo confortável — manter ritmo de tramitação.';
    }
    return Card(
      margin: EdgeInsets.zero,
      color: sem == 'vermelho'
          ? Colors.red.shade50
          : sem == 'amarelo'
              ? Colors.amber.shade50
              : Colors.green.shade50,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.insights_outlined, color: cor, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Inteligência de prazo',
                    style: TextStyle(
                        fontWeight: FontWeight.w800, color: cor, fontSize: 12),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    msg,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.3,
                      color: Colors.grey.shade900,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tabHist(
    Liminar l,
    Set<int> pastasVis,
    bool visaoIntegral,
    List<LiminarSetor> setoresCache,
  ) {
    var ordenado = List<HistoricoAlteracaoLiminar>.from(l.historico)
      ..sort((a, b) => b.quando.compareTo(a.quando));

    ordenado = filtrarHistoricoPorCompetenciaPastas(
      eventos: ordenado,
      pastasPermitidas: pastasVis,
      visaoIntegral: visaoIntegral,
    );

    if (ordenado.isEmpty) {
      if (visaoIntegral && l.historico.isEmpty) {
        final quando = l.registradoEm ?? l.dataRecebimento;
        final nome = l.registranteNome?.trim() ?? '';
        ordenado = [
          HistoricoAlteracaoLiminar(
            id: '${l.id}_cadastro_fallback',
            quando: quando,
            usuario: nome.isEmpty ? '—' : nome,
            usuarioMatricula: l.registranteMatricula?.trim().isNotEmpty == true
                ? l.registranteMatricula!.trim()
                : null,
            campo: 'cadastro',
            valorAnterior: '',
            valorNovo:
                'Cadastro carregado (histórico de alterações indisponível ou ainda não sincronizado).',
            detalhes: const [
              HistoricoDetalheItem(
                rotulo: 'Dica',
                valor:
                    'Alterações futuras e eventos de fluxo passam a ser registrados aqui. Se já existiam eventos na base, abra a lista novamente após recarregar os dados.',
              ),
            ],
          ),
        ];
      }
    }
    return SisLiminarHistoricoTimeline(
      key: ValueKey<Object>(Object.hash(l.id, ordenado.length)),
      eventos: ordenado,
      liminar: l,
      repo: widget.repo,
      usuarioLogado: widget.usuarioLogado,
      somenteLeitura: widget.somenteLeitura,
      setoresTitulosPastas: setoresCache,
      onDepoisAlteracaoHistorico: () async {
        await widget.repo.refreshLiminarCache(l.id);
        if (mounted) setState(() {});
        widget.onChanged();
      },
    );
  }
}

/// Aba «Fluxo e trâmites» com sub-abas por pasta citada (uma pasta por aba).
class _SisLiminarFluxoPastasSubAbas extends StatefulWidget {
  const _SisLiminarFluxoPastasSubAbas({
    super.key,
    required this.liminar,
    required this.repo,
    required this.onChanged,
    required this.pastasVis,
    required this.visaoIntegral,
    this.usuarioLogado,
    this.meuSetorCompetenteId,
    this.somenteLeitura = false,
    this.setoresTitulosPastas = const [],
  });

  final Liminar liminar;
  final LiminaresRepository repo;
  final VoidCallback onChanged;
  final Set<int> pastasVis;
  final bool visaoIntegral;
  final UsuarioModel? usuarioLogado;
  final String? meuSetorCompetenteId;
  final bool somenteLeitura;
  final List<LiminarSetor> setoresTitulosPastas;

  @override
  State<_SisLiminarFluxoPastasSubAbas> createState() =>
      _SisLiminarFluxoPastasSubAbasState();
}

class _SisLiminarFluxoPastasSubAbasState
    extends State<_SisLiminarFluxoPastasSubAbas>
    with SingleTickerProviderStateMixin {
  TabController? _pastaTab;
  List<int> _numeros = const [];

  @override
  void initState() {
    super.initState();
    _sincronizarControlador(zerarIndice: true);
  }

  @override
  void didUpdateWidget(covariant _SisLiminarFluxoPastasSubAbas oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = _numerosTrilha();
    if (listEquals(next, _numeros)) return;
    final prevI = _pastaTab?.index ?? 0;
    _sincronizarControlador(
        zerarIndice: false, numeros: next, indiceAnterior: prevI);
  }

  List<int> _numerosTrilha() {
    var trilhas = List<LiminarTrilhaPasta>.from(widget.liminar.fluxoPastas)
      ..sort((a, b) => a.pasta.numero.compareTo(b.pasta.numero));
    if (!widget.visaoIntegral) {
      trilhas = trilhas
          .where((t) => widget.pastasVis.contains(t.pasta.numero))
          .toList();
    }
    return trilhas.map((t) => t.pasta.numero).toList();
  }

  void _sincronizarControlador({
    required bool zerarIndice,
    List<int>? numeros,
    int indiceAnterior = 0,
  }) {
    final next = numeros ?? _numerosTrilha();
    _pastaTab?.dispose();
    _numeros = next;
    if (next.isEmpty) {
      _pastaTab = null;
      return;
    }
    int inicial = 0;
    if (!zerarIndice) {
      final i = indiceAnterior.clamp(0, next.length - 1);
      inicial = i < next.length ? i : 0;
    }
    _pastaTab = TabController(
      length: next.length,
      vsync: this,
      initialIndex: inicial,
    );
  }

  @override
  void dispose() {
    _pastaTab?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_pastaTab == null || _numeros.isEmpty) {
      return SisLiminarTramitesPastasPanel(
        liminar: widget.liminar,
        repo: widget.repo,
        onChanged: widget.onChanged,
        usuarioLogado: widget.usuarioLogado,
        meuSetorCompetenteId: widget.meuSetorCompetenteId,
        apenasPastasNumeros: widget.visaoIntegral ? null : widget.pastasVis,
        somenteLeitura: widget.somenteLeitura,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Material(
          color: Colors.white,
          child: TabBar(
            controller: _pastaTab!,
            isScrollable: true,
            labelColor: SisLiminarTheme.primaryBlue,
            tabAlignment: TabAlignment.start,
            labelStyle:
                const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
            labelPadding:
                const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
            indicatorWeight: 2.5,
            tabs: [for (final n in _numeros) _tabPastaTramites(n)],
          ),
        ),
        Expanded(
          child: ListenableBuilder(
            listenable: _pastaTab!,
            builder: (context, _) {
              final n = _numeros[_pastaTab!.index];
              return SisLiminarTramitesPastasPanel(
                key: ValueKey<String>('tramites_${widget.liminar.id}_$n'),
                liminar: widget.liminar,
                repo: widget.repo,
                onChanged: widget.onChanged,
                usuarioLogado: widget.usuarioLogado,
                meuSetorCompetenteId: widget.meuSetorCompetenteId,
                apenasPastasNumeros: {n},
                layoutCompacto: true,
                somenteLeitura: widget.somenteLeitura,
              );
            },
          ),
        ),
      ],
    );
  }

  Tab _tabPastaTramites(int numero) {
    LiminarTrilhaPasta? trilha;
    for (final t in widget.liminar.fluxoPastas) {
      if (t.pasta.numero == numero) {
        trilha = t;
        break;
      }
    }
    final p = trilha?.pasta;
    final ref = LiminarPastasCatalog.refPorNumero(numero);
    final rotulo = p != null
        ? '${p.tipoBadge} · ${p.tituloParaExibicao(widget.setoresTitulosPastas)}'
        : '${ref?.tipoBadge ?? 'Pasta $numero'} · ${ref?.tituloParaExibicao(widget.setoresTitulosPastas) ?? '—'}';
    return Tab(
      child: Text(
        rotulo,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
      ),
    );
  }
}

Color _corDpEstadualDetalhe(PrioridadeDpEstadual p) {
  return switch (p) {
    PrioridadeDpEstadual.p0 => Colors.red.shade700,
    PrioridadeDpEstadual.p1 => Colors.deepOrange.shade700,
    PrioridadeDpEstadual.p2 => Colors.amber.shade800,
    PrioridadeDpEstadual.p3 => Colors.blueGrey.shade600,
  };
}

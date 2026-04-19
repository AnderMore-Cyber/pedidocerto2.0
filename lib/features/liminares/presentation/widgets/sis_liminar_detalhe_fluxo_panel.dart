import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../modules/usuarios/models/usuario_model.dart';
import '../../data/liminares_repository.dart';
import '../../data/sis_liminar_texto_snippets_prefs.dart';
import '../../domain/liminar_fluxo.dart';
import '../../domain/liminar_fluxo_dtos.dart';
import '../../domain/liminar_fluxo_pasta.dart';
import '../../domain/liminar_models.dart';
import '../sis_liminar_theme.dart';

const _kAcoesSafOrdenadas = <AcaoOperacionalTrilhaPasta>[
  AcaoOperacionalTrilhaPasta.safHaEstoqueSim,
  AcaoOperacionalTrilhaPasta.safHaEstoqueNao,
  AcaoOperacionalTrilhaPasta.safMarcarFornecer,
  AcaoOperacionalTrilhaPasta.safMarcarCertidaoGerada,
  AcaoOperacionalTrilhaPasta.safMarcarManifestacaoSpa,
];

const _kAcoesVagaOrdenadas = <AcaoOperacionalTrilhaPasta>[
  AcaoOperacionalTrilhaPasta.vagaHaRedeSusSim,
  AcaoOperacionalTrilhaPasta.vagaHaRedeSusNao,
  AcaoOperacionalTrilhaPasta.vagaMarcarCotacaoPrivada,
  AcaoOperacionalTrilhaPasta.vagaMarcarEmpenho,
  AcaoOperacionalTrilhaPasta.vagaMarcarDeposito,
  AcaoOperacionalTrilhaPasta.vagaMarcarCertidaoGerada,
  AcaoOperacionalTrilhaPasta.vagaMarcarManifestacaoSpa,
  AcaoOperacionalTrilhaPasta.vagaRegistrarDesfechoAlta,
  AcaoOperacionalTrilhaPasta.vagaRegistrarDesfechoObito,
  AcaoOperacionalTrilhaPasta.vagaInformarAssessorDesfecho,
  AcaoOperacionalTrilhaPasta.vagaManifestarCumprimentoParcialSetor,
];

/// Fluxo com visão geral ilustrada + uma aba por pasta citada.
class SisLiminarDetalheFluxoPanel extends StatefulWidget {
  const SisLiminarDetalheFluxoPanel({
    super.key,
    required this.liminar,
    required this.repo,
    required this.onFluxChanged,
    this.usuarioLogado,
    this.meuSetorCompetenteId,
  });

  final Liminar liminar;
  final LiminaresRepository repo;
  final VoidCallback onFluxChanged;
  final UsuarioModel? usuarioLogado;
  final String? meuSetorCompetenteId;

  @override
  State<SisLiminarDetalheFluxoPanel> createState() => _SisLiminarDetalheFluxoPanelState();
}

class _SisLiminarDetalheFluxoPanelState extends State<SisLiminarDetalheFluxoPanel> {
  @override
  Widget build(BuildContext context) {
    final l = widget.liminar;
    return FutureBuilder<List<LiminarSetor>>(
      future: widget.repo.listarSetoresLiminar(),
      builder: (context, snap) {
        final setores = snap.data ?? const <LiminarSetor>[];
        final df = DateFormat('dd/MM/yyyy HH:mm', 'pt_BR');
        final pastas = l.fluxoPastas;
        if (pastas.isEmpty) {
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _introFluxoCard(context),
              const SizedBox(height: 12),
              _visaoGeralIlustrada(context, l, df),
            ],
          );
        }
        final n = 1 + pastas.length;
        return DefaultTabController(
          length: n,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Material(
                color: Colors.white,
                elevation: 0.5,
                child: TabBar(
                  isScrollable: true,
                  labelColor: SisLiminarTheme.primaryBlue,
                  unselectedLabelColor: Colors.grey.shade700,
                  indicatorColor: SisLiminarTheme.primaryBlue,
                  tabs: [
                    const Tab(icon: Icon(Icons.account_tree_outlined, size: 20), text: 'Visão geral'),
                    for (final t in pastas)
                      Tab(
                        text: 'Pasta ${t.pasta.numero}',
                        height: 48,
                      ),
                  ],
                ),
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        _introFluxoCard(context),
                        const SizedBox(height: 12),
                        _visaoGeralIlustrada(context, l, df),
                      ],
                    ),
                    for (final t in pastas)
                      ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          _pastaHeaderCard(context, t),
                          const SizedBox(height: 12),
                          _cardTrilhaAdministrativa(context, t, df),
                          const SizedBox(height: 12),
                          _painelFluxoOperacionalPasta(context, l, t, setores, df),
                        ],
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _introFluxoCard(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      elevation: 0,
      color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.info_outline_rounded, color: theme.colorScheme.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Use a aba «Visão geral» para o fluxograma institucional completo. '
                'Em cada pasta: trilha administrativa, passos operacionais (botões) e bloco «Comunicação assessor ↔ setor» '
                'com histórico na própria pasta. O chat geral continua na aba «Comunicação».',
                style: theme.textTheme.bodySmall?.copyWith(height: 1.4),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _pastaHeaderCard(BuildContext context, LiminarTrilhaPasta t) {
    final theme = Theme.of(context);
    final pct = (t.progresso * 100).round();
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: SisLiminarTheme.sidebarActive.withValues(alpha: 0.2),
                  child: Text(
                    '${t.pasta.numero}',
                    style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t.pasta.tituloAmigavel,
                        style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      Text(
                        'Referência ${t.pasta.marcaDaguaAssessoramento} · ${t.pasta.tipoBadge}',
                        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                Text(
                  '$pct%',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w900,
                    color: pct >= 100 ? Colors.green.shade800 : SisLiminarTheme.primaryBlue,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: t.progresso.clamp(0.0, 1.0),
                minHeight: 8,
                backgroundColor: Colors.grey.shade200,
                color: SisLiminarTheme.sidebarBg,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              t.rotuloEtapaAtual,
              style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }

  Widget _cardTrilhaAdministrativa(BuildContext context, LiminarTrilhaPasta t, DateFormat df) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                'Trilha administrativa',
                style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            _linhaTrilha(df, 'Alerta / cadastro na pasta', t.alertaGeradoEm),
            _linhaTrilha(df, 'Assessor visualizou (recebimento)', t.assessorVisualizouEm),
            _linhaTrilha(df, 'Encaminhamento ao setor', t.encaminhouAoSetorEm),
            _linhaTrilha(df, 'Setor recebeu / abriu', t.setorRecebeuEm),
            _linhaTrilha(df, 'Manifestação do setor', t.setorManifestouEm),
            if (t.textoManifestacao != null && t.textoManifestacao!.trim().isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Texto: ${t.textoManifestacao}',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade800),
                  ),
                ),
              ),
            _linhaTrilha(df, 'Retorno ao assessor da pasta', t.retornouAoAssessorEm),
          ],
        ),
      ),
    );
  }

  Widget _visaoGeralIlustrada(BuildContext context, Liminar l, DateFormat df) {
    final theme = Theme.of(context);
    final agora = DateTime.now();
    final etapas = etapasFluxoDe(l, agora);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.schema_outlined, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Text(
                  'Fluxograma institucional da liminar',
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Da entrada do processo ao cumprimento protocolado. As pastas de assessoramento seguem em paralelo nas abas ao lado.',
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant, height: 1.35),
            ),
            const SizedBox(height: 16),
            Stepper(
              physics: const NeverScrollableScrollPhysics(),
              margin: EdgeInsets.zero,
              controlsBuilder: (ctx, d) => const SizedBox.shrink(),
              currentStep: () {
                final i = etapas.indexWhere((e) => e.situacao == 'em_andamento' || e.situacao == 'atrasada');
                if (i >= 0) return i;
                final j = etapas.indexWhere((e) => e.situacao == 'pendente');
                return j >= 0 ? j : 0;
              }(),
              steps: [
                for (var i = 0; i < etapas.length; i++)
                  Step(
                    title: Text(etapas[i].titulo, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        etapas[i].subtitulo ?? '—',
                        style: TextStyle(fontSize: 12, height: 1.35, color: Colors.grey.shade800),
                      ),
                    ),
                    state: _stepState(etapas[i].situacao),
                    isActive: etapas[i].situacao != 'pendente',
                    content: etapas[i].dataRealizada != null
                        ? Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Text(
                              'Registrado: ${df.format(etapas[i].dataRealizada!.toLocal())}',
                              style: TextStyle(fontSize: 11, color: theme.colorScheme.primary, fontWeight: FontWeight.w600),
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  StepState _stepState(String situacao) {
    return switch (situacao) {
      'concluida' => StepState.complete,
      'atrasada' => StepState.error,
      'em_andamento' => StepState.editing,
      _ => StepState.indexed,
    };
  }

  Widget _linhaTrilha(DateFormat df, String rotulo, DateTime? quando) {
    return ListTile(
      dense: true,
      title: Text(rotulo, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
      trailing: Text(
        quando != null ? df.format(quando.toLocal()) : '—',
        style: TextStyle(
          fontSize: 12,
          color: quando != null ? Colors.grey.shade900 : Colors.grey.shade500,
        ),
      ),
    );
  }

  Widget _painelFluxoOperacionalPasta(
    BuildContext context,
    Liminar l,
    LiminarTrilhaPasta t,
    List<LiminarSetor> setores,
    DateFormat df,
  ) {
    if (!pastaComFluxoOperacionalSaf(t.pasta) && !pastaComFluxoOperacionalVagaSus(t.pasta)) {
      return const SizedBox.shrink();
    }
    final theme = Theme.of(context);
    final uid = widget.usuarioLogado?.id;
    final podeEditar = usuarioPodeRegistrarOperacaoNaTrilha(
      trilha: t,
      setores: setores,
      usuarioId: uid,
      meuSetorCompetenteId: widget.meuSetorCompetenteId,
      isAdministradorSistema: widget.usuarioLogado?.isAdministrador == true,
    );
    final acoes =
        pastaComFluxoOperacionalSaf(t.pasta) ? _kAcoesSafOrdenadas : _kAcoesVagaOrdenadas;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (l.fluxoPastas.length > 1)
          Card(
            margin: const EdgeInsets.only(bottom: 12),
            color: SisLiminarTheme.pageBg,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.hub_outlined, color: Colors.teal.shade800, size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Cumprimento consolidado (todas as pastas)',
                          style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          textoResumoCumprimentoPastas(l.fluxoPastas),
                          style: TextStyle(fontSize: 12, height: 1.45, color: Colors.grey.shade800),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(Icons.route_outlined, color: theme.colorScheme.primary, size: 22),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Fluxo operacional',
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  pastaComFluxoOperacionalSaf(t.pasta)
                      ? 'Linha sugerida: estoque → fornecer → certidão → SPA. Só avança o que o botão liberar.'
                      : 'Linha sugerida: vaga SUS ou trâmite privado → certidão/SPA → desfecho → informar assessor → manifestação. '
                          'Fora da ordem só quando o botão habilitar.',
                  style: TextStyle(fontSize: 11, height: 1.35, color: Colors.grey.shade800),
                ),
                if (t.setorRecebeuEm == null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      'Disponível após o setor registrar «recebeu / abriu» nesta pasta.',
                      style: TextStyle(fontSize: 11, color: Colors.orange.shade900, fontWeight: FontWeight.w600),
                    ),
                  ),
                if (t.setorRecebeuEm != null) ...[
                  const SizedBox(height: 12),
                  if (pastaComFluxoOperacionalSaf(t.pasta) && t.haEstoque != null)
                    Text(
                      'Resposta «há estoque?»: ${t.haEstoque! ? 'Sim' : 'Não'}',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.grey.shade900),
                    ),
                  if (pastaComFluxoOperacionalVagaSus(t.pasta) && t.haVagaRedeSus != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        'Vaga na rede SUS: ${t.haVagaRedeSus! ? 'Sim' : 'Não (trâmite privado)'}',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.grey.shade900),
                      ),
                    ),
                  if (t.desfechoPacienteCodigo != null && t.desfechoPacienteCodigo!.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text('Desfecho: ${t.desfechoPacienteCodigo}', style: const TextStyle(fontSize: 12)),
                    ),
                  if (t.manifestacaoCumprimentoParcialSetor != null &&
                      t.manifestacaoCumprimentoParcialSetor!.trim().isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        'Manifestação parcial (campo formal): ${t.manifestacaoCumprimentoParcialSetor}',
                        style: TextStyle(fontSize: 11, height: 1.35, color: Colors.grey.shade800),
                      ),
                    ),
                  ExpansionTile(
                    initiallyExpanded: true,
                    tilePadding: EdgeInsets.zero,
                    childrenPadding: const EdgeInsets.only(top: 4),
                    title: Text(
                      'Marcos com data registrada',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: Colors.grey.shade900),
                    ),
                    children: [..._tilesDatasOperacionais(t, df)],
                  ),
                  const SizedBox(height: 8),
                  if (!podeEditar)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        'Selecione o setor no rodapé ou vincule-se como assessor da pasta em Configurações.',
                        style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
                      ),
                    ),
                  Text(
                    'Registrar passo operacional',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: Colors.grey.shade800),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final a in acoes)
                        FilledButton.tonal(
                          style: FilledButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          ),
                          onPressed: podeEditar && podeAplicarAcaoOperacional(t, a)
                              ? () => _registrarAcaoOperacional(context, l, t.pasta.numero, a)
                              : null,
                          child: Text(labelAcaoOperacional(a), style: const TextStyle(fontSize: 11)),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
        if (t.setorRecebeuEm != null)
          _ComunicacaoPastaSection(
            liminar: l,
            trilha: t,
            setores: setores,
            repo: widget.repo,
            usuarioLogado: widget.usuarioLogado,
            meuSetorCompetenteId: widget.meuSetorCompetenteId,
            onFluxChanged: () {
              widget.onFluxChanged();
              setState(() {});
            },
          ),
      ],
    );
  }

  List<Widget> _tilesDatasOperacionais(LiminarTrilhaPasta t, DateFormat df) {
    final out = <Widget>[];
    void add(String r, DateTime? q) {
      if (q == null) return;
      out.add(
        ListTile(
          dense: true,
          visualDensity: VisualDensity.compact,
          title: Text(r, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
          trailing: Text(df.format(q.toLocal()), style: TextStyle(fontSize: 11, color: Colors.grey.shade800)),
        ),
      );
    }

    if (pastaComFluxoOperacionalSaf(t.pasta)) {
      add('«Fornecer» registrado', t.fornecerRegistradoEm);
      add('Certidão (operacional)', t.certidaoGeradaOperacionalEm);
      add('Manifestação nos autos (SPA)', t.manifestacaoAutosSpaEm);
    } else if (pastaComFluxoOperacionalVagaSus(t.pasta)) {
      add('Cotação privada', t.cotacaoPrivadaEm);
      add('Empenho', t.empenhoRegistradoEm);
      add('Depósito', t.depositoRegistradoEm);
      add('Certidão (operacional)', t.certidaoGeradaOperacionalEm);
      add('Manifestação nos autos (SPA)', t.manifestacaoAutosSpaEm);
      add('Desfecho clínico', t.desfechoPacienteEm);
      add('Informou assessor da pasta', t.informouAssessorDaPastaEm);
      add('Manifestação cumprimento parcial', t.manifestacaoCumprimentoParcialEm);
    }
    return out;
  }

  Future<void> _registrarAcaoOperacional(
    BuildContext context,
    Liminar l,
    int pastaNumero,
    AcaoOperacionalTrilhaPasta acao,
  ) async {
    String? textoParcial;
    if (acao == AcaoOperacionalTrilhaPasta.vagaManifestarCumprimentoParcialSetor) {
      final c = TextEditingController();
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Manifestação da parte do setor'),
          content: TextField(
            controller: c,
            decoration: const InputDecoration(
              labelText: 'Cumprimento ou não cumprimento (texto)',
              border: OutlineInputBorder(),
            ),
            maxLines: 4,
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(
              onPressed: () {
                if (c.text.trim().isEmpty) return;
                Navigator.pop(ctx, true);
              },
              child: const Text('Registrar'),
            ),
          ],
        ),
      );
      textoParcial = c.text.trim().isEmpty ? null : c.text.trim();
      c.dispose();
      if (ok != true || textoParcial == null) return;
    }
    final nome = widget.usuarioLogado?.nome.trim().isNotEmpty == true
        ? widget.usuarioLogado!.nome.trim()
        : 'Usuário';
    try {
      await widget.repo.registrarAcaoOperacionalTrilhaPasta(
        RegistroAcaoOperacionalTrilhaDto(
          liminarId: l.id,
          pastaNumero: pastaNumero,
          usuarioNome: nome,
          acao: acao,
          textoManifestacaoCumprimentoParcial: textoParcial,
        ),
      );
      if (context.mounted) {
        widget.onFluxChanged();
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Registrado: ${labelAcaoOperacional(acao)}')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }
}

class _ComunicacaoPastaSection extends StatefulWidget {
  const _ComunicacaoPastaSection({
    required this.liminar,
    required this.trilha,
    required this.setores,
    required this.repo,
    required this.onFluxChanged,
    this.usuarioLogado,
    this.meuSetorCompetenteId,
  });

  final Liminar liminar;
  final LiminarTrilhaPasta trilha;
  final List<LiminarSetor> setores;
  final LiminaresRepository repo;
  final VoidCallback onFluxChanged;
  final UsuarioModel? usuarioLogado;
  final String? meuSetorCompetenteId;

  @override
  State<_ComunicacaoPastaSection> createState() => _ComunicacaoPastaSectionState();
}

class _ComunicacaoPastaSectionState extends State<_ComunicacaoPastaSection> {
  late final TextEditingController _cDocElaborado;
  late final TextEditingController _cSituacaoAssessor;
  late final TextEditingController _cDetalheAssessor;
  late final TextEditingController _cNovoNumAssessor;
  late final TextEditingController _cDetalheSetor;
  late final TextEditingController _cObsSetor;
  late final TextEditingController _cNovoNumSetor;

  List<String> _numDocAssessor = [];
  List<String> _numDocSetor = [];
  bool _solicitadoProvidencias = false;
  bool? _liminarConcluida;
  String? _acompanhamentoPaciente;

  List<String> _sugAssessor = [];
  List<String> _sugSetor = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _cDocElaborado = TextEditingController();
    _cSituacaoAssessor = TextEditingController();
    _cDetalheAssessor = TextEditingController();
    _cNovoNumAssessor = TextEditingController();
    _cDetalheSetor = TextEditingController();
    _cObsSetor = TextEditingController();
    _cNovoNumSetor = TextEditingController();
    _loadSnippets();
  }

  Future<void> _loadSnippets() async {
    final a = await SisLiminarTextoSnippetsPrefs.getAssessor();
    final s = await SisLiminarTextoSnippetsPrefs.getSetor();
    if (mounted) {
      setState(() {
        _sugAssessor = a;
        _sugSetor = s;
        _loading = false;
      });
    }
  }

  @override
  void dispose() {
    _cDocElaborado.dispose();
    _cSituacaoAssessor.dispose();
    _cDetalheAssessor.dispose();
    _cNovoNumAssessor.dispose();
    _cDetalheSetor.dispose();
    _cObsSetor.dispose();
    _cNovoNumSetor.dispose();
    super.dispose();
  }

  bool get _admin => widget.usuarioLogado?.isAdministrador == true;

  bool get _ehAssessor {
    final uid = widget.usuarioLogado?.id;
    return _admin ||
        usuarioEhAssessorDaPastaNaTrilha(
          trilha: widget.trilha,
          setores: widget.setores,
          usuarioId: uid,
        );
  }

  bool get _ehResp {
    final uid = widget.usuarioLogado?.id;
    return _admin ||
        usuarioEhResponsavelSetorNaTrilha(
          trilha: widget.trilha,
          setores: widget.setores,
          usuarioId: uid,
          meuSetorCompetenteId: widget.meuSetorCompetenteId,
        );
  }

  void _adicionarNumAssessor() {
    final t = _cNovoNumAssessor.text.trim();
    if (t.isEmpty) return;
    setState(() {
      _numDocAssessor = [..._numDocAssessor, t];
      _cNovoNumAssessor.clear();
    });
  }

  void _adicionarNumSetor() {
    final t = _cNovoNumSetor.text.trim();
    if (t.isEmpty) return;
    setState(() {
      _numDocSetor = [..._numDocSetor, t];
      _cNovoNumSetor.clear();
    });
  }

  String _legendaAcompanhamento(String? codigo) {
    switch (codigo?.trim().toLowerCase()) {
      case 'alta':
        return 'Alta hospitalar';
      case 'obito':
      case 'óbito':
        return 'Óbito';
      default:
        return codigo ?? '—';
    }
  }

  Future<void> _enviar(String papel) async {
    final nome = widget.usuarioLogado?.nome.trim().isNotEmpty == true
        ? widget.usuarioLogado!.nome.trim()
        : 'Usuário';
    final dto = RegistroComunicacaoTrilhaDto(
      liminarId: widget.liminar.id,
      pastaNumero: widget.trilha.pasta.numero,
      papel: papel,
      texto: papel == 'setor' ? _cDetalheSetor.text : _cDetalheAssessor.text,
      usuarioNome: nome,
      documentoElaborado: papel == 'assessor' ? _cDocElaborado.text : null,
      situacao: papel == 'assessor' ? _cSituacaoAssessor.text : null,
      numerosDocumento: papel == 'assessor' ? _numDocAssessor : _numDocSetor,
      solicitadoProvidenciasSetor: papel == 'assessor' && _solicitadoProvidencias,
      liminarConcluida: papel == 'setor' ? _liminarConcluida : null,
      observacaoSetor: papel == 'setor' ? _cObsSetor.text : null,
      acompanhamentoPaciente: papel == 'setor' ? _acompanhamentoPaciente : null,
    );
    if (!registroComunicacaoTrilhaDtoTemConteudo(dto)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Preencha ao menos um campo antes de enviar.')),
      );
      return;
    }
    try {
      await widget.repo.registrarComunicacaoTrilhaPasta(dto);
      final snip = dto.texto.trim().isNotEmpty
          ? dto.texto.trim()
          : comunicacaoTrilhaTextoPersistido(dto);
      if (snip.isNotEmpty) {
        if (papel == 'setor') {
          await SisLiminarTextoSnippetsPrefs.registrarSetor(snip);
        } else {
          await SisLiminarTextoSnippetsPrefs.registrarAssessor(snip);
        }
      }
      if (papel == 'assessor') {
        _cDocElaborado.clear();
        _cSituacaoAssessor.clear();
        _cDetalheAssessor.clear();
        _cNovoNumAssessor.clear();
        setState(() {
          _numDocAssessor = [];
          _solicitadoProvidencias = false;
        });
      } else {
        _cDetalheSetor.clear();
        _cObsSetor.clear();
        _cNovoNumSetor.clear();
        setState(() {
          _numDocSetor = [];
          _liminarConcluida = null;
          _acompanhamentoPaciente = null;
        });
      }
      await _loadSnippets();
      if (!mounted) return;
      widget.onFluxChanged();
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Registro salvo na trilha desta pasta.')),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  List<Widget> _blocosHistorico(ComunicacaoTrilhaEntrada e) {
    const base = TextStyle(fontSize: 12, height: 1.4);
    final w = <Widget>[];
    if (e.papel == 'assessor') {
      if (e.documentoElaborado?.trim().isNotEmpty == true) {
        w.add(Text('Documento elaborado: ${e.documentoElaborado}', style: base));
      }
      if (e.situacao?.trim().isNotEmpty == true) {
        w.add(Text('Situação: ${e.situacao}', style: base));
      }
      if (e.numerosDocumento.isNotEmpty) {
        w.add(Text('Nº documento(s): ${e.numerosDocumento.join(', ')}', style: base));
      }
      if (e.solicitadoProvidenciasSetor) {
        w.add(
          const Text(
            'Solicitado providências ao setor responsável.',
            style: TextStyle(fontSize: 12, height: 1.4, fontWeight: FontWeight.w600),
          ),
        );
      }
    } else {
      if (e.numerosDocumento.isNotEmpty) {
        w.add(Text('Nº documento(s): ${e.numerosDocumento.join(', ')}', style: base));
      }
      if (e.liminarConcluida != null) {
        w.add(
          Text(
            e.liminarConcluida!
                ? 'Liminar concluída nesta pasta.'
                : 'Liminar ainda não cumprida integralmente nesta pasta.',
            style: const TextStyle(fontSize: 12, height: 1.4, fontWeight: FontWeight.w600),
          ),
        );
      }
      if (e.observacaoSetor?.trim().isNotEmpty == true) {
        w.add(Text('Observação: ${e.observacaoSetor}', style: base));
      }
      final ap = e.acompanhamentoPaciente?.trim();
      if (ap != null && ap.isNotEmpty) {
        w.add(
          Text(
            'Acompanhamento do paciente: ${_legendaAcompanhamento(ap)}',
            style: base,
          ),
        );
      }
    }
    final extra = textoComunicacaoHistoricoSemDuplicarSintese(e);
    if (extra != null && extra.isNotEmpty) {
      w.add(const SizedBox(height: 4));
      w.add(Text(extra, style: base));
    }
    return w;
  }

  @override
  Widget build(BuildContext context) {
    final df = DateFormat('dd/MM/yyyy HH:mm', 'pt_BR');
    final theme = Theme.of(context);
    final log = List<ComunicacaoTrilhaEntrada>.from(widget.trilha.comunicacaoLog.reversed);

    return Card(
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.forum_outlined, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Comunicação assessor ↔ setor (esta pasta)',
                    style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Registre documento(s), situação e detalhes no envio do assessor; no retorno do setor, '
              'parecer, observação, conclusão da liminar e desfecho do paciente (alta/óbito). '
              'Ao marcar conclusão da liminar, a situação desta pasta é atualizada para fins de cumprimento consolidado. '
              'Os chips repetem os últimos textos de parecer usados neste aparelho.',
              style: TextStyle(fontSize: 11, height: 1.35, color: Colors.grey.shade700),
            ),
            const SizedBox(height: 12),
            if (_ehAssessor) ...[
              const Text('Assessor → setor responsável', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
              const SizedBox(height: 6),
              if (!_loading && _sugAssessor.isNotEmpty)
                Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: [
                    for (final s in _sugAssessor.take(6))
                      ActionChip(
                        label: Text(s, maxLines: 1, overflow: TextOverflow.ellipsis),
                        onPressed: () => setState(() => _cDetalheAssessor.text = s),
                      ),
                  ],
                ),
              TextField(
                controller: _cDocElaborado,
                decoration: const InputDecoration(
                  labelText: 'Documento elaborado (referência)',
                  border: OutlineInputBorder(),
                ),
                maxLines: 2,
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _cSituacaoAssessor,
                decoration: const InputDecoration(
                  labelText: 'Situação',
                  border: OutlineInputBorder(),
                ),
                maxLines: 2,
              ),
              const SizedBox(height: 8),
              Text(
                'Número(s) do documento',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.grey.shade800),
              ),
              const SizedBox(height: 4),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _cNovoNumAssessor,
                      decoration: const InputDecoration(
                        hintText: 'Ex.: SEI 00000.000000/0000-00',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                      onSubmitted: (_) => _adicionarNumAssessor(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    onPressed: _adicionarNumAssessor,
                    icon: const Icon(Icons.add_circle_outline),
                    tooltip: 'Incluir número',
                  ),
                ],
              ),
              if (_numDocAssessor.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: [
                      for (var i = 0; i < _numDocAssessor.length; i++)
                        InputChip(
                          label: Text(_numDocAssessor[i], style: const TextStyle(fontSize: 11)),
                          onDeleted: () => setState(() => _numDocAssessor = List<String>.from(_numDocAssessor)..removeAt(i)),
                        ),
                    ],
                  ),
                ),
              CheckboxListTile(
                value: _solicitadoProvidencias,
                onChanged: (v) => setState(() => _solicitadoProvidencias = v ?? false),
                title: const Text('Solicitado providências ao setor responsável'),
                controlAffinity: ListTileControlAffinity.leading,
                dense: true,
                contentPadding: EdgeInsets.zero,
              ),
              TextField(
                controller: _cDetalheAssessor,
                decoration: const InputDecoration(
                  labelText: 'Detalhe / complemento (opcional)',
                  border: OutlineInputBorder(),
                ),
                maxLines: 3,
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton.icon(
                  onPressed: () => _enviar('assessor'),
                  icon: const Icon(Icons.north_east, size: 18),
                  label: const Text('Enviar ao setor'),
                ),
              ),
              const SizedBox(height: 16),
            ],
            if (_ehResp) ...[
              const Text('Setor → assessor da pasta', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
              const SizedBox(height: 6),
              if (!_loading && _sugSetor.isNotEmpty)
                Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: [
                    for (final s in _sugSetor.take(6))
                      ActionChip(
                        label: Text(s, maxLines: 1, overflow: TextOverflow.ellipsis),
                        onPressed: () => setState(() => _cDetalheSetor.text = s),
                      ),
                  ],
                ),
              Text(
                'Número(s) do documento',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.grey.shade800),
              ),
              const SizedBox(height: 4),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _cNovoNumSetor,
                      decoration: const InputDecoration(
                        hintText: 'Incluir um número e tocar em +',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                      onSubmitted: (_) => _adicionarNumSetor(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    onPressed: _adicionarNumSetor,
                    icon: const Icon(Icons.add_circle_outline),
                    tooltip: 'Incluir número',
                  ),
                ],
              ),
              if (_numDocSetor.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: [
                      for (var i = 0; i < _numDocSetor.length; i++)
                        InputChip(
                          label: Text(_numDocSetor[i], style: const TextStyle(fontSize: 11)),
                          onDeleted: () => setState(() => _numDocSetor = List<String>.from(_numDocSetor)..removeAt(i)),
                        ),
                    ],
                  ),
                ),
              InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Conclusão da liminar (nesta pasta)',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<bool?>(
                    isExpanded: true,
                    value: _liminarConcluida,
                    hint: const Text('Selecione'),
                    items: const [
                      DropdownMenuItem<bool?>(
                        value: null,
                        child: Text('Não atualizar conclusão neste envio'),
                      ),
                      DropdownMenuItem<bool?>(
                        value: true,
                        child: Text('Liminar concluída nesta pasta'),
                      ),
                      DropdownMenuItem<bool?>(
                        value: false,
                        child: Text('Ainda não cumprida integralmente'),
                      ),
                    ],
                    onChanged: (v) => setState(() => _liminarConcluida = v),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Acompanhamento do paciente (parecer)',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String?>(
                    isExpanded: true,
                    value: _acompanhamentoPaciente,
                    hint: const Text('Selecione'),
                    items: const [
                      DropdownMenuItem<String?>(
                        value: null,
                        child: Text('Não informar neste envio'),
                      ),
                      DropdownMenuItem<String?>(
                        value: 'alta',
                        child: Text('Alta hospitalar'),
                      ),
                      DropdownMenuItem<String?>(
                        value: 'obito',
                        child: Text('Óbito'),
                      ),
                    ],
                    onChanged: (v) => setState(() => _acompanhamentoPaciente = v),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _cObsSetor,
                decoration: const InputDecoration(
                  labelText: 'Observação',
                  border: OutlineInputBorder(),
                ),
                maxLines: 2,
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _cDetalheSetor,
                decoration: const InputDecoration(
                  labelText: 'Parecer / resposta ao assessor',
                  border: OutlineInputBorder(),
                ),
                maxLines: 3,
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton.icon(
                  onPressed: () => _enviar('setor'),
                  icon: const Icon(Icons.south_west, size: 18),
                  label: const Text('Enviar ao assessor'),
                ),
              ),
            ],
            if (!_ehAssessor && !_ehResp)
              Text(
                'Sem papel de assessor da pasta ou responsável do setor nesta competência.',
                style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
              ),
            if (log.isNotEmpty) ...[
              const Divider(height: 28),
              const Text('Histórico nesta pasta', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
              const SizedBox(height: 8),
              ...log.map(
                (e) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: e.papel == 'setor'
                          ? const Color(0xFFEDE9FE)
                          : SisLiminarTheme.primaryBlue.withValues(alpha: 0.07),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: SisLiminarTheme.outline),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                e.papel == 'setor' ? Icons.badge_outlined : Icons.person_outline,
                                size: 16,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                e.papel == 'setor' ? 'Setor' : 'Assessor',
                                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                              ),
                              const Spacer(),
                              Text(
                                df.format(e.quando.toLocal()),
                                style: TextStyle(fontSize: 10, color: Colors.grey.shade700),
                              ),
                            ],
                          ),
                          Text(e.usuarioNome, style: TextStyle(fontSize: 11, color: Colors.grey.shade700)),
                          const SizedBox(height: 6),
                          ..._blocosHistorico(e),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

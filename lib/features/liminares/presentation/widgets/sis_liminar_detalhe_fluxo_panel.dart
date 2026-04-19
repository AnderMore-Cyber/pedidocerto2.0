import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../modules/usuarios/models/usuario_model.dart';
import '../../data/liminares_repository.dart';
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
                'Em cada pasta, registre a trilha administrativa e o fluxo operacional (SAF, vaga SUS ou rede privada). '
                'Mensagens entre equipes ficam na aba «Comunicação».',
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

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Fluxo operacional',
              style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            if (pastaComFluxoOperacionalSaf(t.pasta))
              Text(
                'SAF: estoque → fornecer → certidão → SPA → monitoramento.',
                style: TextStyle(fontSize: 11, height: 1.35, color: Colors.grey.shade800),
              )
            else
              Text(
                'Vaga SUS ou trâmite privado (cotação → empenho → depósito), certidão, SPA, alta/óbito, informar assessor e manifestação parcial.',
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
              const SizedBox(height: 8),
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
                    'Manifestação parcial: ${t.manifestacaoCumprimentoParcialSetor}',
                    style: TextStyle(fontSize: 11, height: 1.35, color: Colors.grey.shade800),
                  ),
                ),
              ..._tilesDatasOperacionais(t, df),
              const SizedBox(height: 8),
              if (!podeEditar)
                Text(
                  'Selecione o setor no rodapé ou vincule-se como assessor da pasta no cadastro de setores.',
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
                ),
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

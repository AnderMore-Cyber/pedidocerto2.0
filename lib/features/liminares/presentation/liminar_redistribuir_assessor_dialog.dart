import 'package:flutter/material.dart';

import '../../../modules/usuarios/models/usuario_model.dart';
import '../../../modules/usuarios/repositories/usuario_repository.dart';
import '../data/liminares_repository.dart';
import '../domain/liminar_assessoramento_pastas.dart';
import '../domain/liminar_busca_normalizar.dart';
import '../domain/liminar_models.dart';
import 'sis_liminar_theme.dart';

Future<void> showLiminarRedistribuirAssessorDialog({
  required BuildContext context,
  required LiminaresRepository repo,
  required Liminar liminar,
  UsuarioModel? usuarioLogado,
  required VoidCallback onConcluido,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => _RedistribuirBody(
      repo: repo,
      liminar: liminar,
      usuarioLogado: usuarioLogado,
      onConcluido: () {
        Navigator.pop(ctx);
        onConcluido();
      },
    ),
  );
}

class _RedistribuirBody extends StatefulWidget {
  const _RedistribuirBody({
    required this.repo,
    required this.liminar,
    required this.onConcluido,
    this.usuarioLogado,
  });

  final LiminaresRepository repo;
  final Liminar liminar;
  final UsuarioModel? usuarioLogado;
  final VoidCallback onConcluido;

  @override
  State<_RedistribuirBody> createState() => _RedistribuirBodyState();
}

class _RedistribuirBodyState extends State<_RedistribuirBody> {
  bool _carregando = true;
  String? _erro;
  List<UsuarioModel> _assessores = [];
  /// Vazio = liminar sem pastas (fluxo legado): lista ampla. Preenchido = restrito a essas pastas.
  String _rotuloCompetencias = '';
  String? _avisoRecortePastas;
  final _filtro = TextEditingController();
  final _obs = TextEditingController();
  String? _escolhidoId;
  bool _salvando = false;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  @override
  void dispose() {
    _filtro.dispose();
    _obs.dispose();
    super.dispose();
  }

  Future<void> _bootstrap() async {
    try {
      final setores = await widget.repo.listarSetoresLiminar(apenasAtivos: true);
      final todos = await UsuarioRepository().getUsuarios();
      if (!mounted) return;
      final base = todos
          .where((u) => u.podeSerAssessorLiminares)
          .where((u) => (u.id ?? '').trim().isNotEmpty)
          .toList();
      final numsPastas =
          numerosPastasCitadasLiminar(widget.liminar);
      final idsPorPasta = usuarioIdsAssessoresDesignadosNasPastasDaLiminar(
        liminar: widget.liminar,
        setores: setores,
      );
      final rotulo = rotuloPastasCitadasLiminarParaUi(widget.liminar);

      List<UsuarioModel> filtrados;
      String? aviso;
      if (numsPastas.isEmpty) {
        filtrados = List<UsuarioModel>.from(base)
          ..sort((a, b) => a.nome.compareTo(b.nome));
      } else if (idsPorPasta.isEmpty) {
        filtrados = [];
        aviso =
            'Esta liminar cita $rotulo, mas não há assessores designados a essa(s) pasta(s) '
            'em Configurações · Setores. Inclua os vínculos na pasta correspondente (SAF, ATCRUE, etc.) '
            'para listar apenas os assessores autorizados nessa competência.';
      } else {
        filtrados = base
            .where((u) => idsPorPasta.contains(u.id!.trim()))
            .toList()
          ..sort((a, b) => a.nome.compareTo(b.nome));
      }

      if (numsPastas.isNotEmpty &&
          idsPorPasta.isNotEmpty &&
          filtrados.isEmpty &&
          aviso == null) {
        aviso =
            'Os assessores cadastrados na(s) pasta(s) não correspondem a usuários ativos com permissão '
            'de assessor no sistema. Revise UUIDs em Setores ou o cadastro em Usuários.';
      }

      setState(() {
        _assessores = filtrados;
        _rotuloCompetencias = rotulo;
        _avisoRecortePastas = aviso;
        _carregando = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _erro = '$e';
          _carregando = false;
        });
      }
    }
  }

  bool _combinaFiltro(UsuarioModel u) {
    final q = _filtro.text.trim();
    if (q.isEmpty) return true;
    return liminarFraseContemTokensBusca(
      [
        u.nome,
        if (u.email != null && u.email!.isNotEmpty) u.email!,
        if (u.cargo != null && u.cargo!.isNotEmpty) u.cargo!,
        u.id ?? '',
      ].join(' '),
      q,
    );
  }

  Future<void> _salvar() async {
    final id = _escolhidoId?.trim();
    if (id == null || id.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Selecione o assessor jurídico de destino.')),
      );
      return;
    }
    UsuarioModel? u;
    for (final x in _assessores) {
      if (x.id == id) {
        u = x;
        break;
      }
    }
    if (u == null) return;
    final nome = u.nome.trim();
    if (nome.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Usuário sem nome válido.')),
      );
      return;
    }
    setState(() => _salvando = true);
    try {
      await widget.repo.redistribuirAssessorJuridicoLiminar(
        liminarId: widget.liminar.id,
        novoAssessorId: id,
        novoAssessorNome: nome,
        operadorNome: widget.usuarioLogado?.nome.trim().isNotEmpty == true
            ? widget.usuarioLogado!.nome.trim()
            : 'Usuário',
        operadorMatricula: widget.usuarioLogado?.matricula?.trim(),
        observacao: _obs.text.trim().isEmpty ? null : _obs.text.trim(),
      );
      if (!mounted) return;
      widget.onConcluido();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e')),
        );
      }
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final vis = _assessores.where(_combinaFiltro).toList();
    final l = widget.liminar;
    final atualRotulo = l.assessorJuridicoNome.trim().isEmpty
        ? (l.assessorJuridicoId.trim().isEmpty
            ? '—'
            : 'ID ${l.assessorJuridicoId.trim()}')
        : l.assessorJuridicoNome.trim();
    final semAssessor = l.assessorJuridicoId.trim().isEmpty &&
        l.assessorJuridicoNome.trim().isEmpty;

    return AlertDialog(
      title: Text(semAssessor
          ? 'Designar assessor jurídico'
          : 'Redistribuir assessor jurídico'),
      content: SizedBox(
        width: 480,
        height: 420,
        child: _carregando
            ? const Center(child: CircularProgressIndicator())
            : _erro != null
                ? Text(_erro!, style: TextStyle(color: theme.colorScheme.error))
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Processo: ${l.processoJudicial.trim().isEmpty ? '—' : l.processoJudicial.trim()}',
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Assessor atual: $atualRotulo',
                        style: theme.textTheme.bodySmall,
                      ),
                      if (_rotuloCompetencias.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          'Assessores desta competência: $_rotuloCompetencias '
                          '(lista restrita aos designados na pasta em Configurações · Setores).',
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.35,
                            color: Colors.blueGrey.shade800,
                          ),
                        ),
                      ],
                      if (_avisoRecortePastas != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          _avisoRecortePastas!,
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.35,
                            color: theme.colorScheme.error,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      Text(
                        'A alteração fica registrada no histórico da liminar (trâmite interno).',
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade800),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _filtro,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          labelText: 'Buscar assessor',
                          prefixIcon: Icon(Icons.search),
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Expanded(
                        child: Scrollbar(
                          child: ListView.builder(
                            itemCount: vis.length,
                            itemBuilder: (ctx, i) {
                              final u = vis[i];
                              final uid = u.id!.trim();
                              final sel = _escolhidoId == uid;
                              return ListTile(
                                dense: true,
                                selected: sel,
                                onTap: _salvando
                                    ? null
                                    : () => setState(() => _escolhidoId = uid),
                                leading: Icon(
                                  sel
                                      ? Icons.radio_button_checked
                                      : Icons.radio_button_off,
                                  color: sel
                                      ? SisLiminarTheme.primaryBlue
                                      : theme.hintColor,
                                ),
                                title: Text(
                                  u.nome,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: u.email != null &&
                                        u.email!.trim().isNotEmpty
                                    ? Text(
                                        u.email!,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      )
                                    : null,
                              );
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _obs,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Observação (opcional)',
                          hintText: 'Ex.: substituição, férias, redistribuição interna',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ],
                  ),
      ),
      actions: [
        TextButton(
          onPressed: _salvando ? null : () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: SisLiminarTheme.primaryBlue,
          ),
          onPressed:
              (_carregando || _erro != null || _salvando) ? null : _salvar,
          child: _salvando
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('Confirmar'),
        ),
      ],
    );
  }
}

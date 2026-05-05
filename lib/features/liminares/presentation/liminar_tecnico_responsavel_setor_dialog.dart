import 'package:flutter/material.dart';

import '../../../modules/sistema/modulo_sistema.dart';
import '../../../modules/usuarios/models/usuario_model.dart';
import '../../../modules/usuarios/repositories/usuario_repository.dart';
import '../data/liminares_repository.dart';
import '../domain/liminar_assessoramento_pastas.dart';
import '../domain/liminar_busca_normalizar.dart';
import '../domain/liminar_models.dart';
import 'sis_liminar_theme.dart';

Future<void> showLiminarTecnicoResponsavelSetorDialog({
  required BuildContext context,
  required LiminaresRepository repo,
  required Liminar liminar,
  UsuarioModel? usuarioLogado,
  required VoidCallback onConcluido,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => _TecnicoBody(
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

class _TecnicoBody extends StatefulWidget {
  const _TecnicoBody({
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
  State<_TecnicoBody> createState() => _TecnicoBodyState();
}

class _TecnicoBodyState extends State<_TecnicoBody> {
  bool _carregando = true;
  String? _erro;
  List<UsuarioModel> _tecnicos = [];
  String _rotuloSetor = '';
  String? _avisoLista;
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
          .where((u) =>
              u.cadastroAprovadoNoSistema &&
              !u.isAcessoDesativado &&
              (u.id ?? '').trim().isNotEmpty &&
              u.temAcessoModulo(ModuloSistema.juridicaSes))
          .toList();

      final numsPastas = numerosPastasCitadasLiminar(widget.liminar);
      final rotuloPastas = rotuloPastasCitadasLiminarParaUi(widget.liminar);

      List<UsuarioModel> filtrados;
      String? aviso;
      String rotulo = '';

      if (numsPastas.isNotEmpty) {
        final idsRespPasta =
            usuarioIdsResponsaveisSetorNasPastasCitadasDaLiminar(
          liminar: widget.liminar,
          setores: setores,
        );
        rotulo = rotuloPastas.isNotEmpty
            ? 'Pastas citadas: $rotuloPastas'
            : 'Pastas citadas na tramitação desta liminar';

        if (idsRespPasta.isNotEmpty) {
          filtrados = base
              .where((u) => idsRespPasta.contains(u.id!.trim()))
              .toList()
            ..sort((a, b) => a.nome.compareTo(b.nome));
          if (filtrados.isEmpty) {
            aviso =
                'Há responsáveis cadastrados nas pastas citadas em Configurações · Setores, '
                'mas nenhum corresponde a usuário ativo com acesso à Gestão Jurídica. '
                'Revise os vínculos ou o cadastro em Usuários.';
          }
        } else {
          filtrados = List<UsuarioModel>.from(base)
            ..sort((a, b) => a.nome.compareTo(b.nome));
          aviso =
              'As pastas citadas (${rotuloPastas.isNotEmpty ? rotuloPastas : numsPastas.join(", ")}) '
              'não têm responsáveis pelo setor em Configurações · Setores (pasta SAF, ATCRUE, etc.). '
              'Exibindo lista ampla; recomenda-se vincular responsáveis em cada pasta citada.';
        }
      } else {
        final setorRes = liminarSetorCompetenteResolvido(
          liminar: widget.liminar,
          setores: setores,
        );
        final idsResp = usuarioIdsResponsaveisSetorCompetenteLiminar(
          liminar: widget.liminar,
          setores: setores,
        );

        if (setorRes != null) {
          rotulo =
              '${setorRes.sigla.trim()} — ${setorRes.descricao.trim()}'.trim();
        }

        if (idsResp.isNotEmpty) {
          filtrados = base
              .where((u) => idsResp.contains(u.id!.trim()))
              .toList()
            ..sort((a, b) => a.nome.compareTo(b.nome));
          if (filtrados.isEmpty) {
            aviso =
                'O setor competente tem responsáveis cadastrados em Configurações · Setores, '
                'mas nenhum corresponde a usuário ativo com acesso à Gestão Jurídica. '
                'Revise os vínculos ou o cadastro em Usuários.';
          }
        } else {
          filtrados = List<UsuarioModel>.from(base)
            ..sort((a, b) => a.nome.compareTo(b.nome));
          if (setorRes != null) {
            aviso =
                'Não há responsáveis pelo setor (${setorRes.sigla}) cadastrados na pasta em Configurações · Setores. '
                'Exibindo todos os usuários com acesso à Gestão Jurídica; recomenda-se vincular responsáveis no setor para restringir a lista.';
          } else {
            aviso =
                'Esta liminar ainda não cita pastas na tramitação e o setor competente não foi resolvido (id ou sigla). '
                'Lista ampla: todos com acesso à Gestão Jurídica.';
          }
        }
      }

      setState(() {
        _tecnicos = filtrados;
        _rotuloSetor = rotulo;
        _avisoLista = aviso;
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
        const SnackBar(
            content: Text('Selecione o técnico responsável pelo setor.')),
      );
      return;
    }
    UsuarioModel? u;
    for (final x in _tecnicos) {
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
      await widget.repo.atualizarTecnicoResponsavelSetorLiminar(
        liminarId: widget.liminar.id,
        novoTecnicoId: id,
        novoTecnicoNome: nome,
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
    final vis = _tecnicos.where(_combinaFiltro).toList();
    final l = widget.liminar;
    final nomeTec = (l.tecnicoResponsavelNome ?? '').trim();
    final idTec = (l.tecnicoResponsavelId ?? '').trim();
    final vazio = nomeTec.isEmpty && idTec.isEmpty;
    final atualRotulo = nomeTec.isNotEmpty
        ? nomeTec
        : (idTec.isNotEmpty ? 'ID $idTec' : '—');
    final titulo =
        vazio ? 'Designar técnico responsável (setor)' : 'Trocar técnico responsável (setor)';

    return AlertDialog(
      title: Text(titulo),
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
                        'Responsável atual: $atualRotulo',
                        style: theme.textTheme.bodySmall,
                      ),
                      if (_rotuloSetor.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          _rotuloSetor.startsWith('Pastas citadas:')
                              ? _rotuloSetor
                              : 'Setor competente (referência): $_rotuloSetor',
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.35,
                            color: Colors.blueGrey.shade800,
                          ),
                        ),
                      ],
                      if (_avisoLista != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          _avisoLista!,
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
                        style:
                            TextStyle(fontSize: 12, color: Colors.grey.shade800),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _filtro,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          labelText: 'Buscar técnico / responsável',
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
                          hintText:
                              'Ex.: designação inicial, substituição, férias',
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

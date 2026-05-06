import 'package:flutter/material.dart';

import '../../modules/sistema/models/sistema_mensagem_global_historico_model.dart';
import '../../modules/sistema/repositories/sistema_mensagem_global_repository.dart';
import '../../modules/usuarios/models/usuario_model.dart';
import '../../modules/usuarios/repositories/usuario_repository.dart';
import '../../theme/pedido_certo_theme.dart';
import '../../widgets/constrained_content.dart';

/// Administradores: comunicado global ou direcionado + histórico de publicações.
class AdminMensagemGlobalScreen extends StatefulWidget {
  const AdminMensagemGlobalScreen({
    super.key,
    this.onBack,
    this.usuarioLogado,
  });

  final VoidCallback? onBack;
  /// Pode ser nulo em estados anômalos; publicar exige id e nome para o histórico.
  final UsuarioModel? usuarioLogado;

  @override
  State<AdminMensagemGlobalScreen> createState() =>
      _AdminMensagemGlobalScreenState();
}

class _AdminMensagemGlobalScreenState extends State<AdminMensagemGlobalScreen> {
  final _repo = SistemaMensagemGlobalRepository();
  final _usuarioRepo = UsuarioRepository();
  final _titulo = TextEditingController();
  final _corpo = TextEditingController();
  bool _ativo = false;
  bool _escopoTodos = true;
  final Set<String> _destinatariosIds = {};
  List<UsuarioModel> _usuariosCache = [];
  List<SistemaMensagemGlobalHistoricoModel> _historico = [];
  bool _carregando = true;
  bool _salvando = false;
  String? _erro;
  String? _ultimaAtualizacaoTxt;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  @override
  void dispose() {
    _titulo.dispose();
    _corpo.dispose();
    super.dispose();
  }

  Map<String, String> get _nomePorId {
    final m = <String, String>{};
    for (final u in _usuariosCache) {
      final id = u.id;
      if (id != null && id.isNotEmpty) m[id] = u.nome;
    }
    return m;
  }

  Future<void> _carregar() async {
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      final row = await _repo.buscarAtual();
      final histTask = _repo.listarHistorico(limit: 50);
      final usersTask = _usuarioRepo.getUsuarios();
      final historico = await histTask;
      final usuarios = await usersTask;
      if (!mounted) return;
      if (row == null) {
        setState(() {
          _carregando = false;
          _erro =
              'Registro não encontrado. Aplique a migration sistema_mensagem_global no Supabase.';
        });
        return;
      }
      _titulo.text = row.titulo?.trim() ?? '';
      _corpo.text = row.corpo;
      _ativo = row.ativo;
      _escopoTodos = row.escopoTodos;
      _destinatariosIds
        ..clear()
        ..addAll(row.destinatariosIds);
      _ultimaAtualizacaoTxt = _formatarData(row.updatedAt);
      _historico = historico;
      _usuariosCache = usuarios;
      setState(() => _carregando = false);
    } catch (e) {
      if (mounted) {
        setState(() {
          _carregando = false;
          _erro = e.toString();
        });
      }
    }
  }

  String _formatarData(DateTime d) {
    final l = d.toLocal();
    return '${l.day.toString().padLeft(2, '0')}/${l.month.toString().padLeft(2, '0')}/${l.year} '
        '${l.hour.toString().padLeft(2, '0')}:${l.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _abrirSelecaoDestinatarios() async {
    if (_usuariosCache.isEmpty) {
      try {
        _usuariosCache = await _usuarioRepo.getUsuarios();
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Não foi possível carregar a lista de usuários.'),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }
    }
    if (!mounted) return;
    final filtro = TextEditingController();
    var temp = Set<String>.from(_destinatariosIds);
    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setLocal) {
            final q = filtro.text.trim().toLowerCase();
            final lista = _usuariosCache.where((u) {
              final id = u.id;
              if (id == null || id.isEmpty) return false;
              if (q.isEmpty) return true;
              final nome = u.nome.toLowerCase();
              final mat = (u.matricula ?? '').toLowerCase();
              final mail = (u.email ?? '').toLowerCase();
              return nome.contains(q) || mat.contains(q) || mail.contains(q);
            }).toList()
              ..sort((a, b) => a.nome.compareTo(b.nome));

            return AlertDialog(
              title: const Text('Destinatários'),
              content: SizedBox(
                width: 420,
                height: 440,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: filtro,
                      decoration: const InputDecoration(
                        labelText: 'Filtrar por nome, matrícula ou e-mail',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      onChanged: (_) => setLocal(() {}),
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: ListView.builder(
                        itemCount: lista.length,
                        itemBuilder: (c, i) {
                          final u = lista[i];
                          final id = u.id!;
                          final checked = temp.contains(id);
                          return CheckboxListTile(
                            dense: true,
                            value: checked,
                            title: Text(u.nome),
                            subtitle: Text(
                              [
                                if ((u.matricula ?? '').isNotEmpty)
                                  'Mat. ${u.matricula}',
                                if ((u.email ?? '').isNotEmpty) u.email!,
                              ].join(' · '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            onChanged: (v) {
                              setLocal(() {
                                if (v == true) {
                                  temp.add(id);
                                } else {
                                  temp.remove(id);
                                }
                              });
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Cancelar'),
                ),
                FilledButton(
                  onPressed: () {
                    setState(() {
                      _destinatariosIds
                        ..clear()
                        ..addAll(temp);
                    });
                    Navigator.of(ctx).pop();
                  },
                  child: Text('OK (${temp.length})'),
                ),
              ],
            );
          },
        );
      },
    );
    filtro.dispose();
  }

  Future<void> _salvar() async {
    final u = widget.usuarioLogado;
    if (u == null) {
      setState(() => _erro = 'Usuário da sessão não disponível. Recarregue o app e tente de novo.');
      return;
    }
    final uid = u.id;
    if (uid == null || uid.isEmpty) {
      setState(() => _erro = 'Sua sessão não está vinculada a um id de usuário.');
      return;
    }
    if (_ativo && _corpo.text.trim().isEmpty) {
      setState(() => _erro = 'Para ativar o aviso, preencha o texto da mensagem.');
      return;
    }
    if (!_escopoTodos && _destinatariosIds.isEmpty) {
      setState(() {
        _erro =
            'Selecione pelo menos um destinatário ou volte para «Todos os usuários».';
      });
      return;
    }
    setState(() {
      _salvando = true;
      _erro = null;
    });
    try {
      final salvo = await _repo.salvar(
        titulo: _titulo.text.trim().isEmpty ? null : _titulo.text.trim(),
        corpo: _corpo.text,
        ativo: _ativo,
        escopo: _escopoTodos ? 'todos' : 'selecionados',
        destinatariosIds: _destinatariosIds.toList(growable: false),
        autorId: uid,
        autorNome: u.nome,
        autorMatricula: u.matricula,
      );
      final historico = await _repo.listarHistorico(limit: 50);
      if (!mounted) return;
      setState(() {
        _ultimaAtualizacaoTxt = _formatarData(salvo.updatedAt);
        _historico = historico;
        _salvando = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _escopoTodos
                ? 'Mensagem publicada para todos. Quem já dispensou uma versão anterior verá o aviso na próxima verificação.'
                : 'Mensagem publicada para ${_destinatariosIds.length} destinatário(s).',
          ),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          _salvando = false;
          _erro = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final nomes = _nomePorId;
    return Scaffold(
      backgroundColor: const Color(0xFFE8EEF4),
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: widget.onBack,
          tooltip: 'Voltar',
        ),
        title: const Text('Mensagem global'),
        backgroundColor: PedidoCertoTheme.white,
        foregroundColor: const Color(0xFF1F2937),
        elevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      body: _carregando
          ? const Center(child: CircularProgressIndicator())
          : ConstrainedContent(
              maxWidth: 720,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_erro != null) ...[
                      Material(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(12),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Text(_erro!,
                              style: const TextStyle(
                                  color: Colors.red, fontSize: 13)),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    Text(
                      'Exibido no centro da tela para quem estiver usando o sistema e na primeira tela após abrir o app. '
                      'Você pode enviar para todos ou apenas para usuários selecionados. '
                      'Cada nova publicação gera uma nova revisão (quem for público-alvo verá de novo até tocar em «Entendi»).',
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.45,
                        color: Colors.grey.shade800,
                      ),
                    ),
                    if (_ultimaAtualizacaoTxt != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Última revisão no servidor: $_ultimaAtualizacaoTxt',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Aviso ativo'),
                      subtitle: const Text(
                        'Desligue para ocultar o comunicado até você publicar de novo.',
                      ),
                      value: _ativo,
                      onChanged: _salvando
                          ? null
                          : (v) => setState(() => _ativo = v),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Público-alvo',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                    ),
                    const SizedBox(height: 8),
                    SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment<bool>(
                          value: true,
                          label: Text('Todos'),
                          icon: Icon(Icons.public_outlined, size: 18),
                        ),
                        ButtonSegment<bool>(
                          value: false,
                          label: Text('Selecionados'),
                          icon: Icon(Icons.person_search_outlined, size: 18),
                        ),
                      ],
                      selected: {_escopoTodos},
                      onSelectionChanged: _salvando
                          ? null
                          : (s) {
                              setState(() {
                                _escopoTodos = s.first;
                                if (_escopoTodos) _destinatariosIds.clear();
                              });
                            },
                    ),
                    if (!_escopoTodos) ...[
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: _salvando ? null : _abrirSelecaoDestinatarios,
                        icon: const Icon(Icons.group_add_outlined),
                        label: Text(
                          _destinatariosIds.isEmpty
                              ? 'Escolher destinatários'
                              : '${_destinatariosIds.length} selecionado(s)',
                        ),
                      ),
                      if (_destinatariosIds.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: _destinatariosIds.map((id) {
                            final nome = nomes[id] ?? id.substring(0, 8);
                            return InputChip(
                              label: Text(
                                nome,
                                overflow: TextOverflow.ellipsis,
                              ),
                              onDeleted: _salvando
                                  ? null
                                  : () =>
                                      setState(() => _destinatariosIds.remove(id)),
                            );
                          }).toList(),
                        ),
                      ],
                    ],
                    const SizedBox(height: 16),
                    TextField(
                      controller: _titulo,
                      enabled: !_salvando,
                      decoration: const InputDecoration(
                        labelText: 'Título (opcional)',
                        border: OutlineInputBorder(),
                        hintText: 'Ex.: Atualização do sistema',
                      ),
                      textCapitalization: TextCapitalization.sentences,
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _corpo,
                      enabled: !_salvando,
                      decoration: const InputDecoration(
                        labelText: 'Mensagem',
                        alignLabelWithHint: true,
                        border: OutlineInputBorder(),
                        hintText:
                            'Ex.: Publicamos uma nova versão. Na web, recarregue com Ctrl+F5 após o deploy.',
                      ),
                      minLines: 6,
                      maxLines: 14,
                      textCapitalization: TextCapitalization.sentences,
                    ),
                    const SizedBox(height: 24),
                    FilledButton.icon(
                      onPressed: _salvando ? null : _salvar,
                      icon: _salvando
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.publish_outlined),
                      label: Text(_salvando ? 'Salvando…' : 'Publicar'),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                            vertical: 14, horizontal: 20),
                      ),
                    ),
                    const SizedBox(height: 32),
                    Text(
                      'Histórico de publicações',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Nome, matrícula, data/hora e texto publicado (inclui avisos desativados).',
                      style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
                    ),
                    const SizedBox(height: 12),
                    if (_historico.isEmpty)
                      Text(
                        'Nenhum registro ainda.',
                        style: TextStyle(color: Colors.grey.shade600),
                      )
                    else
                      ..._historico.map((h) {
                        final alvo = h.escopoTodos
                            ? 'Todos'
                            : '${h.destinatariosIds.length} destinatário(s)';
                        return Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        h.autorNome,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      _formatarData(h.criadoEm),
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey.shade600,
                                      ),
                                    ),
                                  ],
                                ),
                                if ((h.autorMatricula ?? '').isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    'Mat. ${h.autorMatricula}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey.shade700,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 6),
                                Text(
                                  'Alvo: $alvo · '
                                  '${h.ativo ? 'Ativo' : 'Inativo'}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey.shade700,
                                  ),
                                ),
                                if ((h.titulo ?? '').trim().isNotEmpty) ...[
                                  const SizedBox(height: 8),
                                  Text(
                                    h.titulo!.trim(),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 6),
                                Text(
                                  h.corpo.trim(),
                                  maxLines: 6,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(height: 1.35),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                  ],
                ),
              ),
            ),
    );
  }
}

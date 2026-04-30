import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../modules/usuarios/models/usuario_model.dart';
import '../../data/sis_liminar_suporte_chat_repository.dart';
import '../../domain/sis_liminar_suporte_mensagem.dart';
import '../sis_liminar_theme.dart';

/// Tela de chat de suporte (texto): histórico com nome, matrícula, data/hora e pesquisa avançada.
class SisLiminarSuporteChatPage extends StatefulWidget {
  const SisLiminarSuporteChatPage({
    super.key,
    required this.repo,
    required this.usuarioLogado,
  });

  final SisLiminarSuporteChatRepository repo;
  final UsuarioModel? usuarioLogado;

  @override
  State<SisLiminarSuporteChatPage> createState() =>
      _SisLiminarSuporteChatPageState();
}

class _SisLiminarSuporteChatPageState extends State<SisLiminarSuporteChatPage> {
  final _ctrlMensagem = TextEditingController();
  final _ctrlFiltroTexto = TextEditingController();
  final _ctrlFiltroNome = TextEditingController();
  final _ctrlFiltroMatricula = TextEditingController();
  bool _filtroApenasAdmin = false;
  DateTime? _filtroDesde;
  DateTime? _filtroAte;
  bool _enviando = false;
  bool _buscaExpandida = true;

  @override
  void initState() {
    super.initState();
    widget.repo.addListener(_onRepo);
  }

  @override
  void dispose() {
    widget.repo.removeListener(_onRepo);
    _ctrlMensagem.dispose();
    _ctrlFiltroTexto.dispose();
    _ctrlFiltroNome.dispose();
    _ctrlFiltroMatricula.dispose();
    super.dispose();
  }

  void _onRepo() {
    if (mounted) setState(() {});
  }

  SisLiminarSuporteFiltroAvancado? _montarFiltro() {
    final t = _ctrlFiltroTexto.text.trim();
    final n = _ctrlFiltroNome.text.trim();
    final m = _ctrlFiltroMatricula.text.trim();
    final f = SisLiminarSuporteFiltroAvancado(
      textoContem: t.isEmpty ? null : t,
      autorNomeContem: n.isEmpty ? null : n,
      matriculaContem: m.isEmpty ? null : m,
      desde: _filtroDesde,
      ate: _filtroAte,
      apenasMensagensAdmin: _filtroApenasAdmin ? true : null,
    );
    return f.temAlgum ? f : null;
  }

  Future<void> _enviar() async {
    final u = widget.usuarioLogado;
    if (u == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sessão sem usuário: não é possível enviar.')),
      );
      return;
    }
    setState(() => _enviando = true);
    try {
      await widget.repo.enviarTexto(_ctrlMensagem.text, usuario: u);
      if (mounted) _ctrlMensagem.clear();
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  Future<void> _pickData({required bool fim}) async {
    final initial =
        fim ? (_filtroAte ?? DateTime.now()) : (_filtroDesde ?? DateTime.now());
    final d = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (d != null) {
      setState(() {
        if (fim) {
          _filtroAte = d;
        } else {
          _filtroDesde = d;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final df = DateFormat('dd/MM/yyyy', 'pt_BR');
    final dh = DateFormat('dd/MM/yyyy HH:mm', 'pt_BR');
    final lista = widget.repo.listarFiltrado(filtro: _montarFiltro());
    final podeEnviar = widget.usuarioLogado != null;

    Widget chipData(String rotulo, DateTime? v, VoidCallback onPick, VoidCallback onClear) {
      return InputChip(
        label: Text(v == null ? rotulo : df.format(v)),
        onPressed: onPick,
        onDeleted: v == null ? null : onClear,
      );
    }

    return Scaffold(
      backgroundColor: SisLiminarTheme.pageBg,
      appBar: AppBar(
        title: const Text('Suporte ao SisLiminar'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        elevation: 0,
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Material(
            color: Colors.white,
            elevation: 0,
            child: Theme(
              data: theme.copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                initiallyExpanded: _buscaExpandida,
                onExpansionChanged: (x) => setState(() => _buscaExpandida = x),
                tilePadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                title: Row(
                  children: [
                    Icon(Icons.manage_search, color: theme.colorScheme.primary, size: 22),
                    const SizedBox(width: 8),
                    Text(
                      'Pesquisa avançada',
                      style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
                subtitle: Text(
                  'Os campos abaixo só filtram o histórico. Ao enviar, nome e matrícula vêm sempre do seu login.',
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor),
                ),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          controller: _ctrlFiltroTexto,
                          decoration: const InputDecoration(
                            labelText: 'Texto da mensagem contém',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          onSubmitted: (_) => setState(() {}),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _ctrlFiltroNome,
                          decoration: const InputDecoration(
                            labelText: 'Nome do autor contém',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          onSubmitted: (_) => setState(() {}),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _ctrlFiltroMatricula,
                          decoration: const InputDecoration(
                            labelText: 'Matrícula contém',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          onSubmitted: (_) => setState(() {}),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            chipData(
                              'Data inicial',
                              _filtroDesde,
                              () => _pickData(fim: false),
                              () => setState(() => _filtroDesde = null),
                            ),
                            chipData(
                              'Data final',
                              _filtroAte,
                              () => _pickData(fim: true),
                              () => setState(() => _filtroAte = null),
                            ),
                            FilterChip(
                              label: const Text('Só respostas admin / suporte'),
                              selected: _filtroApenasAdmin,
                              onSelected: (v) => setState(() => _filtroApenasAdmin = v),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            FilledButton.icon(
                              onPressed: () => setState(() {}),
                              icon: const Icon(Icons.search, size: 20),
                              label: const Text('Aplicar filtros'),
                            ),
                            const SizedBox(width: 8),
                            OutlinedButton(
                              onPressed: () {
                                setState(() {
                                  _ctrlFiltroTexto.clear();
                                  _ctrlFiltroNome.clear();
                                  _ctrlFiltroMatricula.clear();
                                  _filtroDesde = null;
                                  _filtroAte = null;
                                  _filtroApenasAdmin = false;
                                });
                              },
                              child: const Text('Limpar'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: Text(
              '${lista.length} mensagem(ns) · ordem da mais recente',
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Expanded(
            child: lista.isEmpty
                ? Center(
                    child: Text(
                      'Nenhuma mensagem neste filtro.\nEnvie uma dúvida abaixo ou ajuste a pesquisa.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey.shade700, height: 1.4),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    itemCount: lista.length,
                    itemBuilder: (ctx, i) {
                      final m = lista[i];
                      return _cartaoMensagem(theme, dh, m);
                    },
                  ),
          ),
          Material(
            color: Colors.white,
            elevation: 6,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (widget.usuarioLogado != null) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainerHighest
                              .withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: theme.colorScheme.outlineVariant
                                .withValues(alpha: 0.85),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Remetente (automático ao enviar)',
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              widget.usuarioLogado!.nome.trim().isEmpty
                                  ? '—'
                                  : widget.usuarioLogado!.nome.trim(),
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              widget.usuarioLogado!.matricula != null &&
                                      widget.usuarioLogado!.matricula!
                                          .trim()
                                          .isNotEmpty
                                  ? 'Matrícula: ${widget.usuarioLogado!.matricula!.trim()}'
                                  : 'Matrícula: — (complete no cadastro se necessário)',
                              style: theme.textTheme.labelMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                    ] else
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          'Sem sessão de usuário identificada — não é possível registrar remetente automático.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.error,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _ctrlMensagem,
                            minLines: 1,
                            maxLines: 5,
                            enabled: podeEnviar && !_enviando,
                            decoration: InputDecoration(
                              labelText: podeEnviar
                                  ? 'Escreva sua mensagem (apenas texto)'
                                  : 'Entre no sistema para enviar',
                              border: const OutlineInputBorder(),
                              isDense: true,
                            ),
                            onSubmitted: (_) => _enviar(),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: SisLiminarTheme.primaryBlue,
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                          ),
                          onPressed: (!podeEnviar || _enviando) ? null : _enviar,
                          child: _enviando
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                )
                              : const Icon(Icons.send_rounded),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _cartaoMensagem(
    ThemeData theme,
    DateFormat dh,
    SisLiminarSuporteMensagem m,
  ) {
    final fundo = m.ehRespostaAdministrador
        ? theme.colorScheme.primaryContainer.withValues(alpha: 0.35)
        : theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.6);
    final borda = m.ehRespostaAdministrador
        ? theme.colorScheme.primary.withValues(alpha: 0.45)
        : theme.colorScheme.outlineVariant;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      color: fundo,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: borda),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        m.autorNome,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w900,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        m.autorMatricula != null && m.autorMatricula!.isNotEmpty
                            ? 'Matrícula: ${m.autorMatricula}'
                            : 'Matrícula: —',
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                if (m.ehRespostaAdministrador)
                  Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: Chip(
                      label: const Text('Suporte / Admin', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800)),
                      visualDensity: VisualDensity.compact,
                      backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.15),
                      padding: EdgeInsets.zero,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              dh.format(m.criadoEm.toLocal()),
              style: theme.textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: theme.colorScheme.tertiary,
              ),
            ),
            const SizedBox(height: 8),
            SelectableText(
              m.texto,
              style: theme.textTheme.bodyMedium?.copyWith(height: 1.45),
            ),
          ],
        ),
      ),
    );
  }
}

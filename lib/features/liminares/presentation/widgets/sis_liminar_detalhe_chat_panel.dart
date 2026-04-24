import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../modules/usuarios/models/usuario_model.dart';
import '../../data/liminares_repository.dart';
import '../../domain/liminar_chat_interno.dart';
import '../../domain/liminar_fluxo_dtos.dart';
import '../../domain/liminar_models.dart';
import '../sis_liminar_theme.dart';

/// Chat interno da liminar (persistido na própria ficha).
class SisLiminarDetalheChatPanel extends StatefulWidget {
  const SisLiminarDetalheChatPanel({
    super.key,
    required this.liminar,
    required this.repo,
    required this.onSent,
    this.usuarioLogado,
    this.meuSetorCompetenteId,
    this.somenteLeitura = false,
  });

  final Liminar liminar;
  final LiminaresRepository repo;
  final VoidCallback onSent;
  final UsuarioModel? usuarioLogado;
  final String? meuSetorCompetenteId;
  final bool somenteLeitura;

  @override
  State<SisLiminarDetalheChatPanel> createState() => _SisLiminarDetalheChatPanelState();
}

class _SisLiminarDetalheChatPanelState extends State<SisLiminarDetalheChatPanel> {
  final _texto = TextEditingController();
  LiminarChatContextoEnvio? _ctxSel;

  @override
  void dispose() {
    _texto.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final df = DateFormat('dd/MM/yyyy HH:mm:ss', 'pt_BR');
    final msgs = List<LiminarMensagemChatInterno>.from(widget.liminar.chatInterno)
      ..sort((a, b) => a.quando.compareTo(b.quando));

    return FutureBuilder<List<LiminarSetor>>(
      future: widget.repo.listarSetoresLiminar(apenasAtivos: true),
      builder: (context, snap) {
        final setores = snap.data ?? const <LiminarSetor>[];
        final opcoes = listarContextosChatInternoPermitidos(
          setores: setores,
          usuarioId: widget.usuarioLogado?.id,
          meuSetorCompetenteId: widget.meuSetorCompetenteId,
          isAdministradorSistema: widget.usuarioLogado?.isAdministrador == true,
          numerosPastasLiminar: widget.liminar.fluxoPastas
              .map((t) => t.pasta.numero)
              .toList(),
        );
        final curCtx = _ctxSel ?? (opcoes.isNotEmpty ? opcoes.first : null);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Card(
                elevation: 0,
                color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Comunicação interna',
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Mensagens com autor, data/hora, pasta e papel. '
                        'O trâmite formal (assessor ↔ setor) e o histórico de ações ficam nas abas de fluxo e histórico.',
                        style: theme.textTheme.bodySmall?.copyWith(height: 1.35),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Expanded(
              child: msgs.isEmpty
                  ? Center(
                      child: Text(
                        'Nenhuma mensagem ainda.',
                        style: TextStyle(color: Colors.grey.shade600),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: msgs.length,
                      itemBuilder: (context, i) {
                        final m = msgs[i];
                        return Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 18,
                                      backgroundColor: SisLiminarTheme.sidebarActive.withValues(alpha: 0.25),
                                      child: Text(
                                        m.usuarioNome.isNotEmpty ? m.usuarioNome[0].toUpperCase() : '?',
                                        style: const TextStyle(fontWeight: FontWeight.w800),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            m.usuarioNome,
                                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                                          ),
                                          Text(
                                            'Mat. ${m.usuarioMatricula.isEmpty ? '—' : m.usuarioMatricula} · ${m.papel.labelPt} · ${m.pastaLegenda}',
                                            style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Text(
                                      df.format(m.quando.toLocal()),
                                      style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                SelectableText(m.texto, style: const TextStyle(fontSize: 13, height: 1.4)),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
            Material(
              elevation: 8,
              color: theme.colorScheme.surface,
              child: Padding(
                padding: EdgeInsets.fromLTRB(16, 10, 16, 10 + MediaQuery.paddingOf(context).bottom),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (widget.somenteLeitura)
                      Text(
                        'Modo somente leitura — o chat pode ser consultado, mas não é possível enviar mensagens.',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.blueGrey.shade800,
                          fontWeight: FontWeight.w600,
                        ),
                      )
                    else if (opcoes.isEmpty)
                      Text(
                        'Para enviar mensagens, selecione seu setor no rodapé ou cadastre seu usuário como assessor '
                        'da pasta / responsável do setor em «Setores».',
                        style: TextStyle(fontSize: 12, color: Colors.orange.shade900),
                      )
                    else ...[
                      Text('Enviar como', style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final o in opcoes)
                            ChoiceChip(
                              label: Text('${o.rotuloCurto} · ${o.papel.labelPt}', style: const TextStyle(fontSize: 11)),
                              selected: curCtx != null &&
                                  curCtx.pastaNumero == o.pastaNumero &&
                                  curCtx.papel == o.papel,
                              onSelected: (_) => setState(() => _ctxSel = o),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _texto,
                              minLines: 1,
                              maxLines: 4,
                              decoration: const InputDecoration(
                                labelText: 'Mensagem',
                                border: OutlineInputBorder(),
                                alignLabelWithHint: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: SisLiminarTheme.sidebarBg,
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                            ),
                            onPressed: curCtx == null ? null : () => _enviar(context, curCtx),
                            icon: const Icon(Icons.send_rounded, size: 20),
                            label: const Text('Enviar'),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _enviar(BuildContext context, LiminarChatContextoEnvio ctx) async {
    final tx = _texto.text.trim();
    if (tx.isEmpty) return;
    final nome = widget.usuarioLogado?.nome.trim().isNotEmpty == true
        ? widget.usuarioLogado!.nome.trim()
        : 'Usuário';
    final mat = widget.usuarioLogado?.matricula?.trim().isNotEmpty == true
        ? widget.usuarioLogado!.matricula!.trim()
        : '—';
    try {
      await widget.repo.enviarMensagemChatInternoLiminar(
        EnviarMensagemChatInternoLiminarDto(
          liminarId: widget.liminar.id,
          texto: tx,
          usuarioNome: nome,
          usuarioMatricula: mat,
          pastaNumero: ctx.pastaNumero,
          papel: ctx.papel,
        ),
      );
      _texto.clear();
      if (context.mounted) {
        widget.onSent();
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Mensagem registrada.')));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }
}

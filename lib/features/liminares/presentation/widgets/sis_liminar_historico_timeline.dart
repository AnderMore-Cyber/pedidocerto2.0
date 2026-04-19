import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../domain/liminar_models.dart';
import '../sis_liminar_theme.dart';

String _tituloAmigavel(HistoricoAlteracaoLiminar h) {
  final c = h.campo;
  if (c == 'cadastro') return 'Cadastro inicial';
  if (c == 'cadastro.edicao') return 'Edição de cadastro';
  if (c == 'cumprimento') return 'Cumprimento protocolado';
  if (c == 'chat.interno') return 'Mensagem no chat interno da pasta';
  if (c.startsWith('fluxo.envio_assessor')) return 'Envio ao assessor jurídico';
  if (c.startsWith('fluxo.comunicacao_pasta_')) {
    final m = RegExp(r'fluxo\.comunicacao_pasta_(\d+)').firstMatch(c);
    final n = m?.group(1) ?? '?';
    return 'Comunicação assessor ↔ setor · pasta $n';
  }
  if (c.startsWith('fluxo.operacional_pasta_')) {
    final m = RegExp(r'fluxo\.operacional_pasta_(\d+)').firstMatch(c);
    final n = m?.group(1) ?? '?';
    return 'Ação operacional · pasta $n';
  }
  if (c.startsWith('fluxo.encaminhamento')) return 'Encaminhamento ao setor competente';
  if (c.startsWith('fluxo.marcacao')) return 'Atualização pelo setor (marcador)';
  if (c.startsWith('fluxo.abertura_assessor')) return 'Abertura pelo assessor';
  if (c.startsWith('fluxo.abertura_setor')) return 'Abertura pelo setor competente';
  if (c.contains('setor_recebeu')) return 'Recebimento pelo setor na pasta';
  if (c.contains('assessor_leu')) return 'Leitura pelo assessor da pasta';
  return c;
}

String _categoriaChip(String campo) {
  if (campo == 'cadastro' || campo == 'cadastro.edicao' || campo == 'cumprimento') {
    return 'Cadastro / cumprimento';
  }
  if (campo.startsWith('chat.')) return 'Chat';
  if (campo.startsWith('fluxo.comunicacao')) return 'Comunicação';
  if (campo.startsWith('fluxo')) return 'Fluxo';
  return 'Registro';
}

bool _mostrarBlocoResumoValor(HistoricoAlteracaoLiminar h, bool temDetalhes) {
  if (h.valorNovo.trim().isEmpty) return false;
  if (temDetalhes && h.campo == 'cadastro') return false;
  if (temDetalhes && h.campo.startsWith('fluxo.comunicacao_pasta_')) return false;
  if (temDetalhes && h.campo == 'chat.interno') return false;
  if (temDetalhes && h.campo == 'cumprimento') return false;
  return true;
}

Color _corFaixa(String campo) {
  if (campo == 'cadastro' || campo == 'cadastro.edicao' || campo == 'cumprimento') {
    return SisLiminarTheme.primaryBlue;
  }
  if (campo.startsWith('chat.')) return const Color(0xFF00897B);
  if (campo.startsWith('fluxo.comunicacao')) return const Color(0xFF6A1B9A);
  if (campo.startsWith('fluxo')) return const Color(0xFF5C6BC0);
  return SisLiminarTheme.sidebarBg;
}

/// Linha do tempo do histórico da liminar (mais recente primeiro).
/// Layout em [Column] + [Expanded] + [ListView] para funcionar dentro de [SizedBox.expand] (web/desktop).
class SisLiminarHistoricoTimeline extends StatelessWidget {
  const SisLiminarHistoricoTimeline({super.key, required this.eventos});

  final List<HistoricoAlteracaoLiminar> eventos;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final df = DateFormat("dd/MM/yyyy 'às' HH:mm:ss", 'pt_BR');
    final narrow = MediaQuery.sizeOf(context).width < 520;

    return Material(
      color: SisLiminarTheme.pageBg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border(
                bottom: BorderSide(color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5)),
              ),
            ),
            child: Row(
              children: [
                Icon(Icons.manage_history_rounded, color: SisLiminarTheme.sidebarBg, size: 26),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Histórico de eventos',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: SisLiminarTheme.sidebarBg,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Mais recente primeiro · ${eventos.length} registro(s)',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: eventos.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.event_note_outlined, size: 48, color: Colors.grey.shade400),
                          const SizedBox(height: 12),
                          Text(
                            'Nenhuma alteração registrada',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Eventos de cadastro, fluxo e comunicação aparecerão aqui.',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                    physics: const ClampingScrollPhysics(),
                    itemCount: eventos.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, i) {
                      final h = eventos[i];
                      final cor = _corFaixa(h.campo);
                      final cat = _categoriaChip(h.campo);
                      final titulo = _tituloAmigavel(h);
                      final linhasDet = h.detalhes;
                      final temDet = linhasDet.isNotEmpty;
                      final mostrarResumo = _mostrarBlocoResumoValor(h, temDet);

                      return DecoratedBox(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: theme.colorScheme.outlineVariant.withValues(alpha: 0.4),
                          ),
                          boxShadow: SisLiminarTheme.cardShadow,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Container(
                              width: 4,
                              decoration: BoxDecoration(
                                color: cor,
                                borderRadius: const BorderRadius.horizontal(left: Radius.circular(11)),
                              ),
                            ),
                            Expanded(
                              child: Padding(
                                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 6,
                                        crossAxisAlignment: WrapCrossAlignment.center,
                                        children: [
                                          Chip(
                                            label: Text(
                                              cat,
                                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                                            ),
                                            padding: const EdgeInsets.symmetric(horizontal: 6),
                                            visualDensity: VisualDensity.compact,
                                            backgroundColor: cor.withValues(alpha: 0.12),
                                            side: BorderSide.none,
                                          ),
                                          Text(
                                            df.format(h.quando.toLocal()),
                                            style: theme.textTheme.labelSmall?.copyWith(
                                              color: theme.colorScheme.onSurfaceVariant,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        titulo,
                                        style: theme.textTheme.titleSmall?.copyWith(
                                          fontWeight: FontWeight.w800,
                                          height: 1.25,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        h.usuario.trim().isEmpty ? '—' : h.usuario.trim(),
                                        style: theme.textTheme.bodySmall?.copyWith(
                                          color: theme.colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                      if (h.campo == 'cadastro.edicao') ...[
                                        const SizedBox(height: 6),
                                        SelectableText(
                                          h.valorNovo,
                                          style: theme.textTheme.bodySmall?.copyWith(height: 1.4),
                                        ),
                                      ] else if (mostrarResumo) ...[
                                        const SizedBox(height: 8),
                                        Container(
                                          width: double.infinity,
                                          padding: const EdgeInsets.all(10),
                                          decoration: BoxDecoration(
                                            color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: SelectableText(
                                            h.valorNovo.trim().isEmpty ? '—' : h.valorNovo.trim(),
                                            style: theme.textTheme.bodySmall?.copyWith(height: 1.4),
                                          ),
                                        ),
                                      ],
                                      if (linhasDet.isNotEmpty) ...[
                                        const SizedBox(height: 10),
                                        Text(
                                          'Detalhes',
                                          style: theme.textTheme.labelLarge?.copyWith(
                                            fontWeight: FontWeight.w800,
                                            color: SisLiminarTheme.sidebarBg,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        for (final d in linhasDet) ...[
                                          Padding(
                                            padding: const EdgeInsets.only(bottom: 8),
                                            child: narrow
                                                ? Column(
                                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                                    children: [
                                                      Text(
                                                        d.rotulo,
                                                        style: theme.textTheme.labelSmall?.copyWith(
                                                          fontWeight: FontWeight.w700,
                                                          color: theme.colorScheme.onSurfaceVariant,
                                                        ),
                                                      ),
                                                      const SizedBox(height: 4),
                                                      SelectableText(
                                                        d.valor,
                                                        style: theme.textTheme.bodySmall?.copyWith(height: 1.45),
                                                      ),
                                                    ],
                                                  )
                                                : Row(
                                                    crossAxisAlignment: CrossAxisAlignment.start,
                                                    children: [
                                                      SizedBox(
                                                        width: 140,
                                                        child: Text(
                                                          d.rotulo,
                                                          style: theme.textTheme.labelSmall?.copyWith(
                                                            fontWeight: FontWeight.w700,
                                                            color: theme.colorScheme.onSurfaceVariant,
                                                          ),
                                                        ),
                                                      ),
                                                      Expanded(
                                                        child: SelectableText(
                                                          d.valor,
                                                          style: theme.textTheme.bodySmall?.copyWith(height: 1.45),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                          ),
                                        ],
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

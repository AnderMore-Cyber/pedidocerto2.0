import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../domain/liminar_assessoramento_pastas.dart';
import '../../domain/liminar_models.dart';

/// Corpo detalhado do pop-up de alerta do SisLiminar (prioridade, prazo, transferência).
class AlertaLiminarPopupContent extends StatelessWidget {
  const AlertaLiminarPopupContent({
    super.key,
    required this.alerta,
    this.liminar,
  });

  final AlertaLiminar alerta;
  final Liminar? liminar;

  bool get _transferenciaDetectada {
    final t = alerta.titulo.toLowerCase();
    final m = alerta.mensagem.toLowerCase();
    return t.contains('transfer') ||
        m.contains('passou a esta pasta') ||
        m.contains('transferência registrada');
  }

  /// Resumo pode vir como «a | b | c»; exibe cada objeto em bloco próprio com linhas.
  static List<String> _fragmentosObjetoLista(String objeto) {
    final t = objeto.trim();
    if (t.isEmpty) return [];
    final parts = t.split(RegExp(r'\s*\|\s*'));
    return parts.map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dfPrazo =
        DateFormat("EEEE, dd/MM/yyyy", 'pt_BR');
    final fmtMoeda =
        NumberFormat.currency(locale: 'pt_BR', symbol: r'R$ ');

    PastaAssessoramento? pastaAlerta;
    final numeroAlerta = numeroPastaPorTipoBadge(alerta.tipoBadge);
    if (numeroAlerta != null) {
      for (final p in PastaAssessoramento.values) {
        if (p.numero == numeroAlerta) {
          pastaAlerta = p;
          break;
        }
      }
    }
    String objetoNestaPasta = '';
    final limSnap = liminar;
    final pastaSnap = pastaAlerta;
    if (limSnap != null && pastaSnap != null) {
      objetoNestaPasta = resumoObjetosPedidosNaPasta(limSnap, pastaSnap);
      if (objetoNestaPasta.length > 420) {
        objetoNestaPasta = '${objetoNestaPasta.substring(0, 417)}…';
      }
    }

    Widget linhaChip({
      required IconData icon,
      required String rotulo,
      required String valor,
      Color? cor,
    }) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon,
                size: 20,
                color:
                    cor ?? theme.colorScheme.primary.withValues(alpha: 0.92)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    rotulo,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.2,
                    ),
                  ),
                  Text(
                    valor,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return SelectionArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Material(
              color: theme.colorScheme.surfaceContainerHighest
                  .withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Chip(
                      visualDensity: VisualDensity.compact,
                      avatar: Icon(Icons.folder_special_outlined,
                          size: 18, color: theme.colorScheme.primary),
                      label: Text(alerta.tipoBadge),
                    ),
                  ],
                ),
              ),
            ),
            if (pastaAlerta != null) ...[
              const SizedBox(height: 12),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer
                      .withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color:
                        theme.colorScheme.primary.withValues(alpha: 0.42),
                  ),
                ),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.edit_document,
                          size: 20,
                          color: theme.colorScheme.primary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Objeto pedido nesta pasta',
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontSize: 11,
                                color: theme.colorScheme.onPrimaryContainer,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.2,
                              ),
                            ),
                            const SizedBox(height: 6),
                            if (objetoNestaPasta.isEmpty)
                              Text(
                                '—',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              )
                            else
                              ...() {
                                final partes =
                                    _fragmentosObjetoLista(objetoNestaPasta);
                                if (partes.length <= 1) {
                                  return [
                                    Text(
                                      partes.isEmpty ? '—' : partes.first,
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        height: 1.4,
                                        color: theme.colorScheme.onSurface,
                                      ),
                                    ),
                                  ];
                                }
                                final widgets = <Widget>[];
                                for (var i = 0; i < partes.length; i++) {
                                  if (i > 0) {
                                    widgets.add(
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                            vertical: 6),
                                        child: Divider(
                                          height: 1,
                                          thickness: 1,
                                          color: theme.dividerTheme.color
                                              ?.withValues(alpha: 0.55),
                                        ),
                                      ),
                                    );
                                  }
                                  widgets.add(
                                    Text(
                                      partes[i],
                                      style:
                                          theme.textTheme.bodySmall?.copyWith(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        height: 1.4,
                                        color:
                                            theme.colorScheme.onSurface,
                                      ),
                                    ),
                                  );
                                }
                                return widgets;
                              }(),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            if (_transferenciaDetectada) ...[
              const SizedBox(height: 12),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.deepOrange.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                  border:
                      Border.all(color: Colors.deepOrange.withValues(alpha: 0.45)),
                ),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.swap_horiz_rounded,
                          color: Colors.deepOrange, size: 22),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Transferência entre pastas de competência',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: Colors.deepOrange.shade900,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Um ou mais itens deixaram uma pasta para responder nesta (ou foram movidos pela equipe responsável).',
                              style: theme.textTheme.bodySmall?.copyWith(
                                height: 1.38,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 14),
            if (liminar != null) ...[
              linhaChip(
                icon: Icons.flag_outlined,
                rotulo: 'Prioridade (cadastro)',
                valor: liminar!.prioridade.labelPt,
                cor: liminar!.prioridade == PrioridadeLiminar.emergencia
                    ? theme.colorScheme.error
                    : null,
              ),
              linhaChip(
                icon: Icons.layers_outlined,
                rotulo: 'Prioridade operacional estadual',
                valor: liminar!.prioridadeDpEstadual.tituloLinha,
              ),
              linhaChip(
                icon: Icons.event_outlined,
                rotulo: 'Prazo final (calendário)',
                valor: liminar!.prazoFinal != null
                    ? dfPrazo.format(liminar!.prazoFinal!.toLocal())
                    : 'Não definido neste cadastro',
                cor:
                    liminar!.prazoFinal != null &&
                            liminar!.prazoFinal!.isBefore(DateTime.now()) &&
                            !liminar!.isCumprida
                        ? theme.colorScheme.error
                        : null,
              ),
              linhaChip(
                icon: Icons.apartment_outlined,
                rotulo: 'Setor competente',
                valor: liminar!.setorCompetente?.trim().isNotEmpty == true
                    ? liminar!.setorCompetente!.trim()
                    : (liminar!.setorCompetenteId != null &&
                            liminar!.setorCompetenteId!.trim().isNotEmpty
                        ? 'ID ${liminar!.setorCompetenteId}'
                        : '—'),
              ),
              if ((liminar!.valorCausa ?? 0) > 0)
                linhaChip(
                  icon: Icons.account_balance_wallet_outlined,
                  rotulo: 'Valor da causa (referência)',
                  valor: fmtMoeda.format(liminar!.valorCausa),
                ),
            ],
            if (liminar == null &&
                alerta.liminarId != null &&
                alerta.liminarId!.trim().isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  'Alguns dados (prioridade/prazo) carregam ao abrir a liminar '
                  'caso esta ainda não estivesse em cache aqui.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ),
            const Divider(height: 22),
            Text(
              'Mensagem',
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              alerta.mensagem,
              style:
                  theme.textTheme.bodyMedium?.copyWith(height: 1.45),
            ),
          ],
        ),
      ),
    );
  }
}

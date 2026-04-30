import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../domain/liminar_assessoramento_pastas.dart';
import '../../domain/liminar_models.dart';

String _siglaEncaminhamentoPasta(
  PastaAssessoramento p,
  List<LiminarSetor> setores,
) {
  if (setores.isNotEmpty) {
    return p.setorEncaminhamentoResolvido(setores);
  }
  return p.marcaDaguaAssessoramento;
}

String _rotuloChipPastaCompleto(
  PastaAssessoramento p,
  List<LiminarSetor> setores,
) {
  final sigla = _siglaEncaminhamentoPasta(p, setores);
  return '${p.tipoBadge} · ${p.tituloAmigavel} · $sigla';
}

/// Pastas a exibir nos chips: pasta do alerta primeiro, demais por número.
List<PastaAssessoramento> _pastasOrdenadasParaChips({
  required PastaAssessoramento? pastaAlerta,
  required List<PastaAssessoramento> citadasNaLiminar,
}) {
  final set = <PastaAssessoramento>{...citadasNaLiminar};
  if (pastaAlerta != null) set.add(pastaAlerta);
  final list = set.toList()..sort((a, b) => a.numero.compareTo(b.numero));
  if (pastaAlerta != null) {
    list.remove(pastaAlerta);
    list.insert(0, pastaAlerta);
  }
  return list;
}

bool _transferenciaDetectada(AlertaLiminar alerta) {
  final t = alerta.titulo.toLowerCase();
  final m = alerta.mensagem.toLowerCase();
  return t.contains('transfer') ||
      t.contains('competência transferida') ||
      m.contains('passou a esta pasta') ||
      m.contains('transferência registrada');
}

/// Corpo detalhado do pop-up de alerta do SisLiminar (prioridade, prazo, transferência).
class AlertaLiminarPopupContent extends StatelessWidget {
  const AlertaLiminarPopupContent({
    super.key,
    required this.alerta,
    this.liminar,
    this.setores = const [],
  });

  final AlertaLiminar alerta;
  final Liminar? liminar;

  /// Setores cadastrados (mesma base de [PastaAssessoramento.setorEncaminhamentoResolvido]).
  final List<LiminarSetor> setores;

  /// Resumo pode vir como «a | b | c»; exibe cada objeto em bloco próprio com linhas.
  static List<String> fragmentosObjetoLista(String objeto) {
    final t = objeto.trim();
    if (t.isEmpty) return [];
    final parts = t.split(RegExp(r'\s*\|\s*'));
    return parts.map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dfPrazo = DateFormat("EEEE, dd/MM/yyyy", 'pt_BR');
    final fmtMoeda = NumberFormat.currency(locale: 'pt_BR', symbol: r'R$ ');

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
    final liminarSnap = liminar;
    final pastasChips = <PastaAssessoramento>[];
    if (liminarSnap != null) {
      pastasChips.addAll(pastasAssessoramentoParaLiminar(liminarSnap));
      pastasChips.sort((a, b) => a.numero.compareTo(b.numero));
    }
    final pastasVisiveis = _pastasOrdenadasParaChips(
      pastaAlerta: pastaAlerta,
      citadasNaLiminar: pastasChips,
    );
    final pastasCitadasTxt = liminarSnap == null
        ? ''
        : textoResumoPastasCitadas(liminarSnap);
    final objetoIntegralTxt = liminarSnap == null
        ? ''
        : resumoObjetoPedidoLiminarIntegral(liminarSnap);

    final tabPastas =
        (liminarSnap != null && pastasVisiveis.isNotEmpty) ? pastasVisiveis : <PastaAssessoramento>[];
    var initialTab = 0;
    if (pastaAlerta != null && tabPastas.isNotEmpty) {
      final i = tabPastas.indexWhere((e) => e.numero == pastaAlerta!.numero);
      if (i >= 0) initialTab = i;
    }

    final tranf = _transferenciaDetectada(alerta);
    final multiplasPastas = pastasVisiveis.length > 1;

    final mostrarFallbackIntegral = liminarSnap != null &&
        pastaAlerta == null &&
        (pastasCitadasTxt.isNotEmpty || objetoIntegralTxt.isNotEmpty);

    final mostrarObjetoPorPasta = liminarSnap != null &&
        tabPastas.isNotEmpty &&
        !mostrarFallbackIntegral;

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
            Icon(
              icon,
              size: 20,
              color: cor ?? theme.colorScheme.primary.withValues(alpha: 0.92),
            ),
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

    Widget blocoObjetoParaPasta(PastaAssessoramento pasta, {required bool ehPastaDoAlerta}) {
      final objeto =
          liminarSnap == null ? '' : resumoObjetosPedidosNaPasta(liminarSnap, pasta);
      final partes = fragmentosObjetoLista(objeto);
      return DecoratedBox(
        decoration: BoxDecoration(
          color: theme.colorScheme.primaryContainer.withValues(alpha: 0.35),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: ehPastaDoAlerta
                ? theme.colorScheme.primary.withValues(alpha: 0.65)
                : theme.colorScheme.primary.withValues(alpha: 0.42),
            width: ehPastaDoAlerta ? 2 : 1,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.edit_document, size: 20, color: theme.colorScheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            ehPastaDoAlerta
                                ? 'Objeto nesta pasta (este alerta)'
                                : 'Objeto nesta pasta',
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontSize: 11,
                              color: theme.colorScheme.onPrimaryContainer,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ),
                        if (ehPastaDoAlerta)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primary.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'Alerta',
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontWeight: FontWeight.w900,
                                fontSize: 10,
                                color: theme.colorScheme.primary,
                              ),
                            ),
                          ),
                      ],
                    ),
                    Text(
                      _rotuloChipPastaCompleto(pasta, setores),
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 6),
                    if (partes.isEmpty || (partes.length == 1 && partes.first.isEmpty))
                      Text(
                        '—',
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      )
                    else if (partes.length <= 1)
                      Text(
                        partes.first,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          height: 1.4,
                          color: theme.colorScheme.onSurface,
                        ),
                      )
                    else
                      ...() {
                        final widgets = <Widget>[];
                        for (var i = 0; i < partes.length; i++) {
                          if (i > 0) {
                            widgets.add(
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 6),
                                child: Divider(
                                  height: 1,
                                  thickness: 1,
                                  color: theme.dividerTheme.color?.withValues(alpha: 0.55),
                                ),
                              ),
                            );
                          }
                          widgets.add(
                            Text(
                              partes[i],
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                height: 1.4,
                                color: theme.colorScheme.onSurface,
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
      );
    }

    Widget secaoObjetoPastas() {
      if (liminarSnap == null || tabPastas.isEmpty) return const SizedBox.shrink();
      if (tabPastas.length == 1) {
        return blocoObjetoParaPasta(
          tabPastas.first,
          ehPastaDoAlerta: pastaAlerta?.numero == tabPastas.first.numero,
        );
      }
      final maxI = tabPastas.length - 1;
      final safeInitial = initialTab.clamp(0, maxI);
      return DefaultTabController(
        key: ValueKey<String>('${alerta.id}_${liminarSnap.id}_${tabPastas.length}'),
        length: tabPastas.length,
        initialIndex: safeInitial,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Pastas citadas — objeto por competência',
              style: theme.textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 6),
            TabBar(
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              tabs: [
                for (final p in tabPastas)
                  Tab(
                    height: 44,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '${p.tipoBadge}\n${_siglaEncaminhamentoPasta(p, setores)}',
                        textAlign: TextAlign.start,
                        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
              ],
            ),
            SizedBox(
              height: 220,
              child: TabBarView(
                children: [
                  for (final p in tabPastas)
                    SingleChildScrollView(
                      padding: const EdgeInsets.only(top: 10),
                      child: blocoObjetoParaPasta(
                        p,
                        ehPastaDoAlerta: pastaAlerta?.numero == p.numero,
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
              color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    for (var i = 0; i < pastasVisiveis.length; i++)
                      Chip(
                        visualDensity: VisualDensity.compact,
                        avatar: Icon(
                          i == 0 && pastaAlerta != null
                              ? Icons.notifications_active_outlined
                              : Icons.folder_outlined,
                          size: 18,
                          color: i == 0 && pastaAlerta != null
                              ? theme.colorScheme.tertiary
                              : theme.colorScheme.secondary,
                        ),
                        label: Text(
                          _rotuloChipPastaCompleto(pastasVisiveis[i], setores),
                          style: const TextStyle(fontSize: 11.5),
                        ),
                        side: i == 0 && pastaAlerta != null
                            ? BorderSide(color: theme.colorScheme.primary.withValues(alpha: 0.55), width: 1.2)
                            : null,
                      ),
                  ],
                ),
              ),
            ),
            if (multiplasPastas && pastaAlerta != null) ...[
              const SizedBox(height: 10),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: theme.colorScheme.outlineVariant.withValues(alpha: 0.8),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.info_outline, size: 20, color: theme.colorScheme.primary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Tramitação entre competências: cada etiqueta acima indica o setor de '
                          'referência daquela pasta (não confundir com a pasta do alerta). '
                          'Na mensagem abaixo, «Setor de referência para encaminhamento» refere-se a '
                          '${pastaAlerta.tipoBadge} — ${pastaAlerta.tituloAmigavel} (${_siglaEncaminhamentoPasta(pastaAlerta, setores)}), '
                          'que é o foco deste aviso.',
                          style: theme.textTheme.bodySmall?.copyWith(height: 1.38),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            if (mostrarFallbackIntegral) ...[
              const SizedBox(height: 12),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: theme.colorScheme.primary.withValues(alpha: 0.42),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.gavel_outlined, size: 20, color: theme.colorScheme.primary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (pastasCitadasTxt.isNotEmpty) ...[
                              Text(
                                'Pastas citadas',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  fontSize: 11,
                                  color: theme.colorScheme.onPrimaryContainer,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.2,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                pastasCitadasTxt,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  height: 1.4,
                                  color: theme.colorScheme.onSurface,
                                ),
                              ),
                            ],
                            if (pastasCitadasTxt.isNotEmpty && objetoIntegralTxt.isNotEmpty)
                              const SizedBox(height: 10),
                            if (objetoIntegralTxt.isNotEmpty) ...[
                              Text(
                                'Objeto da liminar',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  fontSize: 11,
                                  color: theme.colorScheme.onPrimaryContainer,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.2,
                                ),
                              ),
                              const SizedBox(height: 6),
                              ...() {
                                final partes = fragmentosObjetoLista(objetoIntegralTxt);
                                if (partes.length <= 1) {
                                  return [
                                    Text(
                                      partes.isEmpty ? '—' : partes.first,
                                      style: theme.textTheme.bodySmall?.copyWith(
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
                                        padding: const EdgeInsets.symmetric(vertical: 6),
                                        child: Divider(
                                          height: 1,
                                          thickness: 1,
                                          color: theme.dividerTheme.color?.withValues(alpha: 0.55),
                                        ),
                                      ),
                                    );
                                  }
                                  widgets.add(
                                    Text(
                                      partes[i],
                                      style: theme.textTheme.bodySmall?.copyWith(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        height: 1.4,
                                        color: theme.colorScheme.onSurface,
                                      ),
                                    ),
                                  );
                                }
                                return widgets;
                              }(),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            if (mostrarObjetoPorPasta) ...[
              const SizedBox(height: 12),
              secaoObjetoPastas(),
            ],
            if (tranf) ...[
              const SizedBox(height: 12),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.deepOrange.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.deepOrange.withValues(alpha: 0.45)),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.swap_horiz_rounded, color: Colors.deepOrange, size: 22),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Tramitação entre setores / pastas',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: Colors.deepOrange.shade900,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Este aviso pode estar ligado a envio de competência entre pastas. '
                              'Neste caso, a sigla de cada pasta é o setor de referência daquela competência '
                              '(ex.: ATCRUE na pasta de procedimentos, NAJ na pasta de especialidade). '
                              'Verifique a pasta indicada no título do alerta e o objeto na aba correspondente.',
                              style: theme.textTheme.bodySmall?.copyWith(height: 1.38),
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
                cor: liminar!.prazoFinal != null &&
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
              style: theme.textTheme.bodyMedium?.copyWith(height: 1.45),
            ),
          ],
        ),
      ),
    );
  }
}

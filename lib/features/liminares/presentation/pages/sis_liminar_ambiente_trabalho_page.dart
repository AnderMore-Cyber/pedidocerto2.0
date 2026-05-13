import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../domain/liminar_assessoramento_pastas.dart';
import '../../domain/liminar_models.dart';
import '../sis_liminar_theme.dart';

/// Hub visual com acesso às pastas em que o usuário atua como **assessor**
/// e às pastas em que atua como **responsável pelo setor** — mesmo recorte
/// dos atalhos expansíveis na barra lateral.
class SisLiminarAmbienteTrabalhoPage extends StatelessWidget {
  const SisLiminarAmbienteTrabalhoPage({
    super.key,
    required this.pastasAssessor,
    required this.pastasSetor,
    required this.setoresMenu,
    required this.onAbrirComoAssessor,
    required this.onAbrirComoSetor,
    required this.mensagemVazioAssessor,
    required this.mensagemVazioSetor,
  });

  final List<PastaAssessoramentoRef> pastasAssessor;
  final List<PastaAssessoramentoRef> pastasSetor;
  final List<LiminarSetor> setoresMenu;
  final ValueChanged<PastaAssessoramentoRef> onAbrirComoAssessor;
  final ValueChanged<PastaAssessoramentoRef> onAbrirComoSetor;
  final String mensagemVazioAssessor;
  final String mensagemVazioSetor;

  static const double _maxContent = 1680;
  static const double _gapPainel = 20;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, c) {
        final mw = c.maxWidth;
        final margemH = mw < 520 ? 14.0 : mw < 900 ? 20.0 : 32.0;
        final contentW = math.max(0.0, math.min(_maxContent, mw - margemH * 2));
        final doisPainelLado = mw >= 1240 && contentW >= 1100;
        final larguraPainel =
            doisPainelLado ? (contentW - _gapPainel) / 2 : contentW;

        return ColoredBox(
          color: SisLiminarTheme.pageBg,
          child: Align(
            alignment: Alignment.topCenter,
            child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              margemH,
              margemH.clamp(14, 28),
              margemH,
              margemH.clamp(18, 36) + 20,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: contentW),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _CabecalhoAmbiente(theme: theme, largura: contentW),
                  SizedBox(height: doisPainelLado ? 24 : 20),
                  if (doisPainelLado)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _PainelSecaoPastas(
                            theme: theme,
                            titulo: 'Pastas (assessor da competência)',
                            subtitulo:
                                'Vínculo como assessor da pasta — movimentação e equipe no foco do assessoramento.',
                            icone: Icons.shortcut_outlined,
                            corAccent: const Color(0xFF2563EB),
                            pastas: pastasAssessor,
                            setoresMenu: setoresMenu,
                            mensagemVazio: mensagemVazioAssessor,
                            onTapPasta: onAbrirComoAssessor,
                            larguraDisponivel: larguraPainel,
                          ),
                        ),
                        const SizedBox(width: _gapPainel),
                        Expanded(
                          child: _PainelSecaoPastas(
                            theme: theme,
                            titulo: 'Setores (responsável)',
                            subtitulo:
                                'Após encaminhamento ao setor, use estes acessos para movimentações no papel de responsável.',
                            icone: Icons.apartment_outlined,
                            corAccent: const Color(0xFF0D9488),
                            pastas: pastasSetor,
                            setoresMenu: setoresMenu,
                            mensagemVazio: mensagemVazioSetor,
                            onTapPasta: onAbrirComoSetor,
                            larguraDisponivel: larguraPainel,
                          ),
                        ),
                      ],
                    )
                  else ...[
                    _PainelSecaoPastas(
                      theme: theme,
                      titulo: 'Pastas (assessor da competência)',
                      subtitulo:
                          'Vínculo como assessor da pasta — movimentação e equipe no foco do assessoramento.',
                      icone: Icons.shortcut_outlined,
                      corAccent: const Color(0xFF2563EB),
                      pastas: pastasAssessor,
                      setoresMenu: setoresMenu,
                      mensagemVazio: mensagemVazioAssessor,
                      onTapPasta: onAbrirComoAssessor,
                      larguraDisponivel: larguraPainel,
                    ),
                    const SizedBox(height: 20),
                    _PainelSecaoPastas(
                      theme: theme,
                      titulo: 'Setores (responsável)',
                      subtitulo:
                          'Após encaminhamento ao setor, use estes acessos para movimentações no papel de responsável.',
                      icone: Icons.apartment_outlined,
                      corAccent: const Color(0xFF0D9488),
                      pastas: pastasSetor,
                      setoresMenu: setoresMenu,
                      mensagemVazio: mensagemVazioSetor,
                      onTapPasta: onAbrirComoSetor,
                      larguraDisponivel: larguraPainel,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        );
      },
    );
  }
}

class _CabecalhoAmbiente extends StatelessWidget {
  const _CabecalhoAmbiente({
    required this.theme,
    required this.largura,
  });

  final ThemeData theme;
  final double largura;

  @override
  Widget build(BuildContext context) {
    final compacto = largura < 560;
    final onV = theme.colorScheme.onSurfaceVariant;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: SisLiminarTheme.surface,
        borderRadius: BorderRadius.circular(SisLiminarTheme.radiusLg),
        border: Border(
          left: const BorderSide(
            color: SisLiminarTheme.sidebarActive,
            width: 4,
          ),
          top: BorderSide(
            color: theme.colorScheme.outlineVariant.withValues(alpha: 0.42),
          ),
          right: BorderSide(
            color: theme.colorScheme.outlineVariant.withValues(alpha: 0.42),
          ),
          bottom: BorderSide(
            color: theme.colorScheme.outlineVariant.withValues(alpha: 0.42),
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.04),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(SisLiminarTheme.radiusLg),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            compacto ? 16 : 22,
            compacto ? 16 : 22,
            compacto ? 16 : 24,
            compacto ? 16 : 22,
          ),
          child: compacto
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _iconeTitulo(theme, onV),
                    const SizedBox(height: 14),
                    _textoCorpo(theme, onV),
                  ],
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _iconeTitulo(theme, onV),
                    const SizedBox(width: 20),
                    Expanded(child: _textoCorpo(theme, onV)),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _iconeTitulo(ThemeData theme, Color onV) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            color: SisLiminarTheme.sidebarActive.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: SisLiminarTheme.sidebarActive.withValues(alpha: 0.18),
            ),
          ),
          child: Icon(
            Icons.hub_outlined,
            color: SisLiminarTheme.sidebarActive,
            size: largura < 560 ? 26 : 28,
          ),
        ),
        const SizedBox(width: 14),
        Flexible(
          child: Text(
            'Ambiente de trabalho',
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
              letterSpacing: -0.35,
              height: 1.15,
              color: theme.colorScheme.onSurface,
            ),
          ),
        ),
      ],
    );
  }

  Widget _textoCorpo(ThemeData theme, Color onV) {
    return Text(
      'Abra a equipe da pasta no papel de assessor da competência '
      'ou no papel de responsável pelo setor — o mesmo atalho dos menus '
      '«Pastas» e «Setores» na barra lateral.',
      style: theme.textTheme.bodyMedium?.copyWith(
        fontSize: 14,
        height: 1.5,
        color: onV,
      ),
    );
  }
}

class _PainelSecaoPastas extends StatelessWidget {
  const _PainelSecaoPastas({
    required this.theme,
    required this.titulo,
    required this.subtitulo,
    required this.icone,
    required this.corAccent,
    required this.pastas,
    required this.setoresMenu,
    required this.mensagemVazio,
    required this.onTapPasta,
    required this.larguraDisponivel,
  });

  final ThemeData theme;
  final String titulo;
  final String subtitulo;
  final IconData icone;
  final Color corAccent;
  final List<PastaAssessoramentoRef> pastas;
  final List<LiminarSetor> setoresMenu;
  final String mensagemVazio;
  final ValueChanged<PastaAssessoramentoRef> onTapPasta;
  final double larguraDisponivel;

  /// Lista vertical (evita bugs de layout do [Wrap] na Web com painéis lado a lado).
  static const double _gapCartoes = 12;

  @override
  Widget build(BuildContext context) {
    final outline = theme.colorScheme.outlineVariant.withValues(alpha: 0.42);

    return DecoratedBox(
      key: ValueKey<double>(larguraDisponivel),
      decoration: BoxDecoration(
        color: SisLiminarTheme.surface,
        borderRadius: BorderRadius.circular(SisLiminarTheme.radiusLg),
        border: Border.all(color: outline),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.035),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: corAccent.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: corAccent.withValues(alpha: 0.22),
                    ),
                  ),
                  child: Icon(icone, color: corAccent, size: 24),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        titulo,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.2,
                          height: 1.2,
                          color: const Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        subtitulo,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: const Color(0xFF64748B),
                          height: 1.45,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                if (pastas.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(left: 10, top: 2),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest
                            .withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: outline),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        child: Text(
                          pastas.length == 1
                              ? '1 atalho'
                              : '${pastas.length} atalhos',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: const Color(0xFF475569),
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.15,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            Container(
              height: 1,
              color: outline.withValues(alpha: 0.85),
            ),
            const SizedBox(height: 18),
            if (pastas.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  mensagemVazio,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: const Color(0xFF64748B),
                    height: 1.5,
                  ),
                ),
              )
            else
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < pastas.length; i++) ...[
                    if (i > 0) const SizedBox(height: _gapCartoes),
                    _CartaoPasta(
                      pasta: pastas[i],
                      setoresMenu: setoresMenu,
                      corAccent: corAccent,
                      onTap: () => onTapPasta(pastas[i]),
                    ),
                  ],
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _CartaoPasta extends StatelessWidget {
  const _CartaoPasta({
    required this.pasta,
    required this.setoresMenu,
    required this.corAccent,
    required this.onTap,
  });

  final PastaAssessoramentoRef pasta;
  final List<LiminarSetor> setoresMenu;
  final Color corAccent;
  final VoidCallback onTap;

  static const _corTitulo = Color(0xFF0F172A);
  static const _corMeta = Color(0xFF64748B);

  @override
  Widget build(BuildContext context) {
    final titulo = pasta.tituloParaExibicao(setoresMenu);
    final refLinha = pasta.marcaDaguaAssessoramento.trim();
    final mostrarRef =
        refLinha.isNotEmpty && refLinha != '—' && refLinha != titulo.trim();

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        margin: EdgeInsets.zero,
        color: const Color(0xFFFFFFFF),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        clipBehavior: Clip.antiAlias,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
          side: BorderSide(color: Color(0xFFE2E8F0)),
        ),
        child: InkWell(
          onTap: onTap,
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border(
                left: BorderSide(color: corAccent, width: 4),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          pasta.tipoBadge,
                          style: TextStyle(
                            color: corAccent,
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                            letterSpacing: 0.2,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          titulo,
                          maxLines: 4,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: _corTitulo,
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                            height: 1.3,
                          ),
                        ),
                        if (mostrarRef) ...[
                          const SizedBox(height: 6),
                          Text(
                            refLinha,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: _corMeta,
                              fontSize: 12,
                              height: 1.25,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.only(left: 4, top: 2),
                    child: Icon(
                      Icons.chevron_right_rounded,
                      size: 22,
                      color: Color(0xFF94A3B8),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

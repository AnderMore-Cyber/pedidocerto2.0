import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../modules/usuarios/models/usuario_model.dart';
import '../../domain/liminar_assessoramento_pastas.dart';
import '../../domain/liminar_models.dart';
import '../../domain/liminar_subpastas.dart';
import '../sis_liminar_theme.dart';

typedef OnAbrirPastaAmbiente = void Function(
  PastaAssessoramentoRef pasta, {
  String? subpastaFolhaId,
  String? subpastaTituloComposto,
});

/// Hub visual com acesso às pastas em que o usuário atua como **assessor**
/// e às pastas em que atua como **responsável pelo setor** — mesmo recorte
/// dos atalhos expansíveis na barra lateral.
///
/// Quando o setor tem [LiminarSetor.subpastasAssessoramento] ou
/// [LiminarSetor.subpastasSetor], exibe dois níveis (grupo → subpastas).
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
    required this.usuarioLogado,
    required this.usuarioVeTodasPastas,
  });

  final List<PastaAssessoramentoRef> pastasAssessor;
  final List<PastaAssessoramentoRef> pastasSetor;
  final List<LiminarSetor> setoresMenu;
  final OnAbrirPastaAmbiente onAbrirComoAssessor;
  final OnAbrirPastaAmbiente onAbrirComoSetor;
  final String mensagemVazioAssessor;
  final String mensagemVazioSetor;
  final UsuarioModel? usuarioLogado;
  final bool usuarioVeTodasPastas;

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
                              onAbrir: onAbrirComoAssessor,
                              larguraDisponivel: larguraPainel,
                              arvoreAssessor: true,
                              painelResponsavelSetor: false,
                              usuarioLogado: usuarioLogado,
                              usuarioVeTodasPastas: usuarioVeTodasPastas,
                            ),
                          ),
                          const SizedBox(width: _gapPainel),
                          Expanded(
                            child: _PainelSecaoPastas(
                              theme: theme,
                              titulo: 'Setores (responsável)',
                              subtitulo:
                                  'Mesma competência (Pasta N), vista pelo setor que responde — '
                                  'expanda subpastas quando cadastradas no setor.',
                              icone: Icons.apartment_outlined,
                              corAccent: const Color(0xFF0D9488),
                              pastas: pastasSetor,
                              setoresMenu: setoresMenu,
                              mensagemVazio: mensagemVazioSetor,
                              onAbrir: onAbrirComoSetor,
                              larguraDisponivel: larguraPainel,
                              arvoreAssessor: false,
                              painelResponsavelSetor: true,
                              usuarioLogado: usuarioLogado,
                              usuarioVeTodasPastas: usuarioVeTodasPastas,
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
                        onAbrir: onAbrirComoAssessor,
                        larguraDisponivel: larguraPainel,
                        arvoreAssessor: true,
                        painelResponsavelSetor: false,
                        usuarioLogado: usuarioLogado,
                        usuarioVeTodasPastas: usuarioVeTodasPastas,
                      ),
                      const SizedBox(height: 20),
                      _PainelSecaoPastas(
                        theme: theme,
                        titulo: 'Setores (responsável)',
                        subtitulo:
                            'Mesma competência (Pasta N), vista pelo setor que responde — '
                            'expanda subpastas quando cadastradas no setor.',
                        icone: Icons.apartment_outlined,
                        corAccent: const Color(0xFF0D9488),
                        pastas: pastasSetor,
                        setoresMenu: setoresMenu,
                        mensagemVazio: mensagemVazioSetor,
                        onAbrir: onAbrirComoSetor,
                        larguraDisponivel: larguraPainel,
                        arvoreAssessor: false,
                        painelResponsavelSetor: true,
                        usuarioLogado: usuarioLogado,
                        usuarioVeTodasPastas: usuarioVeTodasPastas,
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

LiminarSetor? _setorDaPasta(List<LiminarSetor> setores, int numero) {
  for (final s in setores) {
    if (s.ativo && s.assessoramentoPasta == numero) return s;
  }
  return null;
}

enum _GrupoSubpastaUiEstado { folhasOk, semFolhasCadastradas, semFolhasVisiveis }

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
      '«Pastas» e «Setores» na barra lateral. Com subpastas cadastradas no setor, '
      'expanda o grupo e escolha a subpasta para filtrar as liminares direcionadas.',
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
    required this.onAbrir,
    required this.larguraDisponivel,
    required this.arvoreAssessor,
    required this.painelResponsavelSetor,
    required this.usuarioLogado,
    required this.usuarioVeTodasPastas,
  });

  final ThemeData theme;
  final String titulo;
  final String subtitulo;
  final IconData icone;
  final Color corAccent;
  final List<PastaAssessoramentoRef> pastas;
  final List<LiminarSetor> setoresMenu;
  final String mensagemVazio;
  final OnAbrirPastaAmbiente onAbrir;
  final double larguraDisponivel;
  final bool arvoreAssessor;
  /// Coluna «Setores (responsável)»: mesmo conjunto de competências, outro papel e outra árvore de subpastas.
  final bool painelResponsavelSetor;
  final UsuarioModel? usuarioLogado;
  final bool usuarioVeTodasPastas;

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
                          painelResponsavelSetor
                              ? (pastas.length == 1
                                  ? '1 competência'
                                  : '${pastas.length} competências')
                              : (pastas.length == 1
                                  ? '1 pasta'
                                  : '${pastas.length} pastas'),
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
                    _BlocoPastaAmbiente(
                      pasta: pastas[i],
                      setoresMenu: setoresMenu,
                      corAccent: corAccent,
                      arvoreAssessor: arvoreAssessor,
                      painelResponsavelSetor: painelResponsavelSetor,
                      usuarioLogado: usuarioLogado,
                      usuarioVeTodasPastas: usuarioVeTodasPastas,
                      onAbrir: onAbrir,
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

class _BlocoPastaAmbiente extends StatelessWidget {
  const _BlocoPastaAmbiente({
    required this.pasta,
    required this.setoresMenu,
    required this.corAccent,
    required this.arvoreAssessor,
    required this.painelResponsavelSetor,
    required this.usuarioLogado,
    required this.usuarioVeTodasPastas,
    required this.onAbrir,
  });

  final PastaAssessoramentoRef pasta;
  final List<LiminarSetor> setoresMenu;
  final Color corAccent;
  final bool arvoreAssessor;
  final bool painelResponsavelSetor;
  final UsuarioModel? usuarioLogado;
  final bool usuarioVeTodasPastas;
  final OnAbrirPastaAmbiente onAbrir;

  bool _podeVerFolhaAssessor(LiminarSetor setor, LiminarSubpastaFolha folha) {
    if (usuarioVeTodasPastas) return true;
    final uid = usuarioLogado?.id?.trim();
    if (uid == null || uid.isEmpty) return false;
    return usuarioNoEscopoAssessorSubpasta(
      folha: folha,
      assessoresPastaSetor: setor.assessoresPastaUsuarioIds,
      usuarioId: uid,
    );
  }

  bool _podeVerFolhaSetor(LiminarSetor setor, LiminarSubpastaFolha folha) {
    if (usuarioVeTodasPastas) return true;
    final uid = usuarioLogado?.id?.trim();
    if (uid == null || uid.isEmpty) return false;
    return usuarioNoEscopoResponsavelSubpasta(
      folha: folha,
      responsaveisSetor: setor.responsaveisSetorUsuarioIds,
      usuarioId: uid,
    );
  }

  bool _podeAbrirVisaoGeralAssessor(LiminarSetor? setor) {
    if (usuarioVeTodasPastas) return true;
    final uid = usuarioLogado?.id?.trim();
    if (uid == null || setor == null) return false;
    return setor.assessoresPastaUsuarioIds.any((x) => x.trim() == uid);
  }

  bool _podeAbrirVisaoGeralSetor(LiminarSetor? setor) {
    if (usuarioVeTodasPastas) return true;
    final uid = usuarioLogado?.id?.trim();
    if (uid == null || setor == null) return false;
    return setor.responsaveisSetorUsuarioIds.any((x) => x.trim() == uid);
  }

  @override
  Widget build(BuildContext context) {
    final setor = _setorDaPasta(setoresMenu, pasta.numero);
    final arvore = arvoreAssessor
        ? (setor?.subpastasAssessoramento ?? const [])
        : (setor?.subpastasSetor ?? const []);
    final titulo = pasta.tituloParaExibicao(setoresMenu);
    final refLinha = pasta.marcaDaguaAssessoramento.trim();
    final mostrarRef =
        refLinha.isNotEmpty && refLinha != '—' && refLinha != titulo.trim();

    final grupos = <({
      LiminarSubpastaNivel1 n1,
      List<LiminarSubpastaFolha> folhas,
      _GrupoSubpastaUiEstado estado,
    })>[];

    if (setor != null && arvore.isNotEmpty) {
      for (final n1 in arvore) {
        if (n1.filhos.isEmpty) {
          grupos.add((
            n1: n1,
            folhas: <LiminarSubpastaFolha>[],
            estado: _GrupoSubpastaUiEstado.semFolhasCadastradas,
          ));
          continue;
        }
        final folhas = arvoreAssessor
            ? n1.filhos.where((f) => _podeVerFolhaAssessor(setor, f)).toList()
            : n1.filhos.where((f) => _podeVerFolhaSetor(setor, f)).toList();
        if (folhas.isEmpty) {
          grupos.add((
            n1: n1,
            folhas: <LiminarSubpastaFolha>[],
            estado: _GrupoSubpastaUiEstado.semFolhasVisiveis,
          ));
        } else {
          grupos.add((
            n1: n1,
            folhas: folhas,
            estado: _GrupoSubpastaUiEstado.folhasOk,
          ));
        }
      }
    }

    final siglaOk = setor?.sigla.trim() ?? '';
    final badgeTopo = painelResponsavelSetor && siglaOk.isNotEmpty
        ? '$siglaOk · ${pasta.tipoBadge}'
        : pasta.tipoBadge;
    final rotuloSetorMsg =
        siglaOk.isNotEmpty ? '«$siglaOk»' : 'o setor desta competência';

    final podeGeral = arvoreAssessor
        ? _podeAbrirVisaoGeralAssessor(setor)
        : _podeAbrirVisaoGeralSetor(setor);

    if (arvore.isEmpty || grupos.isEmpty) {
      return _CartaoPastaRaiz(
        titulo: titulo,
        refLinha: refLinha,
        mostrarRef: mostrarRef,
        corAccent: corAccent,
        tipoBadge: badgeTopo,
        onTap: () => onAbrir(pasta),
      );
    }

    return Card(
      margin: EdgeInsets.zero,
      color: const Color(0xFFFFFFFF),
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 4, color: corAccent),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      badgeTopo,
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
                      style: const TextStyle(
                        color: Color(0xFF0F172A),
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                        height: 1.3,
                      ),
                    ),
                    if (mostrarRef) ...[
                      const SizedBox(height: 6),
                      Text(
                        refLinha,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF64748B),
                          fontSize: 12,
                          height: 1.25,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                    if (podeGeral) ...[
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: () => onAbrir(pasta),
                          icon: const Icon(Icons.dashboard_outlined, size: 18),
                          label: const Text('Visão geral da pasta'),
                        ),
                      ),
                    ],
                    const SizedBox(height: 6),
                    for (final g in grupos)
                      ExpansionTile(
                        tilePadding: EdgeInsets.zero,
                        childrenPadding: const EdgeInsets.only(left: 4),
                        title: Text(
                          g.n1.titulo,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                            color: Color(0xFF334155),
                          ),
                        ),
                        children: [
                          if (g.estado ==
                              _GrupoSubpastaUiEstado.semFolhasCadastradas)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                              child: Text(
                                'Este grupo ainda não tem folhas (2.º nível). '
                                'Em Configurações → Setores, edite $rotuloSetorMsg e cadastre as subpastas neste grupo.',
                                style: TextStyle(
                                  fontSize: 13,
                                  height: 1.35,
                                  color: Colors.grey.shade700,
                                ),
                              ),
                            )
                          else if (g.estado ==
                              _GrupoSubpastaUiEstado.semFolhasVisiveis)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                              child: Text(
                                'Nenhuma folha deste grupo está disponível para seu usuário. '
                                'Peça inclusão nos vínculos da folha ou nos responsáveis do setor.',
                                style: TextStyle(
                                  fontSize: 13,
                                  height: 1.35,
                                  color: Colors.grey.shade700,
                                ),
                              ),
                            )
                          else
                            for (final f in g.folhas)
                              ListTile(
                                contentPadding: const EdgeInsets.only(left: 8),
                                title: Text(f.titulo),
                                trailing: const Icon(
                                  Icons.chevron_right_rounded,
                                  color: Color(0xFF94A3B8),
                                ),
                                onTap: () => onAbrir(
                                  pasta,
                                  subpastaFolhaId: f.id,
                                  subpastaTituloComposto:
                                      '${g.n1.titulo} · ${f.titulo}',
                                ),
                              ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CartaoPastaRaiz extends StatelessWidget {
  const _CartaoPastaRaiz({
    required this.titulo,
    required this.refLinha,
    required this.mostrarRef,
    required this.corAccent,
    required this.tipoBadge,
    required this.onTap,
  });

  final String titulo;
  final String refLinha;
  final bool mostrarRef;
  final Color corAccent;
  final String tipoBadge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      color: const Color(0xFFFFFFFF),
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      child: InkWell(
        onTap: onTap,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(left: BorderSide(color: corAccent, width: 4)),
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
                        tipoBadge,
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
                          color: Color(0xFF0F172A),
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
                            color: Color(0xFF64748B),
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
    );
  }
}

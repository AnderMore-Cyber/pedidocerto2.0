import 'package:flutter/material.dart';

import '../../theme/pedido_certo_theme.dart';
import '../../modules/unidades_lotacao/models/galpao_model.dart';
import '../../modules/unidades_lotacao/models/secretaria_adjunta_model.dart';
import '../../modules/unidades_lotacao/models/secretaria_model.dart';
import '../../modules/unidades_lotacao/models/setor_model.dart';
import '../../modules/unidades_lotacao/models/unidade_hospitalar_model.dart';
import '../../modules/unidades_lotacao/repositories/governo_repository.dart';
import '../../modules/unidades_lotacao/repositories/unidade_hospitalar_repository.dart';
import 'organograma_tree.dart';

/// Texto "Vinculado a" para unidade (secretaria + setor organizacional opcional).
String _rotuloVinculoUnidade(
  SecretariaModel secretaria,
  UnidadeHospitalarModel u,
  OrganogramaData data,
) {
  final base = secretaria.nome;
  final sid = u.setorOrganizacionalId;
  if (sid == null || sid.isEmpty) return base;
  final nome = nomeSetorPorId(data, sid);
  if (nome == null || nome.isEmpty) return '$base › setor';
  return '$base › $nome';
}

/// Agrupa ícones de ação junto ao título (ExpansionTile usa expand à esquerda).
Widget _rowAcoesOrganograma(ThemeData theme, List<Widget> children) {
  if (children.isEmpty) return const SizedBox.shrink();
  return Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var i = 0; i < children.length; i++) ...[
        if (i > 0) const SizedBox(width: 2),
        children[i],
      ],
    ],
  );
}

IconButton _acaoOrganograma(
  ThemeData theme, {
  required IconData icon,
  required VoidCallback? onPressed,
  required String tooltip,
  Color? iconColor,
}) {
  return IconButton(
    icon: Icon(icon, size: 20),
    onPressed: onPressed,
    tooltip: tooltip,
    style: IconButton.styleFrom(
      foregroundColor:
          iconColor ?? theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.85),
      minimumSize: const Size(36, 36),
      padding: EdgeInsets.zero,
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      visualDensity: VisualDensity.compact,
    ),
  );
}

/// Ilustração minimalista: tronco e três níveis (apenas linhas e formas leves).
class _MiniTreeIllustrationPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final trunk = Paint()
      ..color = PedidoCertoTheme.primaryBlue.withValues(alpha: 0.35)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final nodeFill = Paint()
      ..color = PedidoCertoTheme.primaryBlue.withValues(alpha: 0.07)
      ..style = PaintingStyle.fill;
    final nodeStroke = Paint()
      ..color = PedidoCertoTheme.primaryBlue.withValues(alpha: 0.28)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;

    final x0 = size.width * 0.14;
    final xArm = size.width * 0.32;
    final top = size.height * 0.1;
    final bot = size.height * 0.9;
    canvas.drawLine(Offset(x0, top), Offset(x0, bot), trunk);

    final ys = [size.height * 0.26, size.height * 0.5, size.height * 0.74];
    final widths = [0.52, 0.58, 0.54];
    for (var i = 0; i < ys.length; i++) {
      final y = ys[i];
      final yc = y;
      canvas.drawLine(Offset(x0, yc), Offset(xArm, yc), trunk);
      final w = size.width * widths[i];
      final h = size.height * 0.2;
      final r = RRect.fromRectAndRadius(
        Rect.fromLTWH(xArm + 2, yc - h / 2, w, h),
        const Radius.circular(6),
      );
      canvas.drawRRect(r, nodeFill);
      canvas.drawRRect(r, nodeStroke);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

Widget _cabecalhoVisualOrganograma(ThemeData theme) {
  return Padding(
    padding: const EdgeInsets.fromLTRB(2, 4, 2, 18),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: 76,
          height: 54,
          child: CustomPaint(painter: _MiniTreeIllustrationPainter()),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Estrutura organizacional',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.2,
                  color: const Color(0xFF111827),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Toque em cada nível para expandir. À direita: incluir, editar ou alterar vínculos.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

Widget _vinculoCaption(ThemeData theme, String texto) {
  return Text(
    texto,
    style: theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.92),
      height: 1.3,
      fontWeight: FontWeight.w500,
    ),
    maxLines: 2,
    overflow: TextOverflow.ellipsis,
  );
}

/// Título com checkbox opcional (modo seleção em lote).
Widget _tituloSecretariaOuFilho(
  ThemeData theme,
  String nome, {
  required String? loteKey,
  required bool modoSelecaoLote,
  required Set<String> selecionadosLote,
  required void Function(String key, bool selected)? onToggleSelecaoLote,
}) {
  final style = theme.textTheme.titleSmall
      ?.copyWith(fontWeight: FontWeight.w600, height: 1.25);
  if (loteKey != null && modoSelecaoLote && onToggleSelecaoLote != null) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Checkbox(
          visualDensity: VisualDensity.compact,
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          value: selecionadosLote.contains(loteKey),
          onChanged: (v) => onToggleSelecaoLote(loteKey, v ?? false),
        ),
        Expanded(
          child: Text(
            nome,
            style: style,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
  return Text(nome, style: style);
}

/// Organograma em formato de conjuntos e subconjuntos expansíveis (lista vertical que "explode" ao clicar).
class OrganogramaTreeExpansivel extends StatelessWidget {
  const OrganogramaTreeExpansivel({
    super.key,
    required this.data,
    required this.governoRepo,
    required this.unidadeRepo,
    this.modoSelecaoLote = false,
    this.selecionadosLote = const {},
    this.onToggleSelecaoLote,
    this.somenteLeitura = false,
    this.onGovernoEdit,
    this.onAddSecretaria,
    this.onAddFilhoSecretaria,
    this.onSecretariaEdit,
    this.onAdjuntaEdit,
    this.onUnidadeEdit,
    this.onSetorAdd,
    this.onSetorEdit,
    this.onAlterarVinculoSecretaria,
    this.onAlterarVinculoAdjunta,
    this.onAlterarVinculoUnidade,
    this.onAlterarVinculoSetor,
    this.onGalpaoEdit,
    this.onGalpaoDelete,
  });

  final OrganogramaData data;
  final GovernoRepository governoRepo;
  final UnidadeHospitalarRepository unidadeRepo;
  /// Quando ativo, exibe caixas de seleção para vínculo em lote (adjuntas, unidades, secretarias, setores).
  final bool modoSelecaoLote;
  final Set<String> selecionadosLote;
  final void Function(String key, bool selected)? onToggleSelecaoLote;
  /// Quando true, exibe aviso e oculta ações (callbacks devem ser null).
  final bool somenteLeitura;
  final VoidCallback? onGovernoEdit;
  final VoidCallback? onAddSecretaria;
  final void Function(SecretariaModel)? onAddFilhoSecretaria;
  final void Function(SecretariaModel)? onSecretariaEdit;
  final void Function(SecretariaAdjuntaModel)? onAdjuntaEdit;
  final void Function(UnidadeHospitalarModel)? onUnidadeEdit;
  final void Function(String parentId, bool isAdjunta)? onSetorAdd;
  final void Function(SetorModel)? onSetorEdit;
  final void Function(SecretariaModel)? onAlterarVinculoSecretaria;
  final void Function(SecretariaAdjuntaModel)? onAlterarVinculoAdjunta;
  final void Function(UnidadeHospitalarModel)? onAlterarVinculoUnidade;
  final void Function(SetorModel)? onAlterarVinculoSetor;
  final void Function(GalpaoModel)? onGalpaoEdit;
  final void Function(GalpaoModel)? onGalpaoDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final gov = data.governo;
    final nomeSecretariaPorId = <String, String>{
      for (final s in data.secretarias)
        if (s.id != null) s.id!: s.nome,
    };
    final govLogo = gov.logoUrl != null && gov.logoUrl!.isNotEmpty
        ? governoRepo.logoPublicUrl(gov.logoUrl)
        : null;

    return ListView(
      addRepaintBoundaries: true,
      addAutomaticKeepAlives: false,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        _cabecalhoVisualOrganograma(theme),
        if (somenteLeitura)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Material(
              color: theme.colorScheme.primaryContainer.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.visibility_outlined,
                        color: theme.colorScheme.primary, size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Modo visualização. Inclusões, edições e alteração de vínculos são permitidas apenas para administradores.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          height: 1.35,
                          color: theme.colorScheme.onPrimaryContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        if (modoSelecaoLote && onToggleSelecaoLote != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Material(
              color: theme.colorScheme.tertiaryContainer.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.touch_app_outlined,
                        color: theme.colorScheme.tertiary, size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Marque adjuntas, unidades, secretarias ou setores; use '
                        '“Todos os setores” para selecionar todos de uma vez; depois '
                        '“Vincular a…” na barra. '
                        'Não misture tipos na mesma seleção (ex.: não combine secretaria com unidade).',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          height: 1.35,
                          color: theme.colorScheme.onTertiaryContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        RepaintBoundary(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: theme.colorScheme.outline.withValues(alpha: 0.14),
              ),
            ),
            child: Theme(
              data: theme.copyWith(dividerColor: Colors.transparent),
              child: Material(
                color: Colors.transparent,
                clipBehavior: Clip.antiAlias,
                child: ExpansionTile(
                  initiallyExpanded: true,
                  controlAffinity: ListTileControlAffinity.leading,
                  tilePadding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  childrenPadding:
                      const EdgeInsets.fromLTRB(8, 0, 8, 10),
                  shape: const RoundedRectangleBorder(
                    side: BorderSide.none,
                  ),
                  collapsedShape: const RoundedRectangleBorder(
                    side: BorderSide.none,
                  ),
                  leading: SizedBox(
                    width: 46,
                    height: 46,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: PedidoCertoTheme.primaryBlue.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: govLogo != null && govLogo.isNotEmpty
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image.network(
                                govLogo,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => const Icon(
                                  Icons.account_balance_outlined,
                                  color: PedidoCertoTheme.primaryBlue,
                                  size: 26,
                                ),
                              ),
                            )
                          : const Icon(
                              Icons.account_balance_outlined,
                              color: PedidoCertoTheme.primaryBlue,
                              size: 26,
                            ),
                    ),
                  ),
                  title: Text(
                    gov.nome,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      height: 1.25,
                      letterSpacing: -0.2,
                    ),
                  ),
                  subtitle: gov.sigla != null && gov.sigla!.isNotEmpty
                      ? Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            gov.sigla!,
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        )
                      : null,
                  trailing: _rowAcoesOrganograma(theme, [
                    if (onAddSecretaria != null)
                      _acaoOrganograma(
                        theme,
                        icon: Icons.add_rounded,
                        onPressed: onAddSecretaria,
                        tooltip: 'Adicionar secretaria',
                      ),
                    if (onGovernoEdit != null)
                      _acaoOrganograma(
                        theme,
                        icon: Icons.edit_outlined,
                        onPressed: onGovernoEdit,
                        tooltip: 'Editar',
                      ),
                  ]),
                  children: data.secretarias.isEmpty
                ? [
                    ListTile(
                        title: Text('Nenhuma secretaria',
                            style: theme.textTheme.bodySmall
                                ?.copyWith(color: theme.colorScheme.outline)))
                  ]
                : data.secretarias
                    .map((s) => _SecretariaTile(
                          data: data,
                          secretaria: s,
                          adjuntas: data.adjuntasBySecretaria[s.id] ?? [],
                          unidades: data.unidadesBySecretaria[s.id] ?? [],
                          galpoes: data.galpoesBySecretaria[s.id] ?? [],
                          nomeSecretariaPorId: nomeSecretariaPorId,
                          setoresByAdjunta: data.setoresByAdjunta,
                          setoresByUnidade: data.setoresByUnidade,
                          governoNome: gov.nome,
                          unidadeRepo: unidadeRepo,
                          modoSelecaoLote: modoSelecaoLote,
                          selecionadosLote: selecionadosLote,
                          onToggleSelecaoLote: onToggleSelecaoLote,
                          onAddFilho: onAddFilhoSecretaria,
                          onEdit: onSecretariaEdit,
                          onAlterarVinculo: onAlterarVinculoSecretaria,
                          onAdjuntaEdit: onAdjuntaEdit,
                          onUnidadeEdit: onUnidadeEdit,
                          onSetorAdd: onSetorAdd,
                          onSetorEdit: onSetorEdit,
                          onAlterarVinculoAdjunta: onAlterarVinculoAdjunta,
                          onAlterarVinculoUnidade: onAlterarVinculoUnidade,
                          onAlterarVinculoSetor: onAlterarVinculoSetor,
                          onGalpaoEdit: onGalpaoEdit,
                          onGalpaoDelete: onGalpaoDelete,
                        ))
                    .toList(),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SecretariaTile extends StatelessWidget {
  const _SecretariaTile({
    required this.data,
    required this.secretaria,
    required this.adjuntas,
    required this.unidades,
    required this.galpoes,
    required this.nomeSecretariaPorId,
    required this.setoresByAdjunta,
    required this.setoresByUnidade,
    required this.governoNome,
    required this.unidadeRepo,
    this.modoSelecaoLote = false,
    this.selecionadosLote = const {},
    this.onToggleSelecaoLote,
    this.onAddFilho,
    this.onEdit,
    this.onAlterarVinculo,
    this.onAdjuntaEdit,
    this.onUnidadeEdit,
    this.onSetorAdd,
    this.onSetorEdit,
    this.onAlterarVinculoAdjunta,
    this.onAlterarVinculoUnidade,
    this.onAlterarVinculoSetor,
    this.onGalpaoEdit,
    this.onGalpaoDelete,
  });

  final OrganogramaData data;
  final SecretariaModel secretaria;
  final List<SecretariaAdjuntaModel> adjuntas;
  final List<UnidadeHospitalarModel> unidades;
  final List<GalpaoModel> galpoes;
  final Map<String, String> nomeSecretariaPorId;
  final Map<String, List<SetorModel>> setoresByAdjunta;
  final Map<String, List<SetorModel>> setoresByUnidade;
  final String governoNome;
  final UnidadeHospitalarRepository unidadeRepo;
  final bool modoSelecaoLote;
  final Set<String> selecionadosLote;
  final void Function(String key, bool selected)? onToggleSelecaoLote;
  final void Function(SecretariaModel)? onAddFilho;
  final void Function(SecretariaModel)? onEdit;
  final void Function(SecretariaModel)? onAlterarVinculo;
  final void Function(SecretariaAdjuntaModel)? onAdjuntaEdit;
  final void Function(UnidadeHospitalarModel)? onUnidadeEdit;
  final void Function(String, bool)? onSetorAdd;
  final void Function(SetorModel)? onSetorEdit;
  final void Function(SecretariaAdjuntaModel)? onAlterarVinculoAdjunta;
  final void Function(UnidadeHospitalarModel)? onAlterarVinculoUnidade;
  final void Function(SetorModel)? onAlterarVinculoSetor;
  final void Function(GalpaoModel)? onGalpaoEdit;
  final void Function(GalpaoModel)? onGalpaoDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (secretaria.isCentroLogisticoOrganograma) {
      return _buildCentroLogistico(context, theme);
    }
    final filhos = <Widget>[
      ...adjuntas.map((a) => _FilhoTile(
            tipo: 'Secretaria Adjunta',
            titulo: a.nome,
            subtitulo: a.sigla,
            vinculadoA: secretaria.nome,
            setores: setoresByAdjunta[a.id] ?? [],
            loteKey: a.id != null ? 'adjunta:${a.id}' : null,
            modoSelecaoLote: modoSelecaoLote,
            selecionadosLote: selecionadosLote,
            onToggleSelecaoLote: onToggleSelecaoLote,
            onEdit: a.id != null ? () => onAdjuntaEdit?.call(a) : null,
            onSetorAdd:
                a.id != null ? () => onSetorAdd?.call(a.id!, true) : null,
            onAlterarVinculo: onAlterarVinculoAdjunta != null
                ? () => onAlterarVinculoAdjunta!(a)
                : null,
            onSetorEdit: onSetorEdit,
            onAlterarVinculoSetor: onAlterarVinculoSetor,
          )),
      ...unidades.map((u) {
        final logoUrl = u.logoUrl != null && u.logoUrl!.isNotEmpty
            ? unidadeRepo.logoPublicUrl(u.logoUrl)
            : null;
        return _FilhoTile(
          tipo: 'Unidade',
          titulo: u.nome,
          subtitulo: u.cnes ?? u.municipio ?? u.sigla,
          logoUrl: logoUrl,
          vinculadoA: _rotuloVinculoUnidade(secretaria, u, data),
          setores: setoresByUnidade[u.id] ?? [],
          loteKey: u.id != null ? 'unidade:${u.id}' : null,
          modoSelecaoLote: modoSelecaoLote,
          selecionadosLote: selecionadosLote,
          onToggleSelecaoLote: onToggleSelecaoLote,
          onEdit: u.id != null ? () => onUnidadeEdit?.call(u) : null,
          onSetorAdd:
              u.id != null ? () => onSetorAdd?.call(u.id!, false) : null,
          onAlterarVinculo: onAlterarVinculoUnidade != null
              ? () => onAlterarVinculoUnidade!(u)
              : null,
          onSetorEdit: onSetorEdit,
          onAlterarVinculoSetor: onAlterarVinculoSetor,
        );
      }),
    ];
    if (filhos.isEmpty) {
      filhos.add(ListTile(
        dense: true,
        title: Text('Nenhuma Secretaria Adjunta ou Unidade',
            style: theme.textTheme.bodySmall
                ?.copyWith(color: theme.colorScheme.outline)),
      ));
    }

    return RepaintBoundary(
      child: Padding(
        padding: const EdgeInsets.only(left: 10, right: 0, bottom: 8),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: theme.colorScheme.outline.withValues(alpha: 0.12),
            ),
          ),
          child: Theme(
            data: theme.copyWith(dividerColor: Colors.transparent),
            child: Material(
              color: Colors.transparent,
              clipBehavior: Clip.antiAlias,
              child: ExpansionTile(
                controlAffinity: ListTileControlAffinity.leading,
                tilePadding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                childrenPadding: const EdgeInsets.fromLTRB(6, 0, 6, 6),
                shape: const RoundedRectangleBorder(side: BorderSide.none),
                collapsedShape:
                    const RoundedRectangleBorder(side: BorderSide.none),
                leading: SizedBox(
                  width: 40,
                  height: 40,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary.withValues(alpha: 0.09),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.work_outline_rounded,
                      color: theme.colorScheme.primary,
                      size: 22,
                    ),
                  ),
                ),
                title: _tituloSecretariaOuFilho(
                  theme,
                  secretaria.nome,
                  loteKey: secretaria.id != null
                      ? 'secretaria:${secretaria.id}'
                      : null,
                  modoSelecaoLote: modoSelecaoLote,
                  selecionadosLote: selecionadosLote,
                  onToggleSelecaoLote: onToggleSelecaoLote,
                ),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: _vinculoCaption(theme, 'Vinculado a: $governoNome'),
                ),
                trailing: _rowAcoesOrganograma(theme, [
                  if (onAddFilho != null)
                    _acaoOrganograma(
                      theme,
                      icon: Icons.add_rounded,
                      onPressed: () => onAddFilho!(secretaria),
                      tooltip: 'Adicionar adjunta ou unidade',
                    ),
                  if (onEdit != null)
                    _acaoOrganograma(
                      theme,
                      icon: Icons.edit_outlined,
                      onPressed: () => onEdit!(secretaria),
                      tooltip: 'Editar',
                    ),
                  if (onAlterarVinculo != null)
                    _acaoOrganograma(
                      theme,
                      icon: Icons.swap_horiz_rounded,
                      onPressed: () => onAlterarVinculo!(secretaria),
                      tooltip: 'Alterar vínculo',
                    ),
                ]),
                children: filhos,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCentroLogistico(BuildContext context, ThemeData theme) {
    final filhosGalpao = <Widget>[
      ...galpoes.map(
        (g) => _GalpaoTile(
          galpao: g,
          nomeSecretariaPorId: nomeSecretariaPorId,
          onEdit: onGalpaoEdit != null ? () => onGalpaoEdit!(g) : null,
          onDelete: onGalpaoDelete != null ? () => onGalpaoDelete!(g) : null,
        ),
      ),
    ];
    if (filhosGalpao.isEmpty) {
      filhosGalpao.add(ListTile(
        dense: true,
        title: Text(
          'Nenhum galpão cadastrado',
          style: theme.textTheme.bodySmall
              ?.copyWith(color: theme.colorScheme.outline),
        ),
      ));
    }

    return RepaintBoundary(
      child: Padding(
        padding: const EdgeInsets.only(left: 10, right: 0, bottom: 8),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: PedidoCertoTheme.successGreen.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: PedidoCertoTheme.successGreen.withValues(alpha: 0.22),
            ),
          ),
          child: Theme(
            data: theme.copyWith(dividerColor: Colors.transparent),
            child: Material(
              color: Colors.transparent,
              clipBehavior: Clip.antiAlias,
              child: ExpansionTile(
                controlAffinity: ListTileControlAffinity.leading,
                tilePadding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                childrenPadding: const EdgeInsets.fromLTRB(6, 0, 6, 6),
                shape: const RoundedRectangleBorder(side: BorderSide.none),
                collapsedShape:
                    const RoundedRectangleBorder(side: BorderSide.none),
                leading: SizedBox(
                  width: 40,
                  height: 40,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color:
                          PedidoCertoTheme.successGreen.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.warehouse_outlined,
                      color: PedidoCertoTheme.successGreen,
                      size: 22,
                    ),
                  ),
                ),
                title: _tituloSecretariaOuFilho(
                  theme,
                  secretaria.nome,
                  loteKey: secretaria.id != null
                      ? 'secretaria:${secretaria.id}'
                      : null,
                  modoSelecaoLote: modoSelecaoLote,
                  selecionadosLote: selecionadosLote,
                  onToggleSelecaoLote: onToggleSelecaoLote,
                ),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Galpões (sem adjuntas/unidades)',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      _vinculoCaption(theme, 'Vinculado a: $governoNome'),
                    ],
                  ),
                ),
                trailing: _rowAcoesOrganograma(theme, [
                  if (onAddFilho != null)
                    _acaoOrganograma(
                      theme,
                      icon: Icons.add_rounded,
                      onPressed: () => onAddFilho!(secretaria),
                      tooltip: 'Adicionar galpão',
                    ),
                  if (onEdit != null)
                    _acaoOrganograma(
                      theme,
                      icon: Icons.edit_outlined,
                      onPressed: () => onEdit!(secretaria),
                      tooltip: 'Editar',
                    ),
                  if (onAlterarVinculo != null)
                    _acaoOrganograma(
                      theme,
                      icon: Icons.swap_horiz_rounded,
                      onPressed: () => onAlterarVinculo!(secretaria),
                      tooltip: 'Alterar vínculo',
                    ),
                ]),
                children: filhosGalpao,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GalpaoTile extends StatelessWidget {
  const _GalpaoTile({
    required this.galpao,
    required this.nomeSecretariaPorId,
    this.onEdit,
    this.onDelete,
  });

  final GalpaoModel galpao;
  final Map<String, String> nomeSecretariaPorId;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final vNome = galpao.vinculoSecretariaId != null
        ? nomeSecretariaPorId[galpao.vinculoSecretariaId!]
        : null;
    final superTxt = galpao.vinculoSuperintendencia?.trim();

    return Padding(
      padding: const EdgeInsets.only(left: 6, right: 2, bottom: 6),
      child: Material(
        color: theme.colorScheme.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(
            color: theme.colorScheme.outline.withValues(alpha: 0.1),
          ),
        ),
        child: ListTile(
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          leading: SizedBox(
            width: 38,
            height: 38,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withValues(alpha: 0.07),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(
                Icons.inventory_2_outlined,
                color: theme.colorScheme.primary,
                size: 20,
              ),
            ),
          ),
          title: Text(
            'Galpão ${galpao.numero}',
            style: theme.textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.w600, letterSpacing: -0.1),
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 4),
              Text(
                'Tipo de armazenamento: ${galpao.tipoArmazenamento}',
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w500,
                ),
              ),
              if (vNome != null && vNome.isNotEmpty) ...[
                const SizedBox(height: 4),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.account_balance,
                        size: 15, color: theme.colorScheme.onSurfaceVariant),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Vinculado à secretaria: $vNome',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w500,
                          height: 1.25,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              if (superTxt != null && superTxt.isNotEmpty) ...[
                const SizedBox(height: 4),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.apartment,
                        size: 15, color: theme.colorScheme.onSurfaceVariant),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Superintendência / setor: $superTxt',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w500,
                          height: 1.25,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
          isThreeLine: true,
          trailing: _rowAcoesOrganograma(theme, [
            if (onEdit != null)
              _acaoOrganograma(
                theme,
                icon: Icons.edit_outlined,
                onPressed: onEdit,
                tooltip: 'Editar galpão',
              ),
            if (onDelete != null)
              _acaoOrganograma(
                theme,
                icon: Icons.delete_outline_rounded,
                onPressed: onDelete,
                tooltip: 'Excluir galpão',
                iconColor: theme.colorScheme.error,
              ),
          ]),
        ),
      ),
    );
  }
}

class _FilhoTile extends StatelessWidget {
  const _FilhoTile({
    required this.tipo,
    required this.titulo,
    this.subtitulo,
    this.logoUrl,
    required this.vinculadoA,
    required this.setores,
    this.loteKey,
    this.modoSelecaoLote = false,
    this.selecionadosLote = const {},
    this.onToggleSelecaoLote,
    this.onEdit,
    this.onSetorAdd,
    this.onAlterarVinculo,
    this.onSetorEdit,
    this.onAlterarVinculoSetor,
  });

  final String tipo;
  final String titulo;
  final String? subtitulo;
  final String? logoUrl;
  final String vinculadoA;
  final List<SetorModel> setores;
  final String? loteKey;
  final bool modoSelecaoLote;
  final Set<String> selecionadosLote;
  final void Function(String key, bool selected)? onToggleSelecaoLote;
  final VoidCallback? onEdit;
  final VoidCallback? onSetorAdd;
  final VoidCallback? onAlterarVinculo;
  final void Function(SetorModel)? onSetorEdit;
  final void Function(SetorModel)? onAlterarVinculoSetor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final setorTiles = <Widget>[
      ...setores.map((s) => Padding(
            padding: const EdgeInsets.only(left: 36),
            child: ListTile(
              dense: true,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              leading: SizedBox(
                width: 32,
                height: 32,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: theme.colorScheme.outline.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.folder_outlined,
                    size: 18,
                    color: theme.colorScheme.primary.withValues(alpha: 0.85),
                  ),
                ),
              ),
              title: modoSelecaoLote &&
                      onToggleSelecaoLote != null &&
                      s.id != null
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Checkbox(
                          visualDensity: VisualDensity.compact,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          value: selecionadosLote.contains('setor:${s.id}'),
                          onChanged: (v) => onToggleSelecaoLote!(
                              'setor:${s.id}', v ?? false),
                        ),
                        Expanded(
                          child: Text(
                            s.nome,
                            style: theme.textTheme.bodyMedium
                                ?.copyWith(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    )
                  : Text(
                      s.nome,
                      style: theme.textTheme.bodyMedium
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: _vinculoCaption(theme, 'Vinculado a: $titulo'),
              ),
              trailing: _rowAcoesOrganograma(theme, [
                if (onSetorEdit != null)
                  _acaoOrganograma(
                    theme,
                    icon: Icons.edit_outlined,
                    onPressed: () => onSetorEdit!(s),
                    tooltip: 'Editar',
                  ),
                if (onAlterarVinculoSetor != null)
                  _acaoOrganograma(
                    theme,
                    icon: Icons.swap_horiz_rounded,
                    onPressed: () => onAlterarVinculoSetor!(s),
                    tooltip: 'Alterar vínculo',
                  ),
              ]),
            ),
          ))
    ];
    if (setorTiles.isEmpty) {
      setorTiles.add(Padding(
        padding: const EdgeInsets.only(left: 36),
        child: ListTile(
          dense: true,
          title: Text(
            'Nenhum setor',
            style: theme.textTheme.bodySmall
                ?.copyWith(color: theme.colorScheme.outline),
          ),
          trailing: onSetorAdd != null
              ? _acaoOrganograma(
                  theme,
                  icon: Icons.add_rounded,
                  onPressed: onSetorAdd,
                  tooltip: 'Adicionar setor',
                )
              : null,
        ),
      ));
    } else if (onSetorAdd != null) {
      setorTiles.add(Padding(
        padding: const EdgeInsets.only(left: 36),
        child: ListTile(
          dense: true,
          leading: Icon(Icons.add_rounded,
              size: 20, color: theme.colorScheme.primary),
          title: Text(
            'Adicionar setor',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
          onTap: onSetorAdd,
        ),
      ));
    }

    Widget leadingFilho;
    if (logoUrl != null && logoUrl!.isNotEmpty) {
      leadingFilho = SizedBox(
        width: 40,
        height: 40,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.network(
            logoUrl!,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => DecoratedBox(
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withValues(alpha: 0.09),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                Icons.local_hospital_outlined,
                color: theme.colorScheme.primary,
                size: 22,
              ),
            ),
          ),
        ),
      );
    } else {
      leadingFilho = SizedBox(
        width: 40,
        height: 40,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: theme.colorScheme.secondary.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(
            tipo == 'Secretaria Adjunta'
                ? Icons.folder_special_outlined
                : Icons.local_hospital_outlined,
            color: theme.colorScheme.secondary,
            size: 22,
          ),
        ),
      );
    }

    return RepaintBoundary(
      child: Padding(
        padding: const EdgeInsets.only(left: 10, right: 0, bottom: 6),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: theme.colorScheme.outline.withValues(alpha: 0.1),
            ),
          ),
          child: Theme(
            data: theme.copyWith(dividerColor: Colors.transparent),
            child: Material(
              color: Colors.transparent,
              clipBehavior: Clip.antiAlias,
              child: ExpansionTile(
                controlAffinity: ListTileControlAffinity.leading,
                tilePadding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                childrenPadding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
                shape: const RoundedRectangleBorder(side: BorderSide.none),
                collapsedShape:
                    const RoundedRectangleBorder(side: BorderSide.none),
                leading: leadingFilho,
                title: _tituloSecretariaOuFilho(
                  theme,
                  titulo,
                  loteKey: loteKey,
                  modoSelecaoLote: modoSelecaoLote,
                  selecionadosLote: selecionadosLote,
                  onToggleSelecaoLote: onToggleSelecaoLote,
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (subtitulo != null && subtitulo!.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          subtitulo!,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    _vinculoCaption(theme, 'Vinculado a: $vinculadoA'),
                  ],
                ),
                trailing: _rowAcoesOrganograma(theme, [
                  if (onEdit != null)
                    _acaoOrganograma(
                      theme,
                      icon: Icons.edit_outlined,
                      onPressed: onEdit,
                      tooltip: 'Editar',
                    ),
                  if (onAlterarVinculo != null)
                    _acaoOrganograma(
                      theme,
                      icon: Icons.swap_horiz_rounded,
                      onPressed: onAlterarVinculo,
                      tooltip: 'Alterar vínculo',
                    ),
                ]),
                children: setorTiles,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

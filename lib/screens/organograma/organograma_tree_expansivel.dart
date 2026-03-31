import 'package:flutter/material.dart';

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
Widget _rowAcoesOrganograma(List<Widget> children) {
  if (children.isEmpty) return const SizedBox.shrink();
  return Row(mainAxisSize: MainAxisSize.min, children: children);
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
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      children: [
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
          child: Card(
            margin: EdgeInsets.zero,
            elevation: 1,
            clipBehavior: Clip.antiAlias,
            child: ExpansionTile(
            initiallyExpanded: true,
            controlAffinity: ListTileControlAffinity.leading,
            tilePadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            childrenPadding: const EdgeInsets.only(bottom: 8),
            leading: CircleAvatar(
              backgroundColor: theme.colorScheme.primaryContainer,
              child: govLogo != null && govLogo.isNotEmpty
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: Image.network(govLogo,
                          width: 36,
                          height: 36,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Icon(
                              Icons.account_balance,
                              color: theme.colorScheme.onPrimaryContainer)),
                    )
                  : Icon(Icons.account_balance,
                      color: theme.colorScheme.onPrimaryContainer),
            ),
            title: Text(gov.nome,
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold, height: 1.25)),
            subtitle: gov.sigla != null && gov.sigla!.isNotEmpty
                ? Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      gov.sigla!,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  )
                : null,
            trailing: _rowAcoesOrganograma([
                if (onAddSecretaria != null)
                  IconButton(
                      icon: const Icon(Icons.add_circle_outline),
                      onPressed: onAddSecretaria,
                      tooltip: 'Adicionar Secretaria',
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(minWidth: 40, minHeight: 40)),
                if (onGovernoEdit != null)
                  IconButton(
                      icon: const Icon(Icons.edit_outlined),
                      onPressed: onGovernoEdit,
                      tooltip: 'Editar',
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(minWidth: 40, minHeight: 40)),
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
        padding: const EdgeInsets.only(left: 8, right: 0, bottom: 6),
        child: Card(
          margin: EdgeInsets.zero,
          elevation: 0.5,
          clipBehavior: Clip.antiAlias,
          child: ExpansionTile(
          controlAffinity: ListTileControlAffinity.leading,
          tilePadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          childrenPadding: const EdgeInsets.only(bottom: 4),
          leading: Icon(Icons.business_center,
              color: theme.colorScheme.primary, size: 26),
          title: _tituloSecretariaOuFilho(
            theme,
            secretaria.nome,
            loteKey:
                secretaria.id != null ? 'secretaria:${secretaria.id}' : null,
            modoSelecaoLote: modoSelecaoLote,
            selecionadosLote: selecionadosLote,
            onToggleSelecaoLote: onToggleSelecaoLote,
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.link,
                    size: 16, color: theme.colorScheme.onSurfaceVariant),
                const SizedBox(width: 6),
                Expanded(
                    child: Text(
                  'Vinculado a: $governoNome',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w500,
                    height: 1.3,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                )),
              ],
            ),
          ),
          trailing: _rowAcoesOrganograma([
              if (onAddFilho != null)
                IconButton(
                    icon: const Icon(Icons.add_circle_outline, size: 22),
                    onPressed: () => onAddFilho!(secretaria),
                    tooltip: 'Adicionar Adjunta ou Unidade',
                    visualDensity: VisualDensity.compact,
                    constraints:
                        const BoxConstraints(minWidth: 40, minHeight: 40)),
              if (onEdit != null)
                IconButton(
                    icon: const Icon(Icons.edit_outlined, size: 22),
                    onPressed: () => onEdit!(secretaria),
                    tooltip: 'Editar',
                    visualDensity: VisualDensity.compact,
                    constraints:
                        const BoxConstraints(minWidth: 40, minHeight: 40)),
              if (onAlterarVinculo != null)
                IconButton(
                    icon: const Icon(Icons.swap_horiz, size: 22),
                    onPressed: () => onAlterarVinculo!(secretaria),
                    tooltip: 'Alterar vínculo',
                    visualDensity: VisualDensity.compact,
                    constraints:
                        const BoxConstraints(minWidth: 40, minHeight: 40)),
            ]),
          children: filhos,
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
        padding: const EdgeInsets.only(left: 8, right: 0, bottom: 6),
        child: Card(
          margin: EdgeInsets.zero,
          elevation: 0.5,
          clipBehavior: Clip.antiAlias,
          color: theme.colorScheme.secondaryContainer.withValues(alpha: 0.25),
          child: ExpansionTile(
            controlAffinity: ListTileControlAffinity.leading,
            tilePadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            childrenPadding: const EdgeInsets.only(bottom: 4),
            leading: Icon(Icons.warehouse_outlined,
                color: theme.colorScheme.secondary, size: 28),
            title: _tituloSecretariaOuFilho(
              theme,
              secretaria.nome,
              loteKey:
                  secretaria.id != null ? 'secretaria:${secretaria.id}' : null,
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
                    'Centro logístico — filhos: galpões (não adjuntas/unidades)',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.link,
                          size: 16,
                          color: theme.colorScheme.onSurfaceVariant),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Vinculado a: $governoNome',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.w500,
                            height: 1.3,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            trailing: _rowAcoesOrganograma([
              if (onAddFilho != null)
                IconButton(
                  icon: const Icon(Icons.add_circle_outline, size: 22),
                  onPressed: () => onAddFilho!(secretaria),
                  tooltip: 'Adicionar galpão',
                  visualDensity: VisualDensity.compact,
                  constraints:
                      const BoxConstraints(minWidth: 40, minHeight: 40),
                ),
              if (onEdit != null)
                IconButton(
                  icon: const Icon(Icons.edit_outlined, size: 22),
                  onPressed: () => onEdit!(secretaria),
                  tooltip: 'Editar',
                  visualDensity: VisualDensity.compact,
                  constraints:
                      const BoxConstraints(minWidth: 40, minHeight: 40),
                ),
              if (onAlterarVinculo != null)
                IconButton(
                  icon: const Icon(Icons.swap_horiz, size: 22),
                  onPressed: () => onAlterarVinculo!(secretaria),
                  tooltip: 'Alterar vínculo',
                  visualDensity: VisualDensity.compact,
                  constraints:
                      const BoxConstraints(minWidth: 40, minHeight: 40),
                ),
            ]),
            children: filhosGalpao,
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
      padding: const EdgeInsets.only(left: 8, right: 4, bottom: 6),
      child: Material(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(10),
        child: ListTile(
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          leading: Icon(Icons.inventory_2_outlined,
              color: theme.colorScheme.primary, size: 26),
          title: Text(
            'Galpão ${galpao.numero}',
            style: theme.textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.w600),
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
          trailing: _rowAcoesOrganograma([
            if (onEdit != null)
              IconButton(
                icon: const Icon(Icons.edit_outlined, size: 22),
                onPressed: onEdit,
                tooltip: 'Editar galpão',
                visualDensity: VisualDensity.compact,
                constraints:
                    const BoxConstraints(minWidth: 38, minHeight: 38),
              ),
            if (onDelete != null)
              IconButton(
                icon: Icon(Icons.delete_outline,
                    size: 22, color: theme.colorScheme.error),
                onPressed: onDelete,
                tooltip: 'Excluir galpão',
                visualDensity: VisualDensity.compact,
                constraints:
                    const BoxConstraints(minWidth: 38, minHeight: 38),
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
            padding: const EdgeInsets.only(left: 48),
            child: ListTile(
              dense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              leading: Icon(Icons.folder_outlined,
                  size: 22, color: theme.colorScheme.primary),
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
                            style: theme.textTheme.bodyLarge
                                ?.copyWith(fontWeight: FontWeight.w500),
                          ),
                        ),
                      ],
                    )
                  : Text(s.nome,
                      style: theme.textTheme.bodyLarge
                          ?.copyWith(fontWeight: FontWeight.w500)),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(
                  children: [
                    Icon(Icons.link,
                        size: 14, color: theme.colorScheme.onSurfaceVariant),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Vinculado a: $titulo',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w500,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              trailing: _rowAcoesOrganograma([
                  if (onSetorEdit != null)
                    IconButton(
                        icon: const Icon(Icons.edit_outlined, size: 22),
                        onPressed: () => onSetorEdit!(s),
                        tooltip: 'Editar',
                        visualDensity: VisualDensity.compact,
                        constraints: const BoxConstraints(
                            minWidth: 38, minHeight: 38)),
                  if (onAlterarVinculoSetor != null)
                    IconButton(
                        icon: const Icon(Icons.swap_horiz, size: 22),
                        onPressed: () => onAlterarVinculoSetor!(s),
                        tooltip: 'Alterar vínculo',
                        visualDensity: VisualDensity.compact,
                        constraints: const BoxConstraints(
                            minWidth: 38, minHeight: 38)),
                ]),
            ),
          ))
    ];
    if (setorTiles.isEmpty) {
      setorTiles.add(Padding(
        padding: const EdgeInsets.only(left: 48),
        child: ListTile(
          dense: true,
          title: Text('Nenhum setor',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.outline)),
          trailing: onSetorAdd != null
              ? IconButton(
                  icon: const Icon(Icons.add, size: 20),
                  onPressed: onSetorAdd,
                  tooltip: 'Adicionar Setor')
              : null,
        ),
      ));
    } else if (onSetorAdd != null) {
      setorTiles.add(Padding(
        padding: const EdgeInsets.only(left: 48),
        child: ListTile(
          dense: true,
          leading: const Icon(Icons.add, size: 20),
          title: Text('Adicionar setor',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.primary)),
          onTap: onSetorAdd,
        ),
      ));
    }

    return RepaintBoundary(
      child: Padding(
        padding: const EdgeInsets.only(left: 12, right: 0, bottom: 4),
        child: Card(
          margin: EdgeInsets.zero,
          elevation: 0,
          color: theme.colorScheme.surfaceContainerLow.withValues(alpha: 0.65),
          child: ExpansionTile(
          controlAffinity: ListTileControlAffinity.leading,
          tilePadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 0),
          childrenPadding: const EdgeInsets.only(bottom: 4),
          leading: logoUrl != null && logoUrl!.isNotEmpty
              ? CircleAvatar(
                  radius: 18,
                  backgroundImage: NetworkImage(logoUrl!),
                  onBackgroundImageError: (_, __) {},
                  child: Icon(Icons.business,
                      size: 18, color: theme.colorScheme.onSurface))
              : Icon(
                  tipo == 'Secretaria Adjunta'
                      ? Icons.folder_special
                      : Icons.local_hospital,
                  color: theme.colorScheme.secondary,
                  size: 26),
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
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    subtitulo!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.link,
                      size: 15, color: theme.colorScheme.onSurfaceVariant),
                  const SizedBox(width: 6),
                  Expanded(
                      child: Text(
                    'Vinculado a: $vinculadoA',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w500,
                      height: 1.3,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  )),
                ],
              ),
            ],
          ),
          trailing: _rowAcoesOrganograma([
              if (onEdit != null)
                IconButton(
                    icon: const Icon(Icons.edit_outlined, size: 22),
                    onPressed: onEdit,
                    tooltip: 'Editar',
                    visualDensity: VisualDensity.compact,
                    constraints:
                        const BoxConstraints(minWidth: 38, minHeight: 38)),
              if (onAlterarVinculo != null)
                IconButton(
                    icon: const Icon(Icons.swap_horiz, size: 22),
                    onPressed: onAlterarVinculo,
                    tooltip: 'Alterar vínculo',
                    visualDensity: VisualDensity.compact,
                    constraints:
                        const BoxConstraints(minWidth: 38, minHeight: 38)),
            ]),
          children: setorTiles,
        ),
        ),
      ),
    );
  }
}

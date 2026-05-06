import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../modules/usuarios/models/usuario_model.dart';
import '../../../../modules/usuarios/repositories/usuario_repository.dart';
import '../../data/liminares_repository.dart';
import '../../data/sis_liminar_pastas_extras_prefs.dart';
import '../../domain/liminar_assessoramento_pastas.dart';
import '../../domain/liminar_busca_normalizar.dart';
import '../../domain/liminar_models.dart';
import '../sis_liminar_theme.dart';
import 'sis_liminar_insumo_padronizacao_page.dart';
import 'sis_liminar_setores_page.dart';
import 'sis_liminar_tjmt_comarcas_varas_page.dart';

class _AssessoresSnapshot {
  const _AssessoresSnapshot({required this.usuarios, this.setores});
  final List<UsuarioModel> usuarios;
  final List<LiminarSetor>? setores;
}

enum _PapelVinculo { assessorPasta, responsavelSetor }

/// Siglas dos setores de encaminhamento das pastas 1–5 (únicos elegíveis ao vínculo assessor/responsável aqui).
const _kSetoresRefPastasAssessoramento = <String>{
  'SAF',
  'ATCRUE',
  'HOME CARE',
  'CRIDAC',
  'NAJ',
};

String _siglaSetorNormalizada(String sigla) {
  return sigla.trim().toUpperCase().replaceAll(RegExp(r'\s+'), ' ');
}

bool _setorEhReferenciaPastaAssessoramento(LiminarSetor s) {
  if (s.assessoramentoPasta != null) return true;
  return _kSetoresRefPastasAssessoramento
      .contains(_siglaSetorNormalizada(s.sigla));
}

/// Pesquisa por várias palavras em qualquer ordem; ignora acentos.
bool _usuarioCombinaFiltroAssessor(UsuarioModel u, String filtro) {
  return liminarFraseContemTokensBusca(
    [
      u.nome,
      if (u.email != null && u.email!.isNotEmpty) u.email!,
      if (u.cargo != null && u.cargo!.isNotEmpty) u.cargo!,
    ].join(' '),
    filtro,
  );
}

/// Um vínculo deste usuário em um setor (pode haver dois por setor: assessor + responsável).
typedef _VinculoUsuarioSetor = ({LiminarSetor setor, _PapelVinculo papel});

List<_VinculoUsuarioSetor> _vinculosDoUsuario(
    String uid, List<LiminarSetor> setores) {
  final out = <_VinculoUsuarioSetor>[];
  for (final s in setores) {
    if (s.assessoresPastaUsuarioIds.contains(uid)) {
      out.add((setor: s, papel: _PapelVinculo.assessorPasta));
    }
    if (s.responsaveisSetorUsuarioIds.contains(uid)) {
      out.add((setor: s, papel: _PapelVinculo.responsavelSetor));
    }
  }
  out.sort((a, b) {
    final c = a.setor.sigla.compareTo(b.setor.sigla);
    if (c != 0) return c;
    return a.papel.index.compareTo(b.papel.index);
  });
  return out;
}

String _rotuloChipVinculo(LiminarSetor s, _PapelVinculo papel) {
  final papelTxt = papel == _PapelVinculo.assessorPasta
      ? 'Assessor da pasta'
      : 'Responsável do setor';
  final p = s.assessoramentoPasta;
  final onde = p != null ? '${s.sigla} · Pasta $p' : s.sigla;
  return '$papelTxt · $onde';
}

/// Preferências locais do módulo + referência aos usuários do sistema (Macro Sigma-H).
class SisLiminarConfiguracoesPage extends StatefulWidget {
  const SisLiminarConfiguracoesPage({
    super.key,
    this.repo,
    this.usuarioLogado,
    this.onGerenteModuloAlterado,
  });

  final LiminaresRepository? repo;

  /// Quem está na tela (admin global ou admin do módulo jurídico).
  final UsuarioModel? usuarioLogado;

  /// Após gravar perfis de módulo no servidor ([UsuarioModel.sisLiminarGerenteModulo] / administrativo).
  final VoidCallback? onGerenteModuloAlterado;

  @override
  State<SisLiminarConfiguracoesPage> createState() =>
      _SisLiminarConfiguracoesPageState();
}

class _SisLiminarConfiguracoesPageState
    extends State<SisLiminarConfiguracoesPage> {
  String _antec = '24';
  bool e = true, u = true, el = true;
  bool just = true;
  bool logAlt = true, maskCpf = true, logExp = true, restr = true, rbac = false;

  static const _maxContent = 1520.0;

  late Future<_AssessoresSnapshot> _futureAssessores;
  late final TextEditingController _ctrlFiltroAssessores = TextEditingController();
  List<LiminarPastaExtra> _pastasExtras = [];

  @override
  void initState() {
    super.initState();
    _futureAssessores = _carregarAssessoresSnapshot();
    _carregarPastasExtras();
  }

  Future<void> _carregarPastasExtras() async {
    final l = await SisLiminarPastasExtrasPrefs.load();
    if (!mounted) return;
    setState(() => _pastasExtras = l);
    LiminarPastasCatalog.setExtras(l);
  }

  Future<void> _persistirPastasExtras(List<LiminarPastaExtra> list) async {
    await SisLiminarPastasExtrasPrefs.save(list);
    if (!mounted) return;
    setState(() => _pastasExtras = List.from(LiminarPastasCatalog.extras));
  }

  @override
  void dispose() {
    _ctrlFiltroAssessores.dispose();
    super.dispose();
  }

  Future<_AssessoresSnapshot> _carregarAssessoresSnapshot() async {
    final usuarios = await UsuarioRepository().getUsuarios();
    if (widget.repo == null) {
      return _AssessoresSnapshot(usuarios: usuarios, setores: null);
    }
    final setores =
        await widget.repo!.listarSetoresLiminar(apenasAtivos: false);
    return _AssessoresSnapshot(usuarios: usuarios, setores: setores);
  }

  void _recarregarAssessoresSnapshot() {
    setState(() {
      _futureAssessores = _carregarAssessoresSnapshot();
    });
  }

  String _rotuloSetorLista(LiminarSetor s) {
    final p = s.assessoramentoPasta;
    if (p == null) return '${s.sigla} · pasta não definida';
    return '${s.sigla} · Pasta $p';
  }

  Future<void> _abrirEscolhaSetorEIncluir(
    BuildContext context,
    UsuarioModel usuario,
    List<LiminarSetor> setores,
    _PapelVinculo papel,
  ) async {
    final setoresFiltrados =
        setores.where(_setorEhReferenciaPastaAssessoramento).toList();
    if (setoresFiltrados.isEmpty) {
      _snackAviso(
        context,
        'Nenhum setor elegível: cadastre SAF, ATCRUE, HOME CARE, CRIDAC ou NAJ, '
        'ou defina «pasta de assessoramento» em um setor em «Gerenciar setores e assessores».',
      );
      return;
    }
    final uid = usuario.id;
    if (uid == null || uid.isEmpty) {
      _snackAviso(context, 'Usuário sem ID válido.');
      return;
    }

    final escolhido = await showModalBottomSheet<LiminarSetor>(
      context: context,
      showDragHandle: true,
      backgroundColor: SisLiminarTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
            top: Radius.circular(SisLiminarTheme.radiusLg)),
      ),
      builder: (ctx) {
        final ordenados = [...setoresFiltrados]
          ..sort((a, b) => a.sigla.compareTo(b.sigla));
        return LayoutBuilder(
          builder: (ctx, c) {
            final maxH = c.maxHeight;
            const folgaAlca = 12.0;
            final alturaConteudo = math.min(
              (MediaQuery.sizeOf(ctx).height * 0.44).clamp(260.0, 440.0),
              maxH - folgaAlca,
            );
            return SafeArea(
              top: false,
              child: SizedBox(
                height: alturaConteudo.clamp(200.0, maxH - folgaAlca),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
                      child: Text(
                        papel == _PapelVinculo.assessorPasta
                            ? 'Vincular como assessor da pasta'
                            : 'Vincular como responsável do setor',
                        style: Theme.of(ctx)
                            .textTheme
                            .titleSmall
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                      child: Text(
                        usuario.nome,
                        style: TextStyle(
                            fontSize: 13, color: Colors.grey.shade700),
                      ),
                    ),
                    Expanded(
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
                        itemCount: ordenados.length,
                        separatorBuilder: (_, __) => const Divider(
                            height: 1, color: SisLiminarTheme.outline),
                        itemBuilder: (c, i) {
                          final s = ordenados[i];
                          final ja = papel == _PapelVinculo.assessorPasta
                              ? s.assessoresPastaUsuarioIds.contains(uid)
                              : s.responsaveisSetorUsuarioIds.contains(uid);
                          return ListTile(
                            title: Text(s.sigla,
                                style:
                                    const TextStyle(fontWeight: FontWeight.w700)),
                            subtitle: Text(_rotuloSetorLista(s)),
                            trailing: ja
                                ? const Icon(Icons.check_circle,
                                    color: SisLiminarTheme.success, size: 22)
                                : null,
                            onTap: () => Navigator.pop(ctx, s),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
    if (escolhido == null || !context.mounted) return;
    await _aplicarVinculo(context, usuario, escolhido, papel);
  }

  Future<void> _aplicarVinculo(
    BuildContext context,
    UsuarioModel usuario,
    LiminarSetor setor,
    _PapelVinculo papel,
  ) async {
    final repo = widget.repo;
    final uid = usuario.id;
    if (repo == null || uid == null || uid.isEmpty) return;

    if (papel == _PapelVinculo.assessorPasta) {
      if (setor.assessoresPastaUsuarioIds.contains(uid)) {
        _snackAviso(context,
            '${usuario.nome.split(' ').first} já é assessor da pasta em ${setor.sigla}.');
        return;
      }
    } else {
      if (setor.responsaveisSetorUsuarioIds.contains(uid)) {
        _snackAviso(context,
            '${usuario.nome.split(' ').first} já é responsável do setor em ${setor.sigla}.');
        return;
      }
    }

    final novosAssessores = papel == _PapelVinculo.assessorPasta
        ? (List<String>.from(setor.assessoresPastaUsuarioIds)..add(uid))
        : List<String>.from(setor.assessoresPastaUsuarioIds);
    final novosResp = papel == _PapelVinculo.responsavelSetor
        ? (List<String>.from(setor.responsaveisSetorUsuarioIds)..add(uid))
        : List<String>.from(setor.responsaveisSetorUsuarioIds);

    try {
      await repo
          .atualizarLiminarSetor(
            LiminarSetor(
              id: setor.id,
              sigla: setor.sigla,
              descricao: setor.descricao,
              competencias: setor.competencias,
              categoria: setor.categoria,
              ativo: setor.ativo,
              sortOrder: setor.sortOrder,
              assessoramentoPasta: setor.assessoramentoPasta,
              assessoresPastaUsuarioIds: novosAssessores,
              responsaveisSetorUsuarioIds: novosResp,
              assessorPastaContatoNome: setor.assessorPastaContatoNome,
              assessorPastaContatoEmail: setor.assessorPastaContatoEmail,
            ),
          )
          .timeout(
            const Duration(seconds: 45),
            onTimeout: () => throw TimeoutException(
              'O servidor não respondeu. Verifique a conexão.',
            ),
          );
      if (!context.mounted) return;
      _recarregarAssessoresSnapshot();
      _snackSucesso(
        context,
        papel == _PapelVinculo.assessorPasta
            ? 'Assessor da pasta vinculado em ${setor.sigla}.'
            : 'Responsável do setor vinculado em ${setor.sigla}.',
      );
    } catch (e) {
      if (!context.mounted) return;
      final msg = _mensagemErroVinculo(e);
      _snackErro(context, msg);
    }
  }

  Future<void> _removerVinculo(
    BuildContext context,
    UsuarioModel usuario,
    LiminarSetor setor,
    _PapelVinculo papel,
  ) async {
    final repo = widget.repo;
    final uid = usuario.id;
    if (repo == null || uid == null || uid.isEmpty) return;

    final novosAss = List<String>.from(setor.assessoresPastaUsuarioIds);
    final novosResp = List<String>.from(setor.responsaveisSetorUsuarioIds);
    if (papel == _PapelVinculo.assessorPasta) {
      novosAss.remove(uid);
    } else {
      novosResp.remove(uid);
    }

    try {
      await repo
          .atualizarLiminarSetor(
            LiminarSetor(
              id: setor.id,
              sigla: setor.sigla,
              descricao: setor.descricao,
              competencias: setor.competencias,
              categoria: setor.categoria,
              ativo: setor.ativo,
              sortOrder: setor.sortOrder,
              assessoramentoPasta: setor.assessoramentoPasta,
              assessoresPastaUsuarioIds: novosAss,
              responsaveisSetorUsuarioIds: novosResp,
              assessorPastaContatoNome: setor.assessorPastaContatoNome,
              assessorPastaContatoEmail: setor.assessorPastaContatoEmail,
            ),
          )
          .timeout(
            const Duration(seconds: 45),
            onTimeout: () => throw TimeoutException(
              'O servidor não respondeu. Verifique a conexão.',
            ),
          );
      if (!context.mounted) return;
      _recarregarAssessoresSnapshot();
      _snackSucesso(
        context,
        papel == _PapelVinculo.assessorPasta
            ? 'Removido como assessor da pasta em ${setor.sigla}.'
            : 'Removido como responsável do setor em ${setor.sigla}.',
      );
    } catch (e) {
      if (!context.mounted) return;
      _snackErro(context, _mensagemErroVinculo(e));
    }
  }

  bool get _podeAtribuirGerenteModulo =>
      widget.usuarioLogado?.isAdministrador == true ||
      widget.usuarioLogado?.adminModuloJuridica == true;

  Future<void> _definirGerenteModulo(
    BuildContext context,
    UsuarioModel alvo,
    bool valor,
  ) async {
    if (!_podeAtribuirGerenteModulo) return;
    final uid = alvo.id;
    if (uid == null || uid.isEmpty) {
      _snackAviso(context, 'Usuário sem ID válido.');
      return;
    }
    try {
      await UsuarioRepository()
          .updateUsuario(
            alvo.copyWith(
              sisLiminarGerenteModulo: valor,
              sisLiminarAdministrativoModulo: valor
                  ? false
                  : alvo.sisLiminarAdministrativoModulo,
            ),
          )
          .timeout(
            const Duration(seconds: 45),
            onTimeout: () => throw TimeoutException(
              'O servidor não respondeu. Verifique a conexão.',
            ),
          );
      if (!context.mounted) return;
      _recarregarAssessoresSnapshot();
      widget.onGerenteModuloAlterado?.call();
      _snackSucesso(
        context,
        valor
            ? '${alvo.nome.split(' ').first} agora tem perfil Gerente do módulo SisLiminar (visão integral).'
            : 'Perfil gerencial do módulo removido deste usuário.',
      );
    } catch (e) {
      if (!context.mounted) return;
      _snackErro(context, _mensagemErroVinculo(e));
    }
  }

  Future<void> _definirAdministrativoModulo(
    BuildContext context,
    UsuarioModel alvo,
    bool valor,
  ) async {
    if (!_podeAtribuirGerenteModulo) return;
    final uid = alvo.id;
    if (uid == null || uid.isEmpty) {
      _snackAviso(context, 'Usuário sem ID válido.');
      return;
    }
    try {
      await UsuarioRepository()
          .updateUsuario(
            alvo.copyWith(
              sisLiminarAdministrativoModulo: valor,
              sisLiminarGerenteModulo:
                  valor ? false : alvo.sisLiminarGerenteModulo,
            ),
          )
          .timeout(
            const Duration(seconds: 45),
            onTimeout: () => throw TimeoutException(
              'O servidor não respondeu. Verifique a conexão.',
            ),
          );
      if (!context.mounted) return;
      _recarregarAssessoresSnapshot();
      widget.onGerenteModuloAlterado?.call();
      _snackSucesso(
        context,
        valor
            ? '${alvo.nome.split(' ').first} agora tem perfil Administrativo do módulo SisLiminar (visão integral, sem exclusão de liminares).'
            : 'Perfil administrativo do módulo removido deste usuário.',
      );
    } catch (e) {
      if (!context.mounted) return;
      _snackErro(context, _mensagemErroVinculo(e));
    }
  }

  String _mensagemErroVinculo(Object e) {
    if (e is TimeoutException) {
      final m = e.message;
      if (m != null && m.trim().isNotEmpty) return m.trim();
      return 'Tempo esgotado ao gravar.';
    }
    if (e is PostgrestException) {
      final m = e.message.trim();
      if (m.isNotEmpty) return m;
      final d = e.details?.toString().trim() ?? '';
      if (d.isNotEmpty) return d;
    }
    var s = e.toString();
    if (s.startsWith('Exception: ')) s = s.substring(11);
    return s.trim().isNotEmpty ? s.trim() : 'Erro ao gravar vínculo.';
  }

  void _snackSucesso(BuildContext context, String texto) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFF166534),
        content: Text(texto,
            style:
                const TextStyle(color: SisLiminarTheme.onDark, height: 1.35)),
      ),
    );
  }

  void _snackAviso(BuildContext context, String texto) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: SisLiminarTheme.sidebarBg,
        content: Text(texto,
            style:
                const TextStyle(color: SisLiminarTheme.onDark, height: 1.35)),
      ),
    );
  }

  void _snackErro(BuildContext context, String texto) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFFB91C1C),
        duration: const Duration(seconds: 8),
        content: Text(texto,
            style:
                const TextStyle(color: SisLiminarTheme.onDark, height: 1.35)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: SisLiminarTheme.pageBg,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _maxContent),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _hero(context),
                const SizedBox(height: 24),
                _cardPastasAdicionais(context),
                const SizedBox(height: 24),
                LayoutBuilder(
                  builder: (context, c) {
                    final wide = c.maxWidth > 900;
                    final cardSetores = widget.repo == null
                        ? const SizedBox.shrink()
                        : _cardSetoresPastas(context);
                    final cardTjmt = widget.repo == null
                        ? const SizedBox.shrink()
                        : _cardTjmtComarcasVaras(context);
                    final cardAlertas = _cardAlertas(context);
                    final cardPrazos = _cardPrazos(context);
                    final cardUsuarios = _cardAssessores(context);
                    final cardSeguranca = _cardSeguranca(context);

                    if (wide) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (widget.repo != null) ...[
                            cardSetores,
                            const SizedBox(height: 20),
                            cardTjmt,
                            const SizedBox(height: 20),
                          ],
                          IntrinsicHeight(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(child: cardAlertas),
                                const SizedBox(width: 20),
                                Expanded(child: cardPrazos),
                              ],
                            ),
                          ),
                          const SizedBox(height: 20),
                          cardUsuarios,
                          const SizedBox(height: 20),
                          cardSeguranca,
                        ],
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (widget.repo != null) ...[
                          cardSetores,
                          const SizedBox(height: 20),
                          cardTjmt,
                          const SizedBox(height: 20),
                        ],
                        cardAlertas,
                        const SizedBox(height: 20),
                        cardPrazos,
                        const SizedBox(height: 20),
                        cardUsuarios,
                        const SizedBox(height: 20),
                        cardSeguranca,
                      ],
                    );
                  },
                ),
                const SizedBox(height: 28),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: SisLiminarTheme.sidebarBg,
                      foregroundColor: SisLiminarTheme.onDark,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 24, vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius:
                            BorderRadius.circular(SisLiminarTheme.radiusMd),
                      ),
                    ),
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          behavior: SnackBarBehavior.floating,
                          backgroundColor: SisLiminarTheme.sidebarBg,
                          content: Text(
                            'Preferências locais da tela salvas. '
                            'Dados de liminares ficam no Supabase (`liminares`).',
                            style: TextStyle(
                              color: SisLiminarTheme.onDark,
                              height: 1.4,
                            ),
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.save_outlined, size: 20),
                    label: const Text('Salvar configurações'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _hero(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Configurações do módulo',
          style: t.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
            color: const Color(0xFF0F172A),
            letterSpacing: -0.02,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Centralize preferências de alertas, prazos e políticas. '
          'Integrações com usuários e setores seguem as regras do Macro Sigma-H.',
          style: t.bodyMedium?.copyWith(
            fontSize: 14,
            height: 1.45,
            color: const Color(0xFF64748B),
          ),
        ),
      ],
    );
  }

  Future<void> _confirmarRemoverPastaExtra(
      BuildContext context, LiminarPastaExtra e) async {
    final sim = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remover pasta'),
        content: Text(
          'Remover «${e.titulo}» (Pasta ${e.numero})? Itens já gravados podem '
          'perder o rótulo desta pasta até você reatribuir.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFB91C1C),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remover'),
          ),
        ],
      ),
    );
    if (sim != true || !context.mounted) return;
    await _persistirPastasExtras(
      _pastasExtras.where((x) => x.numero != e.numero).toList(),
    );
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text('Pasta adicional removida.'),
        ),
      );
    }
  }

  Future<void> _abrirDialogPastaExtra(
    BuildContext context, {
    LiminarPastaExtra? existente,
  }) async {
    final tituloCtrl = TextEditingController(text: existente?.titulo ?? '');
    final siglaCtrl = TextEditingController(text: existente?.sigla ?? '');

    final salvar = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: Text(
            existente == null
                ? 'Nova pasta adicional'
                : 'Editar pasta ${existente.numero}',
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  existente == null
                      ? 'Será usado o próximo número livre a partir de 6.'
                      : 'O número da pasta não pode ser alterado.',
                  style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                        color: const Color(0xFF64748B),
                        height: 1.4,
                      ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: tituloCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Título da pasta',
                    hintText: 'Ex.: Novo bloco de itens',
                    border: OutlineInputBorder(),
                  ),
                  textCapitalization: TextCapitalization.sentences,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: siglaCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Sigla (opcional)',
                    hintText: 'Ex.: ABREV',
                    border: OutlineInputBorder(),
                  ),
                  textCapitalization: TextCapitalization.characters,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Salvar'),
            ),
          ],
        );
      },
    );

    final tit = tituloCtrl.text.trim();
    final sig = siglaCtrl.text.trim();
    tituloCtrl.dispose();
    siglaCtrl.dispose();

    if (salvar != true || !context.mounted) return;

    if (tit.isEmpty) {
      _snackAviso(context, 'Informe o título da pasta.');
      return;
    }

    late final List<LiminarPastaExtra> next;
    if (existente != null) {
      next = [
        for (final x in _pastasExtras)
          if (x.numero == existente.numero)
            LiminarPastaExtra(numero: x.numero, titulo: tit, sigla: sig)
          else
            x,
      ];
    } else {
      final n = LiminarPastasCatalog.proximoNumeroDisponivel();
      next = [..._pastasExtras, LiminarPastaExtra(numero: n, titulo: tit, sigla: sig)];
    }
    await _persistirPastasExtras(next);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(
            existente == null ? 'Pasta adicional criada.' : 'Pasta atualizada.',
          ),
        ),
      );
    }
  }

  Widget _cardPastasAdicionais(BuildContext context) {
    return _sectionCard(
      context,
      icon: Icons.create_new_folder_outlined,
      title: 'Pastas adicionais',
      subtitle:
          'Além das pastas 1–5, cadastre blocos extras (número ≥ 6) para o '
          'registro de itens na liminar. Preferência salva neste aparelho; '
          'associe cada pasta a um setor em «Gerenciar setores».',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_pastasExtras.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                'Nenhuma pasta adicional. Toque em «Adicionar pasta» para criar um novo bloco.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: const Color(0xFF64748B),
                      height: 1.45,
                    ),
              ),
            )
          else
            Column(
              children: [
                for (final idx in _pastasExtras.indexed) ...[
                  if (idx.$1 > 0)
                    Divider(
                      height: 1,
                      color:
                          SisLiminarTheme.outline.withValues(alpha: 0.45),
                    ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      'Pasta ${idx.$2.numero} · ${idx.$2.sigla.trim().isEmpty ? '—' : idx.$2.sigla.trim()}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    subtitle: Text(
                      idx.$2.titulo.trim(),
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.35,
                        color: Colors.grey.shade700,
                      ),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Editar',
                          onPressed: () => _abrirDialogPastaExtra(
                            context,
                            existente: idx.$2,
                          ),
                          icon: const Icon(Icons.edit_outlined, size: 20),
                        ),
                        IconButton(
                          tooltip: 'Remover',
                          onPressed: () => _confirmarRemoverPastaExtra(
                            context,
                            idx.$2,
                          ),
                          icon: const Icon(Icons.delete_outline, size: 20),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          const SizedBox(height: 6),
          OutlinedButton.icon(
            onPressed: () => _abrirDialogPastaExtra(context),
            icon: const Icon(Icons.add, size: 20),
            label: const Text('Adicionar pasta'),
          ),
        ],
      ),
    );
  }

  Widget _cardSetoresPastas(BuildContext context) {
    return _sectionCard(
      context,
      icon: Icons.apartment_outlined,
      title: 'Setores das pastas',
      subtitle:
          'Pastas 1–5 (padrão) e adicionais (cartão «Pastas adicionais») — vínculo em «Gerenciar setores».',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _navTile(
            context,
            icon: Icons.groups_outlined,
            iconBg: const Color(0xFFBEE3F8),
            title: 'Gerenciar setores e assessores',
            subtitle:
                'Pastas, descrição, competências, assessores e responsáveis.',
            onTap: () {
              Navigator.of(context).push<void>(
                MaterialPageRoute<void>(
                  builder: (ctx) => SisLiminarSetoresPage(repo: widget.repo!),
                ),
              );
            },
          ),
          const SizedBox(height: 12),
          _navTile(
            context,
            icon: Icons.inventory_2_outlined,
            iconBg: const Color(0xFFFDE68A),
            title: 'Padronizar insumos (manual)',
            subtitle:
                'Corrigir texto em todas as liminares e unificar duplicatas.',
            onTap: () {
              Navigator.of(context).push<void>(
                MaterialPageRoute<void>(
                  builder: (ctx) =>
                      SisLiminarInsumoPadronizacaoPage(repo: widget.repo!),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _cardTjmtComarcasVaras(BuildContext context) {
    return _sectionCard(
      context,
      icon: Icons.account_balance_outlined,
      title: 'Comarcas e varas (TJMT)',
      subtitle:
          'Comarcas: catálogo TJMT (somente consulta na app). Varas: incluir, editar '
          '(propaga nome nas liminares) e excluir só sem liminar vinculada.',
      child: _navTile(
        context,
        icon: Icons.map_outlined,
        iconBg: const Color(0xFFC7D2FE),
        title: 'Abrir cadastro TJMT',
        subtitle:
            'Tabelas liminar_comarcas_tjmt e liminar_varas_tjmt. Exige migração RLS com escrita para authenticated.',
        onTap: () {
          Navigator.of(context).push<void>(
            MaterialPageRoute<void>(
              builder: (ctx) =>
                  SisLiminarTjmtComarcasVarasPage(
                    repo: widget.repo!,
                    usuarioLogado: widget.usuarioLogado,
                  ),
            ),
          );
        },
      ),
    );
  }

  Widget _cardAlertas(BuildContext context) {
    return _sectionCard(
      context,
      icon: Icons.notifications_active_outlined,
      title: 'Alertas',
      subtitle:
          'Antecedência e horários de verificação (preferências locais desta tela).',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Antecedência para alerta',
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF334155),
                ),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            // ignore: deprecated_member_use
            value: _antec,
            decoration: _inputDecoration(context, hint: 'Escolha o intervalo'),
            items: const [
              DropdownMenuItem(value: '24', child: Text('24 horas')),
              DropdownMenuItem(value: '48', child: Text('48 horas')),
              DropdownMenuItem(value: '72', child: Text('72 horas')),
            ],
            onChanged: (v) => setState(() => _antec = v ?? '24'),
          ),
          const SizedBox(height: 20),
          Text(
            'Horários de verificação',
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF334155),
                ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: List.generate(4, (i) {
              const labels = ['08:00', '12:00', '16:00', '18:00'];
              return FilterChip(
                label: Text(labels[i]),
                selected: true,
                showCheckmark: true,
                selectedColor: SisLiminarTheme.success.withValues(alpha: 0.2),
                checkmarkColor: const Color(0xFF065F46),
                labelStyle: const TextStyle(
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF065F46),
                ),
                side: BorderSide(
                    color: SisLiminarTheme.success.withValues(alpha: 0.45)),
                onSelected: (_) {},
              );
            }),
          ),
          const SizedBox(height: 20),
          Text(
            'Canais',
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF334155),
                ),
          ),
          const SizedBox(height: 4),
          _checkboxRow(
            title: 'E-mail',
            value: false,
            onChanged: (_) {},
          ),
          _checkboxRow(
            title: 'Push',
            value: false,
            onChanged: (_) {},
          ),
          _checkboxRow(
            title: 'In-app (sistema)',
            value: true,
            onChanged: (_) {},
          ),
        ],
      ),
    );
  }

  Widget _cardPrazos(BuildContext context) {
    return _sectionCard(
      context,
      icon: Icons.schedule_outlined,
      title: 'Regras de prazo',
      subtitle: 'Prazos por grau de prioridade (dias úteis).',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _diaRow('Emergência', '1', e, (v) => setState(() => e = v)),
          const SizedBox(height: 12),
          _diaRow('Urgência', '3', u, (v) => setState(() => u = v)),
          const SizedBox(height: 12),
          _diaRow('Eletivo', '10', el, (v) => setState(() => el = v)),
          const SizedBox(height: 8),
          Divider(
              height: 28,
              color: SisLiminarTheme.outline.withValues(alpha: 0.8)),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: just,
            onChanged: (v) => setState(() => just = v ?? true),
            controlAffinity: ListTileControlAffinity.leading,
            title: const Text(
              'Justificativa obrigatória para alterar prazo',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
            ),
          ),
        ],
      ),
    );
  }

  Widget _linhaVinculosAtuais(
    BuildContext context,
    UsuarioModel u,
    List<LiminarSetor> setores, {
    required bool podeEditar,
  }) {
    final uid = u.id;
    if (uid == null || uid.isEmpty) {
      return const SizedBox.shrink();
    }
    final v = _vinculosDoUsuario(uid, setores);
    if (v.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(
          'Sem vínculo em setor (nem assessor da pasta nem responsável do setor).',
          style: TextStyle(
            fontSize: 11,
            height: 1.3,
            color: Colors.grey.shade600,
            fontStyle: FontStyle.italic,
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Papéis nos setores',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: Colors.grey.shade800,
              letterSpacing: 0.15,
            ),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 4,
            runSpacing: 4,
            children: [
              for (final item in v)
                InputChip(
                  label: Text(
                    _rotuloChipVinculo(item.setor, item.papel),
                    style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        height: 1.25),
                  ),
                  deleteIcon:
                      podeEditar ? const Icon(Icons.close, size: 16) : null,
                  onDeleted: podeEditar
                      ? () =>
                          _removerVinculo(context, u, item.setor, item.papel)
                      : null,
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  backgroundColor: item.papel == _PapelVinculo.assessorPasta
                      ? SisLiminarTheme.primaryBlue.withValues(alpha: 0.09)
                      : const Color(0xFFEDE9FE),
                  side: BorderSide(
                    color: item.papel == _PapelVinculo.assessorPasta
                        ? SisLiminarTheme.primaryBlue.withValues(alpha: 0.4)
                        : const Color(0xFF9333ea).withValues(alpha: 0.45),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _cardAssessores(BuildContext context) {
    return _sectionCard(
      context,
      icon: Icons.badge_outlined,
      title: 'Assessores (Gestão Jurídica)',
      subtitle: 'Usuários com cadastro aprovado e módulo liberado. '
          'Administradores podem atribuir Gerente do módulo (visão integral e exclusão de liminares) ou '
          'Administrativo do módulo (visão integral, sem exclusão), além de vínculos por setor. '
          'Assessor / responsável: chips abaixo com ✕ para remover.',
      child: FutureBuilder<_AssessoresSnapshot>(
        future: _futureAssessores,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const SizedBox(
              height: 140,
              child: Center(child: CircularProgressIndicator()),
            );
          }
          if (snap.hasError) {
            return Text(
              'Não foi possível carregar dados: ${snap.error}',
              style: TextStyle(color: Colors.red.shade800, height: 1.4),
            );
          }
          final data = snap.data;
          final brutos = data?.usuarios ?? [];
          final setores = data?.setores;
          final list = brutos.where((u) => u.podeSerAssessorLiminares).toList()
            ..sort((a, b) => a.nome.compareTo(b.nome));
          final filtro = _ctrlFiltroAssessores.text;
          final listFiltrada =
              list.where((u) => _usuarioCombinaFiltroAssessor(u, filtro)).toList();
          if (list.isEmpty) {
            return Text(
              brutos.isEmpty
                  ? 'Nenhum usuário retornado. Verifique permissões e a tabela `usuarios`.'
                  : 'Nenhum usuário com acesso à Gestão Jurídica. '
                      'Colaboradores solicitam em Meus dados; administradores aprovam em Aprovações.',
              style: TextStyle(color: Colors.grey.shade700, height: 1.45),
            );
          }
          final alturaLista =
              (MediaQuery.sizeOf(context).height * 0.56).clamp(300.0, 720.0);
          final podeVincular = widget.repo != null && setores != null;
          final filtroAtivo = filtro.trim().isNotEmpty;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.repo == null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    'Vínculo rápido a setores requer o repositório de liminares (tela disponível apenas no contexto completo do SisLiminar).',
                    style: TextStyle(
                        fontSize: 12,
                        height: 1.35,
                        color: Colors.orange.shade900),
                  ),
                ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: SisLiminarTheme.primaryBlue.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(SisLiminarTheme.radiusSm),
                  border: Border.all(color: SisLiminarTheme.outline),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.verified_outlined,
                        size: 18, color: SisLiminarTheme.primaryBlue),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        filtroAtivo
                            ? '${listFiltrada.length} de ${list.length} com acesso ao módulo jurídico'
                                '${setores != null ? ' · ${setores.length} setor(es) carregado(s)' : ''}'
                            : '${list.length} com acesso ao módulo jurídico'
                                '${setores != null ? ' · ${setores.length} setor(es) carregado(s)' : ''}',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _ctrlFiltroAssessores,
                onChanged: (_) => setState(() {}),
                autocorrect: false,
                textInputAction: TextInputAction.search,
                decoration: _inputDecoration(
                  context,
                  hint:
                      'Pesquisar — várias palavras, qualquer ordem, sem precisar de acentos (ex.: jose ferri)',
                ).copyWith(
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    color: Colors.grey.shade600,
                    size: 22,
                  ),
                  suffixIcon: filtroAtivo
                      ? IconButton(
                          tooltip: 'Limpar',
                          icon: Icon(Icons.clear_rounded,
                              color: Colors.grey.shade600),
                          onPressed: () {
                            _ctrlFiltroAssessores.clear();
                            setState(() {});
                          },
                        )
                      : null,
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: alturaLista,
                child: Scrollbar(
                  thumbVisibility: true,
                  child: listFiltrada.isEmpty && filtroAtivo
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              'Nenhum assessor corresponde à pesquisa. '
                              'Use várias palavras em qualquer ordem (ex.: nome e sobrenome).',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.grey.shade700,
                                height: 1.45,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        )
                      : ListView.separated(
                    itemCount: listFiltrada.length,
                    separatorBuilder: (_, __) => Divider(
                      height: 1,
                      color: SisLiminarTheme.outline.withValues(alpha: 0.9),
                    ),
                    itemBuilder: (context, i) {
                      final u = listFiltrada[i];
                      return Padding(
                        padding: const EdgeInsets.symmetric(
                            vertical: 6, horizontal: 2),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                CircleAvatar(
                                  radius: 18,
                                  backgroundColor: SisLiminarTheme.primaryBlue
                                      .withValues(alpha: 0.12),
                                  child: Text(
                                    _iniciais(u.nome),
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: SisLiminarTheme.primaryBlue,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        u.nome,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 14),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        [
                                          if (u.email != null &&
                                              u.email!.isNotEmpty)
                                            u.email!,
                                          if (u.cargo != null &&
                                              u.cargo!.isNotEmpty)
                                            u.cargo!,
                                        ].join(' · '),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          height: 1.3,
                                          color: Colors.grey.shade700,
                                          fontSize: 11.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Chip(
                                  visualDensity: VisualDensity.compact,
                                  materialTapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  label: const Text('Jurídico'),
                                  backgroundColor: SisLiminarTheme.success
                                      .withValues(alpha: 0.15),
                                  side: BorderSide(
                                      color: SisLiminarTheme.success
                                          .withValues(alpha: 0.4)),
                                  labelStyle: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF065F46),
                                  ),
                                ),
                              ],
                            ),
                            if (setores != null)
                              _linhaVinculosAtuais(
                                context,
                                u,
                                setores,
                                podeEditar: podeVincular,
                              ),
                            if (u.sisLiminarGerenteModulo) ...[
                              const SizedBox(height: 6),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: InputChip(
                                  avatar: Icon(
                                    Icons.workspace_premium_outlined,
                                    size: 18,
                                    color: Colors.amber.shade900,
                                  ),
                                  label: const Text(
                                    'Gerente do módulo SisLiminar',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 12,
                                    ),
                                  ),
                                  deleteIcon: _podeAtribuirGerenteModulo
                                      ? const Icon(Icons.close, size: 18)
                                      : null,
                                  onDeleted: _podeAtribuirGerenteModulo
                                      ? () => _definirGerenteModulo(
                                            context,
                                            u,
                                            false,
                                          )
                                      : null,
                                  backgroundColor: Colors.amber.shade50
                                      .withValues(alpha: 0.85),
                                  side: BorderSide(
                                    color: Colors.amber.shade800
                                        .withValues(alpha: 0.45),
                                  ),
                                  visualDensity: VisualDensity.compact,
                                  materialTapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  padding:
                                      const EdgeInsets.symmetric(horizontal: 6),
                                ),
                              ),
                            ],
                            if (u.sisLiminarAdministrativoModulo) ...[
                              const SizedBox(height: 6),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: InputChip(
                                  avatar: Icon(
                                    Icons.admin_panel_settings_outlined,
                                    size: 18,
                                    color: Colors.indigo.shade900,
                                  ),
                                  label: const Text(
                                    'Administrativo do módulo SisLiminar',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 12,
                                    ),
                                  ),
                                  deleteIcon: _podeAtribuirGerenteModulo
                                      ? const Icon(Icons.close, size: 18)
                                      : null,
                                  onDeleted: _podeAtribuirGerenteModulo
                                      ? () => _definirAdministrativoModulo(
                                            context,
                                            u,
                                            false,
                                          )
                                      : null,
                                  backgroundColor: Colors.indigo.shade50
                                      .withValues(alpha: 0.85),
                                  side: BorderSide(
                                    color: Colors.indigo.shade800
                                        .withValues(alpha: 0.45),
                                  ),
                                  visualDensity: VisualDensity.compact,
                                  materialTapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 6),
                                ),
                              ),
                            ],
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                if (_podeAtribuirGerenteModulo &&
                                    !u.sisLiminarGerenteModulo)
                                  FilledButton.tonalIcon(
                                    onPressed: () =>
                                        _definirGerenteModulo(context, u, true),
                                    icon: Icon(
                                      Icons.workspace_premium_outlined,
                                      size: 16,
                                      color: Colors.amber.shade900,
                                    ),
                                    label: const Text('Gerente do módulo'),
                                    style: FilledButton.styleFrom(
                                      foregroundColor: Colors.grey.shade900,
                                      backgroundColor: Colors.amber.shade50
                                          .withValues(alpha: 0.95),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 8,
                                      ),
                                      textStyle: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                if (_podeAtribuirGerenteModulo &&
                                    !u.sisLiminarAdministrativoModulo)
                                  FilledButton.tonalIcon(
                                    onPressed: () =>
                                        _definirAdministrativoModulo(
                                            context, u, true),
                                    icon: Icon(
                                      Icons.admin_panel_settings_outlined,
                                      size: 16,
                                      color: Colors.indigo.shade900,
                                    ),
                                    label: const Text('Administrativo do módulo'),
                                    style: FilledButton.styleFrom(
                                      foregroundColor: Colors.grey.shade900,
                                      backgroundColor: Colors.indigo.shade50
                                          .withValues(alpha: 0.95),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 8,
                                      ),
                                      textStyle: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                OutlinedButton.icon(
                                  onPressed: podeVincular
                                      ? () => _abrirEscolhaSetorEIncluir(
                                            context,
                                            u,
                                            setores,
                                            _PapelVinculo.assessorPasta,
                                          )
                                      : null,
                                  icon: Icon(
                                    Icons.folder_shared_outlined,
                                    size: 16,
                                    color: podeVincular
                                        ? SisLiminarTheme.sidebarBg
                                        : Colors.grey,
                                  ),
                                  label: const Text('Assessor da pasta'),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: podeVincular
                                        ? SisLiminarTheme.sidebarBg
                                        : Colors.grey,
                                    side: BorderSide(
                                      color: podeVincular
                                          ? SisLiminarTheme.outline
                                          : Colors.grey.shade300,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 6),
                                    textStyle: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                OutlinedButton.icon(
                                  onPressed: podeVincular
                                      ? () => _abrirEscolhaSetorEIncluir(
                                            context,
                                            u,
                                            setores,
                                            _PapelVinculo.responsavelSetor,
                                          )
                                      : null,
                                  icon: Icon(
                                    Icons.manage_accounts_outlined,
                                    size: 16,
                                    color: podeVincular
                                        ? SisLiminarTheme.sidebarBg
                                        : Colors.grey,
                                  ),
                                  label: const Text('Responsável do setor'),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: podeVincular
                                        ? SisLiminarTheme.sidebarBg
                                        : Colors.grey,
                                    side: BorderSide(
                                      color: podeVincular
                                          ? SisLiminarTheme.outline
                                          : Colors.grey.shade300,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 6),
                                    textStyle: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _cardSeguranca(BuildContext context) {
    return _sectionCard(
      context,
      icon: Icons.shield_outlined,
      title: 'Segurança e auditoria',
      subtitle: 'Políticas de rastreio e exclusão (preferências locais).',
      child: Column(
        children: [
          _checkboxRow(
            title: 'Log de todas as alterações',
            value: logAlt,
            onChanged: (v) => setState(() => logAlt = v ?? true),
          ),
          _checkboxRow(
            title: 'Máscara de CPF em exportações',
            value: maskCpf,
            onChanged: (v) => setState(() => maskCpf = v ?? true),
          ),
          _checkboxRow(
            title: 'Audit log de exportações',
            value: logExp,
            onChanged: (v) => setState(() => logExp = v ?? true),
          ),
          _checkboxRow(
            title: 'Restringir exclusão por status',
            value: restr,
            onChanged: (v) => setState(() => restr = v ?? true),
          ),
          _checkboxRow(
            title: 'RBAC: assessores veem apenas seus processos',
            value: rbac,
            onChanged: (v) => setState(() => rbac = v ?? false),
          ),
        ],
      ),
    );
  }

  Widget _checkboxRow({
    required String title,
    required bool value,
    required ValueChanged<bool?> onChanged,
  }) {
    return CheckboxListTile(
      contentPadding: EdgeInsets.zero,
      value: value,
      onChanged: onChanged,
      controlAffinity: ListTileControlAffinity.leading,
      title: Text(title,
          style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14)),
    );
  }

  Widget _card({
    required Widget child,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: SisLiminarTheme.surface,
        borderRadius: BorderRadius.circular(SisLiminarTheme.radiusLg),
        border: Border.all(color: SisLiminarTheme.outline),
        boxShadow: SisLiminarTheme.cardShadow,
      ),
      child: child,
    );
  }

  Widget _sectionCard(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required Widget child,
  }) {
    return _card(
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: SisLiminarTheme.primaryBlue.withValues(alpha: 0.1),
                    borderRadius:
                        BorderRadius.circular(SisLiminarTheme.radiusSm),
                  ),
                  child:
                      Icon(icon, color: SisLiminarTheme.primaryBlue, size: 22),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style:
                            Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: const Color(0xFF0F172A),
                                ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              height: 1.45,
                              color: const Color(0xFF64748B),
                              fontSize: 13,
                            ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Divider(
                height: 1,
                color: SisLiminarTheme.outline.withValues(alpha: 0.85)),
            const SizedBox(height: 18),
            child,
          ],
        ),
      ),
    );
  }

  Widget _navTile(
    BuildContext context, {
    required IconData icon,
    required Color iconBg,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: SisLiminarTheme.pageBg,
      borderRadius: BorderRadius.circular(SisLiminarTheme.radiusMd),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(SisLiminarTheme.radiusMd),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: iconBg.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(SisLiminarTheme.radiusSm),
                ),
                child: Icon(icon, size: 22, color: const Color(0xFF0F172A)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.35,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: Colors.grey.shade500),
            ],
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(BuildContext context, {String? hint}) {
    return InputDecoration(
      hintText: hint,
      filled: true,
      fillColor: Theme.of(context).brightness == Brightness.dark
          ? null
          : const Color(0xFFF8FAFC),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(SisLiminarTheme.radiusSm),
        borderSide: const BorderSide(color: SisLiminarTheme.outline),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(SisLiminarTheme.radiusSm),
        borderSide: const BorderSide(color: SisLiminarTheme.outline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(SisLiminarTheme.radiusSm),
        borderSide:
            const BorderSide(color: SisLiminarTheme.primaryBlue, width: 1.5),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    );
  }

  Widget _diaRow(String label, String dias, bool on, ValueChanged<bool> ch) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          flex: 2,
          child: Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
          ),
        ),
        SizedBox(
          width: 88,
          child: TextFormField(
            initialValue: dias,
            decoration: InputDecoration(
              isDense: true,
              filled: true,
              fillColor: const Color(0xFFF8FAFC),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(SisLiminarTheme.radiusSm),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        const Flexible(
          child: Text(
            'dias úteis',
            style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
          ),
        ),
      ],
    );
  }

  String _iniciais(String nome) {
    final p = nome
        .trim()
        .split(RegExp(r'\s+'))
        .where((e) => e.isNotEmpty)
        .take(2)
        .toList();
    if (p.isEmpty) return '?';
    return p.map((e) => e[0].toUpperCase()).join();
  }
}

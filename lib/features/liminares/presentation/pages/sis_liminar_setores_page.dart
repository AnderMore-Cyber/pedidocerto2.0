import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../modules/sistema/modulo_sistema.dart';
import '../../../../modules/usuarios/models/usuario_model.dart';
import '../../../../modules/usuarios/repositories/usuario_repository.dart';
import '../../data/liminares_repository.dart';
import '../../domain/liminar_models.dart';
import '../sis_liminar_theme.dart';
import 'sis_liminar_setor_editor_page.dart';

List<UsuarioModel> _usuariosModuloJuridico(List<UsuarioModel> todos) {
  return todos.where((u) {
    if (u.id == null || u.id!.isEmpty) return false;
    if (u.isAcessoDesativado) return false;
    return u.temAcessoModulo(ModuloSistema.juridicaSes);
  }).toList()
    ..sort((a, b) => a.nome.compareTo(b.nome));
}

String? _nomeUsuario(List<UsuarioModel> usuarios, String id) {
  for (final u in usuarios) {
    if (u.id != null && u.id == id) return u.nome;
  }
  return null;
}

String _nomesPorIds(List<UsuarioModel> usuarios, List<String> ids) {
  if (ids.isEmpty) return '—';
  final partes = <String>[];
  for (final id in ids) {
    final n = _nomeUsuario(usuarios, id);
    partes.add(n ?? id);
  }
  return partes.join(', ');
}

/// Lista e edição dos setores **responsáveis pelas pastas** + vínculo a usuários (assessores × responsáveis).
class SisLiminarSetoresPage extends StatefulWidget {
  const SisLiminarSetoresPage({super.key, required this.repo});

  final LiminaresRepository repo;

  @override
  State<SisLiminarSetoresPage> createState() => _SisLiminarSetoresPageState();
}

class _SisLiminarSetoresPageState extends State<SisLiminarSetoresPage> {
  Future<({List<LiminarSetor> setores, List<UsuarioModel> usuarios})>? _future;

  @override
  void initState() {
    super.initState();
    _future = _carregar();
  }

  Future<({List<LiminarSetor> setores, List<UsuarioModel> usuarios})>
      _carregar() async {
    final setores = await widget.repo.listarSetoresLiminar(apenasAtivos: false).timeout(
          const Duration(seconds: 90),
          onTimeout: () => throw TimeoutException(
            'Tempo esgotado ao carregar setores. Verifique a rede e tente de novo.',
          ),
        );
    final usuarios = await UsuarioRepository().getUsuarios().timeout(
          const Duration(seconds: 90),
          onTimeout: () => throw TimeoutException(
            'Tempo esgotado ao carregar usuários. Verifique a rede e tente de novo.',
          ),
        );
    return (setores: setores, usuarios: usuarios);
  }

  Future<void> _recarregar() async {
    final f = _carregar();
    setState(() => _future = f);
    await f;
  }

  Future<void> _abrirEditor({
    LiminarSetor? existente,
    List<UsuarioModel>? usuarios,
  }) async {
    final todos = usuarios ?? await UsuarioRepository().getUsuarios();
    if (!mounted) return;
    final juridico = _usuariosModuloJuridico(todos);

    final salvou = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (ctx) => SisLiminarSetorEditorPage(
          repo: widget.repo,
          existente: existente,
          usuariosJuridico: juridico,
          todosUsuariosParaNome: todos,
        ),
      ),
    );

    if (salvou != true || !mounted) return;

    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      const SnackBar(
        backgroundColor: Color(0xFF2E7D32),
        behavior: SnackBarBehavior.floating,
        content: Text(
          'Setor salvo.',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
        ),
      ),
    );
    unawaited(_recarregar());
  }

  Widget _setorCard(LiminarSetor s, List<UsuarioModel> todosUsuarios) {
    final na = _nomesPorIds(todosUsuarios, s.assessoresPastaUsuarioIds);
    final nr = _nomesPorIds(todosUsuarios, s.responsaveisSetorUsuarioIds);
    return Material(
      color: SisLiminarTheme.surface,
      elevation: 0,
      shadowColor: Colors.black26,
      borderRadius: BorderRadius.circular(SisLiminarTheme.radiusMd),
      child: InkWell(
        onTap: () => _abrirEditor(existente: s, usuarios: todosUsuarios),
        borderRadius: BorderRadius.circular(SisLiminarTheme.radiusMd),
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(SisLiminarTheme.radiusMd),
            border: Border.all(color: SisLiminarTheme.outline),
            boxShadow: SisLiminarTheme.cardShadow,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(0, 14, 12, 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 4,
                  margin: const EdgeInsets.only(right: 14),
                  decoration: BoxDecoration(
                    color: s.ativo
                        ? SisLiminarTheme.primaryBlue
                        : Colors.grey.shade400,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              s.descricao.trim().isNotEmpty
                                  ? s.descricao.trim()
                                  : s.sigla,
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 17,
                                color: s.ativo
                                    ? const Color(0xFF0F172A)
                                    : Colors.grey,
                                letterSpacing: -0.02,
                              ),
                            ),
                          ),
                          if (!s.ativo)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.orange.shade50,
                                borderRadius: BorderRadius.circular(6),
                                border:
                                    Border.all(color: Colors.orange.shade200),
                              ),
                              child: Text(
                                'Inativo',
                                style: TextStyle(
                                  color: Colors.orange.shade900,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                        ],
                      ),
                      if (s.descricao.trim().isNotEmpty &&
                          s.sigla.trim().isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Sigla: ${s.sigla}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                      const SizedBox(height: 6),
                      Text(
                        s.competencias.trim().isEmpty
                            ? '—'
                            : s.competencias.trim(),
                        style: TextStyle(
                          height: 1.4,
                          fontSize: 13.5,
                          color: Colors.grey.shade800,
                        ),
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          if (s.categoria != null && s.categoria!.isNotEmpty)
                            Chip(
                              label: Text(s.categoria!,
                                  style: const TextStyle(fontSize: 11)),
                              visualDensity: VisualDensity.compact,
                              backgroundColor: SisLiminarTheme.pageBg,
                              side: const BorderSide(
                                  color: SisLiminarTheme.outline),
                              padding: EdgeInsets.zero,
                            ),
                          if (s.assessoramentoPasta != null)
                            Chip(
                              avatar: const Icon(Icons.folder_open_outlined,
                                  size: 14, color: SisLiminarTheme.primaryBlue),
                              label: Text(
                                'Pasta ${s.assessoramentoPasta}',
                                style: const TextStyle(
                                    fontSize: 11, fontWeight: FontWeight.w700),
                              ),
                              visualDensity: VisualDensity.compact,
                              backgroundColor: SisLiminarTheme.primaryBlue
                                  .withValues(alpha: 0.08),
                              side: BorderSide(
                                  color: SisLiminarTheme.primaryBlue
                                      .withValues(alpha: 0.25)),
                              padding: EdgeInsets.zero,
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _linhaPapel(
                        context,
                        icon: Icons.support_agent_outlined,
                        cor: const Color(0xFF0D9488),
                        titulo: 'Assessores da pasta',
                        texto: na,
                      ),
                      const SizedBox(height: 6),
                      _linhaPapel(
                        context,
                        icon: Icons.verified_user_outlined,
                        cor: const Color(0xFF7C3AED),
                        titulo: 'Responsáveis do setor',
                        texto: nr,
                      ),
                      if (s.assessorPastaContatoNome != null &&
                          s.assessorPastaContatoNome!.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          'Contato: ${s.assessorPastaContatoNome}'
                          '${(s.assessorPastaContatoEmail != null && s.assessorPastaContatoEmail!.isNotEmpty) ? ' · ${s.assessorPastaContatoEmail}' : ''}',
                          style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade700,
                              height: 1.35),
                        ),
                      ],
                    ],
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.info_outline, color: Colors.grey.shade600),
                  tooltip: 'Descrição e competências',
                  onPressed: () {
                    showModalBottomSheet<void>(
                      context: context,
                      showDragHandle: true,
                      backgroundColor: SisLiminarTheme.surface,
                      shape: const RoundedRectangleBorder(
                        borderRadius: BorderRadius.vertical(
                            top: Radius.circular(SisLiminarTheme.radiusLg)),
                      ),
                      builder: (ctx) => Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                        child: SingleChildScrollView(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                s.sigla,
                                style: Theme.of(ctx)
                                    .textTheme
                                    .titleLarge
                                    ?.copyWith(fontWeight: FontWeight.w800),
                              ),
                              const SizedBox(height: 12),
                              Text(s.descricao,
                                  style: const TextStyle(height: 1.4)),
                              const SizedBox(height: 16),
                              Text(
                                'Competências',
                                style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: Colors.grey.shade800),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                s.competencias.isEmpty ? '—' : s.competencias,
                                style: const TextStyle(height: 1.45),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'Assessores da pasta',
                                style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: Colors.grey.shade800),
                              ),
                              const SizedBox(height: 6),
                              Text(na, style: const TextStyle(height: 1.45)),
                              const SizedBox(height: 12),
                              Text(
                                'Responsáveis do setor',
                                style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: Colors.grey.shade800),
                              ),
                              const SizedBox(height: 6),
                              Text(nr, style: const TextStyle(height: 1.45)),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _linhaPapel(
    BuildContext context, {
    required IconData icon,
    required Color cor,
    required String titulo,
    required String texto,
  }) {
    final base = Theme.of(context).textTheme.bodySmall?.copyWith(
          fontSize: 12.5,
          height: 1.4,
          color: const Color(0xFF334155),
        );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: cor),
        const SizedBox(width: 8),
        Expanded(
          child: Text.rich(
            TextSpan(
              style: base,
              children: [
                TextSpan(
                  text: '$titulo: ',
                  style: TextStyle(fontWeight: FontWeight.w800, color: cor),
                ),
                TextSpan(text: texto),
              ],
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SisLiminarTheme.pageBg,
      appBar: AppBar(
        title: const Text(
          'Setores responsáveis pelas pastas',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
        ),
        backgroundColor: SisLiminarTheme.surface,
        foregroundColor: const Color(0xFF0F172A),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 1,
        shadowColor: Colors.black12,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _abrirEditor(),
        backgroundColor: SisLiminarTheme.sidebarBg,
        foregroundColor: SisLiminarTheme.onDark,
        elevation: 2,
        icon: const Icon(Icons.add),
        label: const Text('Outro setor (opcional)'),
      ),
      body: FutureBuilder(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Não foi possível carregar: ${snap.error}',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          final data = snap.data;
          final list = List<LiminarSetor>.from(data?.setores ?? []);
          final usuarios = data?.usuarios ?? const <UsuarioModel>[];

          final responsaveis = list
              .where((s) => s.assessoramentoPasta != null)
              .toList()
            ..sort((a, b) =>
                a.assessoramentoPasta!.compareTo(b.assessoramentoPasta!));

          if (list.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Nenhum setor retornado. Rode a migração Supabase '
                      '(`liminar_setores`) ou cadastre pelo botão abaixo.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: () => _abrirEditor(),
                      icon: const Icon(Icons.add),
                      label: const Text('Cadastrar setor'),
                    ),
                  ],
                ),
              ),
            );
          }

          if (responsaveis.isEmpty) {
            return RefreshIndicator(
              onRefresh: _recarregar,
              child: ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  Text(
                    'Esta tela mostra apenas setores com pasta de assessoramento (1 a 5): '
                    'SAF, ATCRUE, HOME CARE, CRIDAC e NAJ. Não há nenhum cadastro com pasta '
                    'no momento — rode a migração Supabase ou edite um setor e atribua a pasta.',
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.45,
                      color: Colors.grey.shade800,
                    ),
                  ),
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: () => _abrirEditor(usuarios: usuarios),
                    icon: const Icon(Icons.add),
                    label: const Text('Cadastrar setor com pasta'),
                  ),
                ],
              ),
            );
          }

          final jur = _usuariosModuloJuridico(usuarios);

          return RefreshIndicator(
            onRefresh: _recarregar,
            color: SisLiminarTheme.primaryBlue,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 100),
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: SisLiminarTheme.surface,
                    borderRadius:
                        BorderRadius.circular(SisLiminarTheme.radiusMd),
                    border: Border.all(color: SisLiminarTheme.outline),
                    boxShadow: SisLiminarTheme.cardShadow,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.info_outline_rounded,
                          color: SisLiminarTheme.primaryBlue, size: 22),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Referência: SAF, ATCRUE, HOME CARE, CRIDAC e NAJ (um por pasta 1–5). '
                          'Assessores e responsáveis vêm só de quem tem acesso a Gestão Jurídica. '
                          'Nos cinco setores oficiais, sigla, ordem e pasta não são editáveis; a descrição define o nome exibido nas telas.',
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.45,
                            color: Colors.grey.shade800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (jur.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.orange.shade50,
                        borderRadius:
                            BorderRadius.circular(SisLiminarTheme.radiusSm),
                        border: Border.all(color: Colors.orange.shade200),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.warning_amber_rounded,
                              color: Colors.orange.shade900, size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Nenhum usuário com módulo ${ModuloSistema.titulo(ModuloSistema.juridicaSes)} — '
                              'libere o módulo em cadastro/aprovação para preencher os papéis.',
                              style: TextStyle(
                                  fontSize: 12.5,
                                  height: 1.4,
                                  color: Colors.orange.shade900),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 18),
                ...responsaveis.expand((s) =>
                    [_setorCard(s, usuarios), const SizedBox(height: 12)]),
              ],
            ),
          );
        },
      ),
    );
  }
}

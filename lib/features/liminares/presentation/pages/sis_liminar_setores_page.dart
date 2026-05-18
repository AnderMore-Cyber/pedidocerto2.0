import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../modules/sistema/modulo_sistema.dart';
import '../../../../modules/usuarios/models/usuario_model.dart';
import '../../../../modules/usuarios/repositories/usuario_repository.dart';
import '../../data/liminares_repository.dart';
import '../../data/sis_liminar_pastas_extras_prefs.dart';
import '../../domain/liminar_assessoramento_pastas.dart';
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

/// Explica por que o próximo número pode ser > 6 (slots intermediários já ocupados).
String? _textoPastasExtrasOcupadasAntesDe({
  required int proximo,
  required List<LiminarPastaExtra> extras,
  required List<LiminarSetor> setores,
}) {
  if (proximo <= 6) return null;
  final porNumero = {for (final e in extras) e.numero: e};
  LiminarSetor? setorNaPasta(int n) {
    for (final s in setores) {
      if (s.assessoramentoPasta == n) return s;
    }
    return null;
  }

  final linhas = <String>[];
  for (var i = 6; i < proximo; i++) {
    final ex = porNumero[i];
    if (ex != null) {
      final r =
          ex.sigla.trim().isNotEmpty ? ex.sigla.trim() : ex.titulo.trim();
      linhas.add(
        '• Pasta $i ($r) já está no catálogo local deste navegador.',
      );
      continue;
    }
    final s = setorNaPasta(i);
    if (s != null) {
      linhas.add(
        '• Pasta $i já está vinculada ao setor «${s.sigla.trim()}».',
      );
    }
  }
  if (linhas.isEmpty) return null;
  return 'Por isso a próxima vaga é Pasta $proximo:\n${linhas.join('\n')}';
}

/// Controllers do modal ficam neste State para `dispose()` após a rota desmontar.
class _NovaPastaLiminarDialog extends StatefulWidget {
  const _NovaPastaLiminarDialog({
    required this.proximoNumero,
    this.avisoPastasAnteriores,
  });

  final int proximoNumero;
  final String? avisoPastasAnteriores;

  @override
  State<_NovaPastaLiminarDialog> createState() =>
      _NovaPastaLiminarDialogState();
}

class _NovaPastaLiminarDialogState extends State<_NovaPastaLiminarDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _tituloCtrl;
  late final TextEditingController _siglaCtrl;

  @override
  void initState() {
    super.initState();
    _tituloCtrl = TextEditingController();
    _siglaCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _tituloCtrl.dispose();
    _siglaCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.proximoNumero;
    return AlertDialog(
      title: const Text('Nova pasta'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFBEB),
                  borderRadius:
                      BorderRadius.circular(SisLiminarTheme.radiusSm),
                  border: Border.all(
                      color:
                          const Color(0xFFF59E0B).withValues(alpha: 0.6)),
                ),
                child: Text(
                  'Próxima competência extra disponível: Pasta $n '
                  '(pastas adicionais começam em 6).',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    height: 1.35,
                  ),
                ),
              ),
              if (widget.avisoPastasAnteriores != null &&
                  widget.avisoPastasAnteriores!.trim().isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  widget.avisoPastasAnteriores!,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.4,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade900,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              TextFormField(
                controller: _tituloCtrl,
                decoration: const InputDecoration(
                  labelText: 'Nome da competência',
                  border: OutlineInputBorder(),
                ),
                maxLength: 400,
                validator: (v) {
                  if (v == null || v.trim().isEmpty) {
                    return 'Informe o nome.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _siglaCtrl,
                decoration: const InputDecoration(
                  labelText: 'Sigla',
                  border: OutlineInputBorder(),
                  hintText: 'Sigla exibida no sistema',
                ),
                textCapitalization: TextCapitalization.characters,
                maxLength: 32,
                validator: (v) {
                  if (v == null || v.trim().isEmpty) {
                    return 'Informe a sigla.';
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: SisLiminarTheme.sidebarBg,
            foregroundColor: SisLiminarTheme.onDark,
          ),
          onPressed: () {
            if (_formKey.currentState?.validate() != true) return;
            Navigator.pop(context, {
              'titulo': _tituloCtrl.text.trim(),
              'sigla': _siglaCtrl.text.trim(),
            });
          },
          child: const Text('Salvar pasta'),
        ),
      ],
    );
  }
}

class SisLiminarSetoresPage extends StatefulWidget {
  const SisLiminarSetoresPage({super.key, required this.repo});

  final LiminaresRepository repo;

  @override
  State<SisLiminarSetoresPage> createState() => _SisLiminarSetoresPageState();
}

class _SisLiminarSetoresPageState extends State<SisLiminarSetoresPage> {
  // ── Estado de carregamento ────────────────────────────────────────────────
  bool _carregando = true;
  String? _erroCarregamento;
  List<LiminarSetor> _setores = [];
  List<UsuarioModel> _usuarios = [];
  /// Catálogo local de pastas ≥ 6 ([SisLiminarPastasExtrasPrefs]); pode existir sem setor.
  List<LiminarPastaExtra> _extrasCatalogo = [];

  // ── Estado de operação (toggle / excluir) ────────────────────────────────
  bool _operacaoEmAndamento = false;

  // ── ScrollController fixo: não é recriado entre refreshes ────────────────
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    if (!mounted) return;
    setState(() {
      _carregando = true;
      _erroCarregamento = null;
    });
    try {
      final setores = await widget.repo
          .listarSetoresLiminar(apenasAtivos: false)
          .timeout(const Duration(seconds: 90));
      final usuarios = await UsuarioRepository()
          .getUsuarios()
          .timeout(const Duration(seconds: 90));
      List<LiminarPastaExtra> extrasCatalogo = [];
      try {
        extrasCatalogo = await SisLiminarPastasExtrasPrefs.load();
      } catch (_) {}
      LiminarPastasCatalog.setExtras(extrasCatalogo);
      if (!mounted) return;
      setState(() {
        _setores = setores;
        _usuarios = usuarios;
        _extrasCatalogo = extrasCatalogo;
        _carregando = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _erroCarregamento = e.toString();
        _carregando = false;
      });
    }
  }

  Future<void> _abrirCadastroNovaPasta() async {
    if (_operacaoEmAndamento) return;
    List<LiminarPastaExtra> extras;
    try {
      extras = await SisLiminarPastasExtrasPrefs.load();
    } catch (_) {
      extras = [];
    }
    if (!mounted) return;
    LiminarPastasCatalog.setExtras(extras);
    final ocupadas = <int>{
      for (final s in _setores)
        if (s.assessoramentoPasta != null) s.assessoramentoPasta!,
    };
    final n =
        LiminarPastasCatalog.proximoNumeroExtraDisponivel(ocupadas);

    final avisoPastasAnteriores = _textoPastasExtrasOcupadasAntesDe(
      proximo: n,
      extras: extras,
      setores: _setores,
    );

    final resultado = await showDialog<Map<String, String>?>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => _NovaPastaLiminarDialog(
        proximoNumero: n,
        avisoPastasAnteriores: avisoPastasAnteriores,
      ),
    );

    if (resultado == null || !mounted) return;
    final titulo = resultado['titulo'] ?? '';
    final sigla = resultado['sigla'] ?? '';
    if (titulo.isEmpty || sigla.isEmpty) return;

    try {
      final atualizadas = await SisLiminarPastasExtrasPrefs.load();
      final byNum = {for (final x in atualizadas) x.numero: x};
      byNum[n] =
          LiminarPastaExtra(numero: n, titulo: titulo, sigla: sigla);
      final merged = byNum.values.toList()
        ..sort((a, b) => a.numero.compareTo(b.numero));
      await SisLiminarPastasExtrasPrefs.save(merged);
      if (!mounted) return;
      setState(() => _extrasCatalogo = merged);
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFF2E7D32),
          content: Text(
            'Pasta $n cadastrada ($sigla). Ela aparece na lista abaixo na ordem Pasta 1… '
            'Toque no card (ou no lápis) para abrir o formulário e gravar o setor no servidor.',
            style: const TextStyle(
                color: Colors.white, fontWeight: FontWeight.w600),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text('Não foi possível salvar a pasta: $e')),
      );
    }
  }

  Future<void> _abrirEditor({
    LiminarSetor? existente,
    LiminarPastaExtra? preencherDePastaExtra,
  }) async {
    final todos = _usuarios.isNotEmpty
        ? _usuarios
        : await UsuarioRepository().getUsuarios();
    if (!mounted) return;
    final juridico = _usuariosModuloJuridico(todos);

    final salvou = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (ctx) => SisLiminarSetorEditorPage(
          repo: widget.repo,
          existente: existente,
          usuariosJuridico: juridico,
          todosUsuariosParaNome: todos,
          pastaInicialNovoSetor:
              existente == null ? preencherDePastaExtra?.numero : null,
          siglaInicialNovoSetor:
              existente == null ? preencherDePastaExtra?.sigla : null,
          descricaoInicialNovoSetor:
              existente == null ? preencherDePastaExtra?.titulo : null,
        ),
      ),
    );

    if (salvou != true || !mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      const SnackBar(
        backgroundColor: Color(0xFF2E7D32),
        behavior: SnackBarBehavior.floating,
        content: Text('Setor salvo.',
            style:
                TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
      ),
    );
    unawaited(_carregar());
  }

  Future<void> _toggleAtivo(LiminarSetor s) async {
    if (_operacaoEmAndamento) return;
    setState(() => _operacaoEmAndamento = true);
    final novoAtivo = !s.ativo;
    try {
      await widget.repo.toggleAtivoLiminarSetor(s.id, ativo: novoAtivo);
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          backgroundColor:
              novoAtivo ? const Color(0xFF2E7D32) : Colors.orange.shade800,
          behavior: SnackBarBehavior.floating,
          content: Text(
            novoAtivo ? 'Setor ativado.' : 'Setor desativado.',
            style: const TextStyle(
                color: Colors.white, fontWeight: FontWeight.w600),
          ),
        ),
      );
      unawaited(_carregar());
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text('Erro ao alterar setor: $e')),
      );
    } finally {
      if (mounted) setState(() => _operacaoEmAndamento = false);
    }
  }

  Future<void> _excluirSetor(LiminarSetor s) async {
    if (_operacaoEmAndamento) return;
    final vinculadas = widget.repo.contarLiminaresComSetorId(s.id);
    if (vinculadas > 0) {
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Setor em uso'),
          content: Text(
            'O setor "${s.sigla}" está vinculado a $vinculadas liminar(es) '
            'e não pode ser excluído.\n\n'
            'Primeiro reatribua ou remova o setor das liminares vinculadas.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      return;
    }

    final nome =
        s.descricao.trim().isNotEmpty ? s.descricao.trim() : s.sigla;
    final confirma = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Excluir setor'),
        content: Text(
          'Excluir permanentemente "$nome (${s.sigla})"?\n\n'
          'Esta ação não pode ser desfeita.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );

    if (confirma != true || !mounted) return;
    setState(() => _operacaoEmAndamento = true);
    try {
      await widget.repo.excluirLiminarSetor(s.id);
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
          content: Text('Setor excluído.',
              style: TextStyle(
                  color: Colors.white, fontWeight: FontWeight.w600)),
        ),
      );
      unawaited(_carregar());
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 8),
          content: Text('Erro ao excluir: $e'),
        ),
      );
    } finally {
      if (mounted) setState(() => _operacaoEmAndamento = false);
    }
  }

  // ── Card de setor ─────────────────────────────────────────────────────────
  Widget _setorCard(LiminarSetor s) {
    final na = _nomesPorIds(_usuarios, s.assessoresPastaUsuarioIds);
    final nr = _nomesPorIds(_usuarios, s.responsaveisSetorUsuarioIds);
    final temPasta = s.assessoramentoPasta != null;
    final vinculadas = widget.repo.contarLiminaresComSetorId(s.id);
    // Setores com pasta OU com liminares diretas não podem ser excluídos.
    final podeExcluir = !temPasta && vinculadas == 0;

    return Container(
      decoration: BoxDecoration(
        color: SisLiminarTheme.surface,
        borderRadius: BorderRadius.circular(SisLiminarTheme.radiusMd),
        border: Border.all(
          color: s.ativo ? SisLiminarTheme.outline : Colors.orange.shade200,
        ),
        boxShadow: SisLiminarTheme.cardShadow,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Barra colorida lateral
          GestureDetector(
            onTap: () => _abrirEditor(existente: s),
            child: Container(
              width: 4,
              constraints: const BoxConstraints(minHeight: 80),
              decoration: BoxDecoration(
                color: s.ativo
                    ? SisLiminarTheme.primaryBlue
                    : Colors.grey.shade400,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(SisLiminarTheme.radiusMd),
                  bottomLeft: Radius.circular(SisLiminarTheme.radiusMd),
                ),
              ),
            ),
          ),
          // Conteúdo principal (clique abre editor)
          Expanded(
            child: InkWell(
              onTap: () => _abrirEditor(existente: s),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 14, 0, 14),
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
                            margin: const EdgeInsets.only(left: 8),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.orange.shade50,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                  color: Colors.orange.shade200),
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
                            avatar: Icon(
                              Icons.folder_open_outlined,
                              size: 14,
                              color: (s.assessoramentoPasta ?? 0) >= 6
                                  ? const Color(0xFFB45309)
                                  : SisLiminarTheme.primaryBlue,
                            ),
                            label: Text(
                              (s.assessoramentoPasta ?? 0) >= 6
                                  ? 'Pasta ${s.assessoramentoPasta} · competência extra'
                                  : 'Pasta ${s.assessoramentoPasta}',
                              style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700),
                            ),
                            visualDensity: VisualDensity.compact,
                            backgroundColor: (s.assessoramentoPasta ?? 0) >= 6
                                ? const Color(0xFFFFFBEB)
                                : SisLiminarTheme.primaryBlue
                                    .withValues(alpha: 0.08),
                            side: BorderSide(
                                color: (s.assessoramentoPasta ?? 0) >= 6
                                    ? const Color(0xFFF59E0B)
                                    : SisLiminarTheme.primaryBlue
                                        .withValues(alpha: 0.25)),
                            padding: EdgeInsets.zero,
                          ),
                        if (vinculadas > 0)
                          Chip(
                            avatar: Icon(Icons.balance_outlined,
                                size: 14,
                                color: Colors.indigo.shade400),
                            label: Text(
                              '$vinculadas liminar(es)',
                              style: const TextStyle(fontSize: 11),
                            ),
                            visualDensity: VisualDensity.compact,
                            backgroundColor: Colors.indigo.shade50,
                            side:
                                BorderSide(color: Colors.indigo.shade200),
                            padding: EdgeInsets.zero,
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _linhaPapel(
                      icon: Icons.support_agent_outlined,
                      cor: const Color(0xFF0D9488),
                      titulo: 'Assessores da pasta',
                      texto: na,
                    ),
                    const SizedBox(height: 6),
                    _linhaPapel(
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
                        '${(s.assessorPastaContatoEmail?.isNotEmpty ?? false) ? ' · ${s.assessorPastaContatoEmail}' : ''}',
                        style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade700,
                            height: 1.35),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          // Coluna de ações (isolada — sem InkWell pai)
          Padding(
            padding: const EdgeInsets.only(top: 4, right: 4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: Icon(Icons.info_outline,
                      color: Colors.grey.shade600),
                  tooltip: 'Descrição e competências',
                  onPressed: () => _mostrarDetalhes(s, na, nr),
                ),
                Tooltip(
                  message: s.ativo ? 'Desativar setor' : 'Ativar setor',
                  child: IconButton(
                    icon: Icon(
                      s.ativo ? Icons.toggle_on : Icons.toggle_off,
                      color: s.ativo
                          ? Colors.green.shade700
                          : Colors.grey.shade500,
                      size: 30,
                    ),
                    onPressed:
                        _operacaoEmAndamento ? null : () => _toggleAtivo(s),
                  ),
                ),
                if (!temPasta)
                  Tooltip(
                    message: podeExcluir
                        ? 'Excluir setor'
                        : 'Setor com $vinculadas liminar(es) vinculada(s) — não pode excluir',
                    child: IconButton(
                      icon: Icon(
                        Icons.delete_outline,
                        color: podeExcluir
                            ? Colors.red.shade700
                            : Colors.grey.shade400,
                      ),
                      onPressed: (!podeExcluir || _operacaoEmAndamento)
                          ? null
                          : () => _excluirSetor(s),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Mesmo padrão visual/interação de [_setorCard]: toque abre o editor de setor.
  Widget _cardPastaExtraNaLista(LiminarPastaExtra e) {
    final titulo =
        e.titulo.trim().isNotEmpty ? e.titulo.trim() : 'Pasta ${e.numero}';
    final siglaTxt =
        e.sigla.trim().isNotEmpty ? e.sigla.trim() : '—';
    const na = '—';
    const nr = '—';

    void abrirEditor() {
      if (_operacaoEmAndamento) return;
      _abrirEditor(preencherDePastaExtra: e);
    }

    return Container(
      decoration: BoxDecoration(
        color: SisLiminarTheme.surface,
        borderRadius: BorderRadius.circular(SisLiminarTheme.radiusMd),
        border: Border.all(color: SisLiminarTheme.outline),
        boxShadow: SisLiminarTheme.cardShadow,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: abrirEditor,
            child: Container(
              width: 4,
              constraints: const BoxConstraints(minHeight: 80),
              decoration: const BoxDecoration(
                color: Color(0xFFF59E0B),
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(SisLiminarTheme.radiusMd),
                  bottomLeft: Radius.circular(SisLiminarTheme.radiusMd),
                ),
              ),
            ),
          ),
          Expanded(
            child: InkWell(
              onTap: abrirEditor,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 14, 0, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            titulo,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 17,
                              color: Color(0xFF0F172A),
                              letterSpacing: -0.02,
                            ),
                          ),
                        ),
                        Container(
                          margin: const EdgeInsets.only(left: 8),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.amber.shade50,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: Colors.amber.shade200),
                          ),
                          child: Text(
                            'Rascunho',
                            style: TextStyle(
                              color: Colors.amber.shade900,
                              fontWeight: FontWeight.w700,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (titulo.trim().isNotEmpty && siglaTxt != '—') ...[
                      const SizedBox(height: 4),
                      Text(
                        'Sigla: $siglaTxt',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Text(
                      'Toque para abrir o formulário e gravar o setor no servidor '
                      '(mesma tela de «Editar setor» dos demais).',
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
                        Chip(
                          avatar: Icon(Icons.edit_note_outlined,
                              size: 14, color: Colors.amber.shade900),
                          label: Text(
                            'Só neste navegador · falta Salvar',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Colors.amber.shade900,
                            ),
                          ),
                          visualDensity: VisualDensity.compact,
                          backgroundColor: Colors.amber.shade50,
                          side: BorderSide(color: Colors.amber.shade200),
                          padding: EdgeInsets.zero,
                        ),
                        Chip(
                          avatar: Icon(Icons.folder_open_outlined,
                              size: 14, color: Colors.amber.shade900),
                          label: Text(
                            'Pasta ${e.numero} · competência extra',
                            style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700),
                          ),
                          visualDensity: VisualDensity.compact,
                          backgroundColor: const Color(0xFFFFFBEB),
                          side: const BorderSide(color: Color(0xFFF59E0B)),
                          padding: EdgeInsets.zero,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _linhaPapel(
                      icon: Icons.support_agent_outlined,
                      cor: const Color(0xFF0D9488),
                      titulo: 'Assessores da pasta',
                      texto: na,
                    ),
                    const SizedBox(height: 6),
                    _linhaPapel(
                      icon: Icons.verified_user_outlined,
                      cor: const Color(0xFF7C3AED),
                      titulo: 'Responsáveis do setor',
                      texto: nr,
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 4, right: 4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: Icon(Icons.info_outline,
                      color: Colors.grey.shade600),
                  tooltip: 'Descrição e competências',
                  onPressed: () => _mostrarDetalhesPastaExtra(e),
                ),
                Tooltip(
                  message: 'Abrir formulário do setor',
                  child: IconButton(
                    icon: const Icon(
                      Icons.edit_outlined,
                      color: SisLiminarTheme.primaryBlue,
                      size: 26,
                    ),
                    onPressed:
                        _operacaoEmAndamento ? null : abrirEditor,
                  ),
                ),
                Tooltip(
                  message: 'Apagar rótulo só deste navegador',
                  child: IconButton(
                    icon: Icon(
                      Icons.delete_outline,
                      color: Colors.red.shade700,
                    ),
                    onPressed: _operacaoEmAndamento
                        ? null
                        : () => unawaited(
                              _confirmarRemoverPastaExtraDoNavegador(e),
                            ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _widgetPastaOuSetorNaLista(
    int numeroPasta,
    List<LiminarSetor> setoresComPastaOrdenados,
    List<LiminarPastaExtra> extrasSemSetorOrdenados,
  ) {
    for (final s in setoresComPastaOrdenados) {
      if (s.assessoramentoPasta == numeroPasta) return _setorCard(s);
    }
    for (final e in extrasSemSetorOrdenados) {
      if (e.numero == numeroPasta) return _cardPastaExtraNaLista(e);
    }
    return const SizedBox.shrink();
  }

  void _mostrarDetalhes(LiminarSetor s, String na, String nr) {
    final na2 = _nomesPorIds(_usuarios, s.assessoresPastaUsuarioIds);
    final nr2 = _nomesPorIds(_usuarios, s.responsaveisSetorUsuarioIds);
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
              Text(s.sigla,
                  style: Theme.of(ctx)
                      .textTheme
                      .titleLarge
                      ?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 12),
              Text(s.descricao, style: const TextStyle(height: 1.4)),
              const SizedBox(height: 16),
              Text('Competências',
                  style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: Colors.grey.shade800)),
              const SizedBox(height: 6),
              Text(s.competencias.isEmpty ? '—' : s.competencias,
                  style: const TextStyle(height: 1.45)),
              const SizedBox(height: 16),
              Text('Assessores da pasta',
                  style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: Colors.grey.shade800)),
              const SizedBox(height: 6),
              Text(na2, style: const TextStyle(height: 1.45)),
              const SizedBox(height: 12),
              Text('Responsáveis do setor',
                  style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: Colors.grey.shade800)),
              const SizedBox(height: 6),
              Text(nr2, style: const TextStyle(height: 1.45)),
            ],
          ),
        ),
      ),
    );
  }

  void _mostrarDetalhesPastaExtra(LiminarPastaExtra e) {
    final titulo =
        e.titulo.trim().isNotEmpty ? e.titulo.trim() : 'Pasta ${e.numero}';
    final sigla =
        e.sigla.trim().isNotEmpty ? e.sigla.trim() : '—';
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
              Text(sigla == '—' ? titulo : sigla,
                  style: Theme.of(ctx)
                      .textTheme
                      .titleLarge
                      ?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 12),
              Text(titulo, style: const TextStyle(height: 1.4)),
              const SizedBox(height: 16),
              Text('Pasta de assessoramento',
                  style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: Colors.grey.shade800)),
              const SizedBox(height: 6),
              Text('Pasta ${e.numero} (competência extra)',
                  style: const TextStyle(height: 1.45)),
              const SizedBox(height: 16),
              Text('Competências',
                  style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: Colors.grey.shade800)),
              const SizedBox(height: 6),
              Text(
                'Preencha ao abrir o formulário (toque no card ou no lápis). '
                'Enquanto não salvar, permanece só como rótulo neste navegador.',
                style: TextStyle(height: 1.45, color: Colors.grey.shade700),
              ),
              const SizedBox(height: 16),
              Text('Assessores da pasta',
                  style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: Colors.grey.shade800)),
              const SizedBox(height: 6),
              const Text('—', style: TextStyle(height: 1.45)),
              const SizedBox(height: 12),
              Text('Responsáveis do setor',
                  style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: Colors.grey.shade800)),
              const SizedBox(height: 6),
              const Text('—', style: TextStyle(height: 1.45)),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmarRemoverPastaExtraDoNavegador(LiminarPastaExtra e) async {
    if (_operacaoEmAndamento) return;
    final rotulo =
        e.sigla.trim().isNotEmpty ? e.sigla.trim() : e.titulo.trim();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Remover Pasta ${e.numero} deste navegador?'),
        content: Text(
          'Isso apaga só o rótulo «$rotulo» guardado localmente neste navegador. '
          'Não altera os setores gravados no servidor (Supabase).',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red.shade700,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remover'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      final atual = await SisLiminarPastasExtrasPrefs.load();
      final filtrada =
          atual.where((x) => x.numero != e.numero).toList();
      await SisLiminarPastasExtrasPrefs.save(filtrada);
      if (!mounted) return;
      setState(() => _extrasCatalogo = filtrada);
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(
            'Pasta ${e.numero} removida do catálogo local.',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      );
    } catch (err) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text('Não foi possível remover: $err')),
      );
    }
  }

  Widget _linhaPapel({
    required IconData icon,
    required Color cor,
    required String titulo,
    required String texto,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: cor),
        const SizedBox(width: 8),
        Expanded(
          child: Text.rich(
            TextSpan(
              style: const TextStyle(
                  fontSize: 12.5, height: 1.4, color: Color(0xFF334155)),
              children: [
                TextSpan(
                    text: '$titulo: ',
                    style: TextStyle(
                        fontWeight: FontWeight.w800, color: cor)),
                TextSpan(text: texto),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _cabecalhoSecao(
      String titulo, IconData icon, Color cor, String subtitulo) {
    return Row(
      children: [
        Icon(icon, color: cor, size: 20),
        const SizedBox(width: 8),
        Expanded(
          child: Text(titulo,
              style: TextStyle(
                  fontSize: 15, fontWeight: FontWeight.w800, color: cor)),
        ),
        Text(subtitulo,
            style:
                TextStyle(fontSize: 12, color: Colors.grey.shade600)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final comPasta = _setores
        .where((s) => s.assessoramentoPasta != null)
        .toList()
      ..sort((a, b) =>
          a.assessoramentoPasta!.compareTo(b.assessoramentoPasta!));
    final semPasta = _setores
        .where((s) => s.assessoramentoPasta == null)
        .toList()
      ..sort((a, b) => a.sigla.compareTo(b.sigla));

    final extrasSemSetor = _extrasCatalogo
        .where((ex) =>
            ex.numero >= 6 &&
            !_setores.any((s) => s.assessoramentoPasta == ex.numero))
        .toList()
      ..sort((a, b) => a.numero.compareTo(b.numero));

    final numsPastasLista = <int>{
      for (final s in comPasta) s.assessoramentoPasta!,
      for (final ex in extrasSemSetor) ex.numero,
    }.toList()
      ..sort();

    final jur = _usuariosModuloJuridico(_usuarios);

    Widget body;

    if (_carregando && _setores.isEmpty) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_erroCarregamento != null && _setores.isEmpty) {
      body = Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Não foi possível carregar: $_erroCarregamento',
                  textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _carregar,
                icon: const Icon(Icons.refresh),
                label: const Text('Tentar novamente'),
              ),
            ],
          ),
        ),
      );
    } else if (_setores.isEmpty && extrasSemSetor.isEmpty) {
      body = Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                  'Nenhum setor retornado. Rode a migração Supabase '
                  '(`liminar_setores`) ou cadastre pelo botão abaixo.',
                  textAlign: TextAlign.center),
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
    } else {
      body = RefreshIndicator(
        onRefresh: _carregar,
        color: SisLiminarTheme.primaryBlue,
        child: ListView(
          controller: _scrollController,
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 120),
          children: [
            // Contador total
            Text(
              '${_setores.length} setor(es) — '
              '${comPasta.length} com pasta · ${semPasta.length} outros',
              style:
                  TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 10),
            // Banner informativo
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
                      '«Nova pasta» (+) inclui a próxima competência extra na lista abaixo '
                      '(na ordem Pasta 1, 2… em geral Pasta 6 em diante), com nome e sigla. '
                      'Enquanto não existir setor no servidor para aquele número, o card é um rascunho: '
                      'toque nele (ou no lápis) para abrir a mesma tela «Editar setor» dos demais e salvar.\n\n'
                      'As pastas 1–5 são fixas no modelo; extras começam na Pasta 6.\n\n'
                      'Toque num card de setor para editar; use o toggle e a lixeira conforme as regras do cartão '
                      '(ex.: só excluir setor sem pasta e sem liminares vinculadas).',
                      style: TextStyle(
                          fontSize: 13,
                          height: 1.45,
                          color: Colors.grey.shade800),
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
                          'Nenhum usuário com módulo '
                          '${ModuloSistema.titulo(ModuloSistema.juridicaSes)} — '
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

            // ── Pastas de assessoramento (mesma lista: setores + extras pendentes) ──
            if (numsPastasLista.isNotEmpty) ...[
              const SizedBox(height: 20),
              _cabecalhoSecao(
                'Setores das pastas de assessoramento',
                Icons.folder_open_outlined,
                SisLiminarTheme.primaryBlue,
                '${numsPastasLista.length} pasta(s) · '
                    '${comPasta.length} com setor no servidor',
              ),
              const SizedBox(height: 10),
              for (final n in numsPastasLista) ...[
                _widgetPastaOuSetorNaLista(n, comPasta, extrasSemSetor),
                const SizedBox(height: 12),
              ],
            ],

            // ── Outros setores ─────────────────────────────────────────
            if (semPasta.isNotEmpty) ...[
              const SizedBox(height: 20),
              _cabecalhoSecao(
                'Outros setores',
                Icons.apartment_outlined,
                Colors.grey.shade700,
                '${semPasta.length} setor(es)',
              ),
              const SizedBox(height: 10),
              for (final s in semPasta) ...[
                _setorCard(s),
                const SizedBox(height: 12),
              ],
            ],
          ],
        ),
      );
    }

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
        actions: [
          IconButton(
            tooltip: 'Novo setor — unidade que atende uma pasta',
            icon: const Icon(Icons.apartment_outlined),
            onPressed:
                _operacaoEmAndamento ? null : () => _abrirEditor(),
          ),
        ],
        bottom: (_carregando || _operacaoEmAndamento)
            ? const PreferredSize(
                preferredSize: Size.fromHeight(3),
                child: LinearProgressIndicator(
                  minHeight: 3,
                  backgroundColor: SisLiminarTheme.outline,
                  color: SisLiminarTheme.primaryBlue,
                ),
              )
            : null,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed:
            _operacaoEmAndamento ? null : () => _abrirCadastroNovaPasta(),
        backgroundColor: SisLiminarTheme.sidebarBg,
        foregroundColor: SisLiminarTheme.onDark,
        elevation: 2,
        tooltip:
            'Cadastra a próxima pasta extra (geralmente Pasta 6 em diante): nome e sigla.',
        icon: const Icon(Icons.create_new_folder_outlined),
        label: const Text('Nova pasta'),
      ),
      body: body,
    );
  }
}

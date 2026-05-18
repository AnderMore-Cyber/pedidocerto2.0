import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../modules/sistema/modulo_sistema.dart';
import '../../../../modules/usuarios/models/usuario_model.dart';
import '../../data/liminares_repository.dart';
import '../../data/sis_liminar_pastas_extras_prefs.dart';
import '../../domain/liminar_assessoramento_pastas.dart';
import '../../domain/liminar_models.dart';
import '../../domain/liminar_subpastas.dart';
import '../sis_liminar_theme.dart';
import '../widgets/sis_liminar_subpastas_arvore_editor.dart';

bool _setorEstruturaOficial(String sigla) {
  const o = {'SAF', 'ATCRUE', 'HOME CARE', 'CRIDAC', 'NAJ'};
  return o.contains(sigla.trim().toUpperCase());
}

const int _kDescMax = 8000;
const int _kCompMax = 12000;

List<LiminarSubpastaNivel1> _cloneArvoreSubpastas(List<LiminarSubpastaNivel1> src) {
  return [
    for (final n in src)
      LiminarSubpastaNivel1(
        id: n.id,
        titulo: n.titulo,
        filhos: [
          for (final f in n.filhos)
            LiminarSubpastaFolha(
              id: f.id,
              titulo: f.titulo,
              assessoresPastaUsuarioIds:
                  List<String>.from(f.assessoresPastaUsuarioIds),
              responsaveisSetorUsuarioIds:
                  List<String>.from(f.responsaveisSetorUsuarioIds),
            ),
        ],
      ),
  ];
}

String? _nomeUsuario(List<UsuarioModel> usuarios, String id) {
  for (final u in usuarios) {
    if (u.id != null && u.id == id) return u.nome;
  }
  return null;
}

String _mensagemErroSalvarSetor(Object e) {
  if (e is TimeoutException) {
    final m = e.message;
    if (m != null && m.trim().isNotEmpty) return m.trim();
    return 'Tempo esgotado ao salvar. Verifique a conexão e tente de novo.';
  }
  if (e is PostgrestException) {
    final m = e.message.trim();
    if (m.isNotEmpty) return m;
    final d = e.details?.toString().trim() ?? '';
    if (d.isNotEmpty) return d;
    final h = e.hint?.trim() ?? '';
    if (h.isNotEmpty) return h;
    final c = e.code?.trim() ?? '';
    if (c.isNotEmpty) return 'Erro ao gravar (código $c).';
  }
  var s = e.toString();
  if (s.startsWith('Exception: ')) s = s.substring(11);
  return s.trim().isNotEmpty
      ? s.trim()
      : 'Erro desconhecido ao salvar o setor.';
}

/// Tela cheia para novo/editar setor (`liminar_setores`). Evita `AlertDialog` no web, onde o fluxo travava.
class SisLiminarSetorEditorPage extends StatefulWidget {
  const SisLiminarSetorEditorPage({
    super.key,
    required this.repo,
    required this.existente,
    required this.usuariosJuridico,
    required this.todosUsuariosParaNome,
    this.pastaInicialNovoSetor,
    this.siglaInicialNovoSetor,
    this.descricaoInicialNovoSetor,
  });

  final LiminaresRepository repo;
  final LiminarSetor? existente;
  final List<UsuarioModel> usuariosJuridico;
  final List<UsuarioModel> todosUsuariosParaNome;
  /// Só para **novo** setor: vem de «Nova pasta» / card na lista.
  final int? pastaInicialNovoSetor;
  final String? siglaInicialNovoSetor;
  final String? descricaoInicialNovoSetor;

  @override
  State<SisLiminarSetorEditorPage> createState() =>
      _SisLiminarSetorEditorPageState();
}

class _SisLiminarSetorEditorPageState extends State<SisLiminarSetorEditorPage> {
  late final TextEditingController _sigla;
  late final TextEditingController _desc;
  late final TextEditingController _comp;
  late final TextEditingController _cat;
  late final TextEditingController _ord;
  late final TextEditingController _contatoNome;
  late final TextEditingController _contatoEmail;
  late int? _pasta;
  late List<String> _assessoresIds;
  late List<String> _responsaveisIds;
  late List<LiminarSubpastaNivel1> _subpastasAssessor;
  late List<LiminarSubpastaNivel1> _subpastasSetor;
  late bool _ativo;
  final _formKey = GlobalKey<FormState>();
  bool _salvando = false;

  bool get _bloqueiaEstrutura =>
      widget.existente != null &&
      _setorEstruturaOficial(widget.existente!.sigla);

  @override
  void initState() {
    super.initState();
    final e = widget.existente;
    _sigla = TextEditingController(
      text: e?.sigla ?? widget.siglaInicialNovoSetor ?? '',
    );
    _desc = TextEditingController(
      text: e?.descricao ?? widget.descricaoInicialNovoSetor ?? '',
    );
    _comp = TextEditingController(text: e?.competencias ?? '');
    _cat = TextEditingController(text: e?.categoria ?? '');
    _ord = TextEditingController(text: e != null ? '${e.sortOrder}' : '0');
    _contatoNome =
        TextEditingController(text: e?.assessorPastaContatoNome ?? '');
    _contatoEmail =
        TextEditingController(text: e?.assessorPastaContatoEmail ?? '');
    _pasta = e?.assessoramentoPasta ?? widget.pastaInicialNovoSetor;
    _assessoresIds =
        List<String>.from(e?.assessoresPastaUsuarioIds ?? const []);
    _responsaveisIds =
        List<String>.from(e?.responsaveisSetorUsuarioIds ?? const []);
    _ativo = e?.ativo ?? true;
    _subpastasAssessor =
        _cloneArvoreSubpastas(e?.subpastasAssessoramento ?? const []);
    _subpastasSetor = _cloneArvoreSubpastas(e?.subpastasSetor ?? const []);
  }

  @override
  void dispose() {
    _sigla.dispose();
    _desc.dispose();
    _comp.dispose();
    _cat.dispose();
    _ord.dispose();
    _contatoNome.dispose();
    _contatoEmail.dispose();
    super.dispose();
  }

  Future<void> _escolherUsuario({
    required String titulo,
    required List<String> jaEscolhidos,
    required void Function(String id) onAdd,
  }) async {
    final dispo = widget.usuariosJuridico
        .where((u) =>
            u.id != null && u.id!.isNotEmpty && !jaEscolhidos.contains(u.id))
        .toList();
    if (dispo.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(
            widget.usuariosJuridico.isEmpty
                ? 'Nenhum usuário com acesso ao módulo Gestão Jurídica (${ModuloSistema.juridicaSes}).'
                : 'Todos os usuários elegíveis já foram adicionados.',
            style: const TextStyle(color: Colors.white, height: 1.35),
          ),
        ),
      );
      return;
    }
    final escolhido = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Text(
                titulo,
                style: Theme.of(ctx)
                    .textTheme
                    .titleSmall
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            SizedBox(
              height: 320,
              child: ListView.builder(
                itemCount: dispo.length,
                itemBuilder: (c, i) {
                  final u = dispo[i];
                  return ListTile(
                    title: Text(u.nome),
                    subtitle: u.email != null && u.email!.trim().isNotEmpty
                        ? Text(u.email!,
                            maxLines: 1, overflow: TextOverflow.ellipsis)
                        : null,
                    onTap: () => Navigator.pop(ctx, u.id),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
    if (escolhido != null && escolhido.isNotEmpty) {
      setState(() => onAdd(escolhido));
    }
  }

  Future<void> _persistir() async {
    final idExistente = widget.existente?.id.trim();
    if (idExistente == null || idExistente.isEmpty) {
      await widget.repo.criarLiminarSetor(
        sigla: _sigla.text.trim(),
        descricao: _desc.text.trim(),
        competencias: _comp.text.trim(),
        categoria: _cat.text.trim().isEmpty ? null : _cat.text.trim(),
        ativo: _ativo,
        sortOrder: int.parse(_ord.text.trim()),
        assessoramentoPasta: _pasta,
        assessoresPastaUsuarioIds: List<String>.from(_assessoresIds),
        responsaveisSetorUsuarioIds: List<String>.from(_responsaveisIds),
        assessorPastaContatoNome: () {
          final t = _contatoNome.text.trim();
          return t.isEmpty ? null : t;
        }(),
        assessorPastaContatoEmail: () {
          final t = _contatoEmail.text.trim();
          return t.isEmpty ? null : t;
        }(),
        subpastasAssessoramento:
            List<LiminarSubpastaNivel1>.from(_subpastasAssessor),
        subpastasSetor: List<LiminarSubpastaNivel1>.from(_subpastasSetor),
      );
    } else {
      await widget.repo.atualizarLiminarSetor(
        LiminarSetor(
          id: idExistente,
          sigla: _sigla.text.trim(),
          descricao: _desc.text.trim(),
          competencias: _comp.text.trim(),
          categoria: _cat.text.trim().isEmpty ? null : _cat.text.trim(),
          ativo: _ativo,
          sortOrder: int.parse(_ord.text.trim()),
          assessoramentoPasta: _pasta,
          assessoresPastaUsuarioIds: List<String>.from(_assessoresIds),
          responsaveisSetorUsuarioIds: List<String>.from(_responsaveisIds),
          assessorPastaContatoNome: () {
            final t = _contatoNome.text.trim();
            return t.isEmpty ? null : t;
          }(),
          assessorPastaContatoEmail: () {
            final t = _contatoEmail.text.trim();
            return t.isEmpty ? null : t;
          }(),
          subpastasAssessoramento:
              List<LiminarSubpastaNivel1>.from(_subpastasAssessor),
          subpastasSetor: List<LiminarSubpastaNivel1>.from(_subpastasSetor),
        ),
      );
    }
  }

  Future<void> _registrarPastaExtraNoCatalogoLocal() async {
    final n = _pasta;
    if (n == null || n < 6) return;
    final titulo = _desc.text.trim();
    final sigla = _sigla.text.trim();
    if (titulo.isEmpty || sigla.isEmpty) return;
    try {
      final extras = await SisLiminarPastasExtrasPrefs.load();
      final byNum = {for (final x in extras) x.numero: x};
      byNum[n] = LiminarPastaExtra(numero: n, titulo: titulo, sigla: sigla);
      final merged = byNum.values.toList()
        ..sort((a, b) => a.numero.compareTo(b.numero));
      await SisLiminarPastasExtrasPrefs.save(merged);
    } catch (_) {}
  }

  Future<void> _salvar() async {
    if (_salvando) return;
    if (_formKey.currentState?.validate() != true) return;

    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _salvando = true);

    Object? erro;
    try {
      await _persistir().timeout(
        const Duration(seconds: 45),
        onTimeout: () => throw TimeoutException(
          'O servidor não respondeu a tempo ao salvar o setor. '
          'Verifique a conexão ou tente novamente.',
        ),
      );
    } catch (e) {
      erro = e;
    } finally {
      if (mounted) setState(() => _salvando = false);
    }

    if (erro != null) {
      if (mounted) {
        final msg = _mensagemErroSalvarSetor(erro);
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFFB71C1C),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 8),
            content: Text(
              'Não foi possível salvar: $msg',
              style: const TextStyle(color: Colors.white, height: 1.35),
            ),
          ),
        );
      }
      return;
    }

    if (!mounted) return;
    await _registrarPastaExtraNoCatalogoLocal();
    if (!mounted) return;
    await Future<void>.delayed(Duration.zero);
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  Widget _campoPasta() {
    return DropdownButtonFormField<int?>(
      initialValue: _pasta,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: 'Pasta de assessoramento',
        border: const OutlineInputBorder(),
        helperText: _bloqueiaEstrutura
            ? 'Pasta oficial — não altere.'
            : 'Um setor ativo por pasta. Cadastre competências extras com «Nova pasta» na lista de setores.',
      ),
      items: [
        const DropdownMenuItem<int?>(value: null, child: Text('Nenhuma')),
        for (int i = 1; i <= 20; i++)
          DropdownMenuItem<int>(
            value: i,
            child: Text('Pasta $i'),
          ),
      ],
      onChanged: (_bloqueiaEstrutura || _salvando)
          ? null
          : (v) => setState(() => _pasta = v),
    );
  }

  Widget _secaoMultiplos({
    required String titulo,
    required String subtitulo,
    required List<String> ids,
    required VoidCallback onAdicionar,
    required void Function(String id) onRemover,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          titulo,
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 14,
            color: Color(0xFF0F172A),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitulo,
          style: TextStyle(
            fontSize: 12,
            height: 1.35,
            color: Colors.grey.shade700,
          ),
        ),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: SisLiminarTheme.pageBg,
            borderRadius: BorderRadius.circular(SisLiminarTheme.radiusSm),
            border: Border.all(color: SisLiminarTheme.outline),
          ),
          child: ids.isEmpty
              ? Text(
                  'Nenhum selecionado.',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey.shade600,
                    fontStyle: FontStyle.italic,
                  ),
                )
              : Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final id in ids)
                      InputChip(
                        label: Text(
                          _nomeUsuario(widget.todosUsuariosParaNome, id) ?? id,
                        ),
                        onDeleted: () => setState(() => onRemover(id)),
                      ),
                  ],
                ),
        ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: _salvando ? null : onAdicionar,
            icon: const Icon(Icons.person_add_alt_1_outlined, size: 18),
            label: const Text('Adicionar'),
            style: OutlinedButton.styleFrom(
              foregroundColor: SisLiminarTheme.sidebarBg,
              side: const BorderSide(color: SisLiminarTheme.outline),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final titulo = widget.existente == null ? 'Novo setor' : 'Editar setor';

    return PopScope(
      canPop: !_salvando,
      child: Scaffold(
        backgroundColor: SisLiminarTheme.pageBg,
        appBar: AppBar(
          title: Text(
            titulo,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
          ),
          backgroundColor: SisLiminarTheme.surface,
          foregroundColor: const Color(0xFF0F172A),
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 1,
          actions: [
            if (_salvando)
              const Padding(
                padding: EdgeInsets.only(right: 20),
                child: Center(
                  child: SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: SisLiminarTheme.sidebarBg,
                    foregroundColor: SisLiminarTheme.onDark,
                  ),
                  onPressed: _salvar,
                  child: const Text('Salvar'),
                ),
              ),
          ],
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 60),
              children: [
                // ── Cabeçalho ──────────────────────────────────────────────
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color:
                            SisLiminarTheme.primaryBlue.withValues(alpha: 0.12),
                        borderRadius:
                            BorderRadius.circular(SisLiminarTheme.radiusSm),
                      ),
                      child: Icon(
                        widget.existente == null
                            ? Icons.add_circle_outline
                            : Icons.edit_outlined,
                        color: SisLiminarTheme.primaryBlue,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Identificação, pasta de assessoramento e papéis no módulo jurídico.',
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.35,
                          color: Colors.grey.shade700,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                // ── Formulário ─────────────────────────────────────────────
                Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Sigla + Ordem lado a lado
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            flex: 3,
                            child: TextFormField(
                              controller: _sigla,
                              readOnly: _bloqueiaEstrutura || _salvando,
                              decoration: InputDecoration(
                                labelText: 'Sigla',
                                border: const OutlineInputBorder(),
                                helperText: _bloqueiaEstrutura
                                    ? 'Sigla oficial — não pode ser alterada.'
                                    : null,
                              ),
                              textCapitalization: TextCapitalization.characters,
                              validator: (v) {
                                if (v == null || v.trim().isEmpty) {
                                  return 'Informe a sigla.';
                                }
                                return null;
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 2,
                            child: TextFormField(
                              controller: _ord,
                              readOnly: _bloqueiaEstrutura || _salvando,
                              decoration: InputDecoration(
                                labelText: 'Ordem',
                                border: const OutlineInputBorder(),
                                helperText: _bloqueiaEstrutura
                                    ? 'Ordem fixa.'
                                    : 'Ordem de exibição.',
                              ),
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly
                              ],
                              validator: (v) {
                                if (v == null || v.trim().isEmpty) {
                                  return 'Informe.';
                                }
                                if (int.tryParse(v.trim()) == null) {
                                  return 'Inválido.';
                                }
                                return null;
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _desc,
                        maxLines: 3,
                        maxLength: _kDescMax,
                        readOnly: _salvando,
                        buildCounter: (context,
                                {required currentLength,
                                required isFocused,
                                maxLength}) =>
                            Text(
                          '$currentLength / ${maxLength ?? _kDescMax}',
                          style: TextStyle(
                              fontSize: 11, color: Colors.grey.shade700),
                        ),
                        decoration: InputDecoration(
                          labelText: 'Descrição',
                          border: const OutlineInputBorder(),
                          helperText: _bloqueiaEstrutura
                              ? 'Nome exibido em todo o módulo para esta pasta.'
                              : null,
                        ),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) {
                            return 'Informe a descrição.';
                          }
                          if (v.length > _kDescMax) {
                            return 'Muito longa (máx. $_kDescMax car.).';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _comp,
                        maxLines: 4,
                        maxLength: _kCompMax,
                        readOnly: _salvando,
                        buildCounter: (context,
                                {required currentLength,
                                required isFocused,
                                maxLength}) =>
                            Text(
                          '$currentLength / ${maxLength ?? _kCompMax}',
                          style: TextStyle(
                              fontSize: 11, color: Colors.grey.shade700),
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Competências',
                          border: OutlineInputBorder(),
                          alignLabelWithHint: true,
                        ),
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) {
                            return 'Descreva as competências.';
                          }
                          if (v.length > _kCompMax) {
                            return 'Muito longa (máx. $_kCompMax car.).';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      // Categoria + Pasta lado a lado
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _cat,
                              readOnly: _salvando,
                              decoration: const InputDecoration(
                                labelText: 'Categoria (opcional)',
                                border: OutlineInputBorder(),
                                hintText: 'juridico, saude_mt…',
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _campoPasta(),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      // ── Ativo ──────────────────────────────────────────
                      Container(
                        decoration: BoxDecoration(
                          border: Border.all(color: SisLiminarTheme.outline),
                          borderRadius:
                              BorderRadius.circular(SisLiminarTheme.radiusSm),
                        ),
                        child: SwitchListTile(
                          title: const Text('Setor ativo'),
                          subtitle: const Text(
                            'Setores inativos não aparecem ao criar uma liminar.',
                          ),
                          value: _ativo,
                          onChanged: _salvando
                              ? null
                              : (b) => setState(() => _ativo = b),
                        ),
                      ),
                      const SizedBox(height: 20),
                      // ── Papéis ─────────────────────────────────────────
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: SisLiminarTheme.primaryBlue
                              .withValues(alpha: 0.05),
                          borderRadius:
                              BorderRadius.circular(SisLiminarTheme.radiusSm),
                          border: Border.all(color: SisLiminarTheme.outline),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Papéis (módulo Gestão Jurídica)',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleSmall
                                  ?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: const Color(0xFF0F172A),
                                  ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Lista restrita a quem tem acesso a '
                              '«${ModuloSistema.titulo(ModuloSistema.juridicaSes)}» '
                              '(${ModuloSistema.juridicaSes}). O assessor da pasta '
                              'acompanha e encaminha; o responsável do setor responde '
                              'formalmente na pasta.',
                              style: TextStyle(
                                fontSize: 12,
                                height: 1.4,
                                color: Colors.grey.shade800,
                              ),
                            ),
                            const SizedBox(height: 16),
                            _secaoMultiplos(
                              titulo: 'Assessores da pasta',
                              subtitulo:
                                  'Podem registrar leitura da pasta ao abrir a liminar.',
                              ids: _assessoresIds,
                              onAdicionar: () => _escolherUsuario(
                                titulo: 'Adicionar assessor da pasta',
                                jaEscolhidos: _assessoresIds,
                                onAdd: (id) =>
                                    setState(() => _assessoresIds.add(id)),
                              ),
                              onRemover: (id) =>
                                  setState(() => _assessoresIds.remove(id)),
                            ),
                            const SizedBox(height: 16),
                            _secaoMultiplos(
                              titulo: 'Responsáveis do setor (nesta pasta)',
                              subtitulo:
                                  'Podem registrar recebimento da pasta ao abrir a liminar.',
                              ids: _responsaveisIds,
                              onAdicionar: () => _escolherUsuario(
                                titulo: 'Adicionar responsável do setor',
                                jaEscolhidos: _responsaveisIds,
                                onAdd: (id) =>
                                    setState(() => _responsaveisIds.add(id)),
                              ),
                              onRemover: (id) =>
                                  setState(() => _responsaveisIds.remove(id)),
                            ),
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    controller: _contatoNome,
                                    readOnly: _salvando,
                                    decoration: const InputDecoration(
                                      labelText:
                                          'Nota / contato do assessor (opcional)',
                                      border: OutlineInputBorder(),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: TextFormField(
                                    controller: _contatoEmail,
                                    readOnly: _salvando,
                                    decoration: const InputDecoration(
                                      labelText: 'E-mail de contato (opcional)',
                                      border: OutlineInputBorder(),
                                    ),
                                    keyboardType: TextInputType.emailAddress,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    if (_pasta != null) ...[
                      const SizedBox(height: 22),
                      SisLiminarSubpastasArvoreEditor(
                        titulo: 'Subpastas — assessores',
                        subtitulo:
                            'Dois níveis no Ambiente de trabalho (coluna Pastas). '
                            'Lista vazia na folha herda os assessores da pasta.',
                        ehArvoreAssessor: true,
                        niveis: _subpastasAssessor,
                        onChanged: (v) =>
                            setState(() => _subpastasAssessor = v),
                        readOnly: _salvando,
                        usuariosJuridico: widget.usuariosJuridico,
                        todosUsuariosParaNome: widget.todosUsuariosParaNome,
                      ),
                      const SizedBox(height: 16),
                      SisLiminarSubpastasArvoreEditor(
                        titulo: 'Subpastas — responsáveis do setor',
                        subtitulo:
                            'Coluna Setores no Ambiente de trabalho. Lista vazia herda os responsáveis da pasta.',
                        ehArvoreAssessor: false,
                        niveis: _subpastasSetor,
                        onChanged: (v) =>
                            setState(() => _subpastasSetor = v),
                        readOnly: _salvando,
                        usuariosJuridico: widget.usuariosJuridico,
                        todosUsuariosParaNome: widget.todosUsuariosParaNome,
                      ),
                    ],
                    ],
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

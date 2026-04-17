import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../modules/sistema/modulo_sistema.dart';
import '../../../../modules/usuarios/models/usuario_model.dart';
import '../../../../modules/usuarios/repositories/usuario_repository.dart';
import '../../data/liminares_repository.dart';
import '../../domain/liminar_models.dart';
import '../sis_liminar_theme.dart';

bool _setorEstruturaOficial(String sigla) {
  const o = {'SAF', 'ATCRUE', 'HOME CARE', 'CRIDAC', 'NAJ'};
  return o.contains(sigla.trim().toUpperCase());
}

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

/// Resultado do diálogo de edição (campos persistidos em `liminar_setores`).
class _LiminarSetorEditorPayload {
  const _LiminarSetorEditorPayload({
    required this.sigla,
    required this.descricao,
    required this.competencias,
    required this.categoria,
    required this.sortOrder,
    required this.assessoramentoPasta,
    required this.assessoresPastaUsuarioIds,
    required this.responsaveisSetorUsuarioIds,
    required this.assessorPastaContatoNome,
    required this.assessorPastaContatoEmail,
    required this.ativo,
  });

  final String sigla;
  final String descricao;
  final String competencias;
  final String? categoria;
  final int sortOrder;
  final int? assessoramentoPasta;
  final List<String> assessoresPastaUsuarioIds;
  final List<String> responsaveisSetorUsuarioIds;
  final String? assessorPastaContatoNome;
  final String? assessorPastaContatoEmail;
  final bool ativo;
}

class _LiminarSetorEditorDialog extends StatefulWidget {
  const _LiminarSetorEditorDialog({
    required this.existente,
    required this.usuariosJuridico,
    required this.todosUsuariosParaNome,
  });

  final LiminarSetor? existente;
  final List<UsuarioModel> usuariosJuridico;
  final List<UsuarioModel> todosUsuariosParaNome;

  @override
  State<_LiminarSetorEditorDialog> createState() => _LiminarSetorEditorDialogState();
}

class _LiminarSetorEditorDialogState extends State<_LiminarSetorEditorDialog> {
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
  late bool _ativo;
  final _formKey = GlobalKey<FormState>();

  bool get _bloqueiaEstrutura =>
      widget.existente != null && _setorEstruturaOficial(widget.existente!.sigla);

  @override
  void initState() {
    super.initState();
    final e = widget.existente;
    _sigla = TextEditingController(text: e?.sigla ?? '');
    _desc = TextEditingController(text: e?.descricao ?? '');
    _comp = TextEditingController(text: e?.competencias ?? '');
    _cat = TextEditingController(text: e?.categoria ?? '');
    _ord = TextEditingController(text: e != null ? '${e.sortOrder}' : '0');
    _contatoNome = TextEditingController(text: e?.assessorPastaContatoNome ?? '');
    _contatoEmail = TextEditingController(text: e?.assessorPastaContatoEmail ?? '');
    _pasta = e?.assessoramentoPasta;
    _assessoresIds = List<String>.from(e?.assessoresPastaUsuarioIds ?? const []);
    _responsaveisIds = List<String>.from(e?.responsaveisSetorUsuarioIds ?? const []);
    _ativo = e?.ativo ?? true;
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
        .where((u) => u.id != null && u.id!.isNotEmpty && !jaEscolhidos.contains(u.id))
        .toList();
    if (dispo.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.usuariosJuridico.isEmpty
                  ? 'Nenhum usuário com acesso ao módulo Gestão Jurídica (${ModuloSistema.juridicaSes}).'
                  : 'Todos os usuários elegíveis já foram adicionados.',
            ),
          ),
        );
      }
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
                style: Theme.of(ctx).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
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
                        ? Text(u.email!, maxLines: 1, overflow: TextOverflow.ellipsis)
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
        Text(titulo, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
        const SizedBox(height: 4),
        Text(subtitulo, style: TextStyle(fontSize: 12, height: 1.35, color: Colors.grey.shade700)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final id in ids)
              InputChip(
                label: Text(_nomeUsuario(widget.todosUsuariosParaNome, id) ?? id),
                onDeleted: () => setState(() => onRemover(id)),
              ),
          ],
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: onAdicionar,
          icon: const Icon(Icons.person_add_alt_1_outlined, size: 18),
          label: const Text('Adicionar'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.existente == null ? 'Novo setor' : 'Editar setor'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _sigla,
                  readOnly: _bloqueiaEstrutura,
                  decoration: InputDecoration(
                    labelText: 'Sigla',
                    border: const OutlineInputBorder(),
                    helperText: _bloqueiaEstrutura
                        ? 'Sigla oficial: não pode ser alterada.'
                        : null,
                  ),
                  textCapitalization: TextCapitalization.characters,
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return 'Informe a sigla.';
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _desc,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Descrição',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return 'Informe a descrição.';
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _comp,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    labelText: 'Competências',
                    border: OutlineInputBorder(),
                    alignLabelWithHint: true,
                  ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) {
                      return 'Descreva as competências (pode ser resumido).';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _cat,
                  decoration: const InputDecoration(
                    labelText: 'Categoria (opcional)',
                    border: OutlineInputBorder(),
                    hintText: 'juridico, saude_mt, interno…',
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _ord,
                  readOnly: _bloqueiaEstrutura,
                  decoration: InputDecoration(
                    labelText: 'Ordem de exibição',
                    border: const OutlineInputBorder(),
                    helperText: _bloqueiaEstrutura ? 'Ordem fixa para setor oficial.' : null,
                  ),
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return 'Informe um número.';
                    if (int.tryParse(v.trim()) == null) return 'Número inválido.';
                    return null;
                  },
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<int?>(
                  key: ValueKey('pasta-$_pasta-${_bloqueiaEstrutura ? 1 : 0}'),
                  initialValue: _pasta,
                  decoration: InputDecoration(
                    labelText: 'Pasta de assessoramento (opcional)',
                    helperText: _bloqueiaEstrutura
                        ? 'Pasta oficial vinculada a esta sigla — não altere.'
                        : 'Oficial: 1 SAF, 2 ATCRUE, 3 HOME CARE, 4 CRIDAC, 5 NAJ. Um setor ativo por pasta.',
                    border: const OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem<int?>(value: null, child: Text('Nenhuma')),
                    DropdownMenuItem(value: 1, child: Text('Pasta 1 — Medicamentos e Insumos')),
                    DropdownMenuItem(value: 2, child: Text('Pasta 2 — Procedimento')),
                    DropdownMenuItem(value: 3, child: Text('Pasta 3 — Home Care')),
                    DropdownMenuItem(value: 4, child: Text('Pasta 4 — Acolhimento')),
                    DropdownMenuItem(value: 5, child: Text('Pasta 5 — Especialidade Médica')),
                  ],
                  onChanged: _bloqueiaEstrutura ? null : (v) => setState(() => _pasta = v),
                ),
                const SizedBox(height: 16),
                Text(
                  'Papéis (apenas módulo Gestão Jurídica)',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                Text(
                  'Lista restrita a quem tem acesso a «${ModuloSistema.titulo(ModuloSistema.juridicaSes)}» '
                  '(${ModuloSistema.juridicaSes}). O assessor da pasta acompanha e encaminha; o responsável '
                  'do setor responde formalmente na pasta.',
                  style: TextStyle(fontSize: 12, height: 1.35, color: Colors.grey.shade700),
                ),
                const SizedBox(height: 12),
                _secaoMultiplos(
                  titulo: 'Assessores da pasta',
                  subtitulo: 'Podem registrar leitura da pasta ao abrir a liminar.',
                  ids: _assessoresIds,
                  onAdicionar: () => _escolherUsuario(
                    titulo: 'Adicionar assessor da pasta',
                    jaEscolhidos: _assessoresIds,
                    onAdd: (id) => setState(() => _assessoresIds.add(id)),
                  ),
                  onRemover: (id) => setState(() => _assessoresIds.remove(id)),
                ),
                const SizedBox(height: 16),
                _secaoMultiplos(
                  titulo: 'Responsáveis do setor (nesta pasta)',
                  subtitulo: 'Podem registrar recebimento da pasta ao abrir a liminar.',
                  ids: _responsaveisIds,
                  onAdicionar: () => _escolherUsuario(
                    titulo: 'Adicionar responsável do setor',
                    jaEscolhidos: _responsaveisIds,
                    onAdd: (id) => setState(() => _responsaveisIds.add(id)),
                  ),
                  onRemover: (id) => setState(() => _responsaveisIds.remove(id)),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _contatoNome,
                  decoration: const InputDecoration(
                    labelText: 'Nota / contato do assessor (opcional)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _contatoEmail,
                  decoration: const InputDecoration(
                    labelText: 'E-mail de contato do assessor (opcional)',
                    border: OutlineInputBorder(),
                  ),
                  keyboardType: TextInputType.emailAddress,
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Ativo'),
                  subtitle: const Text('Setores inativos não aparecem na nova liminar.'),
                  value: _ativo,
                  onChanged: (b) => setState(() => _ativo = b),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(
          onPressed: () {
            if (_formKey.currentState?.validate() != true) return;
            Navigator.pop(
              context,
              _LiminarSetorEditorPayload(
                sigla: _sigla.text.trim(),
                descricao: _desc.text.trim(),
                competencias: _comp.text.trim(),
                categoria: _cat.text.trim().isEmpty ? null : _cat.text.trim(),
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
                ativo: _ativo,
              ),
            );
          },
          child: const Text('Salvar'),
        ),
      ],
    );
  }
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

  Future<({List<LiminarSetor> setores, List<UsuarioModel> usuarios})> _carregar() async {
    final setores = await widget.repo.listarSetoresLiminar(apenasAtivos: false);
    final usuarios = await UsuarioRepository().getUsuarios();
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

    final payload = await showDialog<_LiminarSetorEditorPayload>(
      context: context,
      builder: (ctx) => _LiminarSetorEditorDialog(
        existente: existente,
        usuariosJuridico: juridico,
        todosUsuariosParaNome: todos,
      ),
    );

    if (payload == null || !mounted) return;

    try {
      if (existente == null) {
        await widget.repo.criarLiminarSetor(
          sigla: payload.sigla,
          descricao: payload.descricao,
          competencias: payload.competencias,
          categoria: payload.categoria,
          ativo: payload.ativo,
          sortOrder: payload.sortOrder,
          assessoramentoPasta: payload.assessoramentoPasta,
          assessoresPastaUsuarioIds: payload.assessoresPastaUsuarioIds,
          responsaveisSetorUsuarioIds: payload.responsaveisSetorUsuarioIds,
          assessorPastaContatoNome: payload.assessorPastaContatoNome,
          assessorPastaContatoEmail: payload.assessorPastaContatoEmail,
        );
      } else {
        await widget.repo.atualizarLiminarSetor(
          LiminarSetor(
            id: existente.id,
            sigla: payload.sigla,
            descricao: payload.descricao,
            competencias: payload.competencias,
            categoria: payload.categoria,
            ativo: payload.ativo,
            sortOrder: payload.sortOrder,
            assessoramentoPasta: payload.assessoramentoPasta,
            assessoresPastaUsuarioIds: payload.assessoresPastaUsuarioIds,
            responsaveisSetorUsuarioIds: payload.responsaveisSetorUsuarioIds,
            assessorPastaContatoNome: payload.assessorPastaContatoNome,
            assessorPastaContatoEmail: payload.assessorPastaContatoEmail,
          ),
        );
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Setor salvo.')));
        _recarregar();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro ao salvar: $e')));
      }
    }
  }

  Widget _setorCard(LiminarSetor s, List<UsuarioModel> todosUsuarios) {
    final na = _nomesPorIds(todosUsuarios, s.assessoresPastaUsuarioIds);
    final nr = _nomesPorIds(todosUsuarios, s.responsaveisSetorUsuarioIds);
    return Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        title: Text(
          s.sigla,
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: s.ativo ? null : Colors.grey,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Text(s.descricao),
            if (s.categoria != null && s.categoria!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Chip(
                  label: Text(s.categoria!, style: const TextStyle(fontSize: 11)),
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                ),
              ),
            if (s.assessoramentoPasta != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Chip(
                  label: Text(
                    'Pasta ${s.assessoramentoPasta}',
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                  ),
                  backgroundColor: Colors.indigo.shade50,
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                ),
              ),
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Assessores da pasta: $na',
                style: TextStyle(
                  fontSize: 12,
                  height: 1.35,
                  color: Colors.teal.shade900,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Responsáveis do setor: $nr',
                style: TextStyle(
                  fontSize: 12,
                  height: 1.35,
                  color: Colors.deepPurple.shade900,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (s.assessorPastaContatoNome != null && s.assessorPastaContatoNome!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Contato (nota): ${s.assessorPastaContatoNome}'
                  '${(s.assessorPastaContatoEmail != null && s.assessorPastaContatoEmail!.isNotEmpty) ? ' · ${s.assessorPastaContatoEmail}' : ''}',
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
                ),
              ),
            if (!s.ativo)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'Inativo',
                  style: TextStyle(
                    color: Colors.orange.shade800,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
              ),
          ],
        ),
        isThreeLine: true,
        trailing: IconButton(
          icon: const Icon(Icons.info_outline),
          tooltip: 'Descrição e competências',
          onPressed: () {
            showModalBottomSheet<void>(
              context: context,
              showDragHandle: true,
              builder: (ctx) => Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.sigla,
                        style: Theme.of(ctx).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 12),
                      Text(s.descricao, style: const TextStyle(height: 1.4)),
                      const SizedBox(height: 16),
                      Text(
                        'Competências',
                        style: TextStyle(fontWeight: FontWeight.w700, color: Colors.grey.shade800),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        s.competencias.isEmpty ? '—' : s.competencias,
                        style: const TextStyle(height: 1.45),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Assessores da pasta',
                        style: TextStyle(fontWeight: FontWeight.w700, color: Colors.grey.shade800),
                      ),
                      const SizedBox(height: 6),
                      Text(na, style: const TextStyle(height: 1.45)),
                      const SizedBox(height: 12),
                      Text(
                        'Responsáveis do setor',
                        style: TextStyle(fontWeight: FontWeight.w700, color: Colors.grey.shade800),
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
        onTap: () => _abrirEditor(existente: s, usuarios: todosUsuarios),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Setores responsáveis pelas pastas'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        elevation: 0,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _abrirEditor(),
        backgroundColor: SisLiminarTheme.sidebarBg,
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

          final responsaveis = list.where((s) => s.assessoramentoPasta != null).toList()
            ..sort((a, b) => a.assessoramentoPasta!.compareTo(b.assessoramentoPasta!));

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
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'Referência: SAF, ATCRUE, HOME CARE, CRIDAC e NAJ (um por pasta 1–5). '
                  'Assessores e responsáveis vêm só de quem tem acesso a Gestão Jurídica. '
                  'Nos cinco setores oficiais, sigla, ordem e pasta não são editáveis.',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: Colors.grey.shade800,
                  ),
                ),
                if (jur.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      'Nenhum usuário com módulo ${ModuloSistema.titulo(ModuloSistema.juridicaSes)} — '
                      'libere o módulo em cadastro/aprovação para preencher os papéis.',
                      style: TextStyle(fontSize: 12, color: Colors.orange.shade900),
                    ),
                  ),
                const SizedBox(height: 16),
                ...responsaveis.expand((s) => [_setorCard(s, usuarios), const SizedBox(height: 8)]),
              ],
            ),
          );
        },
      ),
    );
  }
}

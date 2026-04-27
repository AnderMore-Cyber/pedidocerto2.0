import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../modules/usuarios/models/usuario_model.dart';
import 'fluxo_isometrico_repository.dart';
import 'fluxo_isometrico_screen.dart';

/// Lista rascunhos e fluxos salvos; novo fluxo exige nome (criado_em no servidor).
class FluxoIsometricoInicioScreen extends StatefulWidget {
  const FluxoIsometricoInicioScreen({
    super.key,
    this.usuarioLogado,
    this.onAbrirMeusDados,
    this.onSair,
  });

  final UsuarioModel? usuarioLogado;
  final VoidCallback? onAbrirMeusDados;
  final VoidCallback? onSair;

  @override
  State<FluxoIsometricoInicioScreen> createState() =>
      _FluxoIsometricoInicioScreenState();
}

class _FluxoIsometricoInicioScreenState extends State<FluxoIsometricoInicioScreen>
    with SingleTickerProviderStateMixin {
  final _repo = FluxoIsometricoRepository();
  late TabController _tab;
  bool _carregando = true;
  List<FluxoIsometricoListaItem> _rascunhos = [];
  List<FluxoIsometricoListaItem> _salvos = [];

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 2, vsync: this);
    _recarregar();
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  Future<void> _recarregar() async {
    setState(() => _carregando = true);
    final admin = widget.usuarioLogado?.isAdministrador ?? false;
    try {
      final uid = widget.usuarioLogado?.id;
      final r = await _repo.listar(
        apenasRascunhos: true,
        isAdministrador: admin,
        usuarioCadastroId: uid,
      );
      final s = await _repo.listar(
        apenasRascunhos: false,
        isAdministrador: admin,
        usuarioCadastroId: uid,
      );
      if (mounted) {
        setState(() {
          _rascunhos = r;
          _salvos = s;
          _carregando = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _carregando = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao carregar fluxos: $e')),
        );
      }
    }
  }

  bool _podeExcluirItem(FluxoIsometricoListaItem it) {
    final u = widget.usuarioLogado;
    return FluxoPermissoes.podeExcluir(
      isAdministrador: u?.isAdministrador ?? false,
      meuId: u?.id,
      papel: it.papel,
    );
  }

  Future<void> _abrirEditor(FluxoIsometricoListaItem it) async {
    final u = widget.usuarioLogado;
    if (u == null || u.id == null) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (ctx) => FluxoIsometricoScreen(
          fluxoId: it.id,
          usuarioLogado: u,
          isAdministrador: u.isAdministrador,
          onAbrirMeusDados: widget.onAbrirMeusDados == null
              ? null
              : () {
                  Navigator.of(ctx).pop();
                  widget.onAbrirMeusDados!();
                },
          onSair: widget.onSair,
        ),
      ),
    );
    await _recarregar();
  }

  Future<void> _confirmarExcluir(FluxoIsometricoListaItem it) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Excluir fluxo?'),
        content: Text('Será removido permanentemente: «${it.nome}».'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await _repo.excluir(it.id);
      await _recarregar();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Fluxo excluído.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível excluir: $e')),
        );
      }
    }
  }

  static const _prefixoNovoFluxo = 'Fluxo - ';

  /// Exige conteúdo além de «Fluxo - » (sufixo) ou outro título se o utilizador apagar o prefixo.
  bool _nomeNovoFluxoValido(String raw) {
    final s = raw.trim();
    if (s.isEmpty) return false;
    if (s.startsWith(_prefixoNovoFluxo)) {
      return s.substring(_prefixoNovoFluxo.length).trim().isNotEmpty;
    }
    if (s.startsWith('Fluxo -')) {
      return s.length > 7; // além de «Fluxo -» mínimo
    }
    return s.isNotEmpty;
  }

  Future<void> _novoFluxo() async {
    final c = TextEditingController(text: _prefixoNovoFluxo);
    c.selection = TextSelection.collapsed(offset: c.text.length);
    try {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Novo fluxo'),
          content: TextField(
            controller: c,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Nome do fluxo *',
              border: OutlineInputBorder(),
              hintText: 'Sufixo após «Fluxo - »',
              helperText: 'Só o nome específico (ex.: Liminares). O prefixo já vem pronto.',
            ),
            onSubmitted: (_) {
              if (_nomeNovoFluxoValido(c.text)) Navigator.pop(ctx, true);
            },
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(
              onPressed: () {
                if (!_nomeNovoFluxoValido(c.text)) return;
                Navigator.pop(ctx, true);
              },
              child: const Text('Criar'),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
      final nome = c.text.trim();
      if (!_nomeNovoFluxoValido(nome)) return;
      try {
        final id = await _repo.criar(nome: nome);
        final u = widget.usuarioLogado;
        if (u == null || u.id == null || !mounted) return;
        await Navigator.of(context).push<void>(
          MaterialPageRoute<void>(
            builder: (ctx) => FluxoIsometricoScreen(
              fluxoId: id,
              usuarioLogado: u,
              isAdministrador: u.isAdministrador,
              onAbrirMeusDados: widget.onAbrirMeusDados == null
                  ? null
                  : () {
                      Navigator.of(ctx).pop();
                      widget.onAbrirMeusDados!();
                    },
              onSair: widget.onSair,
            ),
          ),
        );
        await _recarregar();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Erro ao criar: $e')),
          );
        }
      }
    } finally {
      c.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final fmt = DateFormat('dd/MM/yyyy HH:mm');
    return Scaffold(
      appBar: AppBar(
        title: const Text('Fluxos isométricos'),
        bottom: TabBar(
          controller: _tab,
          tabs: const [
            Tab(text: 'Rascunhos'),
            Tab(text: 'Salvos'),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _novoFluxo,
        icon: const Icon(Icons.add),
        label: const Text('Novo fluxo'),
      ),
      body: _carregando
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tab,
              children: [
                _lista(
                  itens: _rascunhos,
                  vazio: 'Nenhum rascunho. Toque em «Novo fluxo».',
                  fmt: fmt,
                ),
                _lista(
                  itens: _salvos,
                  vazio: 'Nenhum fluxo salvo. Finalize um rascunho no editor ou crie um novo.',
                  fmt: fmt,
                ),
              ],
            ),
    );
  }

  Widget _lista({
    required List<FluxoIsometricoListaItem> itens,
    required String vazio,
    required DateFormat fmt,
  }) {
    if (itens.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(vazio, textAlign: TextAlign.center, style: TextStyle(color: Theme.of(context).colorScheme.outline)),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _recarregar,
      child: ListView.separated(
        padding: const EdgeInsets.all(12),
        itemCount: itens.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (ctx, i) {
          final it = itens[i];
          final papel = switch (it.papel) {
            FluxoPapelEquipe.dono => 'Criador',
            FluxoPapelEquipe.editor => 'Editor',
            FluxoPapelEquipe.leitor => 'Leitura',
          };
          return Card(
            child: ListTile(
              title: Text(it.nome, maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text(
                'Criado em ${fmt.format(it.criadoEm.toLocal())} · $papel',
                maxLines: 2,
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_podeExcluirItem(it))
                    IconButton(
                      tooltip: 'Excluir',
                      icon: const Icon(Icons.delete_outline, color: Colors.red),
                      onPressed: () => _confirmarExcluir(it),
                    ),
                  const Icon(Icons.chevron_right),
                ],
              ),
              onTap: () => _abrirEditor(it),
            ),
          );
        },
      ),
    );
  }
}

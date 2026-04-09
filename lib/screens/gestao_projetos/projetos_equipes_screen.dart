import 'package:flutter/material.dart';

import '../../modules/gestao_projetos/models/gestao_projetos_models.dart';
import '../../modules/gestao_projetos/repositories/gestao_projetos_repository.dart';
import '../../modules/gestao_projetos/services/team_categorias_service.dart';
import '../../modules/usuarios/models/usuario_model.dart';
import '../../modules/usuarios/repositories/usuario_repository.dart';
import '../../widgets/constrained_content.dart';
import 'ses_layout/ses_projetos_theme.dart';
import 'widgets/team_fundo_imagem_time_dialog_field.dart';

/// Cores fixas (não dependem do tema do shell) — texto sempre escuro sobre fundo claro.
abstract final class _Eq {
  static const fundoPagina = Color(0xFFF3F4F6);
  static const branco = Color(0xFFFFFFFF);
  static const texto = Color(0xFF111827);
  static const textoSec = Color(0xFF4B5563);
  static const borda = Color(0xFFE5E7EB);
  static const azul = Color(0xFF1E3A8A);
  static const vermelho = Color(0xFFDC2626);
  /// Opacidade da imagem de fundo na faixa superior do card (45%).
  static const opacidadeImagemFundo = 0.45;
  static const alturaFaixaImagem = 96.0;
}

/// Administrador: times e vínculo de usuários (tabela `usuarios`).
class ProjetosEquipesScreen extends StatefulWidget {
  const ProjetosEquipesScreen({super.key, this.embedded = false});

  final bool embedded;

  @override
  State<ProjetosEquipesScreen> createState() => _ProjetosEquipesScreenState();
}

class _ProjetosEquipesScreenState extends State<ProjetosEquipesScreen> {
  final _repo = GestaoProjetosRepository();
  final _usuariosRepo = UsuarioRepository();
  List<TeamModel> _times = [];
  List<UsuarioModel> _usuarios = [];
  final Map<String, List<TeamMemberModel>> _membros = {};
  bool _carregando = true;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      final times = await _repo.listarTimes();
      final usuarios = await _usuariosRepo.getUsuarios();
      final map = <String, List<TeamMemberModel>>{};
      for (final t in times) {
        try {
          map[t.id] = await _repo.membrosDoTime(t.id);
        } catch (_) {
          map[t.id] = [];
        }
      }
      if (!mounted) return;
      setState(() {
        _times = times;
        _usuarios = usuarios..sort((a, b) => a.nome.compareTo(b.nome));
        _membros
          ..clear()
          ..addAll(map);
        _carregando = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _erro = e.toString();
          _carregando = false;
        });
      }
    }
  }

  /// Valor canônico do dropdown (evita divergência de maiúsculas com [opcoes]).
  String? _valorCategoriaDropdown(String? preferida, List<String> opcoes) {
    if (preferida == null || preferida.isEmpty) return null;
    for (final o in opcoes) {
      if (o.toLowerCase() == preferida.toLowerCase()) return o;
    }
    return null;
  }

  /// Ordem das [TeamCategoriasService.predefinidas]; fallback: primeira da lista alfabética.
  String? _primeiraCategoriaPreferida(List<String> opcoes) {
    if (opcoes.isEmpty) return null;
    for (final p in TeamCategoriasService.predefinidas) {
      for (final o in opcoes) {
        if (o.toLowerCase() == p.toLowerCase()) return o;
      }
    }
    return opcoes.first;
  }

  /// Nome já usado por outro time (comparação sem diferenciar maiúsculas).
  bool _nomeTimeJaExiste(String nome, {String? ignorarTeamId}) {
    final n = nome.trim().toLowerCase();
    if (n.isEmpty) return false;
    for (final t in _times) {
      if (ignorarTeamId != null && t.id == ignorarTeamId) continue;
      if (t.nome.trim().toLowerCase() == n) return true;
    }
    return false;
  }

  Future<String?> _dialogNomeNovaCategoria() async {
    final c = TextEditingController();
    final r = await showDialog<String?>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nova categoria'),
        content: TextField(
          controller: c,
          decoration: const InputDecoration(
            labelText: 'Nome da categoria',
            border: OutlineInputBorder(),
          ),
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, c.text.trim()),
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
    c.dispose();
    return r;
  }

  Future<void> _novoTime() async {
    final nome = TextEditingController();
    final img = TextEditingController();
    final svc = TeamCategoriasService();
    var opcoes = await svc.categoriasParaSelecao(atual: null);
    if (!mounted) return;
    if (opcoes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Não há categorias disponíveis. Cadastre uma categoria antes de criar um time.'),
        ),
      );
      return;
    }
    var catSel = _primeiraCategoriaPreferida(opcoes)!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          return AlertDialog(
            title: const Text('Novo time'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: nome,
                    decoration: const InputDecoration(labelText: 'Nome do time *'),
                    autofocus: true,
                  ),
                  const SizedBox(height: 12),
                  InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Categoria *',
                      helperText: 'Obrigatório. Pré-definidas e categorias que você cadastrar neste aparelho.',
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        isExpanded: true,
                        isDense: true,
                        value: catSel,
                        items: opcoes
                            .map(
                              (e) => DropdownMenuItem<String>(value: e, child: Text(e)),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v == null) return;
                          setS(() => catSel = v);
                        },
                      ),
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      icon: const Icon(Icons.add_circle_outline, size: 20),
                      label: const Text('Cadastrar nova categoria'),
                      onPressed: () async {
                        final novo = await _dialogNomeNovaCategoria();
                        if (novo == null || novo.isEmpty) return;
                        try {
                          await svc.adicionarExtra(novo);
                          opcoes = await svc.categoriasParaSelecao(atual: novo);
                          setS(() => catSel = novo);
                        } catch (e) {
                          if (ctx.mounted) {
                            ScaffoldMessenger.of(ctx).showSnackBar(
                              SnackBar(content: Text('$e')),
                            );
                          }
                        }
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  TeamFundoImagemTimeDialogField(
                    controller: img,
                    textFieldDecoration: const InputDecoration(
                      labelText: 'Imagem de fundo (opcional)',
                      hintText: 'URL ou use o botão abaixo para enviar',
                      helperText: 'Faixa superior do card com 45% de opacidade',
                    ),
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
                onPressed: () {
                  final n = nome.text.trim();
                  if (n.isEmpty) {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      const SnackBar(content: Text('Informe o nome do time.')),
                    );
                    return;
                  }
                  if (_nomeTimeJaExiste(n)) {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      const SnackBar(
                        content: Text('Já existe um time com este nome. Escolha outro nome.'),
                      ),
                    );
                    return;
                  }
                  if (catSel.trim().isEmpty) {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      const SnackBar(content: Text('Selecione uma categoria.')),
                    );
                    return;
                  }
                  Navigator.pop(ctx, true);
                },
                child: const Text('Criar'),
              ),
            ],
          );
        },
      ),
    );
    final nomeStr = nome.text.trim();
    final catStr = catSel.trim();
    final imgStr = img.text.trim();
    nome.dispose();
    img.dispose();
    if (ok != true || nomeStr.isEmpty || catStr.isEmpty) return;
    if (_nomeTimeJaExiste(nomeStr)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Já existe um time com este nome. Escolha outro nome.'),
          ),
        );
      }
      return;
    }
    try {
      await _repo.criarTime(
        TeamModel(
          id: '',
          nome: nomeStr,
          categoria: catStr,
          imagemFundoUrl: imgStr.isEmpty ? null : imgStr,
        ),
      );
      await _carregar();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Time criado.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Future<void> _editarTime(TeamModel existente) async {
    final nome = TextEditingController(text: existente.nome);
    final desc = TextEditingController(text: existente.descricao ?? '');
    final img = TextEditingController(text: existente.imagemFundoUrl ?? '');
    final svc = TeamCategoriasService();
    var opcoes = await svc.categoriasParaSelecao(atual: existente.categoria);
    if (!mounted) return;
    if (opcoes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Não há categorias disponíveis. Cadastre uma categoria antes.'),
        ),
      );
      return;
    }
    final catIni = existente.categoria?.trim();
    var catSel = _valorCategoriaDropdown(catIni, opcoes) ??
        _primeiraCategoriaPreferida(opcoes)!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          return AlertDialog(
            title: const Text('Editar time'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: nome,
                    decoration: const InputDecoration(
                      labelText: 'Nome do time *',
                      border: OutlineInputBorder(),
                    ),
                    autofocus: true,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: desc,
                    decoration: const InputDecoration(
                      labelText: 'Descrição (opcional)',
                      border: OutlineInputBorder(),
                    ),
                    maxLines: 2,
                  ),
                  const SizedBox(height: 12),
                  InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Categoria *',
                      helperText: 'Obrigatório. Pré-definidas e categorias cadastradas neste aparelho.',
                      border: OutlineInputBorder(),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        isExpanded: true,
                        isDense: true,
                        value: _valorCategoriaDropdown(catSel, opcoes) ?? catSel,
                        items: opcoes
                            .map(
                              (e) => DropdownMenuItem<String>(value: e, child: Text(e)),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v == null) return;
                          setS(() => catSel = v);
                        },
                      ),
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      icon: const Icon(Icons.add_circle_outline, size: 20),
                      label: const Text('Cadastrar nova categoria'),
                      onPressed: () async {
                        final novo = await _dialogNomeNovaCategoria();
                        if (novo == null || novo.isEmpty) return;
                        try {
                          await svc.adicionarExtra(novo);
                          opcoes = await svc.categoriasParaSelecao(atual: novo);
                          setS(() => catSel = novo);
                        } catch (e) {
                          if (ctx.mounted) {
                            ScaffoldMessenger.of(ctx).showSnackBar(
                              SnackBar(content: Text('$e')),
                            );
                          }
                        }
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  TeamFundoImagemTimeDialogField(
                    controller: img,
                    textFieldDecoration: const InputDecoration(
                      labelText: 'Imagem de fundo (opcional)',
                      hintText: 'URL ou use o botão abaixo para enviar',
                      helperText:
                          'Deixe vazio para remover. Faixa com 45% de opacidade.',
                      border: OutlineInputBorder(),
                    ),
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
                onPressed: () {
                  final n = nome.text.trim();
                  if (n.isEmpty) {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      const SnackBar(content: Text('Informe o nome do time.')),
                    );
                    return;
                  }
                  if (_nomeTimeJaExiste(n, ignorarTeamId: existente.id)) {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      const SnackBar(
                        content: Text('Já existe outro time com este nome. Escolha outro nome.'),
                      ),
                    );
                    return;
                  }
                  if (catSel.trim().isEmpty) {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      const SnackBar(content: Text('Selecione uma categoria.')),
                    );
                    return;
                  }
                  Navigator.pop(ctx, true);
                },
                child: const Text('Salvar'),
              ),
            ],
          );
        },
      ),
    );
    final nomeStr = nome.text.trim();
    final descStr = desc.text.trim();
    final catStr = catSel.trim();
    final imgStr = img.text.trim();
    nome.dispose();
    desc.dispose();
    img.dispose();
    if (ok != true || nomeStr.isEmpty || catStr.isEmpty) return;
    if (_nomeTimeJaExiste(nomeStr, ignorarTeamId: existente.id)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Já existe outro time com este nome. Escolha outro nome.'),
          ),
        );
      }
      return;
    }
    try {
      await _repo.atualizarTime(
        TeamModel(
          id: existente.id,
          nome: nomeStr,
          descricao: descStr.isEmpty ? null : descStr,
          categoria: catStr,
          imagemFundoUrl: imgStr.isEmpty ? null : imgStr,
        ),
      );
      await _carregar();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Time atualizado.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Future<void> _excluirTime(TeamModel t) async {
    final c = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Excluir time'),
        content: Text(
          'Excluir "${t.nome}"? Áreas que usam este time precisarão ser '
          'reassociadas antes, ou a exclusão falhará.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (c != true) return;
    try {
      await _repo.excluirTime(t.id);
      await _carregar();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Time excluído.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Set<String> _idsMembros(String teamId) =>
      _membros[teamId]?.map((m) => m.usuarioId).toSet() ?? {};

  Future<void> _adicionarMembro(TeamModel t) async {
    final ja = _idsMembros(t.id);
    final candidatos =
        _usuarios.where((u) => u.id != null && !ja.contains(u.id)).toList();
    if (candidatos.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Não há usuários disponíveis para adicionar.')),
      );
      return;
    }
    UsuarioModel? escolhido;
    final busca = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSt) {
          final q = busca.text.trim().toLowerCase();
          final filtrados = q.isEmpty
              ? candidatos
              : candidatos
                  .where(
                    (u) =>
                        u.nome.toLowerCase().contains(q) ||
                        (u.email ?? '').toLowerCase().contains(q),
                  )
                  .toList();
          return AlertDialog(
            title: const Text('Adicionar ao time'),
            content: SizedBox(
              width: 360,
              height: 380,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: busca,
                    decoration: const InputDecoration(
                      labelText: 'Buscar',
                      prefixIcon: Icon(Icons.search),
                    ),
                    onChanged: (_) => setSt(() {}),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: ListView.builder(
                      itemCount: filtrados.length,
                      itemBuilder: (_, i) {
                        final u = filtrados[i];
                        return ListTile(
                          selected: escolhido?.id == u.id,
                          title: Text(u.nome),
                          subtitle: Text(u.email ?? ''),
                          onTap: () => setSt(() => escolhido = u),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: escolhido?.id == null ? null : () => Navigator.pop(ctx),
                child: const Text('Adicionar'),
              ),
            ],
          );
        },
      ),
    );
    final id = escolhido?.id;
    if (id == null) return;
    try {
      await _repo.adicionarMembro(t.id, id);
      await _carregar();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Membro adicionado.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Future<void> _removerMembro(String teamId, String usuarioId) async {
    try {
      await _repo.removerMembro(teamId, usuarioId);
      await _carregar();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  String? _nomeUsuario(String id) {
    for (final u in _usuarios) {
      if (u.id == id) return u.nome;
    }
    return id;
  }

  String _inicialNome(String s) {
    final t = s.trim();
    if (t.isEmpty) return '?';
    return t[0].toUpperCase();
  }

  /// Um único tema claro “fechado”, isolado do shell SES.
  Widget _isoladoTemaClaro({required Widget child}) {
    return Theme(
      data: ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        scaffoldBackgroundColor: _Eq.fundoPagina,
        colorScheme: ColorScheme.fromSeed(
          seedColor: SesProjetosTheme.sidebarBg,
          brightness: Brightness.light,
        ),
      ),
      child: child,
    );
  }

  Widget _painelAjuda() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _Eq.branco,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _Eq.borda),
      ),
      // Row + Expanded não podem ser const.
      // ignore: prefer_const_constructors, prefer_const_literals_to_create_immutables
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        // ignore: prefer_const_literals_to_create_immutables
        children: [
          const Icon(Icons.info_outline, color: _Eq.azul, size: 24),
          const SizedBox(width: 12),
          // ignore: prefer_const_constructors
          Expanded(
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Gestão de times (administradores)',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: _Eq.texto,
                    height: 1.2,
                  ),
                ),
                SizedBox(height: 8),
                Text(
                  'Os cards aparecem em grade. Ao criar/editar o time, use Subir imagem ou cole uma URL — '
                  'a faixa superior do card usa 45% de opacidade. '
                  'Toque em “N membro(s)” para ver a lista; + para adicionar; lápis e lixeira para editar ou excluir o time. '
                  'Os times podem ser usados no TAP (áreas → entregas → tarefas).',
                  style: TextStyle(
                    fontSize: 13,
                    color: _Eq.textoSec,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Faixa superior do card: imagem com opacidade 45% ou placeholder.
  Widget _faixaImagemTime(TeamModel t) {
    final url = t.imagemFundoUrl?.trim();
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(11)),
      child: SizedBox(
        height: _Eq.alturaFaixaImagem,
        width: double.infinity,
        child: url != null && url.isNotEmpty
            ? Stack(
                fit: StackFit.expand,
                children: [
                  Opacity(
                    opacity: _Eq.opacidadeImagemFundo,
                    child: Image.network(
                      url,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        color: Colors.grey.shade300,
                        alignment: Alignment.center,
                        child: const Icon(Icons.broken_image_outlined, color: _Eq.textoSec),
                      ),
                      loadingBuilder: (context, child, loadingProgress) {
                        if (loadingProgress == null) return child;
                        return Container(
                          color: Colors.grey.shade200,
                          alignment: Alignment.center,
                          child: SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              value: loadingProgress.expectedTotalBytes != null
                                  ? loadingProgress.cumulativeBytesLoaded /
                                      loadingProgress.expectedTotalBytes!
                                  : null,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              )
            : Container(
                width: double.infinity,
                color: SesProjetosTheme.sidebarBg.withValues(alpha: 0.12),
                alignment: Alignment.center,
                child: Icon(
                  Icons.image_outlined,
                  size: 36,
                  color: Colors.grey.shade500,
                ),
              ),
      ),
    );
  }

  Widget _cartaoTime(TeamModel t) {
    final titulo = t.nome.trim().isEmpty ? '(Sem nome)' : t.nome;

    return Container(
      margin: EdgeInsets.zero,
      decoration: BoxDecoration(
        color: _Eq.branco,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _Eq.borda, width: 1),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14000000),
            blurRadius: 10,
            offset: Offset(0, 2),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _faixaImagemTime(t),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            titulo,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: _Eq.texto,
                              height: 1.2,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (t.descricao != null && t.descricao!.trim().isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              t.descricao!,
                              style: const TextStyle(
                                fontSize: 12,
                                color: _Eq.textoSec,
                                height: 1.35,
                              ),
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              if (t.categoria != null && t.categoria!.trim().isNotEmpty)
                                _etiqueta(t.categoria!, Icons.label_outline),
                              _chipMembros(t),
                            ],
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                      padding: EdgeInsets.zero,
                      tooltip: 'Adicionar membro',
                      onPressed: () => _adicionarMembro(t),
                      icon: const Icon(Icons.person_add_alt_outlined, color: _Eq.azul, size: 22),
                    ),
                    IconButton(
                      constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                      padding: EdgeInsets.zero,
                      tooltip: 'Editar',
                      onPressed: () => _editarTime(t),
                      icon: const Icon(Icons.edit_outlined, color: _Eq.textoSec, size: 20),
                    ),
                    IconButton(
                      constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                      padding: EdgeInsets.zero,
                      tooltip: 'Excluir',
                      onPressed: () => _excluirTime(t),
                      icon: const Icon(Icons.delete_outline, color: _Eq.vermelho, size: 20),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Chip “N membro(s)” — abre diálogo com a lista.
  Widget _chipMembros(TeamModel t) {
    final mems = _membros[t.id] ?? [];
    final texto = '${mems.length} membro(s)';
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _abrirDialogMembros(t),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xFFF3F4F6),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: _Eq.borda),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.people_outline, size: 16, color: _Eq.textoSec),
              const SizedBox(width: 6),
              Text(
                texto,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: _Eq.texto,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _abrirDialogMembros(TeamModel t) async {
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
          final mems = _membros[t.id] ?? [];
          return AlertDialog(
            title: Text(
              'Membros — ${t.nome.trim().isEmpty ? '(Sem nome)' : t.nome}',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: _Eq.texto,
              ),
            ),
            content: SizedBox(
              width: double.maxFinite,
              child: mems.isEmpty
                  ? const Text(
                      'Nenhum membro. Use + no card para adicionar.',
                      style: TextStyle(fontSize: 14, color: _Eq.textoSec),
                    )
                  : ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 420),
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: mems
                              .map(
                                (m) => _linhaMembro(
                                  t,
                                  m,
                                  aoRemover: () => setDialogState(() {}),
                                ),
                              )
                              .toList(),
                        ),
                      ),
                    ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Fechar'),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _etiqueta(String texto, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFF3F4F6),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _Eq.borda),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: _Eq.textoSec),
          const SizedBox(width: 6),
          Text(
            texto,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: _Eq.texto,
            ),
          ),
        ],
      ),
    );
  }

  Widget _linhaMembro(
    TeamModel time,
    TeamMemberModel m, {
    VoidCallback? aoRemover,
  }) {
    final nome = _nomeUsuario(m.usuarioId) ?? m.usuarioId;
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 4),
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: const Color(0xFFE0E7FF),
            child: Text(
              _inicialNome(nome),
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: _Eq.azul,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  nome,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: _Eq.texto,
                  ),
                ),
                Text(
                  'Papel: ${m.papel}',
                  style: const TextStyle(fontSize: 13, color: _Eq.textoSec),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: () async {
              await _removerMembro(time.id, m.usuarioId);
              aoRemover?.call();
            },
            tooltip: 'Remover',
            icon: const Icon(Icons.remove_circle_outline, color: _Eq.textoSec, size: 22),
          ),
        ],
      ),
    );
  }

  Widget _listaPrincipal() {
    if (_carregando) {
      return const Center(child: CircularProgressIndicator(color: _Eq.azul));
    }
    if (_erro != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            _erro!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: _Eq.vermelho, fontSize: 14),
          ),
        ),
      );
    }

    final children = <Widget>[
      _painelAjuda(),
      const SizedBox(height: 16),
    ];

    if (_times.isEmpty) {
      children.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 40),
          child: Column(
            children: [
              Icon(Icons.groups_2_outlined, size: 64, color: Colors.grey.shade400),
              const SizedBox(height: 16),
              const Text(
                'Nenhum time cadastrado',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: _Eq.texto,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Crie um time para associar colaboradores e usá-lo nas áreas do TAP.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: _Eq.textoSec, height: 1.4),
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: SesProjetosTheme.sidebarBg,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                ),
                onPressed: _novoTime,
                icon: const Icon(Icons.group_add_outlined),
                label: const Text('Criar primeiro time'),
              ),
            ],
          ),
        ),
      );
    } else {
      children.add(
        LayoutBuilder(
          builder: (context, c) {
            final w = c.maxWidth;
            final cols = w >= 1200
                ? 4
                : w >= 900
                    ? 3
                    : w >= 560
                        ? 2
                        : 1;
            const gap = 12.0;
            final tileW = cols <= 1 ? w : (w - gap * (cols - 1)) / cols;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final t in _times)
                  SizedBox(
                    width: tileW,
                    child: _cartaoTime(t),
                  ),
              ],
            );
          },
        ),
      );
    }

    return ColoredBox(
      color: _Eq.fundoPagina,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 100),
        children: [
          ConstrainedContent(
            maxWidth: 1280,
            expandFullWidth: false,
            padding: EdgeInsets.zero,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lista = _isoladoTemaClaro(child: _listaPrincipal());

    if (widget.embedded) {
      return Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(child: lista),
          Positioned(
            top: 4,
            right: 8,
            child: Material(
              color: _Eq.branco,
              elevation: 2,
              shape: const CircleBorder(),
              child: IconButton(
                onPressed: _carregar,
                tooltip: 'Atualizar lista',
                icon: const Icon(Icons.refresh, color: _Eq.azul),
              ),
            ),
          ),
          if (_times.isNotEmpty)
            Positioned(
              bottom: 16,
              right: 16,
              child: FloatingActionButton.extended(
                backgroundColor: SesProjetosTheme.sidebarBg,
                foregroundColor: Colors.white,
                onPressed: _novoTime,
                icon: const Icon(Icons.group_add_outlined),
                label: const Text('Novo time'),
              ),
            ),
        ],
      );
    }

    return Scaffold(
      backgroundColor: _Eq.fundoPagina,
      appBar: AppBar(
        backgroundColor: _Eq.branco,
        foregroundColor: _Eq.texto,
        elevation: 0,
        title: const Text(
          'Gestão de times',
          style: TextStyle(color: _Eq.texto, fontWeight: FontWeight.w600),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: _Eq.azul),
            onPressed: _carregar,
            tooltip: 'Atualizar',
          ),
        ],
      ),
      floatingActionButton: _times.isEmpty
          ? null
          : FloatingActionButton.extended(
              backgroundColor: SesProjetosTheme.sidebarBg,
              foregroundColor: Colors.white,
              onPressed: _novoTime,
              icon: const Icon(Icons.group_add_outlined),
              label: const Text('Novo time'),
            ),
      body: lista,
    );
  }
}

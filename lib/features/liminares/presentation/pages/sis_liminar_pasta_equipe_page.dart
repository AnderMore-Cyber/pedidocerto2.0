import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../modules/usuarios/models/usuario_model.dart';
import '../../../../modules/usuarios/repositories/usuario_repository.dart';
import '../../data/liminares_repository.dart';
import '../../domain/liminar_assessoramento_pastas.dart';
import '../../domain/liminar_fluxo_pasta.dart';
import '../../domain/liminar_models.dart';
import '../../domain/liminar_rules.dart';
import '../sis_liminar_theme.dart';

String? _nomeUsuario(List<UsuarioModel> usuarios, String? id) {
  if (id == null || id.isEmpty) return null;
  for (final u in usuarios) {
    if (u.id == id) return u.nome;
  }
  return null;
}

LiminarTrilhaPasta? _trilhaPara(Liminar l, PastaAssessoramento pasta) {
  for (final t in l.fluxoPastas) {
    if (t.pasta == pasta) return t;
  }
  return null;
}

/// Chave estável para agrupar: id do assessor ou buckets especiais.
String _chaveAgrupamento(Liminar l, PastaAssessoramento pasta) {
  final t = _trilhaPara(l, pasta);
  if (t == null) return '__sem__';
  if (t.definirAssessorPastaDepois) return '__definir__';
  final id = t.assessorDirecionadoUsuarioId?.trim();
  if (id != null && id.isNotEmpty) return id;
  return '__sem__';
}

String _rotuloAgrupamento(String chave, List<UsuarioModel> usuarios) {
  switch (chave) {
    case '__definir__':
      return 'Definir assessor depois';
    case '__sem__':
      return 'Sem direcionamento no cadastro';
    default:
      return _nomeUsuario(usuarios, chave) ?? chave;
  }
}

enum _FiltroPrazo { todos, venceEm7Dias, vencidas }

/// Tela ao aprofundar uma pasta no painel: equipe, direcionamento e liminares (visão gerencial).
class SisLiminarPastaEquipePage extends StatefulWidget {
  const SisLiminarPastaEquipePage({
    super.key,
    required this.repo,
    required this.pasta,
    required this.onAbrirLiminar,
  });

  final LiminaresRepository repo;
  final PastaAssessoramento pasta;
  final void Function(String liminarId) onAbrirLiminar;

  @override
  State<SisLiminarPastaEquipePage> createState() =>
      _SisLiminarPastaEquipePageState();
}

class _SisLiminarPastaEquipePageState extends State<SisLiminarPastaEquipePage> {
  final _busca = TextEditingController();
  StatusLiminar? _filtroStatus;
  _FiltroPrazo _filtroPrazo = _FiltroPrazo.todos;
  String? _filtroAssessorChave;

  @override
  void dispose() {
    _busca.dispose();
    super.dispose();
  }

  bool _passaPrazo(Liminar l, DateTime agora) {
    switch (_filtroPrazo) {
      case _FiltroPrazo.todos:
        return true;
      case _FiltroPrazo.vencidas:
        return statusParaExibicao(l, agora) == StatusLiminar.atrasada;
      case _FiltroPrazo.venceEm7Dias:
        final pf = l.prazoFinal;
        if (pf == null) return false;
        final hoje = DateTime(agora.year, agora.month, agora.day);
        final lim = hoje.add(const Duration(days: 7));
        final d = DateTime(pf.year, pf.month, pf.day);
        return !d.isBefore(hoje) && !d.isAfter(lim);
    }
  }

  List<Liminar> _filtrar(List<Liminar> todos, DateTime agora) {
    final q = _busca.text.trim().toLowerCase();
    var out = todos;
    if (q.isNotEmpty) {
      out = out.where((l) {
        final pj = l.processoJudicial.trim().toLowerCase();
        final ps = l.processoSigadoc.trim().toLowerCase();
        final np = l.nomePaciente.trim().toLowerCase();
        return pj.contains(q) || ps.contains(q) || np.contains(q);
      }).toList();
    }
    if (_filtroStatus != null) {
      out = out
          .where((l) => statusParaExibicao(l, agora) == _filtroStatus)
          .toList();
    }
    out = out.where((l) => _passaPrazo(l, agora)).toList();
    if (_filtroAssessorChave != null && _filtroAssessorChave!.isNotEmpty) {
      out = out
          .where(
              (l) => _chaveAgrupamento(l, widget.pasta) == _filtroAssessorChave)
          .toList();
    }
    return out;
  }

  Widget _kpiChip(String titulo, int valor, Color bg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: bg.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: bg.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(titulo,
              style: TextStyle(fontSize: 11, color: Colors.grey.shade800)),
          Text(
            '$valor',
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: Colors.black87,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final df = DateFormat('dd/MM/yyyy', 'pt_BR');
    final agora = DateTime.now();

    return Scaffold(
      backgroundColor: SisLiminarTheme.pageBg,
      appBar: AppBar(
        title:
            Text('${widget.pasta.tipoBadge} · ${widget.pasta.tituloAmigavel}'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
      ),
      body: FutureBuilder<
          ({
            List<LiminarSetor> setores,
            List<UsuarioModel> usuarios,
          })>(
        future: () async {
          final setores =
              await widget.repo.listarSetoresLiminar(apenasAtivos: true);
          final usuarios = await UsuarioRepository().getUsuarios();
          return (setores: setores, usuarios: usuarios);
        }(),
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final setores = snap.data!.setores;
          final usuarios = snap.data!.usuarios;
          final setorPasta = () {
            for (final s in setores) {
              if (s.ativo && s.assessoramentoPasta == widget.pasta.numero) {
                return s;
              }
            }
            return null;
          }();

          final liminaresBase = widget.repo.all
              .where((l) =>
                  pastasAssessoramentoParaLiminar(l).contains(widget.pasta))
              .toList()
            ..sort((a, b) => _compareUrg(a, b, agora));

          final filtradas = _filtrar(liminaresBase, agora);

          final porChave = <String, List<Liminar>>{};
          for (final l in filtradas) {
            final k = _chaveAgrupamento(l, widget.pasta);
            porChave.putIfAbsent(k, () => []).add(l);
          }
          final chavesOrdenadas = porChave.keys.toList()
            ..sort((a, b) => _rotuloAgrupamento(a, usuarios)
                .toLowerCase()
                .compareTo(_rotuloAgrupamento(b, usuarios).toLowerCase()));

          var nAtraso = 0;
          var nCump = 0;
          var nEm = 0;
          var nAg = 0;
          var nACumprir = 0;
          for (final l in filtradas) {
            switch (statusParaExibicao(l, agora)) {
              case StatusLiminar.atrasada:
                nAtraso++;
                break;
              case StatusLiminar.cumprida:
                nCump++;
                break;
              case StatusLiminar.emCumprimento:
                nEm++;
                break;
              case StatusLiminar.aguardandoManifestacao:
                nAg++;
                break;
              case StatusLiminar.aCumprir:
                nACumprir++;
                break;
            }
          }

          final chavesOpcoes = <String>{};
          for (final l in liminaresBase) {
            chavesOpcoes.add(_chaveAgrupamento(l, widget.pasta));
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 960),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Encaminhamento e equipe',
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'As notificações ao salvar/enviar consideram os assessores vinculados ao setor da pasta. '
                      'No cadastro da liminar é possível direcionar um assessor por pasta; abaixo as liminares '
                      'aparecem agrupadas por esse direcionamento.',
                      style: TextStyle(
                          fontSize: 12,
                          height: 1.4,
                          color: Colors.grey.shade800),
                    ),
                    const SizedBox(height: 16),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Setor de referência: ${widget.pasta.setorEncaminhamentoResolvido(setores)}',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            if (setorPasta != null) ...[
                              const SizedBox(height: 8),
                              Text(
                                  'Sigla: ${setorPasta.sigla} · ${setorPasta.descricao}',
                                  style: TextStyle(
                                      fontSize: 13,
                                      color: Colors.grey.shade800)),
                              const SizedBox(height: 12),
                              if (setorPasta
                                  .assessoresPastaUsuarioIds.isNotEmpty) ...[
                                Text(
                                    'Assessores cadastrados na pasta (setores)',
                                    style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 12,
                                        color: Colors.indigo.shade900)),
                                const SizedBox(height: 4),
                                for (final uid
                                    in setorPasta.assessoresPastaUsuarioIds)
                                  ListTile(
                                    dense: true,
                                    contentPadding: EdgeInsets.zero,
                                    leading: const Icon(
                                        Icons.person_search_outlined,
                                        size: 20),
                                    title: Text(
                                        _nomeUsuario(usuarios, uid) ?? uid),
                                  ),
                              ] else
                                Text(
                                  'Nenhum assessor vinculado ao setor desta pasta — configure em Configurações do SisLiminar.',
                                  style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.orange.shade900),
                                ),
                              if (setorPasta
                                  .responsaveisSetorUsuarioIds.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Text('Responsáveis do setor',
                                    style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 12,
                                        color: Colors.teal.shade900)),
                                for (final uid
                                    in setorPasta.responsaveisSetorUsuarioIds)
                                  ListTile(
                                    dense: true,
                                    contentPadding: EdgeInsets.zero,
                                    leading: const Icon(
                                        Icons.engineering_outlined,
                                        size: 20),
                                    title: Text(
                                        _nomeUsuario(usuarios, uid) ?? uid),
                                  ),
                              ],
                            ] else
                              Text(
                                'Não há setor com pasta ${widget.pasta.numero} no cadastro — use Configurações → Setores.',
                                style: TextStyle(
                                    fontSize: 12, color: Colors.grey.shade700),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'Painel da competência',
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'KPIs conforme filtros ativos (${filtradas.length} de ${liminaresBase.length} liminares).',
                      style:
                          TextStyle(fontSize: 12, color: Colors.grey.shade700),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _kpiChip('Total', filtradas.length,
                            SisLiminarTheme.primaryBlue),
                        _kpiChip('Atrasadas', nAtraso, SisLiminarTheme.danger),
                        _kpiChip(
                            'A cumprir', nACumprir, SisLiminarTheme.warning),
                        _kpiChip('Em cumprimento', nEm, SisLiminarTheme.purple),
                        _kpiChip('Cumpridas', nCump, SisLiminarTheme.success),
                        _kpiChip('Aguard. manifestação', nAg, Colors.blueGrey),
                      ],
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _busca,
                      decoration: const InputDecoration(
                        labelText: 'Buscar (paciente, SES-PRO, CNJ)',
                        prefixIcon: Icon(Icons.search),
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<StatusLiminar?>(
                            initialValue: _filtroStatus,
                            decoration: const InputDecoration(
                              labelText: 'Status',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                            items: [
                              const DropdownMenuItem<StatusLiminar?>(
                                value: null,
                                child: Text('Todos os status'),
                              ),
                              for (final s in StatusLiminar.values)
                                DropdownMenuItem(
                                  value: s,
                                  child: Text(s.labelPt),
                                ),
                            ],
                            onChanged: (v) => setState(() => _filtroStatus = v),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: DropdownButtonFormField<_FiltroPrazo>(
                            initialValue: _filtroPrazo,
                            decoration: const InputDecoration(
                              labelText: 'Prazo',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                            items: const [
                              DropdownMenuItem(
                                value: _FiltroPrazo.todos,
                                child: Text('Todos'),
                              ),
                              DropdownMenuItem(
                                value: _FiltroPrazo.venceEm7Dias,
                                child: Text('Vence em até 7 dias'),
                              ),
                              DropdownMenuItem(
                                value: _FiltroPrazo.vencidas,
                                child: Text('Atrasadas (vencidas)'),
                              ),
                            ],
                            onChanged: (v) {
                              if (v != null) setState(() => _filtroPrazo = v);
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String?>(
                      initialValue: _filtroAssessorChave,
                      decoration: const InputDecoration(
                        labelText: 'Direcionamento (cadastro)',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('Todos'),
                        ),
                        for (final c in chavesOpcoes.toList()
                          ..sort((a, b) => _rotuloAgrupamento(a, usuarios)
                              .compareTo(_rotuloAgrupamento(b, usuarios))))
                          DropdownMenuItem(
                            value: c,
                            child: Text(_rotuloAgrupamento(c, usuarios)),
                          ),
                      ],
                      onChanged: (v) =>
                          setState(() => _filtroAssessorChave = v),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'Liminares por assessor direcionado (${filtradas.length})',
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 8),
                    if (filtradas.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(
                          liminaresBase.isEmpty
                              ? 'Nenhuma liminar com itens desta pasta no momento.'
                              : 'Nenhum resultado com os filtros atuais.',
                          style: TextStyle(color: Colors.grey.shade600),
                        ),
                      )
                    else
                      for (final ch in chavesOrdenadas) ...[
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6, top: 10),
                          child: Row(
                            children: [
                              Icon(Icons.folder_shared_outlined,
                                  size: 18, color: Colors.indigo.shade800),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _rotuloAgrupamento(ch, usuarios),
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 14),
                                ),
                              ),
                              Text(
                                '${porChave[ch]?.length ?? 0}',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Colors.grey.shade700,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        for (final l in porChave[ch]!)
                          Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              title: Text(
                                l.processoJudicial.trim().isEmpty
                                    ? l.processoSigadoc
                                    : l.processoJudicial,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700),
                              ),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const SizedBox(height: 4),
                                  Text(
                                    '${l.nomePaciente} · Comarca ${l.comarca.trim()}',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Prazo ${l.prazoFinal != null ? df.format(l.prazoFinal!) : "—"} · '
                                    '${statusParaExibicao(l, agora).labelPt} · '
                                    'Prioridade ${l.prioridade.labelPt}',
                                    style: TextStyle(
                                        fontSize: 11,
                                        color: Colors.grey.shade700),
                                  ),
                                ],
                              ),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () => widget.onAbrirLiminar(l.id),
                            ),
                          ),
                      ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  int _compareUrg(Liminar a, Liminar b, DateTime agora) {
    final sa = statusParaExibicao(a, agora);
    final sb = statusParaExibicao(b, agora);
    if (sa == StatusLiminar.atrasada && sb != StatusLiminar.atrasada) return -1;
    if (sb == StatusLiminar.atrasada && sa != StatusLiminar.atrasada) return 1;
    final pa = a.prazoFinal;
    final pb = b.prazoFinal;
    if (pa != null && pb != null) return pa.compareTo(pb);
    return 0;
  }
}

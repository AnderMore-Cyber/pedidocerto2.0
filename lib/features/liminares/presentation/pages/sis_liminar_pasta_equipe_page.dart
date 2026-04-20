import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../modules/usuarios/models/usuario_model.dart';
import '../../../../modules/usuarios/repositories/usuario_repository.dart';
import '../../data/liminares_repository.dart';
import '../../domain/liminar_assessoramento_pastas.dart';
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

/// Tela ao aprofundar uma pasta no painel: assessores/responsáveis e liminares com andamento na competência.
class SisLiminarPastaEquipePage extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final df = DateFormat('dd/MM/yyyy', 'pt_BR');
    final agora = DateTime.now();

    return Scaffold(
      backgroundColor: SisLiminarTheme.pageBg,
      appBar: AppBar(
        title: Text('${pasta.tipoBadge} · ${pasta.tituloAmigavel}'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
      ),
      body: FutureBuilder<
          ({
            List<LiminarSetor> setores,
            List<UsuarioModel> usuarios,
          })>(
        future: () async {
          final setores = await repo.listarSetoresLiminar(apenasAtivos: true);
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
              if (s.ativo && s.assessoramentoPasta == pasta.numero) return s;
            }
            return null;
          }();

          final liminares = repo.all
              .where((l) => pastasAssessoramentoParaLiminar(l).contains(pasta))
              .toList()
            ..sort((a, b) => _compareUrg(a, b, agora));

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 920),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Encaminhamento e equipe',
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'As notificações ao salvar/enviar usam os assessores vinculados a esta pasta no cadastro de setores. '
                      'Em ausência de um assessor, o gerente do módulo pode reatribuir em Configurações → Setores das pastas.',
                      style: TextStyle(fontSize: 12, height: 1.4, color: Colors.grey.shade800),
                    ),
                    const SizedBox(height: 16),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Setor de referência: ${pasta.setorEncaminhamentoResolvido(setores)}',
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            if (setorPasta != null) ...[
                              const SizedBox(height: 8),
                              Text('Sigla: ${setorPasta.sigla} · ${setorPasta.descricao}',
                                  style: TextStyle(fontSize: 13, color: Colors.grey.shade800)),
                              const SizedBox(height: 12),
                              if (setorPasta.assessoresPastaUsuarioIds.isNotEmpty) ...[
                                Text('Assessores da pasta',
                                    style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 12,
                                        color: Colors.indigo.shade900)),
                                const SizedBox(height: 4),
                                for (final uid in setorPasta.assessoresPastaUsuarioIds)
                                  ListTile(
                                    dense: true,
                                    contentPadding: EdgeInsets.zero,
                                    leading: const Icon(Icons.person_search_outlined, size: 20),
                                    title: Text(_nomeUsuario(usuarios, uid) ?? uid),
                                  ),
                              ] else
                                Text(
                                  'Nenhum assessor vinculado — configure em Configurações do SisLiminar.',
                                  style: TextStyle(fontSize: 12, color: Colors.orange.shade900),
                                ),
                              if (setorPasta.responsaveisSetorUsuarioIds.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Text('Responsáveis do setor',
                                    style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 12,
                                        color: Colors.teal.shade900)),
                                for (final uid in setorPasta.responsaveisSetorUsuarioIds)
                                  ListTile(
                                    dense: true,
                                    contentPadding: EdgeInsets.zero,
                                    leading: const Icon(Icons.engineering_outlined, size: 20),
                                    title: Text(_nomeUsuario(usuarios, uid) ?? uid),
                                  ),
                              ],
                            ] else
                              Text(
                                'Não há setor com pasta ${pasta.numero} no cadastro — use Configurações → Setores.',
                                style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'Liminares nesta competência (${liminares.length})',
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 8),
                    if (liminares.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(
                          'Nenhuma liminar com itens desta pasta no momento.',
                          style: TextStyle(color: Colors.grey.shade600),
                        ),
                      )
                    else
                      for (final l in liminares)
                        Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            title: Text(
                              l.processoJudicial.trim().isEmpty ? l.processoSigadoc : l.processoJudicial,
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            subtitle: Text(
                              '${l.nomePaciente} · Prazo ${l.prazoFinal != null ? df.format(l.prazoFinal!) : "—"} · '
                              '${statusParaExibicao(l, agora).labelPt}',
                              style: const TextStyle(fontSize: 12),
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => onAbrirLiminar(l.id),
                          ),
                        ),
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

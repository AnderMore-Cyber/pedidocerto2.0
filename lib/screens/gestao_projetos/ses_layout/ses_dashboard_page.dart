import 'package:flutter/material.dart';

import '../../../modules/gestao_projetos/models/gestao_projetos_models.dart';
import '../../../modules/gestao_projetos/repositories/gestao_projetos_repository.dart';
import 'ses_projetos_theme.dart';

/// Dashboard resumo do portfólio (cartões KPI).
class SesDashboardPage extends StatefulWidget {
  const SesDashboardPage({super.key});

  @override
  State<SesDashboardPage> createState() => _SesDashboardPageState();
}

class _SesDashboardPageState extends State<SesDashboardPage> {
  final _repo = GestaoProjetosRepository();
  List<ProjectModel> _projetos = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final list = await _repo.listarProjetos();
      if (mounted) setState(() => _projetos = list);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    final total = _projetos.length;
    final emExec = _projetos.where((p) => p.status == StatusProjetoPublico.emExecucao).length;
    final aprov = _projetos.where((p) => p.status == StatusProjetoPublico.aprovado).length;
    final rasc = _projetos.where((p) => p.status == StatusProjetoPublico.rascunho).length;

    return LayoutBuilder(
      builder: (context, c) {
        final cross = c.maxWidth > 900 ? 4 : (c.maxWidth > 600 ? 2 : 1);
        return SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Dashboard',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(
                'Visão geral do portfólio de projetos SES-MT.',
                style: TextStyle(color: Colors.grey.shade700),
              ),
              const SizedBox(height: 20),
              GridView.count(
                crossAxisCount: cross,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 16,
                crossAxisSpacing: 16,
                childAspectRatio: 1.4,
                children: [
                  _kpi(Icons.folder_open, 'Projetos', '$total', 'Total cadastrado'),
                  _kpi(Icons.play_circle_outline, 'Em execução', '$emExec', 'Status operacional'),
                  _kpi(Icons.check_circle_outline, 'Aprovados', '$aprov', 'Prontos para planejar'),
                  _kpi(Icons.edit_note, 'Rascunhos', '$rasc', 'Em elaboração'),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _kpi(IconData icon, String titulo, String valor, String sub) {
    return Material(
      color: SesProjetosTheme.cardWhite,
      elevation: 1,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: SesProjetosTheme.sidebarBg, size: 28),
            const Spacer(),
            Text(valor, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
            Text(titulo, style: const TextStyle(fontWeight: FontWeight.w600)),
            Text(sub, style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
          ],
        ),
      ),
    );
  }
}

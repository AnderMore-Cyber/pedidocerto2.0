import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../modules/usuarios/models/usuario_model.dart';
import '../../../modules/gestao_projetos/repositories/gestao_projetos_repository.dart';
import '../../../modules/gestao_projetos/models/gestao_projetos_models.dart';
import 'ses_projetos_theme.dart';

/// Sprints (dados de exemplo + estrutura alinhada ao mock).
class SesSprintsPage extends StatefulWidget {
  const SesSprintsPage({super.key, this.usuarioLogado});

  final UsuarioModel? usuarioLogado;

  @override
  State<SesSprintsPage> createState() => _SesSprintsPageState();
}

class _SesSprintsPageState extends State<SesSprintsPage> {
  final _repo = GestaoProjetosRepository();
  List<ProjectModel> _projetos = [];
  ProjectModel? _sel;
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
      if (mounted) {
        setState(() {
          _projetos = list
              .where((p) => p.tipoProjeto == 'ti' || p.tipoProjeto == 'hibrido')
              .toList();
          if (_projetos.isEmpty) _projetos = list;
          _sel = _projetos.isNotEmpty ? _projetos.first : null;
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_projetos.isEmpty) {
      return const Center(
          child: Text('Nenhum projeto cadastrado para sprints.'));
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Gerenciamento de sprints',
                      style: Theme.of(context)
                          .textTheme
                          .headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    Text(
                      'Sprints de 30 dias para projetos de TI — metodologia Scrum',
                      style: TextStyle(color: Colors.grey.shade700),
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                    backgroundColor: SesProjetosTheme.sidebarBg),
                onPressed: () {},
                icon: const Icon(Icons.add),
                label: const Text('Nova sprint'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              const Text('Projeto TI:'),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _sel?.id,
                  decoration: const InputDecoration(
                      border: OutlineInputBorder(), isDense: true),
                  items: [
                    for (final p in _projetos)
                      DropdownMenuItem(
                          value: p.id,
                          child: Text(p.nome, overflow: TextOverflow.ellipsis)),
                  ],
                  onChanged: (id) {
                    if (id == null) return;
                    setState(
                        () => _sel = _projetos.firstWhere((p) => p.id == id));
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          LayoutBuilder(
            builder: (context, c) {
              final n = c.maxWidth > 900 ? 4 : 2;
              return GridView.count(
                crossAxisCount: n,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.7,
                children: const [
                  _MiniCard(
                      icon: Icons.bolt, titulo: 'Total de sprints', valor: '3'),
                  _MiniCard(
                      icon: Icons.schedule,
                      titulo: 'Sprint ativa',
                      valor: 'Integração'),
                  _MiniCard(
                      icon: Icons.trending_up,
                      titulo: 'Velocity média',
                      valor: '40 pts'),
                  _MiniCard(
                      icon: Icons.star,
                      titulo: 'Conclusão geral',
                      valor: '42%'),
                ],
              );
            },
          ),
          const SizedBox(height: 20),
          Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            elevation: 1,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Burndown — sprint ativa (ilustrativo)',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 220,
                    child: LineChart(
                      LineChartData(
                        minY: 0,
                        maxY: 60,
                        gridData: const FlGridData(show: true),
                        titlesData: FlTitlesData(
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              reservedSize: 28,
                              getTitlesWidget: (v, m) => Text('${v.toInt()}',
                                  style: const TextStyle(fontSize: 10)),
                            ),
                          ),
                          leftTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              reservedSize: 32,
                              getTitlesWidget: (v, m) => Text('${v.toInt()}',
                                  style: const TextStyle(fontSize: 10)),
                            ),
                          ),
                          topTitles: const AxisTitles(
                              sideTitles: SideTitles(showTitles: false)),
                          rightTitles: const AxisTitles(
                              sideTitles: SideTitles(showTitles: false)),
                        ),
                        borderData: FlBorderData(show: true),
                        lineBarsData: [
                          LineChartBarData(
                            spots: List.generate(
                                30, (i) => FlSpot(i.toDouble(), 50 - i * 1.4)),
                            isCurved: true,
                            color: Colors.grey,
                            dashArray: [6, 4],
                            dotData: const FlDotData(show: false),
                          ),
                          LineChartBarData(
                            spots: List.generate(
                              30,
                              (i) => FlSpot(i.toDouble(),
                                  (50 - i * 1.1 + (i % 3) * 2).clamp(0, 60)),
                            ),
                            isCurved: true,
                            color: SesProjetosTheme.sidebarBg,
                            barWidth: 3,
                            dotData: const FlDotData(show: true),
                          ),
                        ],
                        lineTouchData: const LineTouchData(enabled: true),
                      ),
                      duration: const Duration(milliseconds: 600),
                      curve: Curves.easeOutCubic,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniCard extends StatelessWidget {
  const _MiniCard(
      {required this.icon, required this.titulo, required this.valor});

  final IconData icon;
  final String titulo;
  final String valor;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(icon, color: SesProjetosTheme.sidebarBg),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(valor,
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 18)),
                  Text(titulo,
                      style:
                          TextStyle(fontSize: 12, color: Colors.grey.shade700)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

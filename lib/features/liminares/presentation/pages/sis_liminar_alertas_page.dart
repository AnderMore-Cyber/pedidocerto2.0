import 'package:flutter/material.dart';

import '../../data/liminares_repository.dart';
import '../sis_liminar_theme.dart';

class SisLiminarAlertasPage extends StatefulWidget {
  const SisLiminarAlertasPage({super.key, required this.repo, required this.onChanged});

  final LiminaresRepository repo;
  final VoidCallback onChanged;

  @override
  State<SisLiminarAlertasPage> createState() => _SisLiminarAlertasPageState();
}

class _SisLiminarAlertasPageState extends State<SisLiminarAlertasPage> {
  bool h8 = true, h12 = true, h16 = true, h18 = true;
  bool cEmail = false, cPush = false, cInApp = true;
  bool rAss = true, rGest = true, rTec = true;

  @override
  Widget build(BuildContext context) {
    final list = widget.repo.alertas;
    final nao = list.where((a) => !a.lido).length;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Material(
            color: Colors.white,
            elevation: 1,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.settings, color: SisLiminarTheme.primaryBlue),
                      const SizedBox(width: 8),
                      const Text('Configuração de alertas', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  LayoutBuilder(
                    builder: (context, c) {
                      final row = c.maxWidth > 800;
                      final colHor = _colHorarios();
                      final colTipo = _colTipos();
                      final colResp = _colResp();
                      if (row) {
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: colHor),
                            Expanded(child: colTipo),
                            Expanded(child: colResp),
                          ],
                        );
                      }
                      return Column(children: [colHor, colTipo, colResp]);
                    },
                  ),
                  const Divider(height: 24),
                  Row(
                    children: [
                      Icon(Icons.notifications_active, color: nao > 0 ? Colors.red : Colors.grey),
                      const SizedBox(width: 8),
                      Text('$nao não lidos', style: TextStyle(color: nao > 0 ? Colors.red : Colors.grey.shade700)),
                      const Spacer(),
                      TextButton(
                        onPressed: () async {
                          await widget.repo.marcarTodosAlertasLidos();
                          widget.onChanged();
                          if (mounted) setState(() {});
                        },
                        child: const Text('Marcar todos como lidos'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Material(
            color: Colors.white,
            elevation: 1,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Histórico de alertas', style: TextStyle(fontWeight: FontWeight.w800)),
                  const Divider(),
                  ...list.map(
                    (a) => ListTile(
                      leading: Icon(
                        a.tipoBadge.contains('vencido') ? Icons.warning_amber : Icons.add_circle_outline,
                        color: a.tipoBadge.contains('vencido') ? Colors.red : SisLiminarTheme.primaryBlue,
                      ),
                      title: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: a.tipoBadge.contains('vencido') ? Colors.red.shade50 : Colors.blue.shade50,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(a.tipoBadge, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                          ),
                          if (!a.lido) ...[
                            const SizedBox(width: 6),
                            Container(width: 8, height: 8, decoration: const BoxDecoration(color: Colors.blue, shape: BoxShape.circle)),
                          ],
                        ],
                      ),
                      subtitle: Text('${a.mensagem}\n${a.criadoEm.toString().substring(0, 19)}'),
                      isThreeLine: true,
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TextButton(onPressed: () {}, child: const Text('Ver')),
                          TextButton.icon(
                            onPressed: () async {
                              await widget.repo.marcarAlertaLido(a.id);
                              widget.onChanged();
                              if (mounted) setState(() {});
                            },
                            icon: const Icon(Icons.check, size: 18),
                            label: const Text('Lido'),
                          ),
                        ],
                      ),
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

  Widget _colHorarios() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Horários de verificação', style: TextStyle(fontWeight: FontWeight.w600)),
        CheckboxListTile(value: h8, onChanged: (v) => setState(() => h8 = v ?? false), title: const Text('08:00')),
        CheckboxListTile(value: h12, onChanged: (v) => setState(() => h12 = v ?? false), title: const Text('12:00')),
        CheckboxListTile(value: h16, onChanged: (v) => setState(() => h16 = v ?? false), title: const Text('16:00')),
        CheckboxListTile(value: h18, onChanged: (v) => setState(() => h18 = v ?? false), title: const Text('18:00')),
      ],
    );
  }

  Widget _colTipos() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Tipos de notificação', style: TextStyle(fontWeight: FontWeight.w600)),
        CheckboxListTile(value: cEmail, onChanged: (v) => setState(() => cEmail = v ?? false), title: const Text('E-mail')),
        CheckboxListTile(value: cPush, onChanged: (v) => setState(() => cPush = v ?? false), title: const Text('Push')),
        CheckboxListTile(value: cInApp, onChanged: (v) => setState(() => cInApp = v ?? false), title: const Text('In-app')),
      ],
    );
  }

  Widget _colResp() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Responsáveis', style: TextStyle(fontWeight: FontWeight.w600)),
        CheckboxListTile(value: rAss, onChanged: (v) => setState(() => rAss = v ?? false), title: const Text('Assessor: seus processos')),
        CheckboxListTile(value: rGest, onChanged: (v) => setState(() => rGest = v ?? false), title: const Text('Gestor: atrasos > 48h')),
        CheckboxListTile(value: rTec, onChanged: (v) => setState(() => rTec = v ?? false), title: const Text('Técnicos: pendências')),
      ],
    );
  }
}

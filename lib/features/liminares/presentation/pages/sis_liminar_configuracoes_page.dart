import 'package:flutter/material.dart';

import '../sis_liminar_theme.dart';

class SisLiminarConfiguracoesPage extends StatefulWidget {
  const SisLiminarConfiguracoesPage({super.key});

  @override
  State<SisLiminarConfiguracoesPage> createState() => _SisLiminarConfiguracoesPageState();
}

class _SisLiminarConfiguracoesPageState extends State<SisLiminarConfiguracoesPage> {
  String _antec = '24';
  bool e = true, u = true, el = true;
  bool just = true;
  bool logAlt = true, maskCpf = true, logExp = true, restr = true, rbac = false;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, c) {
              final w = c.maxWidth > 900;
              final cards = [
                _card(
                  'Configuração de alertas',
                  Icons.notifications_outlined,
                  [
                    const Text('Antecedência para alerta'),
                    DropdownButton<String>(
                      value: _antec,
                      isExpanded: true,
                      items: const [
                        DropdownMenuItem(value: '24', child: Text('24 horas')),
                        DropdownMenuItem(value: '48', child: Text('48 horas')),
                        DropdownMenuItem(value: '72', child: Text('72 horas')),
                      ],
                      onChanged: (v) => setState(() => _antec = v ?? '24'),
                    ),
                    const SizedBox(height: 8),
                    const Text('Horários de verificação'),
                    Wrap(
                      spacing: 8,
                      children: [
                        FilterChip(label: const Text('08:00'), selected: true, onSelected: (_) {}),
                        FilterChip(label: const Text('12:00'), selected: true, onSelected: (_) {}),
                        FilterChip(label: const Text('16:00'), selected: true, onSelected: (_) {}),
                        FilterChip(label: const Text('18:00'), selected: true, onSelected: (_) {}),
                      ],
                    ),
                    const Text('Canais'),
                    CheckboxListTile(value: false, onChanged: (_) {}, title: const Text('E-mail')),
                    CheckboxListTile(value: false, onChanged: (_) {}, title: const Text('Push')),
                    CheckboxListTile(value: true, onChanged: (_) {}, title: const Text('In-app (sistema)')),
                  ],
                ),
                _card(
                  'Regras de prazo',
                  Icons.schedule,
                  [
                    _diaRow('Emergência', '1', e, (v) => setState(() => e = v)),
                    _diaRow('Urgência', '3', u, (v) => setState(() => u = v)),
                    _diaRow('Eletivo', '10', el, (v) => setState(() => el = v)),
                    CheckboxListTile(
                      value: just,
                      onChanged: (v) => setState(() => just = v ?? true),
                      title: const Text('Justificativa obrigatória para alterar prazo'),
                    ),
                  ],
                ),
                _card(
                  'Assessores jurídicos',
                  Icons.people_outline,
                  [
                    for (final n in [
                      'Dra. Mariana Costa',
                      'Dr. Carlos Ferreira',
                      'Dra. Juliana Mendes',
                      'Dr. Rafael Oliveira',
                      'Dra. Amanda Santos',
                    ])
                      ListTile(
                        title: Text(n),
                        subtitle: const Text('Assessor(a) jurídico'),
                        trailing: Chip(label: const Text('Ativo'), backgroundColor: Colors.blue.shade50),
                      ),
                  ],
                ),
                _card(
                  'Segurança e auditoria',
                  Icons.shield_outlined,
                  [
                    CheckboxListTile(value: logAlt, onChanged: (v) => setState(() => logAlt = v ?? true), title: const Text('Log de todas as alterações')),
                    CheckboxListTile(value: maskCpf, onChanged: (v) => setState(() => maskCpf = v ?? true), title: const Text('Máscara de CPF em exportações')),
                    CheckboxListTile(value: logExp, onChanged: (v) => setState(() => logExp = v ?? true), title: const Text('Audit log de exportações')),
                    CheckboxListTile(value: restr, onChanged: (v) => setState(() => restr = v ?? true), title: const Text('Restringir exclusão por status')),
                    CheckboxListTile(value: rbac, onChanged: (v) => setState(() => rbac = v ?? false), title: const Text('RBAC: assessores veem apenas seus processos')),
                  ],
                ),
              ];
              if (w) {
                return GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: 1.1,
                  children: cards,
                );
              }
              return Column(children: [for (final x in cards) Padding(padding: const EdgeInsets.only(bottom: 12), child: x)]);
            },
          ),
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: SisLiminarTheme.sidebarBg),
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Configurações salvas (local).')));
              },
              child: const Text('Salvar configurações'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _diaRow(String label, String dias, bool on, ValueChanged<bool> ch) {
    return Row(
      children: [
        Expanded(child: Text(label)),
        SizedBox(width: 80, child: TextFormField(initialValue: dias, decoration: const InputDecoration(isDense: true, border: OutlineInputBorder()))),
        const Text(' dias úteis'),
      ],
    );
  }

  Widget _card(String title, IconData icon, List<Widget> children) {
    return Material(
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
                Icon(icon, color: SisLiminarTheme.primaryBlue),
                const SizedBox(width: 8),
                Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              ],
            ),
            const Divider(height: 20),
            ...children,
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/liminares_repository.dart';
import '../domain/liminar_models.dart';
import 'sis_liminar_theme.dart';

Future<void> showRegistrarCumprimentoSheet({
  required BuildContext context,
  required Liminar liminar,
  required LiminaresRepository repo,
  required VoidCallback onConcluido,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) {
      return _RegCumpBody(
        liminar: liminar,
        repo: repo,
        onConcluido: () {
          Navigator.pop(ctx);
          onConcluido();
        },
      );
    },
  );
}

class _RegCumpBody extends StatefulWidget {
  const _RegCumpBody({required this.liminar, required this.repo, required this.onConcluido});

  final Liminar liminar;
  final LiminaresRepository repo;
  final VoidCallback onConcluido;

  @override
  State<_RegCumpBody> createState() => _RegCumpBodyState();
}

class _RegCumpBodyState extends State<_RegCumpBody> {
  DateTime _data = DateTime.now();
  String _tipo = TipoCumprimento.procedimentoRealizado.labelPt;
  String _setor = 'DPMT';
  final _protocolo = TextEditingController();
  final _obs = TextEditingController();

  @override
  void dispose() {
    _protocolo.dispose();
    _obs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.liminar;
    final pf = l.prazoFinal;
    final vencido = pf != null && DateTime.now().isAfter(DateTime(pf.year, pf.month, pf.day, 23, 59, 59));

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 16,
        bottom: 20 + MediaQuery.paddingOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Registrar cumprimento — ${l.processoSigadoc}', style: Theme.of(context).textTheme.titleLarge),
            if (vencido)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Material(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text(
                      'Atenção: o prazo final já foi ultrapassado. Confirme os dados antes de salvar.',
                      style: TextStyle(color: Colors.red.shade900),
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 12),
            ListTile(
              title: const Text('Data do cumprimento'),
              subtitle: Text(DateFormat('dd/MM/yyyy', 'pt_BR').format(_data)),
              trailing: IconButton(
                icon: const Icon(Icons.calendar_today),
                onPressed: () async {
                  final d = await showDatePicker(
                    context: context,
                    initialDate: _data,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2035),
                  );
                  if (d != null) setState(() => _data = d);
                },
              ),
            ),
            DropdownButtonFormField<String>(
              initialValue: _tipo,
              decoration: const InputDecoration(labelText: 'Tipo de cumprimento', border: OutlineInputBorder()),
              items: TipoCumprimento.values
                  .map((e) => DropdownMenuItem(value: e.labelPt, child: Text(e.labelPt)))
                  .toList(),
              onChanged: (v) => setState(() => _tipo = v ?? _tipo),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _setor,
              decoration: const InputDecoration(labelText: 'Setor responsável', border: OutlineInputBorder()),
              items: const [
                DropdownMenuItem(value: 'DPMT', child: Text('DPMT')),
                DropdownMenuItem(value: 'SAF', child: Text('SAF')),
                DropdownMenuItem(value: 'CRIDAC', child: Text('CRIDAC')),
              ],
              onChanged: (v) => setState(() => _setor = v ?? _setor),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _protocolo,
              decoration: const InputDecoration(labelText: 'Número do protocolo', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _obs,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Observações', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 20),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: SisLiminarTheme.success, padding: const EdgeInsets.all(16)),
              onPressed: () async {
                if (_protocolo.text.trim().isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Informe o protocolo.')));
                  return;
                }
                try {
                  await widget.repo.registrarCumprimento(
                    RegistroCumprimentoDto(
                      liminarId: l.id,
                      dataCumprimento: _data,
                      tipoCumprimento: _tipo,
                      setorResponsavel: _setor,
                      numeroProtocolo: _protocolo.text.trim(),
                      observacoes: _obs.text.trim().isEmpty ? null : _obs.text.trim(),
                    ),
                  );
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Não foi possível salvar: $e')),
                    );
                  }
                  return;
                }
                if (!context.mounted) return;
                widget.onConcluido();
              },
              child: const Text('Confirmar cumprimento'),
            ),
          ],
        ),
      ),
    );
  }
}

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
  int? pastaNumero,
  String? pastaTitulo,
  String? usuarioRegistroNome,
  String? setorResponsavelInicial,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) {
      return _RegCumpBody(
        liminar: liminar,
        repo: repo,
        pastaNumero: pastaNumero,
        pastaTitulo: pastaTitulo,
        usuarioRegistroNome: usuarioRegistroNome,
        setorResponsavelInicial: setorResponsavelInicial,
        onConcluido: () {
          Navigator.pop(ctx);
          onConcluido();
        },
      );
    },
  );
}

class _RegCumpBody extends StatefulWidget {
  const _RegCumpBody({
    required this.liminar,
    required this.repo,
    required this.onConcluido,
    this.pastaNumero,
    this.pastaTitulo,
    this.usuarioRegistroNome,
    this.setorResponsavelInicial,
  });

  final Liminar liminar;
  final LiminaresRepository repo;
  final VoidCallback onConcluido;
  final int? pastaNumero;
  final String? pastaTitulo;
  final String? usuarioRegistroNome;
  final String? setorResponsavelInicial;

  @override
  State<_RegCumpBody> createState() => _RegCumpBodyState();
}

class _RegCumpBodyState extends State<_RegCumpBody> {
  /// Alinhado aos setores oficiais por pasta (SisLiminar · setores) + DPMT legado.
  static const _setoresOficiais = <String>[
    'DPMT',
    'SAF',
    'ATCRUE',
    'HOME CARE',
    'CRIDAC',
    'NAJ',
  ];

  late DateTime _data;
  late String _tipo;
  late String _setor;
  final _protocolo = TextEditingController();
  final _obs = TextEditingController();

  /// Garante que o valor selecionado exista em exatamente um [DropdownMenuItem].
  List<String> _valoresSetorDropdown() {
    final seen = <String>{};
    final out = <String>[];
    for (final s in _setoresOficiais) {
      if (seen.add(s)) out.add(s);
    }
    final extra = widget.setorResponsavelInicial?.trim();
    if (extra != null && extra.isNotEmpty && seen.add(extra)) {
      out.add(extra);
    }
    if (_setor.isNotEmpty && seen.add(_setor)) {
      out.add(_setor);
    }
    return out;
  }

  @override
  void initState() {
    super.initState();
    _data = DateTime.now();
    _tipo = TipoCumprimento.procedimentoRealizado.labelPt;
    final cand = widget.setorResponsavelInicial?.trim() ?? '';
    _setor = cand.isNotEmpty ? cand : 'DPMT';
  }

  @override
  void dispose() {
    _protocolo.dispose();
    _obs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.liminar;
    final pn = widget.pastaNumero;
    final pt = widget.pastaTitulo?.trim();
    final pf = l.prazoFinal;
    final vencido = pf != null && DateTime.now().isAfter(DateTime(pf.year, pf.month, pf.day, 23, 59, 59));

    final titulo = pn != null
        ? 'Registrar cumprimento — pasta $pn${pt != null && pt.isNotEmpty ? ' · $pt' : ''}'
        : 'Registrar cumprimento — ${l.processoSigadoc}';

    final setoresDd = _valoresSetorDropdown();
    final setorSelecionado = setoresDd.contains(_setor) ? _setor : setoresDd.first;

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
            Text(titulo, style: Theme.of(context).textTheme.titleLarge),
            if (pn != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'O cumprimento vale para esta pasta. Quando todas as pastas citadas estiverem cumpridas, a liminar aparece como cumprida.',
                  style: TextStyle(fontSize: 12, height: 1.35, color: Colors.grey.shade800),
                ),
              ),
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
              initialValue: setorSelecionado,
              decoration: const InputDecoration(labelText: 'Setor responsável', border: OutlineInputBorder()),
              items: [
                for (final s in setoresDd) DropdownMenuItem<String>(value: s, child: Text(s)),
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
                      pastaNumero: pn,
                      pastaTitulo: pt,
                      usuarioRegistroNome: widget.usuarioRegistroNome,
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

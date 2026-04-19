import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../data/liminares_repository.dart';
import '../../domain/liminar_models.dart';
import '../cadastro_paciente_liminar_dialog.dart';
import '../sis_liminar_theme.dart';

/// Cadastro central de pacientes (`liminar_pacientes`): busca, inclusão e edição.
class SisLiminarPacientesPage extends StatefulWidget {
  const SisLiminarPacientesPage({super.key, required this.repo});

  final LiminaresRepository repo;

  @override
  State<SisLiminarPacientesPage> createState() => _SisLiminarPacientesPageState();
}

class _SisLiminarPacientesPageState extends State<SisLiminarPacientesPage> {
  final _busca = TextEditingController();
  List<LiminarPaciente> _lista = [];
  bool _carregando = true;
  String? _erro;

  static final _df = DateFormat('dd/MM/yyyy', 'pt_BR');

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  @override
  void dispose() {
    _busca.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      final list = await widget.repo.listarPacientesLiminar(filtro: _busca.text,
          limit: 200);
      if (!mounted) return;
      setState(() {
        _lista = list;
        _carregando = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _erro = '$e';
        _carregando = false;
      });
    }
  }

  Future<void> _abrirCadastroOuEdicao({LiminarPaciente? paciente}) async {
    final r = await showCadastroPacienteLiminarDialog(
      context,
      repo: widget.repo,
      pacienteParaEditar: paciente,
    );
    if (r != null && mounted) await _carregar();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ColoredBox(
      color: SisLiminarTheme.pageBg,
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Banco de pacientes',
                  style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                Text(
                  'Cadastro único por CPF/CNS. Alterações aqui atualizam o espelho nas liminares vinculadas (nome, sexo, documento).',
                  style: TextStyle(fontSize: 13, height: 1.35, color: Colors.grey.shade700),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _busca,
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: Colors.white,
                          hintText: 'Buscar por nome, CPF ou CNS…',
                          prefixIcon: const Icon(Icons.search),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                        ),
                        onSubmitted: (_) => _carregar(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      onPressed: _carregando ? null : _carregar,
                      style: FilledButton.styleFrom(backgroundColor: SisLiminarTheme.sidebarBg),
                      icon: const Icon(Icons.refresh, size: 20),
                      label: const Text('Buscar'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      onPressed: _carregando ? null : () => _abrirCadastroOuEdicao(),
                      style: FilledButton.styleFrom(backgroundColor: SisLiminarTheme.primaryBlue),
                      icon: const Icon(Icons.person_add_alt_1_outlined, size: 20),
                      label: const Text('Novo paciente'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (_erro != null)
                  Material(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(_erro!, style: TextStyle(color: Colors.red.shade900)),
                    ),
                  ),
                if (_carregando)
                  const Expanded(child: Center(child: CircularProgressIndicator()))
                else if (_lista.isEmpty)
                  Expanded(
                    child: Center(
                      child: Text(
                        _busca.text.trim().isEmpty
                            ? 'Nenhum paciente cadastrado.'
                            : 'Nenhum resultado para esta busca.',
                        style: theme.textTheme.bodyLarge,
                      ),
                    ),
                  )
                else
                  Expanded(
                    child: Card(
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(color: Colors.grey.shade300),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                            child: Text(
                              '${_lista.length} paciente(s)',
                              style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ),
                          const Divider(height: 1),
                          Expanded(
                            child: ListView.separated(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              itemCount: _lista.length,
                              separatorBuilder: (_, __) => const Divider(height: 1),
                              itemBuilder: (context, i) {
                                final p = _lista[i];
                                return ListTile(
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                                  title: Text(
                                    p.nomeCompleto,
                                    style: const TextStyle(fontWeight: FontWeight.w700),
                                  ),
                                  subtitle: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const SizedBox(height: 4),
                                      Text(
                                        p.cpfCns?.trim().isNotEmpty == true
                                            ? p.cpfCns!
                                            : '— sem CPF/CNS —',
                                        style: TextStyle(fontSize: 10, color: Colors.grey.shade700),
                                      ),
                                      Text(
                                        '${p.sexo == 'M' ? 'Masculino' : 'Feminino'} · '
                                        '${p.dataNascimento != null ? _df.format(p.dataNascimento!) : 'DN não informada'}',
                                        style: TextStyle(fontSize: 12, color: Colors.grey.shade800),
                                      ),
                                    ],
                                  ),
                                  trailing: IconButton(
                                    icon: const Icon(Icons.edit_outlined),
                                    tooltip: 'Editar',
                                    onPressed: () => _abrirCadastroOuEdicao(paciente: p),
                                  ),
                                  onTap: () => _abrirCadastroOuEdicao(paciente: p),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

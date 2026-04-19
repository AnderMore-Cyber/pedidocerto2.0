import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../utils/input_formatters.dart';
import '../data/liminares_repository.dart';
import '../domain/liminar_models.dart';
import 'sis_liminar_theme.dart';

/// Cadastro de paciente no SisLiminar (tabela `liminar_pacientes`).
/// Retorna o paciente criado ou o existente se o usuário optar por "Usar este paciente".
Future<LiminarPaciente?> showCadastroPacienteLiminarDialog(
  BuildContext context, {
  required LiminaresRepository repo,
  LiminarPaciente? pacienteParaEditar,
}) {
  return showDialog<LiminarPaciente?>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => _CadastroPacienteLiminarDialog(
      repo: repo,
      pacienteParaEditar: pacienteParaEditar,
    ),
  );
}

class _CadastroPacienteLiminarDialog extends StatefulWidget {
  const _CadastroPacienteLiminarDialog({
    required this.repo,
    this.pacienteParaEditar,
  });

  final LiminaresRepository repo;
  final LiminarPaciente? pacienteParaEditar;

  @override
  State<_CadastroPacienteLiminarDialog> createState() => _CadastroPacienteLiminarDialogState();
}

class _CadastroPacienteLiminarDialogState extends State<_CadastroPacienteLiminarDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nome = TextEditingController();
  final _cpf = TextEditingController();
  final _cns = TextEditingController();
  String _sexo = 'F';
  DateTime? _dataNascimento;
  /// Em edição: data que existia ao abrir o diálogo (para [limparDataNascimento]).
  DateTime? _dataNascimentoInicialEdicao;
  bool _salvando = false;

  bool get _modoEdicao => widget.pacienteParaEditar != null;

  @override
  void initState() {
    super.initState();
    final e = widget.pacienteParaEditar;
    if (e != null) {
      _nome.text = e.nomeCompleto;
      _sexo = e.sexo;
      if (e.cpfDigitos != null && e.cpfDigitos!.length == 11) {
        _cpf.text = formatarDigitosCpf11(e.cpfDigitos!);
      }
      if (e.cnsDigitos != null && e.cnsDigitos!.length == 15) {
        _cns.text = formatarDigitosCns15(e.cnsDigitos!);
      }
      _dataNascimento = e.dataNascimento;
      _dataNascimentoInicialEdicao = e.dataNascimento;
    }
  }

  @override
  void dispose() {
    _nome.dispose();
    _cpf.dispose();
    _cns.dispose();
    super.dispose();
  }

  Future<void> _salvar() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _salvando = true);
    try {
      final LiminarPaciente p;
      if (_modoEdicao) {
        final id = widget.pacienteParaEditar!.id;
        p = await widget.repo.atualizarPacienteLiminar(
          pacienteId: id,
          nomeCompleto: _nome.text,
          sexo: _sexo,
          cpf: _cpf.text.trim().isEmpty ? null : _cpf.text.trim(),
          cns: _cns.text.trim().isEmpty ? null : _cns.text.trim(),
          dataNascimento: _dataNascimento,
          limparDataNascimento:
              _dataNascimento == null && _dataNascimentoInicialEdicao != null,
        );
      } else {
        p = await widget.repo.cadastrarPacienteLiminar(
          nomeCompleto: _nome.text,
          sexo: _sexo,
          cpf: _cpf.text.trim().isEmpty ? null : _cpf.text.trim(),
          cns: _cns.text.trim().isEmpty ? null : _cns.text.trim(),
          dataNascimento: _dataNascimento,
        );
      }
      if (!mounted) return;
      Navigator.of(context).pop(p);
    } on LiminarPacienteDuplicadoException catch (e) {
      if (!mounted) return;
      setState(() => _salvando = false);
      if (_modoEdicao) {
        final doc = e.campo ?? 'Documento';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$doc já cadastrado para outro paciente.')),
        );
        return;
      }
      final doc = e.campo ?? 'documento';
      final usar = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('$doc já cadastrado'),
          content: Text(
            'Não é permitido cadastrar o mesmo $doc duas vezes.\n\n'
            'Paciente existente:\n${e.existente.nomeCompleto}\n'
            '${e.existente.cpfCns ?? ''}',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Fechar')),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Usar este paciente'),
            ),
          ],
        ),
      );
      if (usar == true && mounted) Navigator.of(context).pop(e.existente);
    } catch (e) {
      if (mounted) {
        setState(() => _salvando = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(_modoEdicao ? 'Editar paciente' : 'Cadastrar paciente'),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _nome,
                  decoration: const InputDecoration(
                    labelText: 'Nome completo *',
                    border: OutlineInputBorder(),
                  ),
                  inputFormatters: [NomeTitleCaseInputFormatter()],
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Obrigatório' : null,
                ),
                const SizedBox(height: 12),
                InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Sexo *',
                    border: OutlineInputBorder(),
                    contentPadding: EdgeInsets.fromLTRB(12, 4, 12, 8),
                  ),
                  child: SegmentedButton<String>(
                    segments: const [
                      ButtonSegment<String>(
                        value: 'M',
                        label: Text('Masculino'),
                        icon: Icon(Icons.male_outlined, size: 18),
                      ),
                      ButtonSegment<String>(
                        value: 'F',
                        label: Text('Feminino'),
                        icon: Icon(Icons.female_outlined, size: 18),
                      ),
                    ],
                    selected: {_sexo},
                    onSelectionChanged: (s) {
                      if (s.isEmpty) return;
                      setState(() => _sexo = s.first);
                    },
                    multiSelectionEnabled: false,
                    emptySelectionAllowed: false,
                    showSelectedIcon: false,
                    style: const ButtonStyle(visualDensity: VisualDensity.compact),
                  ),
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Data de nascimento'),
                  subtitle: Text(
                    _dataNascimento == null
                        ? 'Opcional · se informada, a faixa etária nas liminares será calculada automaticamente'
                        : DateFormat('dd/MM/yyyy', 'pt_BR').format(_dataNascimento!),
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.calendar_today_outlined),
                    tooltip: 'Escolher data',
                    onPressed: _salvando
                        ? null
                        : () async {
                            final hoje = DateTime.now();
                            final d = await showDatePicker(
                              context: context,
                              initialDate: _dataNascimento ?? DateTime(hoje.year - 25, hoje.month, hoje.day),
                              firstDate: DateTime(1900),
                              lastDate: DateTime(hoje.year, hoje.month, hoje.day),
                              helpText: 'Data de nascimento',
                            );
                            if (d != null) setState(() => _dataNascimento = d);
                          },
                  ),
                ),
                if (_dataNascimento != null)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: _salvando ? null : () => setState(() => _dataNascimento = null),
                      child: const Text('Remover data de nascimento'),
                    ),
                  ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _cpf,
                  decoration: const InputDecoration(
                    labelText: 'CPF',
                    border: OutlineInputBorder(),
                    hintText: '000.000.000-00',
                    helperText: '11 dígitos · máscara automática · opcional',
                  ),
                  keyboardType: TextInputType.number,
                  inputFormatters: [CpfInputFormatter()],
                  validator: (v) {
                    final d = cpfApenasDigitos(v);
                    if (d.isEmpty) return null;
                    if (d.length != 11) return 'CPF incompleto (11 dígitos)';
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _cns,
                  decoration: const InputDecoration(
                    labelText: 'CNS (Cartão SUS)',
                    border: OutlineInputBorder(),
                    hintText: '15 dígitos',
                    helperText: 'Número único de 15 dígitos · opcional · não se repete no cadastro',
                  ),
                  keyboardType: TextInputType.number,
                  inputFormatters: [Cns15InputFormatter()],
                  validator: (v) {
                    final d = cpfApenasDigitos(v);
                    if (d.isEmpty) return null;
                    if (d.length != 15) return 'CNS incompleto (15 dígitos)';
                    return null;
                  },
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _salvando ? null : () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _salvando ? null : _salvar,
          style: FilledButton.styleFrom(backgroundColor: SisLiminarTheme.sidebarBg),
          child: _salvando
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
              : Text(_modoEdicao ? 'Atualizar' : 'Salvar'),
        ),
      ],
    );
  }
}

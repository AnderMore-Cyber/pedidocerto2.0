import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../modules/usuarios/models/usuario_model.dart';
import '../../../modules/usuarios/repositories/usuario_repository.dart';
import '../data/liminares_repository.dart';
import '../domain/liminar_models.dart';
import 'sis_liminar_theme.dart';

/// Formulário modal para cadastrar liminar em `public.liminares`.
Future<void> showNovaLiminarDialog(
  BuildContext context, {
  required LiminaresRepository repo,
  UsuarioModel? usuarioLogado,
  required VoidCallback onCadastrado,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => _NovaLiminarDialog(
      repo: repo,
      usuarioLogado: usuarioLogado,
      onCadastrado: onCadastrado,
    ),
  );
}

class _NovaLiminarDialog extends StatefulWidget {
  const _NovaLiminarDialog({
    required this.repo,
    this.usuarioLogado,
    required this.onCadastrado,
  });

  final LiminaresRepository repo;
  final UsuarioModel? usuarioLogado;
  final VoidCallback onCadastrado;

  @override
  State<_NovaLiminarDialog> createState() => _NovaLiminarDialogState();
}

class _NovaLiminarDialogState extends State<_NovaLiminarDialog> {
  final _formKey = GlobalKey<FormState>();
  final _sigadoc = TextEditingController();
  final _paciente = TextEditingController();
  final _cpf = TextEditingController();
  final _esp = TextEditingController();
  final _proc = TextEditingController();
  final _procJud = TextEditingController();
  final _natureza = TextEditingController(text: 'JUDICIAL');
  final _vara = TextEditingController();
  final _comarca = TextEditingController();
  final _apenso = TextEditingController();
  final _valor = TextEditingController();
  final _rep = TextEditingController();
  final _patrono = TextEditingController();
  final _setor = TextEditingController();

  PrioridadeLiminar _prio = PrioridadeLiminar.eletivo;
  String _meio = 'SIGADOC';
  DateTime _dataReceb = DateTime.now();
  bool _urgencia = false;
  String? _assessorId;
  List<UsuarioModel> _usuarios = [];
  bool _carregandoUsers = true;
  bool _salvando = false;
  String? _erroUsers;

  static const _meios = ['SIGADOC', 'SEI', 'E-mail', 'Ofício físico', 'Outro'];

  @override
  void initState() {
    super.initState();
    _carregarUsuarios();
  }

  Future<void> _carregarUsuarios() async {
    try {
      final list = await UsuarioRepository().getUsuarios();
      list.sort((a, b) => a.nome.compareTo(b.nome));
      if (mounted) {
        setState(() {
          _usuarios = list.where((u) => u.podeSerAssessorLiminares).toList();
          _carregandoUsers = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _carregandoUsers = false;
          _erroUsers = '$e';
        });
      }
    }
  }

  @override
  void dispose() {
    _sigadoc.dispose();
    _paciente.dispose();
    _cpf.dispose();
    _esp.dispose();
    _proc.dispose();
    _procJud.dispose();
    _natureza.dispose();
    _vara.dispose();
    _comarca.dispose();
    _apenso.dispose();
    _valor.dispose();
    _rep.dispose();
    _patrono.dispose();
    _setor.dispose();
    super.dispose();
  }

  double? _parseValor() {
    final t = _valor.text.trim().replaceAll(',', '.');
    if (t.isEmpty) return null;
    return double.tryParse(t);
  }

  Future<void> _salvar() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _salvando = true);
    try {
      UsuarioModel? assessor;
      if (_assessorId != null) {
        for (final u in _usuarios) {
          if (u.id == _assessorId) {
            assessor = u;
            break;
          }
        }
      }
      final dto = LiminarCadastroDto(
        processoSigadoc: _sigadoc.text,
        nomePaciente: _paciente.text,
        cpfCns: _cpf.text.trim().isEmpty ? null : _cpf.text.trim(),
        representante: _rep.text.trim().isEmpty ? null : _rep.text.trim(),
        especialidade: _esp.text.trim(),
        procedimento: _proc.text.trim(),
        prioridade: _prio,
        processoJudicial: _procJud.text.trim(),
        natureza: _natureza.text.trim(),
        patrono: _patrono.text.trim().isEmpty ? null : _patrono.text.trim(),
        vara: _vara.text.trim(),
        comarca: _comarca.text.trim(),
        assessorJuridicoId: assessor?.id,
        assessorJuridicoNome: assessor?.nome ?? '—',
        dataRecebimento: DateTime(_dataReceb.year, _dataReceb.month, _dataReceb.day),
        meioRecebimento: _meio,
        processoApenso: _apenso.text.trim().isEmpty ? null : _apenso.text.trim(),
        valorCausa: _parseValor(),
        setorCompetente: _setor.text.trim().isEmpty ? null : _setor.text.trim(),
        urgencia: _urgencia,
      );
      await widget.repo.criarLiminar(
        dto,
        operadorNome: widget.usuarioLogado?.nome ?? 'Usuário',
        operadorId: widget.usuarioLogado?.id,
      );
      if (!mounted) return;
      Navigator.of(context).pop();
      widget.onCadastrado();
    } on PostgrestException catch (e) {
      if (!mounted) return;
      final msg = e.message.contains('liminares_processo_sigadoc_unique') ||
              e.message.toLowerCase().contains('duplicate') ||
              e.code == '23505'
          ? 'Já existe liminar com este número SIGADOC.'
          : 'Erro ao salvar: ${e.message}';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao salvar: $e')),
      );
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  Future<void> _pickData() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _dataReceb,
      firstDate: DateTime(2018),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (d != null) setState(() => _dataReceb = d);
  }

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final maxW = w > 720 ? 560.0 : w - 32;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxW, maxHeight: 640),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 8, 8),
              child: Row(
                children: [
                  const Icon(Icons.add_circle_outline, color: SisLiminarTheme.primaryBlue),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Nova liminar',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                  ),
                  IconButton(
                    onPressed: _salvando ? null : () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_erroUsers != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Text(
                            'Aviso: não foi possível carregar a lista de usuários ($_erroUsers). '
                            'Você ainda pode salvar sem assessor.',
                            style: TextStyle(color: Colors.orange.shade900, fontSize: 12),
                          ),
                        ),
                      TextFormField(
                        controller: _sigadoc,
                        decoration: const InputDecoration(
                          labelText: 'Processo SIGADOC *',
                          border: OutlineInputBorder(),
                          hintText: 'Ex.: SIGADOC-2026/000123',
                        ),
                        textCapitalization: TextCapitalization.characters,
                        validator: (v) =>
                            (v == null || v.trim().isEmpty) ? 'Obrigatório' : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _paciente,
                        decoration: const InputDecoration(
                          labelText: 'Nome do paciente *',
                          border: OutlineInputBorder(),
                        ),
                        validator: (v) =>
                            (v == null || v.trim().isEmpty) ? 'Obrigatório' : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _cpf,
                        decoration: const InputDecoration(
                          labelText: 'CPF / CNS',
                          border: OutlineInputBorder(),
                        ),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(RegExp(r'[0-9.\-\s]')),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _esp,
                              decoration: const InputDecoration(
                                labelText: 'Especialidade *',
                                border: OutlineInputBorder(),
                              ),
                              validator: (v) =>
                                  (v == null || v.trim().isEmpty) ? 'Obrigatório' : null,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              controller: _proc,
                              decoration: const InputDecoration(
                                labelText: 'Procedimento *',
                                border: OutlineInputBorder(),
                              ),
                              validator: (v) =>
                                  (v == null || v.trim().isEmpty) ? 'Obrigatório' : null,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<PrioridadeLiminar>(
                        key: ValueKey<PrioridadeLiminar>(_prio),
                        initialValue: _prio,
                        decoration: const InputDecoration(
                          labelText: 'Prioridade *',
                          border: OutlineInputBorder(),
                        ),
                        items: [
                          for (final p in PrioridadeLiminar.values)
                            DropdownMenuItem(value: p, child: Text(p.labelPt)),
                        ],
                        onChanged: (v) {
                          if (v != null) setState(() => _prio = v);
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _procJud,
                        decoration: const InputDecoration(
                          labelText: 'Processo judicial *',
                          border: OutlineInputBorder(),
                        ),
                        validator: (v) =>
                            (v == null || v.trim().isEmpty) ? 'Obrigatório' : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _natureza,
                        decoration: const InputDecoration(
                          labelText: 'Natureza *',
                          border: OutlineInputBorder(),
                        ),
                        validator: (v) =>
                            (v == null || v.trim().isEmpty) ? 'Obrigatório' : null,
                      ),
                      const SizedBox(height: 12),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _vara,
                              decoration: const InputDecoration(
                                labelText: 'Vara *',
                                border: OutlineInputBorder(),
                              ),
                              validator: (v) =>
                                  (v == null || v.trim().isEmpty) ? 'Obrigatório' : null,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              controller: _comarca,
                              decoration: const InputDecoration(
                                labelText: 'Comarca *',
                                border: OutlineInputBorder(),
                              ),
                              validator: (v) =>
                                  (v == null || v.trim().isEmpty) ? 'Obrigatório' : null,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        key: ValueKey<String>(_meio),
                        initialValue: _meio,
                        decoration: const InputDecoration(
                          labelText: 'Meio de recebimento *',
                          border: OutlineInputBorder(),
                        ),
                        items: [
                          for (final m in _meios)
                            DropdownMenuItem(value: m, child: Text(m)),
                        ],
                        onChanged: (v) {
                          if (v != null) setState(() => _meio = v);
                        },
                      ),
                      const SizedBox(height: 12),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Data de recebimento *'),
                        subtitle: Text(
                          '${_dataReceb.day.toString().padLeft(2, '0')}/'
                          '${_dataReceb.month.toString().padLeft(2, '0')}/${_dataReceb.year}',
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.calendar_today_outlined),
                          onPressed: _pickData,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (_carregandoUsers)
                        const LinearProgressIndicator(minHeight: 2)
                      else
                        DropdownButtonFormField<String?>(
                          key: ValueKey<String?>(_assessorId),
                          initialValue: _assessorId,
                          decoration: const InputDecoration(
                            labelText: 'Assessor jurídico (usuário do sistema)',
                            border: OutlineInputBorder(),
                            helperText:
                                'Opcional — só quem tem acesso liberado à Gestão Jurídica',
                          ),
                          items: [
                            const DropdownMenuItem<String?>(
                              value: null,
                              child: Text('Nenhum'),
                            ),
                            ..._usuarios.map(
                              (u) => DropdownMenuItem<String?>(
                                value: u.id,
                                child: Text(
                                  u.email != null && u.email!.isNotEmpty
                                      ? '${u.nome} · ${u.email}'
                                      : u.nome,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          ],
                          onChanged: (v) => setState(() => _assessorId = v),
                        ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _valor,
                        decoration: const InputDecoration(
                          labelText: 'Valor da causa (R\$)',
                          border: OutlineInputBorder(),
                        ),
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _apenso,
                        decoration: const InputDecoration(
                          labelText: 'Processo apenso',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _rep,
                        decoration: const InputDecoration(
                          labelText: 'Representante',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _patrono,
                        decoration: const InputDecoration(
                          labelText: 'Patrono',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _setor,
                        decoration: const InputDecoration(
                          labelText: 'Setor competente',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 8),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Marcar como urgência'),
                        value: _urgencia,
                        onChanged: (v) => setState(() => _urgencia = v),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'O prazo final será calculado em dias úteis conforme a prioridade '
                        '(${_prio.diasUteisPadrao} dia(s) para ${_prio.labelPt}).',
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  TextButton(
                    onPressed: _salvando ? null : () => Navigator.pop(context),
                    child: const Text('Cancelar'),
                  ),
                  const Spacer(),
                  FilledButton.icon(
                    onPressed: _salvando ? null : _salvar,
                    style: FilledButton.styleFrom(
                      backgroundColor: SisLiminarTheme.sidebarBg,
                    ),
                    icon: _salvando
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.save_outlined),
                    label: Text(_salvando ? 'Salvando...' : 'Cadastrar'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

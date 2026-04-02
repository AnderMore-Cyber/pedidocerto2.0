import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../modules/atas/ata_vigencia_status.dart';
import '../../modules/atas/models/ata_model.dart';
import '../../modules/atas/repositories/ata_repository.dart';
import '../../modules/usuarios/models/usuario_model.dart';
import 'selecionar_itens_ata_screen.dart';

/// Cadastro manual: apenas dados macro da ata e tipo; em seguida os itens (catálogo interno).
/// Fornecedores são cadastrados e vinculados no detalhe da ata.
class CadastroManualAtaScreen extends StatefulWidget {
  const CadastroManualAtaScreen({
    super.key,
    this.usuarioLogado,
  });

  final UsuarioModel? usuarioLogado;

  @override
  State<CadastroManualAtaScreen> createState() =>
      _CadastroManualAtaScreenState();
}

class _CadastroManualAtaScreenState extends State<CadastroManualAtaScreen> {
  final _formKey = GlobalKey<FormState>();
  final _repo = AtaRepository();

  /// Campos obrigatórios para quem não é administrador.
  bool get _camposObrigatorios =>
      !(widget.usuarioLogado?.isAdministrador ?? false);

  final _numeroAta = TextEditingController();
  final _numeroModalidade = TextEditingController();
  final _detalhamento = TextEditingController();
  final _anoCompetencia = TextEditingController();
  final _numeroProcesso = TextEditingController();
  final _linkProcesso = TextEditingController();

  String? _modalidade;
  DateTime? _vigenciaInicio;
  DateTime? _vigenciaFim;
  final _statusVigencia = TextEditingController();
  String? _tipoAta;

  bool _salvando = false;
  String? _erro;

  @override
  void dispose() {
    _numeroAta.dispose();
    _numeroModalidade.dispose();
    _detalhamento.dispose();
    _anoCompetencia.dispose();
    _numeroProcesso.dispose();
    _linkProcesso.dispose();
    _statusVigencia.dispose();
    super.dispose();
  }

  String _formatDataHora(DateTime d) {
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year} '
        '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}:${d.second.toString().padLeft(2, '0')}';
  }

  void _atualizarStatusVigencia() {
    final s = calcularStatusVigencia(_vigenciaInicio, _vigenciaFim);
    _statusVigencia.text = s ?? '';
  }

  Future<void> _salvar() async {
    _erro = null;
    _atualizarStatusVigencia();
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _salvando = true);
    final user = Supabase.instance.client.auth.currentUser;
    String? nomeCadastrou =
        widget.usuarioLogado?.nome ?? user?.userMetadata?['nome'] as String?;
    String? matriculaCadastrou = widget.usuarioLogado?.matricula;
    final dataHoraRegistro = DateTime.now();
    final ata = AtaModel(
      usuarioCadastrouNome: nomeCadastrou,
      usuarioCadastrouMatricula: matriculaCadastrou,
      dataHoraRegistro: dataHoraRegistro,
      numeroAta: _numeroAta.text.trim(),
      modalidade: _modalidade,
      numeroModalidade: _numeroModalidade.text.trim().isEmpty
          ? null
          : _numeroModalidade.text.trim(),
      vigenciaInicio: _vigenciaInicio,
      vigenciaFim: _vigenciaFim,
      statusVigencia: _statusVigencia.text.trim().isEmpty
          ? null
          : _statusVigencia.text.trim(),
      detalhamento:
          _detalhamento.text.trim().isEmpty ? null : _detalhamento.text.trim(),
      anoCompetencia: int.tryParse(_anoCompetencia.text.trim()),
      numeroProcessoAdministrativo: _numeroProcesso.text.trim().isEmpty
          ? null
          : _numeroProcesso.text.trim(),
      linkProcessoAdministrativo:
          _linkProcesso.text.trim().isEmpty ? null : _linkProcesso.text.trim(),
      tipoAta: _tipoAta,
    );
    try {
      final result = await _repo.saveAtaCabecalhoComCatalogoInterno(ata);
      if (!mounted) return;
      setState(() => _salvando = false);
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (context) => SelecionarItensAtaScreen(
            ataId: result.ata.id!,
            credorId: result.credorCatalogoId,
            tipoAta: _tipoAta ?? AtaModel.tiposAta.first,
            numeroAta: ata.numeroExibicao,
            usuarioLogado: widget.usuarioLogado,
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          _salvando = false;
          _erro = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Cadastrar ata (manual)'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (_erro != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(_erro!, style: const TextStyle(color: Colors.red)),
              ),
            _section('Registro', [
              _readOnly(
                  'Nome do usuário que cadastrou',
                  widget.usuarioLogado?.nome ??
                      Supabase.instance.client.auth.currentUser
                          ?.userMetadata?['nome']
                          ?.toString() ??
                      '—'),
              _readOnly('Matrícula', widget.usuarioLogado?.matricula ?? '—'),
              _readOnly(
                  'Data e hora do registro', _formatDataHora(DateTime.now())),
            ]),
            _section('Identificação da ata', [
              _textField(_numeroAta, 'Número da ata',
                  obrigatorio: _camposObrigatorios),
              _dropdown(
                  'Modalidade',
                  _modalidade,
                  AtaModel.modalidades,
                  (v) => setState(() => _modalidade = v),
                  obrigatorio: _camposObrigatorios),
              _textField(_numeroModalidade, 'Número da modalidade',
                  obrigatorio: _camposObrigatorios),
            ]),
            _section('Vigência', [
              _dateField('Data início vigência', _vigenciaInicio, (d) {
                setState(() {
                  _vigenciaInicio = d;
                  _atualizarStatusVigencia();
                });
              }, obrigatorio: _camposObrigatorios),
              _dateField('Data fim vigência', _vigenciaFim, (d) {
                setState(() {
                  _vigenciaFim = d;
                  _atualizarStatusVigencia();
                });
              }, obrigatorio: _camposObrigatorios),
              _textField(
                _statusVigencia,
                'Status da vigência',
                readOnly: true,
                hintText: 'Preenchido ao definir início e fim',
                obrigatorio: _camposObrigatorios,
              ),
            ]),
            _section('Detalhamento', [
              _textField(_detalhamento, 'Detalhamento',
                  maxLines: 3, obrigatorio: _camposObrigatorios),
              _textField(_anoCompetencia, 'Ano competência',
                  keyboardType: TextInputType.number,
                  obrigatorio: _camposObrigatorios),
              _textField(_numeroProcesso, 'Número do processo administrativo',
                  obrigatorio: _camposObrigatorios),
              _textField(_linkProcesso, 'Link do processo administrativo',
                  obrigatorio: _camposObrigatorios),
            ]),
            _section('Tipo da ata', [
              _dropdown(
                  'Tipo (medicamento / material / opme)',
                  _tipoAta,
                  AtaModel.tiposAta,
                  (v) => setState(() => _tipoAta = v),
                  obrigatorio: _camposObrigatorios),
            ]),
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                'Em seguida você cadastra os itens. Fornecedores e vínculos ficam no detalhe da ata, após salvar.',
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: Colors.grey.shade800),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _salvando ? null : _salvar,
              icon: _salvando
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.save),
              label: Text(
                  _salvando ? 'Salvando...' : 'Salvar e cadastrar itens'),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF1E1E1E),
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _section(String title, List<Widget> children) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _readOnly(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: TextStyle(fontSize: 12, color: Colors.grey.shade700)),
          const SizedBox(height: 4),
          Text(value, style: const TextStyle(fontSize: 16)),
        ],
      ),
    );
  }

  Widget _textField(TextEditingController controller, String label,
      {bool obrigatorio = false,
      int maxLines = 1,
      TextInputType? keyboardType,
      void Function(String)? onChanged,
      bool readOnly = false,
      List<TextInputFormatter>? inputFormatters,
      bool obscureText = false,
      String? hintText}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: controller,
        decoration: InputDecoration(
          labelText: label + (obrigatorio ? ' *' : ''),
          hintText: hintText,
          border: const OutlineInputBorder(),
        ),
        maxLines: maxLines,
        keyboardType: keyboardType,
        readOnly: readOnly,
        obscureText: obscureText,
        inputFormatters: inputFormatters,
        onChanged: onChanged,
        validator: obrigatorio
            ? (v) {
                if (v == null || v.trim().isEmpty) {
                  return readOnly
                      ? 'Defina início e fim da vigência'
                      : 'Obrigatório';
                }
                return null;
              }
            : null,
      ),
    );
  }

  Widget _dropdown(
    String label,
    String? value,
    List<String> opcoes,
    void Function(String?) onChanged, {
    bool obrigatorio = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: DropdownButtonFormField<String>(
        key: ValueKey('$label$value$obrigatorio'),
        initialValue: value?.isEmpty == true ? null : value,
        decoration: InputDecoration(
          labelText: label + (obrigatorio ? ' *' : ''),
          border: const OutlineInputBorder(),
        ),
        items: opcoes
            .map((o) => DropdownMenuItem(value: o, child: Text(o)))
            .toList(),
        onChanged: onChanged,
        validator: obrigatorio
            ? (v) => (v == null || v.isEmpty) ? 'Obrigatório' : null
            : null,
      ),
    );
  }

  Widget _dateField(
    String label,
    DateTime? value,
    void Function(DateTime?) onChanged, {
    bool obrigatorio = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: FormField<DateTime>(
        key: ValueKey('$label$value'),
        initialValue: value,
        validator: obrigatorio
            ? (d) => d == null ? 'Obrigatório' : null
            : null,
        builder: (state) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  state.value == null
                      ? label + (obrigatorio ? ' *' : '')
                      : '$label: ${state.value!.day.toString().padLeft(2, '0')}/${state.value!.month.toString().padLeft(2, '0')}/${state.value!.year}',
                ),
                trailing: const Icon(Icons.calendar_today),
                onTap: () async {
                  final d = await showDatePicker(
                    context: context,
                    initialDate: state.value ?? DateTime.now(),
                    firstDate: DateTime(2000),
                    lastDate: DateTime(2100),
                  );
                  if (d != null) {
                    onChanged(d);
                    state.didChange(d);
                  }
                },
              ),
              if (state.hasError)
                Padding(
                  padding: const EdgeInsets.only(left: 4, top: 4),
                  child: Text(
                    state.errorText!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                      fontSize: 12,
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../../modules/blocos_hospitalares/models/bloco_hospitalar_model.dart';
import '../../modules/blocos_hospitalares/repositories/bloco_hospitalar_repository.dart';
import '../../modules/salas_hospitalares/models/sala_hospitalar_model.dart';
import '../../modules/salas_hospitalares/repositories/sala_hospitalar_repository.dart';

/// Formulário para cadastrar ou editar sala hospitalar (vinculada a um bloco).
class SalaHospitalarFormScreen extends StatefulWidget {
  const SalaHospitalarFormScreen({
    super.key,
    this.sala,
    this.idBlocoPreSelecionado,
    this.onSalvo,
  });

  final SalaHospitalarModel? sala;
  final String? idBlocoPreSelecionado;
  final VoidCallback? onSalvo;

  @override
  State<SalaHospitalarFormScreen> createState() =>
      _SalaHospitalarFormScreenState();
}

class _SalaHospitalarFormScreenState extends State<SalaHospitalarFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _repoSala = SalaHospitalarRepository();
  final _repoBloco = BlocoHospitalarRepository();

  final _id = TextEditingController();
  final _nomeSala = TextEditingController();
  final _tipoRisco = TextEditingController();
  final _dependenciaDireta = TextEditingController();
  final _areaMinM2 = TextEditingController();
  final _gasesMedicinais = TextEditingController();
  final _exigenciaSanitaria = TextEditingController();
  final _fonteNormativa = TextEditingController();

  List<BlocoHospitalarModel> _blocos = [];
  String? _idBlocoSelecionado;
  bool _carregandoBlocos = true;
  bool _salvando = false;
  String? _erro;

  bool get _ehEdicao => widget.sala != null;

  @override
  void initState() {
    super.initState();
    if (widget.sala != null) {
      final s = widget.sala!;
      _id.text = s.id;
      _nomeSala.text = s.nomeSala;
      _tipoRisco.text = s.tipoRisco ?? '';
      _dependenciaDireta.text = s.dependenciaDireta ?? '';
      _areaMinM2.text = s.areaMinM2 ?? '';
      _gasesMedicinais.text = s.gasesMedicinais ?? '';
      _exigenciaSanitaria.text = s.exigenciaSanitaria ?? '';
      _fonteNormativa.text = s.fonteNormativa ?? '';
      _idBlocoSelecionado = s.idBloco;
    } else if (widget.idBlocoPreSelecionado != null) {
      _idBlocoSelecionado = widget.idBlocoPreSelecionado;
    }
    _carregarBlocos();
  }

  Future<void> _carregarBlocos() async {
    setState(() => _carregandoBlocos = true);
    try {
      final list = await _repoBloco.getAll();
      if (mounted) {
        setState(() {
          _blocos = list;
          _carregandoBlocos = false;
          if (_idBlocoSelecionado == null &&
              list.isNotEmpty &&
              widget.idBlocoPreSelecionado != null) {
            _idBlocoSelecionado = widget.idBlocoPreSelecionado;
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _erro = e.toString();
          _carregandoBlocos = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _id.dispose();
    _nomeSala.dispose();
    _tipoRisco.dispose();
    _dependenciaDireta.dispose();
    _areaMinM2.dispose();
    _gasesMedicinais.dispose();
    _exigenciaSanitaria.dispose();
    _fonteNormativa.dispose();
    super.dispose();
  }

  Future<void> _salvar() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final idBloco = _idBlocoSelecionado;
    if (idBloco == null || idBloco.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Selecione o bloco.')));
      return;
    }
    setState(() {
      _salvando = true;
      _erro = null;
    });
    try {
      final s = SalaHospitalarModel(
        id: _id.text.trim(),
        idBloco: idBloco,
        nomeSala: _nomeSala.text.trim(),
        tipoRisco:
            _tipoRisco.text.trim().isEmpty ? null : _tipoRisco.text.trim(),
        dependenciaDireta: _dependenciaDireta.text.trim().isEmpty
            ? null
            : _dependenciaDireta.text.trim(),
        areaMinM2:
            _areaMinM2.text.trim().isEmpty ? null : _areaMinM2.text.trim(),
        gasesMedicinais: _gasesMedicinais.text.trim().isEmpty
            ? null
            : _gasesMedicinais.text.trim(),
        exigenciaSanitaria: _exigenciaSanitaria.text.trim().isEmpty
            ? null
            : _exigenciaSanitaria.text.trim(),
        fonteNormativa: _fonteNormativa.text.trim().isEmpty
            ? null
            : _fonteNormativa.text.trim(),
      );
      if (_ehEdicao) {
        await _repoSala.update(s);
      } else {
        await _repoSala.insert(s);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content:
                Text(_ehEdicao ? 'Sala atualizada.' : 'Sala cadastrada.')));
        widget.onSalvo?.call();
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _salvando = false;
          _erro = e.toString();
        });
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Erro: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_ehEdicao ? 'Editar sala' : 'Cadastrar nova sala'),
      ),
      body: _carregandoBlocos
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_erro != null) ...[
                      Text(_erro!,
                          style: TextStyle(
                              color: Theme.of(context).colorScheme.error)),
                      const SizedBox(height: 16),
                    ],
                    DropdownButtonFormField<String>(
                      initialValue: _idBlocoSelecionado,
                      decoration: const InputDecoration(
                        labelText: 'Bloco *',
                        border: OutlineInputBorder(),
                      ),
                      items: _blocos
                          .map((b) => DropdownMenuItem(
                                value: b.id,
                                child: Text('${b.id} – ${b.nomeBloco}'),
                              ))
                          .toList(),
                      onChanged: _ehEdicao
                          ? null
                          : (v) => setState(() => _idBlocoSelecionado = v),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _id,
                      decoration: const InputDecoration(
                        labelText: 'Código da sala (ex.: S-ADM-03) *',
                        border: OutlineInputBorder(),
                        hintText: 'S-XXX-NN',
                      ),
                      readOnly: _ehEdicao,
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) return 'Obrigatório';
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _nomeSala,
                      decoration: const InputDecoration(
                        labelText: 'Nome da sala *',
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) return 'Obrigatório';
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _tipoRisco,
                      decoration: const InputDecoration(
                        labelText: 'Tipo de risco',
                        border: OutlineInputBorder(),
                        hintText: 'Ex.: Crítico, Semi-crítico, Não crítico',
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _dependenciaDireta,
                      decoration: const InputDecoration(
                        labelText: 'Dependência direta',
                        border: OutlineInputBorder(),
                        hintText: 'Ex.: Nenhuma, S-CIR-01, Antecâmara',
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _areaMinM2,
                      decoration: const InputDecoration(
                        labelText: 'Área mínima (m²)',
                        border: OutlineInputBorder(),
                        hintText: 'Ex.: 10.0, Varia, 6.0/leito',
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _gasesMedicinais,
                      decoration: const InputDecoration(
                        labelText: 'Gases medicinais',
                        border: OutlineInputBorder(),
                        hintText: 'Ex.: O2, Ar, Vácuo, Nenhum',
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _exigenciaSanitaria,
                      decoration: const InputDecoration(
                        labelText: 'Exigência sanitária',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _fonteNormativa,
                      decoration: const InputDecoration(
                        labelText: 'Fonte normativa',
                        border: OutlineInputBorder(),
                        hintText: 'Ex.: RDC 50/02',
                      ),
                    ),
                    const SizedBox(height: 32),
                    FilledButton.icon(
                      onPressed: _salvando ? null : _salvar,
                      icon: _salvando
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.save),
                      label: Text(_salvando ? 'Salvando...' : 'Salvar'),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

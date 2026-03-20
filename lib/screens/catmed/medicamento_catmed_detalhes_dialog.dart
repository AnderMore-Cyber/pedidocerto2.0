import 'package:flutter/material.dart';

import '../../modules/catmed/models/catmed_model.dart';
import '../../modules/catmed/models/catmed_opcao_model.dart';
import '../../modules/catmed/repositories/catmed_repository.dart';

/// Modal de detalhes do medicamento CATMED com edição das classificações externas.
class MedicamentoCatmedDetalhesDialog extends StatefulWidget {
  const MedicamentoCatmedDetalhesDialog({
    super.key,
    required this.medicamentoInicial,
    this.onMedicamentoAtualizado,
  });

  final CatmedModel medicamentoInicial;
  final void Function(CatmedModel atualizado)? onMedicamentoAtualizado;

  @override
  State<MedicamentoCatmedDetalhesDialog> createState() =>
      _MedicamentoCatmedDetalhesDialogState();
}

enum _CampoClassCatmed { conservacao, atencao, classe }

class _MedicamentoCatmedDetalhesDialogState
    extends State<MedicamentoCatmedDetalhesDialog> {
  final _repo = CatmedRepository();
  late CatmedModel _m;
  List<CatmedOpcaoModel> _opConservacao = [];
  List<CatmedOpcaoModel> _opAtencao = [];
  List<CatmedOpcaoModel> _opClasse = [];
  bool _carregandoOpcoes = true;
  bool _classificacoesOk = false;
  String? _erroOpcoes;
  bool _salvando = false;

  @override
  void initState() {
    super.initState();
    _m = widget.medicamentoInicial;
    _carregarOpcoes();
  }

  Future<void> _carregarOpcoes() async {
    setState(() {
      _carregandoOpcoes = true;
      _erroOpcoes = null;
    });
    try {
      final ok = await _repo.classificacoesExternasDisponivel();
      if (!ok) {
        if (mounted) {
          setState(() {
            _classificacoesOk = false;
            _carregandoOpcoes = false;
            _erroOpcoes =
                'Execute o script scripts/catmed_classificacoes_externas.sql no Supabase para habilitar classificações.';
          });
        }
        return;
      }
      final c = await _repo.listOpcoesConservacao();
      final a = await _repo.listOpcoesAtencaoEspecial();
      final cl = await _repo.listOpcoesClasseTerapeutica();
      final atualizado = await _repo.getMedicamentoPorCodigo(_m.codigoSiag);
      if (mounted) {
        setState(() {
          _classificacoesOk = true;
          _opConservacao = c;
          _opAtencao = a;
          _opClasse = cl;
          if (atualizado != null) _m = atualizado;
          _carregandoOpcoes = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _erroOpcoes = e.toString();
          _classificacoesOk = false;
          _carregandoOpcoes = false;
        });
      }
    }
  }

  Future<void> _aplicarClassificacao(
      _CampoClassCatmed campo, String? novoId) async {
    if (!_classificacoesOk) return;
    setState(() => _salvando = true);
    try {
      final conservacaoId =
          campo == _CampoClassCatmed.conservacao ? novoId : _m.conservacaoId;
      final atencaoEspecialId =
          campo == _CampoClassCatmed.atencao ? novoId : _m.atencaoEspecialId;
      final classeTerapeuticaId =
          campo == _CampoClassCatmed.classe ? novoId : _m.classeTerapeuticaId;
      await _repo.atualizarClassificacoesMedicamento(
        _m.codigoSiag,
        conservacaoId: conservacaoId,
        atencaoEspecialId: atencaoEspecialId,
        classeTerapeuticaId: classeTerapeuticaId,
      );
      final atualizado = await _repo.getMedicamentoPorCodigo(_m.codigoSiag);
      if (mounted && atualizado != null) {
        setState(() {
          _m = atualizado;
          _salvando = false;
        });
        widget.onMedicamentoAtualizado?.call(atualizado);
      } else if (mounted) {
        setState(() => _salvando = false);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _salvando = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Erro ao salvar: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _cadastrarOpcao({
    required String titulo,
    required Future<CatmedOpcaoModel> Function(String nome) inserir,
    required _CampoClassCatmed campoAlvo,
  }) async {
    final ctrl = TextEditingController();
    final nome = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(titulo),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Nome da opção',
            border: OutlineInputBorder(),
            hintText: 'Sem duplicar (mesmo texto em minúsculas)',
          ),
          onSubmitted: (_) => Navigator.pop(ctx, ctrl.text.trim()),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (nome == null || nome.isEmpty) return;
    try {
      final op = await inserir(nome);
      if (!mounted) return;
      await _aplicarClassificacao(campoAlvo, op.id);
      final c = await _repo.listOpcoesConservacao();
      final a = await _repo.listOpcoesAtencaoEspecial();
      final cl = await _repo.listOpcoesClasseTerapeutica();
      if (mounted) {
        setState(() {
          _opConservacao = c;
          _opAtencao = a;
          _opClasse = cl;
        });
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Opção registrada ou já existente — selecionada.'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Widget _infoRowCustom(String label, String value,
      {Color textColor = Colors.black87}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 150,
            child: Text(label,
                style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: Colors.blueGrey,
                    fontSize: 13)),
          ),
          Expanded(
            child:
                Text(value, style: TextStyle(color: textColor, fontSize: 13)),
          ),
        ],
      ),
    );
  }

  Widget _dropdownClassificacao({
    required String label,
    required _CampoClassCatmed campo,
    required String? valorId,
    required String? nomeAtual,
    required List<CatmedOpcaoModel> opcoes,
    required Future<CatmedOpcaoModel> Function(String nome) inserir,
    bool mostrarGelo = false,
  }) {
    final termolabil = mostrarGelo && catmedConservacaoEhTermolabil(nomeAtual);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        label,
                        style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            color: Colors.blueGrey,
                            fontSize: 13),
                      ),
                    ),
                    if (termolabil)
                      Tooltip(
                        message:
                            'Medicamento termolábil — requer cadeia de frio',
                        child: Icon(Icons.ac_unit,
                            color: Colors.lightBlue.shade700, size: 22),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        isExpanded: true,
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                          isDense: true,
                          contentPadding:
                              EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        ),
                        initialValue: valorId != null &&
                                opcoes.any((o) => o.id == valorId)
                            ? valorId
                            : null,
                        hint: const Text('Selecione…'),
                        items: [
                          const DropdownMenuItem<String>(
                            value: null,
                            child: Text('(Nenhum)',
                                style: TextStyle(fontStyle: FontStyle.italic)),
                          ),
                          ...opcoes.map(
                            (o) => DropdownMenuItem<String>(
                              value: o.id,
                              child:
                                  Text(o.nome, overflow: TextOverflow.ellipsis),
                            ),
                          ),
                        ],
                        onChanged: _salvando || !_classificacoesOk
                            ? null
                            : (v) => _aplicarClassificacao(campo, v),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: 'Cadastrar nova opção',
                      onPressed: _salvando || !_classificacoesOk
                          ? null
                          : () => _cadastrarOpcao(
                                titulo: 'Nova opção: $label',
                                inserir: inserir,
                                campoAlvo: campo,
                              ),
                      icon: const Icon(Icons.add_circle_outline),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final m = _m;
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      child: Container(
        width: 800,
        padding: const EdgeInsets.all(24),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const Icon(Icons.medication, color: Colors.teal),
                  const SizedBox(width: 8),
                  const Text('Detalhes do Medicamento',
                      style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.teal)),
                  const Spacer(),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(
                      color: m.status == 'ativo'
                          ? Colors.green.withValues(alpha: 0.2)
                          : Colors.red.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                          color:
                              m.status == 'ativo' ? Colors.green : Colors.red),
                    ),
                    child: Text(
                      m.status.toUpperCase(),
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: m.status == 'ativo'
                            ? Colors.green.shade800
                            : Colors.red.shade800,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              if (_salvando) const LinearProgressIndicator(minHeight: 2),
              const Divider(),
              Container(
                color: Colors.teal.withValues(alpha: 0.1),
                padding: const EdgeInsets.all(12),
                child: Text(
                  '${m.codigoSiag} - ${m.descritivoTecnico}',
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ),
              const SizedBox(height: 16),
              Container(
                decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey.shade300)),
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _infoRowCustom(
                        'Unidade de Fornecimento:', m.unidade ?? '-'),
                    _infoRowCustom('Embalagem:', m.embalagem ?? '-'),
                    _infoRowCustom('Tipo:', m.tipo ?? '-'),
                    _infoRowCustom('Exemplos Comerciais:', m.exemplos ?? '-'),
                    const Divider(),
                    _infoRowCustom('Classificação ATC:',
                        '${m.codigoAtc ?? ''} ${m.atc != null ? '- ${m.atc}' : ''}'),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Container(
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.teal.shade200),
                  color: Colors.teal.withValues(alpha: 0.04),
                ),
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.category_outlined,
                            color: Colors.teal.shade700, size: 20),
                        const SizedBox(width: 8),
                        Text(
                          'Classificações externas (cadastro local)',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.teal.shade800,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (_carregandoOpcoes)
                      const Padding(
                        padding: EdgeInsets.all(16),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (_erroOpcoes != null)
                      Text(_erroOpcoes!,
                          style: const TextStyle(
                              color: Colors.orange, fontSize: 12))
                    else ...[
                      _dropdownClassificacao(
                        label: 'Conservação ou armazenamento',
                        campo: _CampoClassCatmed.conservacao,
                        valorId: m.conservacaoId,
                        nomeAtual: m.conservacaoNome,
                        opcoes: _opConservacao,
                        mostrarGelo: true,
                        inserir: _repo.inserirOpcaoConservacao,
                      ),
                      _dropdownClassificacao(
                        label: 'Atenção especial',
                        campo: _CampoClassCatmed.atencao,
                        valorId: m.atencaoEspecialId,
                        nomeAtual: m.atencaoEspecialNome,
                        opcoes: _opAtencao,
                        inserir: _repo.inserirOpcaoAtencaoEspecial,
                      ),
                      _dropdownClassificacao(
                        label: 'Classe terapêutica',
                        campo: _CampoClassCatmed.classe,
                        valorId: m.classeTerapeuticaId,
                        nomeAtual: m.classeTerapeuticaNome,
                        opcoes: _opClasse,
                        inserir: _repo.inserirOpcaoClasseTerapeutica,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Container(
                decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey.shade300)),
                padding: const EdgeInsets.all(12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _infoRowCustom('CAP:', m.cap ?? '-',
                              textColor: Colors.teal),
                          _infoRowCustom('CB:', m.cb ?? '-',
                              textColor: Colors.teal),
                          _infoRowCustom('CE:', m.ce ?? '-',
                              textColor: Colors.teal),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _infoRowCustom('PE:', m.pe ?? '-',
                              textColor: Colors.teal),
                          _infoRowCustom('HOSP:', m.hosp ?? '-',
                              textColor: Colors.teal),
                          _infoRowCustom('EX:', m.ex ?? '-',
                              textColor: Colors.teal),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (m.obs != null && m.obs!.isNotEmpty) ...[
                const SizedBox(height: 16),
                Container(
                  decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey.shade300)),
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _infoRowCustom('Observações:', m.obs!),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

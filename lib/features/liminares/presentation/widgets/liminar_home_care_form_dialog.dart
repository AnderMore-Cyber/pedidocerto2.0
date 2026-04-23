import 'package:flutter/material.dart';

import '../../domain/liminar_home_care_form.dart';
import 'liminar_medicamento_busca_unificada_dialog.dart';

Future<LiminarHomeCareForm?> showLiminarHomeCareFormDialog(
  BuildContext context, {
  LiminarHomeCareForm? initial,
}) {
  return showDialog<LiminarHomeCareForm>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) {
      final w = (MediaQuery.sizeOf(ctx).width - 32).clamp(320.0, 720.0);
      final h = (MediaQuery.sizeOf(ctx).height * 0.92).clamp(400.0, 900.0);
      return Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        child: SizedBox(
          width: w,
          height: h,
          child: _LiminarHomeCareFormBody(initial: initial),
        ),
      );
    },
  );
}

class _LiminarHomeCareFormBody extends StatefulWidget {
  const _LiminarHomeCareFormBody({this.initial});

  final LiminarHomeCareForm? initial;

  @override
  State<_LiminarHomeCareFormBody> createState() =>
      _LiminarHomeCareFormBodyState();
}

class _LiminarHomeCareFormBodyState extends State<_LiminarHomeCareFormBody> {
  late LiminarHomeCareForm _base;

  late List<HomeCareEquipeLinha> _equipeLinhas;
  final _medNome = <TextEditingController>[];
  final _medFreqSel = <String?>[];
  final _medFonte = <String?>[];
  final _medCatmedSiag = <String?>[];
  final _medSigtapCo = <String?>[];
  final _nutEsp = <TextEditingController>[];
  final _nutVol = <TextEditingController>[];
  final _matQtd = <TextEditingController>[];
  final _eqModeloLivre = <TextEditingController>[];

  late List<String?> _nutDietaTipo;
  late List<bool> _eqInstalado;
  late List<bool> _eqCamaManual;
  late List<bool> _eqCamaEletrica;

  bool _chkProntuario = false;
  bool _chkResiduos = false;
  bool _chkRemocao = false;
  bool _chkSes = false;
  final _chkObs = TextEditingController();

  @override
  void initState() {
    super.initState();
    _base = widget.initial ?? LiminarHomeCareForm.padrao();
    _equipeLinhas = List<HomeCareEquipeLinha>.from(_base.equipe);
    for (final m in _base.medicamentos) {
      _medNome.add(TextEditingController(text: m.medicamento ?? ''));
      final f = m.posologiaFrequencia?.trim();
      _medFreqSel.add(f == null || f.isEmpty ? null : f);
      _medFonte.add(m.medicamentoFonte);
      _medCatmedSiag.add(m.catmedCodigoSiag);
      _medSigtapCo.add(m.sigtapCoProcedimento);
    }
    _nutDietaTipo = _base.nutricao.map(_valorInicialDietaTipo).toList();
    for (final n in _base.nutricao) {
      _nutEsp.add(TextEditingController(text: n.especificacaoMarca ?? ''));
      _nutVol.add(TextEditingController(text: n.volumeFrequencia ?? ''));
    }
    for (final _ in _base.materiais) {
      _matQtd.add(TextEditingController(text: _.qtdEstimadaMes ?? ''));
    }
    _eqInstalado = _base.equipamentos.map((e) => e.instalado).toList();
    _eqCamaManual = _base.equipamentos.map((e) => e.camaManual).toList();
    _eqCamaEletrica = _base.equipamentos.map((e) => e.camaEletrica).toList();
    for (final e in _base.equipamentos) {
      _eqModeloLivre.add(TextEditingController(text: e.modeloLivre ?? ''));
    }
    _chkProntuario = _base.checklist.prontuarioDisponivel;
    _chkResiduos = _base.checklist.residuosColetaAtiva;
    _chkRemocao = _base.checklist.remocao24hAmbulancia;
    _chkSes = _base.checklist.aprovacaoSesInstalacoes;
    _chkObs.text = _base.checklist.observacao ?? '';
  }

  @override
  void dispose() {
    for (var i = 0; i < _medNome.length; i++) {
      _medNome[i].dispose();
    }
    for (var i = 0; i < _nutEsp.length; i++) {
      _nutEsp[i].dispose();
      _nutVol[i].dispose();
    }
    for (final c in _matQtd) {
      c.dispose();
    }
    for (final c in _eqModeloLivre) {
      c.dispose();
    }
    _chkObs.dispose();
    super.dispose();
  }

  void _addEquipeLinha() {
    setState(() {
      _equipeLinhas.add(
        HomeCareEquipeLinha(
          cargo: HomeCareEquipeCatalogo.profissoes.first,
          frequenciaPrevista: HomeCareEquipeCatalogo.frequenciasPrevistas.first,
        ),
      );
    });
  }

  void _removeEquipeLinha(int i) {
    setState(() => _equipeLinhas.removeAt(i));
  }

  void _setEquipeCargo(int i, String? v) {
    if (v == null) return;
    setState(() {
      final o = _equipeLinhas[i];
      _equipeLinhas[i] = HomeCareEquipeLinha(
          cargo: v, frequenciaPrevista: o.frequenciaPrevista);
    });
  }

  void _setEquipeFrequencia(int i, String? v) {
    if (v == null) return;
    setState(() {
      final o = _equipeLinhas[i];
      _equipeLinhas[i] =
          HomeCareEquipeLinha(cargo: o.cargo, frequenciaPrevista: v);
    });
  }

  String _valorDropdownCargo(int i) {
    final linha = _equipeLinhas[i];
    final opts =
        HomeCareEquipeCatalogo.opcoesProfissaoComValorLegado(linha.cargo);
    if (linha.cargo.trim().isNotEmpty && opts.contains(linha.cargo)) {
      return linha.cargo;
    }
    return opts.first;
  }

  String _valorDropdownFrequencia(int i) {
    final linha = _equipeLinhas[i];
    final opts = HomeCareEquipeCatalogo.opcoesFrequenciaComValorLegado(
        linha.frequenciaPrevista);
    if (linha.frequenciaPrevista.trim().isNotEmpty &&
        opts.contains(linha.frequenciaPrevista)) {
      return linha.frequenciaPrevista;
    }
    return opts.first;
  }

  void _addMedicamentoLinha() {
    setState(() {
      _medNome.add(TextEditingController());
      _medFreqSel.add(null);
      _medFonte.add(null);
      _medCatmedSiag.add(null);
      _medSigtapCo.add(null);
    });
  }

  void _removeMedicamentoLinha(int i) {
    if (_medNome.length <= 1) return;
    setState(() {
      _medNome[i].dispose();
      _medNome.removeAt(i);
      _medFreqSel.removeAt(i);
      _medFonte.removeAt(i);
      _medCatmedSiag.removeAt(i);
      _medSigtapCo.removeAt(i);
    });
  }

  String? _valorPosologiaMedicamento(int i) {
    final v = _medFreqSel[i];
    final opts = HomeCareMedicamentoCatalogo.opcoesPosologiaComValorLegado(v);
    if (v == null) return null;
    return opts.contains(v) ? v : null;
  }

  void _setPosologiaMedicamento(int i, String? v) {
    setState(() => _medFreqSel[i] = v);
  }

  Future<void> _buscarMedicamentoHomeCare(int index) async {
    final pick = await showLiminarMedicamentoBuscaUnificadaDialog(context);
    if (!mounted || pick == null) return;
    setState(() {
      if (pick.catmed != null) {
        final m = pick.catmed!;
        final nome = (m.descritivoTecnico != null &&
                m.descritivoTecnico!.trim().isNotEmpty)
            ? m.descritivoTecnico!.trim()
            : (m.exemplos != null && m.exemplos!.trim().isNotEmpty
                ? m.exemplos!.trim()
                : m.codigoSiag.trim());
        _medNome[index].text = nome;
        _medFonte[index] = 'catmed';
        _medCatmedSiag[index] = m.codigoSiag;
        _medSigtapCo[index] = null;
      } else if (pick.sigtap != null) {
        final p = pick.sigtap!;
        _medNome[index].text = p.noProcedimento.trim();
        _medFonte[index] = 'sigtap';
        _medSigtapCo[index] = p.coProcedimento.trim();
        _medCatmedSiag[index] = null;
      } else if (pick.nomeCadastroManualNaoPadronizado != null &&
          pick.nomeCadastroManualNaoPadronizado!.trim().isNotEmpty) {
        _medNome[index].text = pick.nomeCadastroManualNaoPadronizado!.trim();
        _medFonte[index] = 'manual_nao_padronizado';
        _medCatmedSiag[index] = null;
        _medSigtapCo[index] = null;
      }
    });
  }

  void _limparMedicamentoHomeCare(int index) {
    setState(() {
      _medNome[index].clear();
      _medFonte[index] = null;
      _medCatmedSiag[index] = null;
      _medSigtapCo[index] = null;
    });
  }

  bool _medicamentoLinhaEhNaoPadronizado(int i) =>
      (_medFonte[i] ?? '') == 'manual_nao_padronizado';

  /// Garante valor alinhado a [opcoesTipo] (evita assert/travamento de Radio com JSON legado).
  static String? _normalizarDietaTipo(List<String> opcoes, String? salvo) {
    final raw = salvo?.trim();
    if (raw == null || raw.isEmpty || opcoes.isEmpty) return null;
    for (final o in opcoes) {
      if (o == raw) return o;
      if (o.toLowerCase() == raw.toLowerCase()) return o;
    }
    return null;
  }

  static String? _valorInicialDietaTipo(HomeCareNutricaoLinha n) =>
      _normalizarDietaTipo(n.opcoesTipo, n.dietaEnteralOuParenteral);

  LiminarHomeCareForm _montarFormulario() {
    final equipe = _equipeLinhas
        .where((e) =>
            e.cargo.trim().isNotEmpty && e.frequenciaPrevista.trim().isNotEmpty)
        .map((e) => HomeCareEquipeLinha(
            cargo: e.cargo.trim(),
            frequenciaPrevista: e.frequenciaPrevista.trim()))
        .toList();
    final meds = <HomeCareMedicamentoLinha>[];
    for (var i = 0; i < _medNome.length; i++) {
      final freqT = _medFreqSel[i]?.trim();
      meds.add(HomeCareMedicamentoLinha(
        medicamento:
            _medNome[i].text.trim().isEmpty ? null : _medNome[i].text.trim(),
        posologiaFrequencia: freqT == null || freqT.isEmpty ? null : freqT,
        medicamentoFonte: _medFonte[i],
        catmedCodigoSiag: _medCatmedSiag[i],
        sigtapCoProcedimento: _medSigtapCo[i],
      ));
    }
    final nut = <HomeCareNutricaoLinha>[];
    for (var i = 0; i < _base.nutricao.length; i++) {
      final n = _base.nutricao[i];
      nut.add(HomeCareNutricaoLinha(
        tipoItem: n.tipoItem,
        opcoesTipo: n.opcoesTipo,
        dietaEnteralOuParenteral: _nutDietaTipo[i],
        especificacaoMarca:
            _nutEsp[i].text.trim().isEmpty ? null : _nutEsp[i].text.trim(),
        volumeFrequencia:
            _nutVol[i].text.trim().isEmpty ? null : _nutVol[i].text.trim(),
      ));
    }
    final mat = <HomeCareMaterialLinha>[];
    for (var i = 0; i < _base.materiais.length; i++) {
      final m = _base.materiais[i];
      final q = _matQtd[i].text.trim();
      mat.add(HomeCareMaterialLinha(
        categoria: m.categoria,
        itensReferencia: m.itensReferencia,
        qtdEstimadaMes: q.isEmpty ? null : q,
      ));
    }
    final eq = <HomeCareEquipamentoLinha>[];
    for (var i = 0; i < _base.equipamentos.length; i++) {
      final e = _base.equipamentos[i];
      final ml = _eqModeloLivre[i].text.trim();
      eq.add(HomeCareEquipamentoLinha(
        equipamento: e.equipamento,
        modeloReferencia: e.modeloReferencia,
        permiteTipoCama: e.permiteTipoCama,
        camaManual: e.permiteTipoCama ? _eqCamaManual[i] : false,
        camaEletrica: e.permiteTipoCama ? _eqCamaEletrica[i] : false,
        modeloLivre: ml.isEmpty ? null : ml,
        instalado: _eqInstalado[i],
      ));
    }
    final chk = HomeCareChecklist(
      prontuarioDisponivel: _chkProntuario,
      residuosColetaAtiva: _chkResiduos,
      remocao24hAmbulancia: _chkRemocao,
      aprovacaoSesInstalacoes: _chkSes,
      observacao: _chkObs.text.trim().isEmpty ? null : _chkObs.text.trim(),
    );
    return LiminarHomeCareForm(
      equipe: equipe,
      medicamentos: meds,
      nutricao: nut,
      materiais: mat,
      equipamentos: eq,
      checklist: chk,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 0),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Home Care — formulário',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context)),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            'Preencha os blocos. Os dados serão exibidos como um item em «Itens solicitados».',
            style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: Scrollbar(
            thumbVisibility: true,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              children: [
                _secao(context, '2. Cronograma da Equipe Multidisciplinar',
                    _buildEquipe()),
                _secao(context, '3. Plano de Medicamentos (Prescrição Médica)',
                    _buildMedicamentos()),
                _secao(context, '4. Nutrição e Dietas (Enteral / Parenteral)',
                    _buildNutricao()),
                _secao(context, '5. Materiais e Insumos Hospitalares',
                    _buildMateriais()),
                _secao(context, '6. Equipamentos e Mobiliários',
                    _buildEquipamentos()),
                _secao(context, '7. Requisitos Operacionais (Checklist)',
                    _buildChecklist()),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancelar')),
              const Spacer(),
              FilledButton(
                onPressed: () => Navigator.pop(context, _montarFormulario()),
                child: const Text('Incluir na solicitação'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _secao(BuildContext context, String titulo, Widget child) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(titulo,
                style:
                    const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
            const SizedBox(height: 10),
            child,
          ],
        ),
      ),
    );
  }

  Widget _buildEquipe() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Inclua apenas os profissionais necessários. Profissão e frequência vêm de listas padronizadas.',
          style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
        ),
        const SizedBox(height: 8),
        if (_equipeLinhas.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'Nenhum profissional na equipe. Toque em «Adicionar profissional».',
              style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
            ),
          ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: _addEquipeLinha,
            icon: const Icon(Icons.person_add_alt_1_outlined, size: 18),
            label: const Text('Adicionar profissional'),
          ),
        ),
        if (_equipeLinhas.isNotEmpty)
          Table(
            border: TableBorder.all(color: Colors.grey.shade400),
            columnWidths: const {
              0: FlexColumnWidth(1.15),
              1: FlexColumnWidth(1.25),
              2: FixedColumnWidth(44),
            },
            children: [
              TableRow(
                decoration: BoxDecoration(color: Colors.grey.shade200),
                children: [
                  _cellPad(const Text('Profissional',
                      style: TextStyle(fontWeight: FontWeight.w700))),
                  _cellPad(const Text('Frequência prevista',
                      style: TextStyle(fontWeight: FontWeight.w700))),
                  _cellPad(const SizedBox.shrink()),
                ],
              ),
              for (var i = 0; i < _equipeLinhas.length; i++)
                TableRow(
                  children: [
                    _cellPad(
                      DropdownButtonFormField<String>(
                        isDense: true,
                        isExpanded: true,
                        initialValue: _valorDropdownCargo(i),
                        items: [
                          for (final p in HomeCareEquipeCatalogo
                              .opcoesProfissaoComValorLegado(
                                  _equipeLinhas[i].cargo))
                            DropdownMenuItem(
                                value: p,
                                child:
                                    Text(p, overflow: TextOverflow.ellipsis)),
                        ],
                        onChanged: (v) => _setEquipeCargo(i, v),
                        decoration: const InputDecoration(
                          isDense: true,
                          border: OutlineInputBorder(),
                          contentPadding:
                              EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                        ),
                      ),
                    ),
                    _cellPad(
                      DropdownButtonFormField<String>(
                        isDense: true,
                        isExpanded: true,
                        initialValue: _valorDropdownFrequencia(i),
                        items: [
                          for (final f in HomeCareEquipeCatalogo
                              .opcoesFrequenciaComValorLegado(
                                  _equipeLinhas[i].frequenciaPrevista))
                            DropdownMenuItem(
                                value: f,
                                child:
                                    Text(f, overflow: TextOverflow.ellipsis)),
                        ],
                        onChanged: (v) => _setEquipeFrequencia(i, v),
                        decoration: const InputDecoration(
                          isDense: true,
                          border: OutlineInputBorder(),
                          contentPadding:
                              EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                        ),
                      ),
                    ),
                    _cellPad(
                      IconButton(
                        onPressed: () => _removeEquipeLinha(i),
                        icon: const Icon(Icons.remove_circle_outline, size: 22),
                        tooltip: 'Remover',
                        padding: EdgeInsets.zero,
                        constraints:
                            const BoxConstraints(minWidth: 36, minHeight: 36),
                      ),
                    ),
                  ],
                ),
            ],
          ),
      ],
    );
  }

  Widget _cellPad(Widget w) =>
      Padding(padding: const EdgeInsets.all(6), child: w);

  Widget _buildMedicamentos() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Medicamento: somente por busca CATMED ou SIGTAP (grupo 06). Frequência: lista padronizada.',
          style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: _addMedicamentoLinha,
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Linha de medicamento'),
          ),
        ),
        for (var i = 0; i < _medNome.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () => _buscarMedicamentoHomeCare(i),
                          borderRadius: BorderRadius.circular(4),
                          child: InputDecorator(
                            decoration: InputDecoration(
                              labelText: 'Medicamento (CATMED / SIGTAP)',
                              border: const OutlineInputBorder(),
                              isDense: true,
                              suffixIcon: _medNome[i].text.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(Icons.clear, size: 20),
                                      tooltip: 'Limpar medicamento',
                                      onPressed: () =>
                                          _limparMedicamentoHomeCare(i),
                                    )
                                  : IconButton(
                                      icon: const Icon(Icons.search, size: 20),
                                      tooltip: 'Buscar',
                                      onPressed: () =>
                                          _buscarMedicamentoHomeCare(i),
                                    ),
                            ),
                            child: Text(
                              _medNome[i].text.isEmpty
                                  ? 'Toque para buscar…'
                                  : _medNome[i].text,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: _medNome[i].text.isEmpty
                                    ? Colors.grey.shade600
                                    : null,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (_medicamentoLinhaEhNaoPadronizado(i)) ...[
                        const SizedBox(height: 6),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.orange.shade50,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: Colors.orange.shade200),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(Icons.warning_amber_rounded,
                                  size: 18, color: Colors.orange.shade900),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Não padronizado — item fora do CATMED/SIGTAP; requer atenção de técnico da área.',
                                  style: TextStyle(
                                      fontSize: 11,
                                      height: 1.3,
                                      color: Colors.orange.shade900),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ] else if ((_medFonte[i] ?? '').isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          _medFonte[i] == 'catmed'
                              ? 'CATMED · SIAG ${_medCatmedSiag[i] ?? ''}'
                              : 'SIGTAP · ${_medSigtapCo[i] ?? ''}',
                          style: TextStyle(
                              fontSize: 11, color: Colors.grey.shade700),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: DropdownButtonFormField<String?>(
                    isDense: true,
                    isExpanded: true,
                    initialValue: _valorPosologiaMedicamento(i),
                    items: [
                      for (final op in HomeCareMedicamentoCatalogo
                          .opcoesPosologiaComValorLegado(_medFreqSel[i]))
                        DropdownMenuItem<String?>(
                          value: op,
                          child: Text(
                            op ?? 'Frequência / posologia…',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (v) => _setPosologiaMedicamento(i, v),
                    decoration: const InputDecoration(
                      labelText: 'Frequência / posologia',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                if (_medNome.length > 1)
                  IconButton(
                    onPressed: () => _removeMedicamentoLinha(i),
                    icon: const Icon(Icons.remove_circle_outline),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildNutricao() {
    return Column(
      children: [
        for (var i = 0; i < _base.nutricao.length; i++) ...[
          Align(
            alignment: Alignment.centerLeft,
            child: Text(_base.nutricao[i].tipoItem,
                style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
          if (_base.nutricao[i].opcoesTipo.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  for (final op in _base.nutricao[i].opcoesTipo)
                    ChoiceChip(
                      label: Text(op),
                      selected: _nutDietaTipo[i] == op,
                      onSelected: (sel) {
                        setState(() {
                          if (sel) {
                            _nutDietaTipo[i] = op;
                          } else if (_nutDietaTipo[i] == op) {
                            _nutDietaTipo[i] = null;
                          }
                        });
                      },
                    ),
                ],
              ),
            ),
          TextField(
            controller: _nutEsp[i],
            decoration: const InputDecoration(
                labelText: 'Especificação / marca',
                border: OutlineInputBorder(),
                isDense: true),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _nutVol[i],
            decoration: const InputDecoration(
                labelText: 'Volume e frequência',
                border: OutlineInputBorder(),
                isDense: true),
          ),
          const Divider(height: 20),
        ],
      ],
    );
  }

  Widget _buildMateriais() {
    return Table(
      border: TableBorder.all(color: Colors.grey.shade400),
      columnWidths: const {
        0: FlexColumnWidth(1),
        1: FlexColumnWidth(2),
        2: FlexColumnWidth(0.8),
      },
      children: [
        TableRow(
          decoration: BoxDecoration(color: Colors.grey.shade200),
          children: [
            _cellPad(const Text('Categoria',
                style: TextStyle(fontWeight: FontWeight.w700))),
            _cellPad(const Text('Itens necessários (referência)',
                style: TextStyle(fontWeight: FontWeight.w700))),
            _cellPad(const Text('Qtd. mês',
                style: TextStyle(fontWeight: FontWeight.w700))),
          ],
        ),
        for (var i = 0; i < _base.materiais.length; i++)
          TableRow(
            children: [
              _cellPad(Text(_base.materiais[i].categoria)),
              _cellPad(Text(_base.materiais[i].itensReferencia,
                  style: const TextStyle(fontSize: 12))),
              _cellPad(TextField(
                controller: _matQtd[i],
                decoration: const InputDecoration(
                    isDense: true, border: OutlineInputBorder()),
                keyboardType: TextInputType.text,
              )),
            ],
          ),
      ],
    );
  }

  Widget _buildEquipamentos() {
    return Column(
      children: [
        for (var i = 0; i < _base.equipamentos.length; i++) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_base.equipamentos[i].equipamento,
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    Text(
                      _base.equipamentos[i].modeloReferencia,
                      style:
                          TextStyle(fontSize: 12, color: Colors.grey.shade700),
                    ),
                    if (_base.equipamentos[i].permiteTipoCama) ...[
                      Row(
                        children: [
                          Checkbox(
                            value: _eqCamaManual[i],
                            onChanged: (v) => setState(() {
                              _eqCamaManual[i] = v ?? false;
                              if (_eqCamaManual[i]) _eqCamaEletrica[i] = false;
                            }),
                          ),
                          const Text('Manual'),
                          Checkbox(
                            value: _eqCamaEletrica[i],
                            onChanged: (v) => setState(() {
                              _eqCamaEletrica[i] = v ?? false;
                              if (_eqCamaEletrica[i]) _eqCamaManual[i] = false;
                            }),
                          ),
                          const Text('Elétrica'),
                        ],
                      ),
                    ],
                    TextField(
                      controller: _eqModeloLivre[i],
                      decoration: const InputDecoration(
                        labelText: 'Modelo / observação',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ],
                ),
              ),
              CheckboxListTile(
                value: _eqInstalado[i],
                onChanged: (v) => setState(() => _eqInstalado[i] = v ?? false),
                title: const Text('Instalado'),
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
              ),
            ],
          ),
          const Divider(),
        ],
      ],
    );
  }

  Widget _buildChecklist() {
    return Column(
      children: [
        CheckboxListTile(
          value: _chkProntuario,
          onChanged: (v) => setState(() => _chkProntuario = v ?? false),
          title: const Text('Prontuário (RDC 11): disponível na residência'),
          controlAffinity: ListTileControlAffinity.leading,
        ),
        CheckboxListTile(
          value: _chkResiduos,
          onChanged: (v) => setState(() => _chkResiduos = v ?? false),
          title: const Text('Resíduos: coleta programada ativa'),
          controlAffinity: ListTileControlAffinity.leading,
        ),
        CheckboxListTile(
          value: _chkRemocao,
          onChanged: (v) => setState(() => _chkRemocao = v ?? false),
          title: const Text('Remoção 24h: ambulância em retaguarda'),
          controlAffinity: ListTileControlAffinity.leading,
        ),
        CheckboxListTile(
          value: _chkSes,
          onChanged: (v) => setState(() => _chkSes = v ?? false),
          title: const Text('Aprovação SES: instalações aprovadas'),
          controlAffinity: ListTileControlAffinity.leading,
        ),
        TextField(
          controller: _chkObs,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'Observações do checklist',
            border: OutlineInputBorder(),
          ),
        ),
      ],
    );
  }
}

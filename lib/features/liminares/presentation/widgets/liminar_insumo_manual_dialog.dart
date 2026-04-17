import 'package:flutter/material.dart';

import '../../data/liminar_insumo_descricoes_prefs.dart';
import '../../data/liminares_repository.dart';
import '../../domain/liminar_atendimento_item.dart';
import '../pages/sis_liminar_insumo_padronizacao_page.dart';

/// Cadastro manual de insumo com sugestões a partir do histórico local (sem API).
Future<LiminarAtendimentoItem?> showLiminarInsumoManualDialog(
  BuildContext context, {
  List<String>? descricoesNestaLiminar,
  LiminaresRepository? repoParaPadronizacao,
}) {
  return showDialog<LiminarAtendimentoItem>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) {
      final w = (MediaQuery.sizeOf(ctx).width - 32).clamp(280.0, 520.0);
      return Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        child: SizedBox(
          width: w,
          child: _LiminarInsumoManualBody(
            descricoesNestaLiminar: descricoesNestaLiminar ?? const [],
            repoParaPadronizacao: repoParaPadronizacao,
          ),
        ),
      );
    },
  );
}

class _LiminarInsumoManualBody extends StatefulWidget {
  const _LiminarInsumoManualBody({
    required this.descricoesNestaLiminar,
    this.repoParaPadronizacao,
  });

  final List<String> descricoesNestaLiminar;
  final LiminaresRepository? repoParaPadronizacao;

  @override
  State<_LiminarInsumoManualBody> createState() => _LiminarInsumoManualBodyState();
}

class _LiminarInsumoManualBodyState extends State<_LiminarInsumoManualBody> {
  final _focus = FocusNode();
  final _controller = TextEditingController();
  List<String> _todas = [];
  bool _carregando = true;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    final prefs = await LiminarInsumoDescricoesPrefs.carregar();
    if (!mounted) return;
    setState(() {
      _todas = LiminarInsumoDescricoesPrefs.mesclarMRU(prefs, widget.descricoesNestaLiminar);
      _carregando = false;
    });
    _focus.requestFocus();
  }

  @override
  void dispose() {
    _focus.dispose();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _confirmar() async {
    final t = _controller.text.trim();
    if (t.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Informe a descrição do insumo.')),
      );
      return;
    }
    await LiminarInsumoDescricoesPrefs.registrar(t);
    if (!mounted) return;
    Navigator.pop(
      context,
      LiminarAtendimentoItem.insumoCatmat(
        codigoItem: '',
        descricaoItem: t,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
          child: Row(
            children: [
              const Icon(Icons.inventory_2_outlined, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Insumo — cadastro manual',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              IconButton(
                tooltip: 'Fechar',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Text(
            'Digite a descrição completa (ex.: «Fralda tamanho M»). Nas próximas vezes, ao digitar «Fralda», '
            'o sistema sugere textos já usados; se não houver sugestão, confirme o texto novo normalmente.',
            style: TextStyle(fontSize: 12, height: 1.35, color: Colors.grey.shade800),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: _carregando
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(child: CircularProgressIndicator()),
                )
              : RawAutocomplete<String>(
                  focusNode: _focus,
                  textEditingController: _controller,
                  displayStringForOption: (s) => s,
                  optionsBuilder: (value) {
                    return LiminarInsumoDescricoesPrefs.sugerir(value.text, _todas);
                  },
                  optionsViewBuilder: (context, onSelected, options) {
                    return Align(
                      alignment: Alignment.topLeft,
                      child: Material(
                        elevation: 4,
                        borderRadius: BorderRadius.circular(8),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxHeight: 220, minWidth: 280),
                          child: ListView.builder(
                            padding: EdgeInsets.zero,
                            shrinkWrap: true,
                            itemCount: options.length,
                            itemBuilder: (ctx, i) {
                              final opt = options.elementAt(i);
                              return ListTile(
                                dense: true,
                                title: Text(opt, maxLines: 2, overflow: TextOverflow.ellipsis),
                                onTap: () => onSelected(opt),
                              );
                            },
                          ),
                        ),
                      ),
                    );
                  },
                  fieldViewBuilder: (context, controller, focusNode, onFieldSubmitted) {
                    return TextField(
                      controller: controller,
                      focusNode: focusNode,
                      decoration: const InputDecoration(
                        labelText: 'Descrição do insumo *',
                        hintText: 'Ex.: Fralda tamanho M',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      textCapitalization: TextCapitalization.sentences,
                      maxLines: 2,
                      onSubmitted: (_) => onFieldSubmitted(),
                    );
                  },
                  onSelected: (s) {
                    _controller.text = s;
                    _controller.selection = TextSelection.collapsed(offset: s.length);
                  },
                ),
        ),
        if (widget.repoParaPadronizacao != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _carregando
                    ? null
                    : () async {
                        final r = widget.repoParaPadronizacao!;
                        await Navigator.of(context).push<void>(
                          MaterialPageRoute<void>(
                            builder: (ctx) => SisLiminarInsumoPadronizacaoPage(repo: r),
                          ),
                        );
                        if (context.mounted) await _carregar();
                      },
                icon: const Icon(Icons.fact_check_outlined, size: 20),
                label: const Text('Padronizar textos em outras liminares…'),
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
              const SizedBox(width: 8),
              FilledButton(onPressed: _carregando ? null : _confirmar, child: const Text('Adicionar')),
            ],
          ),
        ),
      ],
    );
  }
}

import 'dart:async';
import 'package:flutter/material.dart';
import '../../modules/catmed/models/catmed_model.dart';
import '../../modules/catmed/repositories/catmed_repository.dart';
import '../../widgets/constrained_content.dart';
import 'importar_catmed_screen.dart';
import 'medicamento_catmed_detalhes_dialog.dart';

class CatmedScreen extends StatefulWidget {
  final bool isSelecting;
  final VoidCallback? onBack;
  const CatmedScreen({super.key, this.isSelecting = false, this.onBack});

  @override
  State<CatmedScreen> createState() => _CatmedScreenState();
}

class _CatmedScreenState extends State<CatmedScreen> {
  final _repository = CatmedRepository();
  final _buscaController = TextEditingController();

  final List<CatmedModel> _medicamentos = [];
  bool _carregando = false;
  String? _erro;

  // Filtros
  String _statusSelecionado = 'Ativo';
  final List<String> _opcoesStatus = ['Ativo', 'Inativo', 'Todos'];

  // Paginação
  int _offset = 0;
  static const int _limite = 50;
  bool _temMais = true;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  void _resetarPaginacaoEBuscar() {
    _offset = 0;
    _medicamentos.clear();
    _temMais = true;
    _carregar();
  }

  void _onSearchChanged(String query) {
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      _resetarPaginacaoEBuscar();
    });
  }

  @override
  void dispose() {
    _buscaController.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _carregar({bool loadMore = false}) async {
    if (_carregando || !_temMais) return;

    setState(() {
      _carregando = true;
      _erro = null;
    });

    try {
      final novos = await _repository.getMedicamentos(
        termoBusca: _buscaController.text,
        statusFiltro: _statusSelecionado,
        limite: _limite,
        offset: _offset,
      );

      if (mounted) {
        setState(() {
          if (novos.length < _limite) {
            _temMais = false;
          }
          _medicamentos.addAll(novos);
          _offset += novos.length;
          _carregando = false;
        });
      }
    } catch (e, st) {
      if (mounted) {
        setState(() {
          _erro = '$e\n$st';
          _carregando = false;
        });
      }
    }
  }

  void _mostrarDetalhes(CatmedModel m) {
    showDialog(
      context: context,
      builder: (context) => MedicamentoCatmedDetalhesDialog(
        medicamentoInicial: m,
        onMedicamentoAtualizado: (atual) {
          final i = _medicamentos.indexWhere((x) => x.codigoSiag == atual.codigoSiag);
          if (i >= 0 && mounted) {
            setState(() => _medicamentos[i] = atual);
          }
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: widget.onBack != null
            ? IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: widget.onBack,
              )
            : null,
        title: const Text('Medicamentos (CATMED)'),
        actions: [
          IconButton(
            icon: const Icon(Icons.upload_file),
            tooltip: 'Importar CATMED',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => const ImportarCatmedScreen(),
                ),
              ).then((_) => _carregar());
            },
          ),
        ],
      ),
      body: ConstrainedContent(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Filtros e Pesquisa',
                        style: TextStyle(fontWeight: FontWeight.bold, color: Colors.teal),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: TextField(
                              controller: _buscaController,
                              decoration: const InputDecoration(
                                labelText: 'Código SIAG, Descrição ou Exemplos',
                                prefixIcon: Icon(Icons.search),
                                border: OutlineInputBorder(),
                              ),
                              onChanged: _onSearchChanged,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            flex: 1,
                            child: DropdownButtonFormField<String>(
                              isExpanded: true,
                              decoration: const InputDecoration(labelText: 'Status', border: OutlineInputBorder()),
                              initialValue: _statusSelecionado,
                              items: _opcoesStatus.map((s) {
                                return DropdownMenuItem<String>(
                                  value: s,
                                  child: Text(s),
                                );
                              }).toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() => _statusSelecionado = val);
                                  _resetarPaginacaoEBuscar();
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (_erro != null)
                Container(
                  padding: const EdgeInsets.all(16),
                  color: Colors.red.withValues(alpha: 0.1),
                  child: Text('Erro: $_erro',
                      style: const TextStyle(color: Colors.red)),
                )
              else if (_medicamentos.isEmpty && !_carregando)
                const Expanded(
                  child: Center(
                    child: Text('Nenhum medicamento encontrado.'),
                  ),
                )
              else
                Expanded(
                  child: Card(
                    child: NotificationListener<ScrollNotification>(
                      onNotification: (ScrollNotification scrollInfo) {
                        if (!_carregando &&
                            _temMais &&
                            scrollInfo.metrics.pixels >=
                                scrollInfo.metrics.maxScrollExtent - 200) {
                          _carregar(loadMore: true);
                        }
                        return false;
                      },
                      child: ListView.separated(
                        itemCount: _medicamentos.length + (_carregando ? 1 : 0),
                        separatorBuilder: (context, index) =>
                            const Divider(height: 1),
                        itemBuilder: (context, index) {
                          if (index == _medicamentos.length) {
                            return const Padding(
                              padding: EdgeInsets.all(16.0),
                              child: Center(child: CircularProgressIndicator()),
                            );
                          }

                          final m = _medicamentos[index];
                          return ListTile(
                            leading: Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: m.status == 'ativo' ? Colors.green : Colors.red,
                              ),
                            ),
                            title: Text(m.descritivoTecnico ?? 'Sem descrição', style: const TextStyle(fontWeight: FontWeight.w600)),
                            subtitle: Text('Código SIAG: ${m.codigoSiag} | Unidade: ${m.unidade ?? '-'}'),
                            trailing: IconButton(
                              icon: const Icon(Icons.info_outline),
                              tooltip: 'Ver Detalhes',
                              onPressed: () => _mostrarDetalhes(m),
                            ),
                            onTap: () {
                              if (widget.isSelecting) {
                                Navigator.pop(context, m);
                              } else {
                                _mostrarDetalhes(m);
                              }
                            },
                          );
                        },
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

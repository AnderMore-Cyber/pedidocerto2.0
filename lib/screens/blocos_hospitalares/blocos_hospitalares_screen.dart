import 'package:flutter/material.dart';

import '../../modules/blocos_hospitalares/models/bloco_hospitalar_model.dart';
import '../../modules/blocos_hospitalares/repositories/bloco_hospitalar_repository.dart';
import '../../modules/salas_hospitalares/models/sala_hospitalar_model.dart';
import '../../modules/salas_hospitalares/repositories/sala_hospitalar_repository.dart';
import 'sala_hospitalar_form_screen.dart';
import 'sala_padrao_equipamentos_screen.dart';

/// Lista o cadastro mestre de blocos hospitalares e salas por bloco (consulta e cadastro de salas).
class BlocosHospitalaresScreen extends StatefulWidget {
  const BlocosHospitalaresScreen({super.key, this.onBack});
  final VoidCallback? onBack;

  @override
  State<BlocosHospitalaresScreen> createState() =>
      _BlocosHospitalaresScreenState();
}

class _BlocosHospitalaresScreenState extends State<BlocosHospitalaresScreen> {
  final _repo = BlocoHospitalarRepository();
  List<BlocoHospitalarModel> _lista = [];
  bool _carregando = true;
  String? _erro;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      final list = await _repo.getAll();
      if (mounted) {
        setState(() {
          _lista = list;
          _carregando = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _erro = e.toString();
          _carregando = false;
        });
      }
    }
  }

  void _mostrarDetalhe(BlocoHospitalarModel b) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.65,
        minChildSize: 0.3,
        maxChildSize: 0.95,
        expand: false,
        builder: (context, scrollController) => _DetalheBlocoContent(
          bloco: b,
          scrollController: scrollController,
        ),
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
        title: const Text('Blocos Hospitalares'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _carregando ? null : _carregar,
          ),
        ],
      ),
      body: _carregando
          ? const Center(child: CircularProgressIndicator())
          : _erro != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.error_outline,
                            size: 48,
                            color: Theme.of(context).colorScheme.error),
                        const SizedBox(height: 16),
                        Text(_erro!, textAlign: TextAlign.center),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: _carregar,
                          icon: const Icon(Icons.refresh),
                          label: const Text('Tentar novamente'),
                        ),
                      ],
                    ),
                  ),
                )
              : _lista.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.domain,
                              size: 64,
                              color: Theme.of(context)
                                  .colorScheme
                                  .outline
                                  .withValues(alpha: 0.7),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Nenhum bloco carregado',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'Execute no Supabase os scripts da pasta docs: criar tabela e inserir blocos.',
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 24),
                            FilledButton.icon(
                              onPressed: _carregar,
                              icon: const Icon(Icons.refresh),
                              label: const Text('Recarregar'),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: _lista.length,
                      itemBuilder: (context, index) {
                        final b = _lista[index];
                        return Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            title: Text(
                              b.nomeBloco,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w600),
                            ),
                            subtitle: Text(
                              [
                                if (b.classificacao != null) b.classificacao!,
                                if (b.tipoRisco != null) b.tipoRisco!,
                              ].join(' · '),
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => _mostrarDetalhe(b),
                          ),
                        );
                      },
                    ),
    );
  }
}

/// Conteúdo do bottom sheet: dados do bloco + listagem de salas + botão cadastrar sala.
class _DetalheBlocoContent extends StatefulWidget {
  const _DetalheBlocoContent({
    required this.bloco,
    required this.scrollController,
  });

  final BlocoHospitalarModel bloco;
  final ScrollController scrollController;

  @override
  State<_DetalheBlocoContent> createState() => _DetalheBlocoContentState();
}

class _DetalheBlocoContentState extends State<_DetalheBlocoContent> {
  final _repoSalas = SalaHospitalarRepository();
  List<SalaHospitalarModel> _salas = [];
  bool _carregandoSalas = true;

  @override
  void initState() {
    super.initState();
    _carregarSalas();
  }

  Future<void> _carregarSalas() async {
    setState(() => _carregandoSalas = true);
    try {
      final list = await _repoSalas.getByBlocoId(widget.bloco.id);
      if (mounted) setState(() {
        _salas = list;
        _carregandoSalas = false;
      });
    } catch (_) {
      if (mounted) setState(() => _carregandoSalas = false);
    }
  }

  Future<void> _abrirFormNovaSala() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) => SalaHospitalarFormScreen(
          idBlocoPreSelecionado: widget.bloco.id,
          onSalvo: () => _carregarSalas(),
        ),
      ),
    );
    if (mounted) _carregarSalas();
  }

  Future<void> _abrirFormEditarSala(SalaHospitalarModel s) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) => SalaHospitalarFormScreen(
          sala: s,
          onSalvo: () => _carregarSalas(),
        ),
      ),
    );
    if (mounted) _carregarSalas();
  }

  void _abrirPadronizarEquipamentos(SalaHospitalarModel s) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) => SalaPadraoEquipamentosScreen(
          sala: s,
          onAlterado: () {},
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.bloco;
    return SingleChildScrollView(
      controller: widget.scrollController,
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            b.nomeBloco,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 4),
          Text(
            b.id,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.outline,
                ),
          ),
          const SizedBox(height: 20),
          _LinhaDetalhe(label: 'Classificação', value: b.classificacao),
          _LinhaDetalhe(label: 'Tipo de risco', value: b.tipoRisco),
          _LinhaDetalhe(label: 'Complexidade', value: b.complexidade),
          _LinhaDetalhe(label: 'Porte sugerido', value: b.porteSugerido),
          _LinhaDetalhe(label: 'Qde. leitos mín.', value: b.qdeLeitosMin),
          _LinhaDetalhe(label: 'Blocos dependentes', value: b.blocosDependentes),
          _LinhaDetalhe(label: 'Acesso restrito', value: b.acessoRestrito),
          _LinhaDetalhe(label: 'Climatização especial', value: b.climatizacaoEspecial),
          _LinhaDetalhe(label: 'Gases medicinais', value: b.gasesMedicinais),
          _LinhaDetalhe(label: 'Fonte normativa', value: b.fonteNormativa),
          if (b.descricaoTecnica != null && b.descricaoTecnica!.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              'Descrição técnica',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: Theme.of(context).colorScheme.outline,
                  ),
            ),
            const SizedBox(height: 4),
            Text(b.descricaoTecnica!),
          ],
          if (b.motivoInclusao != null && b.motivoInclusao!.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              'Motivo de inclusão',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: Theme.of(context).colorScheme.outline,
                  ),
            ),
            const SizedBox(height: 4),
            Text(b.motivoInclusao!),
          ],
          if (b.especialidadesIndicadas != null && b.especialidadesIndicadas!.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              'Especialidades indicadas',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: Theme.of(context).colorScheme.outline,
                  ),
            ),
            const SizedBox(height: 4),
            Text(b.especialidadesIndicadas!),
          ],
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Salas deste bloco',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
              ),
              TextButton.icon(
                onPressed: _abrirFormNovaSala,
                icon: const Icon(Icons.add, size: 20),
                label: const Text('Cadastrar nova sala'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (_carregandoSalas)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_salas.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(
                'Nenhuma sala cadastrada. Use "Cadastrar nova sala" para adicionar.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.outline,
                    ),
              ),
            )
          else
            ..._salas.map((s) => Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    title: Text(s.nomeSala, style: const TextStyle(fontWeight: FontWeight.w500)),
                    subtitle: Text(
                      [s.tipoRisco, s.areaMinM2, s.gasesMedicinais]
                          .whereType<String>()
                          .where((e) => e.isNotEmpty)
                          .join(' · '),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.medical_services_outlined),
                          tooltip: 'Padronizar equipamentos',
                          onPressed: () => _abrirPadronizarEquipamentos(s),
                        ),
                        IconButton(
                          icon: const Icon(Icons.chevron_right),
                          onPressed: () => _abrirFormEditarSala(s),
                          tooltip: 'Editar sala',
                        ),
                      ],
                    ),
                    onTap: () => _abrirFormEditarSala(s),
                  ),
                )),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

class _LinhaDetalhe extends StatelessWidget {
  const _LinhaDetalhe({required this.label, this.value});

  final String label;
  final String? value;

  @override
  Widget build(BuildContext context) {
    if (value == null || value!.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(
              '$label:',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.outline,
                    fontWeight: FontWeight.w500,
                  ),
            ),
          ),
          Expanded(child: Text(value!)),
        ],
      ),
    );
  }
}

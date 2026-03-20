import 'package:flutter/material.dart';

import '../../theme/pedido_certo_theme.dart';
import '../../modules/blocos_hospitalares/models/bloco_hospitalar_model.dart';
import '../../modules/blocos_hospitalares/repositories/bloco_hospitalar_repository.dart';
import '../../modules/salas_hospitalares/models/sala_hospitalar_model.dart';
import '../../modules/salas_hospitalares/repositories/sala_hospitalar_repository.dart';
import '../../utils/csv_download.dart';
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
  final _repoSalas = SalaHospitalarRepository();
  List<BlocoHospitalarModel> _lista = [];
  Map<String, int> _salasPorBlocoId = {};
  int _totalSalas = 0;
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
      final todasSalas = await _repoSalas.getAll();
      final contagem = <String, int>{};
      for (final s in todasSalas) {
        contagem[s.idBloco] = (contagem[s.idBloco] ?? 0) + 1;
      }
      if (mounted) {
        setState(() {
          _lista = list;
          _salasPorBlocoId = contagem;
          _totalSalas = todasSalas.length;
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

  /// Escapa um campo para CSV (separador ;). Se contiver ; ou " ou quebra de linha, envolve em aspas.
  static String _csvCampo(String? valor) {
    if (valor == null) return '';
    final s = valor.replaceAll('"', '""');
    if (s.contains(';') ||
        s.contains('"') ||
        s.contains('\n') ||
        s.contains('\r')) {
      return '"$s"';
    }
    return s;
  }

  String _gerarCsvBlocos() {
    const sep = ';';
    final header = [
      'id',
      'nome_bloco',
      'classificacao',
      'tipo_risco',
      'complexidade',
      'porte_sugerido',
      'qde_leitos_min',
      'blocos_dependentes',
      'descricao_tecnica',
      'motivo_inclusao',
      'especialidades_indicadas',
      'fonte_normativa',
      'acesso_restrito',
      'climatizacao_especial',
      'gases_medicinais',
    ].join(sep);
    final linhas = <String>[header];
    for (final b in _lista) {
      linhas.add([
        _csvCampo(b.id),
        _csvCampo(b.nomeBloco),
        _csvCampo(b.classificacao),
        _csvCampo(b.tipoRisco),
        _csvCampo(b.complexidade),
        _csvCampo(b.porteSugerido),
        _csvCampo(b.qdeLeitosMin),
        _csvCampo(b.blocosDependentes),
        _csvCampo(b.descricaoTecnica),
        _csvCampo(b.motivoInclusao),
        _csvCampo(b.especialidadesIndicadas),
        _csvCampo(b.fonteNormativa),
        _csvCampo(b.acessoRestrito),
        _csvCampo(b.climatizacaoEspecial),
        _csvCampo(b.gasesMedicinais),
      ].join(sep));
    }
    return linhas.join('\r\n');
  }

  Future<void> _exportarCsvSalas() async {
    List<SalaHospitalarModel> salas;
    try {
      salas = await _repoSalas.getAll();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Erro ao carregar salas: $e')));
      }
      return;
    }
    const sep = ';';
    final header = [
      'id',
      'id_bloco',
      'nome_sala',
      'tipo_risco',
      'dependencia_direta',
      'area_min_m2',
      'gases_medicinais',
      'exigencia_sanitaria',
      'fonte_normativa',
    ].join(sep);
    final linhas = <String>[header];
    for (final s in salas) {
      linhas.add([
        _csvCampo(s.id),
        _csvCampo(s.idBloco),
        _csvCampo(s.nomeSala),
        _csvCampo(s.tipoRisco),
        _csvCampo(s.dependenciaDireta),
        _csvCampo(s.areaMinM2),
        _csvCampo(s.gasesMedicinais),
        _csvCampo(s.exigenciaSanitaria),
        _csvCampo(s.fonteNormativa),
      ].join(sep));
    }
    final content = linhas.join('\r\n');
    try {
      downloadCsv('salas_hospitalares.csv', content);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('CSV das salas baixado: salas_hospitalares.csv')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Erro ao exportar: $e')));
      }
    }
  }

  void _exportarCsvBlocos() {
    final content = _gerarCsvBlocos();
    try {
      downloadCsv('blocos_hospitalares.csv', content);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('CSV dos blocos baixado: blocos_hospitalares.csv')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Erro ao exportar: $e')));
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
          listaBlocos: _lista,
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
          PopupMenuButton<String>(
            icon: const Icon(Icons.download),
            tooltip: 'Exportar CSV',
            onSelected: (value) {
              if (value == 'blocos') _exportarCsvBlocos();
              if (value == 'salas') _exportarCsvSalas();
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                  value: 'blocos', child: Text('Exportar CSV dos blocos')),
              const PopupMenuItem(
                  value: 'salas', child: Text('Exportar CSV das salas')),
            ],
          ),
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
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                      children: [
                        // Resumo em destaque
                        Row(
                          children: [
                            Expanded(
                              child: _CardResumo(
                                icon: Icons.view_module_rounded,
                                label: 'Total de blocos',
                                valor: '${_lista.length}',
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _CardResumo(
                                icon: Icons.meeting_room_rounded,
                                label: 'Salas totais',
                                valor: '$_totalSalas',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        // Título da lista
                        Padding(
                          padding: const EdgeInsets.only(left: 2, bottom: 6),
                          child: Row(
                            children: [
                              Text(
                                'Blocos',
                                style: Theme.of(context)
                                    .textTheme
                                    .titleMedium
                                    ?.copyWith(
                                      fontWeight: FontWeight.w600,
                                      color: PedidoCertoTheme.labelGray,
                                    ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .primaryContainer
                                      .withValues(alpha: 0.6),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  '${_lista.length}',
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelMedium
                                      ?.copyWith(
                                        fontWeight: FontWeight.w600,
                                        color: Theme.of(context)
                                            .colorScheme
                                            .onPrimaryContainer,
                                      ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        // Grid de blocos
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final width = constraints.maxWidth;
                            final crossAxisCount = width > 900
                                ? 5
                                : width > 640
                                    ? 4
                                    : width > 400
                                        ? 3
                                        : 2;
                            return GridView.count(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              crossAxisCount: crossAxisCount,
                              mainAxisSpacing: 5,
                              crossAxisSpacing: 5,
                              childAspectRatio: 2.1,
                              padding: EdgeInsets.zero,
                              children: _lista.map((b) {
                                final qtdSalas = _salasPorBlocoId[b.id] ?? 0;
                                return _CardBlocoGridItem(
                                  bloco: b,
                                  qtdSalas: qtdSalas,
                                  onTap: () => _mostrarDetalhe(b),
                                );
                              }).toList(),
                            );
                          },
                        ),
                      ],
                    ),
    );
  }
}

/// Card de resumo (total de blocos / salas totais).
class _CardResumo extends StatelessWidget {
  const _CardResumo({
    required this.icon,
    required this.label,
    required this.valor,
  });

  final IconData icon;
  final String label;
  final String valor;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.2),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: PedidoCertoTheme.primaryBlue.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                icon,
                size: 24,
                color: PedidoCertoTheme.primaryBlue,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: PedidoCertoTheme.labelGray,
                        ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    valor,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF1F2937),
                        ),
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

/// Card compacto de um bloco para o grid (nome, classificação, quantidade de salas).
class _CardBlocoGridItem extends StatelessWidget {
  const _CardBlocoGridItem({
    required this.bloco,
    required this.qtdSalas,
    required this.onTap,
  });

  final BlocoHospitalarModel bloco;
  final int qtdSalas;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final subtitle = [
      if (bloco.classificacao != null && bloco.classificacao!.isNotEmpty)
        bloco.classificacao!,
      if (bloco.tipoRisco != null && bloco.tipoRisco!.isNotEmpty)
        bloco.tipoRisco!,
    ].join(' · ');
    final isAssistencial =
        (bloco.classificacao ?? '').toLowerCase().contains('assistencial');

    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(6),
        side: BorderSide(
          color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.25),
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Stack(
          children: [
            Positioned(
              right: -10,
              bottom: -12,
              child: Icon(
                isAssistencial ? Icons.local_hospital : Icons.apartment,
                size: 74,
                color: (isAssistencial
                        ? PedidoCertoTheme.primaryBlue
                        : PedidoCertoTheme.labelGray)
                    .withValues(alpha: 0.12),
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Barra superior por tipo
                Container(
                  height: 1.5,
                  decoration: BoxDecoration(
                    color: isAssistencial
                        ? PedidoCertoTheme.primaryBlue.withValues(alpha: 0.7)
                        : PedidoCertoTheme.labelGray.withValues(alpha: 0.4),
                    borderRadius:
                        const BorderRadius.vertical(top: Radius.circular(6)),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(6, 3, 6, 3),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          bloco.nomeBloco,
                          style:
                              Theme.of(context).textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFF1F2937),
                                    fontSize: 11,
                                  ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (subtitle.isNotEmpty) ...[
                          const SizedBox(height: 1),
                          Text(
                            subtitle,
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(
                                  color: PedidoCertoTheme.labelGray,
                                  fontSize: 9,
                                ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                        const SizedBox(height: 2),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 5, vertical: 1),
                              decoration: BoxDecoration(
                                color: PedidoCertoTheme.primaryBlue
                                    .withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(3),
                              ),
                              child: Text(
                                '$qtdSalas ${qtdSalas == 1 ? "sala" : "salas"}',
                                style: Theme.of(context)
                                    .textTheme
                                    .labelSmall
                                    ?.copyWith(
                                      fontWeight: FontWeight.w600,
                                      color: PedidoCertoTheme.primaryBlue,
                                      fontSize: 9,
                                    ),
                              ),
                            ),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 14,
                              color: Theme.of(context).colorScheme.outline,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Conteúdo do bottom sheet: dados do bloco + listagem de salas + botão cadastrar sala.
class _DetalheBlocoContent extends StatefulWidget {
  const _DetalheBlocoContent({
    required this.bloco,
    required this.listaBlocos,
    required this.scrollController,
  });

  final BlocoHospitalarModel bloco;
  final List<BlocoHospitalarModel> listaBlocos;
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
      if (mounted) {
        setState(() {
          _salas = list;
          _carregandoSalas = false;
        });
      }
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

  /// Converte códigos (B-LAB, B-IMG) em "Nome (código), Nome2 (código2)".
  String _blocosDependentesComNomes() {
    final raw = widget.bloco.blocosDependentes?.trim();
    if (raw == null || raw.isEmpty) return '';
    final codigos = raw
        .split(RegExp(r'[,;]'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty);
    final nomes = codigos.map((cod) {
      BlocoHospitalarModel? bloco;
      for (final x in widget.listaBlocos) {
        if (x.id == cod || x.id.toUpperCase() == cod.toUpperCase()) {
          bloco = x;
          break;
        }
      }
      return bloco != null ? '${bloco.nomeBloco} ($cod)' : cod;
    });
    return nomes.join(', ');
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
                color: Theme.of(context)
                    .colorScheme
                    .outline
                    .withValues(alpha: 0.5),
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
          _LinhaDetalhe(label: 'Nome do bloco', value: b.nomeBloco),
          _LinhaDetalhe(label: 'Classificação', value: b.classificacao),
          _LinhaDetalhe(label: 'Tipo de risco', value: b.tipoRisco),
          _LinhaDetalhe(label: 'Complexidade', value: b.complexidade),
          _LinhaDetalhe(label: 'Porte sugerido', value: b.porteSugerido),
          _LinhaDetalhe(label: 'Qde. leitos mín.', value: b.qdeLeitosMin),
          _LinhaDetalhe(
              label: 'Blocos dependentes',
              value: _blocosDependentesComNomes().isEmpty
                  ? b.blocosDependentes
                  : _blocosDependentesComNomes()),
          _LinhaDetalhe(label: 'Acesso restrito', value: b.acessoRestrito),
          _LinhaDetalhe(
              label: 'Climatização especial', value: b.climatizacaoEspecial),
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
          if (b.especialidadesIndicadas != null &&
              b.especialidadesIndicadas!.isNotEmpty) ...[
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
                    title: Text(s.nomeSala,
                        style: const TextStyle(fontWeight: FontWeight.w500)),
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

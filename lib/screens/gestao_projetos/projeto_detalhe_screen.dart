import 'package:flutter/material.dart';

import '../../modules/gestao_projetos/models/gestao_projetos_models.dart';
import '../../modules/gestao_projetos/repositories/gestao_projetos_repository.dart';
import '../../modules/usuarios/repositories/usuario_repository.dart';
import '../../widgets/constrained_content.dart';
import 'projeto_cadastro_screen.dart';

String _fmtData(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

/// Visualização consolidada do projeto + equipe RACI.
class ProjetoDetalheScreen extends StatefulWidget {
  const ProjetoDetalheScreen({super.key, required this.projetoId});

  final String projetoId;

  @override
  State<ProjetoDetalheScreen> createState() => _ProjetoDetalheScreenState();
}

class _ProjetoDetalheScreenState extends State<ProjetoDetalheScreen> {
  final _repo = GestaoProjetosRepository();
  final _usuarioRepo = UsuarioRepository();

  ProjectModel? _p;
  List<ProjectTeamMemberModel> _equipe = [];
  String? _nomePatrocinador;
  String? _nomeGerente;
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
      final proj = await _repo.getProjetoPorId(widget.projetoId);
      if (proj == null) {
        if (mounted) setState(() => _erro = 'Projeto não encontrado.');
        return;
      }
      final equipe = await _repo.listarEquipeProjeto(widget.projetoId);
      String? pat;
      String? ger;
      if (proj.patrocinadorId != null) {
        pat = (await _usuarioRepo.getUsuarioById(proj.patrocinadorId!))?.nome;
      }
      if (proj.gerenteProjetoId != null) {
        ger = (await _usuarioRepo.getUsuarioById(proj.gerenteProjetoId!))?.nome;
      }
      if (!mounted) return;
      setState(() {
        _p = proj;
        _equipe = equipe;
        _nomePatrocinador = pat;
        _nomeGerente = ger;
        _carregando = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _erro = e.toString();
          _carregando = false;
        });
      }
    }
  }

  String _tipoLabel(String? t) {
    final e = TipoProjetoPublico.fromDb(t);
    return e == null ? (t ?? '—') : TipoProjetoPublico.label(e);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_p?.nome ?? 'Projeto'),
        actions: [
          if (_p != null) ...[
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              tooltip: 'Editar',
              onPressed: () async {
                await Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    builder: (ctx) => ProjetoCadastroScreen(projetoExistente: _p),
                  ),
                );
                if (!context.mounted) return;
                await _carregar();
              },
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: 'Excluir (arquivar)',
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Excluir projeto?'),
                    content: const Text(
                      'O projeto será arquivado (exclusão lógica) e deixará de aparecer nas listagens.',
                    ),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
                      FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Excluir')),
                    ],
                  ),
                );
                if (ok != true) return;
                try {
                  await _repo.excluirProjetoSoft(widget.projetoId);
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Projeto arquivado.')),
                  );
                  Navigator.of(context).pop();
                } catch (e) {
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
                }
              },
            ),
          ],
        ],
      ),
      body: _carregando
          ? const Center(child: CircularProgressIndicator())
          : _erro != null
              ? Center(child: Text(_erro!))
              : _p == null
                  ? const SizedBox.shrink()
                  : SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: ConstrainedContent(
                        maxWidth: 720,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _secao('Identificação', [
                              _linha('Status', StatusProjetoPublico.labelPt(_p!.status)),
                              _linha('Tipo', _tipoLabel(_p!.tipoProjeto)),
                              _linha('Órgão / unidade', _p!.orgaoUnidade ?? '—'),
                              _linha('Prazos', '${_fmtData(_p!.dataInicio)} → ${_fmtData(_p!.dataFim)}'),
                              _linha(
                                'Orçamento estimado',
                                _p!.orcamentoEstimado != null ? 'R\$ ${_p!.orcamentoEstimado!.toStringAsFixed(2)}' : '—',
                              ),
                              _linha('Patrocinador', _nomePatrocinador ?? '—'),
                              _linha('Gerente do projeto', _nomeGerente ?? '—'),
                            ]),
                            _secao('Termo de abertura', [
                              _linha('Descrição', _p!.descricao ?? '—', multiline: true),
                              _linha('Justificativa', _p!.justificativa ?? '—', multiline: true),
                              _linha('Objetivos', _p!.objetivos ?? '—', multiline: true),
                              _linha('Escopo', _p!.escopo ?? '—', multiline: true),
                              _linha('Alinhamento estratégico', _p!.alinhamentoEstrategico ?? '—', multiline: true),
                            ]),
                            if (_p!.riscosIniciais.isNotEmpty)
                              _secao('Riscos iniciais', [
                                ..._p!.riscosIniciais.map((r) => Padding(
                                      padding: const EdgeInsets.only(bottom: 6),
                                      child: Text('• ${r.descricao}'),
                                    )),
                              ]),
                            _secao('Integrações (reserva)', [
                              _linha('SEI', _p!.seiNumeroProcesso ?? '—'),
                              _linha('PNCP', _p!.pncpIdentificador ?? '—'),
                            ]),
                            Text('Equipe (RACI)', style: Theme.of(context).textTheme.titleMedium),
                            const SizedBox(height: 8),
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: DataTable(
                                columns: const [
                                  DataColumn(label: Text('Nome')),
                                  DataColumn(label: Text('Papel')),
                                  DataColumn(label: Text('RACI')),
                                  DataColumn(label: Text('Portaria')),
                                  DataColumn(label: Text('Designação')),
                                ],
                                rows: _equipe
                                    .map(
                                      (m) => DataRow(
                                        cells: [
                                          DataCell(Text(m.usuarioNome ?? m.usuarioId)),
                                          DataCell(Text(m.papel)),
                                          DataCell(Text(m.raciCodigo.dbValue)),
                                          DataCell(Text(m.portariaDesignacao ?? '—')),
                                          DataCell(Text(m.dataDesignacao != null ? _fmtData(m.dataDesignacao!) : '—')),
                                        ],
                                      ),
                                    )
                                    .toList(),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
    );
  }

  Widget _secao(String titulo, List<Widget> children) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(titulo, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    );
  }

  Widget _linha(String k, String v, {bool multiline = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: multiline ? CrossAxisAlignment.start : CrossAxisAlignment.center,
        children: [
          SizedBox(width: 160, child: Text(k, style: TextStyle(color: Colors.grey.shade700))),
          Expanded(child: Text(v)),
        ],
      ),
    );
  }
}

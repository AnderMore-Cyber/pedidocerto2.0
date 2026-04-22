import 'package:flutter/material.dart';

import '../../domain/liminar_busca_leito.dart';
import '../sis_liminar_theme.dart';

/// Fluxo **Busca por leito** → dados classificados por CNES; pasta de assessoramento 2 (ATCRUE).
Future<LiminarBuscaLeitoSelecao?> showLiminarBuscaLeitoDialog(
    BuildContext context) {
  return showDialog<LiminarBuscaLeitoSelecao>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => const _LiminarBuscaLeitoDialog(),
  );
}

class _LiminarBuscaLeitoDialog extends StatefulWidget {
  const _LiminarBuscaLeitoDialog();

  @override
  State<_LiminarBuscaLeitoDialog> createState() =>
      _LiminarBuscaLeitoDialogState();
}

class _LiminarBuscaLeitoDialogState extends State<_LiminarBuscaLeitoDialog> {
  LiminarBuscaLeitoMacro _macro = LiminarBuscaLeitoMacro.internacao;

  LiminarBuscaLeitoInternacaoLinha? _internacaoSel;

  ({
    String id,
    String nome,
    String? aplicacao,
    bool pedeNivelUt,
    bool pedeUco
  })? _compSel;
  String? _utiNivel;
  String? _ucoVariante;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.bed_outlined, color: SisLiminarTheme.sidebarBg),
          SizedBox(width: 10),
          Expanded(child: Text('Busca por leito (CNES · ATCRUE)')),
        ],
      ),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Escolha o grupo de leito conforme o CNES. A solicitação seguirá para a pasta '
                'Procedimento (ATCRUE).',
                style: TextStyle(
                    fontSize: 12, height: 1.35, color: Colors.grey.shade800),
              ),
              const SizedBox(height: 12),
              SegmentedButton<LiminarBuscaLeitoMacro>(
                segments: const [
                  ButtonSegment(
                    value: LiminarBuscaLeitoMacro.internacao,
                    label: Text('Internação', style: TextStyle(fontSize: 11)),
                    tooltip: 'Grupos 01–05',
                  ),
                  ButtonSegment(
                    value: LiminarBuscaLeitoMacro.complementarCritico,
                    label: Text('Críticos', style: TextStyle(fontSize: 11)),
                    tooltip: 'UTI / UCI / UCIN',
                  ),
                  ButtonSegment(
                    value: LiminarBuscaLeitoMacro.hospitalDia,
                    label: Text('Hosp. Dia', style: TextStyle(fontSize: 11)),
                    tooltip: 'Grupo 06',
                  ),
                ],
                selected: {_macro},
                onSelectionChanged: (s) {
                  if (s.isEmpty) return;
                  setState(() {
                    _macro = s.first;
                    _internacaoSel = null;
                    _compSel = null;
                    _utiNivel = null;
                    _ucoVariante = null;
                  });
                },
              ),
              const SizedBox(height: 14),
              if (_macro == LiminarBuscaLeitoMacro.internacao)
                _buildInternacao(),
              if (_macro == LiminarBuscaLeitoMacro.complementarCritico)
                _buildComplementar(),
              if (_macro == LiminarBuscaLeitoMacro.hospitalDia)
                _buildHospitalDia(),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar')),
        FilledButton(
          onPressed: _podeConfirmar
              ? () => Navigator.pop(context, _montarSelecao())
              : null,
          style: FilledButton.styleFrom(
              backgroundColor: SisLiminarTheme.sidebarBg),
          child: const Text('Incluir'),
        ),
      ],
    );
  }

  bool get _podeConfirmar {
    switch (_macro) {
      case LiminarBuscaLeitoMacro.internacao:
        return _internacaoSel != null;
      case LiminarBuscaLeitoMacro.complementarCritico:
        if (_compSel == null) return false;
        if (_compSel!.pedeNivelUt) {
          return _utiNivel != null && _utiNivel!.isNotEmpty;
        }
        if (_compSel!.pedeUco) {
          return _ucoVariante != null && _ucoVariante!.isNotEmpty;
        }
        return true;
      case LiminarBuscaLeitoMacro.hospitalDia:
        return true;
    }
  }

  LiminarBuscaLeitoSelecao _montarSelecao() {
    switch (_macro) {
      case LiminarBuscaLeitoMacro.internacao:
        final g = _internacaoSel!;
        return LiminarBuscaLeitoSelecao(
          macro: LiminarBuscaLeitoMacro.internacao,
          grupoCodigo: g.codigoGrupo,
          grupoTipoLeito: g.tipoLeito,
          grupoEspecialidadeTexto: g.especialidadeDescricao,
        );
      case LiminarBuscaLeitoMacro.complementarCritico:
        final c = _compSel!;
        return LiminarBuscaLeitoSelecao(
          macro: LiminarBuscaLeitoMacro.complementarCritico,
          complementarTipoId: c.id,
          complementarTipoNome: c.nome,
          utiNivel: c.pedeNivelUt ? _utiNivel : null,
          ucoVariante: c.pedeUco ? _ucoVariante : null,
        );
      case LiminarBuscaLeitoMacro.hospitalDia:
        return LiminarBuscaLeitoSelecao(
          macro: LiminarBuscaLeitoMacro.hospitalDia,
          hospitalDiaTexto: LiminarBuscaLeitoCatalogo.hospitalDia.usoPrincipal,
        );
    }
  }

  Widget _buildInternacao() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Leitos de internação — código do grupo e especialidade',
          style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 12,
              color: Colors.grey.shade900),
        ),
        const SizedBox(height: 8),
        ...LiminarBuscaLeitoCatalogo.internacao.map((linha) {
          final sel = _internacaoSel?.codigoGrupo == linha.codigoGrupo;
          return Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Material(
              color: sel
                  ? SisLiminarTheme.sidebarActive.withValues(alpha: 0.12)
                  : Colors.grey.shade50,
              borderRadius: BorderRadius.circular(8),
              child: InkWell(
                onTap: () => setState(() => _internacaoSel = linha),
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Grupo ${linha.codigoGrupo} · ${linha.tipoLeito}',
                        style: const TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 13),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        linha.especialidadeDescricao,
                        style: TextStyle(
                            fontSize: 11,
                            height: 1.3,
                            color: Colors.grey.shade800),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildComplementar() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Leitos complementares (críticos) — maior demanda em liminares',
          style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 12,
              color: Colors.grey.shade900),
        ),
        const SizedBox(height: 8),
        ...LiminarBuscaLeitoCatalogo.complementar.map((c) {
          final sel = _compSel?.id == c.id;
          return Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Material(
              color: sel
                  ? SisLiminarTheme.sidebarActive.withValues(alpha: 0.12)
                  : Colors.grey.shade50,
              borderRadius: BorderRadius.circular(8),
              child: InkWell(
                onTap: () => setState(() {
                  _compSel = c;
                  _utiNivel = null;
                  _ucoVariante = null;
                }),
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(c.nome,
                          style: const TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 13)),
                      if (c.aplicacao != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          c.aplicacao!,
                          style: TextStyle(
                              fontSize: 11,
                              height: 1.3,
                              color: Colors.grey.shade800),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          );
        }),
        if (_compSel != null && _compSel!.pedeNivelUt) ...[
          const SizedBox(height: 10),
          const Text('Nível do leito (UTI)',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
          const SizedBox(height: 6),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'I', label: Text('Tipo I')),
              ButtonSegment(value: 'II', label: Text('Tipo II')),
              ButtonSegment(value: 'III', label: Text('Tipo III')),
            ],
            selected: _utiNivel != null ? {_utiNivel!} : {},
            emptySelectionAllowed: true,
            onSelectionChanged: (s) =>
                setState(() => _utiNivel = s.isEmpty ? null : s.first),
          ),
        ],
        if (_compSel != null && _compSel!.pedeUco) ...[
          const SizedBox(height: 10),
          const Text('UCO (UTI coronariana)',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
          const SizedBox(height: 6),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'UCO Tipo II', label: Text('UCO II')),
              ButtonSegment(value: 'UCO Tipo III', label: Text('UCO III')),
            ],
            selected: _ucoVariante != null ? {_ucoVariante!} : {},
            emptySelectionAllowed: true,
            onSelectionChanged: (s) =>
                setState(() => _ucoVariante = s.isEmpty ? null : s.first),
          ),
        ],
      ],
    );
  }

  Widget _buildHospitalDia() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Grupo ${LiminarBuscaLeitoCatalogo.hospitalDia.codigoGrupo} — ${LiminarBuscaLeitoCatalogo.hospitalDia.titulo}',
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
        ),
        const SizedBox(height: 8),
        Text(
          LiminarBuscaLeitoCatalogo.hospitalDia.usoPrincipal,
          style: TextStyle(
              fontSize: 12, height: 1.35, color: Colors.grey.shade800),
        ),
      ],
    );
  }
}

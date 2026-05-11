import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../modules/usuarios/models/usuario_model.dart';
import '../../domain/liminar_assessoramento_pastas.dart';
import '../../domain/liminar_historico_visual.dart';
import '../../data/liminares_repository.dart';
import '../../domain/liminar_fluxo_dtos.dart';
import '../../domain/liminar_historico_retificacao.dart';
import '../../domain/liminar_models.dart';
import '../../domain/sis_liminar_visibilidade.dart';
import '../sis_liminar_theme.dart';

Future<void> _acaoRetificarDetalheTramite(
  BuildContext context, {
  required Liminar liminar,
  required LiminaresRepository repo,
  required UsuarioModel? usuarioLogado,
  required HistoricoAlteracaoLiminar h,
  required HistoricoDetalheItem d,
  required Future<void> Function()? onDepoisAlteracaoHistorico,
}) async {
  final ctrl = TextEditingController(
    text: d.valor.trim() == '—' ? '' : d.valor,
  );
  try {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Retificar informação'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'O registro original permanece acima. A retificação aparece em nova linha, '
                'com data, hora e quem corrigiu. Apenas quem fez o trâmite ou um gerente do módulo pode retificar.',
                style: Theme.of(ctx).textTheme.bodySmall?.copyWith(height: 1.4),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: ctrl,
                minLines: 3,
                maxLines: 10,
                decoration: InputDecoration(
                  labelText: d.rotulo,
                  alignLabelWithHint: true,
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Registrar retificação'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final t = ctrl.text.trim();
    if (t.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Preencha o texto retificado.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }
    await repo.retificarHistoricoTramiteDetalhe(
      RetificarHistoricoTramiteDetalheDto(
        liminarId: liminar.id,
        historicoEventoId: h.id,
        detalheRotulo: d.rotulo,
        textoCorrigido: t,
        operadorNome: usuarioLogado?.nome.trim().isNotEmpty == true
            ? usuarioLogado!.nome.trim()
            : 'Usuário',
        operadorMatricula:
            usuarioLogado?.matricula?.trim().isNotEmpty == true
                ? usuarioLogado!.matricula!.trim()
                : null,
        operadorUsuarioId: usuarioLogado?.id,
        operadorEhGerenteModuloSisLiminar:
            usuarioLogado?.sisLiminarGerenteModulo == true,
      ),
    );
    await repo.refreshLiminarCache(liminar.id);
    await onDepoisAlteracaoHistorico?.call();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Retificação registrada.'),
          backgroundColor: Colors.green,
        ),
      );
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e'), backgroundColor: Colors.red),
      );
    }
  } finally {
    ctrl.dispose();
  }
}

Widget _detalheHistoricoLinha({
  required BuildContext context,
  required ThemeData theme,
  required DateFormat df,
  required bool narrow,
  required HistoricoAlteracaoLiminar h,
  required HistoricoDetalheItem d,
  required Liminar? liminar,
  required LiminaresRepository? repo,
  required UsuarioModel? usuarioLogado,
  required bool somenteLeitura,
  required Future<void> Function()? onDepoisAlteracaoHistorico,
}) {
  final podeRet = !somenteLeitura &&
      liminar != null &&
      repo != null &&
      usuarioPodeRetificarHistoricoTramite(
          evento: h, usuario: usuarioLogado) &&
      detalheTramitePodeSerRetificado(h.campo, d.rotulo);

  final filhosValor = <Widget>[
    SelectableText(
      d.valor,
      style: theme.textTheme.bodySmall?.copyWith(height: 1.45),
    ),
    for (final r in d.retificacoes) ...[
      const SizedBox(height: 6),
      DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xFFEFF6FF),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFF93C5FD)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: SelectableText(
            'Retificado em ${df.format(r.quando.toLocal())} por ${r.usuario.trim().isEmpty ? '—' : r.usuario.trim()}'
            '${(r.usuarioMatricula ?? '').trim().isNotEmpty ? ' · Mat. ${r.usuarioMatricula!.trim()}' : ''}:\n'
            '${r.valor}',
            style: theme.textTheme.bodySmall?.copyWith(
              height: 1.42,
              color: const Color(0xFF1E3A5F),
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    ],
  ];

  if (narrow) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                d.rotulo,
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF64748B),
                ),
              ),
            ),
            if (podeRet)
              TextButton(
                onPressed: () => _acaoRetificarDetalheTramite(
                  context,
                  liminar: liminar,
                  repo: repo,
                  usuarioLogado: usuarioLogado,
                  h: h,
                  d: d,
                  onDepoisAlteracaoHistorico: onDepoisAlteracaoHistorico,
                ),
                child: const Text('Retificar'),
              ),
          ],
        ),
        const SizedBox(height: 4),
        ...filhosValor,
      ],
    );
  }

  return Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SizedBox(
        width: 160,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              d.rotulo,
              style: theme.textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: const Color(0xFF64748B),
              ),
            ),
            if (podeRet)
              TextButton(
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () => _acaoRetificarDetalheTramite(
                  context,
                  liminar: liminar,
                  repo: repo,
                  usuarioLogado: usuarioLogado,
                  h: h,
                  d: d,
                  onDepoisAlteracaoHistorico: onDepoisAlteracaoHistorico,
                ),
                child: const Text('Retificar'),
              ),
          ],
        ),
      ),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: filhosValor,
        ),
      ),
    ],
  );
}

String _linhaTituloPastaENumero(int pastaNum, List<LiminarSetor> setores) {
  final ref = LiminarPastasCatalog.refPorNumero(pastaNum);
  if (ref == null) return 'Pasta $pastaNum';
  return '${ref.tipoBadge} · ${ref.tituloParaExibicao(setores)}';
}

String _textoResumoTransferenciaItem(
  HistoricoAlteracaoLiminar h,
  LiminarHistoricoBlocoVisual vis,
  List<LiminarSetor> setores,
) {
  final o = vis.pastaOrigemTransferencia;
  final d = vis.pastaDestinoTransferencia;
  final origemTxt =
      o != null ? _linhaTituloPastaENumero(o, setores) : (h.valorAnterior.trim().isEmpty ? '—' : h.valorAnterior.trim());
  final destTxt =
      d != null ? _linhaTituloPastaENumero(d, setores) : (h.valorNovo.trim().isEmpty ? '—' : h.valorNovo.trim());
  return 'Tramitação entre competências: o item passou de $origemTxt para $destTxt. '
      'À esquerda no quadro acima = quem envia; à direita = quem passa a responder nesta pasta.';
}

String _tituloAmigavel(HistoricoAlteracaoLiminar h) {
  final c = h.campo;
  if (c.startsWith('tramite.pasta.')) {
    final m = RegExp(r'tramite\.pasta\.(\d+)\.(.+)').firstMatch(c);
    final n = m?.group(1) ?? '?';
    final ac = m?.group(2) ?? '';
    if (ac == 'notificar_assessor') return 'Trâmite · Pasta $n · envio ao assessor da pasta';
    if (ac == 'assessor_para_setor') return 'Trâmite · Pasta $n · assessor → setor responsável';
    if (ac == 'setor_para_assessor') return 'Trâmite · Pasta $n · setor → assessor da pasta';
    if (ac == 'setor_inicio_sem_envio_assessor') {
      return 'Trâmite · Pasta $n · setor iniciou sem envio do assessor';
    }
    return 'Trâmite · Pasta $n';
  }
  if (c == 'cadastro') return 'Cadastro inicial';
  if (c == 'cadastro.troca_vara_comarca') return 'Troca de comarca e vara de registro';
  if (c == 'cadastro.inclusao_item') return 'Inclusão de item ao pedido';
  if (c == 'cadastro.edicao') return 'Edição de cadastro';
  if (c == 'cumprimento') return 'Cumprimento protocolado';
  if (c == 'atendimento.transferir_pasta') {
    return 'Transferência de item entre pastas de competência';
  }
  final emCumpTit =
      RegExp(r'^fluxo\.pasta\.(\d+)\.em_cumprimento$').firstMatch(c);
  if (emCumpTit != null) {
    return 'Pasta ${emCumpTit.group(1)} · informado «Em cumprimento»';
  }
  if (c.startsWith('cumprimento.pasta.')) {
    final m = RegExp(r'cumprimento\.pasta\.(\d+)').firstMatch(c);
    final n = m?.group(1) ?? '?';
    return 'Cumprimento protocolado · pasta $n';
  }
  if (c == 'chat.interno') return 'Mensagem no chat interno da pasta';
  if (c.startsWith('fluxo.envio_assessor')) return 'Envio ao assessor jurídico';
  if (c.startsWith('fluxo.comunicacao_pasta_')) {
    final m = RegExp(r'fluxo\.comunicacao_pasta_(\d+)').firstMatch(c);
    final n = m?.group(1) ?? '?';
    return 'Comunicação assessor ↔ setor · pasta $n';
  }
  if (c.startsWith('fluxo.operacional_pasta_')) {
    final m = RegExp(r'fluxo\.operacional_pasta_(\d+)').firstMatch(c);
    final n = m?.group(1) ?? '?';
    return 'Ação operacional · pasta $n';
  }
  if (c.startsWith('fluxo.encaminhamento')) return 'Encaminhamento ao setor competente';
  if (c.startsWith('fluxo.marcacao')) return 'Atualização pelo setor (marcador)';
  if (c.startsWith('fluxo.abertura_assessor')) return 'Abertura pelo assessor';
  if (c.startsWith('fluxo.abertura_setor')) return 'Abertura pelo setor competente';
  if (c.contains('setor_recebeu')) return 'Recebimento pelo setor na pasta';
  if (c.contains('assessor_leu')) return 'Leitura pelo assessor da pasta';
  return c;
}

String _categoriaChip(String campo) {
  if (campo.startsWith('tramite.pasta.')) return 'Trâmite pastas';
  if (campo == 'atendimento.transferir_pasta') return 'Competência do item';
  if (RegExp(r'^fluxo\.pasta\.(\d+)\.em_cumprimento$').hasMatch(campo)) {
    return 'Situação pasta';
  }
  if (campo == 'cadastro' ||
      campo == 'cadastro.edicao' ||
      campo == 'cadastro.troca_vara_comarca' ||
      campo == 'cadastro.inclusao_item' ||
      campo == 'cumprimento') {
    return 'Cadastro / cumprimento';
  }
  if (campo.startsWith('cumprimento.pasta.')) return 'Cumprimento pastas';
  if (campo.startsWith('chat.')) return 'Chat';
  if (campo.startsWith('fluxo.comunicacao')) return 'Comunicação';
  if (campo.startsWith('fluxo')) return 'Fluxo';
  return 'Registro';
}

String _rotuloSecaoDetalhes(HistoricoAlteracaoLiminar h) {
  if (h.campo.startsWith('tramite.pasta.')) return 'Dados do trâmite';
  if (h.campo.startsWith('cumprimento.pasta.')) return 'Dados do cumprimento';
  return 'Detalhes';
}

String _normalizaBusca(String v) {
  return v
      .toLowerCase()
      .replaceAll('á', 'a')
      .replaceAll('à', 'a')
      .replaceAll('â', 'a')
      .replaceAll('ã', 'a')
      .replaceAll('é', 'e')
      .replaceAll('ê', 'e')
      .replaceAll('í', 'i')
      .replaceAll('ó', 'o')
      .replaceAll('ô', 'o')
      .replaceAll('õ', 'o')
      .replaceAll('ú', 'u')
      .replaceAll('ç', 'c');
}

bool _citaSecretarioSaude(HistoricoAlteracaoLiminar h) {
  final partes = <String>[
    h.campo,
    _tituloAmigavel(h),
    h.valorNovo,
    ...h.detalhes.map((d) => '${d.rotulo} ${d.valor}'),
  ];
  final texto = _normalizaBusca(partes.join(' '));
  return texto.contains('secretario de saude') ||
      texto.contains('secretaria de saude') ||
      texto.contains('sec saude') ||
      texto.contains('secretario estadual de saude');
}

bool _mostrarBlocoResumoValor(HistoricoAlteracaoLiminar h, bool temDetalhes) {
  if (h.valorNovo.trim().isEmpty) return false;
  if (temDetalhes && h.campo == 'cadastro') return false;
  if (temDetalhes && h.campo == 'cadastro.inclusao_item') return false;
  if (temDetalhes && h.campo == 'cadastro.troca_vara_comarca') return false;
  if (temDetalhes && h.campo.startsWith('fluxo.comunicacao_pasta_')) return false;
  if (temDetalhes && h.campo == 'chat.interno') return false;
  if (temDetalhes && h.campo == 'cumprimento') return false;
  if (temDetalhes && h.campo.startsWith('cumprimento.pasta.')) return false;
  if (temDetalhes && h.campo.startsWith('tramite.pasta.')) return false;
  return true;
}

Color _corFaixaEvento(HistoricoAlteracaoLiminar h) {
  final campo = h.campo;
  if (campo.startsWith('tramite.pasta.')) {
    final n = numeroPastaEmCampoHistorico(campo);
    return Color(corPrimariaHistoricoPorPastaNumero(n));
  }
  if (campo == 'atendimento.transferir_pasta') {
    final d = liminarHistoricoBlocoVisualDe(h).pastaDestinoTransferencia;
    return Color(corPrimariaHistoricoPorPastaNumero(d));
  }
  if (RegExp(r'^fluxo\.pasta\.(\d+)\.em_cumprimento$').hasMatch(campo)) {
    final m =
        RegExp(r'^fluxo\.pasta\.(\d+)\.em_cumprimento$').firstMatch(campo);
    final n = int.tryParse(m?.group(1) ?? '');
    return Color(corPrimariaHistoricoPorPastaNumero(n));
  }
  if (campo == 'cadastro' ||
      campo == 'cadastro.edicao' ||
      campo == 'cadastro.troca_vara_comarca' ||
      campo == 'cadastro.inclusao_item' ||
      campo == 'cumprimento') {
    return const Color(0xFF1D4ED8);
  }
  if (campo.startsWith('cumprimento.pasta.')) {
    final n = numeroPastaEmCampoHistorico(campo);
    return Color(corPrimariaHistoricoPorPastaNumero(n));
  }
  if (campo.startsWith('chat.')) return const Color(0xFF0F766E);
  if (campo.startsWith('fluxo.comunicacao')) return const Color(0xFF7C3AED);
  if (campo.startsWith('fluxo')) return const Color(0xFF4F46E5);
  return const Color(0xFF334155);
}

/// Faixa com seta: envios e retornos ficam explícitos na linha do tempo.
class _IndicadorMovimento {
  const _IndicadorMovimento({
    required this.rotulo,
    required this.icone,
    required this.corPrimaria,
    required this.corFundo,
  });

  final String rotulo;
  final IconData icone;
  final Color corPrimaria;
  final Color corFundo;

  static int? _numPastaTramite(String campo) {
    final m = RegExp(r'^tramite\.pasta\.(\d+)\.').firstMatch(campo);
    if (m != null) return int.tryParse(m.group(1)!);
    return null;
  }

  static _IndicadorMovimento? paraCampo(String campo) {
    final c = campo;
    if (c.startsWith('fluxo.envio_assessor')) {
      return const _IndicadorMovimento(
        rotulo: 'Enviado ao assessor jurídico',
        icone: Icons.arrow_forward_rounded,
        corPrimaria: Color(0xFFEA580C),
        corFundo: Color(0xFFFFF7ED),
      );
    }
    if (c.startsWith('fluxo.encaminhamento')) {
      return const _IndicadorMovimento(
        rotulo: 'Encaminhado',
        icone: Icons.forward_rounded,
        corPrimaria: Color(0xFFCA8A04),
        corFundo: Color(0xFFFEFCE8),
      );
    }
    if (c.contains('notificar_assessor')) {
      final n = _numPastaTramite(c);
      final prim = n != null
          ? Color(corPrimariaHistoricoPorPastaNumero(n))
          : const Color(0xFFEA580C);
      return _IndicadorMovimento(
        rotulo: 'Enviado · notificação ao assessor da pasta',
        icone: Icons.send_rounded,
        corPrimaria: prim,
        corFundo: prim.withValues(alpha: 0.12),
      );
    }
    if (c.contains('assessor_para_setor')) {
      final n = _numPastaTramite(c);
      final prim = n != null
          ? Color(corPrimariaHistoricoPorPastaNumero(n))
          : const Color(0xFF2563EB);
      return _IndicadorMovimento(
        rotulo: 'Enviado ao setor responsável',
        icone: Icons.arrow_right_alt_rounded,
        corPrimaria: prim,
        corFundo: prim.withValues(alpha: 0.12),
      );
    }
    if (c.contains('setor_inicio_sem_envio_assessor')) {
      final n = _numPastaTramite(c);
      final prim = n != null
          ? Color(corPrimariaHistoricoPorPastaNumero(n))
          : const Color(0xFF16A34A);
      return _IndicadorMovimento(
        rotulo: 'Setor iniciou sem aguardar envio do assessor',
        icone: Icons.flag_rounded,
        corPrimaria: prim,
        corFundo: prim.withValues(alpha: 0.12),
      );
    }
    if (c.contains('setor_para_assessor')) {
      final n = _numPastaTramite(c);
      final prim = n != null
          ? Color(corPrimariaHistoricoPorPastaNumero(n))
          : const Color(0xFF0D9488);
      return _IndicadorMovimento(
        rotulo: 'Retorno ao assessor da pasta',
        icone: Icons.keyboard_return_rounded,
        corPrimaria: prim,
        corFundo: prim.withValues(alpha: 0.12),
      );
    }
    if (c.startsWith('fluxo.comunicacao_pasta_')) {
      return const _IndicadorMovimento(
        rotulo: 'Comunicação registrada (assessor ↔ setor)',
        icone: Icons.swap_horiz_rounded,
        corPrimaria: Color(0xFF7C3AED),
        corFundo: Color(0xFFF5F3FF),
      );
    }
    return null;
  }
}

/// Linha do tempo do histórico da liminar (mais recente primeiro).
class SisLiminarHistoricoTimeline extends StatelessWidget {
  const SisLiminarHistoricoTimeline({
    super.key,
    required this.eventos,
    this.liminar,
    this.repo,
    this.usuarioLogado,
    this.somenteLeitura = false,
    this.setoresTitulosPastas = const [],
    this.onDepoisAlteracaoHistorico,
  });

  final List<HistoricoAlteracaoLiminar> eventos;
  final Liminar? liminar;
  final LiminaresRepository? repo;
  final UsuarioModel? usuarioLogado;
  final bool somenteLeitura;
  final List<LiminarSetor> setoresTitulosPastas;
  final Future<void> Function()? onDepoisAlteracaoHistorico;

  static const _bgPagina = Color(0xFFE8EEF7);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final df = DateFormat("dd/MM/yyyy 'às' HH:mm:ss", 'pt_BR');
    final narrow = MediaQuery.sizeOf(context).width < 520;

    return ColoredBox(
      color: _bgPagina,
      child: ListView(
        padding: EdgeInsets.zero,
        primary: false,
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          _cabecalho(theme),
          if (eventos.isEmpty)
            _vazio(theme)
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < eventos.length; i++) ...[
                    _itemTimeline(
                      context: context,
                      theme: theme,
                      df: df,
                      narrow: narrow,
                      h: eventos[i],
                      isFirst: i == 0,
                      isLast: i == eventos.length - 1,
                      setoresTitulosPastas: setoresTitulosPastas,
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _cabecalho(ThemeData theme) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF1E3A5F),
            Color(0xFF2563EB),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: Color(0x400F172A),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.history_toggle_off_rounded, color: Colors.white, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Histórico de eventos',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Mais recente primeiro · ${eventos.length} registro(s)',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: Colors.white.withValues(alpha: 0.88),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Setas indicam envios e retornos entre assessor e setor.',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: Colors.white.withValues(alpha: 0.78),
                    height: 1.25,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _vazio(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 40, 20, 48),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: SisLiminarTheme.outline),
          boxShadow: SisLiminarTheme.cardShadow,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: const BoxDecoration(
                  color: Color(0xFFEFF6FF),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.event_note_outlined, size: 40, color: Colors.blue.shade700),
              ),
              const SizedBox(height: 16),
              Text(
                'Nenhum evento na linha do tempo',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: const Color(0xFF1E293B),
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Cadastro, envios ao assessor, trâmites por pasta e comunicações passam a aparecer aqui automaticamente.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: const Color(0xFF64748B),
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _itemTimeline({
    required BuildContext context,
    required ThemeData theme,
    required DateFormat df,
    required bool narrow,
    required HistoricoAlteracaoLiminar h,
    required bool isFirst,
    required bool isLast,
    required List<LiminarSetor> setoresTitulosPastas,
  }) {
    final cor = _corFaixaEvento(h);
    final mov = _IndicadorMovimento.paraCampo(h.campo);
    const trilho = Color(0xFFCBD5E1);

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 28,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.topCenter,
              children: [
                Positioned(
                  left: 11,
                  top: isFirst ? 7 : 0,
                  bottom: isLast ? 7 : 0,
                  child: Container(
                    width: 3,
                    color: (isFirst && isLast) ? Colors.transparent : trilho,
                  ),
                ),
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: cor,
                        border: Border.all(color: Colors.white, width: 2),
                        boxShadow: [
                          BoxShadow(
                            color: cor.withValues(alpha: 0.45),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 16),
              child: _cartaoEvento(
                context,
                theme,
                df,
                narrow,
                h,
                mov,
                cor,
                setoresTitulosPastas,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _faixaTransferenciaPastas(
    ThemeData theme,
    LiminarHistoricoBlocoVisual vis,
    List<LiminarSetor> setores,
  ) {
    final o = vis.pastaOrigemTransferencia;
    final d = vis.pastaDestinoTransferencia;
    if (o == null || d == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
              child:
                  _seloPastaTransferencia(theme, o, setores, origem: true)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Icon(
              Icons.arrow_forward_rounded,
              color: theme.colorScheme.primary,
              size: 26,
            ),
          ),
          Expanded(
              child:
                  _seloPastaTransferencia(theme, d, setores, origem: false)),
        ],
      ),
    );
  }

  Widget _seloPastaTransferencia(
    ThemeData theme,
    int pastaNum,
    List<LiminarSetor> setores, {
    required bool origem,
  }) {
    final recebe = !origem;
    final ref = LiminarPastasCatalog.refPorNumero(pastaNum);
    final titulo = ref?.tituloParaExibicao(setores) ?? 'Pasta $pastaNum';
    final sub = ref != null
        ? '${ref.tipoBadge} · ref. ${ref.setorEncaminhamentoResolvido(setores)}'
        : '';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: recebe
            ? theme.colorScheme.primaryContainer.withValues(alpha: 0.72)
            : theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: recebe
              ? theme.colorScheme.primary.withValues(alpha: 0.5)
              : theme.colorScheme.outlineVariant,
          width: recebe ? 2 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            origem ? 'Origem (envia)' : 'Destino (recebe)',
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w800,
              color: recebe
                  ? theme.colorScheme.primary
                  : theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            titulo,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w900,
              letterSpacing: 0.2,
              height: 1.2,
            ),
          ),
          if (sub.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              sub,
              style: theme.textTheme.labelSmall?.copyWith(
                color: recebe
                    ? theme.colorScheme.onPrimaryContainer
                        .withValues(alpha: 0.95)
                    : theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
                height: 1.2,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _cartaoEvento(
    BuildContext context,
    ThemeData theme,
    DateFormat df,
    bool narrow,
    HistoricoAlteracaoLiminar h,
    _IndicadorMovimento? mov,
    Color corFaixa,
    List<LiminarSetor> setoresTitulosPastas,
  ) {
    final vis = liminarHistoricoBlocoVisualDe(h);
    final cat = _categoriaChip(h.campo);
    final titulo = _tituloAmigavel(h);
    final linhasDet = h.campo == 'atendimento.transferir_pasta'
        ? h.detalhes
            .where((d) =>
                !historicoDetalheEhPastaOrigemOuDestinoTransferencia(d))
            .toList()
        : h.detalhes;
    final temDet = linhasDet.isNotEmpty;
    final mostrarResumo = _mostrarBlocoResumoValor(h, temDet);
    final destaqueSecretario = _citaSecretarioSaude(h);
    const corDestaque = Color(0xFFB45309);
    const fundoDestaque = Color(0xFFFFFBEB);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: destaqueSecretario ? fundoDestaque : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: destaqueSecretario
              ? corDestaque.withValues(alpha: 0.6)
              : const Color(0xFFCBD5E1).withValues(alpha: 0.85),
          width: destaqueSecretario ? 1.4 : 1,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x140F172A),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 6,
              color: corFaixa,
            ),
            Expanded(
              child: Stack(
                clipBehavior: Clip.hardEdge,
                children: [
                  Positioned.fill(
                    child: IgnorePointer(
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: Transform.rotate(
                          angle: -0.42,
                          child: Opacity(
                            opacity: 0.07,
                            child: Text(
                              vis.textoMarcaDagua,
                              style: TextStyle(
                                fontSize: narrow ? 26 : 32,
                                fontWeight: FontWeight.w900,
                                color: corFaixa,
                                height: 1,
                              ),
                              textAlign: TextAlign.right,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                    if (mov != null) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        decoration: BoxDecoration(
                          color: mov.corFundo,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: mov.corPrimaria.withValues(alpha: 0.22)),
                        ),
                        child: Row(
                          children: [
                            Icon(mov.icone, size: 20, color: mov.corPrimaria),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                mov.rotulo,
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: mov.corPrimaria,
                                  fontWeight: FontWeight.w800,
                                  height: 1.2,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    if (vis.exibirFaixaTransferencia)
                      _faixaTransferenciaPastas(theme, vis, setoresTitulosPastas),
                    if (h.campo == 'atendimento.transferir_pasta') ...[
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEFF6FF),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFF93C5FD)),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.compare_arrows,
                                size: 20, color: Color(0xFF1D4ED8)),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Tramitação entre setores: o quadro acima indica origem (envia) e destino (recebe). '
                                'A sigla corresponde ao setor de referência da pasta no fluxo (ex.: ATCRUE para procedimentos, '
                                'NAJ para a pasta de especialidade). Veja o item e as pastas nos detalhes abaixo.',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  height: 1.38,
                                  color: const Color(0xFF1E3A5F),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (destaqueSecretario)
                          Chip(
                            label: const Text(
                              'Secretário de Saúde',
                              style:
                                  TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            visualDensity: VisualDensity.compact,
                            backgroundColor: corDestaque.withValues(alpha: 0.16),
                            side: BorderSide(color: corDestaque.withValues(alpha: 0.5)),
                          ),
                        Chip(
                          label: Text(
                            cat,
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          visualDensity: VisualDensity.compact,
                          backgroundColor: corFaixa.withValues(alpha: 0.12),
                          side: BorderSide(color: corFaixa.withValues(alpha: 0.35)),
                        ),
                        Text(
                          df.format(h.quando.toLocal()),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (vis.exibirCheckCumprimento) ...[
                          Padding(
                            padding: const EdgeInsets.only(top: 2, right: 8),
                            child: Icon(
                              Icons.check_circle_rounded,
                              size: 26,
                              color: Colors.green.shade700,
                            ),
                          ),
                        ],
                        Expanded(
                          child: Text(
                            titulo,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              height: 1.25,
                              color: const Color(0xFF0F172A),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Quem registrou: ${h.usuario.trim().isEmpty ? '—' : h.usuario.trim()}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: const Color(0xFF64748B),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (h.campo == 'cadastro.edicao') ...[
                      const SizedBox(height: 8),
                      SelectableText(
                        h.valorNovo,
                        style: theme.textTheme.bodySmall?.copyWith(height: 1.45),
                      ),
                    ] else if (mostrarResumo) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: SelectableText(
                          h.campo == 'atendimento.transferir_pasta'
                              ? _textoResumoTransferenciaItem(
                                  h, vis, setoresTitulosPastas)
                              : (h.valorNovo.trim().isEmpty ? '—' : h.valorNovo.trim()),
                          style: theme.textTheme.bodySmall?.copyWith(height: 1.45),
                        ),
                      ),
                    ],
                    if (linhasDet.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(
                        _rotuloSecaoDetalhes(h),
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF1E3A5F),
                        ),
                      ),
                      const SizedBox(height: 8),
                      for (final d in linhasDet) ...[
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: _detalheHistoricoLinha(
                            context: context,
                            theme: theme,
                            df: df,
                            narrow: narrow,
                            h: h,
                            d: d,
                            liminar: liminar,
                            repo: repo,
                            usuarioLogado: usuarioLogado,
                            somenteLeitura: somenteLeitura,
                            onDepoisAlteracaoHistorico:
                                onDepoisAlteracaoHistorico,
                          ),
                        ),
                      ],
                    ],
                  ],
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

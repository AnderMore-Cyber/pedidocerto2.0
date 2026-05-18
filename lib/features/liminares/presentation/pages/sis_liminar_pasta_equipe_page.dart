import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../../../modules/usuarios/models/usuario_model.dart';
import '../../../../modules/usuarios/repositories/usuario_repository.dart';
import '../../data/liminares_repository.dart';
import '../../domain/liminar_assessoramento_pastas.dart';
import '../../domain/liminar_atendimento_item.dart';
import '../../domain/liminar_busca_normalizar.dart';
import '../../domain/liminar_fluxo_pasta.dart';
import '../../domain/liminar_models.dart';
import '../../domain/liminar_pasta_equipe_kpi.dart';
import '../../domain/liminar_rules.dart';
import '../../domain/sis_liminar_visibilidade.dart';
import '../../data/sis_liminar_acesso_efetivo.dart';
import '../sis_liminar_theme.dart';
import '../widgets/sis_liminar_ajuda_campo.dart';

/// Origem da abertura: define se a tela foca assessores, responsáveis ou a equipe completa.
enum SisLiminarPastaEquipeContexto {
  /// Painel de assessoramento / rotas sem atalho: mostra setor, responsáveis e assessores.
  equipeCompleta,

  /// Menu lateral «Pastas» (vínculo como assessor da pasta).
  focoAssessoresPasta,

  /// Menu lateral «Setores» (vínculo como responsável pelo setor).
  focoResponsaveisSetor,
}

String? _nomeUsuario(List<UsuarioModel> usuarios, String? id) {
  if (id == null || id.isEmpty) return null;
  for (final u in usuarios) {
    if (u.id == id) return u.nome;
  }
  return null;
}

Widget _chipNaturezaCadastroLiminar(Liminar l) {
  final n = l.naturezaEnum;
  final extraj = n == NaturezaLiminar.extrajudicial;
  final fg = extraj ? Colors.deepPurple.shade900 : Colors.blue.shade900;
  final bg = extraj ? Colors.deepPurple.shade50 : Colors.blue.shade50;
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: fg.withValues(alpha: 0.35)),
    ),
    child: Text(
      n.labelPt,
      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: fg),
    ),
  );
}

LiminarTrilhaPasta? _trilhaPara(Liminar l, PastaAssessoramentoRef pasta) {
  for (final t in l.fluxoPastas) {
    if (t.pasta == pasta) return t;
  }
  return null;
}

/// Chave estável para agrupar: id do assessor ou buckets especiais.
String _chaveAgrupamento(Liminar l, PastaAssessoramentoRef pasta) {
  final t = _trilhaPara(l, pasta);
  if (t == null) return '__sem__';
  if (t.definirAssessorPastaDepois) return '__definir__';
  final id = t.assessorDirecionadoUsuarioId?.trim();
  if (id != null && id.isNotEmpty) return id;
  return '__sem__';
}

String _rotuloAgrupamento(String chave, List<UsuarioModel> usuarios) {
  switch (chave) {
    case '__definir__':
      return 'Definir assessor depois';
    case '__sem__':
      return 'Sem direcionamento no cadastro';
    default:
      return _nomeUsuario(usuarios, chave) ?? chave;
  }
}

String _resumoObjetoLiminar(Liminar l) {
  final itens = resumoProcedimentosColuna(l.atendimentoItens).trim();
  if (itens.isNotEmpty) {
    return itens.length > 220 ? '${itens.substring(0, 217)}…' : itens;
  }
  final p = l.procedimento.trim();
  if (p.isNotEmpty) return p;
  return NaturezaLiminar.fromDb(l.natureza).labelPt;
}

({
  String tituloStatus,
  IconData iconeStatus,
  Color faixaBg,
  Color faixaFg,
  Color corpoBg,
  Color bordaCartao,
}) _temaVisualCartaoLiminarNaPasta(
  Liminar l,
  DateTime agora,
  PastaAssessoramentoRef pasta,
) {
  final st = statusParaExibicao(l, agora);
  if (st == StatusLiminar.cumprida) {
    return (
      tituloStatus: 'Liminar cumprida',
      iconeStatus: Icons.check_circle_rounded,
      faixaBg: Colors.green.shade100,
      faixaFg: Colors.green.shade900,
      corpoBg: Colors.green.shade50.withValues(alpha: 0.82),
      bordaCartao: Colors.green.shade200,
    );
  }
  if (_competenciaPastaCumpridaAguardaOutras(l, pasta)) {
    return (
      tituloStatus: 'Competência cumprida nesta pasta — aguardando outras',
      iconeStatus: Icons.hourglass_bottom_rounded,
      faixaBg: Colors.indigo.shade100,
      faixaFg: Colors.indigo.shade900,
      corpoBg: Colors.indigo.shade50.withValues(alpha: 0.72),
      bordaCartao: Colors.indigo.shade200,
    );
  }
  if (st == StatusLiminar.emCumprimento) {
    return (
      tituloStatus: 'Em cumprimento',
      iconeStatus: Icons.sync_rounded,
      faixaBg: Colors.deepPurple.shade50,
      faixaFg: Colors.deepPurple.shade900,
      corpoBg: Colors.deepPurple.shade50.withValues(alpha: 0.48),
      bordaCartao: Colors.deepPurple.shade200,
    );
  }
  if (st == StatusLiminar.emCumprimentoParcial) {
    return (
      tituloStatus: 'Em cumprimento parcial',
      iconeStatus: Icons.sync_disabled_rounded,
      faixaBg: Colors.orange.shade100,
      faixaFg: Colors.orange.shade900,
      corpoBg: Colors.orange.shade50.withValues(alpha: 0.72),
      bordaCartao: Colors.orange.shade200,
    );
  }
  if (st == StatusLiminar.atrasada) {
    return (
      tituloStatus: 'Atrasada',
      iconeStatus: Icons.warning_rounded,
      faixaBg: Colors.red.shade100,
      faixaFg: Colors.red.shade900,
      corpoBg: Colors.red.shade50.withValues(alpha: 0.78),
      bordaCartao: Colors.red.shade200,
    );
  }
  if (st == StatusLiminar.aguardandoManifestacao) {
    return (
      tituloStatus: 'Aguardando manifestação',
      iconeStatus: Icons.chat_bubble_outline_rounded,
      faixaBg: Colors.blueGrey.shade100,
      faixaFg: Colors.blueGrey.shade900,
      corpoBg: Colors.grey.shade50,
      bordaCartao: Colors.blueGrey.shade200,
    );
  }
  final pf = l.prazoFinal;
  if (pf != null) {
    final sem = semaforoPrazo(pf, agora);
    if (sem == 'vermelho') {
      return (
        tituloStatus: 'A cumprir · prazo crítico',
        iconeStatus: Icons.schedule_rounded,
        faixaBg: Colors.orange.shade100,
        faixaFg: Colors.orange.shade900,
        corpoBg: Colors.orange.shade50.withValues(alpha: 0.68),
        bordaCartao: Colors.orange.shade300,
      );
    }
    if (sem == 'amarelo') {
      return (
        tituloStatus: 'A cumprir · prazo próximo',
        iconeStatus: Icons.schedule_rounded,
        faixaBg: Colors.amber.shade100,
        faixaFg: Colors.amber.shade900,
        corpoBg: Colors.amber.shade50.withValues(alpha: 0.58),
        bordaCartao: Colors.amber.shade300,
      );
    }
  }
  return (
    tituloStatus: 'A cumprir',
    iconeStatus: Icons.schedule_rounded,
    faixaBg: Colors.lightBlue.shade50,
    faixaFg: Colors.blue.shade900,
    corpoBg: Colors.blue.shade50.withValues(alpha: 0.38),
    bordaCartao: Colors.blue.shade200,
  );
}

Widget _colunaRotuloValorListaPasta(String rotulo, String valor) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        rotulo,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: Colors.grey.shade600,
        ),
      ),
      const SizedBox(height: 6),
      Text(
        valor,
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w900,
          color: Color(0xFF0F172A),
          height: 1.25,
        ),
      ),
    ],
  );
}

/// Cartão de liminar na lista da pasta — layout alinhado ao mock executivo (faixa de status + corpo responsivo).
Widget _cartaoLiminarListaPasta({
  required BuildContext context,
  required ThemeData theme,
  required Liminar l,
  required DateTime agora,
  required PastaAssessoramentoRef pasta,
  required DateFormat dfData,
  required DateFormat dfDataHora,
  required bool destaqueAssessor,
  required VoidCallback onAbrir,
}) {
  final tema = _temaVisualCartaoLiminarNaPasta(l, agora, pasta);
  final mov = _ultimaMovimentacaoNaPasta(l, pasta);
  final st = statusParaExibicao(l, agora);

  return Material(
    color: Colors.white,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: BorderSide(
        color: destaqueAssessor ? Colors.amber.shade700 : tema.bordaCartao,
        width: destaqueAssessor ? 2.5 : 1,
      ),
    ),
    elevation: 0,
    child: InkWell(
      onTap: onAbrir,
      child: LayoutBuilder(
        builder: (context, c) {
          final narrow = c.maxWidth < 460;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                color: tema.faixaBg,
                child: Row(
                  children: [
                    Icon(tema.iconeStatus, color: tema.faixaFg, size: 24),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        tema.tituloStatus,
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 14,
                          color: tema.faixaFg,
                          height: 1.25,
                        ),
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: tema.faixaFg.withValues(alpha: 0.55),
                      size: 22,
                    ),
                  ],
                ),
              ),
              Container(
                width: double.infinity,
                color: tema.corpoBg,
                padding: const EdgeInsets.fromLTRB(16, 14, 12, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (l.protocoloRegistro?.trim().isNotEmpty == true) ...[
                      Text(
                        'Protocolo de registro',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Colors.grey.shade600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: SelectableText(
                              l.protocoloRegistro!.trim(),
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                                color: Colors.grey.shade900,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Copiar protocolo',
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                                minWidth: 36, minHeight: 36),
                            icon: Icon(Icons.copy_outlined,
                                size: 20, color: Colors.grey.shade700),
                            onPressed: () {
                              Clipboard.setData(ClipboardData(
                                  text: l.protocoloRegistro!.trim()));
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Protocolo copiado'),
                                  behavior: SnackBarBehavior.floating,
                                  duration: Duration(seconds: 2),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                    ],
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _chipNaturezaCadastroLiminar(l),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Nº da liminar',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    SelectableText(
                      l.numeroParaCartoesLista,
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 17,
                        letterSpacing: -0.35,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    if (destaqueAssessor) ...[
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: Colors.amber.shade100.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.amber.shade800),
                        ),
                        child: Text(
                          'Aguarda ação do assessor nesta pasta',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            color: Colors.amber.shade900,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    Text(
                      l.nomePacientesParaListagens,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w900,
                        color: const Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      l.comarca.trim().isEmpty
                          ? 'Comarca não informada'
                          : 'Comarca ${l.comarca.trim()}',
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade700,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Objeto',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _resumoObjetoLiminar(l),
                      maxLines: narrow ? 6 : 4,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.45,
                        color: Colors.grey.shade900,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (narrow) ...[
                      _colunaRotuloValorListaPasta(
                        'Prazo',
                        l.prazoFinal != null
                            ? dfData.format(l.prazoFinal!)
                            : '—',
                      ),
                      const SizedBox(height: 14),
                      _colunaRotuloValorListaPasta(
                          'Prioridade', l.prioridade.labelPt),
                    ] else
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: _colunaRotuloValorListaPasta(
                              'Prazo',
                              l.prazoFinal != null
                                  ? dfData.format(l.prazoFinal!)
                                  : '—',
                            ),
                          ),
                          Expanded(
                            child: _colunaRotuloValorListaPasta(
                                'Prioridade', l.prioridade.labelPt),
                          ),
                        ],
                      ),
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        'Situação: ${st.labelPt}',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ),
                    if (mov != null) ...[
                      Divider(
                          height: 28,
                          thickness: 1,
                          color: Colors.grey.shade300),
                      Text(
                        'Última movimentação',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: Colors.grey.shade600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${mov.papelPt}'
                        '${mov.operadorNome != null ? ' · ${mov.operadorNome}' : ''}\n'
                        '${dfDataHora.format(mov.quando.toLocal())}\n'
                        '${mov.resumoPt}',
                        maxLines: 6,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.45,
                          fontWeight: FontWeight.w700,
                          color: Colors.indigo.shade900,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}

/// Carga de trabalho nesta competência (`statusParaExibicao`).
class _KpiCargaCompetencia {
  const _KpiCargaCompetencia({
    required this.total,
    required this.cumpridas,
    required this.emAtraso,
  });

  final int total;
  final int cumpridas;
  final int emAtraso;

  int get percentualCumpridas =>
      total <= 0 ? 0 : ((100 * cumpridas / total).round());
}

_KpiCargaCompetencia _kpisLiminarLista(
  Iterable<Liminar> lista,
  DateTime agora,
) {
  var total = 0;
  var cumpridas = 0;
  var atrasadas = 0;
  for (final l in lista) {
    total++;
    final st = statusParaExibicao(l, agora);
    if (st == StatusLiminar.cumprida) cumpridas++;
    if (st == StatusLiminar.atrasada) atrasadas++;
  }
  return _KpiCargaCompetencia(
    total: total,
    cumpridas: cumpridas,
    emAtraso: atrasadas,
  );
}

List<Liminar> _liminaresDirecionadasAoAssessor(
  List<Liminar> liminares,
  PastaAssessoramentoRef pasta,
  String usuarioId,
) =>
    liminares.where((l) => _chaveAgrupamento(l, pasta) == usuarioId).toList();

/// Indica que a competência já envolveu o setor (além do assessor), para KPI de responsáveis
/// quando não há citação explícita no último envio.
bool _setorJaEngajadoNaTrilha(LiminarTrilhaPasta t) {
  if (t.encaminhouAoSetorEm != null) return true;
  if (t.tramiteUltimoEnvioAoSetorEm != null) return true;
  if (t.setorRecebeuEm != null) return true;
  if (t.setorManifestouEm != null) return true;
  final p = t.tramitePendencia?.trim().toLowerCase();
  if (p == 'setor') return true;
  return false;
}

/// Filas do responsável: somente quando ele é destinatário explícito no último envio ao setor.
/// Sem destinatários explícitos, a carga «do setor» fica só no bloco consolidado acima — não se
/// replica em cada cartão (evita o mesmo total para todos os responsáveis). Exceção: se só há
/// um responsável cadastrado, a fila compartilhada conta para ele.
List<Liminar> _liminaresNaFilaDoResponsavelSetor(
  List<Liminar> recorte,
  PastaAssessoramentoRef pasta,
  String usuarioId,
  LiminarSetor? setorPasta,
) {
  if (setorPasta == null) return const [];
  final uid = usuarioId.trim();
  if (uid.isEmpty) return const [];
  final idsCad = setorPasta.responsaveisSetorUsuarioIds
      .map((x) => x.trim())
      .where((x) => x.isNotEmpty)
      .toList();
  if (!idsCad.contains(uid)) return const [];

  final out = <Liminar>[];
  for (final l in recorte) {
    final t = _trilhaPara(l, pasta);
    if (t == null) continue;
    final dest = t.tramiteUltimoEnvioDestinatariosResponsavelIds
        .map((x) => x.trim())
        .where((x) => x.isNotEmpty)
        .toSet();

    final bool conta;
    if (dest.isNotEmpty) {
      conta = dest.contains(uid);
    } else if (idsCad.length == 1 && idsCad.first == uid) {
      final setorMobilizado = t.tramiteUltimoEnvioVisivelTodosSetor != false ||
          _setorJaEngajadoNaTrilha(t);
      conta = setorMobilizado;
    } else {
      conta = false;
    }
    if (conta) out.add(l);
  }
  return out;
}

Widget _kpiNumerosCompetenciaLeitura(
  _KpiCargaCompetencia k, {
  bool compactar = false,
  WrapAlignment wrapAlignment = WrapAlignment.start,
}) {
  final fsTitulo = compactar ? 8.5 : 10.0;
  final fsValor = compactar ? 12.0 : 14.0;
  Widget statChip(String titulo, String valor, Color cor) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compactar ? 6 : 10,
        vertical: compactar ? 4 : 6,
      ),
      decoration: BoxDecoration(
        color: cor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: cor.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            titulo,
            style: TextStyle(
              fontSize: fsTitulo,
              fontWeight: FontWeight.w600,
              color: Colors.grey.shade700,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            valor,
            style: TextStyle(
              fontSize: fsValor,
              fontWeight: FontWeight.w800,
              color: cor.withValues(alpha: 0.95),
            ),
          ),
        ],
      ),
    );
  }

  final gap = compactar ? 6.0 : 10.0;
  return Wrap(
    spacing: gap,
    runSpacing: compactar ? 4 : gap,
    alignment: wrapAlignment,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      statChip('Total', '${k.total}', SisLiminarTheme.primaryBlue),
      statChip('Cumpridas', '${k.cumpridas}', SisLiminarTheme.success),
      statChip('Em atraso', '${k.emAtraso}', SisLiminarTheme.danger),
      statChip(
          '% cumpr.', '${k.percentualCumpridas}%', Colors.blueGrey.shade700),
    ],
  );
}

/// Esta pasta já registrou cumprimento nesta competência; ainda há outra pasta no fluxo sem cumprimento.
bool _competenciaPastaCumpridaAguardaOutras(
  Liminar l,
  PastaAssessoramentoRef pasta,
) {
  if (l.fluxoPastas.isEmpty) return false;
  final t = _trilhaPara(l, pasta);
  if (t == null || t.situacaoCumprimento != SituacaoGeralLiminar.cumprido) {
    return false;
  }
  for (final tr in l.fluxoPastas) {
    if (tr.situacaoCumprimento != SituacaoGeralLiminar.cumprido) {
      return true;
    }
  }
  return false;
}

/// Último marco ou comunicação registrada **nesta pasta** (assessor da pasta vs responsável do setor).
({DateTime quando, String papelPt, String resumoPt, String? operadorNome})?
    _ultimaMovimentacaoNaPasta(
  Liminar l,
  PastaAssessoramentoRef pasta,
) {
  LiminarTrilhaPasta? trilha;
  for (final t in l.fluxoPastas) {
    if (t.pasta.numero == pasta.numero) {
      trilha = t;
      break;
    }
  }
  final candidatos =
      <({DateTime q, String papel, String resumo, String? operador})>[];
  void add(DateTime? dt, String papel, String resumo, [String? operador]) {
    if (dt == null) return;
    final r = resumo.trim();
    candidatos.add((
      q: dt,
      papel: papel,
      resumo: r.isEmpty ? 'Registro no sistema' : r,
      operador: operador?.trim().isEmpty ?? true ? null : operador!.trim(),
    ));
  }

  if (trilha != null) {
    final t = trilha;
    add(t.assessorVisualizouEm, 'Assessor da pasta',
        'Leitura / abertura pelo assessor da pasta');
    add(t.encaminhouAoSetorEm, 'Assessor da pasta', 'Encaminhamento ao setor');
    add(t.informouAssessorDaPastaEm, 'Assessor da pasta',
        'Definição / informação do assessor da pasta');
    add(t.tramiteUltimoEnvioAoSetorEm, 'Assessor da pasta',
        'Envio ao setor (trâmite)');
    add(t.tramiteSolicitacaoAoAssessorEm, 'Responsável do setor',
        'Solicitação ao assessor (trâmite)');
    add(t.setorRecebeuEm, 'Responsável do setor',
        'Setor registrou recebimento');
    add(t.setorManifestouEm, 'Responsável do setor', 'Manifestação do setor');
    add(t.retornouAoAssessorEm, 'Responsável do setor',
        'Devolução ao assessor da pasta');
    add(t.tramiteUltimoRetornoAoAssessorEm, 'Responsável do setor',
        'Retorno ao assessor (trâmite)');
    add(t.fornecerRegistradoEm, 'Responsável do setor',
        'Registro operacional (fornecimento / estoque)');
    add(t.certidaoGeradaOperacionalEm, 'Responsável do setor',
        'Certidão operacional');
    add(t.manifestacaoAutosSpaEm, 'Responsável do setor',
        'Manifestação nos autos');
    add(t.cotacaoPrivadaEm, 'Responsável do setor', 'Cotação rede privada');
    add(t.empenhoRegistradoEm, 'Responsável do setor', 'Empenho registrado');
    add(t.depositoRegistradoEm, 'Responsável do setor', 'Depósito registrado');
    add(t.desfechoPacienteEm, 'Responsável do setor', 'Desfecho do paciente');
    add(t.manifestacaoCumprimentoParcialEm, 'Responsável do setor',
        'Manifestação de cumprimento parcial');
    add(t.cumprimentoRegistradoEm, 'Responsável do setor',
        'Cumprimento registrado nesta pasta');
    for (final c in t.comunicacaoLog) {
      final papel = c.papel.toLowerCase().trim() == 'assessor'
          ? 'Assessor da pasta'
          : 'Responsável do setor';
      var txt = c.texto.trim();
      if (txt.length > 100) txt = '${txt.substring(0, 97)}…';
      add(c.quando, papel, txt.isEmpty ? 'Comunicação registrada' : txt,
          c.usuarioNome);
    }
  }

  final prefix = 'tramite.pasta.${pasta.numero}.';
  for (final h in l.historico) {
    final campo = h.campo;
    if (campo.startsWith(prefix)) {
      final papel = _papelUltimaMovPorCampoHistorico(campo);
      var vn = h.valorNovo.trim();
      if (vn.length > 120) vn = '${vn.substring(0, 117)}…';
      add(h.quando, papel, vn.isEmpty ? campo : vn, h.usuario);
    }
  }

  if (candidatos.isEmpty) return null;
  candidatos.sort((a, b) => a.q.compareTo(b.q));
  final u = candidatos.last;
  return (
    quando: u.q,
    papelPt: u.papel,
    resumoPt: u.resumo,
    operadorNome: u.operador,
  );
}

String _papelUltimaMovPorCampoHistorico(String campo) {
  final c = campo.toLowerCase();
  if (c.contains('setor_para_assessor') ||
      c.contains('setor_inicio_sem_envio')) {
    return 'Responsável do setor';
  }
  if (c.contains('notificar_assessor') ||
      c.contains('assessor_para_setor') ||
      c.contains('envio_assessor')) {
    return 'Assessor da pasta';
  }
  return 'Responsável do setor';
}

enum _FiltroPrazo { todos, venceEm7Dias, vencidas }

/// Tela ao aprofundar uma pasta no painel: equipe, direcionamento e liminares (visão gerencial).
class SisLiminarPastaEquipePage extends StatefulWidget {
  const SisLiminarPastaEquipePage({
    super.key,
    required this.repo,
    required this.pasta,
    required this.onAbrirLiminar,
    this.incorporadaNoShell = false,
    this.usuarioLogado,
    this.acessoPastas,
    this.contextoAbertura = SisLiminarPastaEquipeContexto.equipeCompleta,
    this.setoresTitulosPastas = const [],
    this.subpastaFolhaIdFiltro,
    this.bannerSubpastaTitulo,
  });

  final LiminaresRepository repo;
  final PastaAssessoramentoRef pasta;
  final void Function(String liminarId) onAbrirLiminar;

  /// Quando verdadeiro, não exibe [Scaffold]/AppBar (conteúdo embutido no [SisLiminarShell]).
  final bool incorporadaNoShell;

  /// Para checagem de acesso por pasta (assessor/responsável vs gerente/admin).
  final UsuarioModel? usuarioLogado;

  /// Vínculo e visão ampla após simulação (admin) ou perfil efetivo.
  final SisLiminarAcessoEfetivo? acessoPastas;

  /// Pastas (assessor) vs Setores (responsável) no shell alteram o recorte da equipe exibida.
  final SisLiminarPastaEquipeContexto contextoAbertura;

  /// Cache opcional para título do AppBar (ex.: já carregado no shell); senão cai no rótulo do catálogo.
  final List<LiminarSetor> setoresTitulosPastas;

  /// Quando não nulo, a lista de competência exibe só liminares cuja trilha tem esta folha.
  final String? subpastaFolhaIdFiltro;

  /// Texto opcional exibido no topo quando [subpastaFolhaIdFiltro] está ativo.
  final String? bannerSubpastaTitulo;

  @override
  State<SisLiminarPastaEquipePage> createState() =>
      _SisLiminarPastaEquipePageState();
}

class _SisLiminarPastaEquipePageState extends State<SisLiminarPastaEquipePage> {
  final _busca = TextEditingController();
  final _buscaEquipe = TextEditingController();
  StatusLiminar? _filtroStatus;
  _FiltroPrazo _filtroPrazo = _FiltroPrazo.todos;
  String? _filtroAssessorChave;

  /// Natureza no cadastro: quando verdadeiro, todo o recorte (painel, equipe, lista) usa só extrajudiciais.
  bool _filtroSomenteExtrajudicial = false;

  static const int _kLimPorPaginaListaPasta = 25;

  /// Lista agrupada por assessor (abaixo dos filtros): página 0-based.
  int _paginaListaPastaEquipe = 0;

  /// Em modo edição, liminares desta pasta só entram em memória após «Aplicar filtros e carregar».
  bool _dadosCompetenciaCarregados = false;
  List<Liminar>? _cacheLiminaresNaPasta;
  DateTime? _kpiEnvelopeGeradoEmUtc;

  /// Evita agendar várias vezes o carregamento automático no shell.
  bool _autoCargaShellAgendada = false;

  /// Carregado uma vez — não recriar o [Future] a cada [setState] (evita piscar a página).
  Future<({List<LiminarSetor> setores, List<UsuarioModel> usuarios})>?
      _futureSetoresUsuarios;

  Future<({List<LiminarSetor> setores, List<UsuarioModel> usuarios})>
      _fetchSetoresUsuarios() async {
    final setores =
        await widget.repo.listarSetoresLiminar(apenasAtivos: true);
    final usuarios = await UsuarioRepository().getUsuarios();
    return (setores: setores, usuarios: usuarios);
  }

  @override
  void initState() {
    super.initState();
    _futureSetoresUsuarios = _fetchSetoresUsuarios();
  }

  @override
  void didUpdateWidget(covariant SisLiminarPastaEquipePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.repo != widget.repo) {
      _futureSetoresUsuarios = _fetchSetoresUsuarios();
    }
    if (oldWidget.pasta.numero != widget.pasta.numero ||
        oldWidget.contextoAbertura != widget.contextoAbertura ||
        oldWidget.subpastaFolhaIdFiltro != widget.subpastaFolhaIdFiltro) {
      _dadosCompetenciaCarregados = false;
      _cacheLiminaresNaPasta = null;
      _kpiEnvelopeGeradoEmUtc = null;
      _paginaListaPastaEquipe = 0;
      _autoCargaShellAgendada = false;
    }
  }

  bool _liminarPassaFiltroSubpasta(Liminar l) {
    final want = widget.subpastaFolhaIdFiltro?.trim();
    if (want == null || want.isEmpty) return true;
    final t = _trilhaPara(l, widget.pasta);
    final id = t?.subpastaFolhaId?.trim();
    return id == want;
  }

  void _carregarRecorteCompetencia() {
    final agora = DateTime.now();
    final snap = widget.repo.all
        .where(
          (l) =>
              pastasAssessoramentoParaLiminar(l).contains(widget.pasta) &&
              _liminarPassaFiltroSubpasta(l),
        )
        .toList()
      ..sort((a, b) => _compareUrg(a, b, agora));
    setState(() {
      _cacheLiminaresNaPasta = snap;
      _dadosCompetenciaCarregados = true;
      _kpiEnvelopeGeradoEmUtc = DateTime.now().toUtc();
      _paginaListaPastaEquipe = 0;
    });
  }

  @override
  void dispose() {
    _busca.dispose();
    _buscaEquipe.dispose();
    super.dispose();
  }

  bool _passaPrazo(Liminar l, DateTime agora) {
    switch (_filtroPrazo) {
      case _FiltroPrazo.todos:
        return true;
      case _FiltroPrazo.vencidas:
        return statusParaExibicao(l, agora) == StatusLiminar.atrasada;
      case _FiltroPrazo.venceEm7Dias:
        final pf = l.prazoFinal;
        if (pf == null) return false;
        final hoje = DateTime(agora.year, agora.month, agora.day);
        final lim = hoje.add(const Duration(days: 7));
        final d = DateTime(pf.year, pf.month, pf.day);
        return !d.isBefore(hoje) && !d.isAfter(lim);
    }
  }

  /// Busca, prazo, direcionamento e natureza (cadastro) — **sem** filtro de status (para KPIs estáveis).
  List<Liminar> _filtrarExcetoStatus(List<Liminar> todos, DateTime agora) {
    final q = _busca.text.trim().toLowerCase();
    var out = todos;
    if (q.isNotEmpty) {
      out = out.where((l) {
        final pj = l.processoJudicial.trim().toLowerCase();
        final ps = l.processoSigadoc.trim().toLowerCase();
        final np = l.nomePacientesParaListagens.trim().toLowerCase();
        return pj.contains(q) || ps.contains(q) || np.contains(q);
      }).toList();
    }
    out = out.where((l) => _passaPrazo(l, agora)).toList();
    if (_filtroAssessorChave != null && _filtroAssessorChave!.isNotEmpty) {
      out = out
          .where(
              (l) => _chaveAgrupamento(l, widget.pasta) == _filtroAssessorChave)
          .toList();
    }
    if (_filtroSomenteExtrajudicial) {
      out = out
          .where((l) =>
              NaturezaLiminar.fromDb(l.natureza) ==
              NaturezaLiminar.extrajudicial)
          .toList();
    }
    return out;
  }

  List<Liminar> _aplicarFiltroStatusSomente(
      List<Liminar> lista, DateTime agora) {
    if (_filtroStatus == null) return lista;
    return lista
        .where((l) => statusParaExibicao(l, agora) == _filtroStatus)
        .toList();
  }

  void _limparFiltroStatus() {
    setState(() {
      _filtroStatus = null;
      _paginaListaPastaEquipe = 0;
    });
  }

  void _alternarFiltroStatusChip(StatusLiminar status) {
    setState(() {
      _paginaListaPastaEquipe = 0;
      if (_filtroStatus == status) {
        _filtroStatus = null;
      } else {
        _filtroStatus = status;
      }
    });
  }

  /// Filtro «Direcionamento (cadastro)»: toque na linha do assessor liga/desliga; mesma chave = limpa.
  void _alternarFiltroAssessorChave(String chave) {
    setState(() {
      _paginaListaPastaEquipe = 0;
      if (_filtroAssessorChave == chave) {
        _filtroAssessorChave = null;
      } else {
        _filtroAssessorChave = chave;
      }
    });
  }

  String _textoIntroEncaminhamento() {
    switch (widget.contextoAbertura) {
      case SisLiminarPastaEquipeContexto.focoAssessoresPasta:
        return 'Aberta pelo menu Pastas (vínculo como assessor da competência). '
            'Só são listados os assessores e a carga vinculada ao direcionamento no cadastro da liminar — '
            'é a mesma lógica da pasta que o assessor usa para ver o que está com ele.';
      case SisLiminarPastaEquipeContexto.focoResponsaveisSetor:
        return 'Aberta pelo menu Setores (vínculo como responsável). '
            'O bloco superior consolida o setor; cada responsável mostra apenas liminares em que foi '
            'indicado como destinatário no encaminhamento ao setor. Itens só «visíveis ao setor» sem '
            'nome aparecem no total consolidado, sem repetir o mesmo número em cada pessoa.';
      case SisLiminarPastaEquipeContexto.equipeCompleta:
        return 'Notificações ao salvar/enviar usam assessores e responsáveis cadastrados no setor. '
            'Abaixo: total do setor, fila por responsável (quando há destinatário explícito) e por assessor '
            '(direcionamento no cadastro).';
    }
  }

  Widget _kpiChipInterativo({
    required String titulo,
    required int valor,
    required Color cor,
    required bool selecionado,
    required VoidCallback onTap,
    bool habilitado = true,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: habilitado ? onTap : null,
        borderRadius: BorderRadius.circular(8),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          decoration: BoxDecoration(
            color: cor.withValues(alpha: selecionado ? 0.22 : 0.12),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: cor.withValues(alpha: selecionado ? 0.9 : 0.35),
              width: selecionado ? 2 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                titulo,
                style: TextStyle(
                  fontSize: 9.5,
                  color: Colors.grey.shade800,
                  fontWeight: selecionado ? FontWeight.w800 : FontWeight.w500,
                ),
              ),
              Text(
                '$valor',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: selecionado
                      ? cor.withValues(alpha: 0.95)
                      : Colors.black87,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Map<String, dynamic> _kpiEnvelopeJson({
    required LiminarPastaEquipeKpiContagens contagens,
    required int totalSnapshot,
    required int recorteSemStatus,
  }) {
    final gerado = _kpiEnvelopeGeradoEmUtc ?? DateTime.now().toUtc();
    return <String, dynamic>{
      'schema_version': 1,
      'gerado_em': gerado.toIso8601String(),
      'contexto_abertura': widget.contextoAbertura.name,
      'pasta': <String, dynamic>{
        'numero': widget.pasta.numero,
        'tipo_badge': widget.pasta.tipoBadge,
      },
      'filtros': <String, dynamic>{
        'busca_texto': _busca.text.trim(),
        'status_filtro': _filtroStatus?.name,
        'prazo': _filtroPrazo.name,
        'somente_extrajudicial': _filtroSomenteExtrajudicial,
        if (_filtroAssessorChave != null && _filtroAssessorChave!.isNotEmpty)
          'direcionamento_chave': _filtroAssessorChave,
      },
      'totais_pre_filtro_status': <String, dynamic>{
        'registros_na_pasta_carregados': totalSnapshot,
        'recorte_com_busca_prazo_natureza_direcionamento': recorteSemStatus,
      },
      'contagens_painel_sem_filtro_status': contagens.toJson(),
    };
  }

  Widget _painelFiltrosRecorteTopo(ThemeData theme, bool somenteLeitura) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.tune_rounded, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Filtros do recorte (lista e painel de KPI)',
                    style: theme.textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              somenteLeitura
                  ? 'Modo leitura: o recorte é carregado automaticamente para consulta.'
                  : widget.incorporadaNoShell
                      ? 'Aberta pelo menu lateral ou pelo Ambiente de trabalho: o recorte carrega sozinho '
                          'em seguida (KPI da equipe e lista). Pode afinar filtros no topo e usar o botão para '
                          'recarregar o snapshot a partir da base já sincronizada.'
                      : 'Defina busca, status, prazo e natureza e confirme abaixo. O painel da competência, '
                          'a equipe e a lista só são montados após carregar — evita processar centenas de '
                          'registros ao abrir a pasta.',
              style: TextStyle(
                fontSize: 12,
                height: 1.35,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _busca,
              readOnly: somenteLeitura,
              decoration: const InputDecoration(
                labelText: 'Buscar (paciente, SES-PRO, CNJ)',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
                isDense: true,
              ),
              onChanged: somenteLeitura
                  ? null
                  : (_) => setState(() {
                        _paginaListaPastaEquipe = 0;
                      }),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<StatusLiminar?>(
                    initialValue: _filtroStatus,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Status',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: [
                      const DropdownMenuItem<StatusLiminar?>(
                        value: null,
                        child: Text('Todos os status'),
                      ),
                      for (final s in StatusLiminar.values)
                        DropdownMenuItem(
                          value: s,
                          child: Text(s.labelPt),
                        ),
                    ],
                    onChanged: somenteLeitura
                        ? null
                        : (v) => setState(() {
                              _filtroStatus = v;
                              _paginaListaPastaEquipe = 0;
                            }),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<_FiltroPrazo>(
                    initialValue: _filtroPrazo,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Prazo',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: _FiltroPrazo.todos,
                        child: Text('Todos'),
                      ),
                      DropdownMenuItem(
                        value: _FiltroPrazo.venceEm7Dias,
                        child: Text('Vence em até 7 dias'),
                      ),
                      DropdownMenuItem(
                        value: _FiltroPrazo.vencidas,
                        child: Text('Atrasadas (vencidas)'),
                      ),
                    ],
                    onChanged: somenteLeitura
                        ? null
                        : (v) {
                            if (v != null) {
                              setState(() {
                                _filtroPrazo = v;
                                _paginaListaPastaEquipe = 0;
                              });
                            }
                          },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<bool>(
              initialValue: _filtroSomenteExtrajudicial,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Natureza (cadastro)',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              items: const [
                DropdownMenuItem<bool>(
                  value: false,
                  child: Text('Todas (judicial e extrajudicial)'),
                ),
                DropdownMenuItem<bool>(
                  value: true,
                  child: Text('Apenas extrajudiciais'),
                ),
              ],
              onChanged: somenteLeitura
                  ? null
                  : (v) {
                      if (v == null) return;
                      setState(() {
                        _filtroSomenteExtrajudicial = v;
                        _paginaListaPastaEquipe = 0;
                      });
                    },
            ),
            if (!somenteLeitura) ...[
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: _carregarRecorteCompetencia,
                icon: const Icon(Icons.filter_alt_outlined),
                label: const Text('Aplicar filtros e carregar dados'),
                style: FilledButton.styleFrom(
                  backgroundColor: SisLiminarTheme.sidebarBg,
                  minimumSize: const Size(0, 48),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final df = DateFormat('dd/MM/yyyy', 'pt_BR');
    final dfDataHora = DateFormat('dd/MM/yyyy HH:mm', 'pt_BR');
    final agora = DateTime.now();

    final corpo = FutureBuilder<
        ({
          List<LiminarSetor> setores,
          List<UsuarioModel> usuarios,
        })>(
      future: _futureSetoresUsuarios,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final setores = snap.data!.setores;
        final usuarios = snap.data!.usuarios;
        final focoAss = widget.contextoAbertura ==
            SisLiminarPastaEquipeContexto.focoAssessoresPasta;
        final focoResp = widget.contextoAbertura ==
            SisLiminarPastaEquipeContexto.focoResponsaveisSetor;
        final u = widget.usuarioLogado;
        final acc = widget.acessoPastas;
        final somenteLeitura = acc?.somenteLeitura ?? false;
        final podeVerDados =
            somenteLeitura || _dadosCompetenciaCarregados;
        if (u != null &&
            !usuarioPodeAcessarPastaSisLiminar(
              usuario: u,
              pasta: widget.pasta,
              setores: setores,
              veTodasOverride: acc?.veTodasAsPastas,
              vinculoPastasOverride: acc?.pastasVinculoUsuario(u.id, setores),
            )) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.lock_outline,
                        size: 48, color: Colors.orange.shade800),
                    const SizedBox(height: 16),
                    Text(
                      'Acesso restrito',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Esta pasta (${widget.pasta.tipoBadge}) só pode ser aberta por '
                      'administrador do sistema, gerente do módulo SisLiminar ou por '
                      'quem está vinculado como assessor da pasta ou responsável do setor em Configurações.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        height: 1.45,
                        color: Colors.grey.shade800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }
        if (widget.incorporadaNoShell &&
            !somenteLeitura &&
            !_dadosCompetenciaCarregados &&
            !_autoCargaShellAgendada) {
          _autoCargaShellAgendada = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted || _dadosCompetenciaCarregados) return;
            _carregarRecorteCompetencia();
          });
        }
        final setorPasta = () {
          for (final s in setores) {
            if (s.ativo && s.assessoramentoPasta == widget.pasta.numero) {
              return s;
            }
          }
          return null;
        }();

        final liminaresBase = !podeVerDados
            ? <Liminar>[]
            : somenteLeitura
                ? (widget.repo.all
                        .where((l) =>
                            pastasAssessoramentoParaLiminar(l)
                                .contains(widget.pasta) &&
                            _liminarPassaFiltroSubpasta(l))
                        .toList()
                      ..sort((a, b) => _compareUrg(a, b, agora)))
                : (_cacheLiminaresNaPasta ?? <Liminar>[]);

        final recorteParaKpis = _filtrarExcetoStatus(liminaresBase, agora);
        final filtradas = _aplicarFiltroStatusSomente(recorteParaKpis, agora);

        final porChave = <String, List<Liminar>>{};
        for (final l in filtradas) {
          final k = _chaveAgrupamento(l, widget.pasta);
          porChave.putIfAbsent(k, () => []).add(l);
        }
        final chavesOrdenadas = porChave.keys.toList()
          ..sort((a, b) => _rotuloAgrupamento(a, usuarios)
              .toLowerCase()
              .compareTo(_rotuloAgrupamento(b, usuarios).toLowerCase()));

        final ordenadasListaCompleta = <Liminar>[
          for (final ch in chavesOrdenadas)
            ..._ordenarLiminaresNoGrupoDaPasta(porChave[ch]!, agora),
        ];
        final totalListaCards = ordenadasListaCompleta.length;
        final numPaginasLista = totalListaCards == 0
            ? 1
            : ((totalListaCards - 1) ~/ _kLimPorPaginaListaPasta) + 1;
        final pagIdxLista = totalListaCards == 0
            ? 0
            : _paginaListaPastaEquipe.clamp(0, numPaginasLista - 1);
        if (pagIdxLista != _paginaListaPastaEquipe) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              setState(() => _paginaListaPastaEquipe = pagIdxLista);
            }
          });
        }
        final iniLista = pagIdxLista * _kLimPorPaginaListaPasta;
        final sliceLista = totalListaCards == 0
            ? <Liminar>[]
            : ordenadasListaCompleta.sublist(
                iniLista,
                (iniLista + _kLimPorPaginaListaPasta) > totalListaCards
                    ? totalListaCards
                    : iniLista + _kLimPorPaginaListaPasta,
              );

        final porChavePagina = <String, List<Liminar>>{};
        for (final l in sliceLista) {
          final k = _chaveAgrupamento(l, widget.pasta);
          porChavePagina.putIfAbsent(k, () => []).add(l);
        }
        final chavesPagina = porChavePagina.keys.toList()
          ..sort(
              (a, b) => _rotuloAgrupamento(a, usuarios).toLowerCase().compareTo(
                    _rotuloAgrupamento(b, usuarios).toLowerCase(),
                  ));

        var nAtraso = 0;
        var nCump = 0;
        var nEm = 0;
        var nAg = 0;
        var nACumprir = 0;
        for (final l in recorteParaKpis) {
          switch (statusParaExibicao(l, agora)) {
            case StatusLiminar.atrasada:
              nAtraso++;
              break;
            case StatusLiminar.cumprida:
              nCump++;
              break;
            case StatusLiminar.emCumprimento:
            case StatusLiminar.emCumprimentoParcial:
              nEm++;
              break;
            case StatusLiminar.aguardandoManifestacao:
              nAg++;
              break;
            case StatusLiminar.aCumprir:
              nACumprir++;
              break;
          }
        }

        final chavesOpcoes = <String>{};
        for (final l in liminaresBase) {
          chavesOpcoes.add(_chaveAgrupamento(l, widget.pasta));
        }

        final kpCargaSetorNaCompetencia =
            _kpisLiminarLista(recorteParaKpis, agora);

        final mostrarListaDetalhada = somenteLeitura ||
            _filtroStatus != null ||
            (_filtroAssessorChave != null &&
                _filtroAssessorChave!.trim().isNotEmpty);

        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.bannerSubpastaTitulo != null &&
                      widget.bannerSubpastaTitulo!.trim().isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Material(
                        color: Colors.indigo.shade50,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                          side: BorderSide(color: Colors.indigo.shade200),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 10),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(Icons.folder_special_outlined,
                                  color: Colors.indigo.shade800),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Subpasta: ${widget.bannerSubpastaTitulo!.trim()} — '
                                  'somente liminares com esta folha na trilha da pasta.',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    height: 1.35,
                                    color: Colors.indigo.shade900,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  if (somenteLeitura)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Material(
                        color: Colors.blueGrey.shade50,
                        borderRadius: BorderRadius.circular(10),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 10),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(Icons.visibility_outlined,
                                  size: 22, color: Colors.blueGrey.shade800),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Modo somente leitura: buscas e filtros estão desativados. '
                                  'Você pode abrir processos apenas para consulta.',
                                  style: TextStyle(
                                    fontSize: 12,
                                    height: 1.35,
                                    color: Colors.blueGrey.shade900,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  _painelFiltrosRecorteTopo(theme, somenteLeitura),
                  if (!podeVerDados && !somenteLeitura && !widget.incorporadaNoShell)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14, top: 4),
                      child: Text(
                        'Use «Aplicar filtros e carregar dados» para exibir o painel da competência, '
                        'a equipe e a lista nesta pasta.',
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.4,
                          color: Colors.grey.shade700,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  if (podeVerDados) ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          'Encaminhamento e equipe',
                          style: theme.textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                      ),
                      const SisLiminarAjudaCampo(
                        titulo: 'Encaminhamento e equipe',
                        texto:
                            'Mostra quem acompanha esta competência (pasta) no fluxo das liminares: '
                            'assessores jurídicos direcionados no cadastro e responsáveis pela unidade/setor '
                            'quando o processo é encaminhado ao setor. Os números refletem busca, '
                            'natureza (cadastro) e filtro de prazo no cartão de filtros no topo, e o direcionamento por assessor '
                            '(toque na linha do assessor para filtrar ou limpar).',
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _textoIntroEncaminhamento(),
                    style: TextStyle(
                        fontSize: 12, height: 1.4, color: Colors.grey.shade800),
                  ),
                  const SizedBox(height: 16),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: LayoutBuilder(
                        builder: (context, c) {
                          final wide = c.maxWidth > 920;

                          final assessoresVisiveis = setorPasta == null
                              ? const <String>[]
                              : setorPasta.assessoresPastaUsuarioIds
                                  .where((uid) => liminarFraseContemTokensBusca(
                                      _nomeUsuario(usuarios, uid) ?? '',
                                      _buscaEquipe.text))
                                  .toList();

                          final responsaveisVisiveis = setorPasta == null
                              ? const <String>[]
                              : setorPasta.responsaveisSetorUsuarioIds
                                  .where((uid) => liminarFraseContemTokensBusca(
                                      _nomeUsuario(usuarios, uid) ?? uid,
                                      _buscaEquipe.text))
                                  .toList();

                          final colunaSetorEresponsaveis = Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Setor de referência: ${widget.pasta.setorEncaminhamentoResolvido(setores)}',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700),
                              ),
                              if (setorPasta != null) ...[
                                const SizedBox(height: 8),
                                Text(
                                  'Sigla: ${setorPasta.sigla} · ${setorPasta.descricao}',
                                  style: TextStyle(
                                      fontSize: 13,
                                      color: Colors.grey.shade800),
                                ),
                              ] else ...[
                                const SizedBox(height: 8),
                                Text(
                                  'Não há setor com pasta ${widget.pasta.numero} no cadastro — use Configurações → Setores.',
                                  style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey.shade700),
                                ),
                              ],
                              const SizedBox(height: 12),
                              Text(
                                'Setor · carga nesta competência (busca, natureza, prazo e direcionamento)',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.blueGrey.shade800,
                                ),
                              ),
                              const SizedBox(height: 6),
                              _kpiNumerosCompetenciaLeitura(
                                kpCargaSetorNaCompetencia,
                              ),
                              const SizedBox(height: 14),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Text(
                                      'Responsáveis do setor · fila explícita no encaminhamento',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 12,
                                        color: Colors.teal.shade900,
                                      ),
                                    ),
                                  ),
                                  const SisLiminarAjudaCampo(
                                    titulo: 'Responsáveis do setor',
                                    texto:
                                        'Gestores vinculados ao setor desta pasta em Configurações. '
                                        'O KPI individual só inclui liminares em que esta pessoa foi marcada como '
                                        'destinatária no encaminhamento ao setor; o bloco «Setor» acima consolida toda a pasta.',
                                    size: 17,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Cada cartão mostra só processos em que este responsável foi indicado como '
                                'destinatário no trâmite ao setor. O consolidado de toda a pasta continua no bloco do setor acima.',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  height: 1.35,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                              const SizedBox(height: 6),
                              if (setorPasta == null)
                                Text(
                                  'Cadastre o setor para listar os responsáveis com KPI aqui.',
                                  style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey.shade700),
                                )
                              else if (setorPasta
                                  .responsaveisSetorUsuarioIds.isEmpty)
                                Text(
                                  'Nenhum responsável cadastrado para este setor nesta pasta — '
                                  'configure em Configurações do SisLiminar.',
                                  style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.orange.shade900),
                                )
                              else if (responsaveisVisiveis.isEmpty)
                                Text(
                                  'Nenhum responsável corresponde à pesquisa.',
                                  style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey.shade600),
                                )
                              else
                                for (var i = 0;
                                    i < responsaveisVisiveis.length;
                                    i++) ...[
                                  Material(
                                    color: Colors.grey.shade50,
                                    borderRadius: BorderRadius.circular(10),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 12, vertical: 8),
                                      child: Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.center,
                                        children: [
                                          Expanded(
                                            flex: 5,
                                            child: Row(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.center,
                                              children: [
                                                Icon(
                                                  Icons.engineering_outlined,
                                                  size: 20,
                                                  color: Colors.teal.shade900,
                                                ),
                                                const SizedBox(width: 8),
                                                Expanded(
                                                  child: Text(
                                                    _nomeUsuario(
                                                            usuarios,
                                                            responsaveisVisiveis[
                                                                i]) ??
                                                        responsaveisVisiveis[i],
                                                    style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      fontSize: 14,
                                                    ),
                                                    maxLines: 2,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            flex: 6,
                                            child: Align(
                                              alignment: Alignment.centerRight,
                                              child:
                                                  _kpiNumerosCompetenciaLeitura(
                                                _kpisLiminarLista(
                                                  _liminaresNaFilaDoResponsavelSetor(
                                                    recorteParaKpis,
                                                    widget.pasta,
                                                    responsaveisVisiveis[i],
                                                    setorPasta,
                                                  ),
                                                  agora,
                                                ),
                                                compactar: true,
                                                wrapAlignment:
                                                    WrapAlignment.end,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  if (i < responsaveisVisiveis.length - 1)
                                    const SizedBox(height: 6),
                                ],
                            ],
                          );

                          final colunaAssessores = Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      'Assessores da pasta · carga no mesmo recorte da lista',
                                      style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 12,
                                          color: Colors.indigo.shade900),
                                    ),
                                  ),
                                  const SisLiminarAjudaCampo(
                                    titulo: 'Assessores da pasta',
                                    texto:
                                        'Usuários jurídicos direcionados nesta competência no cadastro da liminar. '
                                        'Os números mostram quantos processos do recorte atual estão atribuídos a '
                                        'cada assessor pelo campo de direcionamento — o mesmo recorte da busca, '
                                        'natureza e prazo no cartão de filtros no topo (+ direcionamento quando você filtra por assessor). '
                                        'Toque numa linha para filtrar a lista por aquele assessor; toque de novo '
                                        'na mesma linha para voltar a «todos».',
                                    size: 17,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              if (setorPasta == null)
                                Text(
                                  'Após configurar o setor com esta competência em Configurações, '
                                  'os assessores com KPI aparecem aqui.',
                                  style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey.shade700),
                                )
                              else if (setorPasta
                                  .assessoresPastaUsuarioIds.isEmpty)
                                Text(
                                  'Nenhum assessor vinculado ao setor desta pasta — configure em '
                                  'Configurações do SisLiminar.',
                                  style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.orange.shade900),
                                )
                              else if (assessoresVisiveis.isEmpty)
                                Text(
                                  'Nenhum assessor corresponde à pesquisa.',
                                  style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey.shade600),
                                )
                              else ...[
                                if (_filtroAssessorChave != null &&
                                    _filtroAssessorChave !=
                                        '__sem__' &&
                                    _filtroAssessorChave !=
                                        '__definir__' &&
                                    !assessoresVisiveis
                                        .contains(_filtroAssessorChave!)) ...[
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: Material(
                                      color: Colors.amber.shade50,
                                      borderRadius: BorderRadius.circular(8),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10, vertical: 8),
                                        child: Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Icon(Icons.info_outline,
                                                size: 18,
                                                color: Colors.amber.shade900),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                'Filtro ativo: '
                                                '${_rotuloAgrupamento(_filtroAssessorChave!, usuarios)}. '
                                                'Inclua o nome na pesquisa acima para ver a linha e '
                                                'alternar com um toque.',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  height: 1.35,
                                                  color:
                                                      Colors.amber.shade900,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                                for (var i = 0;
                                    i < assessoresVisiveis.length;
                                    i++) ...[
                                  Builder(
                                    builder: (context) {
                                      final uid = assessoresVisiveis[i];
                                      final selecionado =
                                          _filtroAssessorChave == uid;
                                      return Padding(
                                        padding: EdgeInsets.only(
                                            bottom: i <
                                                    assessoresVisiveis
                                                            .length -
                                                        1
                                                ? 6
                                                : 0),
                                        child: Material(
                                          color: selecionado
                                              ? SisLiminarTheme
                                                  .primaryBlue
                                                  .withValues(alpha: 0.08)
                                              : Colors.grey.shade50,
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(10),
                                            side: BorderSide(
                                              color: selecionado
                                                  ? SisLiminarTheme
                                                      .primaryBlue
                                                  : Colors.grey.shade300,
                                              width: selecionado ? 2 : 1,
                                            ),
                                          ),
                                          child: InkWell(
                                            onTap: somenteLeitura
                                                ? null
                                                : () =>
                                                    _alternarFiltroAssessorChave(
                                                        uid),
                                            borderRadius:
                                                BorderRadius.circular(10),
                                            child: Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 12,
                                                      vertical: 8),
                                              child: Row(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.center,
                                                children: [
                                                  Expanded(
                                                    flex: 5,
                                                    child: Row(
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .center,
                                                      children: [
                                                        Icon(
                                                          Icons
                                                              .person_search_outlined,
                                                          size: 20,
                                                          color: Colors
                                                              .indigo.shade800,
                                                        ),
                                                        const SizedBox(
                                                            width: 8),
                                                        Expanded(
                                                          child: Text(
                                                            _nomeUsuario(
                                                                    usuarios,
                                                                    uid) ??
                                                                uid,
                                                            style:
                                                                TextStyle(
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w800,
                                                              fontSize: 14,
                                                              color: selecionado
                                                                  ? SisLiminarTheme
                                                                      .primaryBlue
                                                                  : null,
                                                            ),
                                                            maxLines: 2,
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis,
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                  const SizedBox(width: 8),
                                                  Expanded(
                                                    flex: 6,
                                                    child: Align(
                                                      alignment:
                                                          Alignment
                                                              .centerRight,
                                                      child:
                                                          _kpiNumerosCompetenciaLeitura(
                                                        _kpisLiminarLista(
                                                          _liminaresDirecionadasAoAssessor(
                                                            recorteParaKpis,
                                                            widget.pasta,
                                                            uid,
                                                          ),
                                                          agora,
                                                        ),
                                                        compactar: true,
                                                        wrapAlignment:
                                                            WrapAlignment.end,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ],
                                Builder(
                                  builder: (context) {
                                    final extras = chavesOpcoes
                                        .where((c) =>
                                            c == '__sem__' ||
                                            c == '__definir__')
                                        .toList()
                                      ..sort((a, b) => _rotuloAgrupamento(
                                              a, usuarios)
                                          .toLowerCase()
                                          .compareTo(_rotuloAgrupamento(
                                                  b, usuarios)
                                              .toLowerCase()));
                                    if (extras.isEmpty) {
                                      return const SizedBox.shrink();
                                    }
                                    return Padding(
                                      padding: const EdgeInsets.only(top: 10),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          Text(
                                            'Outros direcionamentos no cadastro',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w800,
                                              color: Colors.grey.shade700,
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          Wrap(
                                            spacing: 8,
                                            runSpacing: 8,
                                            children: [
                                              for (final c in extras)
                                                FilterChip(
                                                  label: Text(
                                                      _rotuloAgrupamento(
                                                          c, usuarios)),
                                                  selected:
                                                      _filtroAssessorChave ==
                                                          c,
                                                  onSelected: somenteLeitura
                                                      ? null
                                                      : (_) =>
                                                          _alternarFiltroAssessorChave(
                                                              c),
                                                ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ],
                          );

                          final campoBuscaEncaminhamento = TextField(
                            controller: _buscaEquipe,
                            readOnly: somenteLeitura,
                            decoration: InputDecoration(
                              labelText: focoAss
                                  ? 'Pesquisar assessores da pasta'
                                  : focoResp
                                      ? 'Pesquisar responsáveis do setor'
                                      : 'Pesquisar assessores ou responsáveis do setor',
                              hintText:
                                  'Várias palavras em qualquer ordem (ignora acentos)',
                              prefixIcon: const Icon(Icons.search),
                              border: const OutlineInputBorder(),
                              isDense: true,
                              suffixIcon: !somenteLeitura &&
                                      _buscaEquipe.text.isNotEmpty
                                  ? IconButton(
                                      tooltip: 'Limpar',
                                      icon: const Icon(Icons.clear),
                                      onPressed: () {
                                        _buscaEquipe.clear();
                                        setState(() {});
                                      },
                                    )
                                  : null,
                            ),
                            onChanged:
                                somenteLeitura ? null : (_) => setState(() {}),
                          );

                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              campoBuscaEncaminhamento,
                              const SizedBox(height: 12),
                              if (wide)
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (!focoAss)
                                      Expanded(
                                        flex: 5,
                                        child: colunaSetorEresponsaveis,
                                      ),
                                    if (!focoAss && !focoResp)
                                      const SizedBox(width: 20),
                                    if (!focoResp)
                                      Expanded(
                                        flex: 7,
                                        child: colunaAssessores,
                                      ),
                                  ],
                                )
                              else
                                Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    if (!focoAss) colunaSetorEresponsaveis,
                                    if (!focoAss && !focoResp)
                                      const SizedBox(height: 14),
                                    if (!focoResp) colunaAssessores,
                                  ],
                                ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          'Painel da competência',
                          style: theme.textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                      ),
                      const SisLiminarAjudaCampo(
                        titulo: 'Painel da competência',
                        texto:
                            'Resumo por status das liminares desta pasta, usando a mesma busca, natureza (cadastro), '
                            'filtro de prazo e direcionamento (sem o filtro de status). Toque num bloco para '
                            'restringir os cartões da lista (secção «Lista de liminares») àquele status; '
                            '«Total» remove o filtro de status e oculta a lista até nova seleção.',
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    somenteLeitura
                        ? 'Painel informativo: em modo leitura os filtros por status estão desativados. '
                            'Contagem com busca, natureza, prazo e direcionamento (${recorteParaKpis.length} de '
                            '${liminaresBase.length} nesta pasta).'
                        : 'Toque em um bloco para filtrar por status — o mesmo filtro do cartão «Status» no topo. '
                            'Os números do painel usam busca, natureza, prazo e direcionamento, sem o filtro de status '
                            '(${recorteParaKpis.length} de ${liminaresBase.length} nesta pasta).',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _kpiChipInterativo(
                        titulo: 'Total',
                        valor: recorteParaKpis.length,
                        cor: SisLiminarTheme.primaryBlue,
                        selecionado: _filtroStatus == null,
                        habilitado: !somenteLeitura,
                        onTap: _limparFiltroStatus,
                      ),
                      _kpiChipInterativo(
                        titulo: 'Atrasadas',
                        valor: nAtraso,
                        cor: SisLiminarTheme.danger,
                        selecionado: _filtroStatus == StatusLiminar.atrasada,
                        habilitado: !somenteLeitura,
                        onTap: () =>
                            _alternarFiltroStatusChip(StatusLiminar.atrasada),
                      ),
                      _kpiChipInterativo(
                        titulo: 'A cumprir',
                        valor: nACumprir,
                        cor: SisLiminarTheme.warning,
                        selecionado: _filtroStatus == StatusLiminar.aCumprir,
                        habilitado: !somenteLeitura,
                        onTap: () =>
                            _alternarFiltroStatusChip(StatusLiminar.aCumprir),
                      ),
                      _kpiChipInterativo(
                        titulo: 'Em cumprimento',
                        valor: nEm,
                        cor: SisLiminarTheme.purple,
                        selecionado:
                            _filtroStatus == StatusLiminar.emCumprimento,
                        habilitado: !somenteLeitura,
                        onTap: () => _alternarFiltroStatusChip(
                            StatusLiminar.emCumprimento),
                      ),
                      _kpiChipInterativo(
                        titulo: 'Cumpridas',
                        valor: nCump,
                        cor: SisLiminarTheme.success,
                        selecionado: _filtroStatus == StatusLiminar.cumprida,
                        habilitado: !somenteLeitura,
                        onTap: () =>
                            _alternarFiltroStatusChip(StatusLiminar.cumprida),
                      ),
                      _kpiChipInterativo(
                        titulo: 'Aguard. manifestação',
                        valor: nAg,
                        cor: Colors.blueGrey,
                        selecionado: _filtroStatus ==
                            StatusLiminar.aguardandoManifestacao,
                        habilitado: !somenteLeitura,
                        onTap: () => _alternarFiltroStatusChip(
                            StatusLiminar.aguardandoManifestacao),
                      ),
                    ],
                  ),
                  Theme(
                    data: theme.copyWith(dividerColor: Colors.transparent),
                    child: ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      title: Text(
                        'JSON para auditoria / integração',
                        style: theme.textTheme.labelLarge
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        'schema_version, contexto, pasta e contagens do painel.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                      children: [
                        Container(
                          width: double.infinity,
                          constraints: const BoxConstraints(maxHeight: 220),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surface,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: theme.colorScheme.outlineVariant
                                  .withValues(alpha: 0.55),
                            ),
                          ),
                          child: SingleChildScrollView(
                            child: SelectableText(
                              const JsonEncoder.withIndent('  ').convert(
                                _kpiEnvelopeJson(
                                  contagens: LiminarPastaEquipeKpiContagens(
                                    totalRecorteExcetoStatus:
                                        recorteParaKpis.length,
                                    totalNaPastaCarregado: liminaresBase.length,
                                    atrasadas: nAtraso,
                                    aCumprir: nACumprir,
                                    emCumprimento: nEm,
                                    cumpridas: nCump,
                                    aguardandoManifestacao: nAg,
                                  ),
                                  totalSnapshot: liminaresBase.length,
                                  recorteSemStatus: recorteParaKpis.length,
                                ),
                              ),
                              style: TextStyle(
                                fontFamily: 'uiMonospace',
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                                fontSize: 12,
                                height: 1.45,
                                color: theme.colorScheme.onSurface
                                    .withValues(alpha: 0.88),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_filtroStatus != null) ...[
                    const SizedBox(height: 10),
                    Material(
                      color:
                          SisLiminarTheme.primaryBlue.withValues(alpha: 0.07),
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 8),
                        child: Row(
                          children: [
                            const Icon(Icons.filter_alt_outlined,
                                size: 18, color: SisLiminarTheme.primaryBlue),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Filtro de status: ${_filtroStatus!.labelPt}. '
                                'Altere também no cartão «Status» no topo. '
                                'Toque de novo no mesmo bloco do painel ou em «Total» para limpar.',
                                style: TextStyle(
                                  fontSize: 12,
                                  height: 1.35,
                                  color: Colors.grey.shade800,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            if (!somenteLeitura)
                              TextButton(
                                onPressed: _limparFiltroStatus,
                                child: const Text('Limpar status'),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  if (mostrarListaDetalhada) ...[
                  const SizedBox(height: 16),
                  Text(
                    focoResp
                        ? 'Liminares nesta pasta (${filtradas.length})'
                        : 'Liminares por assessor direcionado (${filtradas.length})',
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  if (filtradas.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      totalListaCards <= _kLimPorPaginaListaPasta
                          ? 'Lista paginada: até $_kLimPorPaginaListaPasta cartões por página (todas visíveis nesta página).'
                          : 'Lista paginada: até $_kLimPorPaginaListaPasta por página · '
                              'mostrando ${sliceLista.length} na página ${pagIdxLista + 1} de $numPaginasLista.',
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.35,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  if (filtradas.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        liminaresBase.isEmpty
                            ? 'Nenhuma liminar com itens desta pasta no momento.'
                            : 'Nenhum resultado com os filtros atuais.',
                        style: TextStyle(color: Colors.grey.shade600),
                      ),
                    )
                  else ...[
                    for (final ch in chavesPagina) ...[
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6, top: 10),
                        child: Row(
                          children: [
                            Icon(Icons.folder_shared_outlined,
                                size: 18, color: Colors.indigo.shade800),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _rotuloAgrupamento(ch, usuarios),
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800, fontSize: 14),
                              ),
                            ),
                            Text(
                              (() {
                                final tot = porChave[ch]?.length ?? 0;
                                final vis = porChavePagina[ch]?.length ?? 0;
                                return vis >= tot ? '$tot' : '$vis / $tot';
                              })(),
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.grey.shade700,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      for (final l in _ordenarLiminaresNoGrupoDaPasta(
                          porChavePagina[ch]!, agora))
                        Builder(
                          builder: (ctx) {
                            final destaque =
                                liminarEmDestaqueAtencaoAssessorNaPasta(
                                    l, widget.pasta);
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: _cartaoLiminarListaPasta(
                                context: ctx,
                                theme: theme,
                                l: l,
                                agora: agora,
                                pasta: widget.pasta,
                                dfData: df,
                                dfDataHora: dfDataHora,
                                destaqueAssessor: destaque,
                                onAbrir: () => widget.onAbrirLiminar(l.id),
                              ),
                            );
                          },
                        ),
                    ],
                    if (filtradas.isNotEmpty && numPaginasLista > 1)
                      Padding(
                        padding: const EdgeInsets.only(top: 14, bottom: 4),
                        child: Wrap(
                          alignment: WrapAlignment.center,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            IconButton(
                              tooltip: 'Página anterior',
                              onPressed: pagIdxLista > 0
                                  ? () => setState(
                                        () => _paginaListaPastaEquipe =
                                            pagIdxLista - 1,
                                      )
                                  : null,
                              icon: const Icon(Icons.chevron_left),
                            ),
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 8),
                              child: Text(
                                'Página ${pagIdxLista + 1} de $numPaginasLista',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                  color: Colors.grey.shade800,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Próxima página',
                              onPressed: pagIdxLista < numPaginasLista - 1
                                  ? () => setState(
                                        () => _paginaListaPastaEquipe =
                                            pagIdxLista + 1,
                                      )
                                  : null,
                              icon: const Icon(Icons.chevron_right),
                            ),
                          ],
                        ),
                      ),
                  ],
                  ] else ...[
                    const SizedBox(height: 16),
                    Material(
                      color: theme.colorScheme.surfaceContainerHighest
                          .withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Icon(
                              Icons.touch_app_outlined,
                              size: 40,
                              color: theme.colorScheme.outline,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Lista de liminares',
                              style: theme.textTheme.titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Os cartões detalhados só aparecem depois de escolher um filtro ou um utilizador:\n\n'
                              '• toque numa linha de assessor em «Encaminhamento e equipe», ou num chip '
                              '«Definir assessor depois» / «Sem direcionamento»;\n\n'
                              '• ou escolha um status no painel da competência (ou no menu «Status» no cartão de filtros).\n\n'
                              '«Total» no painel limpa o filtro de status e oculta de novo esta lista.',
                              style: TextStyle(
                                fontSize: 13,
                                height: 1.45,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
                ],
              ),
            ),
          ),
        );
      },
    );

    if (widget.incorporadaNoShell) {
      return ColoredBox(
        color: SisLiminarTheme.pageBg,
        child: corpo,
      );
    }
    return Scaffold(
      backgroundColor: SisLiminarTheme.pageBg,
      appBar: AppBar(
        title: Text(
            '${widget.pasta.tipoBadge} · ${widget.pasta.tituloParaExibicao(widget.setoresTitulosPastas)}'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
      ),
      body: corpo,
    );
  }

  List<Liminar> _ordenarLiminaresNoGrupoDaPasta(
    List<Liminar> itens,
    DateTime agora,
  ) {
    return List<Liminar>.from(itens)
      ..sort((a, b) {
        final da = liminarEmDestaqueAtencaoAssessorNaPasta(a, widget.pasta);
        final db = liminarEmDestaqueAtencaoAssessorNaPasta(b, widget.pasta);
        if (da != db) return da ? -1 : 1;
        return _compareUrg(a, b, agora);
      });
  }

  int _compareUrg(Liminar a, Liminar b, DateTime agora) {
    final sa = statusParaExibicao(a, agora);
    final sb = statusParaExibicao(b, agora);
    if (sa == StatusLiminar.atrasada && sb != StatusLiminar.atrasada) return -1;
    if (sb == StatusLiminar.atrasada && sa != StatusLiminar.atrasada) return 1;
    final pa = a.prazoFinal;
    final pb = b.prazoFinal;
    if (pa != null && pb != null) return pa.compareTo(pb);
    return 0;
  }
}

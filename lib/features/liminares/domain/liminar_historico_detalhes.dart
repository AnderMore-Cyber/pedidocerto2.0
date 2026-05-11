import 'package:intl/intl.dart';

import 'liminar_atendimento_item.dart';
import 'liminar_assessoramento_pastas.dart';
import 'liminar_faixa_etaria.dart';
import 'liminar_fluxo_dtos.dart';
import 'liminar_models.dart';

String _fmtMoeda(double? v) {
  if (v == null) return '—';
  return NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$').format(v);
}

String _fmtDataD(DateTime d) => DateFormat('dd/MM/yyyy', 'pt_BR').format(d);

String _fmtDataH(DateTime d) =>
    '${DateFormat('dd/MM/yyyy', 'pt_BR').format(d)} · ${DateFormat('HH:mm', 'pt_BR').format(d)}';

String _legendaAcompanhamento(String? codigo) {
  switch ((codigo ?? '').trim().toLowerCase()) {
    case 'alta':
      return 'Alta hospitalar';
    case 'obito':
    case 'óbito':
      return 'Óbito';
    case '':
      return '—';
    default:
      return codigo!.trim();
  }
}

/// Campos do cadastro (inicial ou após edição) exibidos no histórico.
List<HistoricoDetalheItem> historicoDetalhesSnapshotCadastroDto(
  LiminarCadastroDto dto, {
  DateTime? prazoFinal,
  required String nomePaciente,
}) {
  final pastas = pastasAssessoramentoParaCadastroDto(dto);
  final pastasTxt =
      pastas.map((p) => 'Pasta ${p.numero} · ${p.tituloAmigavel}').join('; ');
  final itens = dto.atendimentoItens.length;
  final resEsp = resumoEspecialidadesColuna(dto.atendimentoItens).trim();
  final resProc = resumoProcedimentosColuna(dto.atendimentoItens).trim();
  final out = <HistoricoDetalheItem>[
    HistoricoDetalheItem(
      rotulo: 'Protocolo SES-PRO (cadastro global)',
      valor: dto.processoSigadoc.trim().isEmpty
          ? 'Não aplicável — cada pasta registra o protocolo no trâmite.'
          : dto.processoSigadoc.trim(),
    ),
    HistoricoDetalheItem(rotulo: 'Paciente', valor: nomePaciente.trim()),
    HistoricoDetalheItem(
      rotulo: 'Tipo de cadastro',
      valor: dto.categoriaRegistro.labelPtUi,
    ),
    HistoricoDetalheItem(
      rotulo: 'Data e hora de recebimento',
      valor: _fmtDataH(dto.dataRecebimento),
    ),
    HistoricoDetalheItem(
        rotulo: 'Meio de recebimento', valor: dto.meioRecebimento.trim()),
    HistoricoDetalheItem(
        rotulo: 'Prioridade (cadastro)', valor: dto.prioridade.labelPt),
    HistoricoDetalheItem(
        rotulo: 'Prioridade DP estadual',
        valor: dto.prioridadeDpEstadual == PrioridadeDpEstadual.p0 &&
                dto.prioridadeDpP0Horas != null
            ? '${dto.prioridadeDpEstadual.tituloLinha} — ${dto.prioridadeDpP0Horas} h desde recebimento'
            : dto.prioridadeDpEstadual.tituloLinha),
    HistoricoDetalheItem(
      rotulo: 'Faixa etária',
      valor: FaixaEtariaLiminar.fromDb(dto.faixaEtaria)?.labelPt ??
          dto.faixaEtaria.trim(),
    ),
    HistoricoDetalheItem(
      rotulo: 'Prazo final calculado',
      valor: prazoFinal == null
          ? 'Ainda não definido (cadastro Sobrestado / pré-liminar)'
          : _fmtDataH(prazoFinal),
    ),
    HistoricoDetalheItem(rotulo: 'Natureza', valor: dto.natureza.labelPt),
    HistoricoDetalheItem(
      rotulo: 'Número do ofício',
      valor: dto.numeroOficio.trim().isEmpty ? '—' : dto.numeroOficio.trim(),
    ),
    HistoricoDetalheItem(rotulo: 'Comarca', valor: dto.comarca.trim()),
    HistoricoDetalheItem(rotulo: 'Vara / juízo', valor: dto.vara.trim()),
    HistoricoDetalheItem(
        rotulo: 'Valor da causa', valor: _fmtMoeda(dto.valorCausa)),
    HistoricoDetalheItem(
        rotulo: 'Urgência (marcação)', valor: dto.urgencia ? 'Sim' : 'Não'),
    HistoricoDetalheItem(
      rotulo: 'Ligação Secretário Saúde MT',
      valor: dto.ligadaSecretarioSaudeMt ? 'Sim — prioridade máxima' : 'Não',
    ),
    HistoricoDetalheItem(
        rotulo: 'Especialidade (resumo)', valor: resEsp.isEmpty ? '—' : resEsp),
    HistoricoDetalheItem(
        rotulo: 'Procedimento (resumo)',
        valor: resProc.isEmpty ? '—' : resProc),
    HistoricoDetalheItem(
        rotulo: 'Itens de atendimento', valor: '$itens item(ns) registrado(s)'),
    HistoricoDetalheItem(
        rotulo: 'Pastas de assessoramento',
        valor: pastasTxt.isEmpty ? '—' : pastasTxt),
  ];
  if (dto.pastasDefinirAssessorDepois.isNotEmpty ||
      dto.assessorPastaDirecionadoUsuarioId.isNotEmpty) {
    final buf = <String>[];
    for (final p in pastas) {
      final n = p.numero;
      if (dto.pastasDefinirAssessorDepois.contains(n)) {
        buf.add('Pasta $n: definir assessor depois');
      } else {
        final id = dto.assessorPastaDirecionadoUsuarioId[n]?.trim();
        if (id != null && id.isNotEmpty) {
          buf.add('Pasta $n: assessor direcionado (id $id)');
        }
      }
    }
    if (buf.isNotEmpty) {
      out.add(HistoricoDetalheItem(
          rotulo: 'Direcionamento por pasta', valor: buf.join('; ')));
    }
  }
  final pj = dto.processoJudicial.trim();
  if (pj.isNotEmpty) {
    out.add(HistoricoDetalheItem(rotulo: 'Processo judicial (CNJ)', valor: pj));
  }
  final rep = dto.representante?.trim();
  if (rep != null && rep.isNotEmpty) {
    out.add(HistoricoDetalheItem(rotulo: 'Representante', valor: rep));
  }
  final ap = dto.processoApenso?.trim();
  if (ap != null && ap.isNotEmpty) {
    out.add(HistoricoDetalheItem(rotulo: 'Processo apenso', valor: ap));
  }
  final pi = dto.processoInicial?.trim();
  if (pi != null && pi.isNotEmpty) {
    out.add(HistoricoDetalheItem(rotulo: 'Processo inicial', valor: pi));
  }
  final comp = dto.componente?.trim();
  if (comp != null && comp.isNotEmpty) {
    out.add(HistoricoDetalheItem(rotulo: 'Componente / pedido', valor: comp));
  }
  final pat = dto.patrono?.trim();
  if (pat != null && pat.isNotEmpty) {
    out.add(HistoricoDetalheItem(rotulo: 'Patrono', valor: pat));
  }
  final assessor = dto.assessorJuridicoNome.trim();
  if (assessor.isNotEmpty && assessor != '—') {
    out.add(HistoricoDetalheItem(rotulo: 'Assessor jurídico', valor: assessor));
  }
  if (dto.classificacaoSituacao != null) {
    out.add(
      HistoricoDetalheItem(
        rotulo: 'Classificação da situação',
        valor: dto.classificacaoSituacao!.labelPt,
      ),
    );
  }
  final csc = dto.classificacaoSituacaoComplemento?.trim();
  if (csc != null && csc.isNotEmpty) {
    out.add(
        HistoricoDetalheItem(rotulo: 'Complemento da situação', valor: csc));
  }
  return out;
}

/// Campos da comunicação assessor ↔ setor na pasta (espelha o formulário).
List<HistoricoDetalheItem> historicoDetalhesComunicacaoTrilha(
    RegistroComunicacaoTrilhaDto dto) {
  final papel =
      dto.papel.trim().toLowerCase() == 'setor' ? 'Setor' : 'Assessor';
  final out = <HistoricoDetalheItem>[
    HistoricoDetalheItem(rotulo: 'Pasta', valor: '${dto.pastaNumero}'),
    HistoricoDetalheItem(rotulo: 'Quem registrou', valor: papel),
  ];
  if (dto.documentoElaborado?.trim().isNotEmpty == true) {
    out.add(HistoricoDetalheItem(
        rotulo: 'Documento elaborado', valor: dto.documentoElaborado!.trim()));
  }
  if (dto.situacao?.trim().isNotEmpty == true) {
    out.add(
        HistoricoDetalheItem(rotulo: 'Situação', valor: dto.situacao!.trim()));
  }
  final nums = dto.numerosDocumento
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toList();
  if (nums.isNotEmpty) {
    out.add(HistoricoDetalheItem(
        rotulo: 'Nº documento(s)', valor: nums.join(', ')));
  }
  if (dto.solicitadoProvidenciasSetor) {
    out.add(const HistoricoDetalheItem(
        rotulo: 'Solicitado providências ao setor', valor: 'Sim'));
  }
  if (dto.texto.trim().isNotEmpty) {
    out.add(HistoricoDetalheItem(
        rotulo: 'Detalhe / complemento', valor: dto.texto.trim()));
  }
  if (dto.observacaoSetor?.trim().isNotEmpty == true) {
    out.add(HistoricoDetalheItem(
        rotulo: 'Observação do setor', valor: dto.observacaoSetor!.trim()));
  }
  if (dto.liminarConcluida != null) {
    out.add(
      HistoricoDetalheItem(
        rotulo: 'Situação do cumprimento nesta pasta',
        valor: dto.liminarConcluida!
            ? 'Concluída nesta pasta'
            : 'Ainda não cumprida integralmente',
      ),
    );
  }
  final ap = dto.acompanhamentoPaciente?.trim();
  if (ap != null && ap.isNotEmpty) {
    out.add(
      HistoricoDetalheItem(
        rotulo: 'Acompanhamento do paciente',
        valor: _legendaAcompanhamento(ap),
      ),
    );
  }
  return out;
}

List<HistoricoDetalheItem> historicoDetalhesCumprimento(
    RegistroCumprimentoDto dto) {
  final pasta = dto.pastaNumero;
  final titulo = dto.pastaTitulo?.trim();
  return [
    if (pasta != null)
      HistoricoDetalheItem(
        rotulo: 'Pasta',
        valor:
            titulo != null && titulo.isNotEmpty ? '$pasta · $titulo' : '$pasta',
      ),
    HistoricoDetalheItem(
        rotulo: 'Data do cumprimento', valor: _fmtDataD(dto.dataCumprimento)),
    HistoricoDetalheItem(rotulo: 'Tipo', valor: dto.tipoCumprimento.trim()),
    HistoricoDetalheItem(
        rotulo: 'Protocolo', valor: dto.numeroProtocolo.trim()),
    HistoricoDetalheItem(
        rotulo: 'Setor responsável', valor: dto.setorResponsavel.trim()),
    if (dto.observacoes?.trim().isNotEmpty == true)
      HistoricoDetalheItem(
          rotulo: 'Observações', valor: dto.observacoes!.trim()),
  ];
}

List<HistoricoDetalheItem> historicoDetalhesChatInterno({
  required int pastaNumero,
  required String papelLabel,
  required String mensagem,
}) {
  return [
    HistoricoDetalheItem(rotulo: 'Pasta', valor: '$pastaNumero'),
    HistoricoDetalheItem(rotulo: 'Papel', valor: papelLabel),
    HistoricoDetalheItem(rotulo: 'Mensagem', valor: mensagem),
  ];
}

List<HistoricoDetalheItem> historicoDetalhesTramiteNotificarAssessor({
  required int pastaNumero,
  required String tituloPasta,
}) {
  return [
    HistoricoDetalheItem(rotulo: 'Pasta', valor: '$pastaNumero · $tituloPasta'),
    const HistoricoDetalheItem(
      rotulo: 'Efeito',
      valor:
          'O assessor da pasta deve preencher processo, situação do processo e observação; em seguida enviar ao setor responsável.',
    ),
  ];
}

List<HistoricoDetalheItem> historicoDetalhesTramiteAssessorParaSetor({
  required int pastaNumero,
  required String tituloPasta,
  required String processoRef,
  required String situacaoProcesso,
  required String observacao,
  required bool visivelTodoSetor,
  required List<String> responsaveisCitadosNomes,
}) {
  final destino = visivelTodoSetor
      ? 'Visível para todo o setor (todos os responsáveis cadastrados na pasta).'
      : (responsaveisCitadosNomes.isEmpty
          ? '—'
          : 'Destinatários citados: ${responsaveisCitadosNomes.join('; ')}.');
  return [
    HistoricoDetalheItem(rotulo: 'Pasta', valor: '$pastaNumero · $tituloPasta'),
    HistoricoDetalheItem(rotulo: 'Destino do envio', valor: destino),
    HistoricoDetalheItem(
        rotulo: 'SES-PRO / processo (referência)',
        valor: processoRef.trim().isEmpty ? '—' : processoRef.trim()),
    HistoricoDetalheItem(
      rotulo: 'Situação do processo',
      valor: situacaoProcesso.trim().isEmpty ? '—' : situacaoProcesso.trim(),
    ),
    HistoricoDetalheItem(
        rotulo: 'Observação (assessor)',
        valor: observacao.trim().isEmpty ? '—' : observacao.trim()),
  ];
}

List<HistoricoDetalheItem> historicoDetalhesTramiteSetorParaAssessor({
  required int pastaNumero,
  required String tituloPasta,
  required String observacao,
}) {
  return [
    HistoricoDetalheItem(rotulo: 'Pasta', valor: '$pastaNumero · $tituloPasta'),
    HistoricoDetalheItem(
        rotulo: 'Observação (setor)',
        valor: observacao.trim().isEmpty ? '—' : observacao.trim()),
  ];
}

List<HistoricoDetalheItem> historicoDetalhesTramiteSetorInicioSemEnvioAssessor({
  required int pastaNumero,
  required String tituloPasta,
}) {
  return [
    HistoricoDetalheItem(rotulo: 'Pasta', valor: '$pastaNumero · $tituloPasta'),
    const HistoricoDetalheItem(
      rotulo: 'Efeito',
      valor:
          'O setor responsável deu início ao trâmite sem aguardar o envio do assessor da pasta; '
          'a etapa passa a ser de resposta do setor (pode registrar observação e devolver ao assessor).',
    ),
  ];
}

List<HistoricoDetalheItem> historicoDetalhesTransferenciaItemCompetencia({
  required int pastaOrigem,
  required String tituloPastaOrigem,
  required int pastaDestino,
  required String tituloPastaDestino,
  required String itemResumo,
  required String justificativa,
}) {
  return [
    HistoricoDetalheItem(rotulo: 'Item', valor: itemResumo.trim()),
    HistoricoDetalheItem(
      rotulo: 'Pasta de origem',
      valor: '$pastaOrigem · $tituloPastaOrigem',
    ),
    HistoricoDetalheItem(
      rotulo: 'Pasta de destino',
      valor: '$pastaDestino · $tituloPastaDestino',
    ),
    HistoricoDetalheItem(rotulo: 'Justificativa', valor: justificativa.trim()),
  ];
}

List<HistoricoDetalheItem> historicoDetalhesInformarEmCumprimentoPasta({
  required int pastaNumero,
  required String tituloPasta,
}) {
  return [
    HistoricoDetalheItem(
        rotulo: 'Pasta', valor: '$pastaNumero · $tituloPasta'),
    const HistoricoDetalheItem(
      rotulo: 'Situação',
      valor:
          'Marcado como «Em cumprimento» nesta pasta (sem protocolar cumprimento final).',
    ),
  ];
}

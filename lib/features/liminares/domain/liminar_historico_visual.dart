import 'liminar_assessoramento_pastas.dart';
import 'liminar_models.dart';
import 'sis_liminar_visibilidade.dart';

/// Sigla institucional (SAF, ATCRUE, …) para marca d'água no histórico/PDF.
String siglaMarcaDaguaPorNumeroPasta(int? pastaNumero) {
  if (pastaNumero == null || pastaNumero < 1 || pastaNumero > 5) {
    return 'GERAL';
  }
  for (final p in PastaAssessoramento.values) {
    if (p.numero == pastaNumero) return p.marcaDaguaAssessoramento;
  }
  return 'P$pastaNumero';
}

int? _inteiroInicialDoValor(String valor) {
  final m = RegExp(r'^(\d+)').firstMatch(valor.trim());
  if (m != null) return int.tryParse(m.group(1)!);
  return int.tryParse(valor.trim());
}

int? _pastaDoDetalheRotulo(List<HistoricoDetalheItem> detalhes) {
  for (final d in detalhes) {
    final r = d.rotulo.toLowerCase().trim();
    if (r == 'pasta') {
      final v = _inteiroInicialDoValor(d.valor);
      if (v != null && v >= 1 && v <= 5) return v;
    }
  }
  return null;
}

/// Metadados para marca d'água, seta de transferência e ícone de cumprimento.
class LiminarHistoricoBlocoVisual {
  const LiminarHistoricoBlocoVisual({
    required this.textoMarcaDagua,
    this.pastaOrigemTransferencia,
    this.pastaDestinoTransferencia,
    this.exibirCheckCumprimento = false,
    this.exibirFaixaTransferencia = false,
  });

  /// Texto grande em plano de fundo (uma sigla ou "ATCRUE → NAJ").
  final String textoMarcaDagua;
  final int? pastaOrigemTransferencia;
  final int? pastaDestinoTransferencia;
  final bool exibirCheckCumprimento;
  final bool exibirFaixaTransferencia;
}

LiminarHistoricoBlocoVisual liminarHistoricoBlocoVisualDe(
    HistoricoAlteracaoLiminar h) {
  final c = h.campo;

  if (c == 'atendimento.transferir_pasta') {
    int? origem;
    int? destino;
    for (final d in h.detalhes) {
      final rl = d.rotulo.toLowerCase();
      if (rl.contains('pasta') && rl.contains('origem')) {
        origem = _inteiroInicialDoValor(d.valor) ?? origem;
      }
      if (rl.contains('pasta') && rl.contains('destino')) {
        destino = _inteiroInicialDoValor(d.valor) ?? destino;
      }
    }
    final so = siglaMarcaDaguaPorNumeroPasta(origem);
    final sd = siglaMarcaDaguaPorNumeroPasta(destino);
    final marca = (origem != null &&
            destino != null &&
            origem != destino)
        ? '$so → $sd'
        : (origem != null ? so : sd);
    return LiminarHistoricoBlocoVisual(
      textoMarcaDagua: marca,
      pastaOrigemTransferencia: origem,
      pastaDestinoTransferencia: destino,
      exibirFaixaTransferencia: origem != null &&
          destino != null &&
          origem != destino,
    );
  }

  if (c == 'cumprimento' || c.startsWith('cumprimento.pasta.')) {
    final n = numeroPastaEmCampoHistorico(c) ??
        _pastaDoDetalheRotulo(h.detalhes);
    return LiminarHistoricoBlocoVisual(
      textoMarcaDagua: siglaMarcaDaguaPorNumeroPasta(n),
      exibirCheckCumprimento: true,
    );
  }

  if (c.startsWith('chat.')) {
    final n = _pastaDoDetalheRotulo(h.detalhes);
    return LiminarHistoricoBlocoVisual(
      textoMarcaDagua: siglaMarcaDaguaPorNumeroPasta(n),
    );
  }

  final n = numeroPastaEmCampoHistorico(c);
  if (n != null) {
    return LiminarHistoricoBlocoVisual(
      textoMarcaDagua: siglaMarcaDaguaPorNumeroPasta(n),
    );
  }

  return const LiminarHistoricoBlocoVisual(textoMarcaDagua: 'GERAL');
}

bool historicoDetalheEhPastaOrigemOuDestinoTransferencia(
    HistoricoDetalheItem d) {
  final r = d.rotulo.toLowerCase();
  return r.contains('pasta') &&
      (r.contains('origem') || r.contains('destino'));
}

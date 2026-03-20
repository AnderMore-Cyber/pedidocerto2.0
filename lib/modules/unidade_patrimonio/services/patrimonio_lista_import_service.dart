import 'dart:typed_data';

import 'package:spreadsheet_decoder/spreadsheet_decoder.dart';
import 'package:uuid/uuid.dart';

import '../../renem/repositories/renem_repository.dart';
import '../../unidades_lotacao/models/galpao_model.dart';
import '../../unidades_lotacao/repositories/galpao_repository.dart';
import '../../unidades_lotacao/repositories/unidade_hospitalar_repository.dart';
import '../models/unidade_patrimonio_equipamento_model.dart';
import '../repositories/unidade_patrimonio_equipamento_repository.dart';
import '../../../utils/renem_compatibilidade.dart';

class PatrimonioListaImportResult {
  PatrimonioListaImportResult({
    required this.inseridos,
    required this.ignorados,
    required this.erros,
    required this.batchId,
  });

  final int inseridos;
  final int ignorados;
  final List<String> erros;
  final String batchId;
}

/// Importa planilha LISTA ACOMPANHAMENTO (xlsx/csv) com colunas EQUIPAMENTO, LOCALIZAÇÃO ATUAL, DESTINO.
class PatrimonioListaImportService {
  PatrimonioListaImportService({
    RenemRepository? renemRepo,
    UnidadeHospitalarRepository? unidadeRepo,
    UnidadePatrimonioEquipamentoRepository? patrimonioRepo,
    GalpaoRepository? galpaoRepo,
  })  : _renem = renemRepo ?? RenemRepository(),
        _unidades = unidadeRepo ?? UnidadeHospitalarRepository(),
        _patrimonio = patrimonioRepo ?? UnidadePatrimonioEquipamentoRepository(),
        _galpoes = galpaoRepo ?? GalpaoRepository();

  final RenemRepository _renem;
  final UnidadeHospitalarRepository _unidades;
  final UnidadePatrimonioEquipamentoRepository _patrimonio;
  final GalpaoRepository _galpoes;
  final _uuid = const Uuid();

  /// SIGLAs de setores do CELAD/galpão (não são unidades hospitalares na base).
  /// Ex.: gabinetes — não geram aviso de “SIGLA não encontrada”.
  static const Set<String> _siglasCeladGalpao = {'gbsagh'};

  String _normHeader(String? s) {
    if (s == null) return '';
    return s
        .toLowerCase()
        .trim()
        .replaceAll('ç', 'c')
        .replaceAll('ã', 'a')
        .replaceAll('á', 'a')
        .replaceAll('é', 'e')
        .replaceAll('í', 'i')
        .replaceAll('ó', 'o')
        .replaceAll('ú', 'u');
  }

  int? _findCol(List<String> headers, List<String> mustContain) {
    for (var i = 0; i < headers.length; i++) {
      final h = _normHeader(headers[i]);
      if (mustContain.every((m) => h.contains(m))) return i;
    }
    for (var i = 0; i < headers.length; i++) {
      final h = _normHeader(headers[i]);
      for (final m in mustContain) {
        if (h.contains(m)) return i;
      }
    }
    return null;
  }

  /// [bytes] + extensão: xlsx, csv
  /// [onProgressStatus] — texto para a UI (Web: mantém o spinner “vivo” entre etapas).
  Future<PatrimonioListaImportResult> importar({
    required Uint8List bytes,
    required String extensao,
    void Function(String log)? onLog,
    void Function(String status)? onProgressStatus,
  }) async {
    final erros = <String>[];
    var ignorados = 0;
    final batchId = _uuid.v4();
    final ext = extensao.toLowerCase().replaceAll('.', '');

    onProgressStatus?.call('Carregando base RENEM...');
    onLog?.call('Carregando base RENEM para compatibilidade...');
    final renemTodos = await _renem.getTodosParaCompatibilidade();
    onLog?.call('RENEM: ${renemTodos.length} itens.');
    await Future<void>.delayed(Duration.zero);
    onProgressStatus?.call('Indexando RENEM (${renemTodos.length} itens)...');
    final renemIndex = RenemCompatibilidadeIndex.build(renemTodos);
    await Future<void>.delayed(Duration.zero);

    onProgressStatus?.call('Carregando unidades (SIGLA)...');
    onLog?.call('Carregando unidades (SIGLA)...');
    final todasUnidades = await _unidades.getAll();
    onProgressStatus?.call('Carregando galpões (CELAD)...');
    final listaGalpoes = await _galpoes.getAll();
    onLog?.call('Galpões: ${listaGalpoes.length} cadastrados.');
    final siglaParaId = <String, String>{};
    for (final u in todasUnidades) {
      final sig = u.sigla?.trim().toLowerCase();
      if (sig != null && sig.isNotEmpty && u.id != null) {
        siglaParaId[sig] = u.id!;
      }
    }

    List<Map<String, String>> linhas;
    if (ext == 'csv') {
      onProgressStatus?.call('Lendo CSV...');
      await Future<void>.delayed(Duration.zero);
      linhas = _parseCsv(bytes);
    } else if (ext == 'xlsx' || ext == 'xls') {
      onProgressStatus?.call('Lendo Excel (pode levar um pouco)...');
      await Future<void>.delayed(Duration.zero);
      linhas = _parseExcel(bytes);
      await Future<void>.delayed(Duration.zero);
    } else {
      throw Exception('Use arquivo .csv ou .xlsx');
    }

    if (linhas.isEmpty) {
      throw Exception('Nenhuma linha de dados encontrada.');
    }

    final inserir = <UnidadePatrimonioEquipamentoModel>[];
    final totalLinhas = linhas.length;

    for (var i = 0; i < linhas.length; i++) {
      if (i > 0 && i % 20 == 0) {
        await Future<void>.delayed(const Duration(milliseconds: 1));
      }
      if (i == 0 ||
          i % 150 == 0 ||
          i == linhas.length - 1) {
        onProgressStatus?.call(
          'Compatibilidade RENEM: linha ${i + 1} de $totalLinhas...',
        );
      }
      final row = linhas[i];
      final equip = row['equipamento']?.trim() ?? '';
      if (equip.isEmpty) {
        ignorados++;
        continue;
      }

      final loc = row['localizacao']?.trim();
      final dest = row['destino']?.trim();
      final pat = row['patrimonio']?.trim();
      final serie = row['serie']?.trim();

      final match = renemIndex.melhorMatch(equip);
      final pct = match.percentual;
      final renem = match.melhor;

      final celad = _linhaCelad(loc, equip);

      String? unidadeId;
      if (loc != null && loc.isNotEmpty && !celad) {
        unidadeId = siglaParaId[loc.toLowerCase()];
        if (unidadeId == null) {
          erros.add('Linha ${i + 2}: SIGLA "$loc" não encontrada no cadastro.');
        }
      }

      final galpaoId =
          celad ? _resolverGalpaoId(loc, equip, listaGalpoes) : null;

      inserir.add(UnidadePatrimonioEquipamentoModel(
        unidadeId: unidadeId,
        codItemRenem: renem?.codItem,
        equipamentoNome: renem?.item ?? equip,
        equipamentoTextoOrigem: equip,
        compatibilidadePercentual: pct,
        localizacaoSigla: loc,
        destinoCnes: dest,
        importBatchId: batchId,
        origem: 'importacao_lista',
        galpaoId: galpaoId,
        numeroPatrimonio: pat != null && pat.isNotEmpty ? pat : null,
        numeroSerie: serie != null && serie.isNotEmpty ? serie : null,
      ));
    }

    onProgressStatus?.call('Gravando ${inserir.length} registros no servidor...');
    onLog?.call('Inserindo ${inserir.length} registros...');
    await _patrimonio.insertBatch(inserir);

    return PatrimonioListaImportResult(
      inseridos: inserir.length,
      ignorados: ignorados,
      erros: erros,
      batchId: batchId,
    );
  }

  List<Map<String, String>> _parseCsv(Uint8List bytes) {
    final text = String.fromCharCodes(bytes);
    final lines = text.split(RegExp(r'\r?\n'));
    if (lines.isEmpty) return [];
    final sep = lines.first.contains(';') ? ';' : ',';
    final headerLine = lines.first.split(sep).map((e) => e.trim()).toList();
    final idxEquip = _findCol(headerLine, ['equipamento']);
    final idxLoc = _findCol(headerLine, ['localizacao']) ??
        _findCol(headerLine, ['local']);
    final idxDest = _findCol(headerLine, ['destino']);
    final idxPat = _findColPatrimonio(headerLine);
    final idxSerie = _findColSerie(headerLine);
    if (idxEquip == null) {
      throw Exception(
          'Cabeçalho não encontrado: coluna EQUIPAMENTO. Cabeçalhos: ${headerLine.join(" | ")}');
    }

    final out = <Map<String, String>>[];
    for (var i = 1; i < lines.length; i++) {
      final line = lines[i].trim();
      if (line.isEmpty) continue;
      final parts = line.split(sep);
      String cell(int? idx) {
        if (idx == null || idx >= parts.length) return '';
        return parts[idx].trim();
      }

      out.add({
        'equipamento': cell(idxEquip),
        'localizacao': cell(idxLoc),
        'destino': cell(idxDest),
        'patrimonio': cell(idxPat),
        'serie': cell(idxSerie),
      });
    }
    return out;
  }

  bool _linhaCelad(String? loc, String equip) {
    if (_textoIndicaCelad(loc) || _textoIndicaCelad(equip)) return true;
    final sl = loc?.trim().toLowerCase();
    if (sl != null && sl.isNotEmpty && _siglasCeladGalpao.contains(sl)) {
      return true;
    }
    return false;
  }

  bool _textoIndicaCelad(String? s) {
    if (s == null) return false;
    return s.toLowerCase().contains('celad');
  }

  /// Define o [galpao_id] a partir do texto de localização/equipamento.
  String? _resolverGalpaoId(
    String? loc,
    String equip,
    List<GalpaoModel> galpoes,
  ) {
    if (galpoes.isEmpty) return null;
    final combined = '${loc ?? ''} $equip';

    final reGalpao = RegExp(r'galp[aã]o\s*(\d+)', caseSensitive: false);
    var m = reGalpao.firstMatch(combined);
    if (m != null) {
      final n = m.group(1)!.trim();
      final found = galpoes.where((g) => g.numero.trim() == n).toList();
      if (found.isNotEmpty) return found.first.id;
    }

    final reCeladNum =
        RegExp(r'celad[^\d]{0,24}(\d{1,3})\b', caseSensitive: false);
    m = reCeladNum.firstMatch(combined);
    if (m != null) {
      final n = m.group(1)!.trim();
      final found = galpoes.where((g) => g.numero.trim() == n).toList();
      if (found.isNotEmpty) return found.first.id;
    }

    final hosp = galpoes
        .where(
          (g) =>
              g.tipoArmazenamento.toLowerCase().contains('hospital') ||
              g.tipoArmazenamento.toLowerCase().contains('equipamento'),
        )
        .toList();
    if (hosp.length == 1) return hosp.first.id;

    final g7 = galpoes.where((g) => g.numero.trim() == '7').toList();
    if (g7.length == 1) return g7.first.id;

    return galpoes.length == 1 ? galpoes.first.id : null;
  }

  /// Converte célula do [spreadsheet_decoder] para texto (evita o pacote `excel`,
  /// que em alguns .xlsx dispara erro de estilo: `numFmtId starts at 164...`).
  String _cellStr(dynamic v) {
    if (v == null) return '';
    if (v is num) return v.toString();
    return v.toString().trim();
  }

  List<Map<String, String>> _parseExcel(Uint8List bytes) {
    SpreadsheetDecoder decoder;
    try {
      decoder = SpreadsheetDecoder.decodeBytes(bytes);
    } catch (e) {
      throw Exception(
        'Não foi possível abrir a planilha Excel. '
        'Se for .xls antigo, salve como .xlsx no Excel/LibreOffice ou exporte CSV. '
        'Erro: $e',
      );
    }
    if (decoder.tables.isEmpty) {
      throw Exception('Nenhuma aba encontrada no arquivo.');
    }
    final sheetName = decoder.tables.keys.first;
    final sheet = decoder.tables[sheetName];
    if (sheet == null || sheet.rows.isEmpty) {
      throw Exception('Planilha vazia.');
    }
    final rows = sheet.rows;
    final headerRow = rows.first;
    final headers = <String>[
      for (var i = 0; i < headerRow.length; i++) _cellStr(headerRow[i]),
    ];

    final idxEquip = _findCol(headers, ['equipamento']);
    final idxLoc = _findCol(headers, ['localizacao']) ??
        _findCol(headers, ['local']);
    final idxDest = _findCol(headers, ['destino']);
    final idxPat = _findColPatrimonio(headers);
    final idxSerie = _findColSerie(headers);
    if (idxEquip == null) {
      throw Exception(
          'Coluna EQUIPAMENTO não encontrada. Cabeçalhos: ${headers.join(" | ")}');
    }

    final out = <Map<String, String>>[];
    for (var i = 1; i < rows.length; i++) {
      final row = rows[i];
      String cell(int? idx) {
        if (idx == null || idx >= row.length) return '';
        return _cellStr(row[idx]);
      }

      out.add({
        'equipamento': cell(idxEquip),
        'localizacao': cell(idxLoc),
        'destino': cell(idxDest),
        'patrimonio': cell(idxPat),
        'serie': cell(idxSerie),
      });
    }
    return out;
  }

  int? _findColPatrimonio(List<String> headers) {
    return _findCol(headers, ['patrimonio']) ??
        _findCol(headers, ['tombamento']) ??
        _findCol(headers, ['numero patrim']) ??
        _findCol(headers, ['n patrim']) ??
        _findCol(headers, ['n.patrim']);
  }

  int? _findColSerie(List<String> headers) {
    return _findCol(headers, ['serie']) ??
        _findCol(headers, ['serial']) ??
        _findCol(headers, ['numero serie']) ??
        _findCol(headers, ['n serie']);
  }
}

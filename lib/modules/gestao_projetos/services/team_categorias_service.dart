import 'package:shared_preferences/shared_preferences.dart';

/// Categorias de time: valores padrão + extras gravadas no aparelho (SharedPreferences).
/// Não oferece nem aceita o rótulo "Outros".
class TeamCategoriasService {
  TeamCategoriasService();

  static const _prefsKey = 'gestao_projetos_team_categorias_extras';

  /// Opções fixas solicitadas pelo negócio (sempre disponíveis).
  static const List<String> predefinidas = [
    'Tecnologia da Informação',
    'Gestores',
    'Obras',
    'Aquisições',
    'Contratos',
  ];

  bool _ehOutros(String s) => s.trim().toLowerCase() == 'outros';

  /// Lista para dropdown: padrão + extras persistidas, ordenada, sem "Outros".
  Future<List<String>> categoriasDisponiveis() async {
    final p = await SharedPreferences.getInstance();
    final extra = p.getStringList(_prefsKey) ?? [];
    final set = <String>{};
    for (final e in [...predefinidas, ...extra]) {
      final t = e.trim();
      if (t.isEmpty || _ehOutros(t)) continue;
      set.add(t);
    }
    final list = set.toList();
    list.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return list;
  }

  /// Inclui [atual] se vier do banco e ainda não estiver na lista (ex.: categoria antiga).
  Future<List<String>> categoriasParaSelecao({String? atual}) async {
    var list = await categoriasDisponiveis();
    if (atual != null && atual.trim().isNotEmpty) {
      final t = atual.trim();
      if (!list.any((x) => x.toLowerCase() == t.toLowerCase())) {
        list = [...list, t];
        list.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
      }
    }
    return list;
  }

  /// Grava uma categoria extra no dispositivo. Recusa vazio e "Outros".
  Future<void> adicionarExtra(String nome) async {
    final t = nome.trim();
    if (t.isEmpty) {
      throw ArgumentError('Informe um nome.');
    }
    if (_ehOutros(t)) {
      throw ArgumentError('Não é permitido usar a categoria "Outros".');
    }
    if (predefinidas.any((p) => p.toLowerCase() == t.toLowerCase())) {
      return;
    }
    final p = await SharedPreferences.getInstance();
    final extra = p.getStringList(_prefsKey)?.toList() ?? [];
    if (extra.any((e) => e.toLowerCase() == t.toLowerCase())) {
      return;
    }
    extra.add(t);
    extra.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    await p.setStringList(_prefsKey, extra);
  }
}

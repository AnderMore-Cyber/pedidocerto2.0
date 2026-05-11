import 'liminar_nome_formatacao.dart';

/// Opções de patrono no cadastro de liminar (texto gravado em `patrono`).
///
/// A escolha é feita por botões na própria tela do formulário (sem diálogo).
const List<String> kPatronoOpcoesLiminar = [
  'DEFENSORIA PÚBLICA ESTADUAL',
  'ADVOGADO',
  'MINISTÉRIO PÚBLICO ESTADUAL',
  'SEM PATRONO',
  'OUVIDORIA',
  'DEFENSORIA PÚBLICA FEDERAL',
];

const Map<String, String> _patronoLegadoChaveMinusculaParaCaixaLista = {
  'dp estadual': 'DEFENSORIA PÚBLICA ESTADUAL',
  'mp estadual': 'MINISTÉRIO PÚBLICO ESTADUAL',
  'dp federal': 'DEFENSORIA PÚBLICA FEDERAL',
};

/// Título exibido e comparado ao selecionar uma opção de [kPatronoOpcoesLiminar].
String formatoTituloPatronoOpcaoLista(String opcaoLista) =>
    formatarNomeTituloPreposicoesMinuscular(opcaoLista.trim());

/// Converte valores salvos antes da expansão dos rótulos (ex.: «Dp Estadual»)
/// para o título atual, ou devolve [armazenado] se já estiver nos formatos atuais.
String? normalizarPatronoLiminarArmazenado(String? armazenado) {
  if (armazenado == null) return null;
  final t = armazenado.trim();
  if (t.isEmpty) return null;

  for (final op in kPatronoOpcoesLiminar) {
    final canon = formatoTituloPatronoOpcaoLista(op);
    if (t == canon) {
      return canon;
    }
  }

  final k = t.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();
  final redireciona = _patronoLegadoChaveMinusculaParaCaixaLista[k];
  if (redireciona != null) {
    return formatoTituloPatronoOpcaoLista(redireciona);
  }

  const antigasCaixaLista = <String>[
    'DP ESTADUAL',
    'MP ESTADUAL',
    'DP FEDERAL',
  ];
  final u = t.toUpperCase().replaceAll(RegExp(r'\s+'), ' ').trim();
  if (antigasCaixaLista.contains(u)) {
    switch (u) {
      case 'DP ESTADUAL':
        return formatoTituloPatronoOpcaoLista('DEFENSORIA PÚBLICA ESTADUAL');
      case 'MP ESTADUAL':
        return formatoTituloPatronoOpcaoLista('MINISTÉRIO PÚBLICO ESTADUAL');
      default:
        return formatoTituloPatronoOpcaoLista('DEFENSORIA PÚBLICA FEDERAL');
    }
  }

  return t;
}

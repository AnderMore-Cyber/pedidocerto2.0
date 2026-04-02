/// Credor interno usado para itens da ata antes de vincular a fornecedores reais.
const String kRazaoSocialCredorCatalogo =
    'Catálogo da ata (sem fornecedor vinculado)';

bool credorEhCatalogoPlaceholder(Map<String, dynamic> credor) {
  final r = credor['razaoSocial']?.toString() ?? '';
  return r == kRazaoSocialCredorCatalogo;
}

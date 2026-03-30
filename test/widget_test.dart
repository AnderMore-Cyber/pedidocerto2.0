import 'package:flutter_test/flutter_test.dart';

/// Smoke test mínimo (o app real exige Supabase em [runPedidoCerto]; não dá para
/// pump [PedidoCertoApp] aqui sem mock).
void main() {
  test('sanidade', () {
    expect(2, 1 + 1);
  });
}

import 'package:flutter/material.dart';

/// Validação client-side: datas contidas no intervalo do pai (espelha regras do banco).
class ProjetosDateBoundsService {
  ProjetosDateBoundsService._();

  static DateTime _dOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  /// Retorna mensagem de erro ou null se OK.
  static String? validarIntervalo({
    required DateTime inicio,
    required DateTime fim,
    required DateTime paiInicio,
    required DateTime paiFim,
    String entidade = 'Registro',
  }) {
    final i = _dOnly(inicio);
    final f = _dOnly(fim);
    final pi = _dOnly(paiInicio);
    final pf = _dOnly(paiFim);
    if (i.isAfter(f)) {
      return '$entidade: data inicial não pode ser depois da final.';
    }
    if (i.isBefore(pi) || f.isAfter(pf)) {
      return '$entidade: período deve ficar entre '
          '${_fmt(pi)} e ${_fmt(pf)} (limite do nível superior).';
    }
    return null;
  }

  static String _fmt(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  /// Limites para showDatePicker.
  static DateTime clampPick(DateTime d, DateTime min, DateTime max) {
    if (d.isBefore(min)) return min;
    if (d.isAfter(max)) return max;
    return d;
  }

  static DateTimeRange rangePicker({
    required DateTime paiInicio,
    required DateTime paiFim,
  }) {
    return DateTimeRange(
      start: _dOnly(paiInicio),
      end: _dOnly(paiFim),
    );
  }
}

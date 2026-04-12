import 'package:flutter_test/flutter_test.dart';
import 'package:pedidocerto/features/liminares/domain/liminar_atendimento_item.dart';
import 'package:pedidocerto/features/liminares/domain/liminar_faixa_etaria.dart';

void main() {
  group('FaixaEtariaLiminar.inferirPorDataNascimento', () {
    final ref = DateTime(2020, 6, 15);

    test('criança: 11 anos na referência', () {
      final nasc = DateTime(2009, 7, 1);
      expect(
        FaixaEtariaLiminar.inferirPorDataNascimento(nasc, ref),
        FaixaEtariaLiminar.crianca,
      );
    });

    test('adolescente: 12 anos na referência', () {
      final nasc = DateTime(2008, 6, 1);
      expect(
        FaixaEtariaLiminar.inferirPorDataNascimento(nasc, ref),
        FaixaEtariaLiminar.adolescente,
      );
    });

    test('adulto: 18 a 59 na referência', () {
      final nasc = DateTime(1990, 1, 1);
      expect(
        FaixaEtariaLiminar.inferirPorDataNascimento(nasc, ref),
        FaixaEtariaLiminar.adulto,
      );
    });

    test('idoso: 60+ na referência', () {
      final nasc = DateTime(1955, 1, 1);
      expect(
        FaixaEtariaLiminar.inferirPorDataNascimento(nasc, ref),
        FaixaEtariaLiminar.idoso,
      );
    });
  });

  group('liminarFaixaDesalinhadaComDataNascimento', () {
    test('detecta quando faixa salva difere da esperada', () {
      final dn = DateTime(1990, 1, 1);
      final receb = DateTime(2020, 6, 15);
      expect(
        liminarFaixaDesalinhadaComDataNascimento(
          dataNascimentoPaciente: dn,
          faixaEtariaPersistidaNaLiminar: FaixaEtariaLiminar.crianca.dbValue,
          dataRecebimentoLiminar: receb,
        ),
        true,
      );
    });

    test('false quando coerente', () {
      final dn = DateTime(1990, 1, 1);
      final receb = DateTime(2020, 6, 15);
      final esp = FaixaEtariaLiminar.inferirPorDataNascimento(dn, receb);
      expect(
        liminarFaixaDesalinhadaComDataNascimento(
          dataNascimentoPaciente: dn,
          faixaEtariaPersistidaNaLiminar: esp.dbValue,
          dataRecebimentoLiminar: receb,
        ),
        false,
      );
    });
  });

  group('faixaConsultaTravadaParaPaciente', () {
    test('neonatal com menos de 28 dias', () {
      final ref = DateTime(2020, 6, 15);
      final nasc = DateTime(2020, 5, 20);
      expect(
        faixaConsultaTravadaParaPaciente(referencia: ref, pacienteDataNascimento: nasc),
        FaixaEtariaConsulta.neonatal,
      );
    });

    test('pediatrica por idade sem DN: criança', () {
      expect(
        faixaConsultaTravadaParaPaciente(
          referencia: DateTime(2020, 6, 15),
          faixaCadastroOuLiminarSemDn: FaixaEtariaLiminar.crianca,
        ),
        FaixaEtariaConsulta.pediatrica,
      );
    });

    test('adulto por idade sem DN', () {
      expect(
        faixaConsultaTravadaParaPaciente(
          referencia: DateTime(2020, 6, 15),
          faixaCadastroOuLiminarSemDn: FaixaEtariaLiminar.adulto,
        ),
        FaixaEtariaConsulta.adulto,
      );
    });
  });
}

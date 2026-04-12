# -*- coding: utf-8 -*-
"""
Lê tool/tjmt_varas.tsv e reescreve o bloco de listas _kVarasTjmtCod* em
lib/features/liminares/data/tjmt_comarcas_varas_seed.dart
(códigos 1–79 a partir da planilha; mantém 81, 82, 84, 85 como sede).

Para SQL Supabase: python tool/generate_liminar_varas_tjmt_migration.py
"""
from __future__ import annotations

from pathlib import Path

from tjmt_varas_data import COMARCAS, build_nome, load_grouped

ROOT = Path(__file__).resolve().parents[1]
DART = ROOT / "lib/features/liminares/data/tjmt_comarcas_varas_seed.dart"

STATIC_NAO_INSTALADAS = r'''
/// Comarcas sem instalação própria: fórum da sede (mesmos dados do TJMT).
const List<_LiminarVaraTjmtSeedRow> _kVarasTjmtCod81 = [
  (
    ordem: 1,
    nome: 'Fórum de Chapada dos Guimarães (sede para Nova Brasilândia)',
    endereco: 'Praça Rafael de Siqueira, 970 - Centro',
    cidadeUfCep: 'Chapada dos Guimarães - MT - 78195-000',
    telefones: '(65) 3301-1236 - (65) 3301-1033',
    email: 'chapada.guimaraes@tjmt.jus.br',
    horario: 'De segunda a sexta-feira, das 13h às 19h',
  ),
];

const List<_LiminarVaraTjmtSeedRow> _kVarasTjmtCod82 = [
  (
    ordem: 1,
    nome: 'Fórum Desembargador Milton Figueiredo Ferreira Mendes (sede para Nova Olímpia)',
    endereco: 'Av. Dep. Hitler Sansão, nº 1154 - Jardim Boa Esperança',
    cidadeUfCep: 'Barra do Bugres - MT - 78390-000',
    telefones: '(65) 3361-1260 - (65) 3361-1261 - (65) 3361-1061',
    email: 'barra.bugres@tjmt.jus.br',
    horario: 'De segunda a sexta-feira, das 13h às 19h',
  ),
];

const List<_LiminarVaraTjmtSeedRow> _kVarasTjmtCod84 = [
  (
    ordem: 1,
    nome: 'Fórum Desembargador Leão Neto do Carmo (sede para Ipiranga do Norte)',
    endereco: 'Rua Canoas, n. 641 - Centro',
    cidadeUfCep: 'Sorriso - MT - 78890-000',
    telefones: '(66) 3545-8400',
    email: 'sorriso@tjmt.jus.br',
    horario: 'De segunda a sexta-feira, das 13h às 19h',
  ),
];

const List<_LiminarVaraTjmtSeedRow> _kVarasTjmtCod85 = [
  (
    ordem: 1,
    nome: 'Fórum de Tapurah (sede para Itanhangá)',
    endereco: 'Av. Rio de Janeiro, 223 - Centro',
    cidadeUfCep: 'Tapurah - MT - 78555-000',
    telefones: '(66) 3547-1854 - (66) 3547-2186',
    email: 'tapurah@tj.mt.gov.br',
    horario: 'De segunda a sexta-feira, das 13h às 19h',
  ),
];
'''.lstrip("\n")


def dart_str(s: str) -> str:
    s = s.replace("\\", r"\\").replace("'", r"\'").replace("$", r"\$")
    return f"'{s}'"


def emit_lists(by_cod: dict[int, list[tuple[str, str, str]]]) -> str:
    out: list[str] = []
    out.append(
        "/// Unidades judiciais por código TJMT (1–79): nome da unidade + magistrados.\n"
        "/// Gerado a partir de `tool/tjmt_varas.tsv` (rodar `python tool/generate_tjmt_varas_seed.py`).\n"
    )
    for cod, _name in COMARCAS:
        rows = by_cod.get(cod, [])
        if not rows:
            raise SystemExit(f"Sem linhas no TSV para código {cod}")
        out.append(
            f"const List<_LiminarVaraTjmtSeedRow> _kVarasTjmtCod{cod} = [\n"
        )
        for i, (unidade, titular, subst) in enumerate(rows, start=1):
            nome = build_nome(unidade, titular, subst)
            out.append("  (\n")
            out.append(f"    ordem: {i},\n")
            out.append(f"    nome: {dart_str(nome)},\n")
            out.append("    endereco: null,\n")
            out.append("    cidadeUfCep: null,\n")
            out.append("    telefones: null,\n")
            out.append("    email: null,\n")
            out.append("    horario: null,\n")
            out.append("  ),\n")
        out.append("];\n\n")
    return "".join(out)


def emit_map() -> str:
    lines = [
        "/// Códigos TJMT com fórum/juizado no seed local (espelha migrations SQL).",
        "const Map<int, List<_LiminarVaraTjmtSeedRow>> _kVarasTjmtPorCodigo = {",
    ]
    for cod, _ in COMARCAS:
        lines.append(f"  {cod}: _kVarasTjmtCod{cod},")
    for extra in (81, 82, 84, 85):
        lines.append(f"  {extra}: _kVarasTjmtCod{extra},")
    lines.append("};")
    lines.append("")
    return "\n".join(lines)


def main() -> None:
    by_cod = load_grouped()
    missing = [c for c, _ in COMARCAS if c not in by_cod]
    if missing:
        raise SystemExit(f"Códigos sem dados: {missing}")

    generated = emit_lists(by_cod) + STATIC_NAO_INSTALADAS + "\n" + emit_map()

    text = DART.read_text(encoding="utf-8")
    lines = text.splitlines(keepends=True)
    start_gen = None
    start_footer = None
    for i, ln in enumerate(lines):
        if ln.startswith("/// Unidades judiciais por código TJMT"):
            start_gen = i
        if ln.startswith("/// Mock / fallback offline"):
            start_footer = i
            break
    if start_gen is None or start_footer is None:
        raise SystemExit("Marcadores do arquivo Dart não encontrados.")

    new_text = "".join(lines[:start_gen]) + generated + "".join(lines[start_footer:])
    new_text = new_text.replace(
        "/// Mock / fallback offline para varas TJMT (códigos em [_kVarasTjmtPorCodigo]; Cuiabá é caso especial).\n",
        "/// Mock / fallback offline para varas TJMT (códigos em [_kVarasTjmtPorCodigo]).\n",
    )
    new_text = new_text.replace(
        "  if (cod == 1) return varasCuiabaMock(comarcaId);\n",
        "",
    )

    DART.write_text(new_text, encoding="utf-8", newline="\n")
    print(f"Atualizado {DART} ({len(by_cod)} comarcas, {sum(len(v) for v in by_cod.values())} varas).")


if __name__ == "__main__":
    main()

# -*- coding: utf-8 -*-
"""
Gera migração SQL: remove varas das comarcas TJMT código 1–79 e reinsere a partir de
tool/tjmt_varas.tsv (mesmo conteúdo do mock Dart).

Uso:
  python tool/generate_liminar_varas_tjmt_migration.py
"""
from __future__ import annotations

import argparse
from pathlib import Path

from tjmt_varas_data import COMARCAS, build_nome, load_grouped

ROOT = Path(__file__).resolve().parents[1]
DEFAULT_OUT = (
    ROOT
    / "supabase/migrations/20260414120000_liminar_varas_tjmt_replace_codigos_1_79.sql"
)


def sql_literal(s: str) -> str:
    return "'" + s.replace("'", "''") + "'"


def emit_migration(by_cod: dict[int, list[tuple[str, str, str]]]) -> str:
    lines: list[str] = [
        "-- Substitui todas as varas de `liminar_varas_tjmt` das comarcas com código 1–79.",
        "-- Fonte: tool/tjmt_varas.tsv (alinhado ao mock em lib/.../tjmt_comarcas_varas_seed.dart).",
        "-- Não remove nem altera varas das comarcas 80–85 (não instaladas / sede).",
        "-- IDs UUID das varas mudam: liminares.vara é TEXT (rótulo), não FK.",
        "",
        "DELETE FROM public.liminar_varas_tjmt v",
        "USING public.liminar_comarcas_tjmt c",
        "WHERE v.comarca_id = c.id",
        "  AND c.codigo >= 1",
        "  AND c.codigo <= 79;",
        "",
    ]

    for cod, _nome in COMARCAS:
        rows = by_cod.get(cod, [])
        if not rows:
            raise SystemExit(f"Sem linhas no TSV para código {cod}")

        value_lines: list[str] = []
        for i, (unidade, titular, subst) in enumerate(rows, start=1):
            nome = build_nome(unidade, titular, subst)
            value_lines.append(f"  ({sql_literal(nome)}, {i})")

        values_body = ",\n".join(value_lines)
        lines.append(
            "INSERT INTO public.liminar_varas_tjmt "
            "(comarca_id, nome, sort_order, endereco, cidade_uf_cep, telefones, email, horario_funcionamento)\n"
            "SELECT c.id, x.nome, x.ord, NULL::text, NULL::text, NULL::text, NULL::text, NULL::text\n"
            "FROM public.liminar_comarcas_tjmt c,\n"
            f"(VALUES\n{values_body}\n) AS x(nome, ord)\n"
            f"WHERE c.codigo = {cod};"
        )
        lines.append("")

    return "\n".join(lines).rstrip() + "\n"


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument(
        "-o",
        "--output",
        type=Path,
        default=DEFAULT_OUT,
        help="Arquivo SQL de saída",
    )
    args = ap.parse_args()

    by_cod = load_grouped()
    missing = [c for c, _ in COMARCAS if c not in by_cod]
    if missing:
        raise SystemExit(f"Códigos sem dados: {missing}")

    sql = emit_migration(by_cod)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(sql, encoding="utf-8", newline="\n")
    n = sum(len(v) for v in by_cod.values())
    print(f"Escrito {args.output} ({len(by_cod)} comarcas, {n} varas).")


if __name__ == "__main__":
    main()

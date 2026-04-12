# -*- coding: utf-8 -*-
"""Dados e leitura de tool/tjmt_varas.tsv (comarcas TJMT 1–79)."""
from __future__ import annotations

import csv
import unicodedata
from collections import defaultdict
from pathlib import Path

TSV = Path(__file__).resolve().parent / "tjmt_varas.tsv"

COMARCAS: list[tuple[int, str]] = [
    (1, "Cuiabá"),
    (2, "Rondonópolis"),
    (3, "Sinop"),
    (4, "Várzea Grande"),
    (5, "Alta Floresta"),
    (6, "Barra do Garças"),
    (7, "Cáceres"),
    (8, "Diamantino"),
    (9, "Lucas do Rio Verde"),
    (10, "Primavera do Leste"),
    (11, "Sorriso"),
    (12, "Tangará da Serra"),
    (13, "Água Boa"),
    (14, "Alto Araguaia"),
    (15, "Barra do Bugres"),
    (16, "Campo Novo do Parecis"),
    (17, "Canarana"),
    (18, "Chapada dos Guimarães"),
    (19, "Colíder"),
    (20, "Comodoro"),
    (21, "Jaciara"),
    (22, "Juara"),
    (23, "Juína"),
    (24, "Mirassol D'Oeste"),
    (25, "Nova Mutum"),
    (26, "Nova Xavantina"),
    (27, "Paranatinga"),
    (28, "Peixoto de Azevedo"),
    (29, "Pontes e Lacerda"),
    (30, "Porto Alegre do Norte"),
    (31, "Poxoréu"),
    (32, "São José do Rio Claro"),
    (33, "Vila Rica"),
    (34, "Alto Garças"),
    (35, "Alto Taquari"),
    (36, "Apiacás"),
    (37, "Araputanga"),
    (38, "Arenápolis"),
    (39, "Aripuanã"),
    (40, "Brasnorte"),
    (41, "Campinápolis"),
    (42, "Campo Verde"),
    (43, "Cláudia"),
    (44, "Colniza"),
    (45, "Cotriguaçu"),
    (46, "Dom Aquino"),
    (47, "Feliz Natal"),
    (48, "Guarantã do Norte"),
    (49, "Guiratinga"),
    (50, "Itaúba"),
    (51, "Itiquira"),
    (52, "Jauru"),
    (53, "Juscimeira"),
    (54, "Marcelândia"),
    (55, "Matupá"),
    (56, "Nobres"),
    (57, "Nortelândia"),
    (58, "Nova Canaã do Norte"),
    (59, "Nova Monte Verde"),
    (60, "Nova Ubiratã"),
    (61, "Novo São Joaquim"),
    (62, "Paranaíta"),
    (63, "Pedra Preta"),
    (64, "Poconé"),
    (65, "Porto dos Gaúchos"),
    (66, "Porto Esperidião"),
    (67, "Querência"),
    (68, "Ribeirão Cascalheira"),
    (69, "Rio Branco"),
    (70, "Rosário Oeste"),
    (71, "Sto Antônio do Leverger"),
    (72, "S. Félix do Araguaia"),
    (73, "S. José dos Quatro Marcos"),
    (74, "Sapezal"),
    (75, "Tabaporã"),
    (76, "Tapurah"),
    (77, "Terra Nova do Norte"),
    (78, "Vera"),
    (79, "Vila Bela da SS. Trindade"),
]

ALIASES = {
    "Paranaita": "Paranaíta",
}

NAME_TO_COD = {name: cod for cod, name in COMARCAS}


def build_nome(unidade: str, titular: str, subst: str) -> str:
    u, t, su = unidade.strip(), titular.strip(), subst.strip()
    nome = f"{u} — {t}" if t else u
    if su:
        nome = f"{nome} · Subst.: {su}"
    return nome


def load_grouped(tsv_path: Path | None = None) -> dict[int, list[tuple[str, str, str]]]:
    path = tsv_path or TSV
    by_cod: dict[int, list[tuple[str, str, str]]] = defaultdict(list)
    with path.open(encoding="utf-8", newline="") as f:
        for row in csv.reader(f, delimiter="\t"):
            if not row or not row[0].strip():
                continue
            while len(row) < 4:
                row.append("")
            com_raw = unicodedata.normalize("NFC", row[0].strip())
            com = ALIASES.get(com_raw, com_raw)
            cod = NAME_TO_COD.get(com)
            if cod is None:
                raise ValueError(f"Comarca desconhecida no TSV: {com_raw!r}")
            by_cod[cod].append((row[1], row[2], row[3]))
    return by_cod

#!/usr/bin/env python3
"""Build PlanMyMeals/Resources/Seed/foods.json from the INSA food composition table.

Usage:
    python3 -I Tools/insa/convert_insa.py path/to/insa_tca.xlsx

The Excel (Base de Dados da Composição de Alimentos) is downloaded from
https://portfir.insa.min-saude.pt/ and is not kept in git. The foods to export, with the app's
own names, store sections and unit weights, are listed in Tools/insa/foods.csv. Foods that aren't
in the table can take the values of a product label from Tools/insa/label_nutrition.csv, and
Tools/insa/packages.csv gives the usual package of the foods bought packed, for the shopping list.

Only the Python standard library is used: an .xlsx file is a zip of XML parts.
"""

import argparse
import csv
import json
import re
import sys
import unicodedata
import xml.etree.ElementTree as ET
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DEFAULT_SELECTION = ROOT / "Tools" / "insa" / "foods.csv"
DEFAULT_LABELS = ROOT / "Tools" / "insa" / "label_nutrition.csv"
DEFAULT_PACKAGES = ROOT / "Tools" / "insa" / "packages.csv"
DEFAULT_OUTPUT = ROOT / "PlanMyMeals" / "Resources" / "Seed" / "foods.json"

# Raw values of StoreSection in the app.
SECTIONS = ["produce", "butcher", "fishmonger", "deli", "dairyAndEggs", "bakery", "pantry", "frozen", "other"]
KEY_PATTERN = re.compile(r"^[a-z0-9]+(-[a-z0-9]+)*$")

# Columns of the INSA sheet, found by their header with the whitespace collapsed.
COLUMNS = {
    "code": "Cod",
    "name": "Nome do alimento",
    "group": "Nível 1",
    "energy_kcal": "Energia [kcal]",
    "protein": "Proteínas [g]",
    "carbohydrates": "Hidratos de carbono [g]",
    "fat": "Lípidos [g]",
    "fiber": "Fibra [g]",
    "alcohol": "Álcool [g]",
    "organic_acids": "Ácidos orgânicos [g]",
}
NUTRIENTS = {
    "energyKcal": "energy_kcal",
    "protein": "protein",
    "carbohydrates": "carbohydrates",
    "fat": "fat",
    "fiber": "fiber",
}
# Values of this group are per 100 ml, but the app stores everything per 100 g.
ALCOHOLIC_DRINKS = "Bebidas alcoólicas"

SOURCE = "Base de Dados da Composição de Alimentos. Instituto Nacional de Saúde Doutor Ricardo Jorge, I. P. - INSA. {version}"

NS = "{http://schemas.openxmlformats.org/spreadsheetml/2006/main}"
RELATIONSHIP_ID = "{http://schemas.openxmlformats.org/officeDocument/2006/relationships}id"


class ConversionError(Exception):
    pass


def text(value):
    """Unicode-normalized text with the whitespace collapsed."""
    return " ".join(unicodedata.normalize("NFC", value or "").split())


def parse_xml(data):
    # The parts of an .xlsx file never declare entities: refuse them instead of expanding them.
    if b"<!DOCTYPE" in data or b"<!ENTITY" in data:
        raise ConversionError("unexpected DOCTYPE in the Excel file")
    return ET.fromstring(data)


def column_index(cell_reference):
    index = 0
    for letter in re.match(r"[A-Z]+", cell_reference).group(0):
        index = index * 26 + ord(letter) - ord("A") + 1
    return index - 1


def read_sheet(xlsx_path):
    """Returns the name of the INSA sheet and its rows, as lists of cell strings."""
    with zipfile.ZipFile(str(xlsx_path)) as archive:
        shared_strings = []
        if "xl/sharedStrings.xml" in archive.namelist():
            for item in parse_xml(archive.read("xl/sharedStrings.xml")).iter(NS + "si"):
                shared_strings.append("".join(part.text or "" for part in item.iter(NS + "t")))
        workbook = parse_xml(archive.read("xl/workbook.xml"))
        relationships = parse_xml(archive.read("xl/_rels/workbook.xml.rels"))
        targets = {relationship.get("Id"): relationship.get("Target") for relationship in relationships}
        for sheet in workbook.iter(NS + "sheet"):
            name = sheet.get("name")
            if name.startswith("INSA"):
                target = targets[sheet.get(RELATIONSHIP_ID)].lstrip("/")
                part = target if target.startswith("xl/") else "xl/" + target
                return name, list(sheet_rows(parse_xml(archive.read(part)), shared_strings))
    raise ConversionError("there is no INSA sheet in the Excel file")


def sheet_rows(sheet, shared_strings):
    for row in sheet.iter(NS + "row"):
        cells = {}
        for cell in row.iter(NS + "c"):
            value = cell.find(NS + "v")
            if cell.get("t") == "inlineStr":
                content = "".join(part.text or "" for part in cell.iter(NS + "t"))
            elif value is None:
                continue
            elif cell.get("t") == "s":
                content = shared_strings[int(value.text)]
            else:
                content = value.text
            cells[column_index(cell.get("r"))] = content
        yield [cells.get(index, "") for index in range(max(cells) + 1 if cells else 0)]


def table_version(sheet_name):
    """E.g. "v 7.1 - 2026" from the sheet "INSA - BDCA_v 7.1 - 2026"."""
    match = re.search(r"v\s*(\d+(?:\.\d+)*)\s*-\s*(\d{4})", sheet_name)
    if not match:
        raise ConversionError("can't find the table version in the sheet name {!r}".format(sheet_name))
    return "v {} - {}".format(match.group(1), match.group(2))


def read_insa_foods(rows):
    """INSA foods by code, as dictionaries with the fields of COLUMNS."""
    for header_index, row in enumerate(rows):
        headers = [text(cell) for cell in row]
        if COLUMNS["code"] in headers and COLUMNS["name"] in headers:
            break
    else:
        raise ConversionError("can't find the header row of the INSA sheet")
    missing = [title for title in COLUMNS.values() if title not in headers]
    if missing:
        raise ConversionError("columns missing from the INSA sheet: " + ", ".join(missing))
    indices = {field: headers.index(title) for field, title in COLUMNS.items()}

    foods = {}
    for row in rows[header_index + 1:]:
        values = {field: text(row[index]) if index < len(row) else "" for field, index in indices.items()}
        if values["code"]:
            foods[values["code"]] = values
    return foods


def number(value, field, code):
    try:
        return float(value) if value != "" else 0.0
    except ValueError:
        raise ConversionError("INSA {}: {} is not a number ({!r})".format(code, field, value))


def clean(value):
    """Rounds away the binary noise of the Excel values (17.399999999999999 -> 17.4)."""
    value = round(value, 2)
    return int(value) if value == int(value) else value


def nutrition_of(insa_food):
    code = insa_food["code"]
    for field in NUTRIENTS.values():
        if insa_food[field] == "":
            raise ConversionError("INSA {} has no value for {}".format(code, field))
    values = {field: number(insa_food[field], field, code) for field in COLUMNS if field not in ("code", "name", "group")}
    return {key: clean(values[field]) for key, field in NUTRIENTS.items()}, values


def energy_warning(key, values):
    """Checks the energy against the EU factors (Regulation 1169/2011), to catch swapped columns."""
    expected = (4 * values["protein"] + 4 * values["carbohydrates"] + 9 * values["fat"]
                + 2 * values["fiber"] + 7 * values["alcohol"] + 3 * values["organic_acids"])
    stated = values["energy_kcal"]
    if abs(stated - expected) > max(3.0, 0.05 * stated):
        return "{}: {:g} kcal stated, the macronutrients give {:.0f} kcal".format(key, stated, expected)
    return None


def read_labels(labels_path):
    """Values per 100 g copied from a product label, by food key, for foods that aren't in the table."""
    labels = {}
    with open(str(labels_path), encoding="utf-8", newline="") as file:
        for line, row in enumerate(csv.DictReader(file), start=2):
            row = {column: text(value) for column, value in row.items()}
            where = "{} line {}".format(labels_path.name, line)
            key = row["key"]
            if key in labels:
                raise ConversionError("{}: repeated key {!r}".format(where, key))
            if not row["source"]:
                raise ConversionError("{}: missing source".format(where))
            values = {"alcohol": 0.0, "organic_acids": 0.0}
            for field in NUTRIENTS.values():
                try:
                    values[field] = float(row[field])
                except ValueError:
                    raise ConversionError("{}: {} must be a number".format(where, field))
                if values[field] < 0:
                    raise ConversionError("{}: {} can't be negative".format(where, field))
            if values["energy_kcal"] == 0:
                raise ConversionError("{}: energy_kcal must be positive".format(where))
            labels[key] = {"where": where, "source": row["source"], "values": values}
    return labels


def positive_number(row, column, line, source="foods.csv"):
    value = row[column].strip()
    if not value:
        return None
    try:
        parsed = float(value)
    except ValueError:
        parsed = 0
    if parsed <= 0:
        raise ConversionError("{} line {}: {} must be a positive number".format(source, line, column))
    return clean(parsed)


def read_packages(packages_path):
    """The usual package of each food, by key: its weight in grams and what it's called ("lata")."""
    packages = {}
    with open(str(packages_path), encoding="utf-8", newline="") as file:
        for line, row in enumerate(csv.DictReader(file), start=2):
            row = {column: text(value) for column, value in row.items()}
            where = "{} line {}".format(packages_path.name, line)
            if row["key"] in packages:
                raise ConversionError("{}: repeated key {!r}".format(where, row["key"]))
            if not row["package_name"]:
                raise ConversionError("{}: missing package_name".format(where))
            grams = positive_number(row, "package_grams", line, packages_path.name)
            if grams is None:
                raise ConversionError("{}: missing package_grams".format(where))
            packages[row["key"]] = {"grams": grams, "name": row["package_name"]}
    return packages


def convert(rows_by_code, selection_path, labels, packages=None):
    foods, warnings, keys = [], [], set()
    labels = dict(labels)
    packages = dict(packages or {})
    with open(str(selection_path), encoding="utf-8", newline="") as selection:
        for line, row in enumerate(csv.DictReader(selection), start=2):
            row = {column: text(value) for column, value in row.items()}
            key, code = row["key"], row["insa_code"]
            if not KEY_PATTERN.match(key):
                raise ConversionError("foods.csv line {}: invalid key {!r}".format(line, key))
            if key in keys:
                raise ConversionError("foods.csv line {}: repeated key {!r}".format(line, key))
            keys.add(key)
            if row["section"] not in SECTIONS:
                raise ConversionError("foods.csv line {}: unknown section {!r}".format(line, row["section"]))
            if not row["name"]:
                raise ConversionError("foods.csv line {}: missing name".format(line))

            food = {"key": key, "name": row["name"], "section": row["section"]}
            label = labels.pop(key, None)
            if code:
                if label is not None:
                    raise ConversionError("{}: {} already has INSA data".format(label["where"], key))
                insa_food = rows_by_code.get(code)
                if insa_food is None:
                    raise ConversionError("foods.csv line {}: INSA code {} doesn't exist".format(line, code))
                if insa_food["name"] != row["insa_name"]:
                    raise ConversionError(
                        "foods.csv line {}: INSA {} is now {!r}, not {!r}; check it and update insa_name".format(
                            line, code, insa_food["name"], row["insa_name"]))
                if insa_food["group"] == ALCOHOLIC_DRINKS:
                    raise ConversionError("foods.csv line {}: INSA {} is given per 100 ml".format(line, code))
                food["nutritionPer100g"], values = nutrition_of(insa_food)
                warning = energy_warning(key, values)
                if warning:
                    warnings.append(warning)
            elif row["insa_name"]:
                raise ConversionError("foods.csv line {}: insa_name without insa_code".format(line))
            if label is not None:
                food["nutritionPer100g"] = {name: clean(label["values"][field]) for name, field in NUTRIENTS.items()}
                food["nutritionSource"] = label["source"]
                warning = energy_warning(key, label["values"])
                if warning:
                    warnings.append(warning)

            grams_per_piece = positive_number(row, "grams_per_piece", line)
            if grams_per_piece is not None:
                food["gramsPerPiece"] = grams_per_piece
            if row["piece_name"]:
                if grams_per_piece is None:
                    raise ConversionError("foods.csv line {}: piece_name without grams_per_piece".format(line))
                food["pieceName"] = row["piece_name"]
            grams_per_ml = positive_number(row, "grams_per_ml", line)
            if grams_per_ml is not None:
                food["gramsPerMilliliter"] = grams_per_ml
            if code:
                food["insa"] = {"code": code, "name": insa_food["name"]}
            package = packages.pop(key, None)
            if package is not None:
                food["package"] = package
            if row["note"]:
                food["note"] = row["note"]
            foods.append(food)
    if labels or packages:
        raise ConversionError("not in foods.csv: " + ", ".join(sorted(set(labels) | set(packages))))
    return foods, warnings


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("xlsx", type=Path, help="the INSA Excel file (insa_tca.xlsx)")
    parser.add_argument("--selection", type=Path, default=DEFAULT_SELECTION, help="default: Tools/insa/foods.csv")
    parser.add_argument("--labels", type=Path, default=DEFAULT_LABELS, help="default: Tools/insa/label_nutrition.csv")
    parser.add_argument("--packages", type=Path, default=DEFAULT_PACKAGES, help="default: Tools/insa/packages.csv")
    parser.add_argument("--output", type=Path, default=DEFAULT_OUTPUT, help="default: PlanMyMeals/Resources/Seed/foods.json")
    arguments = parser.parse_args()

    try:
        sheet_name, rows = read_sheet(arguments.xlsx)
        source = SOURCE.format(version=table_version(sheet_name))
        foods, warnings = convert(read_insa_foods(rows), arguments.selection, read_labels(arguments.labels), read_packages(arguments.packages))
    except (ConversionError, OSError, zipfile.BadZipFile, ET.ParseError) as error:
        sys.exit("error: {}".format(error))

    document = {"source": source, "foods": foods}
    arguments.output.parent.mkdir(parents=True, exist_ok=True)
    arguments.output.write_text(json.dumps(document, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    for warning in warnings:
        print("warning: " + warning, file=sys.stderr)
    from_insa = sum(1 for food in foods if "insa" in food)
    from_labels = sum(1 for food in foods if "nutritionSource" in food)
    print("{} foods ({} with INSA data, {} from product labels, {}) -> {}".format(
        len(foods), from_insa, from_labels, sheet_name, arguments.output))


if __name__ == "__main__":
    main()

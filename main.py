"""Olist-Pipeline: CSV -> DuckDB mit Ziel-Tabellen für das Kampagnenmanagement.

Aufruf:
    uv run python main.py                 # baut data_processed/olist.duckdb
    uv run python main.py --db pfad.duckdb

Schichten (Ordner in sql/ -> Schema in der DuckDB):
    raw           CSVs unverändert, alles VARCHAR
    staging       typisiert und bereinigt, 1:1 zur Quelle
    intermediate  technische Verdichtungen (z.B. Zahlungen je Bestellung)
    marts         Ziel-Tabellen für die Kampagnenmanagerin (deutsche Spaltennamen)
    meta          Ergebnis der Qualitätsprüfungen

Konventionen für sql/:
    * Jede Datei enthält genau EIN SELECT. Dateiname ohne Zahlen-Präfix = Tabellenname,
      ausgeführt wird sortiert nach Ordner und Dateiname.
    * Der Kommentarblock am Dateianfang wird zum Tabellenkommentar.
    * Ein Kommentar hinter einer Spalte (`... AS umsatz,  -- Beschreibung`) wird zum
      Spaltenkommentar. So steht die Doku direkt in der DuckDB (duckdb_columns()).
    * Prüfungen in 04_checks liefern die fehlerhaften Zeilen (0 Zeilen = OK).
      `-- severity: warn` in der ersten Zeile = bekannte Auffälligkeit, nur Warnung.
      Alle anderen Prüfungen sind Fehler: Die alte DB bleibt dann unverändert.
"""

from __future__ import annotations

import argparse
import logging
import os
import re
import sys
import time
from dataclasses import dataclass
from datetime import datetime
from pathlib import Path

import duckdb

# --- Konfiguration -----------------------------------------------------------

BASE_DIR = Path(__file__).resolve().parent
RAW_DIR = BASE_DIR / "data_raw"
SQL_DIR = BASE_DIR / "sql"
LOG_DIR = BASE_DIR / "logs"
DEFAULT_DB_PATH = BASE_DIR / "data_processed" / "olist.duckdb"
DATA_PROCESSED_DIR = BASE_DIR / "data_processed"

RAW_TABLES = {
    "orders": "olist_orders_dataset.csv",
    "order_items": "olist_order_items_dataset.csv",
    "customers": "olist_customers_dataset.csv",
    "products": "olist_products_dataset.csv",
    "category_translation": "product_category_name_translation.csv",
    "order_payments": "olist_order_payments_dataset.csv",
    "order_reviews": "olist_order_reviews_dataset.csv",
    "sellers": "olist_sellers_dataset.csv",
    "geolocation": "olist_geolocation_dataset.csv",
}

LAYERS = {
    "01_staging": "staging",
    "02_intermediate": "intermediate",
    "03_marts": "marts",
}
CHECKS_DIR = SQL_DIR / "04_checks"

# Letzter Bezeichner vor einem Zeilenkommentar: "... AS umsatz,  -- Text" oder "b.kunden_id,  -- Text"
COLUMN_DOC = re.compile(r"(\w+)\s*,?\s*--\s*(.+?)\s*$")

log = logging.getLogger("pipeline")


# --- SQL-Dateien -------------------------------------------------------------

@dataclass
class SqlFile:
    path: Path

    @property
    def text(self) -> str:
        return self.path.read_text(encoding="utf-8")

    @property
    def name(self) -> str:
        """'03_kunden.sql' -> 'kunden'"""
        return re.sub(r"^\d+_", "", self.path.stem)

    @property
    def select(self) -> str:
        return self.text.strip().rstrip(";").strip()

    @property
    def header(self) -> str:
        """Kommentarblock am Dateianfang (ohne '-- severity: ...')."""
        lines = []
        for line in self.text.splitlines():
            if not line.startswith("--"):
                break
            content = line.removeprefix("--").strip()
            if not content.lower().startswith("severity:"):
                lines.append(content)
        return " ".join(lines).strip()

    @property
    def severity(self) -> str:
        first = self.text.splitlines()[0].lower() if self.text else ""
        return "warn" if re.match(r"--\s*severity:\s*warn", first) else "error"

    def column_docs(self) -> dict[str, str]:
        """Spaltenkommentare: letzte Fundstelle gewinnt (das finale SELECT steht unten)."""
        docs = {}
        for line in self.text.splitlines():
            if m := COLUMN_DOC.search(line):
                docs[m.group(1).lower()] = m.group(2)
        return docs

    def rel(self) -> Path:
        return self.path.relative_to(BASE_DIR)


def sql_files(folder: Path) -> list[SqlFile]:
    return [SqlFile(p) for p in sorted(folder.glob("*.sql"))]


def quote(text: str) -> str:
    return "'" + text.replace("'", "''") + "'"


def row_count(con: duckdb.DuckDBPyConnection, table: str) -> int:
    return con.execute(f"SELECT count(*) FROM {table}").fetchone()[0]


# --- Pipeline-Schritte -------------------------------------------------------

def load_raw(con: duckdb.DuckDBPyConnection) -> None:
    log.info("== raw")
    con.execute("CREATE SCHEMA raw")
    for table, filename in RAW_TABLES.items():
        path = RAW_DIR / filename
        if not path.exists():
            raise FileNotFoundError(f"{path} fehlt. Erst scripts/download_data.sh ausführen.")
        con.execute(
            f"CREATE TABLE raw.{table} AS "
            "SELECT * FROM read_csv(?, header = true, all_varchar = true)",
            [str(path)],
        )
        con.execute(f"COMMENT ON TABLE raw.{table} IS {quote('Quelle: data_raw/' + filename)}")
        log.info("raw.%-28s %9d Zeilen", table, row_count(con, f"raw.{table}"))


def build_layers(con: duckdb.DuckDBPyConnection) -> None:
    for folder, schema in LAYERS.items():
        files = sql_files(SQL_DIR / folder)
        log.info("== %s (%d Dateien)", schema, len(files))
        con.execute(f"CREATE SCHEMA {schema}")
        for f in files:
            table = f"{schema}.{f.name}"
            start = time.perf_counter()
            try:
                con.execute(f"CREATE TABLE {table} AS (\n{f.select}\n)")
            except duckdb.Error as exc:
                raise RuntimeError(f"Fehler in {f.rel()}: {exc}") from exc
            document(con, schema, f)
            log.info("%-32s %9d Zeilen  (%.2fs)", table, row_count(con, table), time.perf_counter() - start)


def document(con: duckdb.DuckDBPyConnection, schema: str, f: SqlFile) -> None:
    """Schreibt Tabellen- und Spaltenkommentare aus der SQL-Datei in die DuckDB."""
    if f.header:
        con.execute(f"COMMENT ON TABLE {schema}.{f.name} IS {quote(f.header)}")
    columns = {
        row[0].lower()
        for row in con.execute(
            "SELECT column_name FROM duckdb_columns() WHERE schema_name = ? AND table_name = ?",
            [schema, f.name],
        ).fetchall()
    }
    for column, doc in f.column_docs().items():
        if column in columns:
            con.execute(f"COMMENT ON COLUMN {schema}.{f.name}.{column} IS {quote(doc)}")


def run_checks(con: duckdb.DuckDBPyConnection) -> tuple[int, int]:
    """Gibt (Anzahl Fehler, Anzahl Warnungen) zurück und schreibt meta.qualitaetspruefungen."""
    files = sql_files(CHECKS_DIR)
    log.info("== Prüfungen (%d Dateien)", len(files))
    con.execute("CREATE SCHEMA meta")
    con.execute(
        "CREATE TABLE meta.qualitaetspruefungen ("
        "pruefung VARCHAR, beschreibung VARCHAR, schweregrad VARCHAR, "
        "auffaellige_zeilen BIGINT, status VARCHAR, zeitpunkt TIMESTAMP)"
    )
    errors = warnings = 0
    now = datetime.now()
    for f in files:
        try:
            n = con.execute(f"SELECT count(*) FROM (\n{f.select}\n)").fetchone()[0]
        except duckdb.Error as exc:
            raise RuntimeError(f"Fehler in {f.rel()}: {exc}") from exc

        if n == 0:
            status = "OK"
            log.info("OK      %s", f.name)
        else:
            sample = con.execute(f"SELECT * FROM (\n{f.select}\n) LIMIT 3").fetchall()
            if f.severity == "warn":
                status, warnings = "WARNUNG", warnings + 1
                log.warning("WARNUNG %s: %d Zeilen, z.B. %s", f.name, n, sample)
            else:
                status, errors = "FEHLER", errors + 1
                log.error("FEHLER  %s: %d Zeilen, z.B. %s", f.name, n, sample)
        con.execute(
            "INSERT INTO meta.qualitaetspruefungen VALUES (?, ?, ?, ?, ?, ?)",
            [f.name, f.header, f.severity, n, status, now],
        )
    return errors, warnings


def log_marts(con: duckdb.DuckDBPyConnection) -> None:
    log.info("== Ziel-Tabellen (Schema marts)")
    rows = con.execute(
        "SELECT t.table_name, t.estimated_size, count(c.column_name) "
        "FROM duckdb_tables() t JOIN duckdb_columns() c USING (schema_name, table_name) "
        "WHERE t.schema_name = 'marts' GROUP BY ALL ORDER BY t.table_name"
    ).fetchall()
    for table, _, n_cols in rows:
        log.info("marts.%-26s %9d Zeilen  %3d Spalten", table, row_count(con, f"marts.{table}"), n_cols)


def export_marts(db_path: Path, out_dir: Path) -> None:
    """Schreibt jede Tabelle aus dem Schema marts als CSV (mit Kopfzeile, UTF-8) nach out_dir."""
    log.info("== CSV-Export nach %s", out_dir.relative_to(BASE_DIR))
    out_dir.mkdir(parents=True, exist_ok=True)
    with duckdb.connect(str(db_path), read_only=True) as con:
        tables = [r[0] for r in con.execute(
            "SELECT table_name FROM duckdb_tables() WHERE schema_name = 'marts' ORDER BY table_name"
        ).fetchall()]
        for table in tables:
            path = out_dir / f"{table}.csv"
            con.execute(f"COPY marts.{table} TO {quote(str(path))} (HEADER, DELIMITER ',')")
            log.info("%-36s %6.1f MB", path.name, path.stat().st_size / 1e6)


# --- Einstiegspunkt ----------------------------------------------------------

def setup_logging() -> Path:
    LOG_DIR.mkdir(exist_ok=True)
    log_file = LOG_DIR / f"pipeline_{datetime.now():%Y%m%d_%H%M%S}.log"
    fmt = logging.Formatter("%(asctime)s | %(levelname)-7s | %(message)s", "%H:%M:%S")
    for handler in (logging.StreamHandler(sys.stdout), logging.FileHandler(log_file, encoding="utf-8")):
        handler.setFormatter(fmt)
        log.addHandler(handler)
    log.setLevel(logging.INFO)
    return log_file


def main() -> int:
    parser = argparse.ArgumentParser(description="Baut die Olist-DuckDB aus data_raw/ und sql/.")
    parser.add_argument("--db", type=Path, default=DEFAULT_DB_PATH, help="Ziel-Datei der DuckDB")
    args = parser.parse_args()

    log_file = setup_logging()
    db_path: Path = args.db.resolve()
    tmp_path = db_path.with_name(db_path.name + ".tmp")
    db_path.parent.mkdir(parents=True, exist_ok=True)
    tmp_path.unlink(missing_ok=True)

    log.info("Baue %s (Log: %s)", db_path, log_file.relative_to(BASE_DIR))
    start = time.perf_counter()
    try:
        # In eine temporäre Datei bauen: Bei Fehlern bleibt die alte DB unangetastet.
        with duckdb.connect(str(tmp_path)) as con:
            load_raw(con)
            build_layers(con)
            errors, warnings = run_checks(con)
            log_marts(con)
        if errors:
            raise RuntimeError(f"{errors} Prüfung(en) fehlgeschlagen, alte DB bleibt bestehen")
        os.replace(tmp_path, db_path)
        # Export erst nach bestandenen Prüfungen: CSVs und DB haben immer denselben Stand.
        export_marts(db_path, DATA_PROCESSED_DIR)
    except Exception as exc:
        log.error("Pipeline abgebrochen: %s", exc)
        tmp_path.unlink(missing_ok=True)
        return 1

    log.info("Fertig in %.1fs (%d Warnung(en)) -> %s", time.perf_counter() - start, warnings, db_path)
    return 0


if __name__ == "__main__":
    sys.exit(main())

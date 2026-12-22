#!/usr/bin/env python3
"""Esegue il codice dei `#run-box` di una lezione e ne salva i risultati.

    python3 scripts/run-code.py lezione.typ            # -> lezione.run.json
    python3 scripts/run-code.py lezione.typ --check    # non scrive: confronta

Typst non puo' lanciare programmi. Questo script chiede a Typst l'elenco dei
blocchi (`typst query`), li esegue e scrive un file JSON che la lezione rilegge
con `run-results: json("lezione.run.json")`. Va rilanciato quando cambia il
codice; chi compila soltanto non ha bisogno ne' di Python ne' dei dati.

- SQL: SQLite, attraverso il modulo `sqlite3` di Python. Si lavora sempre su
  una copia in memoria: il file del database non viene mai modificato.
- Python: l'interprete che lancia lo script, o quello di `--python`. Per avere
  matplotlib senza installarlo:
      uv run --with matplotlib scripts/run-code.py lezione.typ

I blocchi vengono eseguiti sul serio, con i permessi di chi lancia lo script:
usarlo solo su sorgenti di cui ci si fida.

Un errore non previsto ferma tutto e lascia intatti i risultati di prima. Un
blocco che *deve* fallire lo dichiara con `error: true`, e allora e' un errore
che riesca. Serve Python 3.9 o successivo, senza altre dipendenze.
"""

import argparse
import json
import os
import pathlib
import subprocess
import sys
import tempfile
import time

MAX_ROWS = 500


def empty_result():
    return {"text": "", "tables": [], "images": [], "changes": None, "error": None}


def make_table(columns, rows):
    """Le celle diventano testo qui: Typst scriverebbe 149.0 come 149."""

    def cell(v):
        if v is None or isinstance(v, str):
            return v
        if isinstance(v, bytes):
            return "x'" + v.hex() + "'"
        return str(v)

    def numeric(i):
        values = [r[i] for r in rows if r[i] is not None]
        return bool(values) and not any(isinstance(v, (str, bytes)) for v in values)

    return {
        "columns": [str(c) for c in columns],
        "numeric": [numeric(i) for i in range(len(columns))],
        "rows": [[cell(v) for v in r] for r in rows[:MAX_ROWS]],
        "total": len(rows),
    }


# --- SQL ---------------------------------------------------------------------


def split_statements(sql):
    import sqlite3

    start = 0
    for i, ch in enumerate(sql):
        if ch == ";" and sqlite3.complete_statement(sql[start : i + 1]):
            yield sql[start : i + 1]
            start = i + 1
    if sql[start:].strip():
        yield sql[start:]


def open_copy(path):
    """Una copia in memoria di un database, o di quello che crea uno script."""
    import sqlite3

    # isolation_level=None: BEGIN, COMMIT e ROLLBACK sono quelli del blocco,
    # non quelli che il modulo aggiungerebbe di sua iniziativa.
    conn = sqlite3.connect(":memory:", isolation_level=None)
    if path is None:
        return conn
    if not path.is_file():
        raise FileNotFoundError(f"database non trovato: {path}")
    if path.suffix == ".sql":
        conn.executescript(path.read_text(encoding="utf-8"))
        # Uno script puo' accendere le chiavi esterne: si riparte dal default,
        # cosi' un .sql e il .db che ne deriva danno gli stessi risultati.
        conn.execute("PRAGMA foreign_keys = OFF")
    else:
        source = sqlite3.connect(path.resolve().as_uri() + "?mode=ro", uri=True)
        source.backup(conn)
        source.close()
    return conn


def run_sql(blocks, path, timeout):
    import sqlite3

    conn = open_copy(path)
    out = []
    for block in blocks:
        deadline = time.monotonic() + timeout
        conn.set_progress_handler(lambda: time.monotonic() > deadline, 10000)
        result = empty_result()
        try:
            if block["setup"]:
                for statement in split_statements(block["setup"]):
                    conn.execute(statement).fetchall()
            for statement in split_statements(block["code"]):
                cursor = conn.execute(statement)
                if cursor.description:
                    rows = cursor.fetchall()
                    result["tables"].append(
                        make_table([d[0] for d in cursor.description], rows)
                    )
                elif cursor.rowcount >= 0:
                    result["changes"] = (result["changes"] or 0) + cursor.rowcount
        except sqlite3.Error as e:
            late = time.monotonic() > deadline
            result["error"] = f"Error: tempo scaduto ({timeout} s)" if late else f"Error: {e}"
        out.append(result)
    conn.close()
    return out


# --- Python ------------------------------------------------------------------


def run_python(blocks, args):
    """Una sessione e' un processo: i blocchi si passano le variabili."""
    with tempfile.TemporaryDirectory() as tmp:
        todo, done = pathlib.Path(tmp, "todo.json"), pathlib.Path(tmp, "done.json")
        todo.write_text(json.dumps(blocks), encoding="utf-8")
        env = dict(os.environ, MPLBACKEND="Agg", PYTHONHASHSEED="0", PYTHONIOENCODING="utf-8")
        failure = None
        try:
            p = subprocess.run(
                [args.python, os.path.abspath(__file__), "--worker", str(todo), str(done), args.style],
                cwd=args.source.parent,
                env=env,
                stdin=subprocess.DEVNULL,
                stdout=sys.stderr,
                timeout=args.timeout,
            )
            if p.returncode != 0:
                failure = f"Error: il processo Python e' terminato con codice {p.returncode}"
        except subprocess.TimeoutExpired:
            failure = f"Error: tempo scaduto ({args.timeout} s)"
        out = json.loads(done.read_text(encoding="utf-8")) if done.exists() else []
    while len(out) < len(blocks):
        out.append(dict(empty_result(), error=failure or "Error: blocco non eseguito"))
    return out


def worker(todo, done, style):
    """Gira nell'interprete dei blocchi, uno per sessione."""
    import ast
    import contextlib
    import io
    import linecache
    import traceback
    import types

    with open(todo, encoding="utf-8") as f:
        blocks = json.load(f)
    # Lo stile si applica solo a chi fa grafici: importare matplotlib costa.
    source = "\n".join((b["setup"] or "") + b["code"] for b in blocks)
    if style == "uniud" and any(x in source for x in ("matplotlib", "seaborn", ".plot")):
        try:
            import uniud_mpl

            uniud_mpl.use()
        except ImportError as e:
            if (e.name or "").split(".")[0] != "matplotlib":
                raise
    # I moduli si cercano accanto alla lezione, non accanto a questo script.
    sys.path[0] = os.getcwd()
    sys.argv = [""]
    main = types.ModuleType("__main__")
    sys.modules["__main__"] = main

    def show(value, result, out):
        kind = type(value)
        first = value[0] if isinstance(value, (list, tuple)) and value else value
        if value is None or type(first).__module__.split(".")[0] == "matplotlib":
            return
        if kind.__module__.split(".")[0] == "pandas" and kind.__name__ == "DataFrame":
            frame = value if type(value.index).__name__ == "RangeIndex" else value.reset_index()
            rows = [
                [None if v != v else v for v in row]
                for row in frame.astype(object).values.tolist()
            ]
            result["tables"].append(make_table(frame.columns, rows))
        else:
            print(repr(value), file=out)

    def figures(result):
        plt = sys.modules.get("matplotlib.pyplot")
        if plt is None:
            return
        # Senza data e con un sale fisso, lo stesso grafico da' lo stesso file.
        plt.rcParams["svg.hashsalt"] = "uniud"
        for number in plt.get_fignums():
            buffer = io.StringIO()
            plt.figure(number).savefig(
                buffer, format="svg", bbox_inches="tight", metadata={"Date": None}
            )
            result["images"].append(buffer.getvalue())
        plt.close("all")

    def execute(code, name, result, out, echo):
        linecache.cache[name] = (len(code), None, code.splitlines(True), name)
        tree = ast.parse(code, name)
        last = None
        # Come in un notebook: il valore dell'ultima espressione si mostra, a
        # meno che la riga non finisca con un punto e virgola.
        if echo and tree.body and isinstance(tree.body[-1], ast.Expr):
            if not code.rstrip().endswith(";"):
                last = ast.Expression(tree.body.pop().value)
        exec(compile(tree, name, "exec"), main.__dict__)
        if last is not None:
            show(eval(compile(last, name, "eval"), main.__dict__), result, out)

    results = []
    for block in blocks:
        result, out = empty_result(), io.StringIO()
        try:
            with contextlib.redirect_stdout(out):
                if block["setup"]:
                    execute(block["setup"], "<setup>", result, out, echo=False)
                execute(block["code"], "<code>", result, out, echo=True)
                figures(result)
        except BaseException as e:
            tb = e.__traceback__
            while tb and tb.tb_frame.f_code.co_filename not in ("<code>", "<setup>"):
                tb = tb.tb_next
            lines = "".join(traceback.format_exception(type(e), e, tb)).splitlines()
            # Le sottolineature ~~^~~ cambiano da una versione all'altra.
            lines = [x for x in lines if not x.strip() or x.strip(" ~^")]
            result["error"] = "\n".join(lines)
        result["text"] = out.getvalue().rstrip()
        results.append(result)
        # Dopo ogni blocco: se il prossimo fa cadere il processo, questi restano.
        with open(done, "w", encoding="utf-8") as f:
            json.dump(results, f)


# --- la lezione --------------------------------------------------------------


def query(args):
    here = pathlib.Path(__file__).resolve().parent.parent
    command = [args.typst, "query", "--root", str(args.root), "--field", "value"]
    for fonts in (here / "fonts", here / "template" / "fonts"):
        if fonts.is_dir():
            command += ["--font-path", str(fonts)]
            break
    command += args.typst_args + [str(args.source), "<uniud-run>"]
    p = subprocess.run(command, capture_output=True, text=True, encoding="utf-8")
    if p.returncode != 0:
        sys.exit(p.stderr + "\nERRORE: Typst non riesce a leggere la lezione")
    return json.loads(p.stdout)


def label(block):
    first = next((x for x in block["code"].splitlines() if x.strip()), "")
    return f"pagina {block['page']}, {block['lang']}: {first.strip()}"


def unique(found):
    """Un blocco compare una volta per ogni passo della sua slide.

    Se compare due volte per davvero dentro una sessione il risultato puo'
    essere diverso, e serve `key:` per distinguerli.
    """
    blocks, seen = [], {}
    for block in found:
        places = seen.setdefault(block["id"], [])
        if not places:
            blocks.append(block)
        elif block["session"] is not None:
            slide, page = places[0]
            if block["slide"] != slide or block["page"] in [p for _, p in places]:
                sys.exit(
                    f"ERRORE: {label(block)}\n  lo stesso codice compare piu' volte nella "
                    f"sessione \"{block['session']}\": distingui le copie con `key: \"dopo\"`"
                )
        places.append((block["slide"], block["page"]))
    return blocks


def run(blocks, args):
    # I blocchi di una sessione si eseguono insieme, nell'ordine della lezione;
    # quelli senza sessione ciascuno per conto proprio.
    groups = {}
    for i, block in enumerate(blocks):
        name = ("solo", i) if block["session"] is None else ("session", block["session"])
        groups.setdefault((block["lang"], block["db"], name), []).append(block)
    results = {}
    for (lang, db, _), group in groups.items():
        if lang == "sql":
            path = None
            if db is not None:
                # Come nei percorsi di Typst: la barra iniziale e' la radice.
                path = args.root / db[1:] if db.startswith("/") else args.source.parent / db
            try:
                out = run_sql(group, path, args.timeout)
            except Exception as e:
                sys.exit(f"ERRORE: {label(group[0])}\n  {e}")
        else:
            out = run_python(group, args)
        results.update((b["id"], r) for b, r in zip(group, out))
    # Nell'ordine della lezione, cosi' le differenze in git si leggono.
    return {b["id"]: results[b["id"]] for b in blocks}


def main():
    if sys.argv[1:2] == ["--worker"]:
        return worker(*sys.argv[2:5])

    argv, typst_args = sys.argv[1:], []
    if "--" in argv:
        i = argv.index("--")
        argv, typst_args = argv[:i], argv[i + 1 :]
    parser = argparse.ArgumentParser(
        description="Esegue il codice dei #run-box di una lezione e ne salva i risultati.",
        epilog="Quello che segue `--` viene passato a typst.",
    )
    parser.add_argument("source", type=pathlib.Path, help="la lezione (.typ)")
    parser.add_argument("--results", type=pathlib.Path, help="file dei risultati (default: LEZIONE.run.json)")
    parser.add_argument("--root", type=pathlib.Path, help="radice dei percorsi per typst (default: cartella della lezione)")
    parser.add_argument("--python", default=sys.executable, help="interprete per i blocchi Python")
    parser.add_argument("--style", choices=("uniud", "none"), default="uniud", help="stile dei grafici matplotlib (default: uniud)")
    parser.add_argument("--timeout", type=float, default=60, help="secondi concessi a un blocco SQL o a una sessione Python (default: 60)")
    parser.add_argument("--check", action="store_true", help="non scrive: fallisce se i risultati salvati non sono aggiornati")
    parser.add_argument("--typst", default=os.environ.get("TYPST", "typst"), help="comando di typst")
    args = parser.parse_args(argv)
    args.typst_args = typst_args
    if not args.source.is_file():
        sys.exit(f"ERRORE: file non trovato: {args.source}")
    args.source = args.source.resolve()
    args.root = (args.root or args.source.parent).resolve()
    target = args.results or args.source.with_suffix(".run.json")

    # La lezione legge il file dei risultati: la prima volta deve gia' esserci.
    created = not target.exists()
    if created:
        target.write_text("{}\n", encoding="utf-8")
    ok = False
    try:
        blocks = unique(query(args))
        results = run(blocks, args)
        wrong = 0
        for block in blocks:
            error = results[block["id"]]["error"]
            if bool(error) != block["error"]:
                wrong += 1
                print(f"ERRORE: {label(block)}", file=sys.stderr)
                detail = error or "il blocco dichiara `error: true` ma riesce"
                print("  " + detail.replace("\n", "\n  "), file=sys.stderr)
        if wrong:
            sys.exit(f"{wrong} blocchi su {len(blocks)} da sistemare: risultati non aggiornati")
        text = json.dumps(results, ensure_ascii=False, indent=1) + "\n"
        if args.check:
            if created or target.read_text(encoding="utf-8") != text:
                sys.exit(f"{target}: risultati non aggiornati, rilancia senza --check")
            print(f"{target}: {len(blocks)} blocchi, risultati aggiornati")
        else:
            target.write_text(text, encoding="utf-8")
            ok = True
            print(f"{target}: {len(blocks)} blocchi eseguiti")
    finally:
        if created and not ok:
            target.unlink()


if __name__ == "__main__":
    main()

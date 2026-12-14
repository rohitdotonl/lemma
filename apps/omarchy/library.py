"""Lemma's private SQLite library. Only explicit lookups record a visit."""

import os
import sqlite3
import time
from contextlib import closing, contextmanager
from pathlib import Path


def library_path():
    base = Path(os.environ.get("XDG_DATA_HOME") or Path.home() / ".local/share")
    return base / "omarchy-dictionary/library.sqlite3"


@contextmanager
def connect(engine=None):
    path = library_path()
    path.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
    if not path.exists():
        path.touch(mode=0o600, exist_ok=True)
    with closing(sqlite3.connect(path, timeout=5)) as db, db:
        db.executescript("""
            CREATE TABLE IF NOT EXISTS history (
                id INTEGER PRIMARY KEY, query TEXT NOT NULL, looked_up INTEGER NOT NULL
            );
            CREATE TABLE IF NOT EXISTS preferences (
                name TEXT PRIMARY KEY, enabled INTEGER NOT NULL CHECK(enabled IN (0,1))
            );
            CREATE TABLE IF NOT EXISTS saved (word TEXT PRIMARY KEY, saved_at INTEGER NOT NULL);
            CREATE TABLE IF NOT EXISTS saved_readings (
                word TEXT PRIMARY KEY, spelling TEXT NOT NULL, sense_id TEXT NOT NULL
            );
            CREATE TRIGGER IF NOT EXISTS forget_reading AFTER DELETE ON saved
            BEGIN DELETE FROM saved_readings WHERE word = OLD.word; END;
        """)
        if db.execute("PRAGMA user_version").fetchone()[0] == 0:
            db.execute("BEGIN IMMEDIATE")
            if db.execute("PRAGMA user_version").fetchone()[0] == 0:
                migrate(db, engine)
        yield db


def migrate(db, engine):
    """Resolve old search strings once, retaining the newest time per entry."""
    latest = {}
    for query, timestamp in db.execute("SELECT query, max(looked_up) FROM history GROUP BY query"):
        result = engine.lookup(query, limit=1, example_limit=0)
        if result.get("key") and result.get("groups"):
            key = result["key"]
            latest[key] = max(timestamp, latest.get(key, timestamp))
    db.execute("DELETE FROM history")
    db.execute("DROP INDEX IF EXISTS history_query")
    db.execute("CREATE UNIQUE INDEX history_word ON history(query)")
    db.executemany("INSERT INTO history(query, looked_up) VALUES (?, ?)", latest.items())
    db.execute("PRAGMA user_version=1")


def history(db, limit=-1):
    rows = db.execute(
        "SELECT query FROM history "
        "ORDER BY looked_up DESC, id DESC LIMIT ?", (limit,)
    )
    return [row[0] for row in rows]


def history_enabled(db):
    row = db.execute("SELECT enabled FROM preferences WHERE name='history'").fetchone()
    return row is None or bool(row[0])


def configure_history(db, action):
    if action == "clearHistory":
        db.execute("DELETE FROM history")
    elif action in ("enableHistory", "disableHistory"):
        db.execute("INSERT OR REPLACE INTO preferences VALUES ('history', ?)",
                   (action == "enableHistory",))
    else:
        raise ValueError("Unknown history operation")
    return contents(db)


def contents(db):
    rows = db.execute("""
        SELECT coalesce(r.spelling, s.word), r.sense_id
        FROM saved s LEFT JOIN saved_readings r ON r.word = s.word
        ORDER BY s.saved_at DESC, s.word
    """).fetchall()
    result = {"historyEnabled": history_enabled(db), "history": history(db), "saved": [word for word, _ in rows]}
    readings = {word: sid for word, sid in rows if sid}
    if readings:
        result["savedReadings"] = readings
    return result


def saved(db, key):
    return db.execute("SELECT 1 FROM saved WHERE word = ?", (key,)).fetchone() is not None


def record(db, key):
    db.execute(
        "INSERT INTO history(query, looked_up) SELECT ?, ? "
        "WHERE NOT EXISTS (SELECT 1 FROM preferences WHERE name='history' AND enabled=0) "
        "ON CONFLICT(query) DO UPDATE SET looked_up=excluded.looked_up",
        (key, time.time_ns()),
    )


def update(db, action, key, *, reading=None):
    if action == "forget":
        db.execute("DELETE FROM history WHERE query = ?", (key,))
        return {"key": key}
    if action == "save":
        added = db.execute("INSERT OR IGNORE INTO saved VALUES (?, ?)", (key, time.time_ns()))
        if added.rowcount and reading:
            db.execute("INSERT INTO saved_readings VALUES (?, ?, ?)", (key, *reading))
    elif action == "remove":
        db.execute("DELETE FROM saved WHERE word = ?", (key,))
    else:
        raise ValueError("Unknown library operation")
    return {"key": key, "saved": action == "save"}

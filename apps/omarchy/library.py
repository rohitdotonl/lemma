"""Dictionary's private SQLite library. Only explicit lookups record a visit."""

import os
import sqlite3
import time
from contextlib import closing, contextmanager
from pathlib import Path


def library_path():
    base = Path(os.environ.get("XDG_DATA_HOME") or Path.home() / ".local/share")
    return base / "omarchy-dictionary/library.sqlite3"


@contextmanager
def connect():
    path = library_path()
    path.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
    if not path.exists():
        path.touch(mode=0o600, exist_ok=True)
    with closing(sqlite3.connect(path, timeout=5)) as db, db:
        db.executescript("""
            CREATE TABLE IF NOT EXISTS history (
                id INTEGER PRIMARY KEY, query TEXT NOT NULL, looked_up INTEGER NOT NULL
            );
            CREATE INDEX IF NOT EXISTS history_query ON history(query);
            CREATE TABLE IF NOT EXISTS saved (word TEXT PRIMARY KEY, saved_at INTEGER NOT NULL);
        """)
        yield db


def history(db, limit=-1):
    rows = db.execute(
        "SELECT query FROM history GROUP BY query "
        "ORDER BY max(looked_up) DESC, max(id) DESC LIMIT ?", (limit,)
    )
    return [row[0] for row in rows]


def contents(db):
    rows = db.execute("SELECT word FROM saved ORDER BY saved_at DESC, word")
    return {"history": history(db), "saved": [row[0] for row in rows]}


def saved(db, key):
    return db.execute("SELECT 1 FROM saved WHERE word = ?", (key,)).fetchone() is not None


def record(db, key):
    db.execute("INSERT INTO history(query, looked_up) VALUES (?, ?)", (key, time.time_ns()))


def update(db, action, key):
    if action == "forget":
        db.execute("DELETE FROM history WHERE query = ?", (key,))
        return {"key": key}
    if action == "save":
        db.execute("INSERT OR IGNORE INTO saved VALUES (?, ?)", (key, time.time_ns()))
    elif action == "remove":
        db.execute("DELETE FROM saved WHERE word = ?", (key,))
    else:
        raise ValueError("Unknown library operation")
    return {"key": key, "saved": action == "save"}

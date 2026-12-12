"""Run the panel adapter against a disposable user library."""
import json
import os
import subprocess
import sys
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

from apps.omarchy import client
from lexcore import LexCore, data_path


class PanelTest(unittest.TestCase):
    def setUp(self):
        self.data = data_path().resolve()
        self.engine = LexCore(self.data)
        self.addCleanup(self.engine.close)
        home = tempfile.TemporaryDirectory()
        self.addCleanup(home.cleanup)
        env = patch.dict(os.environ, XDG_DATA_HOME=home.name)
        env.start()
        self.addCleanup(env.stop)
        self.assertEqual(client.library.library_path().resolve(),
                         Path(home.name).resolve() / "omarchy-dictionary/library.sqlite3")

    def request(self, action, value="", context=""):
        return client.dispatch(self.engine, action, value, context)

    def test_history_and_saved_are_independent(self):
        for word in ["affect", "free", "walk", "run", "give", "read", "bank", "free"]:
            self.request("lookup", word)
        self.request("save", "free")
        self.assertEqual(self.request("recent")["history"], ["free", "bank", "read", "give", "run"])
        before = self.request("library")
        result = self.request("revisit", "bank", "We sat on the river bank.")
        self.assertIn("water", result["groups"][0]["senses"][0]["definition"])
        self.assertEqual(before, self.request("library"))
        self.request("forget", "free")
        after = self.request("library")
        self.assertNotIn("free", after["history"])
        self.assertIn("free", after["saved"])
        self.assertEqual(self.request("recent")["history"][0], "bank")
        self.assertIn("noun", self.request("recent")["parts"]["bank"])

    def test_daily_entry(self):
        recent = self.request("recent")
        self.assertEqual(recent["history"], [])
        daily = recent["daily"]
        self.assertTrue(daily["definition"])
        self.assertEqual(len(daily["examples"]), 1)
        self.assertTrue(daily["exampleForms"])
        self.assertIn("regions", daily)
        self.assertEqual(daily, self.request("recent")["daily"])
        self.assertFalse(daily["saved"])
        self.request("save", daily["key"])
        self.assertTrue(self.request("recent")["daily"]["saved"])
        self.assertEqual(self.request("library")["history"], [])
        self.assertEqual(self.request("lookup", daily["key"])["word"], daily["word"])

    def test_large_library(self):
        with client.library.connect() as db:
            db.executemany("INSERT INTO history(query,looked_up) VALUES (?,?)",
                           [(f"word {i}", i) for i in range(500)])
            db.executemany("INSERT INTO saved VALUES (?,?)",
                           [(f"word {i}", i) for i in range(500)])
        for words in self.request("library").values():
            self.assertEqual(len(words), 500)
            self.assertEqual(words[-1], "word 0")

    def test_example_forms(self):
        expected = "affected" if self.engine.data_profile == "enriched" else "affect"
        self.assertIn(expected, self.request("lookup","affect")["exampleForms"][0])
        forms = self.engine.example_forms({"key":"give up","groups":[
            {"senses":[{"examples":["He gave up coffee.","She gives up easily."]}]}]})
        self.assertIn("gave", forms[0])
        if self.engine.data_profile == "enriched":
            self.assertIn("gives", forms[0])
        self.assertNotIn("coffee", forms[0])
        self.assertEqual(forms[1], ["up"])

    def test_worker_isolation(self):
        script = Path(__file__).resolve().parents[1] / "apps/omarchy/client.py"
        jobs = [None, {}, {"action": "lookup", "value": "bank", "context": "river bank"},
                {"action": "save", "value": "bank"}, {"action": "library"},
                {"action": "remove", "value": "bank"},
                {"action": "forget", "value": "bank"}, {"action": "library"}]
        result = subprocess.run(
            [sys.executable, str(script), "serve"],
            input="".join(json.dumps(job) + "\n" for job in jobs),
            text=True, capture_output=True, timeout=10, check=True,
            env=dict(os.environ, DICTIONARY_DATA=str(self.data)),
        )
        replies = list(map(json.loads, result.stdout.splitlines()))
        self.assertEqual(replies[:2], [{"error": True}] * 2)
        self.assertEqual(replies[4], {"saved": ["bank"], "history": ["bank"]})
        self.assertEqual(replies[-1], {"saved": [], "history": []})

    def test_connection_is_closed_and_rollback_is_atomic(self):
        import sqlite3
        with self.assertRaises(RuntimeError):
            with client.library.connect() as db:
                client.library.record(db, "word")
                raise RuntimeError("cancel")
        self.assertEqual(self.request("library")["history"], [])
        with self.assertRaises(sqlite3.ProgrammingError):
            db.execute("SELECT 1")

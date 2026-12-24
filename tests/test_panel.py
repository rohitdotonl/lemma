"""Run the panel adapter against a disposable user library."""
import json
import os
import sqlite3
import subprocess
import sys
from pathlib import Path
import tempfile
import unittest
from unittest.mock import Mock, patch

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

    def test_language_suggestion_keeps_case_and_study_details(self):
        if self.engine.data_profile != "enriched":
            self.skipTest("Needs enriched data")
        words = self.request("suggest", "Polish")["suggestions"]
        self.assertIn("Polish", words)
        result = self.request("revisit", "polish", "She speaks Polish.")
        group = result["groups"][0]
        card = self.request("study", group["spelling"], group["senses"][0]["id"])["card"]
        self.assertEqual((card["word"], card["pos"]), ("Polish", "noun"))
        self.assertEqual(self.request("library")["history"], [])

    def test_selection_preserves_span_without_storing_context(self):
        line = "They left the bank and walked to the river bank."
        start = line.rindex("bank")
        span = [start, start + 4]
        with patch.object(self.engine, "lookup", wraps=self.engine.lookup) as lookup:
            result = client.dispatch(self.engine, "lookup", "bank", line, span)
            lookup.assert_called_once_with("bank", context=line, span=span, example_limit=3)
        self.assertTrue(result["groups"])
        self.assertEqual(self.request("library")["history"], ["bank"])
        with client.library.connect(self.engine) as db:
            self.assertNotIn(line, "\n".join(db.iterdump()))

    def test_reader_hears_when_sentence_features_are_unavailable(self):
        def status(**features):
            return Mock(return_value={"features": features})

        line = "We sat on the river bank."
        for features, limited in ((dict(senses="ready", vectors="active"), False),
                                  (dict(senses="missing", vectors="missing"), False),
                                  (dict(senses="retrying"), True), (dict(fallback="failed"), True),
                                  (dict(senses="ready", syntax="stale"), True)):
            with self.subTest(features), patch.object(self.engine, "status", status(**features), create=True):
                self.assertEqual("contextLimited" in self.request("lookup", "bank", line), limited)
                self.assertNotIn("contextLimited", self.request("lookup", "bank"))
        # Engines without status() still answer.
        self.assertFalse(client.context_limited(object()))

    def test_name_selection_and_history_share_one_key(self):
        if self.engine.data_profile != "enriched":
            self.skipTest("Needs enriched data")
        self.assertEqual(client.selected_text(" March "), "March")
        entry = self.request("lookup", "March")
        self.assertEqual(entry["typedQuery"], "March")
        sense = entry["groups"][0]["senses"][0]
        card = self.request("study", "March", sense["id"])["card"]
        self.assertEqual((card["word"], card["pos"]), ("March", "name"))
        self.assertEqual(self.request("lookup", "march")["word"], "march")
        self.assertEqual(self.request("library")["history"], ["march"])

    def test_saved_plural_keeps_its_meaning_under_the_resolved_headword(self):
        if self.engine.data_profile != "enriched":
            self.skipTest("Requires enriched noun forms")
        result = self.request("lookup", "belongings")
        key = result["key"]
        self.assertEqual(key, "belonging")
        choice = result["groups"][0]["senses"][0]
        self.assertIn("owned", choice["definition"])
        self.request("save", key, choice["id"])
        library = self.request("library")
        self.assertEqual(library["history"], [key])
        self.assertEqual(library["savedReadings"], {key: choice["id"]})
        prompt = [{"word": key, "senseId": choice["id"]}]
        card = self.request("practice", prompt)["cards"][0]
        self.assertEqual(card["definition"], choice.get("displayDefinition") or choice["definition"])

    def test_initialism_lookup_bookmark_and_practice(self):
        if self.engine.data_profile != "enriched":
            self.skipTest("Requires enriched capitalisation data")
        result = self.request("lookup", "faq")
        choice = result["groups"][0]["senses"][0]
        self.assertEqual(result["word"], "FAQ")
        self.assertIn("frequently asked", choice["definition"])
        self.request("save", result["word"], choice["id"])
        self.request("lookup", "FAQ")
        library = self.request("library")
        self.assertEqual(library["history"], ["faq"])
        self.assertEqual(library["savedReadings"], {"FAQ": choice["id"]})
        prompt = [{"word": word, "senseId": sid} for word, sid in library["savedReadings"].items()]
        card = self.request("practice", prompt)["cards"][0]
        self.assertEqual(card["word"], "FAQ")
        self.assertEqual(card["definition"], choice["definition"])

    def test_dependent_plural_has_context_in_practice(self):
        if self.engine.data_profile != "enriched":
            self.skipTest("Requires enriched data")
        result = self.request("lookup", "malapropisms")
        sense = result["groups"][0]["senses"][0]
        self.assertIn("inappropriate word", sense["displayDefinition"])
        prompt = [{"word": result["key"], "senseId": sense["id"]}]
        card = self.request("practice", prompt)["cards"][0]
        self.assertEqual(card["definition"], sense["displayDefinition"])
        if not card["sentence"]:
            self.assertIn("inappropriate word", card["clue"])

    def test_contextual_plural_survives_practice(self):
        if self.engine.data_profile != "enriched" or not self.engine.sense_model:
            self.skipTest("Requires the full sentence model")
        result = self.request("lookup", "misfortunes", "She suffered many misfortunes.")
        choice = result["groups"][0]["senses"][0]
        self.assertIn("countable", choice["tags"])
        self.assertEqual(result["key"], "misfortune")
        self.request("save", result["key"], choice["id"])
        saved = self.request("library")["savedReadings"]
        self.assertEqual(saved, {"misfortune": choice["id"]})
        prompt = [{"word": word, "senseId": sid} for word, sid in saved.items()]
        card = self.request("practice", prompt)["cards"][0]
        self.assertEqual(card["definition"], choice.get("displayDefinition") or choice["definition"])

    def test_bookmark_remembers_selected_meaning_without_storing_context(self):
        sentence = "A private sentence about a bank."
        entry = self.request("revisit", "bank", sentence)
        default = self.engine.lookup("bank")["groups"][0]["senses"][0]["id"]
        meaning = next(s for group in entry["groups"] for s in group["senses"]
                       if s["id"] != default and self.engine.study("bank", sense_id=s["id"])["card"]["recall"])
        self.request("disableHistory")
        self.request("save", "bank", meaning["id"])
        self.request("save", "bank", default)
        data = self.request("library")
        self.assertEqual(data["saved"], ["bank"])
        self.assertEqual(data["savedReadings"], {"bank": meaning["id"]})
        prompt = [{"word": "bank", "senseId": data["savedReadings"]["bank"]}]
        with patch.object(client.library, "connect", side_effect=AssertionError("private state")):
            card = self.request("practice", prompt)["cards"][0]
        self.assertEqual(card["definition"], meaning.get("displayDefinition") or meaning["definition"])
        self.assertEqual(self.request("clearHistory")["savedReadings"], data["savedReadings"])
        with client.library.connect(self.engine) as db:
            self.assertNotIn(sentence, " ".join(db.iterdump()))
        self.request("remove", "bank")
        self.request("save", "bank")
        self.assertNotIn("savedReadings", self.request("library"))
        self.assertEqual(self.request("library")["history"], [])

    def test_unknown_bookmark_cannot_store_text_or_guess_a_meaning(self):
        with self.assertRaises(ValueError):
            self.request("save", "bank", "some private text")
        self.assertFalse(self.request("library")["saved"])
        self.assertEqual(self.request("practice", [{"word": "bank", "senseId": "stale"}])["cards"], [])

    def test_name_bookmark_keeps_spelling_and_one_normalized_key(self):
        if self.engine.data_profile != "enriched":
            self.skipTest("Needs enriched data")
        entry = self.request("revisit", "March")
        sid = entry["groups"][0]["senses"][0]["id"]
        self.request("save", "March", sid)
        self.assertTrue(self.request("revisit", "march")["saved"])
        data = self.request("library")
        self.assertEqual(data["saved"], ["March"])
        card = self.request("practice", [{"word": "March", "senseId": sid}])["cards"][0]
        self.assertEqual((card["word"], card["pos"]), ("March", "name"))
        self.request("remove", "march")
        self.assertFalse(self.request("library")["saved"])
        self.assertEqual(self.request("library")["history"], [])

    def test_practice_is_stateless_and_masks_the_answer(self):
        with patch.object(client.library, "connect", side_effect=AssertionError("private state")):
            cards = self.request("practice", ["book", "bank", "book", "zzzzzzzzzzzzqx"])["cards"]
            self.assertEqual([c["word"] for c in cards], ["book", "bank"])
            for card in cards:
                self.assertTrue(card["source"])
                self.assertTrue(card["clue"])
                self.assertNotIn(card["word"], card["clue"].lower().split())
                if card["sentence"]:
                    self.assertIn("____", card["clue"])
        self.assertEqual(self.request("library")["history"], [])

    def test_practice_falls_back_to_definition_or_verified_form(self):
        if self.engine.data_profile != "enriched":
            self.skipTest("Needs enriched sources")
        study = self.engine.study

        def without_sentence(*args, **kwargs):
            result = study(*args, **kwargs)
            result["card"]["prompt"] = None
            return result

        with patch.object(self.engine, "study", side_effect=without_sentence):
            cards = self.request("practice", ["menacing", "lives"])["cards"]
        self.assertEqual(len(cards), 2)
        self.assertEqual(cards[0]["sentence"], "")
        self.assertIn("life", cards[1]["clue"].lower())

    def test_practice_respects_round_size(self):
        for value in (None, "word", [1], ["x" * 513], ["a"] * 11):
            with self.assertRaises(ValueError):
                self.request("practice", value)
        self.assertEqual(self.request("practice", []), {"cards": []})

    def test_hint_uses_the_missing_forms_and_never_the_whole_answer(self):
        self.assertEqual(client.hinted_clue(dict(text="____ and ____.", answers=["Goose", "geese"])),
                         "G···· and g····.")
        for words in ([], ["go"], ["ice cream"], ["cats", "dogs"]):
            self.assertEqual(client.hinted_clue(dict(text="____", answers=words)), "")
        if self.engine.data_profile == "enriched":
            card = self.request("practice", ["acidic"])["cards"][0]
            self.assertEqual(card["source"], "lexcore-ai")
            self.assertIn("a·····", card["hint"])
            self.assertNotIn("acidic", card["hint"])
            self.assertEqual(self.request("library")["history"], [])

    def test_explanation_travels_with_reading(self):
        if self.engine.data_profile != "enriched":
            self.skipTest("Needs enriched definitions")
        row = self.request("revisit", "meticulous")["groups"][0]["senses"][0]
        self.assertIn("details", row["explanation"]["text"])
        self.assertNotEqual(row["definition"], row["explanation"]["text"])
        self.assertEqual(self.request("library")["history"], [])

    def test_typing_from_first_letter_does_not_record_visits(self):
        for prefix in ("f", "fr", "fre", "free", "fre", "f"):
            reply = self.request("suggest", prefix)
            self.assertTrue(reply["suggestions"])
            self.assertTrue(all(w.startswith(prefix) for w in reply["suggestions"]))
        self.assertEqual(self.request("library")["history"], [])

    def test_context_changes_reading_without_saving_sentence(self):
        for sentence, pos in (("I will draft the report.", "verb"),
                              ("I sent the first draft of my essay.", "noun")):
            result = self.request("lookup", "draft", sentence)
            self.assertEqual(result["groups"][0]["pos"], pos)
        self.assertEqual(self.request("library")["history"], ["draft"])

    def test_repeated_noun_in_different_clauses(self):
        if not self.engine.sense_model or self.engine.data_profile != "enriched":
            self.skipTest("Requires the optional sense model")
        ids = set()
        for clause, cue in (("She deposited cash at the bank", "money"),
                            ("then sat on the river bank", "river")):
            group = self.request("lookup", "bank", clause)["groups"][0]
            self.assertEqual(group["pos"], "noun")
            sense = group["senses"][0]
            self.assertIn(cue, sense["definition"].lower())
            ids.add(sense["id"])
        self.assertEqual(len(ids), 2)
        self.assertEqual(self.request("library")["history"], ["bank"])

    def test_extra_definition_links_preserve_history_on_revisit(self):
        if self.engine.data_profile != "enriched" or not self.engine.syntax_model:
            self.skipTest("Needs enriched data and syntax")
        sense = self.request("revisit", "visibility")["groups"][0]["senses"][0]
        self.assertEqual(sense["glossReading"]["word"], "visible")
        result = self.request("revisit", "stockpiling", "People began stockpiling food and water.")
        first, verb = result["groups"]
        self.assertEqual(first["formAlternativeId"], verb["senses"][0]["id"])
        self.assertEqual(self.request("library")["history"], [])

    def test_form_link_preserves_the_context_and_original_entry(self):
        if self.engine.data_profile != "enriched" or not self.engine.reverse("")["vectors"]:
            self.skipTest("Needs enriched data with semantic ranking")
        sentence = "He broke the glass."
        result = self.request("lookup", "broke", sentence)
        sense = result["groups"][0]["senses"][0]
        self.assertEqual(sense["baseWord"], "break")
        self.assertEqual(self.request("library")["history"], ["broke"])
        target = self.request("lookup", sense["baseWord"], sentence)
        self.assertIn("fracture", target["groups"][0]["senses"][0]["definition"])
        self.assertEqual(self.request("library")["history"], ["break", "broke"])

    def test_split_inflections_share_one_history_entry(self):
        if self.engine.data_profile != "enriched" or not self.engine.syntax_model:
            self.skipTest("Needs enriched data and optional syntax")
        for sentence, root, vowel in (("He lives in Leeds.", "live", "ɪ"),
                                      ("We saved three lives.", "life", "aɪ")):
            result = self.request("lookup", "lives", sentence)
            sense = result["groups"][0]["senses"][0]
            self.assertEqual(sense["baseWord"], root)
            self.assertTrue(all(vowel in row["ipa"] for row in sense["regions"]))
        self.assertEqual(self.request("library")["history"], ["lives"])

    def test_alternative_survives_panel_revisit(self):
        # Exercise the adapter independently of model confidence and prompt order.
        entry = self.engine.lookup("light", example_limit=3)
        group = entry["groups"][0]
        target = group["senses"][2]["id"]
        group["alternativeId"] = target
        with patch.object(self.engine, "lookup", return_value=entry):
            result = self.request("revisit", "light", "The light was fading.")
        self.assertEqual(result["groups"][0]["alternativeId"], target)
        self.assertEqual(self.request("library")["history"], [])

    def test_reverse_preview_keeps_part_of_speech(self):
        if self.engine.data_profile != "enriched" or not self.engine.reverse("")["available"]:
            self.skipTest("Needs enriched search")
        result = self.request("suggest", "? a small portable timepiece")
        self.assertIn("watch", result["suggestions"])
        entry = self.request("revisit", "watch", result["definitions"]["watch"])
        group = entry["groups"][0]
        self.assertEqual([group["pos"]], result["parts"]["watch"])
        self.assertIn("timepiece", group["senses"][0]["definition"])
        self.assertEqual(self.request("library")["history"], [])

    def test_follow_separated_phrase(self):
        if self.engine.data_profile != "enriched":
            self.skipTest("Needs separability labels")
        entry = self.request("revisit", "woke", "She woke him up.")
        phrase = entry["expression"]
        self.assertEqual(phrase["word"], "wake up")
        selected = self.request("revisit", phrase["word"], phrase["definition"])
        first = selected["groups"][0]["senses"][0]
        self.assertEqual(phrase["id"], first["id"])
        self.assertIn("separable", first["tags"])
        self.assertEqual(self.request("library")["history"], [])

    def test_pronoun_phrase_and_link_resolve_to_verb(self):
        if self.engine.data_profile != "enriched":
            self.skipTest("Needs transitive verb labels")
        direct = self.request("revisit", "tripped him up")
        self.assertEqual(direct["key"], "trip up")
        self.assertIn("transitive", direct["groups"][0]["senses"][0]["tags"])
        link = self.request("revisit", "broke", "They broke it apart.")["expression"]
        self.assertEqual(link["word"], "break apart")
        page = self.request("revisit", link["word"], link["definition"])
        self.assertEqual(page["groups"][0]["senses"][0]["id"], link["id"])
        self.assertEqual(self.request("library")["history"], [])

    def test_phrase_link_uses_the_whole_expression(self):
        if self.engine.data_profile != "enriched" or not self.engine.sense_model:
            self.skipTest("Needs --senses")
        for sentence, clue in [
            ("She turned down a generous job offer.", "offer"),
            ("The music was too loud, so he turned it down.", "volume"),
        ]:
            link = self.request("revisit", "turned", sentence)["expression"]
            self.assertEqual(link["word"], "turn down")
            self.assertIn(clue, link["definition"].lower())
            page = self.request("revisit", link["word"], link["definition"])
            self.assertEqual(page["groups"][0]["senses"][0]["id"], link["id"])
        self.assertEqual(self.request("library")["history"], [])

    def test_separated_expression_before_another_clause(self):
        if self.engine.data_profile != "enriched":
            self.skipTest("Needs transitive verb entries")
        entry = self.request("revisit", "sent", "She sent it off to the workshop.")
        link = entry["expression"]
        self.assertEqual(link["word"], "send off")
        page = self.request("revisit", link["word"], link["definition"])
        self.assertEqual(page["groups"][0]["senses"][0]["id"], link["id"])
        self.assertEqual(self.request("library")["history"], [])

    def test_phrase_preview_register_and_example_identity(self):
        if self.engine.data_profile != "enriched" or not self.engine.sense_model:
            self.skipTest("Needs --senses")
        phrase = self.request("revisit", "cheesed", "That mistake really cheesed me off.")["expression"]
        self.assertIn("slang", phrase["usageLabels"])
        phrase = self.request("revisit", "fit", "The doctor can fit you in at four")["expression"]
        self.assertEqual(phrase["word"], "fit in")
        self.assertIn("time for", phrase["definition"])
        page = self.request("revisit", phrase["word"], phrase["definition"])
        self.assertEqual(page["groups"][0]["senses"][0]["id"], phrase["id"])
        self.assertEqual(self.request("library")["history"], [])

    def test_reverse_suggestions_are_private(self):
        self.assertEqual(self.request("suggest", "?")["hint"], "describeWord")
        self.assertEqual(self.request("suggest", "?" + "a"*513)["hint"], "descriptionLong")
        reply = self.request("suggest", "? fear of heights")
        if self.engine.reverse("")["available"]:
            self.assertEqual(reply["suggestions"][0], "acrophobia")
            self.assertIn("heights", reply["definitions"]["acrophobia"].lower())
        else:
            self.assertEqual(reply["hint"], "indexMissing")
        self.assertEqual(self.request("library")["history"], [])

    def test_opening_details_does_not_record_a_visit(self):
        sense = self.engine.lookup("bank", context="river")["groups"][0]["senses"][0]
        card = self.request("study", "bank", sense["id"])["card"]
        self.assertEqual(card["sense"]["id"], sense["id"])
        self.assertFalse(self.request("library")["history"])

    def test_typed_form_and_base_have_separate_audio(self):
        if self.engine.data_profile != "enriched":
            self.skipTest("Needs Wiktionary pronunciation data")
        result = self.request("revisit", "went")
        group = result["groups"][0]
        self.assertEqual(result["key"], "go")
        self.assertEqual(result["query"], "went")
        self.assertEqual({r["spelling"] for r in group["regions"]}, {"go"})
        self.assertEqual({r["spelling"] for r in group["formRegions"]}, {"went"})
        self.assertEqual(group["formRegions"], self.engine.pronounce("went")["regions"])
        self.assertFalse(self.request("library")["history"])

    def test_details_follow_each_selected_reading(self):
        result = self.request("revisit", "bank", "She walked along the river bank.")
        group = next(g for g in result["groups"] if g["pos"] == "noun")
        self.assertGreaterEqual(len(group["senses"]), 3)
        for reading in group["senses"][:3]:
            card = self.request("study", result["key"], reading["id"])["card"]
            for field in ("id", "definition", "regions"):
                self.assertEqual(card["sense"][field], reading[field])
            self.assertEqual(card["sense"]["examples"][:3], reading["examples"])
        self.assertFalse(self.request("library")["history"])

    def test_backspacing_after_no_match(self):
        original = self.request("suggest", "affect")
        self.assertIn("affect", original["suggestions"])
        for prefix in ("affectz", "affectzz", "affectz"):
            self.assertEqual(self.request("suggest", prefix)["suggestions"], [])
        self.assertEqual(self.request("suggest", "affect"), original)
        self.assertEqual(self.request("library")["history"], [])

    def test_successful_entries_only(self):
        self.request("lookup", "zzzzzzzzzzzzqx")
        self.assertEqual(self.request("library")["history"], [])
        for t, word in enumerate(("bank", "free", "BANK"), 1):
            with patch.object(client.library.time, "time_ns", return_value=t):
                self.request("lookup", word)
        with client.library.connect() as db:
            self.assertEqual(db.execute("SELECT query, looked_up FROM history ORDER BY looked_up").fetchall(),
                             [("free", 2), ("bank", 3)])

    def test_lookup_records_the_resolved_entry(self):
        with patch.object(self.engine, "lookup", return_value={"key": "receive", "groups": [{}]}), \
             patch.object(self.engine, "example_forms", return_value=[]):
            self.request("lookup", "recieve")
        self.assertEqual(self.request("library")["history"], ["receive"])
        self.request("save", "receive")
        self.request("remove", "receive")
        self.assertEqual(self.request("library"), {"historyEnabled": True, "history": ["receive"], "saved": []})

    def test_migrate_visits(self):
        path = client.library.library_path()
        path.parent.mkdir()
        with sqlite3.connect(path) as db:
            db.executescript("""
                CREATE TABLE history(id INTEGER PRIMARY KEY, query TEXT, looked_up INTEGER);
                INSERT INTO history(query,looked_up) VALUES
                    ('bank',1),('bank',3),('free',2),('zzzzzzzzzzzzqx',4);
                CREATE TABLE saved(word TEXT PRIMARY KEY, saved_at INTEGER);
                INSERT INTO saved VALUES ('free', 9);
            """)
        db.close()
        self.assertEqual(self.request("library"), {"historyEnabled": True, "history":["bank","free"],"saved":["free"]})
        with client.library.connect() as db:
            self.assertEqual(db.execute("SELECT max(looked_up), count(*) FROM history").fetchone(), (3,2))
            self.assertEqual(db.execute("SELECT saved_at FROM saved").fetchone(), (9,))

    def test_history_and_saved_are_independent(self):
        for word in ["affect", "free", "walk", "run", "give", "read", "bank", "free"]:
            self.request("lookup", word)
        self.request("save", "free")
        self.assertEqual(self.request("recent")["history"], ["free", "bank", "read"])
        before = self.request("library")
        self.assertEqual(len(before["history"]), 7)
        result = self.request("revisit", "bank", "We sat on the river bank.")
        self.assertIn("water", result["groups"][0]["senses"][0]["definition"])
        self.assertEqual(before, self.request("library"))
        self.request("forget", "free")
        after = self.request("library")
        self.assertNotIn("free", after["history"])
        self.assertIn("free", after["saved"])
        self.assertEqual(self.request("recent")["history"], ["bank", "read", "give"])
        self.assertIn("noun", self.request("recent")["parts"]["bank"])

    def test_practice_examples_keep_source_in_daily_preview(self):
        from apps.omarchy.daily import daily_preview
        sentence = "An example for the daily preview."
        result = self.engine.lookup("book", limit=1)
        result["groups"][0]["senses"][0].update(
            examples=[sentence], exampleSources={sentence: "lexcore-ai"}, source="wiktionary")
        preview = daily_preview(self.engine, result)
        self.assertEqual(preview["examples"], [sentence])
        self.assertEqual(preview["exampleSources"], {sentence: "lexcore-ai"})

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

    def test_disable_and_resume(self):
        self.request("lookup", "bank")
        with client.library.connect() as db:
            before = db.execute("SELECT * FROM history").fetchall()
        self.assertFalse(self.request("disableHistory")["historyEnabled"])
        for word in ("bank", "free"):
            self.assertTrue(self.request("lookup", word)["groups"])
        self.request("save", "free")
        self.assertEqual(self.request("recent")["history"], [])
        with client.library.connect() as db:
            self.assertEqual(db.execute("SELECT * FROM history").fetchall(), before)
        self.assertEqual(self.request("library"), {
            "historyEnabled": False, "history": ["bank"], "saved": ["free"]})
        self.assertTrue(self.request("enableHistory")["historyEnabled"])
        self.request("lookup", "read")
        self.assertEqual(self.request("recent")["history"], ["read", "bank"])

    def test_clear_keeps_preferences_and_saved_words(self):
        for word in ("bank", "free"):
            self.request("lookup", word)
        self.request("save", "bank")
        self.request("disableHistory")
        for _ in range(2):
            self.assertEqual(self.request("clearHistory"), {
                "historyEnabled": False, "history": [], "saved": ["bank"]})
        self.request("lookup", "read")
        self.assertEqual(self.request("library")["history"], [])
        self.request("enableHistory")
        self.request("lookup", "free")
        self.assertTrue(self.request("clearHistory")["historyEnabled"])
        self.assertEqual(self.request("recent")["history"], [])

    def test_large_library(self):
        with client.library.connect() as db:
            db.executemany("INSERT INTO history(query,looked_up) VALUES (?,?)",
                           [(f"word {i}", i) for i in range(500)])
            db.executemany("INSERT INTO saved VALUES (?,?)",
                           [(f"word {i}", i) for i in range(500)])
        data = self.request("library")
        for words in (data["history"], data["saved"]):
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

    def test_only_final_meaning_records_a_visit(self):
        final = self.engine.lookup("bank")
        def progressive(word, *, context, span, example_limit, on_preview):
            self.assertEqual((word, context, span, example_limit), ("bank", "river bank", [6, 10], 3))
            on_preview("initial")
            self.assertFalse(client.library.library_path().exists())
            return final
        seen = []
        with patch.object(self.engine, "lookup_progressively", side_effect=progressive, create=True) as run, patch.object(
                self.engine, "lookup", side_effect=self.fail), patch.object(
                client.library, "record", wraps=client.library.record) as record:
            result = client.dispatch(self.engine, "lookup", "bank", "river bank", [6, 10], on_preview=seen.append)
            run.assert_called_once()
            self.assertEqual(seen, ["initial"])
            self.assertEqual(result["groups"], final["groups"])
            record.assert_called_once()

    def test_legacy_preview_records_only_final_meaning(self):
        preview = {"refinementPending": True, "groups": [{"senses": [{"definition": "initial"}]}]}
        final = self.engine.lookup("bank")
        def receive(gloss):
            self.assertEqual(gloss, "initial")
            self.assertFalse(client.library.library_path().exists())
        with patch.object(LexCore, "lookup_progressively", None, create=True), patch.object(self.engine, "lookup", side_effect=[preview, final]) as lookup, patch.object(
                client.library, "record", wraps=client.library.record) as record:
            result = client.dispatch(self.engine, "lookup", "bank", "river bank", on_preview=receive)
            self.assertTrue(lookup.call_args_list[0].kwargs["preview"])
            self.assertEqual(lookup.call_count, 2)
            self.assertEqual(result["groups"], final["groups"])
            record.assert_called_once()
            self.assertNotIn("refinementPending", result)

    def test_completed_preview_needs_no_second_request(self):
        final = self.engine.lookup("bank")
        with patch.object(LexCore, "lookup_progressively", None, create=True), patch.object(self.engine, "lookup", return_value=dict(final, refinementPending=False)) as lookup:
            result = client.dispatch(self.engine, "revisit", "bank", "river bank", on_preview=self.fail)
            lookup.assert_called_once()
            self.assertNotIn("refinementPending", result)
            with client.library.connect() as db:
                self.assertEqual(client.library.history(db), [])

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
        self.assertEqual(replies[4], {"historyEnabled": True, "saved": ["bank"], "history": ["bank"]})
        self.assertEqual(replies[-1], {"historyEnabled": True, "saved": [], "history": []})

    def test_connection_is_closed_and_rollback_is_atomic(self):
        import sqlite3
        with self.assertRaises(RuntimeError):
            with client.library.connect() as db:
                client.library.record(db, "word")
                raise RuntimeError("cancel")
        self.assertEqual(self.request("library")["history"], [])
        with self.assertRaises(sqlite3.ProgrammingError):
            db.execute("SELECT 1")

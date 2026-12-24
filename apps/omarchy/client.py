import json
from datetime import date
import os
from pathlib import Path
import selectors
import shutil
import sqlite3
import subprocess
import sys
import time

from lexcore import LexCore, normalized
from lexcore.audio import play_recording, speak

if __package__:
    from . import library
    from .idle import IdlePolicy
    from .daily import daily_entry
else:  # Quickshell starts this file directly.
    import library
    from idle import IdlePolicy
    from daily import daily_entry


def selected_text(text):
    key = normalized(text)
    return text.strip() if key and text.strip().lower() == key else key


def selection():
    try:
        with subprocess.Popen(
            ["wl-paste", "--primary", "--no-newline", "--type", "text"],
            stdout=subprocess.PIPE,
            stderr=subprocess.DEVNULL,
        ) as child:
            value = b""
            deadline = time.monotonic() + 0.8
            try:
                with selectors.DefaultSelector() as ready:
                    ready.register(child.stdout, selectors.EVENT_READ)
                    while len(value) <= 512 and ready.select(
                        max(0, deadline - time.monotonic())
                    ):
                        chunk = os.read(child.stdout.fileno(), 513 - len(value))
                        if not chunk:
                            return selected_text(value.decode("utf-8", "strict"))
                        value += chunk
            finally:
                if child.poll() is None:
                    child.kill()
        return ""
    except (FileNotFoundError, UnicodeDecodeError):
        return ""


def capture_selection():
    result = {}
    if os.environ.get("LEMMA_SELECTION_CONTEXT", "1") != "0":
        try:
            probe = subprocess.run(
                [sys.executable, "-I", str(Path(__file__).with_name("selection_context.py"))],
                stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
                timeout=0.65, check=True,
            )
            result = json.loads(probe.stdout)
        except (OSError, subprocess.SubprocessError, ValueError):
            pass
    if result.get("blocked"):
        return {"selection": ""}
    word = selection()
    captured = result.get("selection", "")
    # Never attach evidence to a stale or differently selected word.
    if captured and captured == word and result.get("context"):
        return result
    return {"selection": word}


def hinted_clue(question):
    """Give the initials of the exact forms hidden in this sentence."""
    answers = question.get("answers", [])
    parts = question["text"].split("____")
    if not answers or len(parts) != len(answers) + 1:
        return ""
    result = parts[0]
    for answer, suffix in zip(answers, parts[1:]):
        if not answer.isalpha() or len(answer) < 3:
            return ""
        result += answer[0] + "·" * (len(answer) - 1) + suffix
    return result


def practice(engine, words):
    """Build a short round without touching the private library."""
    if not isinstance(words, list) or len(words) > 10:
        raise ValueError("Invalid practice list")
    cards = []
    seen = set()
    for item in words:
        word = item.get("word") if isinstance(item, dict) else item
        sid = item.get("senseId") if isinstance(item, dict) else None
        if (not isinstance(word, str) or len(word) > 512 or
                (sid is not None and (not isinstance(sid, str) or len(sid) > 128))):
            raise ValueError("Invalid practice entry")
        key = normalized(word)
        if not key or key in seen:
            continue
        seen.add(key)
        card = engine.study(word, sense_id=sid)["card"]
        if not card or normalized(card["word"]) != key:
            continue
        question = card["prompt"] or card["recall"]
        if not question and card["sense"].get("baseWord"):
            question = dict(text=card["sense"]["definition"], source=card["sense"]["source"])
        if not question:
            continue
        cards.append(dict(word=card["word"], pos=card["pos"],
                          definition=card["sense"].get("displayDefinition") or card["sense"]["definition"],
                          clue=question["text"], sentence=question.get("sentence", ""),
                          hint=hinted_clue(question), source=question["source"]))
    return {"cards": cards}


def context_limited(engine):
    """Report installed sentence features that could not help with this lookup."""
    if not hasattr(engine, "status"):
        return False
    features = engine.status()["features"]
    return (any(features.get(name) in ("failed", "retrying", "missing runtime") for name in ("senses", "fallback"))
            or any(features.get(name) == "stale" for name in ("vectors", "grammar", "syntax", "register")))


def dispatch(engine, action, argument="", context="", span=None, *, on_preview=None):
    if action == "practice":
        return practice(engine, argument)
    if action == "selection":
        return capture_selection()
    if action == "suggest":
        if isinstance(argument, str) and argument.lstrip().startswith("?"):
            description = argument.lstrip()[1:].strip()
            if not description:
                return {"suggestions": [], "hint": "describeWord"}
            if len(description) > 512:
                return {"suggestions": [], "hint": "descriptionLong"}
            reply = engine.reverse(description)
            hits = reply["results"]
            return {"suggestions": [hit["word"] for hit in hits],
                    "parts": {hit["word"]: [hit["pos"]] for hit in hits},
                    "definitions": {hit["word"]: hit["definition"] for hit in hits},
                    "hint": "noConcept" if reply["available"] else "indexMissing"}
        return engine.suggest(argument)
    key = normalized(argument)
    if action == "study":
        return engine.study(argument, sense_id=context)
    if action == "recent":
        daily = daily_entry(engine, date.today())
        with library.connect(engine) as db:
            enabled = library.history_enabled(db)
            history = library.history(db, 3) if enabled else []
            if daily:
                daily["saved"] = library.saved(db, daily["key"])
        return {
            "daily": daily,
            "history": history,
            "historyEnabled": enabled,
            "parts": {word: engine.analyze(word)["parts"][:3] for word in history},
        }
    if action in ("enableHistory", "disableHistory", "clearHistory"):
        with library.connect(engine) as db:
            return library.configure_history(db, action)
    if action == "library":
        with library.connect(engine) as db:
            return library.contents(db)
    if not key:
        return {"invalid": True}
    if action in ("forget", "save", "remove"):
        reading = None
        if action == "save" and context:
            # Save only the canonical display spelling and a verified sense ID.
            entry = engine.lookup(argument, exact=True, fields=["id"], example_limit=0)
            group = next((g for g in entry.get("groups", []) if any(
                s["id"] == context for s in g["senses"])), None)
            if not group or entry["key"] != key:
                raise ValueError("Unknown bookmark meaning")
            reading = (group.get("spelling", key), context)
        with library.connect(engine) as db:
            return library.update(db, action, key, reading=reading)
    if action not in ("lookup", "revisit"):
        return {"invalid": True}

    options = dict(context=context, span=span, example_limit=3)
    if on_preview and context and callable(getattr(engine, "lookup_progressively", None)):
        result = engine.lookup_progressively(argument, on_preview=on_preview, **options)
    elif on_preview and context:
        result = engine.lookup(argument, preview=True, **options)
        if result.pop("refinementPending", False):
            groups = result.get("groups")
            if groups and groups[0].get("senses"):
                on_preview(groups[0]["senses"][0]["definition"])
            result = engine.lookup(argument, **options)
    else:
        result = engine.lookup(argument, **options)
    if any(g.get("spelling") for g in result.get("groups", [])):
        result["typedQuery"] = selected_text(argument)
    if result.get("key"):
        result["exampleForms"] = engine.example_forms(result)
    if context and result.get("groups") and context_limited(engine):
        result["contextLimited"] = True
    result["audio"] = bool(shutil.which("mpv"))
    with library.connect(engine) as db:
        if action == "lookup" and result.get("key") and result.get("groups"):
            library.record(db, result["key"])
        result["historyEnabled"] = library.history_enabled(db)
        result["saved"] = library.saved(db, result.get("key"))
    return result


def handle_request(engine, policy, line):
    def preview(definition):
        print(json.dumps({"preview": definition}), flush=True)

    job = json.loads(line)
    if not isinstance(job, dict) or not isinstance(job.get("action"), str):
        raise ValueError("Expected an action")
    context = job.get("context", "")
    # Older API v1 engines can still serve single, complete responses.
    managed = context and job["action"] in ("lookup", "revisit") and hasattr(engine, "suspend_inference")
    try:
        return dispatch(
            engine, job["action"], job.get("value", ""), context, job.get("span"),
            on_preview=preview if managed and job.get("progressive") is True else None,
        )
    finally:
        if managed:
            policy.used()


def serve(engine):
    policy = IdlePolicy(engine)
    for line in policy.lines(sys.stdin.buffer):
        try:
            result = handle_request(engine, policy, line)
        except (ValueError, TypeError, KeyError, sqlite3.Error, OSError, RecursionError):
            result = {"error": True}
        print(json.dumps(result), flush=True)
        del line, result


def main(args):
    if not args:
        return 2
    if args[0] == "play":
        if len(args) != 2:
            return 2
        return int(not play_recording(args[1]))
    if args[0] == "speak":
        if len(args) not in (3, 4) or not normalized(args[1]) or args[2] not in ("UK", "US"):
            return 2
        return int(not speak(*args[1:]))
    with LexCore() as engine:
        if args == ["serve"]:
            serve(engine)
        else:
            print(json.dumps(dispatch(engine, *args)))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

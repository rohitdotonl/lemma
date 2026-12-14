"""Select the local daily reading without writing to the user library."""

import re
import shutil


def daily_preview(engine, result):
    group = result["groups"][0]
    sense = group["senses"][0]
    examples = sense["examples"]
    if sense.get("source") == "oewn":
        # Examples belong to a synset and can use a different synonym.
        examples = [line for line in examples if re.search(
            r"\b" + re.escape(result["key"]) + r"\b", line.casefold()
        )]
    sentence = next((s for s in examples if len(s) <= 115 and s.endswith((".", "!", "?"))
                     and "…" not in s and "..." not in s and "[" not in s), None)
    return {
        "key": result["key"], "word": result["word"], "pos": group["pos"], "senseId": sense["id"],
        "definition": sense.get("displayDefinition") or sense.get("summary") or sense["definition"],
        "examples": [sentence] if sentence else [],
        "exampleSources": {sentence: sense.get("exampleSources", {}).get(sentence)} if sentence else {},
        "exampleForms": engine.example_forms(result) if sentence else [],
        "regions": sense.get("regions", []), "audio": bool(shutil.which("mpv")),
    }


def daily_entry(engine, day):
    """Choose a stable local reading without performing a history lookup."""
    words = engine.study_words()
    # Move through the vocabulary without presenting alphabetical neighbours.
    for offset in range(min(60, len(words))):
        word = words[(day.toordinal() * 317 + offset) % len(words)]
        result = engine.lookup(word, limit=1, example_limit=3)
        if result.get("key") != word or not result.get("groups"):
            continue
        group = result["groups"][0]
        sense = group["senses"][0]
        gloss = sense.get("displayDefinition") or sense.get("summary") or sense["definition"]
        if (not sense["examples"] or not 18 <= len(gloss) <= 115
                or sense.get("inflection") or set(sense["tags"]) - {
                    "transitive", "intransitive", "countable", "uncountable"
                }):
            continue
        preview = daily_preview(engine, result)
        if preview["examples"]:
            return preview
    # The fallback also covers lexicons with sparse proficiency annotations.
    result = engine.lookup("serendipity", limit=1)
    if not result.get("groups"):
        return {}
    return daily_preview(engine, result)

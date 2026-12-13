"""Install only the Omarchy plugin. LexCore and the user library are separate."""

import json
import os
import re
from pathlib import Path
from tempfile import TemporaryDirectory

SOURCE = Path(__file__).resolve().parent / "apps/omarchy"
PLUGINS = Path.home() / ".config/omarchy/plugins"
DEFAULT_ID = "lexcore.lemma"


def target_id():
    # Keep existing bar configuration and key bindings on upgrades.
    if not (PLUGINS / DEFAULT_ID).exists():
        matches = []
        for path in PLUGINS.glob("*.dictionary/manifest.json"):
            if not re.fullmatch(r"[a-zA-Z0-9_-]+[.]dictionary", path.parent.name):
                continue
            info = json.loads(path.read_text())
            if (info.get("id") == path.parent.name and info.get("name") in ("Dictionary", "Lemma")
                    and info.get("description") == "Offline English dictionary powered by LexCore"
                    and (path.parent / "DictionaryPanel.qml").is_file()):
                matches.append(path.parent.name)
        if len(matches) == 1:
            return matches[0]
    return DEFAULT_ID


def install():
    try:
        from lexcore import VERSION, LexCore
    except ImportError:
        raise SystemExit("Install LexCore first.") from None
    if VERSION != 1 or not all(hasattr(LexCore, m) for m in ("study_words", "example_forms", "reverse", "study")):
        raise SystemExit("Update LexCore before installing Lemma.")
    with LexCore() as engine:
        if not engine.lookup("dictionary", limit=1).get("groups"):
            raise SystemExit("LexCore lookup failed.")
    plugin_id = target_id()
    target = PLUGINS / plugin_id
    if (target / "dictionary.py").exists():
        raise SystemExit("Legacy plugin detected. Migrate the data before installing.")
    target.parent.mkdir(parents=True, exist_ok=True)
    # Publish dependency files before the entry points that import them.
    priority = {"client.py": 1, "DictionaryPanel.qml": 2, "BarWidget.qml": 3, "manifest.json": 4}
    with TemporaryDirectory(dir=target.parent) as folder:
        for source in sorted(SOURCE.rglob("*"), key=lambda p: priority.get(p.name, 0)):
            if not source.is_file() or "__pycache__" in source.parts:
                continue
            dest = target / source.relative_to(SOURCE)
            payload = source.read_bytes()
            if source.name in ("manifest.json", "BarWidget.qml"):
                payload = payload.replace(DEFAULT_ID.encode(), plugin_id.encode())
            if dest.is_file() and dest.read_bytes() == payload:
                continue
            dest.parent.mkdir(exist_ok=True, parents=True)
            tmp = Path(folder) / source.name
            tmp.write_bytes(payload)
            os.replace(tmp, dest)
    print(target)


if __name__ == "__main__":
    install()

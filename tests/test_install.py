"""Check fresh installs and upgrades without touching the desktop."""
import json
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

import install


class InstallTest(unittest.TestCase):
    def test_fresh_id_and_upgrade_compatibility(self):
        with TemporaryDirectory() as tmp, patch.object(install, "PLUGINS", Path(tmp)):
            manifest = json.loads((install.SOURCE / "manifest.json").read_text())
            self.assertEqual(install.target_id(), "lexcore.lemma")
            self.assertEqual(manifest["id"], install.target_id())
            self.assertEqual(manifest["name"], "Lemma")
            self.assertEqual(manifest["barWidget"]["displayName"], "Lemma")
            old = Path(tmp) / "owner.dictionary"
            old.mkdir()
            (old / "DictionaryPanel.qml").touch()
            for name in ("Dictionary", "Lemma"):
                info = dict(manifest, id=old.name, name=name)
                (old / "manifest.json").write_text(json.dumps(info))
                self.assertEqual(install.target_id(), old.name)

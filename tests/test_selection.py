import json
import subprocess
import unittest
from unittest.mock import Mock, patch
from apps.omarchy import client, selection_context as capture


class SelectionTest(unittest.TestCase):
    def test_unicode_and_repeated_word(self):
        line = "🌿 We saw the bank on the river bank yesterday."
        self.assertEqual(capture.excerpt(line, 31, 36),
                         dict(selection="bank", context=line, span=[31, 35]))

    def test_boundaries(self):
        line = "private\nWe sat by the river bank. Next sentence.\nsecret"
        start = line.index("bank")
        self.assertEqual(capture.excerpt(line, start, start+4),
                         dict(selection="bank", context="We sat by the river bank.", span=[20, 24]))
        self.assertEqual(capture.excerpt("bank", 0, 4), dict(selection="bank"))
        self.assertFalse(capture.excerpt(line, -1, 2))

    @patch.dict("os.environ", LEMMA_SELECTION_CONTEXT="1")
    @patch.object(client, "selection", return_value="bank")
    @patch.object(client.subprocess, "run")
    def test_require_matching_selection(self, run, word):
        captured = dict(selection="bank", context="A river bank.", span=[8, 12])
        run.return_value.stdout = json.dumps(captured)
        self.assertEqual(client.dispatch(None, "selection"), captured)
        word.return_value = "bird"
        self.assertEqual(client.capture_selection(), {"selection": "bird"})
        run.side_effect = subprocess.TimeoutExpired("probe", 0.65)
        self.assertEqual(client.capture_selection(), {"selection": "bird"})
        run.side_effect = FileNotFoundError()
        self.assertEqual(client.capture_selection(), {"selection": "bird"})

    @patch.dict("os.environ", LEMMA_SELECTION_CONTEXT="1")
    @patch.object(client, "selection")
    @patch.object(client.subprocess, "run")
    def test_blocked_field_never_uses_clipboard(self, run, word):
        run.return_value.stdout = '{"blocked":true}'
        self.assertEqual(client.capture_selection(), {"selection": ""})
        word.assert_not_called()

    @patch.dict("os.environ", LEMMA_SELECTION_CONTEXT="0")
    @patch.object(client, "selection", return_value="bank")
    @patch.object(client.subprocess, "run")
    def test_disable_context(self, run, word):
        self.assertEqual(client.capture_selection(), {"selection": "bank"})
        run.assert_not_called()

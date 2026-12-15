import os
import unittest
from unittest.mock import Mock, patch

from apps.omarchy import idle


class IdleTest(unittest.TestCase):
    def test_idle_transitions_and_reactivation(self):
        engine = Mock()
        policy = idle.IdlePolicy(engine)
        with patch.object(idle, "low_memory", return_value=False), patch.object(
                idle.time, "monotonic", return_value=0) as clock:
            policy.used()
            for t in (0, 30, 60, 90):
                clock.return_value = t
                policy.maintain()
            engine.suspend_inference.assert_not_called()
            for t in (120, 150):
                clock.return_value = t
                policy.maintain()
            engine.suspend_inference.assert_called_once_with(fallback_only=True)
            policy.used()
            clock.return_value = 300
            policy.maintain()
            engine.suspend_inference.assert_called_with(fallback_only=True)
            clock.return_value = 450
            policy.maintain()
            engine.suspend_inference.assert_called_with()
            self.assertIsNone(policy.last_context)

    def test_memory_pressure(self):
        engine = Mock()
        policy = idle.IdlePolicy(engine)
        with patch.object(idle, "low_memory", return_value=True):
            policy.used()
            policy.maintain()
            engine.suspend_inference.assert_called_once_with()

    def test_cgroup_limit_and_host(self):
        def files(path):
            return {"meminfo": "MemAvailable: 8000000 kB", "cgroup": "0::/app",
                    "memory.max": "max" if path.parent.name == "cgroup" else str(2**31),
                    "memory.current": str(2**30)}[path.name]
        with patch.object(idle.Path, "read_text", files):
            self.assertTrue(idle.low_memory())
        with patch.object(idle.Path, "read_text", return_value="MemAvailable: 1024 kB"):
            self.assertTrue(idle.low_memory())
        with patch.object(idle.Path, "read_text", side_effect=OSError):
            self.assertFalse(idle.low_memory())

    def test_buffered_jobs_and_unterminated_eof(self):
        r, w = os.pipe()
        with os.fdopen(r, "rb") as reader:
            with os.fdopen(w, "wb") as writer:
                writer.write(b"one\ntwo\nthree")
            self.assertEqual(list(idle.IdlePolicy(Mock()).lines(reader)), [b"one", b"two", b"three"])

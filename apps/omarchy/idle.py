"""Reclaim model processes between requests on the reader's own thread."""
from pathlib import Path
import selectors
import time

CHECK_SECONDS = 30
FALLBACK_IDLE = 120
ALL_IDLE = 300
RESERVE = 1536 * 1024**2


def low_memory():
    try:
        for line in Path("/proc/meminfo").read_text().splitlines():
            if line.startswith("MemAvailable:") and int(line.split()[1]) * 1024 < RESERVE:
                return True
    except (OSError, IndexError, ValueError):
        pass
    # A container may have much less available than the host. Check both
    # the visible cgroup root and any more restrictive v2 ancestors.
    root = Path("/sys/fs/cgroup")
    groups = [root]
    try:
        for line in Path("/proc/self/cgroup").read_text().splitlines():
            if line.startswith("0::/"):
                parts = Path(line[4:]).parts
                if ".." not in parts:
                    groups.extend(root.joinpath(*parts[:i]) for i in range(1, len(parts)+1))
    except OSError:
        pass
    for group in groups:
        try:
            limit = (group / "memory.max").read_text().strip()
            if limit != "max" and int(limit) - int((group / "memory.current").read_text()) < RESERVE:
                return True
        except (OSError, ValueError):
            continue
    return False


class IdlePolicy:
    def __init__(self, engine):
        self.engine = engine
        self.last_context = None
        self.last_check = None
        self.trimmed = False

    def used(self):
        self.last_context = time.monotonic()
        self.trimmed = False

    def maintain(self):
        if self.last_context is None:
            return
        now = time.monotonic()
        if self.last_check is not None and now - self.last_check < CHECK_SECONDS:
            return
        self.last_check = now
        elapsed = now - self.last_context
        if elapsed >= ALL_IDLE or low_memory():
            self.engine.suspend_inference()
            self.last_context = None
        elif elapsed >= FALLBACK_IDLE and not self.trimmed:
            self.engine.suspend_inference(fallback_only=True)
            self.trimmed = True

    def lines(self, stream):
        # Poll the pipe, including while the panel is hidden. read1 avoids
        # blocking on a second read or stranding buffered jobs until timeout.
        with selectors.PollSelector() as poll:
            poll.register(stream, selectors.EVENT_READ)
            pending = bytearray()
            while True:
                self.maintain()
                if not poll.select(CHECK_SECONDS if self.last_context is not None else None):
                    continue
                chunk = stream.read1(65536)
                if not chunk:
                    if pending:
                        yield bytes(pending)
                    return
                pending.extend(chunk)
                *lines, tail = pending.split(b"\n")
                pending = tail
                del chunk
                yield from lines
                del lines

"""One-shot AT-SPI probe. Only inspect the active window on a selection request."""
import json
import re
import sys
from collections import deque


def excerpt(text, start, end):
    """Offsets are Unicode code points, as in AT-SPI and LexCore."""
    if not 0 <= start < end <= len(text):
        return {}
    raw = text[start:end]
    word = raw.strip()
    if not word or len(word) > 80:
        return {}
    start += len(raw) - len(raw.lstrip())
    end = start + len(word)
    # Never cross a paragraph or embedded object. Keep a neighbouring sentence
    # only for very short fragments, where the model needs more evidence.
    before = re.split(r"[\r\n\ufffc]", text[:start])[-1]
    after = re.split(r"[\r\n\ufffc]", text[end:])[0]
    left = re.split(r"(?<=[.!?])\s+", before)
    right = re.split(r"(?<=[.!?])\s+", after)
    prefix, suffix = left[-1], right[0]
    if len((prefix + word + suffix).split()) < 5:
        prefix, suffix = " ".join(left[-2:]), " ".join(right[:2])
    prefix, suffix = prefix.lstrip(), suffix.rstrip()
    if not (prefix or suffix):
        return {"selection": word}
    return {"selection": word, "context": prefix + word + suffix,
            "span": [len(prefix), len(prefix) + len(word)]}


def probe(api):
    state = api.StateType
    role = api.Role
    desktop = api.get_desktop(0)
    def children(node, limit):
        for i in range(min(node.get_child_count(), limit)):
            child = node.get_child_at_index(i)
            if child is not None:
                yield child

    windows = [win for app in children(desktop, 48) for win in children(app, 16)
               if win.get_state_set().contains(state.ACTIVE)]
    if len(windows) != 1:
        return {}
    queue = deque([(windows[0], False)])
    candidate = None
    for _ in range(256):
        if not queue:
            break
        node, restricted = queue.popleft()
        states = node.get_state_set()
        kind = node.get_role()
        restricted = restricted or kind in (role.PASSWORD_TEXT, role.ENTRY, role.TERMINAL) or (
            states.contains(state.EDITABLE) and not states.contains(state.READ_ONLY))
        focused = states.contains(state.FOCUSED)
        if restricted and focused:
            return {"blocked": True}
        if not restricted and states.contains(state.SHOWING) and "Text" in node.get_interfaces():
            if api.Text.get_n_selections(node) == 1:
                if candidate is not None:
                    return {}
                candidate = node
        if states.contains(state.SHOWING) or node == windows[0]:
            queue.extend((child, restricted) for child in children(node, min(64, 256-len(queue))))
    if candidate is None or not windows[0].get_state_set().contains(state.ACTIVE):
        return {}
    selection = api.Text.get_selection(candidate, 0)
    a, b = selection.start_offset, selection.end_offset
    count = api.Text.get_character_count(candidate)
    if not 0 <= a < b <= count or b-a > 128:
        return {}
    lo, hi = max(0, a-512), min(count, b+512)
    text = api.Text.get_text(candidate, lo, hi)
    if len(text) != hi-lo:
        return {}
    return excerpt(text, a-lo, b-lo)


if __name__ == "__main__":
    try:
        import gi
        gi.require_version("Atspi", "2.0")
        from gi.repository import Atspi
        Atspi.set_timeout(100, 150)
        print(json.dumps(probe(Atspi)))
    except Exception:
        # Missing accessibility service, disappearing windows and unsupported
        # interfaces must not break the selection shortcut or log page text.
        sys.exit(1)

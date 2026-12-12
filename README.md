# Dictionary 3.2

LexCore runs offline and opens two read-only SQLite files. Omarchy provides the panel, history, saved words, selection and audio controls. You can use the same engine in a script without loading the panel, recording history or starting a daemon.

## Install

Install the companion LexCore project first. In its checkout run `python3 install.py --public` for a new installation. Then run these commands in the Dictionary checkout on Omarchy.

```sh
python3 install.py
omarchy-shell shell reloadPlugins
omarchy-shell lexcore.dictionary open
```

Add Dictionary to the bar using the Omarchy widget settings before invoking it. Existing installations retain their plugin ID. Use the directory name printed by the installer for IPC. The keyboard shortcuts below are suggested bindings and are not installed automatically. The public profile has no Wikimedia recordings or CEFR data. For local speech install eSpeak NG and mpv.

Original code is [CC0](LICENSE). The bundled fonts and separately installed data retain [their own terms](LICENSING.md).

## Try it

With the suggested bindings, open Dictionary with Super+Ctrl+J or look up the current selection with Super+Ctrl+Shift+J. Type a word or phrase and press Enter. To supply context, put a vertical bar between the word and a sentence.

```text
bank | We sat on the river bank.
bank | I deposited cash at the bank.
read | I read this book yesterday.
broke the ice
```

The panel stores only the search term in history. It displays up to three examples per meaning. Expand the entry for word frequency, CEFR level and expressions from the sentence when available. Ctrl+U plays the UK synthetic voice for the primary meaning of the selected part of speech. Ctrl+Shift+U plays the US voice.

A normal speaker click tries a local recording first and requests uncached audio from Wikimedia. The local cache holds up to 32 MiB. If a recording is unavailable, clicking again within five seconds opens a regional YouTube search. The command line and Python API never fetch audio during lookup.

## Reading and navigation

The Dictionary panel uses EB Garamond for headwords and grammatical categories, Source Serif 4 for reading, and the native interface font for controls. The bundled fonts load with the plugin. Click the icon within 60 seconds of leaving an entry to resume reading. Otherwise the icon opens Word of the Day above up to five recent searches. Super+Ctrl+J opens this home view directly. It rotates locally with the calendar and only enters history when opened. You can bookmark it directly.

- Double-click a word in the reading area to look it up with its sentence as context. Existing links still open with one click. The word goes into history and the sentence stays in the panel’s in-memory navigation trail.
- Alt+Left and Alt+Right restore the previous or next entry, including its part of speech, expanded meanings and scroll position. The trail holds up to 50 entries per panel session.
- Ctrl+L selects the query. Press Escape or click × to clear it and return to the last definition. Escape on an empty search closes the panel. Click the empty field to see up to five recent searches.
- Open Library and type in the same field to filter the full History or Saved words list. The filter follows you between tabs. Use the arrow keys and Enter to open a match. Long lists show 60 rows at a time.
- Click × on a history row to remove all visits for that term. Saved words are independent. Ctrl+D toggles a bookmark.

## Development

Dictionary depends on LexCore response version 1 with the study_words and example_forms methods. Install the sibling LexCore project first, then run `python3 install.py` here. This updates only the plugin files. Reload the plugin and verify the live view. See [agent instructions](AGENTS.md) for checks.

The user library lives under XDG_DATA_HOME at omarchy-dictionary/library.sqlite3. The IPC method for context is `omarchy-shell lexcore.dictionary lookupContext bank 'We sat on the river bank.'`. See [source credits](apps/omarchy/SOURCES.txt).

# Dictionary

An English dictionary for the Omarchy bar, by [Rohit Kumar](https://github.com/rohitdotonl).

Look up a word without leaving the sentence you’re reading. Select a word in another app, open Dictionary, and follow a chain of definitions with a double-click. When you go back, the panel remembers which meaning you were reading and where you stopped.

[LexCore](https://github.com/rohitdotonl/lexcore) handles searches on your computer. Once installed, Dictionary works offline for definitions, suggestions, examples, saved words, and history.

## Install or update

Run this in a terminal inside your Omarchy session as your regular user. You’ll need Git, curl, Bash and system Python 3.11 or newer with user packages enabled.

```bash
curl -fsSL https://raw.githubusercontent.com/rohitdotonl/dictionary/main/install.sh | bash
```

The [installer](install.sh) downloads both projects from GitHub. On first use, it checks the Open English Wordnet download against a pinned SHA-256 digest and builds about 124 MiB of indexes. It then installs the plugin and adds its book icon to the bar. Run the same command to update. Existing indexes are verified and reused. Updates keep your saved words, search history, existing plugin ID and bar position. Keyboard shortcuts are yours to configure.

To review the code first, read the script and the Python installers in [Dictionary](install.py) and [LexCore](https://github.com/rohitdotonl/lexcore/blob/main/install.py). For a manual install, install LexCore first, then run `python3 install.py` from this checkout. Run `omarchy-shell shell reloadPlugins` followed by `omarchy-bar put lexcore.dictionary`. On an upgrade use the ID printed at the end of the installation path.

## Find a meaning

Click the book icon and type a word or phrase. Use the arrow keys to choose a suggestion and Enter to open it. For a word with several meanings, add a vertical bar and the sentence where you found it.

```text
bank | We sat on the river bank.
bank | I deposited cash at the bank.
give up
```

The sentence helps LexCore put the most likely meaning first. Choose a part of speech to switch readings. Expand the entry for other meanings, related words and details where available. Each meaning shows up to three examples.

Double-click a word in the reading text to look it up using the surrounding sentence. Follow underlined links with one click. Use **Alt+Left** and **Alt+Right** to retrace your steps. The panel keeps up to 50 entries in memory with their reading positions.

## Home and Library

Reopen from the bar within 60 seconds of closing an entry to resume it. A later opening shows Word of the Day and up to five recent searches. The daily word changes with the local calendar. Previewing or bookmarking it leaves history unchanged.

Open **Library** to search History or Saved words. Type in the same search box to filter the current list. The filter follows you between tabs. Use **×** beside a history entry to remove all visits for that term. A bookmark survives that action. Remove the bookmark separately if you also want it out of Saved words.

| In the panel | Action |
| --- | --- |
| Ctrl+L | Select the search text |
| Ctrl+D | Save or unsave the displayed word |
| Ctrl+C | Copy the primary definition when no search text is selected |
| Ctrl+U | Speak the word locally with a British voice |
| Ctrl+Shift+U | Speak the word locally with an American voice |
| Esc | Clear a filter or search, return from Library, or close an empty panel |

## Pronunciation and coverage

The public dataset contains about 126,570 headwords. You’ll see phonetic transcriptions where available. Install eSpeak NG and mpv for local synthesized speech. The voice shortcuts work without an internet connection.

The public dataset has no recorded audio. A first click on a speaker with no usable recording displays a message. A second click on the same speaker within five seconds opens a YouTube search for the word and the selected British or American pronunciation.

Existing enriched installations may also have Wikimedia recordings, word frequencies, CEFR levels, additional idioms and more examples. The installer preserves those databases. The [data guide](https://github.com/rohitdotonl/lexcore#data-and-coverage) explains the differences.

## Optional keyboard shortcuts

A plugin ID is the name Omarchy uses to find a widget. Fresh installs use `lexcore.dictionary`. If you already had Dictionary, substitute your existing ID in these examples. On Omarchy setups using Lua, add the bindings to the user bindings file if the keys are available.

```lua
o.bind("SUPER + CTRL + J", "Dictionary", { panel = "lexcore.dictionary" })
o.bind("SUPER + CTRL + SHIFT + J", "Look up selected word", "omarchy-shell lexcore.dictionary selection")
```

The first shortcut toggles the panel and opens it at Home. The second reads your current Wayland primary selection using wl-paste and looks it up. You can also open the panel and submit context from another program.

```sh
omarchy-shell lexcore.dictionary open
omarchy-shell lexcore.dictionary lookupContext bank 'We sat on the river bank.'
```

## Privacy

Dictionary has no account, analytics or cloud sync. Searches run locally. The app stores its library in `$XDG_DATA_HOME/omarchy-dictionary/library.sqlite3`, normally `~/.local/share/omarchy-dictionary/library.sqlite3`. The file is ordinary SQLite. Anyone with access to it can read the entries.

- **Typing and searching.** Typing a prefix such as `aff` for suggestions saves nothing. Submit `affec` and the spelling you entered can appear in History even when there’s no entry. Opening a suggestion, following a link or looking up selected text also records a visit. Going back and forward does not add visits.
- **What stays on disk.** Each visit stores the normalized search term and time. Repeated searches appear once in the list, ordered by the latest visit. There’s no automatic expiry. Bookmarks store a word and the time it was saved.
- **Sentences and selection.** For `bank | We sat on the river bank.`, only `bank` and the time go into search history. The panel can retain the sentence in memory for navigation. Looking up a selected phrase treats that phrase as the search term. Selection access happens when you invoke that command. Copying a definition sends it to your system clipboard.
- **Network requests.** Installation and updates contact GitHub. The initial data build contacts en-word.net. On enriched installations, a speaker click can request an uncached recording from upload.wikimedia.org. The file name may reveal the word. The local recording cache is limited to 32 MiB under `$XDG_CACHE_HOME/dictionary/audio` or `~/.cache/dictionary/audio`.
- **External search.** Only the second speaker click described above sends a pronunciation query to YouTube through your default browser. The query includes the word and accent. Your browser and YouTube may retain it.

## Troubleshooting

If the icon is missing, run `omarchy-shell shell reloadPlugins` and `omarchy-bar put lexcore.dictionary` with your installed ID. If no entries load, try `/usr/bin/python3 -m lexcore lookup dictionary --limit 1` in a terminal. A working lookup confirms the engine can find its indexes. For a checksum error, keep the existing data and investigate the mismatch before replacing any files.

## Development and reuse

Run `python3 -m unittest discover -s tests` with LexCore installed and `node --test tests/*.js` for the navigation and reading helpers. See [maintenance notes](AGENTS.md) for isolated testing.

Original code is dedicated under [CC0](LICENSE). The [font licenses and dictionary credits](LICENSING.md) remain in effect for third-party material. See [source credits](apps/omarchy/SOURCES.txt) for contributors.

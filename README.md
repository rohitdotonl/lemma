# Lemma

**An English dictionary for the Omarchy bar.** Select a word while you read, check which meaning fits the sentence, then save that particular meaning for practice. [Rohit Kumar](https://github.com/rohitdotonl) built Lemma on [LexCore](https://github.com/rohitdotonl/lexcore), the local dictionary engine.

[Try a lookup](#try-a-lookup) · [Install](#install-or-update) · [Selection](#look-up-selected-text) · [Library](#library-and-practice) · [Shortcuts](#keyboard-reference) · [Privacy](#privacy) · [Troubleshooting](#troubleshooting)

## Is Lemma a good fit?

Lemma is for readers who want to check a word, follow a definition and return to the same passage. Definitions, suggestions, examples, history and practice work offline after setup. You can use the panel without enabling a model or creating an account.

- **Desktop support.** The panel requires Omarchy. For a terminal, Python project or a different reading interface, start with [LexCore](https://github.com/rohitdotonl/lexcore#integrate-lexcore).
- **Context has limits.** Some applications expose only the selected word. Short or ambiguous sentences can still lead to the wrong sense. You can supply a sentence yourself and switch meanings.
- **Practice is session-based.** You choose what to save. Lemma keeps no grades or spaced-repetition schedule.
- **Audio varies by entry.** A transcription can be available even when a matching recording is missing. Uncached recordings need a connection.

## What you can do

| When you want to… | Use… |
| --- | --- |
| Find a word from a few letters | Suggestions, spelling correction or a description starting with `?` |
| Understand one occurrence | A selected passage or a word followed by a vertical bar and a sentence |
| Read a difficult definition | **Explain simply**, a supporting definition or a double-click on a word |
| Compare readings | Part-of-speech tabs, sense arrows, examples, usage labels and **Word choice** where available |
| Pick up where you stopped | Back and Forward, recent words or a bookmark for a specific meaning |
| Test yourself | A short round of sentence blanks or definition clues from Saved words |

### Try a lookup

Open the book icon, type a query and press **Enter**. Use **↑** and **↓** to choose among suggestions. These results were checked through the Python client using the [enriched LexCore installation](https://github.com/rohitdotonl/lexcore/blob/main/docs/benchmarks.md) with both sense models. Your data and enabled features affect the order.

| Type in the panel | What to look for |
| --- | --- |
| `bank \| We sat on the river bank.` | The edge of a watercourse |
| `bank \| She deposited money at the bank.` | A financial institution |
| `draft \| I will draft the report.` | The verb for preparing a first version |
| `draft \| I sent the first draft of my essay.` | The noun for a version of a written work |
| `turned \| She turned the light off.` | A link to *turn off*, even with *the light* between the two parts |
| `? person who collects stamps` | *philatelist* |

Try **visibility** to expand *visible* in place. Under **collaboration**, choose **Explain simply** to reveal “Working together on something.” This particular explanation was written with AI in advance. The original definition stays visible so you can compare. Supporting terms, simpler explanations and labelled AI examples depend on the selected sense. They can miss nuances.

## Install or update

Run the [installer](install.sh) as a regular user inside an active Omarchy session. You need Git, Bash, curl and system Python 3.11+ with user packages enabled. Review the script before running it.

```bash
curl -fsSL https://raw.githubusercontent.com/rohitdotonl/lemma/main/install.sh | bash
```

The installer checks the shell, fetches both projects from GitHub, validates the plugin, installs LexCore, reloads plugins and attempts to place the book icon on the bar. A fresh default build downloads the enriched dictionary sources and needs temporary workspace. Allow several GB for a build with models. Run the same command to update. A compatible existing Dictionary plugin can keep its old ID. Use the installed ID for bar commands and bindings.

### Choose the dictionary

Choose one option by replacing the final `| bash` with, for example, `| bash -s -- --senses`.

| Lemma installer option | Effect |
| --- | --- |
| Default | Build enriched data on first install or verify existing data on update |
| `--compact` | Use Open English Wordnet in a fresh data directory |
| `--full` | Build enriched data or upgrade from compact |
| `--parents` | Add parent definitions to enriched entries |
| `--semantic` | Add local vectors for similarity ranking |
| `--syntax` | Add grammatical classification to enriched data |
| `--senses` | Include syntax, vectors and the Ettin 150M sense model. Requires uv and compatible wheels |
| `--fallback` | Include everything in `--senses` and the optional 395M model for uncertain readings |

Both projects use the same dictionary installation. Restart the running panel worker after changing models. Local inference can add seconds on first use. [LexCore’s measurements](https://github.com/rohitdotonl/lexcore#measured-results) concern the engine alone and exclude the panel and selection capture.

<details>
<summary>Install just the plugin from a checkout</summary>

With LexCore already available to system Python, run these commands from the Lemma repository inside Omarchy. Substitute the printed directory name for `lexcore.lemma` if the installer preserved an older ID.

```sh
/usr/bin/python3 install.py
omarchy-shell shell reloadPlugins
omarchy-bar put lexcore.lemma
```

The [Python installer](install.py) checks a dictionary lookup and copies the plugin under `~/.config/omarchy/plugins/`. The library lives separately.

</details>

## Look up selected text

On Omarchy configurations using Lua, these example bindings open Home and look up the current selection. Choose unused keys and adjust the plugin ID as needed.

```lua
o.bind("SUPER + CTRL + J", "Lemma", { panel = "lexcore.lemma" })
o.bind("SUPER + CTRL + SHIFT + J", "Look up selected word", "omarchy-shell lexcore.lemma selection")
```

For selection lookup, install `wl-clipboard`. Automatic context also needs Python GObject bindings and the AT-SPI accessibility interface. On Omarchy, check `python-gobject` and `at-spi2-core`. The source app must expose accessible text and selection offsets.

1. On invocation, Lemma checks the active window before opening the panel. It looks for a single eligible selection and reads up to 512 characters on either side, keeping nearby sentence text within the paragraph.
2. Lemma compares the selected text with the Wayland primary selection from `wl-paste`. A match allows it to pass the sentence and exact occurrence to LexCore.
3. If the accessibility probe times out or the texts differ, Lemma falls back to the primary selection alone. For a better reading, enter the word and sentence manually.

**Sensitive text.** Recognised focus in a password field, terminal or editable control suppresses lookup. When accessibility is unavailable, Lemma cannot verify where the primary selection came from. Avoid this shortcut on sensitive text. Set `LEMMA_SELECTION_CONTEXT=0` in the shell session environment to skip the probe. That still reads the primary selection when invoked.

Applications can also call the [panel commands](apps/omarchy/BarWidget.qml) directly. A sentence passed as a shell argument may appear in shell history.

```sh
omarchy-shell lexcore.lemma open
omarchy-shell lexcore.lemma lookupContext bank 'We sat on the river bank.'
```

## Reading and navigation

- **Home** shows Word of the Day and up to three recent words. With history enabled, reopening an entry from the bar within 60 seconds can resume it. The Home binding starts at Home.
- **Preliminary meaning** can appear while a second model checks the selected entry. With LexCore’s `lookup_progressively` method, the panel gets this definition during a single lookup. It can change. The panel waits for the final entry before enabling reading actions and recording the visit.
- **Inside an entry**, double-click a word in the reading text for a contextual lookup. Follow an underlined link with one click. An expression link can take you to a phrase even when you selected just one word.
- **Compare senses** with the arrows beside the meaning count. The definition, examples and associated pronunciations follow the reading. **Also possible** can point to an alternative. **Other meanings** lets you browse further.
- **Retrace your steps** with Back and Forward. The panel keeps up to 50 visits in memory, including the selected reading and scroll position. Switching readings and retracing a visit leave persistent history alone.

## Library and practice

In **Library**, type to filter History or Saved words. The filter carries across tabs. Forgetting a visit and removing a bookmark are separate actions.

1. Open the river meaning of *bank* and press **Ctrl+D**. New bookmarks store the chosen sense. There is one bookmark per word. To change it, remove it and save the desired reading.
2. Choose **Library → Saved words → Practice**. Lemma samples up to ten words from the filtered list. A card uses a sentence with blanks or a definition clue. Missing clues and unavailable saved senses can shorten the round.
3. Choose **Hint** for the initial letters of eligible blanks. Press **Enter** to reveal the answer. **Try again** sends the card to the end. **Got it** or Enter after revealing removes it from this round.
4. Press **Esc** to return to the list. Changing the filter or leaving Saved words ends the round. Bookmarks remain available.

Older bookmarks can open the default reading. If a sense disappears after an update, the entry may still open even when Practice skips its card.

## Keyboard reference

| In the panel | Action |
| --- | --- |
| Ctrl+L | Select the search text |
| ↑ / ↓, Enter | Choose and open a suggestion |
| Alt+Up / Alt+Down | Previous or next meaning in this part of speech |
| Alt+Left / Alt+Right | Back or forward through the reading trail |
| Ctrl+D | Save or remove the current bookmark |
| Ctrl+C | Copy the main definition when no search text is selected |
| Ctrl+U / Ctrl+Shift+U | Local British / American speech |
| Esc | Leave practice, clear a filter or search, go back or close an empty panel |

### Pronunciation

Use eSpeak NG and mpv for local synthesis. Recorded audio also requires mpv. A speaker click can fetch a Wikimedia recording. After a missing or failed recording, a **second click on the same speaker within five seconds** opens a YouTube search with the word and accent. Use the keyboard voice shortcuts to stay offline.

## Privacy

The [local library](apps/omarchy/library.py) is ordinary, readable SQLite at `$XDG_DATA_HOME/omarchy-dictionary/library.sqlite3`, normally `~/.local/share/omarchy-dictionary/library.sqlite3`. Anyone with file access can read it. There is no account or cloud sync.

| Data | What persists |
| --- | --- |
| History, on by default | Successful lookups update one timestamp per resolved key. Suggestions, reverse descriptions, misses and daily previews add no visit. |
| Bookmarks | The key, save time and, for new sense bookmarks, display spelling and sense ID |
| Context | The panel can keep sentences and offsets in memory for navigation. They stay out of the library. LexCore keeps up to 256 prompt digests and score vectors per model in RAM. |
| Practice | No grades or schedule. Following a word link can start a normal lookup. |
| Audio and clipboard | Wikimedia may receive a word-identifying filename. LexCore limits the recording cache to 32 MiB. Copy sends the definition to the system clipboard. |

**Library → History → Turn off history** stops new visits and hides recent words. Existing rows remain until removed. **Clear history → Clear all** also removes entries hidden by the filter. Bookmarks and the history preference survive. See [LexCore’s network and data notes](https://github.com/rohitdotonl/lexcore#privacy-and-offline-use) for setup downloads and audio caching.

## Idle memory and startup

With a LexCore version that provides `suspend_inference`, Lemma checks idle model use about every 30 seconds between requests. After two minutes without contextual lookup it releases the fallback process. After five minutes it releases both inference processes. When available memory is below 1.5 GiB on the host or a detected cgroup v2 limit, it can release both earlier. These are starting thresholds for desktop use. A warm reader with both models can use close to 1 GiB of RAM.

Repeated comparisons can reuse scores even after suspension. A new sentence can still require a cold start. The panel stops its reader after 15 minutes without jobs. The 60-second bar resume window is independent of that timeout. Older API v1 engines return only complete entries and lack staged suspension.

## Troubleshooting

| Symptom | First check |
| --- | --- |
| Missing icon | Confirm the plugin ID, run `omarchy-shell shell reloadPlugins`, then `omarchy-bar put lexcore.lemma` with that ID. |
| Old interface | After a reload, `omarchy-restart-shell` can clear cached components. It briefly restarts the desktop shell. |
| No entries | Run `/usr/bin/python3 -m lexcore lookup dictionary --limit 1`. Check the Python user site and data path. Preserve files on checksum errors. |
| Only the word arrives | Check primary selection support, AT-SPI and the app’s accessibility settings. Try a manually supplied sentence. |
| “Some context checks are unavailable” | Run `/usr/bin/python3 -m lexcore status`. For `stale`, `failed` or `missing runtime`, rerun the installer with the same option, then restart the panel. A model marked `retrying` recovers by itself. Needs a LexCore version with `status`. |
| Missing recording | Check mpv and the selected meaning. A transcription alone does not guarantee audio. |

## Development and reuse

[BarWidget.qml](apps/omarchy/BarWidget.qml) exposes shell commands. [DictionaryPanel.qml](apps/omarchy/DictionaryPanel.qml) owns interaction and queues requests to a [Python client](apps/omarchy/client.py). The client calls LexCore’s public API and manages library writes. [Navigation](apps/omarchy/Navigation.js), [reading](apps/omarchy/Reading.js) and [practice](apps/omarchy/Practice.js) have JavaScript tests.

With LexCore installed, run the following from the checkout. Follow the [maintenance notes](AGENTS.md) for isolated manual tests. Use a temporary library and keep real reading history out of fixtures.

```sh
/usr/bin/python3 -m unittest discover -s tests
node --test tests/*.js
```

Desktop validation still needs a real Omarchy session. Check selection across different apps, protected fields, reopening, keyboard navigation and regional audio. These behaviours depend on the desktop and available services.

Original code is dedicated under [CC0](LICENSE). See [font licences and dictionary credits](LICENSING.md) and [source acknowledgements](apps/omarchy/SOURCES.txt).

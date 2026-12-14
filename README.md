# Lemma

An English dictionary for the Omarchy bar, by [Rohit Kumar](https://github.com/rohitdotonl).

Look up a word without leaving the sentence you’re reading. Select a word in another app, open Lemma, and follow a chain of definitions with a double-click. When you go back, the panel remembers which meaning you were reading and where you stopped.

[LexCore](https://github.com/rohitdotonl/lexcore) handles searches on your computer. Once installed, Lemma works offline for definitions, suggestions, examples, saved words, and history.

For a quick tour, look up *antics* or *queue* to see an everyday meaning first. Try *stepmother* to see an entry with a definition from Simple English and examples written for that meaning. All 2,637 first meanings in the enriched [study list](https://github.com/rohitdotonl/lexcore#study-coverage) have at least one example. Other meanings may have fewer examples or none.

## Two ways to read a meaning

Some short definitions use a word you may also need to look up. Under *visibility*, choose **What does “visible” mean?** to read its definition in place. Select the revealed text to open the matching entry. Expanding the explanation alone leaves history unchanged. Try *palaeontologist* or *paleontologist* to see the meaning of *paleontology* without losing your place. When a definition starts with *not* or *without*, the explanation describes the word that follows it.

The dictionary definition stays in place. Choose **Explain simply** under a meaning to reveal a second explanation in plain English. Choose **Hide explanation** to fold it away. For example, *collaboration* becomes “Working together on something.” Try *meticulous* or compare the different meanings of *resilient* with the enriched database. Each meaning opens independently. Following another word resets the explanation.

The action appears only when LexCore provides an explanation for that reading. LexCore simplifies some fixed wording directly. Other explanations come from Simple English Wiktionary or AI-written paraphrases prepared in advance. See the [coverage report](https://github.com/rohitdotonl/lexcore#study-coverage). They can miss nuances. The action works offline and doesn’t record another visit or send your text anywhere. Older engines and some databases may have no explanations.

## Install or update

Run this in a terminal inside your Omarchy session as your regular user. You’ll need Git, curl, Bash and system Python 3.11 or newer with user packages enabled.

```bash
curl -fsSL https://raw.githubusercontent.com/rohitdotonl/lemma/main/install.sh | bash
```

The [installer](install.sh) downloads Lemma and LexCore from GitHub, builds the indexes on your computer and adds the book icon to your bar. Updates preserve your plugin ID, bar position and bookmarks.

A fresh install downloads about 606 MB from 14 source files and takes several minutes. Allow 2 GB of free space during setup. The three finished indexes use about 789 MB, including the offline search index. The installer verifies every source against a pinned SHA-256 checksum and removes the temporary files after building.

For optional offline semantic ranking, replace `| bash` in the install command with `| bash -s -- --semantic`. This downloads about 31 MB of pinned [MinishLab English embeddings](https://huggingface.co/minishlab/potion-base-8M) and builds a local search index. Allow about 42 MiB of additional disk space for the full edition or 35 MiB for compact. Once installed, ordinary updates reuse the model. No account, hosted inference or API key is required.

For a lightweight grammar upgrade, use `| bash -s -- --syntax`. This selects the part of speech from a sentence, as in *The sun rose at six* and *The red rose was beautiful*. It can also recognise a common form like *asked* or *books* without a sentence when the dictionary confirms the base word. It needs the full dictionary and adds about 2.4 MB. It works without the vector index or a separate inference runtime. The shell installer upgrades compact data to full.

For closer distinctions between meanings, use `| bash -s -- --senses` instead. This installs the full dictionary, the grammar upgrade, the vectors above and [Ettin-150m-WSD](https://huggingface.co/sign/Ettin-150m-WSD). It requires [uv](https://docs.astral.sh/uv/) and compatible Python wheels. Allow about 360 MiB beyond the vector installation on Linux ARM64, plus temporary build space. This option upgrades compact data to full. Ordinary updates retain installed options. If you already have the sense model, rerun the installer with `--syntax` to upgrade older grammar files. When two close verb meanings differ over whether the verb takes an object, LexCore checks the surrounding words. Compare *We tried to budge the wardrobe* with *The wardrobe would not budge*. This runs offline. The same upgrade uses sentence style to reconsider an archaic or obsolete first choice in contemporary writing. It can still misread short sentences and historical quotations.

The extra model compares competing definitions when you supply a sentence. It starts on the first eligible lookup and runs locally on the CPU. A plain word search skips it. It can still pick the wrong meaning, so other readings remain available. If the model cannot load, ordinary ranking continues.

Run the same command to update the code and verify your existing indexes. The first update of an older locally built dictionary packs the spelling tables offline. Allow 500 MB of temporary free space. This saves about 127 MB in the full dictionary and 46 MB in the compact edition. The first update from an older search index rebuilds it locally. If vectors are installed, it also regenerates their search codes. To upgrade an older compact installation, replace `| bash` with `| bash -s -- --full` in the command above. For a smaller first install, use `| bash -s -- --compact` for Open English Wordnet alone (about 116 MiB).

To review the code first, read the script and the Python installers in [Lemma](install.py) and [LexCore](https://github.com/rohitdotonl/lexcore/blob/main/install.py). For a manual install, install LexCore first, then run `python3 install.py` from this checkout. Run `omarchy-shell shell reloadPlugins` followed by `omarchy-bar put lexcore.lemma`. On an upgrade use the ID printed at the end of the installation path.

Fresh full installations include LexCore’s index of parent meanings. For an existing full installation, use the same shell installer with `--parents` once. It fetches the verified English Wiktionary archive again (534 MB) and adds about 4.8 MiB locally. Lemma uses the combined wording for dependent fragments such as *legislator* in the entry, daily preview and practice answer. Earlier engines still show the source wording.

## Find a meaning

Examples favour readable sentences over short fragments. Their order can change independently of the selected meaning.

For a long entry such as *run*, expand **Other meanings**. A heading such as **To flow.** marks a range of nearby meanings that share a broader definition in the enriched dictionary. The numbers follow the original entry, even when the selected meaning appears above the list. Each meaning keeps its own examples and bookmark target.

Click the book icon and start typing. Suggestions appear from the first letter, with parts of speech beside each word. Type more letters to narrow the list. Use **↑** and **↓** to choose a suggestion and **Enter** to open it. If the list is empty, press **Enter** to check the spelling.

If you remember the meaning but have forgotten the word, type **?** followed by a description. Try `? fear of heights` for *acrophobia* or `? person who collects stamps` for *philatelist*. With enriched data, try `? someone who cuts hair` or `? fear of flying`. Use the arrow keys to choose a match. Enter opens the highlighted word or the first result. Each match includes a brief definition. Lemma uses that definition to open the relevant sense. Descriptions are processed on this device and stay out of History. Only opening a word can record a visit. Results depend on local definitions and can include partial matches. The preview and entry sometimes use different dictionary sources. Lemma passes the preview wording to LexCore to help choose the corresponding part of speech and meaning. See the [reverse search evaluation](https://github.com/rohitdotonl/lexcore#reverse-search-evaluation).

For a word with several meanings, add a vertical bar and the sentence where you found it.

```text
bank | We sat on the river bank.
bank | I deposited cash at the bank.
give up
```

The italic labels describe the current meaning. For *read*, “transitive or intransitive” covers both “I read the letter” and “I read every day”. The study notes explain both uses together. A label such as “usually uncountable” keeps its qualification.

For short forms such as *bike* or *ad*, Lemma can show the full meaning above the original source note. Select the italic note to open the matching definition of *bicycle* or *advertisement*. Expanding the entry keeps the meaning visible. Ambiguous references can still show just the original wording.

Capital letters can change the entry. In the full dictionary try **March**, then switch from the month to the verb **march**. Try **may | We depart in May.** and **may | May I help you?** A capital at the start of a sentence can still mean an ordinary word. For better name detection on an older install, rerun the LexCore installer with `--syntax`. Back and forward remember the spelling while the panel is open. History uses one lowercase entry, so reopening from History can show the common meaning. New bookmarks retain the spelling of the reading you saved.

Try **Polish** for the language and **polish** for the verb. The UK and US pronunciations change with the spelling. Type a capitalised prefix to see matching capitalised suggestions. For a sentence, try **polish | She speaks Polish.** or **polish | We studied Polish literature.** The dictionary uses the capitalisation inside the sentence.

Type **faq** to read what **FAQ** means, or try **CEO**, **DNA**, **BRB** and **Caps Lock**. When the lowercase entry only points to another capitalisation, Lemma can open that entry directly. Both spellings share a history record. Saving a meaning keeps the display spelling in Practice.

A single spelling can have different roots and pronunciations. Look up **lives** and switch between noun and verb to see **life** and **live**. Try **lives | He lives in Leeds.** and **lives | We saved three lives.** Both visits share one history entry.

In the full dictionary, compare **belongings** with **belonging**. The plural opens on possessions and the singular opens on the feeling. When a plural resolves to a base word, your library uses that base word. Saving the selected meaning keeps the same definition in Practice.

Try **malapropisms**. A short definition like “An instance of such use” now comes with the explanation of what that use is. Lemma skips the repeated sentence when you can already see it in the main definition.

With the optional sentence model, try **misfortunes** in “She suffered many misfortunes.” The plural helps Lemma show an individual instance of bad luck.

When you see a grammar note such as “simple past of **break**”, follow the underlined base word to open its meanings. You can also focus the link with Tab and press Enter. Lemma carries the sentence into the new lookup. For an inflected verb or noun, LexCore can show **Possible meaning in this sentence**. Following the link opens that reading and keeps the part of speech. Try `books | She books a table for dinner.` When the dictionary has little evidence for a single meaning, the optional offline model can compare up to eight initial readings of the base word. The preview is an estimate. You can still browse other meanings. The original entry keeps its own pronunciation. Use Back to return.

The sentence helps LexCore put the most likely meaning first. The enriched installation uses the surrounding words to distinguish parts of speech, such as *book* in “Please book the room” and “I read the book”. You can also enter `break | He broke the glass.` LexCore can recognise a single recorded form such as *broke* and use the surrounding words to rank meanings. When two meanings have different usage labels, an object after the verb or an article before the noun can help distinguish them. With optional semantic search installed, LexCore also checks how closely the sentence matches individual examples. With the [sense model](https://github.com/rohitdotonl/lexcore#offline-sense-selection), it also compares competing definitions directly with your sentence. All of this runs offline. See [measured results and limitations](https://github.com/rohitdotonl/lexcore#how-the-sentence-ranker-works). Choose a part of speech to switch readings. Expand the entry for other meanings, related words and details where available. Each meaning shows up to three examples. The heading **AI-written examples** identifies practice sentences prepared in advance for meanings without source examples. These work offline and the daily word uses the same label. Try *optimisation* in the enriched dictionary to open the meaning directly when an entry points to *optimization*. For paired spellings such as *colour* and *color*, an example may use the other spelling. Lemma keeps the original sentence and highlights the form it contains. When both spellings have the same list of definitions for the selected part of speech, the enriched engine can use [evidence from both spellings](https://github.com/rohitdotonl/lexcore#british-and-american-readings) to rank the meanings.

With the optional syntax model, try **stockpiling | People began stockpiling food and water.** When the noun comes first, **Also possible** can offer **verb form of stockpile**. Choosing it switches the grammatical tab without another history record. The suggested verb meaning can still need checking.

With the optional sense model, **Also possible** can offer another meaning below the examples when the readings are close. Selecting it opens the suggested meaning, even when LexCore skips similar definitions. If the first reading is marked *obsolete*, *archaic* or *dated*, a short alternative can appear even when the scores are further apart. Select it to read that meaning in the same entry. This leaves history unchanged. You can still browse the other meanings if neither fits.

When a sentence contains an expression such as *banked on*, Lemma can show a link to *bank on* with its meaning. Try **turned | She turned the light off.** with enriched data. Lemma can recognise *turn off* even with words in between. Try **tripped him up** to open the verb *trip up*, or **broke | They broke it apart.** to follow the link to *break apart*. An exact entry such as *hear me out* keeps its own page.

With `--senses`, type **turned | She turned down a generous job offer.** Then try **turned | The music was too loud, so he turned it down.** The *turn down* link can show refusal in the first sentence and a change in volume in the second. Try **sent | She sent it off to the workshop.** or **wrote | She wrote the debt off after a year.** Lemma can follow the expression even when the sentence continues after it. The model runs locally. A phrase preview can now include a short italic usage note such as *slang*, *UK* or *US*. Try **cheesed | That mistake really cheesed me off.** When you follow a dictionary example, an exact match to a single eligible phrase reading can bring you back to that meaning even if you omit the final punctuation.

Short sentences, repeated phrases and longer gaps may still give the wrong meaning. Follow the link to open the previewed meaning. Expanded details include grammar explanations, word forms, related expressions and short comparisons of synonyms when the sources support them. Each regional pronunciation can show alternative vowel sounds.

In **Word choice**, select an underlined word to open the meaning shown beside it. You can also focus it with Tab and press Enter. For example, follow *mend* from *correct* to see the sense about putting an error right. Press **Alt+Left** to return to the comparison. Labels such as *informal* and *UK* help distinguish uses.

When a part of speech has several meanings, use **‹** and **›** beside the count to move through them. The definition, examples, related words and pronunciation change together. Moving past the end returns to the first meaning. Back and Forward remember your choice during the session. Switching meanings never creates a history entry.

Double-click a word in the reading text to look it up using the surrounding sentence. When the same word appears twice in separate clauses, Lemma can use the clause you clicked. For example, the two occurrences of *bank* in “She deposited cash at the bank, then sat on the river bank” can open different readings. Follow underlined links with one click. Use **Alt+Left** and **Alt+Right** to retrace your steps. The panel keeps up to 50 entries in memory with their reading positions.

With the updated enriched LexCore data, *waist* opens on the human body and *evolution* opens on gradual change. The [example placement review](https://github.com/rohitdotonl/lexcore#example-quality-and-current-evaluation) also corrected imported sentences across 412 words. For example, the sentence about a team advancing to the next round appears under making progress. A street-corner example for *bank* illustrates a branch office. Lemma uses the same corrected readings in lookup and practice. Saved meaning IDs stay intact.

## Home and Library

Home shows Word of the Day and up to three recent searches. With history on, reopening from the bar within 60 seconds of closing an entry takes you back to it. With history off, reopening takes you straight to Home. The daily word changes with the local calendar. Previewing or bookmarking it leaves history unchanged.

Open **Library** to search History or Saved words. Type in the same search box to filter the current list. The filter follows you between tabs. Use **×** beside a history entry to forget that word. A bookmark survives that action. Remove the bookmark separately if you also want it out of Saved words.

Select **Library → Saved words → Practice** to review up to ten randomly chosen words from the current list. Filter the list first to focus on a smaller set. New bookmarks keep the meaning you selected. For example, if you save *bank* while reading about a river, opening the bookmark and practising it both use the river meaning. There is one bookmark per word. To change its meaning, remove the bookmark and save again on the meaning you want. Older bookmarks use the default reading. If a saved meaning disappears after a dictionary update, opening the bookmark still opens the word and Practice skips that card. You’ll see a sentence with a blank or a definition clue. Entries without a usable clue are skipped.

Choose **Hint** for a first letter and a dot for each remaining letter. For example, a missing *walked* appears as *w·····*. Hints follow the form in the sentence and reset on each card. They appear only for single words of at least three letters in each blank.

LexCore’s enriched study list now has a sentence question for all 2,637 first readings. Some use prewritten AI practice sentences, labelled in the round. A practice-only sentence leaves the original dictionary examples intact. Other saved words can still use definition clues.

Try answering from memory, then press **Enter** or select **Show answer**. **Try again** puts the card at the end of the round. **Got it** or Enter removes it from this round. **Esc** returns to the filtered list. Typing a new filter or leaving Saved words ends the round.

In **Library → History**, choose **Turn off history** to stop saving new lookups and hide recent words on Home. Earlier entries stay in Library. **Turn on history** resumes recording with the next successful lookup.

**Clear history** asks for confirmation. **Clear all** removes every history entry, including words hidden by a filter. It leaves bookmarks and your recording preference alone. Choose **Cancel** or press Esc to keep your history.

| In the panel | Action |
| --- | --- |
| Alt+Up or Alt+Down | Previous or next meaning within the selected part of speech |
| Ctrl+L | Select the search text |
| Ctrl+D | Save or unsave the displayed word |
| Ctrl+C | Copy the primary definition when no search text is selected |
| Ctrl+U | Speak the word locally with a British voice |
| Ctrl+Shift+U | Speak the word locally with an American voice |
| Esc | Clear a filter or search, return from Library, or close an empty panel |

## Pronunciation and coverage

The full dictionary includes over 1.37 million words and expressions. Entries can include UK and US transcriptions, recordings, idioms, word frequencies and proficiency levels. The [data guide](https://github.com/rohitdotonl/lexcore#data-and-coverage) compares both editions.

Try **permit**, switch between noun and verb, and use **Ctrl+U** for British speech or **Ctrl+Shift+U** for American speech. The local voice follows the selected reading for supported contrasts such as *permit*, *separate* and *lives*. The speaker button plays a recording when available. Lemma can show a transcription without offering a recording that belongs to a different meaning.

If you look up *went*, the entry for *go* shows its usual pronunciation. Expand the details to find **Pronunciation of went** when LexCore has a transcription or recording for that form. The voice shortcuts still speak the main headword.

Install mpv to play Wikimedia recordings. For offline synthesized speech, install eSpeak NG and mpv. The compact edition has phonetic text where available and no recording links.

A transcription can be available even when the recording cannot be matched to the meaning. For example, *offence* has different stress in sport and in the sense of wrongdoing. If a recording is unavailable, the first click shows a message. A second click on the same speaker within five seconds opens a YouTube search for the word and the selected British or American pronunciation.

## Optional keyboard shortcuts

A plugin ID is the name Omarchy uses to find a widget. Fresh installs use `lexcore.lemma`. Upgrading from Dictionary preserves your existing ID, shortcuts, bar position and local library. Use your existing ID in these examples. On Omarchy setups using Lua, add the bindings to the user bindings file if the keys are available.

```lua
o.bind("SUPER + CTRL + J", "Lemma", { panel = "lexcore.lemma" })
o.bind("SUPER + CTRL + SHIFT + J", "Look up selected word", "omarchy-shell lexcore.lemma selection")
```

The first shortcut toggles the panel and opens it at Home. The second looks up your Wayland primary selection. Before opening the panel, Lemma checks the active window for a matching read-only text selection using AT-SPI. When available, it passes the sentence and the exact occurrence to LexCore. This helps distinguish repeated words. Very short sentences can include neighbouring text from the same paragraph.

For automatic context on Omarchy, use `wl-clipboard`, `python-gobject` and the AT-SPI bindings from `at-spi2-core`. The app must expose accessible text and selection offsets. Lemma checks up to 512 characters on each side, only on this shortcut. If the accessibility check times out or cannot confirm a match, the shortcut uses only the primary selection from `wl-paste`. Password fields, terminals and editable controls are excluded from contextual capture. Recognised restricted focus suppresses the lookup. If accessibility is unavailable the source of primary selection cannot be verified. Avoid the shortcut on sensitive text. Set `LEMMA_SELECTION_CONTEXT=0` in the shell session environment to restore selection-only behaviour.

You can also open the panel and submit context from another program.

```sh
omarchy-shell lexcore.lemma open
omarchy-shell lexcore.lemma lookupContext bank 'We sat on the river bank.'
```

With a sentence, LexCore uses grammar and nearby words to choose a likely meaning. Try `lookupContext draft 'I will draft the report.'` for the verb and `lookupContext draft 'I sent the first draft of my essay.'` for the noun. Both lookups share a single History entry for *draft* when history is enabled. The sentence stays out of your library.

## Privacy

The optional grammar upgrade downloads a pinned English Web Treebank training file from GitHub during installation and learns the weights locally. With the sense model installed, LexCore also learns writing style from examples in the local dictionary. It never trains on your searches or sends your sentences to GitHub.

Lemma has no account, analytics or cloud sync. Searches run locally. The app stores its library in `$XDG_DATA_HOME/omarchy-dictionary/library.sqlite3`, normally `~/.local/share/omarchy-dictionary/library.sqlite3`. The file is ordinary SQLite. Anyone with access to it can read the entries.

- **Successful lookups only.** Typing suggestions, searching for a word with no result, previewing the daily word and going back or forward leave history alone. Opening a definition from a search, link or selection records the entry it opens.
- **One timestamp per word.** Look up *bank* three times and History keeps one row with the latest time. A spelling correction uses the corrected word. When upgrading, Lemma resolves your previous searches against the installed dictionary, drops misses and merges duplicates. Bookmarks keep their own dates.
- **Saved meanings.** Saving a bookmark stores the dictionary key, its time, the displayed spelling for supported entries and the identifier of the selected meaning. No surrounding sentence is stored. Removing the bookmark also removes its meaning identifier.
- **Practice.** The round runs locally in memory. Revealing or repeating a card leaves bookmarks and history unchanged. Lemma saves no grades, schedule or progress. Following a word link opens a normal dictionary entry.
- **Retention.** History is on by default. Your preference, history and bookmarks stay on this device. History and bookmarks have no automatic expiry. With history off, navigation still works within the open panel and the reading trail is discarded when you close it. Home shows up to three recent words. Forgetting a word in History keeps its bookmark, and removing a bookmark keeps the history entry.
- **Sentences and selection.** For `bank | We sat on the river bank.`, only `bank` and the time go into search history. The panel can retain the sentence and selected offsets in memory for navigation. Automatically captured sentences stay local and are excluded from saved history. Looking up a selected phrase treats that phrase as the search term. Selection access happens when you invoke that command. Copying a definition sends it to your system clipboard.
- **Network requests.** Installation and updates contact GitHub. The full build also contacts Kaikki, en-word.net, Tatoeba, EnglishCue and GitHub’s raw file service. The base compact build needs en-word.net for its data. Optional models come from Hugging Face. The sense option also uses uv to fetch Python wheels from the configured package index (normally PyPI). Searches and context sentences remain on this device. On enriched installations, a speaker click can request an uncached recording from upload.wikimedia.org. The file name may reveal the word. The local recording cache is limited to 32 MiB under `$XDG_CACHE_HOME/dictionary/audio` or `~/.cache/dictionary/audio`.
- **External search.** Only the second speaker click described above sends a pronunciation query to YouTube through your default browser. The query includes the word and accent. Your browser and YouTube may retain it.

## Troubleshooting

If the panel still shows the previous interface after an update, run `omarchy-restart-shell` to refresh cached components. This briefly restarts the desktop shell. If the icon is missing, run `omarchy-shell shell reloadPlugins` and `omarchy-bar put lexcore.lemma` with your installed ID. If no entries load, try `/usr/bin/python3 -m lexcore lookup dictionary --limit 1` in a terminal. A working lookup confirms the engine can find its indexes. For a checksum error, keep the existing data and investigate the mismatch before replacing any files.

## Development and reuse

[GitHub Actions](https://github.com/rohitdotonl/lemma/actions) tests the panel against the compact LexCore build on every push and pull request. It also runs the JavaScript tests and checks QML syntax.

Run `python3 -m unittest discover -s tests` with LexCore installed and `node --test tests/*.js` for the navigation and reading helpers. See [maintenance notes](AGENTS.md) for isolated testing.

Original code is dedicated under [CC0](LICENSE). The [font licenses and dictionary credits](LICENSING.md) remain in effect for third-party material. See [source credits](apps/omarchy/SOURCES.txt) for contributors.

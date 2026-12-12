# Dictionary maintenance

This repository owns the Omarchy interface and private user library. The sibling lexcore repository owns the Python engine, database schema and data builders. Use public LexCore methods. Keep engine SQL out of the app.

- Review README.md with each change. Update it in the same commit when plugin features, controls, shortcuts, navigation, settings, installation or privacy change. Check the sibling project’s README when a change affects both the plugin and the engine.
- Edit apps/omarchy, never just the deployed copy. DictionaryPanel.qml binds the UI, Navigation.js holds navigation decisions, Reading.js handles escaped text, and AudioFallback.qml manages two-step YouTube search.
- client.py handles JSON lines and selection. daily.py chooses readings. library.py owns writes. Only successful lookups upsert the resolved key and timestamp. Keep bookmarks separate and context out of history. Revisit, previews and suggestions must leave history unchanged.
- Preserve the print typography, monochrome controls except flags, bulleted examples and pronunciation last. The icon resumes within 60 seconds. The keyboard shortcut opens home.
- Changing HOME alone can still target the real library. Use tests/test_panel.py for write tests. For manual runs explicitly set XDG_DATA_HOME to a fresh temporary directory, assert its resolved path before any writes, and set DICTIONARY_DATA to the real read-only data directory. Never commit user data, recordings or captures.
- Run the commands below from this repo. Omit the PYTHONPATH override to test against installed LexCore. Node runs the same JavaScript helpers imported by QML.

```sh
PYTHONPATH=../lexcore/engine python3 -m unittest discover -s tests
node --test tests/*.js
omarchy agent look plugin "$PWD/apps/omarchy"
```

When deploying, install any required engine changes first. Run `python3 install.py`, then `omarchy-shell shell reloadPlugins`. If cached QML persists, use `omarchy-restart-shell`. Check home, quick reopen, suggestions, keyboard navigation, saved words, examples and regional playback. Avoid making test visits in the real library. Local design previews are excluded from releases. Keep the existing plugin ID on upgrades.

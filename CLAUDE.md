# Couch Contest – Hinweise für Claude

- ReSkate-Plugin in Luau, in Modulen unter `mod/CouchContest/plugin/` (Übersicht im Kopf von `main.lua` und in
  der README). Querverweise laufen über den gemeinsamen Table aus `ctx.lua` (`C.name`).
  Doku und Regeln: `README.md`, Ausbauplan: `PLAN.md`. Früher „Regale“ (alter Speicher-Schlüssel `regale_config`
  wird beim ersten Start übernommen).
- Git-Repo lokal (`main`), Lizenz MIT. Ziel: öffentliches GitHub-Repo `CouchContest`, Thunderstore-Paket
  `CouchContest` (Owner CouchContest). Commit/Push nur auf Anfrage.
- Spiel: `/mnt/Games2TB/ReSkate`, gestartet über Steam-App 3354750 (Proton), gestreamt per Sunshine/Moonlight.
- Plugin-API nachlesen im ReSkate-Quellcode (github.com/Dingo-Shenanigans/ReSkate, `Extension/Plugins/plugin_api*.cpp`,
  Ereignisliste in `plugin_api.cpp`). Vor neuen Funktionen prüfen, ob die installierte `ReSkate.dll` sie kennt
  (`strings ReSkate.dll | grep reskate.<name>`).
- Code muss sowohl Luau als auch Lua 5.4 sein (kein `+=`, keine Typannotationen), damit `luac -p` und
  `lua test/sim.lua` laufen. Vor dem Installieren beides ausführen, dann `./install.sh` (prüft alle Module).
- Nach Umbauten Module auf vergessene Importe prüfen: `luac -p -l -l <datei>` und nach `_ENV "<name>"`
  suchen; erlaubt sind nur echte Globale (`reskate`, `math`, `string`, `require`, ...).
- Grenzen von ReSkate: jeder Aufruf höchstens 50 ms, höchstens 16 Tastenbelegungen, Toasts max. 3 je 5 s.
- Plugin-Log: Zeilen mit „Couch Contest“ bzw. „Plugin CouchContest“ in `/mnt/Games2TB/ReSkate/logs/ReSkate.log`.

<p align="center">
  <img src="Assets/logo.png" alt="Muscle Memory" width="160">
</p>

# Muscle Memory

[English](README.md) · **Deutsch**

**Tasten nach Zweck belegen, nicht nur nach Zauber.**

Muscle Memory hält deine Aktionsleisten auf allen Charakteren gleich. Erfasse dein Setup in
wiederverwendbare **[Ebenen](#ebenen-statt-schnappschüsse)** und leg mit einem Klick auf jedem
Charakter den richtigen Zauber, Gegenstand, das richtige Makro, Reittier oder Ausrüstungsset zurück
in jeden Slot. Läuft auf Retail und **WoW Forever**.

Ein Slot kann statt eines festen Zaubers auch auf eine **[smarte Aktion](#smarte-aktionen)** zeigen.
Belege eine Taste mit *Interrupt*, *Taunt* oder *Bloodlust*, und jeder Charakter bekommt die
Fähigkeit, die er dafür wirklich hat. Eine Belegung, jede Klasse.

![Muscle Memory: Reiter Ebenen](https://raw.githubusercontent.com/whytspace/MuscleMemory/main/docs/images/layers.png)

## Funktionen

- **Leisten einmal einrichten.** Erfasse deine aktuellen Leisten in Ebenen und wende sie auf jedem
  Charakter an – kein Twink muss dasselbe Layout noch mal bauen.
- **Slots, die deiner Klasse folgen.** Bau eigene smarte Aktionen, die auf die Fähigkeit auflösen,
  die der jeweilige Charakter wirklich hat – dazu eingebaute für die Klassiker wie Bloodlust,
  Interrupt und Battle Rez.
- **Echte Makros, wenn du sie brauchst.** Mach aus einer smarten Aktion ein Makro für Mouseover,
  Fokus, Modifier und bedingte Zauber (`/use [@mouseover,help][@focus] %name%`). Muscle Memory
  schreibt und pflegt das Makro pro Charakter für dich.
- **Deine Makros kommen mit.** Ein belegtes Charaktermakro wird auf jedem Charakter angelegt, der es
  noch nicht hat, und bleibt über den Namen zugeordnet, auch wenn du seinen Text änderst.
- **Vorschläge beim Belegen.** Zieh Tritt auf einen Slot, und Muscle Memory bietet dir stattdessen
  *Interrupt* an, damit der Slot auf jedem Charakter funktioniert (einstellbar: nie / vorschlagen /
  automatisch).
- **Alles, was auf eine Leiste passt.** Zauber, Gegenstände, Makros, Reittiere, Spielzeuge,
  Kampfhaustiere, Flyouts und Ausrüstungssets.
- **Keine Überraschungen.** Die Vorschau zeigt vorher, was Anwenden ändern würde, und im Kampf oder
  mit etwas am Mauszeiger wartet Anwenden, statt nur halb anzuwenden.
- **Fehler rückgängig machen.** Jede Konfigurationsänderung – eine gelöschte Ebene, ein falsch
  belegter Slot, ein ganzer Import – lässt sich Schritt für Schritt zurücknehmen, und das Fenster
  springt zur Änderung.
- **Auch WoW Forever.** Zauber-Slots folgen deinem höchsten Rang, bleiben eine feste Zahl Ränge
  darunter oder behalten einen Rang. Die Spezialisierungsbedingung nutzt deinen Haupttalentbaum, und
  die eingebauten smarten Aktionen sind eigene für Forever, Begleiterfähigkeiten inklusive.
- **Skriptbar.** Über eine öffentliche API steuern Makros und andere Add-ons alles, was das Fenster
  kann 😉
- **Getrennte Setups.** Profile halten unabhängige Konfigurationen, zwischen denen du sofort
  wechselst – ein accountweites Standardprofil oder ein eigenes pro Charakter.
- **Setup teilen.** Exportiere Ebenen, smarte Aktionen oder ganze Profile als kopierbaren Text.
  Importe zeigen vorher, was drin ist, und legen immer neue Einträge an, statt deine zu
  überschreiben.

## Ebenen statt Schnappschüsse

Die meisten Add-ons zum Speichern von Leisten sichern einen großen Schnappschuss und stempeln ihn als
Ganzes zurück. Muscle Memory wendet nie eine ganze Leiste in einem Stück an. Ein Profil ist ein
geordneter Stapel aus **Ebenen**, und jede verwaltet nur die Slots, um die sie sich kümmert. Für
jeden Slot nimmt Anwenden die **erste** Ebene, die etwas dazu sagt – höhere Ebenen gewinnen, tiefere
füllen den Rest.

Durch diese Reihenfolge lassen sich Ebenen kombinieren:

- Leg eine spezielle Ebene **nach oben** – für eine Klasse, Spezialisierung oder die Anpassungen
  eines Charakters –, und sie überschreibt die gemeinsamen Ebenen darunter, ohne sie anzufassen.
- Halte darunter eine **gemeinsame Basisebene** für die Tasten, die auf jedem Charakter am selben
  Platz liegen. Einmal ändern, und jeder Charakter, der diesen Slot nicht überschreibt, zieht mit.
- Grenze jede Ebene mit **Bedingungen** auf die Charaktere ein, für die sie gedacht ist.
- Setz **smarte Aktionen** in jede Ebene, damit eine Taste pro Charakter auflöst, ohne die Ebene zu
  kopieren.

## Smarte Aktionen

Eine **smarte Aktion** steht für eine Fähigkeit mit Namen – *Interrupt*, *Bloodlust*, *Taunt* –
statt für einen festen Zauber. Hinter dem Namen steht eine geordnete Liste von Kandidaten, und jeder
Charakter löst auf den **ersten auf, den er wirklich nutzen kann**. Geprüft werden Klasse,
Spezialisierung, bekannte Zauber, Gegenstände im Besitz, Beruf und Stufe. Ein Slot wird zu
Zuschlagen auf deinem Krieger, Gedankenfrost auf deinem Todesritter und Gegenzauber auf deinem
Magier.

![Muscle Memory: Reiter Smarte Aktionen](https://raw.githubusercontent.com/whytspace/MuscleMemory/main/docs/images/smart-actions.png)

Eingebaut sind Bloodlust, Interrupt, Stun, Hard CC, Soft CC, Battle Rez, Taunt, Movement und die
Volksfähigkeiten, deren Zauber sich je nach Klasse unterscheidet (Blutelf: Arkaner Strom, Orc:
Kochendes Blut, Draenei: Gabe der Naaru) – und du kannst eigene bauen:

- **Alles Wirkbare mischen.** Kandidaten können Zauber, Gegenstände, Spielzeuge und Reittiere
  mischen – so löst *Bloodlust* über die eigene Version jeder Klasse auf (Kampfrausch, Heldentum,
  Zeitkrümmung, Furor der Aspekte) und dann auf die **Kriegstrommeln** für Klassen ohne eigene. Jeder
  Charakter bringt das Tempo mit.
- **Reihenfolge ist Priorität.** Kandidaten werden von oben nach unten probiert, du entscheidest, was
  gewinnt.
- **Als Makro ausgeben.** Behalte bedingte Logik (`[@focus,harm][]`, Modifier, Mouseover), während
  `%name%` pro Charakter auflöst. Das eingebaute Interrupt kommt so: Es trifft deinen Fokus und
  sonst dein aktuelles Ziel.

Muscle Memory schreibt und pflegt das echte Makro pro Charakter für dich – änderst du die smarte
Aktion, zieht das Makro mit:

![Muscle Memory: Makro-Editor](https://raw.githubusercontent.com/whytspace/MuscleMemory/main/docs/images/macro-editor.png)

## So geht's

1. Gib **`/mm`** ein, um das Fenster zu öffnen.
2. Klick einen ausgegrauten Slot an, um zu erfassen, was auf dieser Aktionsleistentaste liegt.
3. Wechsle den Charakter und drück **Anwenden** (oder `/mm apply`), um die Ebene wiederherzustellen.

## Muscle Memory spricht deine Sprache

Das Fenster und seine Chatausgaben folgen der Sprache deines WoW-Clients. Jede andere Sprache läuft
auf Englisch.

- [x] English
- [x] Deutsch
- [x] Français

## Befehle & API

Die Slash-Befehle decken das Tägliche ab:

- `/mm` – Fenster öffnen
- `/mm preview` – zeigen, was Anwenden ändern würde, ohne deine Leisten anzufassen
- `/mm apply` – deine Leisten aus dem aktiven Profil wiederherstellen

Alles andere – Profile, Ebenen, smarte Aktionen, Einstellungen – verwaltest du im Fenster oder per
öffentlicher API: Das globale `MuscleMemory` stellt alles für Makros und andere Add-ons bereit (z. B.
`/run MuscleMemory.layers.captureAll("healing")`). Schau es dir mit `/dump MuscleMemory` an;
[API.lua](API.lua) beschreibt jede Funktion und die Datenformen.

## Screenshots

| | |
|---|---|
| ![Ebenen](https://raw.githubusercontent.com/whytspace/MuscleMemory/main/docs/images/layers.png) | ![Smarte Aktionen](https://raw.githubusercontent.com/whytspace/MuscleMemory/main/docs/images/smart-actions.png) |
| ![Profile](https://raw.githubusercontent.com/whytspace/MuscleMemory/main/docs/images/profiles.png) | ![Makro-Editor](https://raw.githubusercontent.com/whytspace/MuscleMemory/main/docs/images/macro-editor.png) |
| ![Ausgegebenes Makro](https://raw.githubusercontent.com/whytspace/MuscleMemory/main/docs/images/macro-window.png) | ![Vorschlag beim Belegen](https://raw.githubusercontent.com/whytspace/MuscleMemory/main/docs/images/suggestion.png) |

## Feedback

Fehler gefunden oder eine Idee für eine neue Funktion? Schreib's uns auf [GitHub](https://github.com/whytspace/MuscleMemory/issues). Häng an Fehlermeldungen einen Debug-Bericht an (Reiter „Über“ → **Debug-Bericht erzeugen**), damit sie sich nachstellen lassen.

## Lizenz

Veröffentlicht unter der [MIT-Lizenz](LICENSE).

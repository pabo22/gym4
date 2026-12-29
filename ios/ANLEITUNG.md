# Gym als iPhone-App installieren (mit dem Mac)

Die App enthält die Gym-Web-App und plant die Mitteilung „⏱ Pause vorbei“ direkt auf dem iPhone.
Dafür braucht sie weder ntfy noch die Weiterleitung.

In diesem Ordner:

- `GymApp.swift`: der iPhone-Teil der App
- `index.html`: die Gym-App selbst
- `AppIcon.png`: das App-Symbol (1024 × 1024)

## Voraussetzungen

- Mac mit **Xcode** (kostenlos im Mac App Store)
- deine **Apple-ID**
- iPhone und Kabel

## 1. Projekt anlegen

1. Xcode öffnen und unter **Xcode → Einstellungen → Accounts** mit **+** deine Apple-ID anmelden.
2. **File → New → Project…** wählen, dann **iOS → App → Next**.
3. Eintragen:
   - Product Name: `Gym`
   - Team: deine Apple-ID („Personal Team“)
   - Organization Identifier: `de.bouwer`
   - Interface: **SwiftUI**, Language: **Swift**
   - Testing System: None, Storage: None
4. Speichern, zum Beispiel auf dem Schreibtisch.

## 2. Dateien einsetzen

Im Finder den neuen Projektordner öffnen, darin den inneren Ordner `Gym`:

1. `ContentView.swift` löschen.
2. `GymApp.swift` durch die Datei aus diesem Ordner ersetzen (gleicher Name).
3. `index.html` dazulegen.

Ab Xcode 16 übernimmt Xcode Dateien in diesem Ordner automatisch. Bei einer älteren Version
`index.html` in Xcode in die linke Liste ziehen und „Add to targets: Gym“ ankreuzen.

Das Symbol: In Xcode links **Assets** öffnen, dann **AppIcon**, und `AppIcon.png` in das große Feld ziehen.

## 3. Einstellungen

Links in Xcode das blaue Projekt-Symbol `Gym` anklicken, dann unter **Targets** `Gym` wählen:

- **General → Minimum Deployments:** iOS **17.0** einstellen. Sonst lässt sich die App auf
  einem iPhone mit älterem iOS nicht installieren.
- **Signing & Capabilities:** „Automatically manage signing“ an, Team = deine Apple-ID.

## 4. Aufs iPhone laden

1. iPhone per Kabel anschließen und auf dem iPhone „Diesem Computer vertrauen“ bestätigen.
2. **Entwicklermodus einschalten:** Einstellungen → Datenschutz & Sicherheit → Entwicklermodus → an.
   Das iPhone startet neu. Die Option erscheint erst, nachdem das iPhone einmal mit Xcode verbunden war.
3. In Xcode oben in der Mitte dein iPhone als Ziel wählen und auf **▶︎** klicken (oder ⌘R).
4. Beim ersten Mal: auf dem iPhone unter **Einstellungen → Allgemein → VPN & Geräteverwaltung**
   deine Apple-ID antippen und **Vertrauen** wählen. Danach in Xcode noch einmal auf ▶︎ klicken.
5. Beim ersten Start der App **Mitteilungen erlauben**.

## 5. Deine Daten übernehmen

1. In der bisherigen Web-App: Journal → Daten sichern → **Exportieren** → „In Dateien sichern“.
2. In der neuen App: Journal → Daten sichern → **Importieren** → die Datei wählen → **Übernehmen**.

## Gut zu wissen

- **7 Tage:** Mit einer kostenlosen Apple-ID läuft die App 7 Tage. Danach das iPhone anschließen und
  in Xcode wieder auf ▶︎ klicken. Deine Daten bleiben erhalten. Mit dem kostenpflichtigen
  Apple-Entwicklerprogramm hält sie ein Jahr.
- **Ton und Vibration** der Mitteilung richten sich nach den iPhone-Einstellungen
  (Töne & Haptik, Mitteilungen → Gym). Ein Fokus wie „Nicht stören“ kann sie stummschalten.
- **Updates:** Neue `index.html` (oder `GymApp.swift`) in den Ordner kopieren und in Xcode auf ▶︎ klicken.

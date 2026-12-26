# Sicherheitsrichtlinie

[English](SECURITY.en.md) | **Deutsch**

SelfX Service führt einen Windows-Dienst als LOCAL SYSTEM aus und nimmt über eine lokale Named Pipe Anfragen
jedes angemeldeten Nutzers entgegen. Eine Schwachstelle kann deshalb auf jedem verwalteten Gerät zu einer
Rechteausweitung führen. Bitte melde sie vertraulich.

## Schwachstelle melden

- Nutze das **private Melden von Sicherheitslücken auf GitHub** in diesem Repository (Reiter *Security*,
  *Report a vulnerability*).
- Öffne **kein** öffentliches Issue und keinen Pull Request zu einer Schwachstelle, bevor ein Fix verfügbar ist.
- Gib die SelfX-Version an (Apps & Features oder `Version.txt`), den Windows-Build, den Ausführungskontext (Nutzer,
  Administrator, SYSTEM, Intune-Bereitstellung) und die Schritte zum Nachstellen.
- Füge keine Token, Kennwörter, Geräteprotokolle mit personenbezogenen Daten und keine internen Hostnamen bei.

Du bekommst innerhalb von 14 Tagen eine Antwort. Fixes entstehen auf einem Branch `security/...` und kommen über
einen Pull Request in `main`. Die Versionshinweise nennen den Befund, sobald eine korrigierte Version verfügbar ist.

## Unterstützte Versionen

Fixes gibt es nur für das neueste Release. Installiere es nach Möglichkeit, bevor du eine Schwachstelle meldest.

## Behobene Funde

Die Versionen 3.1.2 und 3.1.4 bis 3.1.6 beheben Sicherheitsfunde, die mit Claude Security gefunden und behoben wurden. Das [Änderungsprotokoll](CHANGELOG.md)
beschreibt die Änderungen.

## Geltungsbereich

Im Geltungsbereich, mit Vorrang:

- **SelfX Service**: der Dienst (`Service\SelfXService`) und sein Pipe-Protokoll, der Aktionskatalog (`Issues_List.xml`,
  `Health_Config.xml`), jedes Skript, das mit `Context : System` läuft, `Install.ps1`, `Uninstall.ps1`,
  `Detection.ps1`, Datei- und Ordnerrechte unter `%ProgramFiles%\SelfXService` und `%ProgramData%\SelfXService`.
- Die Werkzeuge zum Bauen und Paketieren in `tools` (zum Beispiel `Build-SelfXBinaries.ps1`,
  `New-SelfXIntuneWin.ps1` und der Paket-Assistent).

Außerhalb des Geltungsbereichs: Schwachstellen, die vorher Administratorrechte auf dem Gerät voraussetzen, und
Binärdateien von Drittanbietern (melde sie dem jeweiligen Hersteller).

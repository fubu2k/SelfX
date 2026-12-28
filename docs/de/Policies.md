# Richtlinien (Gruppenrichtlinie und Intune)

[English](../Policies.md) | **Deutsch**

Mit einer Richtlinie änderst du Einstellungen von **SelfX Service** auf vielen Geräten ohne neues Paket: im Active Directory mit
einer Gruppenrichtlinie, in Intune mit dem ADMX-Import. Die Richtlinie steht unter `HKLM\SOFTWARE\Policies\SelfX` und gilt vor
den Konfigurationsdateien des Pakets. Die Seite richtet sich an Administratoren.

## Inhalt

1. [So funktioniert es](#so-funktioniert-es)
2. [Active Directory: zentraler Speicher](#active-directory-zentraler-speicher)
3. [Intune: Vorlage importieren](#intune-vorlage-importieren)
4. [Mehrere Organisationen](#mehrere-organisationen)
5. [Die Werte](#die-werte)
6. [Was eine Richtlinie nie setzt](#was-eine-richtlinie-nie-setzt)
7. [Prüfen und Fehler finden](#prüfen-und-fehler-finden)

## So funktioniert es

- **Dateien.** `SelfX.admx` mit `en-US\SelfX.adml` und `de-DE\SelfX.adml`. Sie liegen in der Release-Datei
  `SelfX-Service-<Version>-admx.zip`, im Payload-Archiv und im Repository unter `tools\Policy`. Sie werden nicht auf den
  Geräten installiert. Die Release-Datei enthält außerdem `LICENSE.md`, die Lizenz von SelfX Service.
- **Nur Computer.** Jede Einstellung ist eine Computerrichtlinie (`HKLM`). Eine Benutzerrichtlinie gibt es nicht.
- **Rangfolge.** Richtlinie vor Datei: Ein Wert der Richtlinie ersetzt den Wert aus `Tool_Config.xml`, `Health_Config.xml` oder
  `Network_Test_Config.xml`. Ein nicht konfigurierter Wert behält den Wert der Datei.
- **Prüfung.** Jeder Wert wird wie der Wert der Datei geprüft (Typ, Bereich, Länge, Form). Ein ungültiger Wert wird verworfen,
  dann gilt der Wert der Datei; das Protokoll nennt die Einstellung, nie den Wert.
- **Schutz.** SelfX nutzt den Schlüssel nur, wenn ausschließlich SYSTEM und Administratoren ihn besitzen oder ändern dürfen (dieselbe
  Prüfung wie beim Vertrauensanker). Eine Gruppenrichtlinie legt ihn so an. Für den Intune-Import ist das noch nicht auf einem Gerät
  probiert. Sonst gilt gar keine Richtlinie, und der Dienst schreibt Ereignis 4019.
- **Keine Richtlinie, keine Sperre.** Bei Ereignis 4019 gilt kein Wert der Richtlinie, auch keine Sperre: Gesperrte Aktionen sind dann
  wieder erlaubt wie ohne Richtlinie. Ist der Schlüssel nicht lesbar, gelten die Werte der Dateien, aber eine Aktion, die der Dienst
  vorher als gesperrt gelesen hat, bleibt gesperrt, auch während Windows die Richtlinie neu schreibt (siehe
  [Prüfen und Fehler finden](#prüfen-und-fehler-finden)).
- **Nur Einstellungen.** Eine Richtlinie fügt nie ein Skript, einen Pfad, ein Bild oder eine Aktion hinzu. Sie kann Aktionen nur
  sperren (auch für Administratoren) und Terminalserver-Einstellungen, den Support-Agenten, die Pfade der Netzlaufwerke und deren Prüfung nur ausschalten.
- **Wann sie gilt.** Das Fenster liest die Richtlinie bei jedem Öffnen, das Statussymbol bei der Anmeldung, der Dienst bei jeder
  Anfrage und alle 15 Sekunden. Eine Neuinstallation ist nicht nötig. Das Statussymbol folgt einer Änderung von `Show_Status_Page`
  oder `Show_Theme_Button` nach der nächsten Anmeldung.
- **Nutzer sehen es.** Sobald die Richtlinie einen Wert setzt oder eine Aktion sperrt, steht in den *Einstellungen* *Einige
  Einstellungen werden von deiner Organisation verwaltet*. Die *Einstellungen* stehen immer in der Navigation. Ein ausgegrauter
  Schalter zeigt *Von deiner Organisation verwaltet*.
- **Vorgabe oder fest.** `Tool_Language`, `Tool_Theme`, `Ui_Accent` und `Show_Tray_Icon` sind Vorgaben: Nutzer können Sprache,
  Design, Farbe und Statussymbol weiter ändern, solange die jeweilige Einstellung angezeigt wird. Um die Sprache festzulegen, auch
  `Show_Language_Setting` ausschalten. Um Design und Farbe festzulegen, auch `Show_Theme_Button` ausschalten: Dann gelten nur
  `Tool_Theme` und `Ui_Accent`, im Fenster und im Statussymbol; eine vorher gespeicherte Wahl eines Nutzers wird ignoriert (nicht
  gelöscht; sie gilt wieder, wenn die Einstellung eingeschaltet wird). `User_Verbose_Log_Allowed` deaktiviert ist fest: Der Schalter
  ist ausgegraut.
- **Aktiviert, deaktiviert, nicht konfiguriert.** Eine Ja/Nein-Einstellung schreibt aktiviert 1 und deaktiviert 0; nicht konfiguriert
  behält den Wert des Pakets. Eine Text-, Zahl- oder Auswahl-Einstellung schreibt aktiviert ihren Wert; deaktiviert und nicht
  konfiguriert schreiben keinen Wert, dann gilt der Wert des Pakets (Tests R4-11, R4-13 und R4-25 mit dem lokalen
  Gruppenrichtlinien-Editor; Intune noch nicht probiert). Die Zahlenfelder bieten den Wert des Pakets an (`Log_Retention_Days` 90,
  `DeviceLogs_Days` 7, `Tray_Poll_Seconds` 60, `Copilot_Clear_Clipboard_Seconds` 180). `Wiki_Name` nicht konfiguriert zeigt den
  Text der Sprachdatei.
- **Statussymbol.** `Show_Tray_Icon` aktiviert: Das Symbol startet bei der Anmeldung, wenn die Installation den Autostart-Eintrag
  angelegt hat, sonst sobald der Nutzer SelfX öffnet. Deaktiviert: Das Symbol startet nicht; ein schon laufendes Symbol endet mit
  der Abmeldung. Auf einem Terminalserver entscheidet zusätzlich `TerminalServer_Tray` des Pakets. Die Richtlinie legt den
  Autostart-Eintrag (`SelfXTray` unter `HKLM\...\CurrentVersion\Run`) weder an noch entfernt sie ihn: Ihn setzt die Installation
  aus dem Paket. `TerminalServer_Tray` ist keine Richtlinie: Nur das Paket setzt sie. Ist die Richtlinie deaktiviert und der Eintrag vorhanden, startet SelfX bei der Anmeldung trotzdem, liest die
  Richtlinie und beendet sich sofort ohne Symbol. `Show_Status_Page` deaktiviert nimmt den Gerätestatus auch aus dem Symbol:
  neutrales Symbol, nur der Name als Text, kein Status im Menü, keine Benachrichtigungen über Probleme; ein Doppelklick öffnet die
  Startseite. Der Hinweis nach einem Update bleibt.
- **Farben.** `Brand_Accent_Color` geht im Fenster vor dem Akzent *Pink* oder *Blau*; das Statussymbol bleibt *Pink* oder *Blau*. Die
  Farben der Titelleiste, der Start- und Reparatur-Schaltflächen und der Info-Symbole (`Brand_TitleBar_Color`,
  `Brand_Run_Button_Color`, `Brand_Info_Button_Color`) und `Tool_Color` bleiben im Paket; ohne sie folgen Schaltflächen und Symbole
  der Firmenfarbe und die Titelleiste dem Fensterhintergrund. Ein Kontrastdesign nutzt die Farben von Windows.
- **Deinstallation.** Die Deinstallation entfernt `HKLM\SOFTWARE\Policies\SelfX` nicht: Der Schlüssel gehört der Gruppenrichtlinie
  bzw. Intune. `ProgramData\SelfXService\Cache\Policy.debug.txt` wird mit dem Ordner `Cache` entfernt.

## Active Directory: zentraler Speicher

1. `SelfX-Service-<Version>-admx.zip` entpacken.
2. `SelfX.admx` nach `\\<Domäne>\SYSVOL\<Domäne>\Policies\PolicyDefinitions` kopieren.
3. `en-US\SelfX.adml` nach `PolicyDefinitions\en-US` und `de-DE\SelfX.adml` nach `PolicyDefinitions\de-DE` kopieren. Fehlt ein
   Sprachordner, ihn anlegen.
4. In der Gruppenrichtlinienverwaltung: *Computerkonfiguration > Richtlinien > Administrative Vorlagen > SelfX Service*.

Ohne zentralen Speicher: dieselben Dateien nach `C:\Windows\PolicyDefinitions` des Computers kopieren, auf dem die Richtlinie
bearbeitet wird (auch für eine lokale Richtlinie mit `gpedit.msc`). Quelle: [Zentralen Speicher erstellen und verwalten](https://learn.microsoft.com/troubleshoot/windows-client/group-policy/create-and-manage-central-store).

## Intune: Vorlage importieren

1. Intune Admin Center: *Geräte > Geräte verwalten > Konfiguration > ADMX importieren > Importieren*.
2. ADMX-Datei: `SelfX.admx`. ADML-Datei: `en-US\SelfX.adml` (Intune nimmt nur Englisch). *Erstellen*. Warten, bis der Status
   *Verfügbar* ist.
3. *Erstellen > Neue Richtlinie*, Plattform *Windows 10 und höher*, Profiltyp *Vorlagen > Importierte administrative Vorlagen (Vorschau)*.
4. Die Einstellungen unter *SelfX Service* wählen, dann das Profil **Gerätegruppen** zuweisen.

Grenzen des Imports (Microsoft Learn, [Eigene ADMX- und ADML-Vorlagen importieren](https://learn.microsoft.com/intune/device-configuration/settings-catalog/import-custom-admx-templates)):

- Der Import ist eine **öffentliche Vorschau**.
- Höchstens 20 ADMX-Dateien, je höchstens 1 MB; eine ADML-Datei je ADMX-Datei, nur Englisch.
- Ein Kombinationsfeld (combo box) lässt sich nicht importieren; `SelfX.admx` hat keines.
- `SelfX.admx` braucht keine `Windows.admx`: Sie nutzt keinen Namensraum von Windows.
- `Software\Policies\SelfX` ist ein Registry-Ort, den der Import erlaubt
  ([ADMX-Richtlinienaufnahme](https://learn.microsoft.com/windows/client-management/win32-and-centennial-app-policy-configuration#overview)).
- Eine neue Fassung von `SelfX.admx` mit denselben Einstellungen lässt sich nicht über die alte laden: erst die Profile löschen, die
  sie nutzen, dann die alte Vorlage löschen, dann die neue importieren.

## Mehrere Organisationen

Eine Vorlage enthält jede Einstellung genau einmal, darum zeigt der Editor eine *Support-Adresse der Organisation*. Mehrere
Organisationen bekommen nicht mehrere Felder, sondern mehrere Richtlinien. Jede Richtlinie enthält die Werte einer Organisation und
geht nur an deren Geräte. Ein Gerät sieht genau eine davon. Der lokale Gruppenrichtlinien-Editor (`gpedit.msc`) bearbeitet nur die
eine lokale Richtlinie des Geräts, an dem man sitzt; er ist für Tests da, nicht für mehrere Organisationen.

**Active Directory (je Organisation eine Organisationseinheit):**

1. In der Gruppenrichtlinienverwaltung (`gpmc.msc`) je Organisation ein Gruppenrichtlinienobjekt anlegen, zum Beispiel
   *SelfX - Org A*, *SelfX - Org B* und *SelfX - Org C*.
2. Jedes bearbeiten: *Computerkonfiguration > Administrative Vorlagen > SelfX Service > Ticket*: *Ticket per E-Mail* = Aktiviert und
   *Support-Adresse der Organisation* = Funktionspostfach dieses Support-Teams; bei Bedarf *Kopieadresse der Organisation* und unter
   *Support* Telefonnummer und Zeiten dieses Teams.
3. Jedes Objekt nur mit der Organisationseinheit seiner Organisation verknüpfen.
4. Einstellungen, die für alle gleich sind (Name, Farben, gesperrte Aktionen usw.), in ein weiteres Objekt an der übergeordneten
   Einheit.

**Intune (Geräte in Microsoft Entra ID getaggt):**

1. Je Organisation eine dynamische Gerätegruppe anlegen. Mit dem Gruppentag von Windows Autopilot (gespeichert als `OrderID`):
   `(device.devicePhysicalIds -any (_ -eq "[OrderID]:OrgA"))`; ein Erweiterungsattribut des Geräts geht auch
   ([Regeln für dynamische Mitgliedschaft](https://learn.microsoft.com/entra/identity/users/groups-dynamic-membership#rules-for-devices),
   [Autopilot-Gerätegruppen](https://learn.microsoft.com/autopilot/enrollment-autopilot#create-a-windows-autopilot-device-group-using-intune)).
2. Je Organisation ein Profil *Importierte administrative Vorlagen (Vorschau)* mit den Werten dieses Teams anlegen.
3. Jedes Profil nur seiner Gruppe zuweisen. Ein Gerät darf nur in einer dieser Gruppen sein; setzen zwei Profile denselben Wert für
   ein Gerät, ist das ein Konflikt, und der Wert wird nicht sicher gesetzt.

In jeder Richtlinie bzw. jedem Profil *Support-Adresse der Organisation* (`Ticket_Org_Mail`) setzen, bei Bedarf eine Kopie (`Ticket_Org_Cc`) und Telefonnummer
und Zeiten dieses Standorts (`Support_Phone_number`, `Support_Hours`).

`Ticket_Org_Mail` und `Ticket_Org_Cc` wirken nur bei eingeschaltetem Ticket (`Ticket_Enabled`). Mit dem Ticket aus gilt
`Support_Mail`; braucht jeder Standort eine eigene Adresse, `Support_Mail` im selben Profil setzen.

Reihenfolge der Adresse für Ticket, Hilfe-Fenster und die Mail mit den Geräteprotokollen, bei eingeschaltetem Ticket:

1. eine von Hand für das Gerät gesetzte Adresse (`TicketMail` in `HKLM\SOFTWARE\SelfX\Support`),
2. die Adresse der Organisation aus der Richtlinie,
3. die Zuordnungen aus `Ticket_Config.xml` ([Mehrere Organisationen](Configuration.md#multi-org)),
4. `Ticket_Mail`, dann `Support_Mail`.

Verwende genau eine Adresse eines Funktionspostfachs. Auf einem Terminalserver gilt die feste `TerminalServer_Support_Mail`.

## Die Werte

Alle Werte stehen unter `HKLM\SOFTWARE\Policies\SelfX`. Ja/Nein-Werte sind `REG_DWORD` 1 oder 0 (aktiviert oder deaktiviert),
Zahlen sind `REG_DWORD`, alle anderen Werte `REG_SZ`. Was eine Einstellung bewirkt, steht in der
[Konfiguration](Configuration.md#important-settings).

| Gruppe | Werte | Erlaubt |
|---|---|---|
| Support | `Support_Hours`, `Support_Phone_number`, `Show_Support_Phone`, `Support_Mail`, `Support_Agent`, `Support_Website`, `Provider_Name`, `Provider_Url`, `TerminalServer_Support_Mail` | wie in der Datei; Adressen: genau eine Adresse; Links: nur https; `Support_Agent`: nur `Off` (die Agent-ID kommt nur aus dem Paket) |
| Ticket | `Ticket_Enabled`, `Ticket_Mail`, `Ticket_Org_Mail`, `Ticket_Org_Cc`, `Ticket_Subject_Tag` | wie in der Datei |
| Fenster | `Tool_Name`, `Tool_Language` (`Auto` oder eine der 24 Sprachen), `Tool_Theme`, `Ui_Accent` (`Pink` oder `Blue`), `Brand_Accent_Color`, `Default_Solution_Mode`, `Disturb_Warning`, `Show_Status_Page`, `Show_SystemInfo_Tab`, `SystemInfo_Drive_Paths` (nur `Off`), `Show_SystemInfo_Intune_Actions`, `Show_Support_Button`, `Show_Reboot_Warning`, `Show_Computer_Name_MainGUI`, `Show_Computer_Name_title_bar`, `Show_About_Button`, `Show_Theme_Button`, `Show_Language_Setting` | wie in der Datei; eine Wahl des Nutzers (Sprache, Design, Farbe) bleibt möglich, solange ihre Einstellung angezeigt wird |
| Statussymbol | `Show_Tray_Icon`, `Tray_Notifications`, `Tray_Pin_Icon`, `Tray_Poll_Seconds` (15-3600) | wie in der Datei |
| Copilot Chat | `Copilot_Enabled`, `Copilot_Url`, `Copilot_Audience`, `Copilot_Include_AppNames`, `Copilot_Clear_Clipboard`, `Copilot_Clear_Clipboard_Seconds` (30-600) | wie in der Datei; nie auf einem Terminalserver |
| Firmen-Wiki | `Wiki_Enabled`, `Wiki_Url`, `Wiki_Name` | wie in der Datei |
| Gerätestatus | `Health_IME`, `Health_BitLocker`, `Health_Defender`, `Health_SecureBoot` (ab 3.2.1), `Health_Inventory` | Ja/Nein; aus = keine Zeile, keine Reparatur, nicht gezählt |
| Netzwerk | `Network_Enabled`, `Network_Microsoft`, `Network_Drives` | Ja/Nein; `Network_Drives`: nur `Off` (keine Prüfung der Dateiserver der Netzlaufwerke); eigene Ziele bleiben in der Datei |
| Protokolle | `Log_Retention_Days` (1-3650), `DeviceLogs_Days` (1-60), `DeviceLogs_Compress`, `EventLog_CallerSid`, `User_Verbose_Log_Allowed`, `DebugUntilUtc` | siehe unten |
| Aktionen | `BlockedActions` (Unterschlüssel, Liste) | Aktions-IDs, höchstens 200 |
| Terminalserver | `TerminalServer_Health`, `TerminalServer_RemoteHelp` | nur `Off` |

Hinweise:

- **Gesperrte Aktionen.** IDs aus dem Katalog `Issues_List.xml` eintragen, zum Beispiel `D_Defender_QuickScan`; Groß- und
  Kleinschreibung spielt keine Rolle. Eine gesperrte ID sperrt ihr Skript als Ganzes: Das Fenster blendet jeden Eintrag davon aus,
  und der Dienst lehnt es für jeden Nutzer ab, auch für Administratoren (Logcode `R35`). Link- und Settings-Aktionen werden über
  ihre ID ausgeblendet. Eine ID, die kein Eintrag des Katalogs trägt, sperrt nichts; die Protokolle nennen sie.
- **Reparaturen des Gerätestatus.** Sperrbar sind nur Aktionen des Katalogs. Eine Reparatur des Gerätestatus ist nur gesperrt, wenn
  ein gesperrter Katalogeintrag dasselbe Skript nennt: Das Fenster zeigt dann keinen Knopf dafür und lässt sie bei *Alle Probleme
  beheben* weg. Im gelieferten Paket hat keine Reparatur einen Katalogeintrag, `BlockedActions` sperrt also keine davon. Beispiel:
  Eine Firma, die die Reparatur `IME` (`SelfX_Intune_RestartService.ps1`) in `Health_Config.xml` einträgt, sperrt sie mit
  `Q_Intune_Restart` oder `D_Intune_Sync`. Eine ganze Prüfung samt Reparatur schaltest du mit `Health_IME`, `Health_BitLocker` oder
  `Health_Defender` ab. Der Dienst hält sich an denselben Schalter: Solange eine Prüfung aus ist (durch die Richtlinie oder durch
  `Enabled="false"` in `Health_Config.xml`), startet er für keinen Benutzer eine Reparatur dieser Prüfung. Dasselbe gilt für
  `Health_SecureBoot`; diese Prüfung hat im gelieferten Paket keine Reparatur. Ein gesetzter, aber ungültiger Wert dieser vier oder ein
  Richtlinienschlüssel, der nicht gelesen werden kann, gilt für den Dienst ebenfalls als aus.
- **Gesundheitsprüfungen.** Das Abschalten von BitLocker, Defender oder den Secure-Boot-Zertifikaten blendet einen Sicherheitszustand nur
  in SelfX aus. An der Intune-Konformität und an den Zertifikaten des Geräts ändert sich nichts. Solange `Health_SecureBoot` aus ist,
  schreibt der Dienst kein Ereignis 4025. SelfX bis 3.2.0 ignoriert `Health_SecureBoot`.
- **Ausführliche Protokolle.** `User_Verbose_Log_Allowed` deaktiviert graut den Schalter *Ausführliche Protokolle (24 Stunden)* für
  alle Nutzer aus; eine frühere Wahl wird ignoriert.
- **Debug-Modus.** `DebugUntilUtc` wirkt wie der Wert in `HKLM\SOFTWARE\SelfX\Diagnostics` ([Debug-Modus](Configuration.md#debug-mode)).
  Die 72 Stunden zählen ab dem ersten Mal, an dem der Dienst den Wert sieht, weil Gruppenrichtlinie und Intune den Schlüssel immer
  wieder schreiben. Für einen neuen Zeitraum eine neue Zeit setzen. Der Dienst hält diese Zeit in
  `ProgramData\SelfXService\Cache\Policy.debug.txt` fest (nur SYSTEM und Administratoren); kann er sie nicht schreiben, bleibt der
  Debug-Modus aus. Neue 72 Stunden beginnen mit einem neuen Wert, wenn ein Administrator die Datei löscht, und mit einer
  Neuinstallation (die Deinstallation leert `Cache`); ein Update behält die Datei. Ist die Datei da, aber nicht lesbar oder nicht in
  ihrer festen Form, bleibt der Debug-Modus der Richtlinie aus, und `SelfXService.log` nennt den Grund. Steht dort *not in the fixed
  form*, löscht ein Administrator die Datei für einen Neubeginn. Eine leere Datei gilt als fehlend: Der Dienst schreibt einen neuen
  Eintrag, und die 72 Stunden beginnen dann.

## Was eine Richtlinie nie setzt

Den Katalog und seine Skripte, Reparaturen und eigene Prüfungen, Pfade und Bilder (`Brand_Logo`, `Brand_Icon`, `About_Logo`), die Agent-ID von `Support_Agent`,
`Service_FileCheck`, `Service_Privileges`, den Vertrauensanker, `TerminalServer_Tray`, `TerminalServer_Copilot`, `AdminOnly` von
`TerminalServer_Health`, `On` von `TerminalServer_RemoteHelp`, die Verknüpfungen, die Zuordnungen aus `Ticket_Config.xml`,
Netzwerkziele, das Ziel der Internetprüfung und die Links von Katalogaktionen (`Link_*`). Diese bleiben in der geprüften
Konfiguration des Pakets.

Die Werte unter `HKLM\SOFTWARE\SelfX\Support` (Group Tag, Kategorie, eine Adresse des Geräts) bleiben, wo sie sind: Sie beschreiben
ein Gerät, eine Richtlinie beschreibt eine Gruppe.

## Prüfen und Fehler finden

- **Was gilt:** `reg query HKLM\SOFTWARE\Policies\SelfX /s`.
- **Protokoll des Fensters:** `Logs\Users\<SID>\SelfX_<Datum>.log` nennt die angewendeten Werte (*Policy ... value(s) applied*) und
  jeden verworfenen Wert mit Grund.
- **Ereignis 4019** im Protokoll *SelfX*: Ein anderes Konto darf den Schlüssel ändern; es gilt keine Richtlinie. Rechte korrigieren
  (SYSTEM und Administratoren Vollzugriff, Benutzer lesen).
- **Eine gesperrte Aktion** steht in `SelfXService.Requests.log` (dem Protokoll der Anfragen) mit `[R35]`, oder mit `[R41]`, während die Liste neu geschrieben wird (siehe
  unten). Eine ID aus `BlockedActions`, die der Katalog nicht hat, steht einmal in `SelfXService.log` und im Protokoll des Fensters
  (*no catalog entry carries*).
- **Sperren ohne Richtlinie.** Ereignis 4019 hebt jede Sperre sofort auf. Der Registry-Teil der Gruppenrichtlinie löscht die Werte von
  `BlockedActions` und schreibt sie neu, jedes Mal wenn er die Richtlinie anwendet (die Liste von `SelfX.admx` ersetzt die alten Werte,
  sie ergänzt sie nicht): nach einer Änderung, standardmäßig alle 90 Minuten plus bis zu 30 Minuten (siehe [Group Policy processing](https://learn.microsoft.com/windows-server/identity/ad-ds/manage/group-policy/group-policy-processing#how-group-policy-processing-works)
  und [Group policy processing considerations](https://learn.microsoft.com/windows/security/operating-system-security/network-security/windows-firewall/tools#group-policy-processing-considerations)),
  und mit `gpupdate /force` auch ohne Änderung, denn `/force` wendet alle Richtlinieneinstellungen neu an
  ([gpupdate](https://learn.microsoft.com/windows-server/administration/windows-commands/gpupdate)). Deshalb nimmt der Dienst ein Lesen
  der Liste erst dann als endgültig, wenn Windows den Registry-Schlüssel `BlockedActions` zuletzt vor mindestens 60 Sekunden geschrieben
  hat. Fehlt `BlockedActions` oder der ganze Richtlinienschlüssel, nimmt der Dienst das erst dann als endgültig, wenn er ihn 60 Sekunden
  lang ohne Unterbrechung fehlend gefunden hat (er liest die Richtlinie mindestens alle 15 Sekunden; ohne `BlockedActions` muss auch der
  Richtlinienschlüssel 60 Sekunden lang unverändert sein). Bis dahin bleibt jede ID gesperrt, die der Dienst vorher in der Liste gelesen
  hat: Solange die Liste leer, erst zum Teil geschrieben, nicht vorhanden oder nicht lesbar ist, bleibt die Aktion für jeden Nutzer
  gesperrt, auch für Administratoren, und die Logzeile hat `[R41]`. Eine ID, die du aus der Richtlinie entfernst, ist erlaubt, sobald
  das Gerät die Liste 60 Sekunden lang nicht geschrieben hat (höchstens etwa anderthalb Minuten, wenn du die ganze Liste entfernst).
  Wird die Uhr des Geräts zurückgestellt, liegt die letzte Änderung in der Zukunft, und die IDs bleiben gesperrt, bis die Uhr sie um
  60 Sekunden überschritten hat. Der Dienst hält die IDs im Speicher: Startet er genau, während die Liste neu geschrieben wird,
  kennt er sie ab dem nächsten Lesen, das sie findet. Ein Fenster, das in diesem Moment öffnet, kann die Aktion zeigen; der Dienst
  lehnt sie ab. Eine Sperre schränkt ein, was Nutzer sehen und starten; sie gibt kein Recht, das es ohne Richtlinie nicht gäbe (jede
  System-Aktion ist für jeden Nutzer gedacht).
- **Grenze:** Ein lokaler Administrator kann den Schlüssel schreiben. Das liegt außerhalb des Schutzes von SelfX (siehe
  [Die Grenze: lokaler Administrator](Architecture.md#die-grenze-lokaler-administrator)); auch dann kann eine Richtlinie nur die Werte
  dieser Liste setzen.

Noch nicht auf einem Gerät probiert: die Rechte des Schlüssels, den Intune mit einer importierten Vorlage anlegt (Test R4-17), und
die Liste *Gesperrte Aktionen* über den Intune-Import.

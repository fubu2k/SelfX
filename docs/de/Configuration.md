# Konfiguration

[English](../Configuration.md) | **Deutsch**

Diese Anleitung erklärt, welche Einstellungen es gibt und wo du sie änderst. Sie ist für
Administratoren geschrieben. Programmierkenntnisse brauchst du nicht. Die Installation
selbst steht in der [Installationsanleitung](Installation.md).

![Seite Gerätestatus mit Problemen und Warnungen, dunkles Design](../images/selfx-device-status-de.png)

*Der Gerätestatus von SelfX Service. Die Oberfläche hat ein helles und ein dunkles Design.*

## Inhalt

1. [Wo die Einstellungen liegen](#wo-die-einstellungen-liegen)
2. [Die wichtigsten Einstellungen](#die-wichtigsten-einstellungen)
3. [Aktionen (Fehlerbehebung)](#aktionen-fehlerbehebung)
4. [Oberfläche und Design](#benutzeroberfläche)
5. [Fernwartung: Remote Help](#fernwartung-remote-help-oder-quick-assist)
6. [Statussymbol](#statussymbol)
7. [Gerätestatus und Hintergrundprüfung](#gerätestatus)
8. [Reparaturen](#reparaturen)
9. [Geräteprotokolle für den Support](#geräteprotokolle-für-den-support)
10. [Netzwerk-Messungen](#netzwerk-messungen)
11. [Ticket per E-Mail](#ticket-per-e-mail)
12. [Mehrere Organisationen](#multi-org)
13. [Firmen-Wiki](#firmen-wiki)
14. [Copilot Chat](#copilot-chat)
15. [Protokolle und Aufbewahrung](#protokolle-und-aufbewahrung)
16. [Debug-Modus](#debug-mode)
17. [Branding (Firmenlogo und Farben)](#branding)
18. [Sprachen](#sprachen)
19. [Änderungen sicher ausliefern](#änderungen-sicher-ausliefern)

## Wo die Einstellungen liegen

SelfX wird über XML-Dateien im Ordner `SelfX Service\Sources` eingestellt.

- Du änderst die Dateien **im Paket, vor der Installation**.
- Nach der Installation liegen sie in `%ProgramFiles%\SelfXService\Config` (der Code liegt in
  `%ProgramFiles%\SelfXService\App`). Nur Administratoren können sie dort ändern. Der Paketbau
  sortiert jede Datei aus `Sources` nach ihrer Dateiklasse in `App` oder `Config`
  ([Architektur](Architecture.md)); eine Datei ohne Klasse bricht den Bau ab.
- SelfX lädt keine Einstellungen aus dem Netzwerk nach. Neue Einstellungen kommen mit einer
  neuen Paketversion.
- Viele Einstellungen kann auch eine Gruppenrichtlinie oder Intune ohne neues Paket setzen ([Richtlinien](Policies.md)). Eine
  Richtlinie gilt vor den Dateien; die Spalte *Richtlinie* unten zeigt, welche Einstellungen sie setzen kann.

| Datei | Wofür |
|---|---|
| `Tool_Config.xml` | Allgemeine Einstellungen, Kontakte, Branding, Funktionen ein oder aus |
| `Issues_List.xml` | Aktionen für die Fehlerbehebung |
| `Health_Config.xml` | Gerätestatus: Prüfungen, Reparaturen, Hintergrundprüfung |
| `Network_Test_Config.xml` | Verbindungstest und Netzwerk-Messungen (optional, standardmäßig aus) |
| `Ticket_Config.xml` | Zuordnungen der Ticket-Zuordnung (optional) |
| `Languages\<Sprache>.xml` | Alle Texte, je Sprache |
| `Texts\<Sprache>.xml` | Optional: ersetzt einzelne Texte einer mitgelieferten Sprache ([Text-Überschreibungen](#einzelne-texte-ändern-text-überschreibungen)) |

<a id="important-settings"></a>
## Die wichtigsten Einstellungen

Die Datei `Tool_Config.xml` enthält nur Einstellungen, keine Texte. Die Texte stehen in den
Sprachdateien (siehe [Sprachen](#sprachen)).

Die Versionsnummer ist **keine** Einstellung. Sie ist eine Eigenschaft des Codes: Sie ist die eine
Zeile in `SelfX Service\Version.txt`, muss bei jedem Release gleich `$ExpectedVersion` in
`Detection.ps1` sein und wird vom Bau in `SelfX.Code.json` (`ToolVersion`) geschrieben. Ein altes
Element `Tool_Version` in einer `Tool_Config.xml` wird ignoriert. Die Konfiguration hat ihre eigene
Marke: `SelfX.Config.json` enthält `ConfigRevision`, die UTC-Zeit des Paketlaufs. Eine neue Version
ändert keine Einstellungsdatei, und geänderte Einstellungen ändern die Version nicht.

| Einstellung | Standard | Was sie bewirkt | Richtlinie |
|---|---|---|---|
| `Tool_Language` | `Auto` | Standardsprache. `Auto` nimmt die Anzeigesprache von Windows. Du kannst auch `en`, `fr-CH` oder `zh-Hans` schreiben. | ja |
| `Show_Language_Setting` | `True` | Nutzer können die Sprache selbst wählen. `False`: immer `Tool_Language`. | ja |
| `Tool_Name` | SelfX Service | Name in der Titelleiste. | ja |
| `TerminalServer_Health` | `Off` | Nur auf Windows Server (Modus `TerminalServer`, siehe [Terminalserver](#terminalserver-windows-server)): wer den Gerätestatus bekommt. `Off`: niemand. `AdminOnly`: nur Administratoren, die SelfX mit erhöhten Rechten gestartet haben. Jeder andere Wert gilt als `Off`. | nur `Off` |
| `TerminalServer_RemoteHelp` | `Off` | Nur auf Windows Server (Modus `TerminalServer`): Fernhilfe (die Kachel in den Werkzeugen und die Zeile im Hilfe-Fenster). `Off`: beides nicht sichtbar. `On`: beides wie auf Windows 11, wenn `Show_SystemInfo_Intune_Actions` auf `True` steht und Remote Help oder Quick Assist auf dem Server installiert ist. Jeder andere Wert gilt als `Off` und schreibt eine Warnung ins Protokoll. Auf Windows 11 ohne Wirkung. Siehe [Fernwartung](#fernwartung-remote-help-oder-quick-assist). | nur `Off` |
| `Tool_Theme` | `Auto` | Standardfarbe: `Auto` (folgt Windows), `Dark` oder `Light`. | ja |
| `Ui_Accent` | `Pink` | Akzent von SelfX: `Pink` oder `Blue`. Färbt das Fenster, wenn `Brand_Accent_Color` und `Tool_Color` leer sind, und immer das Statussymbol sowie (mit dem mitgelieferten `Brand_Icon`) das Fenstersymbol. Jeder Nutzer kann unter *Einstellungen* *Pink* oder *Blau* wählen (sichtbar mit `Show_Theme_Button`); diese Wahl gewinnt, solange `Show_Theme_Button` `True` ist. Jeder andere oder fehlende Wert gilt als `Pink` (eine Zeile im Log). Der Paketassistent setzt ihn auf der Seite *Branding*. Siehe [Branding](#branding). | ja |
| `Show_Theme_Button` | `True` | Nutzer können das Design und die Farbe (*Pink* oder *Blau*) selbst wählen. `False` blendet beide Auswahlen aus; dann gelten nur `Tool_Theme` und `Ui_Accent`, im Fenster und im Statussymbol, und eine vorher gespeicherte Wahl wird ignoriert (nicht gelöscht). | ja |
| `Disturb_Warning` | `True` | Vor einer Aktion, die Teams oder Office-Programme schließt, die Netzwerkadapter neu startet oder das Gerät neu startet, ergänzt SelfX die Bestätigung um den Hinweis *Du bist anscheinend in einer Besprechung oder Präsentation*, wenn Windows für die eigene Sitzung des Nutzers Präsentationseinstellungen, ein Vollbildprogramm oder die Ruhezeit meldet. Siehe [Hinweis vor störenden Aktionen](#hinweis-vor-störenden-aktionen). `False`: kein Hinweis. | ja |
| `Default_Solution_Mode` | `Simplified` | Startseite der Fehlerbehebung: `Simplified` zeigt die einfachen Lösungen, `Detailed` klappt *Mehr Lösungen anzeigen* beim Start auf. Die Suche findet immer alle Lösungen. | ja |
| `Show_Status_Page` | `True` | Seite *Gerätestatus* anzeigen. `False` nimmt den Gerätestatus auch aus dem Statussymbol: neutrales Symbol, kein Status im Menü, keine Benachrichtigungen über Probleme; ein Doppelklick öffnet die Startseite. | ja |
| `Show_SystemInfo_Tab` | `True` | Seite *Systeminformationen* anzeigen. | ja |
| `Show_Support_Button` | `True` | Hilfe-Schaltfläche (?) mit deinen Kontakten anzeigen. | ja |
| `Show_Support_Phone` | `True` | Telefonnummern im Hilfe-Fenster anzeigen (die allgemeine und die einer Zuordnung). `False` blendet sie aus. | ja |
| `Show_Reboot_Warning` | `True` | Den Hinweis „Starte dein Gerät täglich neu“ in der Leiste des Fensters anzeigen (Text `Reboot_Alert`). | ja |
| `Show_Computer_Name_MainGUI` | — | Computername im Fenster anzeigen. | ja |
| `Show_Computer_Name_title_bar` | `False` | Computername in der Titelleiste anzeigen. | ja |
| `Show_About_Button` | `True` | Schaltfläche *Informationen zu SelfX Service* in den Einstellungen anzeigen. | ja |
| `About_Logo` | `logo.png` | Logo im Info-Dialog. | – |
| `Show_SystemInfo_Intune_Actions` | `True` | Werkzeuge (Intune, Company Portal, Fernwartung, Protokolle) auf der Seite *Systeminformationen* anzeigen. | ja |
| `SystemInfo_Drive_Paths` | `False` | Zeile *Netzlaufwerke* der Seite *Systeminformationen*: `True` zeigt den Netzwerkpfad neben dem Buchstaben, siehe [Netzlaufwerke](#network-drives). | nur `Off` |
| `SystemInfo_Internet_Test_Host`, `SystemInfo_Internet_Test_Port` | `www.msftconnecttest.com`, `80` | Ziel der Prüfung „Internet erreichbar“ auf der Seite *Systeminformationen*. | – |
| `Ticket_Subject_Tag` | `SelfX` | Kennzeichen am Anfang des Betreffs einer Ticket-Mail. Erlaubt sind Buchstaben, Ziffern, `.`, `_`, `-` und höchstens 20 Zeichen, sonst `SelfX`. | ja |
| `Shortcut_Desktop`, `Shortcut_StartMenu` | — | Verknüpfungen, die die Installation für alle Nutzer anlegt. | – |
| `Shortcut_Name` | SelfX Service | Name dieser Verknüpfungen. Ein Update entfernt die Verknüpfung des alten Standardnamens (eine einfache Verknüpfung auf SelfX.exe im Installationsordner); ein Name, den du selbst gesetzt hast, bleibt unberührt. Ein angeheftetes Symbol der alten Verknüpfung muss neu angeheftet werden. | – |
| `Log_Retention_Days` | `90` | Wie lange Protokolle aufbewahrt werden (1 bis 3650 Tage). | ja |
| `EventLog_CallerSid` | `False` | `True`: Das Windows-Ereignisprotokoll SelfX nennt die SID des Nutzers, der eine Aktion als SYSTEM gestartet hat (Ereignisse 4010 bis 4012). Jeder andere Wert: keine SID. Siehe [Protokolle und Aufbewahrung](#protokolle-und-aufbewahrung). | ja |
| `Service_FileCheck` | `Enforce` | `Enforce`: Der Dienst startet nichts, wenn Dateien nicht stimmen. `Audit`: Der Dienst meldet das nur. Siehe [Installationsanleitung](Installation.md#die-dateilisten-selfxcodejson-und-selfxconfigjson). | – |
| `Service_Privileges` | `Restricted` | Begrenzt die Rechte des Dienstes. `Default` nur zur Fehlersuche. Siehe [Installationsanleitung](Installation.md#rechte-des-dienstes). | – |
| `Show_Tray_Icon` | `True` | Statussymbol neben der Uhr anzeigen. Siehe [Statussymbol](#statussymbol). | ja |
| `TerminalServer_Tray` | `Off` | Nur auf Windows Server (Modus `TerminalServer`): `On` startet das Statussymbol in jeder Sitzung, `Off` (Standard) nicht. Auf einem PC ohne Wirkung. Siehe [Statussymbol auf dem Terminalserver](#terminal-server-tray). | – |
| `Ticket_Enabled` | `False` | Ticket per E-Mail einschalten. Siehe [Ticket per E-Mail](#ticket-per-e-mail). | ja |
| `Copilot_Enabled` | `False` | Copilot Chat einschalten. Siehe [Copilot Chat](#copilot-chat). | ja |
| `Wiki_Enabled` | `False` | Schaltfläche für das Firmen-Wiki einschalten. Siehe [Firmen-Wiki](#firmen-wiki). | ja |
| `DeviceLogs_Days` | `7` | Wie viele Tage Ereignisse in den Geräteprotokollen stehen (1 bis 60). | ja |

**Support-Kontakte** (im Hilfe-Dialog):

| Einstellung | Beispiel | Richtlinie |
|---|---|---|
| `Support_Hours` | `Mo.–Fr. 08:00–17:00` | ja |
| `Support_Phone_number` | `+49 000 0000` | ja |
| `Support_Mail` | `it-support@ihre-firma.example` | ja |
| `TerminalServer_Support_Mail` | `ts-support@ihre-firma.example`. Nur auf Windows Server: ersetzt `Support_Mail` und `Ticket_Mail` (siehe [Terminalserver](#terminalserver-windows-server)). | ja |
| `Support_Agent` | `P_11111111-2222-3333-4444-555555555555.66666666-7777-8888-9999-000000000000`. Agent-ID des [Support-Agenten](#support-agent). Leer oder `Off` = aus (Standard). Nie auf Windows Server. | nur `Off` |
| `Support_Website` | `https://support.ihre-firma.example` (nur `https://`) | ja |
| `Provider_Name` | `Contoso IT`. Optionaler Herausgeber, im Hilfe- und Info-Fenster als *Bereitgestellt von …*. Höchstens 60 Zeichen, keine Steuerzeichen. Leer = nicht angezeigt. | ja |
| `Provider_Url` | `https://it.contoso.example`. Optionale Webseite des Herausgebers (Schaltfläche neben *Bereitgestellt von*). Nur `https://`; alles andere wird ignoriert. Braucht `Provider_Name`. | ja |

Bei ausgeschaltetem Ticket ist `Support_Mail` auch der Empfänger der E-Mail mit den Geräteprotokollen. Trage
**ein Funktionspostfach** ein, kein persönliches. Bei eingeschaltetem Ticket gehen die Geräteprotokolle an
dieselbe Adresse wie das Ticket: an die Adresse der passenden Zuordnung, sonst an `Ticket_Mail` (siehe
[Hilfe-Fenster](#hilfe-fenster)).

<a id="help-window"></a>
### Hilfe-Fenster

*Hilfe und Support* unten in der Navigation öffnet das Hilfe-Fenster. Die Zeilen haben eine feste Reihenfolge; ein
leerer Wert wird nicht angezeigt:

1. *Problem melden* mit *Ticket erstellen* (nur mit `Ticket_Enabled`), hervorgehoben. Darunter klein die
   zuständige E-Mail-Adresse. Es ist die Adresse, an die das Ticket geht (siehe unten).
2. Fernhilfe als dezente Zeile: *Der Support kann sich mit deiner Zustimmung auf deinen Bildschirm schalten.* mit
   *Remote Help öffnen* bzw. *Remotehilfe (Quick Assist) öffnen*. Nur wenn die Kachel *Remote Help* bzw. *Remotehilfe (Quick Assist)* sichtbar ist (siehe
   [Fernwartung](#fernwartung-remote-help-oder-quick-assist)).
3. *Copilot Chat fragen* (nur mit `Copilot_Enabled`, nie auf einem Terminalserver).
4. Unter *Weitere Wege zum Support* als dezente Zeilen: Servicezeiten und Telefon.
5. E-Mail (nur ohne Ticket; mit Ticket steht die Adresse unter der Ticket-Zeile).
6. [Support-Agent](#support-agent) (nur mit gültiger Agent-ID, nie auf einem Terminalserver) und Webseite.

Mit Ticket beginnt das Fenster mit *Am schnellsten hilft dir ein Ticket. Ich bereite es für dich vor.*

**Adresse der eigenen Organisation (Windows 11, nur mit `Ticket_Enabled`).** SelfX nutzt dieselbe Zuordnung
wie beim Ticket: zuerst die für das Gerät in der Registry gesetzte Adresse (`TicketMail` in
`HKLM\SOFTWARE\SelfX\Support`), dann die Zuordnungen aus `Ticket_Config.xml` (Group Tag oder OU, optional mit
Kategorie). Findet sie eine, zeigt das Hilfe-Fenster diese Adresse und `Phone` und `Hours` der Zuordnung. Eine von
Hand in der Registry gesetzte Adresse hat kein Telefon und keine Zeiten. Ein leeres `Phone` oder `Hours` wird nicht
angezeigt; die globalen `Support_Phone_number` und `Support_Hours` treten dann
nicht an ihre Stelle. `Support_Mail` steht dann nur noch klein unter *Probleme mit SelfX selbst* (nicht, wenn
es dieselbe Adresse ist). Die E-Mail mit den Geräteprotokollen geht an die Adresse der Zuordnung. Hilfe-Fenster und
Ticket nennen immer dieselbe Adresse; eine Funktion bestimmt sie in dieser Reihenfolge: die für das Gerät in der
Registry gesetzte Adresse, die passende Zuordnung, `Ticket_Mail` (leer = `Support_Mail`). Passt keine Regel (oder
ist das Gerät ein Terminalserver), zeigt das Hilfe-Fenster `Ticket_Mail` mit den globalen Angaben zu Telefon und
Zeiten (auf einem Terminalserver `TerminalServer_Support_Mail`) und keine zweite Adresse. Nur bei ausgeschaltetem
Ticket zeigt das Hilfe-Fenster `Support_Mail`. Die E-Mail mit den Geräteprotokollen geht immer an die Adresse,
die das Hilfe-Fenster zeigt. SelfX bestimmt die Adresse jedes Mal neu, wenn sich Hilfe-Fenster, Ticket oder die
E-Mail mit den Geräteprotokollen öffnen. Ein Group Tag oder eine Adresse, die Intune später setzt, gilt so ohne
Neustart von SelfX. Lassen sich die Werte des Geräts nicht lesen, nutzen alle drei `Ticket_Mail`. Eine Adresse des
Geräts oder einer Zuordnung, die keine einzelne Adresse ist, wird nie genutzt; dann gilt `Ticket_Mail`. Genutzt
werden nur Werte aus der Konfiguration und aus HKLM, nichts, was der Nutzer eingibt.

**Herausgeber.** Mit `Provider_Name` zeigen das Hilfe- und das Info-Fenster *Bereitgestellt von Contoso IT*.
Der Name erscheint nur als Text. Mit einer gültigen `Provider_Url` öffnet eine Schaltfläche die Webseite im
Browser des Nutzers.

<a id="support-agent"></a>
### Support-Agent

Das Hilfe-Fenster kann einen Support-Agenten öffnen: einen automatischen Assistenten, den du in Microsoft 365 Copilot einrichtest.
Standard ist aus.

1. Der Nutzer klickt auf *Agent öffnen*. SelfX öffnet den Agenten.
2. Der Agent nimmt das Anliegen auf und gibt es an deine Admingruppe weiter.
3. Ein Admin meldet sich beim Nutzer.

SelfX öffnet nur den Agenten. Es sendet keinen Text und keine Gerätedaten und kopiert nichts in die Zwischenablage. Was der Agent
fragt und wohin er ein Anliegen weitergibt, richtest du im Agenten ein.

**So richtest du ihn ein:**

1. Veröffentliche den Agenten und gib ihn für deine Nutzer frei. SelfX kann das nicht prüfen. Hat ein Nutzer keinen Zugriff, sagt das
   die Seite im Browser.
2. Öffne den Agenten im Browser. Die Agent-ID ist der Teil der Adresse nach `/chat/agent/`
   ([Microsoft Learn](https://learn.microsoft.com/microsoft-365/copilot/extensibility/work-iq/a2a/quickstart#agent-discovery)).
3. Trage die ID unverändert im Paket-Assistenten ein (*Support-Agent (Agent-ID)*) oder in `Support_Agent` der `Tool_Config.xml`.
4. Öffne die Adresse als normaler Nutzer und prüfe, ob sich der Agent öffnet.

Den Link baut SelfX selbst: `https://m365.cloud.microsoft/chat/agent/<Agent-ID>`. Eine Agent-ID besteht aus einem Buchstaben, `_`, einem
Wert, einem Punkt und einem zweiten Wert. Jeder Wert hat 1 bis 64 Buchstaben (A bis Z), Ziffern oder Bindestriche. Bei jedem anderen
Wert gibt es keine Zeile, und im Nutzerlog steht eine Warnung. Klick und Fehlstart stehen im Nutzerlog, ohne die ID und den Link.

- **Richtlinie:** Sie kann den Agenten nur ausschalten (*Kein Support-Agent*, `Support_Agent` = `Off`). Die Agent-ID kommt nur aus dem
  Paket.
- **Terminalserver:** Der Agent wird nie angeboten, auch nicht für Administratoren.
- **Copilot Chat:** `Copilot_Enabled` hat keine Wirkung auf den Agenten. Dort geht es um den Text, den SelfX für Copilot Chat vorbereitet.
- **Frühere Versionen:** `Support_Teams` ist keine Einstellung mehr. Ein Wert in einer alten Datei wird ignoriert, mit einer Warnung je
  Start im Nutzerlog.

## Aktionen (Fehlerbehebung)

In `Issues_List.xml` steht jede Aktion, die Nutzer auf der Seite *Fehlerbehebung* sehen. Jede
Aktion hat eine eindeutige `Id`. Die Übersetzungen werden über diese `Id` zugeordnet.

| Element | Bedeutung |
|---|---|
| `Id` (Attribut) | Eindeutiger Name, zum Beispiel `D_Teams_SoundCuts`. |
| `Name`, `Explanation`, `Alerte_MSG` | Titel, Erklärung und Bestätigungstext. Der Basistext ist Englisch. |
| `Plain` | Pflicht. Kennung einer Textgruppe der Sprachdatei (`Catalog/Plain/Group`) mit kurzen Texten in einfacher Sprache: was passiert, warum es hilft, was unverändert bleibt, was verloren gehen kann, wie lange es dauert, Fortschritt, Erfolg und Misserfolg. Eine Gruppe je Skript, alle Einträge eines Skripts teilen sie. Der Text wird nur angezeigt. |
| `Category` | Kategorie, zum Beispiel `Teams`, `Outlook`, `Intune`, `Device`. Der Anzeigename kommt aus der Sprachdatei. |
| `Context` | `User`: Das Skript läuft als angemeldeter Nutzer. `System`: Der Dienst führt es als SYSTEM aus. `Link`: Es öffnet nur eine Internetadresse aus `Tool_Config.xml`. `Settings`: Es öffnet nur eine Seite der Einstellungen-App, siehe [Seiten der Einstellungen-App](#settings-pages). Fehlt das Element, gilt `User`. |
| `Script` | Name des Skripts in `Scripts_to_run`. Bei `Link` und `Settings` nicht verwendet. |
| `Settings` | Nur bei `Settings`: Name einer Seite der festen Liste, zum Beispiel `bluetooth`. |
| `Link` | Nur bei `Link`: Name der Einstellung (`Link_<Name>`) in `Tool_Config.xml`. |
| `TimeoutSeconds` | Nur bei `System`: Zeitlimit von 1 bis 7200 Sekunden, Standard 900. |
| `OtherSessions` | Nur bei `System`: `Block` verhindert die Aktion für normale Nutzer, solange ein anderer Nutzer angemeldet ist. Eine aktive und eine getrennte Sitzung zählen beide (beim schnellen Benutzerwechsel ist die Sitzung des anderen Nutzers getrennt, seine Programme laufen weiter). Administratoren sind nicht betroffen. |
| `TerminalServer` | Pflicht. `Show`: Die Aktion betrifft nur die eigene Sitzung oder das eigene Profil und wird auf einem Terminalserver (Windows Server) angeboten. `Hide`: Sie betrifft das ganze Gerät oder alle Nutzer und wird dort ausgeblendet. Verwende bei allen Einträgen desselben Skripts denselben Wert. |
| `Disruptive` | Optional. `True` kennzeichnet eine Aktion, die ein Programm schließt, die Netzwerkadapter neu startet oder das Gerät neu startet und damit eine Besprechung beenden kann. Gültig ist nur der Wert `True`. Bei allen Einträgen eines Skripts derselbe Wert (`Test-Catalog.ps1` prüft das). Siehe [Hinweis vor störenden Aktionen](#hinweis-vor-störenden-aktionen). |
| `Environment` | Optional. `TerminalServer`: Der Eintrag wird nur auf einem Terminalserver (Windows Server) angeboten, nie auf einem PC. Nur bei `User`-Aktionen mit `TerminalServer` = `Show`. Ohne das Element wird der Eintrag in beiden Modi angeboten. Jeder andere Wert wird nie angeboten. |
| `Part_Of` | Optional, nur in `Detailed_Solution`. `Id` des Eintrags in `Quick_Solution`, der dasselbe Skript startet, zum Beispiel `Q_Teams` bei `D_Teams_Camera`. Die Liste zeigt nur diesen Haupteintrag; die Suche findet den anderen weiter über Name und Suchwörter und nennt ihn dort unter *Auch für*. Beide Einträge brauchen dasselbe Skript und dieselben Regeln (`Context`, `TerminalServer`, `Disruptive` und so weiter; `Test-Catalog.ps1` prüft das). Die `Id` bleibt gültig, auch in der Richtlinie `BlockedActions`. Soll ein Eintrag wieder eine eigene Zeile bekommen, entferne das Element (`Test-Catalog.ps1` gibt dann einen Hinweis aus). Von diesem Eintrag zeigt das Fenster nur den `Name`; eine eigene `Explanation` oder `Alerte_MSG` gehört an den Eintrag in `Quick_Solution`. |
| `Post_Action` | `MailReport` (nur bei `System`) öffnet nach einem erfolgreichen Lauf eine E-Mail an den Support mit dem Bericht; ihr Betreff beginnt mit `[SelfX]` (zum Beispiel `[SelfX] Geräteprotokolle von <Gerät>`). `MailSessionReport` (nur bei `User` mit `Environment` = `TerminalServer`) tut das mit dem Sitzungsbericht des eigenen Kontos, siehe [Terminalserver](#terminalserver-windows-server). |

Beispiel:

```xml
<Action Id="D_Intune_RestartService">
    <Name>Restart Intune service</Name>
    <Buttons>Ok_Cancel</Buttons>
    <Explanation>You want to force a synchronization between your device and Intune.</Explanation>
    <Script>SelfX_Intune_RestartService.ps1</Script>
    <Context>System</Context>
    <TimeoutSeconds>300</TimeoutSeconds>
    <Category>Intune</Category>
    <Alerte_MSG>The Intune Management Extension service will be restarted.

Do you want to continue?</Alerte_MSG>
</Action>
```

**Sicherheitsregeln für Aktionen mit `System`:**

- `Script` ist nur ein Dateiname (Buchstaben, Ziffern, `_`, `-`, `.`), endet auf `.ps1` und liegt
  in `Scripts_to_run`. Alles andere weist der Dienst ab.
- Nutzer können dem Dienst keine Pfade, Argumente oder Code übergeben.
- Jeder angemeldete Nutzer kann jede `System`-Aktion starten. Nimm deshalb nur Aktionen
  auf, die für jeden Nutzer sicher sind.
- Das Skript läuft ohne Profil, ohne Desktop und ohne Eingabeaufforderung. Exitcode `0`
  bedeutet Erfolg. Ausgaben werden protokolliert.
- Der Dienst übergibt die Kennung des anfragenden Nutzers in `SELFX_CALLER_SID`. Nutze sie
  nur, um einem Nutzer ein Ergebnis zu schicken, nie um über eine Erlaubnis zu entscheiden.
- Der Dienst übergibt die Vorgangsnummer des Starts in `SELFX_RUN_ID`; `Write-SelfXLog` schreibt sie von selbst in
  jede Zeile des Skriptlogs. Andere `SELFX_*`-Variablen aus der Umgebung des Dienstes erreichen das Skript nicht.

**Neue Aktion anlegen:** Gib ihr eine neue `Id` und ergänze die Texte in den
Sprachdateien. Ohne Übersetzung erscheint der englische Text. Stufe sie mit `TerminalServer`
ein; ohne diese Angabe schlägt `Test-Catalog.ps1` fehl.

<a id="terminal-server"></a>
### Terminalserver (Windows Server)

Ein Paket funktioniert auf PCs und auf Terminalservern. SelfX übernimmt den Modus von Windows; es gibt
keine Einstellung dafür, und niemand auf dem Gerät kann ihn ändern:

- Windows 11 (Modus `Client`): ein PC oder Notebook einer Person. Alle Aktionen werden angezeigt.
- Windows Server 2022 oder 2025 mit Desktopdarstellung (Modus `TerminalServer`): ein Terminalserver,
  an dem mehrere Personen gleichzeitig arbeiten. Angezeigt werden nur Aktionen und Reparaturen mit
  `TerminalServer` = `Show`. Sie betreffen nur die eigene Sitzung oder das eigene Profil. Aktionen mit
  `Hide` betreffen den ganzen Server oder alle Nutzer, zum Beispiel ein Neustart, Windows-Updates oder
  die Netzwerkadapter.

Windows Enterprise multi-session, Server Core und Domänencontroller werden nicht unterstützt:
`Install.ps1` bricht dort ab, bevor es etwas ändert. Kann der Produkttyp von Windows nicht gelesen
werden, arbeitet SelfX wie auf einem Terminalserver. Ein Element `Environment_Mode` aus einem früheren
Build in `Tool_Config.xml` wird ignoriert (der Dienst schreibt einen Hinweis in sein Protokoll). Intune
kann auf Windows Server keine Apps installieren; siehe
[Installation, Windows Server](Installation.md#windows-server-terminalserver).

Auf einem Terminalserver lehnt auch der Dienst jede `System`-Aktion und jede Reparatur ab, die nicht als
`Show` eingestuft ist, auch für Administratoren (Ereignis 4008). Das Ausblenden im Fenster reicht nicht,
weil das Fenster keine Sicherheitsgrenze ist. Eine Aktion ohne Einstufung gilt als `Hide`.

**Protokolle der eigenen Sitzung.** Die Systemaktion *Protokolle deines Geräts sammeln und per E-Mail an den Support senden*
(`SelfX_Device_CollectLogs.ps1`) bleibt auf einem Terminalserver `Hide` und der Dienst lehnt sie ab. Stattdessen wird
dort die Nutzeraktion *Protokolle deiner Sitzung sammeln und per E-Mail an den Support senden* (`SelfX_Device_CollectSessionLogs.ps1`,
`Context` = `User`, `Environment` = `TerminalServer`) angeboten; auf einem PC wird sie nie gezeigt. Sie läuft mit den
Rechten des Nutzers, ruft den Dienst nicht auf und baut ein Paket (`SessionLogs-<Gerät>-<Zeit>.zip`) nur aus Daten des
eigenen Kontos und der eigenen Sitzung: die eigenen SelfX-Protokolle (auf dem Terminalserver der Ordner `%LOCALAPPDATA%\SelfX\Logs` des Nutzers;
`ProgramData\SelfXService\Logs\Users\<SID>` wird nur gelesen, wenn dieser Ordner kein Protokoll hat; alle eigenen Protokolle der letzten
`DeviceLogs_Days` Tage; siehe [Ort des Nutzerprotokolls](#terminal-server-log-place)), die
Systeminformationen der Sitzung (ohne die Zeilen der Klasse Server, auch für einen Administrator), der Name des Servers
(in `Overview.txt` und im Dateinamen), der Windows-Build, die Sitzungs-ID, die SelfX-Version und der Modus. Sie liest
keine Protokolle der Maschine, keine Ereignisprotokolle, keine Lauf-Protokolle und nichts von einem anderen Konto. Jedes
Protokoll wird einmal geöffnet und sein Eigentümer an der geöffneten Datei geprüft; ein Protokoll, das sich nach der
Auswahl geändert hat, bleibt mit einem Hinweis draußen. Der Datenschutz-Filter läuft über jede Zeile, die neuesten
Protokolle zuerst; der Name des Servers bleibt, und der Filter hat die
[Grenzen, die bei den Geräteprotokollen beschrieben sind](#privacy-filter-limits). Grenzen: 1 MB je Protokoll (das Ende
der Datei), 10 MB insgesamt, die 40 neuesten Dateien und die 30 Sekunden des Filters für das ganze Paket. Auf einem Test-PC waren die 30 Sekunden nach etwa 1 MB Protokolltext erreicht (PowerShell 7 und Windows PowerShell 5.1, 40 Protokolle mit 10 MB): Die neuesten drei oder vier Protokolle kamen vollständig, die älteren gekürzt. Ein
Protokoll, das die Zeitgrenze kürzt, endet mit einer festen Zeile; `Notes.txt` im Paket sagt, welche Grenze erreicht
wurde. Das Paket wird wie die anderen Berichte in `Downloads\<Report_Folder_Name>` des Nutzers gespeichert (mit
`DeviceLogs_Compress` = `False` als `.txt`); eigene Berichte, die älter als 14 Tage sind, werden dort gelöscht.
SelfX öffnet die E-Mail an den Support; es wird nichts automatisch gesendet. Das Ticket trägt das Paket nicht; der
Nutzer hängt die Datei an die E-Mail des Berichts.
Mit eingeschaltetem Ticket (`Ticket_Enabled`) geht diese E-Mail den Weg eines Tickets: an die Ticket-Adresse des Geräts
(`Ticket_Mail` oder die Adresse seiner [Zuordnung](#ticket-per-e-mail)) mit ihrem Cc, mit dem Betreff eines Tickets
(`[<Ticket_Tag> Sitzungsprotokolle] <Server>`) und den festen Feldern eines Tickets (Zeit, Server, Zuordnung, Windows-Build,
SelfX-Version) über dem Text. Sie trägt keinen freien Text und keine Geräteinformationen; das Paket enthält die gefilterten Daten
der Sitzung. Mit ausgeschaltetem Ticket geht sie an `Support_Mail` mit ihrem eigenen Betreff, der mit `[SelfX]` beginnt (zum Beispiel `[SelfX] Sitzungsprotokolle von <Server>`).

Die Prüfung anderer angemeldeter Sitzungen (`OtherSessions`, aktiv oder getrennt) gilt in beiden Modi gleich.

<a id="terminal-server-tray"></a>
**Statussymbol auf dem Terminalserver (`TerminalServer_Tray`).** Das Statussymbol ist auf Windows Server standardmäßig **aus**:
Der Installer setzt keinen Run-Eintrag `SelfXTray`, das Fenster bietet die Einstellung nicht an und startet das Symbol nicht, und
`SelfX_Tray.ps1` beendet sich sofort, wenn jemand es von Hand startet. Grund: Das Symbol ist ein weiterer Prozess in jeder Sitzung. Mit
`TerminalServer_Tray` = `On` in `Tool_Config.xml` (und `Show_Tray_Icon` = `True`) verhält es sich wie unter Windows 11: Der Run-Eintrag startet
`SelfX.exe /tray` bei der Anmeldung, der Hinweis nach einem Update bleibt. `Off`, ein leerer Wert, ein fehlendes Element oder jeder
andere Text (`Yes`, `1`) zählt als `Off`; `On` wird ohne Beachtung der Groß- und Kleinschreibung gelesen. `Install.ps1` setzt die Einstellung um:
Nach einer Änderung das Paket neu installieren; ein reines Konfigurationspaket (`-ConfigOnly`), das sie ändert, bricht mit einem Fehler ab und ändert nichts. Lässt sich der Modus nicht aus Windows lesen,
arbeitet SelfX wie auf einem Terminalserver, das Symbol bleibt also aus. Auf einem PC (Modus `Client`) ändert sich nichts. Nach einem
Update von einer früheren Version wird der Run-Eintrag eines Terminalservers entfernt, außer `TerminalServer_Tray` = `On`. Ein Update beendet
laufende Symbole in allen Sitzungen; auf einem Terminalserver ohne `TerminalServer_Tray` = `On` starten sie nicht wieder. Der Paket-Assistent
fragt die Einstellung in einem Paket für Windows Server ab (*Statussymbol auf dem Terminalserver*, `Off` oder `On`); `Tool_Config.xml` nicht in
einem fertigen Paketordner ändern, denn `Install.ps1` bricht bei jeder Datei ab, die von der Dateiliste abweicht.
Die Speicherwerte oben (45 MB je Nutzer) stammen vom Entwicklungs-PC. Werte von einem Sitzungshost mit mehreren Nutzern wurden nicht gemessen:
nicht auf einem Sitzungshost getestet.

<a id="terminal-server-log-place"></a>
**Ort des Nutzerprotokolls.** Fenster, Statussymbol und Aktionen des Nutzers schreiben ihr Protokoll in einen Ordner des Nutzers. Welcher, hängt vom Modus ab:

| Modus | Erster Ort | Rückfall |
|---|---|---|
| `Client` (PC) | `%ProgramData%\SelfXService\Logs\Users\<SID>` | `%LOCALAPPDATA%\SelfX\Logs` |
| `TerminalServer` | `%LOCALAPPDATA%\SelfX\Logs` | `%ProgramData%\SelfXService\Logs\Users\<SID>` |

Auf dem Terminalserver liegt das Protokoll im Profil, eine Profillösung nimmt es also mit (siehe unten). Eine Funktion legt die Reihenfolge fest
(`Get-SelfXUserLogOrder`); der Schreiber, der Bericht der Sitzungsprotokolle und der Bericht der Geräteprotokolle nutzen sie. Ein Bericht liest den
zweiten Ort nur, wenn der erste im Zeitraum kein Protokoll hat. SelfX nutzt `%LOCALAPPDATA%\SelfX\Logs` nur, wenn es ein echter Ordner ist (ein
Junction oder symbolischer Link an der Stelle von `SelfX` oder `Logs` wird abgelehnt) und dem Nutzer, den Administratoren oder SYSTEM gehört; die Rechte des Profils
halten andere Nutzer fern. Sonst gilt der andere Ort, und ist keiner brauchbar, wird nicht protokolliert. Der Dienst und jedes Skript
als SYSTEM lesen, schreiben und löschen dort nie: `Install.ps1`, `Uninstall.ps1` und `SelfXService.exe` fassen `%LOCALAPPDATA%`
eines Nutzers nicht an (`Uninstall.ps1` lässt den Ordner stehen, wie bisher). Beim Start von SelfX löscht der Nutzer alte Dateien (`Log_Retention_Days`) im genutzten
Ordner und auch am anderen Ort der Tabelle, zum Beispiel Protokolle, die eine frühere Version vor einem Update auf einem Terminalserver nach `Logs\Users\<SID>`
geschrieben hat. Der andere Ort wird nur aufgeräumt, wenn es ihn gibt und er dieselben Prüfungen wie beim Schreiben besteht; SelfX legt dort nichts an und folgt
keinem Link. `Uninstall.ps1 -RemoveLogs` löscht `Logs\Users` wie bisher.

<a id="terminal-server-published"></a>
**Veröffentlichte Anwendungen (SelfX.exe als Anwendung).** Nicht auf einem Sitzungshost getestet, daher ist hier nichts in einer Citrix- oder
RDS-Sitzung bestätigt. Aus dem Code: den installierten Starter `%ProgramFiles%\SelfXService\App\SelfX.exe` ohne Parameter veröffentlichen; er startet das Fenster
(`/tray` ist das Statussymbol). SelfX auf jedem Sitzungshost installieren, der die Anwendung anbietet, mit `Install.ps1` (Dateiprüfung und Dienst brauchen
die Installation). Mit dem Standard `TerminalServer_Tray` = `Off` zeigt eine veröffentlichte Anwendung nur das Fenster und kein Statussymbol. Vor dem
Ausrollen auf einem Testhost prüfen: ob das Fenster aufgeht, ob Systemaktionen über den Dienst laufen, wohin das Protokoll geht
(`%LOCALAPPDATA%\SelfX\Logs` des Nutzers) und was die Profillösung damit macht.

<a id="terminal-server-profiles"></a>
**Profillösungen (Citrix Profile Management, FSLogix).** SelfX synchronisiert selbst nichts. Der Protokollordner
`AppData\Local\SelfX\Logs` und der Berichtsordner `Downloads\<Report_Folder_Name>` (zum Beispiel `SelfX-Berichte`) liegen im Profil.
Was die Hersteller dokumentieren (geprüft am 04.12.2026, Quellen unten):

- *Citrix Profile Management, dateibasiertes Profil.* Standardmäßig werden alle Ordner des Profils synchronisiert, und die Standard-Ausschlussliste
  enthält `AppData\Local\SelfX` nicht (sie schließt einzelne Ordner unter `AppData\Local` aus, zum Beispiel `Packages` und `Microsoft\Outlook`, sowie `AppData\LocalLow`).
  Dann ist nichts nötig. Citrix schreibt, dass die Einstellungen der Gruppenrichtlinienvorlagen (`.admx`) diese Standardwerte nicht mitbringen; man trägt sie selbst ein oder schaltet die Richtlinie *Enable Default Exclusion List - directories* ein, die die Standardliste der Ordner ohne Handeintrag setzt.
  Schließt eure Richtlinie `AppData\Local` oder `AppData\Local\SelfX` aus, bleiben die Protokolle auf dem Host und gehen verloren, wenn ein nicht dauerhafter Host zurückgesetzt wird. Dann
  den Pfad `AppData\Local\SelfX\Logs` in die Einschlussliste *Directories to synchronize* eintragen (Richtlinienbereich *File system > Synchronization*; Pfade relativ zum Profil;
  Citrix beschreibt sie als Weg, Unterordner eines ausgeschlossenen Ordners wieder einzuschließen). Citrix dokumentiert die Standardlisten nur für die dateibasierte Lösung; für die
  containerbasierte Lösung von Citrix die eigenen Seiten lesen und die Ausschlussrichtlinien eures Aufbaus prüfen.
- *FSLogix-Profilcontainer.* Der Container enthält nahezu alle Dateien und Ordner des Profils; die Pfade, die FSLogix umleitet oder bei der Abmeldung löscht, nennt Microsoft, und
  `AppData\Local\SelfX` gehört nicht dazu. Der Container nimmt den Protokollordner also ohne Einstellung mit. Den Ordner nicht in `redirections.xml` ausschließen. Dieselbe Seite sagt,
  dass der Container bekannte Ordner auslassen kann: Der Wert 8 von `ExcludeCommonFolders` schließt den Ordner *Downloads* aus, dann bleibt auch `Downloads\SelfX-Berichte` nicht erhalten.
- *Berichte.* Der Ordner `Downloads\<Report_Folder_Name>` ist ein normaler Ordner des Profils; eine Ordnerumleitung oder ein Ausschluss von *Downloads* in der Profillösung verlegt oder verwirft ihn.
  Berichte sind zum sofortigen Versand gedacht, und SelfX löscht dort eigene Berichte, die älter als 14 Tage sind.

Quellen: Citrix, *Default inclusions and exclusions* und *Include and exclude items* (Profile Management, docs.citrix.com/en-us/profile-management/current-release/configure/include-and-exclude-items);
Citrix, *Synchronization policy settings* und *Exclusions policy settings* (docs.citrix.com, Citrix Virtual Apps and Desktops, Richtlinienreferenz von Profile Management); Microsoft Learn, *Types of containers* (learn.microsoft.com/fslogix/concepts-container-types)
und *Custom profile redirections.xml* (learn.microsoft.com/fslogix/concepts-redirections-xml). Nicht auf einem Sitzungshost getestet: siehe die manuelle Testanleitung im Pull Request.

**Support-Adresse auf einem Terminalserver.** `TerminalServer_Support_Mail` in `Tool_Config.xml` ist
eine feste E-Mail-Adresse des Teams, das den Terminalserver betreut. Auf Windows Server ist sie die
Support-E-Mail, der Empfänger des Tickets und die Adresse im Hilfe-Fenster. Die Ticket-Zuordnung
(`Ticket_Config.xml` und die für ein Gerät in der Registry gesetzte Adresse) wird dort nicht genutzt:
Zuordnungen, Group Tags und Kategorien beschreiben das Gerät einer Person. Der Computername des
Servers bleibt im Ticket. Ist `TerminalServer_Support_Mail` leer oder keine einzelne Adresse, gelten
`Support_Mail` und `Ticket_Mail`, weiterhin ohne Zuordnung, und SelfX schreibt eine Warnung in sein
Protokoll. Der Paket-Assistent fragt bei einem Paket für Windows Server nach der Adresse; auf Windows 11
wird die Einstellung ignoriert. Copilot Chat und der [Support-Agent](#support-agent) werden auf einem Terminalserver nicht angeboten (siehe
[Copilot Chat](#copilot-chat)).

**Fernhilfe auf einem Terminalserver.** Die Kachel *Remote Help* bzw. *Remotehilfe (Quick Assist)* in den Werkzeugen und
die Fernhilfe-Zeile im Hilfe-Fenster sind auf Windows Server ausgeblendet, solange `TerminalServer_RemoteHelp` auf `Off`
steht (Standard, auch wenn der Wert fehlt oder ungültig ist). Geändertes Verhalten: Bisher erschien die Kachel auf Windows
Server zusammen mit den Werkzeugen; nach dem Update ist sie dort ausgeblendet, bis `TerminalServer_RemoteHelp` auf `On` steht
(ein vorhandenes `Tool_Config.xml` ohne den Wert zählt als `Off`). Mit `On` erscheinen sie wie auf einem PC, mit denselben
Regeln (siehe
[Fernwartung](#fernwartung-remote-help-oder-quick-assist)). Ist weder Remote Help noch Quick Assist auf dem Server
installiert, bleibt `On` ohne Wirkung: Es erscheint nichts, der Nutzer bekommt keine Meldung, und SelfX schreibt eine
Zeile in sein Protokoll. Microsoft Learn nennt weder Windows Server noch Remotedesktopdienste- oder Citrix-Sitzungen als
unterstützte Plattform für Remote Help oder Quick Assist (Stand 30.11.2026). Die Store-App Quick Assist braucht die
Microsoft Edge WebView2-Laufzeit: In Windows 11 ist sie eingebaut, auf Windows Server kann sie fehlen und muss dann
installiert werden (Microsoft Learn, *Use Quick Assist to help users* und die WebView2-Doku). Teste es zuerst auf einem
Sitzungshost.

**Gerätestatus und Systeminformationen auf einem Terminalserver.** Der Gerätestatus beschreibt den
Server, nicht den Arbeitsplatz des Nutzers. `TerminalServer_Health` legt fest, wer ihn bekommt:

- `Off` (Standard): keine Hintergrundprüfungen, keine Seite *Gerätestatus* und kein Status im
  Statussymbol. Der Dienst beantwortet `HEALTH` und `STATUS` für jeden Aufrufer mit
  `UNAVAILABLE TerminalServer`.
- `AdminOnly`: Die Prüfungen laufen wie auf einem PC, den Status bekommen aber nur Administratoren, die
  SelfX mit erhöhten Rechten gestartet haben. Der Dienst prüft das selbst.

Speicher: Das Statussymbol läuft in jeder Nutzersitzung. Es lädt WPF zum Zeichnen; gemessen auf dem
Entwicklungs-PC braucht es rund 45 MB mehr privaten Speicher je angemeldetem Nutzer (37 MB nur mit WinForms,
82 MB mit WPF und gezeichnetem Symbol). Mit `Show_Tray_Icon` = `False` startet kein Statussymbol. Auf dem Terminalserver startet es auch standardmäßig nicht: siehe den nächsten Block.

Normale Nutzer sehen in den *Systeminformationen*, im Ticket und im Text für Copilot nur Zeilen zu ihrem
Konto und ihrer Sitzung: Nutzer, UPN, Zeitzone, Proxy, Netzlaufwerke, Citrix Workspace und den Zeitpunkt
der Erfassung. Zeilen zum Server (Name, Hardware, Windows, Verwaltung, Adressen, Verbindungstest) sehen
nur Administratoren mit erhöhten Rechten. Dazu gehört die Zeile *VLAN-ID* der *Systeminformationen* und
des Tickets; sie erscheint, wenn ein aktiver Adapter ein VLAN-Tag trägt, das Windows selbst setzt. Ein VLAN,
das der Switch-Port, 802.1X oder ein WLAN zuweist, ist auf dem PC nicht sichtbar und ergibt keine Zeile. Der
Text für Copilot enthält nie eine VLAN-ID. Normale Nutzer sehen nur die Buchstaben ihrer Netzlaufwerke; die
Netzwerkpfade und die Prüfung der Dateiserver ([Netzlaufwerke](#network-drives)) sehen nur Administratoren mit
erhöhten Rechten. LAN, WLAN, Mobilfunk und VPN werden auf einem Terminalserver
nicht angezeigt. SelfX liest diese Werte mit den Rechten des Nutzers; das Ausblenden hält die Ansicht
übersichtlich und ist keine Sicherheitsgrenze.

Einstufung der mitgelieferten Aktionen:

| Aktion (Skript) | Betrifft | `TerminalServer` |
|---|---|---|
| Teams, Word, Excel, Outlook, OneDrive (Neustart, Cache, Zurücksetzen, Add-in, AutoVervollständigen) | eigene Sitzung und eigenes Profil | `Show` |
| Cache von Edge, Chrome und Firefox | Browser der eigenen Sitzung | `Show` |
| Gerät langsam, Fenster zurückholen, Citrix Workspace neu starten | eigene Sitzung | `Show` |
| Office-Lizenz zurücksetzen | eigenes Profil (vorher auf deinem Sitzungshost testen) | `Show` |
| Gruppenrichtlinien aktualisieren (`SelfX_Device_GpUpdate.ps1`) | nur die Richtlinien des angemeldeten Nutzers: Auf Windows Server startet das Skript `gpupdate.exe /target:user /force`, nie den Computer-Teil; auf Windows 11 `gpupdate.exe /force` | `Show` |
| Kennwort zurücksetzen, Sicherheitsinformationen (Links) | Browser des Nutzers | `Show` |
| Protokolle deiner Sitzung sammeln und per E-Mail an den Support senden (`SelfX_Device_CollectSessionLogs.ps1`) | eigenes Konto und eigene Sitzung, nur auf einem Terminalserver | `Show` |
| Tastatur schreibt falsche Zeichen (`SelfX_Keyboard_ResetLayout.ps1`) | Sprachliste und Standard-Eingabemethode des eigenen Profils, siehe [Tastaturlayout](#tastaturlayout) | `Show` |
| Kein Ton (`SelfX_Audio_Restore.ps1`) | umgeleiteter Ton einer Remotesitzung, nicht getestet | `Hide` |
| Ständige Nachfrage nach der Anmeldung (`SelfX_Account_RepairSignIn.ps1`) | Anmeldepaket im eigenen Profil; auf einem Sitzungshost nicht getestet, siehe [Anmeldung](#anmeldung-reparieren) | `Hide` |
| DNS-Cache leeren (`SelfX_Device_ClearCache.ps1`) | DNS-Cache des ganzen Geräts | `Hide` |
| Microsoft Store zurücksetzen (`SelfX_Poste_WSReset.ps1`) | Store gibt es auf Servern nicht | `Hide` |
| Druckerwarteschlange (`SelfX_Printer_ClearQueue.ps1`) | wartende Druckaufträge aller Nutzer | `Hide` |
| Seiten der Einstellungen-App (Mikrofon, Kamera, Bluetooth, Scanner, Monitor, Windows Hello) | Einstellungen des Geräts | `Hide` |
| Uhrzeit, Netzwerkadapter, Datenträgerprüfung, Intune-Neustart, Defender-Scan, Geräteprotokolle (das Paket des Geräts, `SelfX_Device_CollectLogs.ps1`) | ganzes Gerät oder alle Nutzer | `Hide` |
| Alle Reparaturen des Gerätestatus (Defender, Updates, Neustart, Apps, Speicherplatz freigeben) | ganzes Gerät | `Hide` |

**Aktionen mit Internetadresse (`Context` = `Link`):** Sie öffnen eine Adresse aus
`Tool_Config.xml` im Webbrowser. Mitgeliefert sind drei Aktionen:

| Aktion | Einstellung | Standard |
|---|---|---|
| Passwort vergessen oder abgelaufen (`D_Account_PasswordReset`) | `Link_PasswordReset` | `https://passwordreset.microsoftonline.com/` |
| Anmeldemethoden verwalten (`D_Account_SecurityInfo`) | `Link_SecurityInfo` | `https://mysignins.microsoft.com/security-info` |
| Abwesenheitsnotiz einrichten (`D_Outlook_OutOfOffice`) | `Link_OutOfOffice` | leer (nicht angezeigt) |

- Ersetze die Adresse, wenn dein Unternehmen eine eigene Seite nutzt.
- Leer oder `Off` blendet die Aktion aus.
- Eine Adresse, die nicht mit `https://` beginnt, ist ungültig. Ebenso eine Adresse mit Benutzername, Leerzeichen, einem unsichtbaren
  oder Formatzeichen (zum Beispiel einem geschützten oder einem Leerzeichen ohne Breite) oder mehr als 2000 Zeichen. Die Aktion wird dann nicht angezeigt, und SelfX schreibt eine Warnung ins Protokoll (die Id und die Einstellung, nicht
  den Wert).
- Die Aktion läuft im Nutzerkontext, der Dienst ist nicht beteiligt. Der Nutzer bestätigt vorher im Dialog.
- Die Adresse kommt nur aus dem Paket. Eine falsche oder nur ähnlich aussehende Adresse (zum Beispiel mit einem Buchstaben eines
  anderen Alphabets im Hostnamen) führt die Nutzer zur Anmeldung auf einer fremden Seite. Prüfe jede Adresse vor dem Verteilen mit
  einem zweiten Konto.
- Eine Richtlinie kann diese Adressen nicht setzen: Sie kommen nur aus dem Paket. Um eine Aktion dauerhaft auszublenden, trage ihre Id
  in die Richtlinie *Gesperrte Aktionen* ein ([Richtlinien](Policies.md)).
- Firewall und Proxy: Die Seite öffnet der Browser des Nutzers. Erlaube ausgehend **TCP 443** zum Server der Seite (bei
  `Link_OutOfOffice` der Mailserver oder Exchange Online).

<a id="out-of-office"></a>
**Abwesenheitsnotiz (`Link_OutOfOffice`):** Die Seite für automatische Antworten hängt davon ab, wo die Postfächer liegen. Deshalb ist
die Einstellung leer und die Aktion ausgeblendet, bis du eine Adresse einträgst. SelfX öffnet nur die Seite. Der Nutzer meldet sich dort
mit seinem Firmenkonto an und schaltet die Antwort ein; SelfX sieht weder die Anmeldung noch den Text und nutzt kein Graph, kein Token
und keine eigene Anmeldung.

- **Exchange Online:** Microsoft dokumentiert keine feste Adresse für die Seite der automatischen Antworten. So findest du deine
  Adresse: Öffne Outlook im Web mit einem Testkonto, wähle *Einstellungen* > *Konten* > *Automatische Antworten* (in der klassischen
  Version *Einstellungen* > *Konto* > *Automatische Antworten*, [Microsoft-Support](https://support.microsoft.com/office/0c193ab0-b9e1-4058-84be-a5b014242290)) und kopiere die Adresse aus der Adresszeile
  des Browsers. Prüfe sie mit einem zweiten Konto, bevor du sie verteilst.
- **Eigener Exchange-Server:** Outlook im Web läuft unter `https://<Server>/owa`
  ([Microsoft Learn](https://learn.microsoft.com/exchange/clients/outlook-on-the-web/outlook-on-the-web)). Nimm die Adresse wie oben,
  oder nimm die Startseite, zum Beispiel `https://mail.example.com/owa/`. Dann öffnet der Nutzer die automatischen Antworten in den
  Einstellungen.
- Im klassischen Outlook geht es auch über *Datei* > *Automatische Antworten*; die Bestätigung der Aktion sagt das.

<a id="settings-pages"></a>
### Seiten der Einstellungen-App (`Context` = `Settings`)

Manche Probleme löst ein Schalter in den Windows-Einstellungen, zum Beispiel wenn Apps das Mikrofon nicht nutzen dürfen. Dafür
öffnet eine Aktion die passende Seite der Einstellungen-App und sagt in zwei, drei Sätzen, was dort zu tun ist. SelfX ändert selbst
nichts und liest keinen Zustand des Geräts. Der Nutzer bestätigt zuerst, dann öffnet sich die Seite für den angemeldeten Nutzer. Es
läuft kein Skript, und der Dienst ist nicht beteiligt. Das Ergebnis sagt „Seite geöffnet“, nie, dass das Problem gelöst ist.

| Aktion | Problem | Seite (`Settings`) |
|---|---|---|
| `D_Device_Microphone` | Das Mikrofon geht nicht | `privacy-microphone` |
| `D_Device_Webcam` | Die Kamera geht in Apps oder im Browser nicht (die Teams-Kamera behält ihre eigene Aktion) | `privacy-webcam` |
| `D_Device_Bluetooth` | Ein Bluetooth-Gerät verbindet sich nicht | `bluetooth` |
| `D_Device_Scanner` | Der Scanner fehlt oder wird nicht gefunden | `printers` |
| `D_Device_Monitor` | Ein zweiter Monitor wird nicht erkannt | `display` |
| `D_Account_WindowsHello` | PIN vergessen, Fingerabdruck oder Gesicht geht nicht | `signinoptions` |

- `Settings` nennt eine Seite der festen Liste oben, genau so geschrieben (Groß-/Kleinschreibung zählt, keine Leerzeichen). SelfX baut
  die Adresse `ms-settings:<Seite>` im Code. Der Katalog kann keine Adresse, kein Protokoll, keinen Parameter und kein Programm nennen.
  Jeder andere Wert blendet die Aktion aus, und SelfX schreibt eine Warnung ins Nutzerlog. Jede Seite steht in der
  [ms-settings-Liste von Microsoft Learn](https://learn.microsoft.com/windows/apps/develop/launch/launch-settings) für Windows 11.
- Nicht erlaubt mit `Settings`: `Script`, `Link`, `TimeoutSeconds`, `OtherSessions`, `Disruptive`, `Post_Action` und `Environment`.
  `Test-Catalog.ps1` prüft das.
- Die Liste ist getrennt von der Seite des Gerätestatus (`windowsupdate-action`, [Reparaturen](#reparaturen)).
- Alle sechs Aktionen sind `TerminalServer` = `Hide`.
- Um eine davon auszublenden, trage ihre Id in die Richtlinie `BlockedActions` ein ([Richtlinien](Policies.md)). Eine eigene Einstellung
  gibt es nicht.
- PIN von Windows Hello: Windows fragt nach der Anmeldung und einer zweiten Bestätigung. Ob der Nutzer die PIN zurücksetzen kann, hängt
  von den Einstellungen der Firma ab ([PIN zurücksetzen](https://learn.microsoft.com/windows/security/identity-protection/hello-for-business/pin-reset)).
  SelfX sieht und löscht nichts.

**Von der Firma gesperrte Seiten (`SettingsPageVisibility`):** Eine Firma kann Seiten der Einstellungen-App mit der Richtlinie
*Sichtbarkeit der Einstellungsseiten* (Gruppenrichtlinie) oder *Page Visibility List* (Intune) ausblenden. Windows zeigt dann die
Startseite der Einstellungen-App ([Microsoft Learn](https://learn.microsoft.com/windows/configuration/settings/page-visibility)). SelfX
liest diese Richtlinie nicht. Stattdessen sagt das Ergebnis: „Siehst du die Seite nicht, hat deine IT sie gesperrt: Hilfe und Support.“ Sperrt deine
Firma eine dieser Seiten, sperre auch die Aktion mit `BlockedActions`.

**Ältere Versionen:** Eine Version von SelfX vor dieser Änderung kennt `Context` = `Settings` nicht. Mit dem neuen Katalog zeigt ihr
Fenster die Aktionen, aber „Starten“ tut nichts. Der Paket-Assistent schreibt die Code-Version des Pakets als `MinCodeVersion` in ein
Konfigurationspaket. Ein solches Paket wird von `Install.ps1 -ConfigOnly` auf einem Gerät abgelehnt, dessen installierter Code eine
kleinere Versionsnummer hat als das Paket. Kopiere den Katalog nicht von Hand auf ältere Geräte.

Mitgelieferte Skripte für `System`-Aktionen:

| Skript | Zweck |
|---|---|
| `SelfX_Intune_RestartService.ps1` | Dienst der Intune Management Extension neu starten |
| `SelfX_Device_AirePlaneMode.ps1` | Die physischen Netzwerkadapter neu starten, die verbunden oder getrennt sind (Kabel und WLAN; keine abgeschalteten, VPN- oder Hyper-V-Adapter), und warten, bis die vorher verbundenen wieder verbunden sind |
| `SelfX_Device_SyncTime.ps1` | Uhr mit der Zeitquelle abgleichen (die Zeit-Konfiguration bleibt unverändert) |
| `SelfX_OneDrive_CHKDSK.ps1` | Festplattenprüfung für das Systemlaufwerk beim nächsten Neustart planen |
| `SelfX_Device_CollectLogs.ps1` | Geräteprotokolle sammeln und eine E-Mail mit dem Bericht öffnen |
| `SelfX_Printer_ClearQueue.ps1` | Eine hängende Druckerwarteschlange leeren, siehe [Druckerwarteschlange](#druckerwarteschlange) |

<a id="druckerwarteschlange"></a>
### Druckerwarteschlange

Die Aktion *Der Drucker druckt nicht oder ein Druckauftrag hängt* (`D_Device_PrinterQueue`, `SelfX_Printer_ClearQueue.ps1`) geht den Weg, den
[Microsoft beschreibt](https://learn.microsoft.com/troubleshoot/windows-server/printing/printer-not-responding): den Dienst `Spooler`
stoppen, die wartenden Aufträge löschen, den Dienst wieder starten.

- **Was verloren geht:** alle wartenden Druckaufträge des Geräts, auch die anderer Nutzer. Das sagt die Bestätigung. Ein normaler Nutzer
  kann die Aktion nicht starten, solange ein anderer Nutzer angemeldet ist (`OtherSessions` = `Block`, aktive oder getrennte Sitzung).
  Administratoren können es, und Aufträge abgemeldeter Nutzer können noch warten.
- **Was gelöscht wird:** nur `*.SPL` und `*.SHD` direkt in `%SystemRoot%\System32\spool\PRINTERS`, nur solange der Dienst gestoppt ist. SelfX
  behandelt diesen Ordner so, als ob Nutzer dort Dateien anlegen könnten. Deshalb löscht `SelfXService.exe /cleanspool`: Es nimmt keinen Pfad an, öffnet
  den Ordner einmal, lehnt einen Link im Pfad ab und löscht jede Datei über ihr Handle. Unterordner, Links und andere Dateien bleiben.
  Keine Auftragsdatei wird gelesen.
- **Anderer Spool-Ordner:** Nennt `DefaultSpoolDirectory` oder das `SpoolDirectory` eines Druckers einen anderen Ordner, löscht SelfX nichts
  und startet nur den Dienst neu. Das steht im Ergebnis.
- **Dienst deaktiviert oder nicht vorhanden:** SelfX ändert nichts. Es ändert nie den Starttyp und startet nie einen deaktivierten Dienst.
- **Dienst gestoppt, aber nicht deaktiviert:** SelfX löscht die wartenden Aufträge und startet den Dienst.
- **Der Stopp hängt:** SelfX wartet 60 Sekunden, löscht nichts und meldet einen Fehler. Es beendet `spoolsv.exe` nie hart.
- **Gehaltene Datei:** Ein Programm, das eine Auftragsdatei oder den Ordner mit einer besonderen Sperre (Oplock) hält, kann das Löschen warten
  lassen. SelfX beendet seinen Löschhelfer nach 75 Sekunden, startet den Dienst wieder und meldet Exitcode 21; einzelne Aufträge können bleiben.
- **Dienste, die vom Spooler abhängen,** werden mit gestoppt und wieder gestartet, wenn sie vorher liefen. Sie haben zusammen 60 Sekunden; ist
  diese Zeit um, startet SelfX keinen weiteren, schreibt das ins Protokoll und meldet Exitcode 22.
- **Abbruch zwischen Stopp und Start:** Wird der SelfX-Dienst in diesem Moment gestoppt oder beendet das Zeitlimit die Aktion, kann der Druckdienst
  gestoppt bleiben. Starte das Gerät neu oder führe die Aktion noch einmal aus.
- **Löst sie nicht:** Papierstau, leerer Toner, nicht erreichbarer Drucker, Aufträge auf dem Druckserver.
- **Protokoll:** `%ProgramData%\SelfXService\Logs\SelfX_Printer_ClearQueue_<Datum>.log` enthält den Zustand des Dienstes vorher und nachher und
  die Zahl der gelöschten Dateien, keine Namen von Dokumenten, Druckern, Servern, Nutzern oder Dateien.
- **Aktion sperren:** `D_Device_PrinterQueue` in der Richtlinie *Gesperrte Aktionen* eintragen ([Richtlinien](Policies.md)). Die Sperre gilt
  dann auch für Administratoren.

| Exitcode | Bedeutung |
|---|---|
| 0 | Warteschlange geleert, der Dienst läuft |
| 10, 11 | Dienst deaktiviert (10) oder nicht installiert (11), nichts geändert |
| 12 | anderer Spool-Ordner (oder nicht lesbar): Dienst neu gestartet, Aufträge nicht gelöscht |
| 20 | Dienst hielt nicht rechtzeitig an, oder ein laufender abhängiger Dienst ist deaktiviert und ließe sich nicht wieder starten; nichts gelöscht, der Dienst läuft |
| 21 | Aufträge nicht oder nicht alle gelöscht (zum Beispiel Datei in Benutzung), der Dienst läuft |
| 22 | der Dienst oder ein davon abhängiger Dienst läuft nicht: Gerät neu starten. Das Fenster nennt nur den Druckdienst; im Protokoll steht, ob er läuft (`Spooler after: Running`) und nur ein abhängiger Dienst fehlt |

Der Gerätestatus prüft den Druckdienst nicht. Legst du eine Prüfung an (`<Service Name="Spooler" Expected="Running" />`), kannst du das Skript
als Reparatur dafür nutzen; das Beispiel steht in `Health_Config.xml`. Es ist nie Teil von *Alle Probleme beheben*.

<a id="anmeldung-reparieren"></a>
### Ständige Nachfrage nach der Anmeldung

Die Aktion *Teams, Outlook oder OneDrive fragen ständig nach der Anmeldung* (`D_Account_SignInPrompts`, `SelfX_Account_RepairSignIn.ps1`,
`Context` = `User`) hilft, wenn Microsoft-Programme immer wieder nach dem Firmenkonto fragen. Sie läuft mit den Rechten des Nutzers, ohne
den Dienst, und geht in der Reihenfolge vor, die Microsoft empfiehlt:

1. **Prüfen:** SelfX liest aus `dsregcmd /status`, ob Windows ein Anmeldetoken für den Nutzer hat (Primary Refresh Token) und wann es
   erneuert wurde.
2. **Sperren und entsperren:** Fehlt das Token oder ist es älter als vier Stunden, ändert SelfX nichts und bittet den Nutzer, den PC mit
   Internetverbindung zu sperren, eine Minute zu warten und ihn wieder zu entsperren. Dabei erneuert Windows das Token
   ([Microsoft Learn](https://learn.microsoft.com/entra/identity/devices/troubleshoot-primary-refresh-token)).
3. **Reparieren:** Ist das Token frisch oder startet der Nutzer die Lösung nach einer Minute bis 12 Stunden noch einmal, registriert SelfX das
   Anmeldepaket `Microsoft.AAD.BrokerPlugin` von Windows für diesen Nutzer neu
   ([Microsoft Support, Fehler 1001](https://support.microsoft.com/topic/6f63238d-d83c-437c-a929-de72fe819793)). Fehlt das Paket oder ist es
   beschädigt, geschieht das schon beim ersten Start.

- **Nur auf verbundenen Geräten:** Der Katalogeintrag hat `<Requires>EntraJoined</Requires>`. Das Fenster zeigt ihn nur auf einem Gerät, das
  mit Microsoft Entra ID verbunden ist, auch hybrid. Ein nur hinzugefügtes Firmenkonto zählt nicht. Verrät Windows den Zustand nicht,
  bleibt die Aktion sichtbar und das Skript prüft noch einmal. Der andere Wert von `Requires` ist `DomainJoined`.
- **Was bleibt:** Dateien, Kennwörter, Windows Hello (PIN, Passkeys) und die Registrierung des Geräts. Ein offenes Anmeldefenster
  schließt sich.
- **Was gespeichert wird:** nur der Zeitpunkt der Bitte, den PC zu sperren (`HKCU\Software\SelfX`, `SignInLockHintUtc`). Eine Reparatur
  entfernt ihn.
- **Protokoll:** Im Nutzerlog stehen Zustand und Alter des Tokens und der Zustand des Pakets. Kein Konto, kein Mandant, keine Ausgabe von
  `dsregcmd`.
- **Aktion sperren:** `D_Account_SignInPrompts` in der Richtlinie *Gesperrte Aktionen* eintragen ([Richtlinien](Policies.md)).

| Exit-Code | Bedeutung |
|---|---|
| 0 | Anmeldepaket neu registriert, das Token ist frisch |
| 1 | fehlgeschlagen, im Protokoll steht die Art des Fehlers |
| 3 | das Gerät ist nicht mit Microsoft Entra ID verbunden, nichts geändert |
| 10 | der Nutzer soll den PC zuerst sperren und entsperren, nichts geändert |
| 11 | Anmeldepaket neu registriert, aber das Token fehlte weiter, war alt oder von unbekanntem Alter. Fragen die Programme weiter, Konto und Gerät in Microsoft Entra ID prüfen (zum Beispiel ein deaktiviertes oder gelöschtes Gerät) |

<a id="tastaturlayout"></a>
### Tastaturlayout

Die Aktion *Die Tastatur schreibt falsche Zeichen* (`D_Device_KeyboardLayout`, `SelfX_Keyboard_ResetLayout.ps1`, `Context` = `User`) stellt
die Tastatur des angemeldeten Nutzers wieder auf das Layout der Windows-Anzeigesprache, zum Beispiel wenn Windows+Leertaste oder
Alt+Umschalt eine deutsche Tastatur auf Englisch (USA) umgestellt hat und Y und Z vertauscht sind. Sie läuft mit den Rechten des Nutzers,
ohne den Dienst, und ändert nur das eigene Profil (`HKCU`). Deshalb gibt es sie auch auf dem Terminalserver (`TerminalServer` = `Show`).

- **Sprache:** die Anzeigesprache des Nutzers, so wie sie gerade gilt (`GetUserDefaultUILanguage`), nie die Region oder das
  Gebietsschema. Ist eine neue Anzeigesprache gewählt, die erst bei der nächsten Anmeldung gilt, ändert SelfX nichts.
- **Ziel-Layout:** das erste Layout des ersten Eintrags der Sprachliste, der zur Anzeigesprache gehört, egal welche Tastatur es ist.
  Deutsch (Schweiz) bleibt also Deutsch (Schweiz), und Englisch mit deutscher Tastatur behält die deutsche Tastatur. Wer im deutschen
  Eintrag nur die US-Tastatur hat, behält sie ebenfalls. Gibt es keinen solchen Eintrag, nimmt SelfX das Standardlayout der Sprache aus einer festen Tabelle
  ([Microsoft Learn: Standard-Eingabeprofile](https://learn.microsoft.com/windows-hardware/manufacture/desktop/default-input-locales-for-windows-language-packs)).
  Es gelten nur Layout-IDs der Form `0407:00000407`. Eingabemethoden-Editoren (Japanisch, Koreanisch, Chinesisch, Vietnamesisch) setzt SelfX
  nicht; das Ergebnis sagt dann, dass SelfX kein Layout gefunden hat.
- **Was sich ändert:** Die Sprache rückt an die erste Stelle der Sprachliste, das Ziel-Layout an die erste Stelle ihrer Layouts, und eine
  abweichende Standard-Eingabemethode des Nutzers (`Set-WinDefaultInputMethodOverride`) wird darauf gesetzt. Layouts anderer Sprachen
  bleiben installiert. Steht die Sprache schon vorne mit dem Ziel-Layout zuerst, ändert SelfX nichts (auch bei einem Layout aus der
  Tabelle). Scheitert ein Schritt, setzt SelfX die Liste und die Standard-Eingabemethode von vorher wieder.
- **Modul International:** SelfX lädt es nur aus dem Systemordner. Weil es einen Teil mit Namen nachlädt, setzt das Skript vorher den
  Modulpfad seines eigenen Prozesses auf die Ordner von PowerShell 7 und Windows. Danach muss jeder genutzte Befehl das Cmdlet von Windows
  sein; sonst liest und ändert SelfX nichts (Exit-Code 1). Das Fenster prüft dasselbe, bevor es die Sprachliste liest.
- **Laufende Sitzung:** Nach dem Skript macht das Fenster das Layout zum aktiven der Sitzung (`LoadKeyboardLayout` mit `KLF_ACTIVATE` und
  `KLF_REORDER`, der Weg, den Windows für das Programm im Vordergrund dokumentiert). Das geschieht nur, solange das SelfX-Fenster vorne
  ist, alle Fenster eine gemeinsame Eingabemethode haben, und nur für ein Layout, dessen Sprache und Tastatur dieselbe ID haben
  (`0407:00000407`, zum Beispiel Deutsch, Englisch (USA), Französisch; nicht Deutsch (Österreich) `0C07:00000407`, Spanisch `0C0A:0000040A`
  oder Niederländisch mit US-International). Ein Ersatzlayout des Nutzers (`HKCU\Keyboard Layout\Substitutes`) zählt nicht als
  umgestellt. Hat die Sitzung das Layout nicht übernommen, sagt das Ergebnis, dass die Einstellung geändert ist und Windows+Leertaste
  die Tastatur wechselt. Wann Windows die neue Einstellung dann anwendet, ist nicht auf einem Gerät geprüft. Ein schon offenes Programm
  übernimmt das Layout eventuell erst, wenn der Nutzer in sein Fenster wechselt.
- **Von der IT festgelegt:** Ist die Richtlinie *Sprachgruppenoptionen ausblenden* (`HideLanguageSelection`, Globalization.admx,
  Gruppenrichtlinie oder Intune `ADMX_Globalization`) aktiv, oder lehnt Windows die Änderung ab, ändert SelfX nichts und sagt „Das hat
  deine IT festgelegt.“ Microsoft beschreibt die Richtlinie als Benutzerrichtlinie (`HKCU`); SelfX liest denselben Wert auch unter `HKLM`.
  Die Richtlinie blendet nur Optionen aus und hindert Programme nicht; SelfX nimmt sie als Zeichen, dass die IT die Sprache festlegt. Eine Richtlinie, die die Tastaturliste selbst sperrt, hat Windows nicht. Ein Skript
  der Firma, das die Liste später wieder setzt (zum Beispiel eine Intune-Wartung), erkennt SelfX nicht; es überschreibt die Änderung.
- **Protokoll:** Im Nutzerlog stehen die Sprach-Tags und Layout-IDs vorher und nachher. Keine Eingaben, keine Fenstertitel.
- **Aktion sperren:** `D_Device_KeyboardLayout` in der Richtlinie *Gesperrte Aktionen* eintragen ([Richtlinien](Policies.md)).

| Exit-Code | Bedeutung |
|---|---|
| 0 | geändert |
| 3 | schon richtig; das Fenster kann das Layout trotzdem in der Sitzung aktivieren (das Ergebnis ist dann ein Erfolg) |
| 10 | von der IT festgelegt (Richtlinie oder abgelehnte Änderung), nichts geändert |
| 11 | keine Anzeigesprache oder kein Layout, das sich setzen lässt, nichts geändert |
| 1 | Fehler; die Einstellungen von vorher werden wieder gesetzt, soweit das geht (sonst steht es im Nutzerlog) |

<a id="disturb-hint"></a>
### Hinweis vor störenden Aktionen

Manche Aktionen können eine Besprechung oder Präsentation beenden: Sie schließen Teams, Word, Excel oder Outlook, starten
die Netzwerkadapter neu oder (als Reparatur im Gerätestatus) das Gerät. Diese Aktionen tragen
`<Disruptive>True</Disruptive>` in `Issues_List.xml`; die Reparatur „Neustart“ hat den Hinweis immer.

Vor der Bestätigung liest SelfX den Zustand der eigenen Windows-Sitzung des Nutzers
(`SHQueryUserNotificationState`). Meldet Windows einen dieser Zustände, ergänzt SelfX die Bestätigung um den Satz
*Du bist anscheinend in einer Besprechung oder Präsentation. Diese Aktion kann sie unterbrechen.*:

- Präsentationseinstellungen sind aktiv (zum Beispiel nach `presentationsettings.exe`),
- ein Programm läuft im Vollbild,
- Ruhezeit.

Das ist nur ein Hinweis. Es wird nichts abgeschaltet, blockiert oder an den Dienst gesendet, andere Sitzungen werden nicht
betrachtet, kein Programmname wird gelesen, und das Protokoll nennt nur die Aktions-Id. Für „Nicht stören“, eine
Bildschirmfreigabe in Teams oder ein benutztes Mikrofon oder eine benutzte Kamera gibt es keine dokumentierte Abfrage; eine
solche Besprechung wird nur erkannt, wenn Windows einen der drei Zustände meldet. Lässt sich der Zustand nicht lesen,
erscheint die Bestätigung ohne Hinweis. `Disturb_Warning` = `False` in `Tool_Config.xml` schaltet den Hinweis ab.

### Eigene Skripte der Firma

Eigene Skripte für Aktionen (`Scripts_to_run`) und eigene Prüfskripte (`HealthChecks`) sind
Konfiguration deiner Firma. Du legst sie im Paket in `Sources\Scripts_to_run` oder
`Sources\HealthChecks` ab; der Paketbau trägt sie in `SelfX.Config.json` ein und installiert sie
nach `%ProgramFiles%\SelfXService\Config\Scripts_to_run` bzw. `Config\HealthChecks`.

- Ein eigenes Skript läuft nur, wenn der Katalog (`Issues_List.xml`) oder `Health_Config.xml` es
  nennt **und** `SelfX.Config.json` es mit dem SHA256 auflistet, den die Datei jetzt hat. Das gilt
  auch mit `Service_FileCheck` = `Audit`. Ein Skript ohne Eintrag, ein geändertes Skript und ein
  Skript hinter einer Verknüpfung werden nicht gestartet.
- Ein Skript des Projekts mit demselben Namen hat immer Vorrang (`App\Scripts_to_run`); ein
  eigenes Skript kann es nicht ersetzen. Gib deinen Skripten eigene Namen (zum Beispiel mit
  dem Kürzel deiner Firma).
- Ein eigenes Skript liegt in einem anderen Ordner als die Hilfsdateien von SelfX. Lade sie
  aus dem Code-Ordner:

  ```powershell
  $SelfXApp = Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'App'
  $SelfXLogScript = Join-Path $SelfXApp 'SelfXLog.ps1'
  if (Test-Path -LiteralPath $SelfXLogScript) { . $SelfXLogScript; Initialize-SelfXLog -Component ([IO.Path]::GetFileNameWithoutExtension($PSCommandPath)) }
  ```


## Benutzeroberfläche

Das Fenster ist für Nutzer ohne Fachwissen gebaut. Es lässt sich in der Größe ändern
(mindestens 640 × 480). Größe, Position, Design, Sprache und das Statussymbol speichert SelfX
für jeden Nutzer getrennt. Pro Nutzer läuft nur ein Fenster.

**Das Design:**

- Ruhigere Optik mit größeren Abständen, runden Karten und großen Schaltflächen.
- Ein Drei-Schritte-Hinweis unter dem Titel: „Problem auswählen – Bestätigen – Fertig“.
- Statusmarken mit Symbol, nicht nur mit Farbe.
- Ein helles und ein dunkles Design. `Tool_Theme` legt den Standard fest. Mit
  `Show_Theme_Button` = `True` kann jeder Nutzer *Automatisch*, *Dunkel* oder *Hell* wählen; mit `False` gilt nur `Tool_Theme`.
- Zwei Akzente, *Pink* (Standard) und *Blau*. `Ui_Accent` legt den Standard fest, jeder Nutzer kann unter *Einstellungen*
  wählen. Mit *Blau* hat das dunkle Design nachtblaue Flächen. Eine Firmenfarbe (`Brand_Accent_Color`, `Tool_Color`) färbt
  weiter das Fenster; die Wahl des Nutzers färbt dann nur das Statussymbol und das Fenstersymbol.
- Eigenes App-Symbol für Fenster, Taskleiste und Verknüpfungen. Das mitgelieferte Symbol (`Repair.ico`) ist eine pinke Kachel mit
  weißem Schraubenschlüssel; im Fenster (Titelleiste, Alt+Tab) zeigt SelfX stattdessen den Schlüssel im Akzent wie beim Statussymbol.
  Ein eigenes Symbol deiner Firma ersetzt beides und wechselt nicht mit dem Akzent.

**Bereiche des Fensters:**

- **Navigation (links):** *Fehlerbehebung*, *Gerätestatus* (mit Zähler für Probleme und
  Warnungen), *Systeminformationen*, das Firmenlogo und unten *Protokolle an Support senden*.
- **Fehlerbehebung:** Suche, Kategorien und eine Karte je Aktion. Ein Info-Symbol erklärt
  die Aktion. Läuft eine Aktion über den Dienst, zeigt die Karte ein Schild. Während einer
  Aktion ist ihre Schaltfläche gesperrt. Das Ergebnis erscheint in der Meldungsleiste und wird
  protokolliert.
- **Gerätestatus:** Eine Karte je Prüfung, Probleme zuerst. Siehe [Gerätestatus](#gerätestatus).
- **Systeminformationen:** Eine Karte je Bereich (Gerät, Windows, Nutzer und Verwaltung,
  Netzwerk, Bericht). Ein Doppelklick kopiert einen Wert. Die letzten Werte erscheinen sofort
  und werden im Hintergrund aktualisiert. Export als TXT, HTML, CSV oder JSON.
- **Navigation, unten:** *Hilfe und Support* und *Einstellungen* (Sprache, Design, Statussymbol; *Informationen zu SelfX
  Service*), jeweils mit Symbol und Wort. Die Titelleiste hat nur die Fensterknöpfe von Windows.
- **Hilfe-Dialog:** *Ticket erstellen* zuerst und hervorgehoben (mit eingeschaltetem Ticket). Darunter eine dezente
  Zeile für die Fernhilfe (*Remote Help öffnen* bzw. *Remotehilfe (Quick Assist) öffnen*, nur wenn die Kachel sichtbar
  ist), dann Copilot Chat, dann die eingetragenen Kontakte als dezente Zeilen (Zeiten, Telefon, E-Mail, Support-Agent,
  Webseite), *Probleme mit SelfX selbst* und *Bereitgestellt von*. Leere Angaben erscheinen nicht. Ohne Kontakt bittet
  der Dialog, die IT-Abteilung zu kontaktieren.

## Fernwartung: Remote Help oder Quick Assist

Die Kachel für Fernwartung in den Werkzeugen startet **Remote Help**, wenn es installiert ist.
Sonst startet sie Quick Assist. Ist Remote Help da, bietet SelfX Quick Assist nicht an. So gilt
im Unternehmen ein einheitlicher Standard.

Das Hilfe-Fenster bietet dasselbe Werkzeug als dezente Zeile unter *Ticket erstellen* an (*Remote Help öffnen* bzw.
*Remotehilfe (Quick Assist) öffnen*). Die Zeile folgt der Kachel: dasselbe Werkzeug, derselbe Start, sichtbar nur, wenn
die Kachel sichtbar ist (`Show_SystemInfo_Intune_Actions`, auf einem Terminalserver zusätzlich `TerminalServer_RemoteHelp`).

- **Erkennung:** SelfX prüft, ob `%ProgramFiles%\Remote Help\RemoteHelp.exe` als normale
  Datei (kein Link) mit gültiger Signatur von „Microsoft Corporation“ vorhanden ist. Eine
  Datei ohne gültige Signatur zählt als nicht installiert. Die Prüfung läuft beim Start des
  Fensters.
- **Verteilung:** Remote Help ist ein Intune-Zusatz mit eigener Lizenz. Verteile es als
  Win32-App mit dem Installationsbefehl `remotehelpinstaller.exe /quiet acceptTerms=1`.
  Ob ein Nutzer lizenziert ist, kann SelfX nicht prüfen. Die Regel lautet: App installiert =
  Remote Help.
- **Quick Assist:** SelfX startet `quickassist.exe` aus dem System32-Ordner, wenn es sie gibt, sonst die Adresse
  `ms-quick-assist:`, die die Microsoft-Store-App *Quick Assist* öffnet (Paket `MicrosoftCorporationII.QuickAssist`).
  Auf Windows 11 erscheint die Kachel auch, wenn Quick Assist nicht installiert ist. Auf einem Terminalserver zählt
  Quick Assist nur, wenn die Datei oder die Store-App von Microsoft für den Nutzer installiert ist.
- **Start:** nur die geprüfte Remote-Help-Datei oder Quick Assist, im Kontext des angemeldeten Nutzers, ohne
  Argumente. Keine Einstellung nennt ein Programm oder einen Pfad.
- **Grenze:** SelfX steuert nur die eigene Kachel. Quick Assist selbst sperrst du über deine
  Richtlinien (zum Beispiel Intune, AppLocker oder App Control).
- Auf Windows 11 gibt es dafür keine Einstellung. Auf einem Terminalserver siehe `TerminalServer_RemoteHelp`.

<a id="status-icon"></a>
## Statussymbol

Das SelfX-Symbol im Infobereich ist ein Schraubenschlüssel im Akzent (*Pink* oder *Blau*: die Wahl des Nutzers, sonst
`Ui_Accent`) mit einem Ring, der den Zustand in Farbe **und** Form zeigt:

| Zustand | Ring |
|---|---|
| In Ordnung | grün, geschlossen |
| Bald erledigen (nur Warnungen) | gelb, oben offen |
| Problem | rot, mit Punkt, der frei im Ring steht |
| Noch kein Ergebnis | grau, gestrichelt |
| Terminalserver ohne Gerätestatus | kein Ring, nur der Schlüssel |

Auf einer dunklen Taskleiste ist der Schlüssel heller, auf einer hellen dunkler (Windows-Modus unter *Einstellungen >
Personalisierung > Farben*). Firmenfarben und `Brand_Icon` ändern das Symbol nie: Formen und Farben sind Code
(`SelfX_Styles.xaml`). Ein in SelfX gewählter Akzent erscheint sofort. Die Kurzinfo nennt den Zustand und die Zahl der Probleme
und Warnungen. Wechselt eine Prüfung auf *Fehler*, erscheint einmal
eine Windows-Benachrichtigung. Ein Klick darauf öffnet den Gerätestatus. Das Rechtsklick-Menü
öffnet SelfX, prüft den Status, sendet Protokolle oder verbirgt das Symbol.

Das Symbol des Fensters (Titelleiste, Alt+Tab) ist derselbe Schlüssel ohne Ring, aus derselben Quelle mit 16 bis 256 Pixeln
gezeichnet. Es folgt bei offenem Fenster dem Akzent. Der Schlüssel in der Titelleiste hat den Ton mit dem höheren Kontrast zum Hintergrund
der Titelleiste (Design des Fensters oder `Brand_TitleBar_Color`); Alt+Tab behält den Ton der Taskleiste. Im Kontrastmodus haben Schlüssel
und Titeltext die Textfarbe der Windows-Titelleiste. Taskleistenknopf (laufend und angeheftet), Verknüpfungen, Apps & Features und
`SelfX.exe` zeigen das Standardsymbol `Repair.ico`, die pinke Kachel mit weißem Schlüssel. Bekannte Grenze: Beim Akzent *Blau* bleibt der
Taskleistenknopf pink, weil Windows dafür das Symbol des Programms zeigt, nicht das Symbol des Fensters.

| Einstellung in `Tool_Config.xml` | Standard | Bedeutung |
|---|---|---|
| `Show_Tray_Icon` | `True` | Das Symbol startet bei jeder Anmeldung. `False` entfernt diesen Start. |
| `TerminalServer_Tray` | `Off` | Nur Windows Server: Das Symbol startet nur mit `On`. Beide Einstellungen müssen es erlauben. Siehe [Statussymbol auf dem Terminalserver](#terminal-server-tray). |
| `Tray_Notifications` | `True` | Benachrichtigung bei einem Fehler. `False` schaltet sie für alle aus. |
| `Tray_Poll_Seconds` | `60` | Wie oft das Symbol den Zwischenspeicher liest (15 bis 3600). Es führt selbst keine Prüfung aus. |
| `Tray_Pin_Icon` | `True` | Windows 11 blendet neue Symbole im Überlauf (Pfeil) aus. `True` setzt das Symbol dauerhaft neben die Uhr (der Eintrag *SelfX Service*, gefunden über die feste GUID des Symbols). Ein Nutzer kann das mit `HKCU\Software\SelfX\TrayPin = 0` abschalten. |

**Pro Nutzer:** Jeder Nutzer kann Benachrichtigungen ausschalten
(`HKCU\Software\SelfX\TrayNotifications`) und das Symbol verbergen (`HKCU\Software\SelfX\TrayIcon`).
Probleme werden trotzdem gemerkt. Antworten auf eigene Aktionen erscheinen immer.

**Hinweis nach einem Update:** Ein Update beendet ein offenes SelfX-Fenster und öffnet es nicht wieder. Das Symbol
merkt sich je Nutzer die Version, die es zuletzt gesehen hat (`HKCU\Software\SelfX\LastSeenVersion`, Klartext,
vom Symbol geschrieben). Ist die installierte Version eine andere, zeigt es einmal die Benachrichtigung *SelfX Service
wurde aktualisiert. Öffne es bei Bedarf erneut.*, etwa 25 Sekunden nach dem Start, und öffnet das Fenster nie von
selbst. Beim ersten Start ohne gespeicherten Wert (Neuinstallation für einen Nutzer, der SelfX nie benutzt hat, oder erster
Start einer Version, die diesen Wert kennt) zeigt es nichts. Die Deinstallation lässt die Einstellungen der Nutzer stehen,
nach einer Deinstallation und einer Neuinstallation einer neueren Version kommt der Hinweis also. Eine ältere Version als die
gespeicherte (ein älteres Paket oder die Version von vorher, die ein gescheitertes Update zurückgeholt hat) ist kein Update:
kein Hinweis, die Version wird gemerkt. Verglichen wird als Zahl; ein Wert mit anderen Zeichen gilt als andere Version. Bei `Tray_Notifications` =
`False` oder wenn der Nutzer Benachrichtigungen ausgeschaltet hat, zeigt es ebenfalls nichts; die Version wird in beiden
Fällen gemerkt. Bei ausgeblendetem Symbol (`TrayIcon` = `0`) beendet sich das Symbol sofort und merkt sich nichts, der Hinweis
kommt dann verspätet, wenn der Nutzer das Symbol wieder einblendet. Der Wert entscheidet nur über diese eine Benachrichtigung. Der Text ist
`Tray_Updated_Text` in den Sprachdateien und lässt sich mit einer Text-Überschreibung ändern.

Das Symbol braucht keine Administratorrechte. Es liest nur den Zwischenspeicher des Dienstes.
Bei einer Installation über Intune startet die neue Version in jeder angemeldeten Sitzung.

## Gerätestatus

Die Seite *Gerätestatus* zeigt das Ergebnis der Gesundheitsprüfungen. Sie liest den Zwischenspeicher
der Hintergrundprüfung. Mit dem Knopf für erneutes Prüfen startet sie eine neue Prüfung.

| Status | Bedeutung |
|---|---|
| **In Ordnung** (grün) | Alles passt. |
| **Bald erledigen** (gelb) | Eine Aktion steht aus, zum Beispiel Updates. Das ist eine Warnung, kein Fehler. |
| **Fehler** (rot) | Die Prüfung ist fehlgeschlagen. |
| **Unbekannt** (grau) | Daten fehlen oder die Quelle ist nicht verfügbar. Das ist **keine** bestandene Prüfung. |

Stelle `Sources\Health_Config.xml` vor dem Paketieren ein. Nutzer können sie nicht ändern.

**Die Prüfungen:**

| Prüfung | Was geprüft wird |
|---|---|
| IME | Läuft der Dienst `IntuneManagementExtension`? Fehlt er oder ist er gestoppt, ist das ein Fehler. |
| Defender | Dienst, Virenschutz und Echtzeitschutz aktiv, Signaturen höchstens 7 Tage alt. Ein Drittanbieter-Virenschutz kann hier einen Fehler auslösen. |
| Compliance | Intune bewertet Compliance in der Cloud. Mit `<Compliance Script="Check-Compliance.ps1" />` prüft SelfX die lokalen Kriterien einer typischen Richtlinie: Registrierung, BitLocker, Secure Boot, TPM, Firewall, Defender und optional eine Mindestversion von Windows. Gleiche `$Require` im Skript mit deiner Richtlinie ab. Maßgeblich bleibt das Unternehmensportal. |
| Anwendungen | Die Win32-Apps aus dem Intune-Bericht. Eine Installation mit Fehler zeigt den Fehlercode. Eine App, die noch nicht installiert ist und deren Download seit `StalledMinutes` (Standard 120) nicht weitergeht, ist ein Fehler *download stalled since ...* (hängt seit ...). Bei eigenen Prüfungen für Apps gilt: Ausgeschlossene Apps werden nicht geprüft. Die Zeile erreicht jeden Nutzer, und der Intune-Cache enthält auch die Apps anderer Nutzer. Sie nennt deshalb nur Apps des Geräts und Apps, die du mit `<Application Id="..." Name="..."/>` benennst; jede andere App eines Nutzerkontos wird als *App of a user account* (mit ihrem Fehlercode) gezählt und nicht für den Neuversuch einer einzelnen App angeboten. |
| Datenträger | Je festes Laufwerk ein Fehler, wenn es zu 90 % belegt ist **oder** weniger als 20 GB frei sind. Beides ist einstellbar. |
| BitLocker | Jedes Systemlaufwerk und jedes feste Datenlaufwerk muss verschlüsselt und geschützt sein. Schlüssel werden nicht erfasst. |
| Secure-Boot-Zertifikate | Hat Windows die Secure-Boot-Zertifikate von 2011 (abgelaufen zwischen Juni und Oktober 2026) durch die von 2023 ersetzt? Noch nicht oder mit Fehler = *Bald erledigen*. Nur lesend, keine Reparatur. Siehe [Secure-Boot-Zertifikate](#secure-boot-zertifikate-secureboot). |
| Neustart ausstehend | Fehler, wenn Windows einen Neustart verlangt. Die Ursache steht im Detail. |
| Zu installierende Updates | Prüft nur den lokalen Cache von Windows Update, ohne Suche und ohne Download. Offene Updates ergeben *Bald erledigen*. Ist die Installation eines offenen Updates in den letzten 30 Tagen seit dem letzten Erfolg mindestens zweimal fehlgeschlagen, nennt die Zeile auch die KB-Nummer (ohne KB-Nummer den Titel), den Fehlercode, die Zahl der Versuche und den Zeitpunkt des letzten. Das stammt aus dem lokalen Updateverlauf. Der Status bleibt *Bald erledigen*, weil Windows Update es selbst erneut versucht. |
| Zusätzliche Dienste | Ein Dienst mit dem erwarteten Zustand (`Running` oder `Stopped`). |
| Skriptprüfungen | Exitcode `0` = In Ordnung, `1` = Fehler. Alles andere ist ebenfalls ein Fehler. |

**Eine Prüfung abschalten (`IME`, `Defender`, `BitLocker`, `SecureBoot`):** Nicht jede Prüfung passt zu jeder Organisation. Geräte vor der
Installation der Intune Management Extension, Geräte mit dem Virenschutz eines anderen Herstellers (Defender läuft dann passiv
oder aus) oder ohne BitLocker-Pflicht würden dauerhaft einen Fehler zeigen. Schalte eine solche Prüfung ab:

```xml
<IME Enabled="false" />
<Defender Enabled="true" />
<BitLocker Enabled="false" />
<SecureBoot Enabled="true" />
```

| Attribut | Standard | Bedeutung |
|---|---|---|
| `Enabled` | `true` | `false` schaltet die Prüfung ab: keine Zeile auf der Seite *Gerätestatus*, kein Reparatur-Knopf, das Statussymbol zählt sie nicht, das Feld in der Inventardatei bleibt leer, und in der Zeile von `Detect-SelfXHealth.ps1` fehlt die Art (= nicht geprüft). Fehlendes Element oder Attribut = `true`. Jeder andere Wert als genau `true` oder `false` oder ein mehrfach vorhandenes Element lässt die Prüfung an und schreibt eine Warnung ins Log der Prüfung (ein falscher Wert versteckt nie eine Prüfung). |

`Check-Compliance.ps1` prüft die Registrierung (Enrollment), BitLocker und Defender selbst: Schaltest du diese Zeilen ab, passe
dort auch `$Require` an, sonst bleibt die Zeile Firmenregeln auf *Bald erledigen*. Der Knopf *Virensignaturen laden* erscheint an
der Zeile Firmenregeln nur, wenn `Check-Compliance.ps1` veraltete Signaturen meldet (`Causes="Signatures"` in ihrer `Remediation`).
Bei jeder anderen Ursache (nicht angemeldet, BitLocker, Secure Boot, TPM, Firewall, Defender, altes Windows) zeigt die Karte, was
zu tun ist (Unternehmensportal öffnen), und hat keinen Knopf, weil das Laden der Signaturen diese Ursachen nicht behebt. Sind
veraltete Signaturen eine von mehreren Ursachen, bleibt der Knopf, und die Karte ergänzt *Die übrigen Punkte kann ich nicht selbst
beheben.*

Die Ursachen kommen über eine zusätzliche Zeile der Skriptausgabe ins Fenster: `SELFX-CAUSES: <Kennungen>`. Die Kennungen stehen
mit Komma und ohne Leerzeichen in der festen Reihenfolge `Enrollment`, `BitLocker`, `SecureBoot`, `Tpm`, `Firewall`, `Defender`,
`Signatures`, `OsVersion`, `Unreadable` (`Unreadable` = ein Kriterium war nicht lesbar). Die Zeile steht vor der Ergebniszeile
(`Not met: ...`); diese bleibt die letzte Zeile und ist der Text der Karte. Eine Zeile mit unbekannter oder doppelter Kennung gilt
als keine Ursache. Ein eigenes Prüfskript für die Firmenregeln muss diese Zeile schreiben, sonst bleibt der Knopf weg, solange die
`Remediation` `Causes` hat. Ohne das Attribut `Causes` wird die Reparatur bei jeder Ursache angeboten. Die Kennungen entscheiden nur,
ob das Fenster den Knopf zeigt: Sie gewähren nichts, und der Dienst kennt sie nicht.

Der Paket-Assistent fragt die drei Schalter ab (Standard ja; bei einem Paket für Windows Server ist der Intune-Dienst standardmäßig
nein). Baust du mit dem Assistenten, stell die Schalter dort ein: Der Assistent überschreibt die Werte der Datei, und eine
Antwortdatei ohne die Antwort nimmt den Standard. Eine geänderte Konfiguration zeigt sich auf dem Gerät mit der nächsten
Hintergrundprüfung (`IntervalMinutes`): Bis dahin zeigen Statussymbol und Fenster die alten Zeilen, und eine vollständige Prüfung
innerhalb von 60 Sekunden nach der letzten liefert das zwischengespeicherte Ergebnis.

**Texte auf den Statuskarten:** Der Dienst schreibt für jede Zeile ein technisches englisches Detail (Status-Cache,
Protokoll, Supportseite, Intune-Erkennung). Das Fenster und der Hinweis im Tray zeigen stattdessen einen Satz in der
Sprache des Nutzers (Texte `HealthText_*` in den Sprachdateien, Abschnitt `SystemInfo`). Technische Rohwerte (zum
Beispiel der BitLocker-Zustand) bleiben in den *Systeminformationen*, auf der Supportseite und im Protokoll. Ein Wert,
den SelfX nicht kennt, ergibt einen neutralen Satz zum Status. Der Text einer eigenen Skriptprüfung (`Script`,
`Compliance`) erscheint so, wie das Skript ihn schreibt (höchstens 400 Zeichen); er sollte also für Nutzer
geschrieben sein. Der Dienst kennzeichnet die letzte Ausgabezeile eines solchen Skripts im Status-Cache (Feld
`DetailSource` = `Script`); nur ein gekennzeichneter Text erscheint. Ein Text mit einem absoluten Pfad (ein Laufwerk
wie `D:\` oder ein UNC-Pfad), die Fehlermeldungen von SelfX selbst und von .NET und der Exitcode erscheinen nicht; die
Karte zeigt stattdessen den neutralen Satz. Ein Status-Cache, der vor diesem Feld geschrieben wurde, hat keine
Kennzeichnung; bis zur nächsten Prüfung steht auf der Karte der neutrale Satz.

**Beispiel `Health_Config.xml`:**

```xml
<HealthConfig>
  <IME Enabled="true" />
  <Defender Enabled="true" />
  <BitLocker Enabled="true" />
  <SecureBoot Enabled="true" />
  <Disk UsedPercentError="90" MinimumFreeGB="20" />
  <Updates MaxSearchAgeDays="14" />
  <SearchIndex Enabled="true" MemoryThresholdGB="4" CooldownHours="72" MinimumFreeGB="2" />
  <Applications StalledMinutes="120">
    <Exclude Name="Test application*" />
    <Application Name="Business client" Script="Check-BusinessClient.ps1" TimeoutSeconds="15" />
  </Applications>
  <Services>
    <Service Name="Spooler" Expected="Running" />
  </Services>
  <Compliance Script="Check-Compliance.ps1" TimeoutSeconds="30" />
  <CustomChecks>
    <Check Name="Local support data" Script="Check-SupportData.ps1" TimeoutSeconds="10" />
  </CustomChecks>
</HealthConfig>
```

<a id="secure-boot-zertifikate-secureboot"></a>
**Secure-Boot-Zertifikate (`SecureBoot`):** Die Secure-Boot-Zertifikate von 2011 sind zwischen Juni und Oktober 2026 abgelaufen.
Ein Gerät ohne die Zertifikate von 2023 startet weiter und bekommt weiter Windows-Updates, aber keinen neuen Schutz für den Start
von Windows. Die Zeile zeigt, was Windows selbst in `HKLM\SYSTEM\CurrentControlSet\Control\SecureBoot\Servicing` meldet:

| `UEFICA2023Status` | `UEFICA2023Error` | Zeile |
|---|---|---|
| `Updated` | beliebig | *In Ordnung* |
| `InProgress` | fehlt oder `0` | *Bald erledigen*: Windows erneuert die Zertifikate, ein Neustart kann nötig sein |
| `NotStarted` | fehlt oder `0` | *Bald erledigen*: Die Zertifikate sind veraltet, der Nutzer meldet es dem Support |
| `NotStarted` oder `InProgress` | nicht `0` | *Bald erledigen*: Die Erneuerung hat einen Fehler gemeldet. Windows versucht es erneut; der Nutzer startet das Gerät neu und meldet es dem Support, wenn die Meldung bleibt. Die *Systeminformationen* zeigen den Fehlercode und die Ereignis-ID (`ErrorEvent`) für das Ereignisprotokoll *System* |
| fehlt oder ein anderer Wert | beliebig | *Unbekannt* |

Ist Secure Boot aus oder nicht vorhanden, gibt es keine Zeile; das nennt die Zeile *Compliance*. Die Prüfung liest nur. SelfX bietet
keine Reparatur an, weil die Erneuerung in die Firmware des Geräts schreibt: Plane sie mit Intune, einer Gruppenrichtlinie oder einem
Firmware-Update des Herstellers. Microsoft beschreibt die Werte und die Wege in
[Registry key updates for Secure Boot](https://support.microsoft.com/en-us/servicing/os/secure-boot/2025/09/registry-key-updates-for-secure-boot-windows-devices-with-it-managed-updates)
und [Update Secure Boot certificates](https://learn.microsoft.com/troubleshoot/windows-client/windows-security/update-secure-boot-certificates).
Verwaltet bei virtuellen Maschinen der Host die Zertifikate, schalte die Zeile dort mit `<SecureBoot Enabled="false" />` oder mit
der Richtlinie `Health_SecureBoot` ab ([Richtlinien](Policies.md)).

**Windows-Suche (`SearchIndex`):** Die Zeile erscheint nur auf Windows-11-Clients (Build 26200 oder neuer).
Auf Servern, ohne den Dienst `WSearch` oder wenn er deaktiviert ist, gibt es keine Zeile. Ein angehaltener
Dienst ergibt *Unbekannt*: Die Prüfung startet und beendet `WSearch` nie. Die Prüfung liest nur. Die Bibliothek
`App\Search\SelfXSearch.dll` liest den Zustand des Katalogs `SystemIndex` über die dokumentierte Schnittstelle
der Windows-Suche. Nur die Reparatur (unten) ändert den Index.

```xml
<SearchIndex Enabled="true" MemoryThresholdGB="4" CooldownHours="72" MinimumFreeGB="2" />
```

| Attribut | Standard | Bedeutung |
|---|---|---|
| `Enabled` | `true` | `false` schaltet die Zeile ab. Jeder andere Wert als `true` oder `false` macht die Einstellungen ungültig. |
| `MemoryThresholdGB` | `4` | 1 bis 64. Private Bytes von `SearchIndexer.exe`, ab denen die Zeile ein Fehler ist, solange der Katalog im Leerlauf ist. |
| `CooldownHours` | `72` | 24 bis 720. Zeit nach einer Reparatur, in der eine neue Reparatur gesperrt ist. |
| `MinimumFreeGB` | `2` | 1 bis 100. Freier Platz auf dem Laufwerk von `%ProgramData%`, den eine Reparatur braucht. |

Ein ungültiger Wert ergibt *Unbekannt* („Die Einstellungen ... sind ungültig“); eine Reparatur wird dann nicht angeboten.

| Status | Wann |
|---|---|
| **In Ordnung** | Der Katalog ist im Leerlauf oder ohne kürzliche Reparatur beschäftigt, und der Speicher liegt unter dem Grenzwert. |
| **Bald erledigen** | Der Katalog baut seinen Index auf (Zustand 1 bis 5) und der Speicher ist hoch, oder die letzte Reparatur durch SelfX liegt innerhalb von `CooldownHours` und der Katalog wird noch neu aufgebaut (Zustand 2 oder 3). SelfX wartet ab. |
| **Fehler** | Der Katalog ist im Leerlauf und der Speicher liegt auf oder über dem Grenzwert. |
| **Unbekannt** | Der Dienst läuft nicht, Zustand oder Speicher sind nicht lesbar, die Bibliothek fehlt oder die Einstellungen sind ungültig. |

**Eine Reparatur, die im Moment gesperrt ist:** Ist einer Zeile eine Reparatur zugewiesen, bleibt ihr Knopf
sichtbar. Ist die Reparatur gerade nicht möglich, ist der Knopf deaktiviert und der Grund steht unter dem
Text. Die Gründe sind eine feste Liste: Der Index wird gerade aufgebaut, das Gerät läuft im Akkubetrieb, die
letzte Reparatur liegt innerhalb von `CooldownHours`, es ist zu wenig Platz frei oder der Zustand des Katalogs
ist nicht verfügbar. Den Zeitpunkt der letzten Reparatur hält der Wert `LastResetUtc` in
`HKLM\SOFTWARE\SelfX\SearchIndex` (nur die Reparatur schreibt ihn; ein ungültiger Wert oder einer in der
Zukunft zählt als Wartezeit). Das ist ein allgemeines Feld `FixBlocked` einer Zeile (mit `FixBlockedUntil` für
die Wartezeit). Eine gesperrte Reparatur und die Reparatur der Windows-Suche gehören nie zu *Alle Probleme
beheben*.

**Reparatur „Suche neu aufbauen“:** Die mitgelieferte `Health_Config.xml` weist der Zeile
`SelfX_Search_ResetIndex.ps1` zu (`When="NotOK"`, `TimeoutSeconds="240"`, `OtherSessions="Block"`,
`TerminalServer="Hide"`). Der Nutzer bestätigt einen eigenen Text (Dateien und Mails bleiben, die Suche ist eine
Weile unvollständig, das kann einige Stunden dauern); die Eingabetaste bestätigt nicht, Esc bricht ab. Der Dienst
startet das Skript als SYSTEM ohne Parameter. Das Skript prüft jede Voraussetzung selbst noch einmal mit denselben
Funktionen wie die Zeile und ändert nichts, wenn eine fehlt: Windows-11-Client, `Enabled`, `WSearch` vorhanden,
nicht deaktiviert und gestartet, Speicher auf oder über `MemoryThresholdGB`, Bibliothek vorhanden mit passendem
SHA256, Katalog im Leerlauf, Netzbetrieb, Wartezeit vorbei, genug freier Platz. Einen weiteren angemeldeten Nutzer
prüft der Dienst (`OtherSessions="Block"`). Ist alles erfüllt, schreibt das Skript zuerst `LastResetUtc`, ruft dann
`ISearchCatalogManager::Reset` für `SystemIndex` auf (höchstens 60 Sekunden) und startet danach `WSearch` neu:
`Stop-Service -NoWait` und höchstens 60 Sekunden bis *Beendet*, ein Start und höchstens 60 Sekunden bis *Wird
ausgeführt* (hat Windows `WSearch` inzwischen selbst gestartet, wartet es nur). Es beendet den Prozess nie hart und startet nie einen deaktivierten Dienst. SelfX löscht keine Datei
des Index. Danach steht die Zeile auf *Bald erledigen*, solange der Katalog neu aufgebaut wird; die Suche in
Startmenü, Explorer und Outlook ist für Minuten bis Stunden unvollständig. Ereignis 10024 der Windows-Suche
(Filterhost) ist in dieser Zeit normal.

| Exitcode | Bedeutung | Meldung im Fenster |
|---|---|---|
| 0 | Neuaufbau gestartet, `WSearch` läuft wieder | die Suche baut ihren Index jetzt im Hintergrund auf |
| 10, 11 | kein Windows-11-Client; Zeile abgeschaltet, `WSearch` fehlt, ist deaktiviert oder angehalten, Zustand nicht lesbar | allgemeiner Fehlertext mit dem Weg zum Ticket |
| 12 | Akkubetrieb | Text von `OnBattery` |
| 13 | Wartezeit läuft | die Suche wurde erst vor Kurzem neu aufgebaut |
| 14 | Speicher unter dem Grenzwert | die Suche arbeitet wieder normal, nichts wurde geändert |
| 15 | Katalog nicht im Leerlauf | Text von `IndexBusy` |
| 16 | zu wenig Platz frei | Text von `LowDisk` |
| 20 | `LastResetUtc` ließ sich nicht schreiben, oder `Reset` schlug fehl oder antwortete nicht innerhalb von 60 Sekunden (HRESULT im Protokoll und in Ereignis 4015) | allgemeiner Fehlertext mit dem Weg zum Ticket |
| 21 | `SelfXSearch.dll` fehlt oder ist verändert | Text von `Unavailable` |
| 22 | `WSearch` ließ sich nach dem Reset nicht innerhalb von 60 Sekunden beenden oder starten (Ereignis 4015) | die Suche läuft nach einem Neustart des Geräts wieder; Weg zum Ticket |

Um eine Wartezeit vorzeitig zu beenden, löscht ein Administrator den Wert `LastResetUtc`. `Uninstall.ps1` entfernt
den Schlüssel `HKLM\SOFTWARE\SelfX\SearchIndex`. Um die Reparatur abzuschalten, die `Remediation`-Zeile entfernen;
um die Zeile abzuschalten, `Enabled="false"` setzen.

Ergebnis steht in `%ProgramData%\SelfXService\Cache\Health.json`. Nur SYSTEM und Administratoren
können diese Datei lesen. Einstellungen im Element `Background` von `Health_Config.xml`:

```xml
<Background Enabled="true" IntervalMinutes="15" PauseOnBattery="true" MaxCpuPercent="75" StartDelaySeconds="120" />
```

| Attribut | Standard | Bedeutung |
|---|---|---|
| `Enabled` | `true` | `false`: keine Hintergrundprüfung. SelfX prüft dann beim Öffnen. |
| `IntervalMinutes` | `15` | Abstand zwischen zwei Prüfungen (5 bis 1440). |
| `PauseOnBattery` | `true` | Im Akkubetrieb wird nicht geprüft. |
| `MaxCpuPercent` | `75` | Ist die Last höher, wird die Prüfung um 2 Minuten verschoben (10 bis 100; 100 = kein Limit). |
| `StartDelaySeconds` | `120` | Wartezeit nach dem Start des Dienstes, damit die Anmeldung nicht langsamer wird (0 bis 3600). Das ist der früheste Zeitpunkt der ersten Prüfung; fällig ist sie erst ein Intervall nach der letzten vollen Prüfung (eine Hintergrundprüfung oder eine volle Prüfung eines Nutzers; nach dem Start des Dienstes die Zeit des letzten Status), nach einem Neustart kann die erste Prüfung also später kommen. Eine Einzelprüfung einer Zeile zählt nicht und verschiebt die Hintergrundprüfung nicht. Das Dienstlog nennt dann einmal *Background health check not due yet* mit der Zeit der nächsten Prüfung. |

**Inventardatei (optional):** Mit `<Inventory Enabled="true" />` hängt der Dienst nach jeder vollständigen
Prüfung eine JSON-Zeile an `%ProgramFiles%\SelfXService.Inventory\SelfX.Inventory.json` an: Status je Prüfungsart und
fehlgeschlagene Apps mit Fehlercode, ohne Namen und Detailtexte. Ein Protokoll-Sammler wie der Azure Monitor
Agent kann sie an Log Analytics senden. Die Datei hat dieselben Rechte wie der Cache. Auf Windows Server wird
nichts geschrieben, solange `TerminalServer_Health` auf `Off` steht. Einzelheiten: [Überwachung](Monitoring.md).

```xml
<Inventory Enabled="false" MaxSizeKB="1024" />
```

| Attribut | Standard | Bedeutung |
|---|---|---|
| `Enabled` | `false` | `true`: Inventardatei schreiben. Jeder andere Wert oder ein fehlendes Element: keine Datei. |
| `MaxSizeKB` | `1024` | Größengrenze (64 bis 10240). Eine größere Datei wird in `SelfX.Inventory.json.old` umbenannt; eine ältere `.old` wird gelöscht. |

**Eigene Prüfskripte:** Lege sie in `Sources\HealthChecks` ab (installiert nach
`Config\HealthChecks`, siehe [Eigene Skripte](#eigene-skripte-der-firma)). Erlaubt sind nur einfache
Dateinamen, keine Unterordner und keine Pfade. Prüfskripte dürfen **nur lesen**. Sie dürfen nie
neu starten, abmelden, Einstellungen ändern, Eingaben abfragen oder Prozesse im Hintergrund
starten. Prüfe und signiere sie vor der Verteilung. Schreibe keine Zugangsdaten
hinein. Der Exitcode bestimmt den Status. Timeout: 1 bis 30 Sekunden je Skript.

**Hinweis zu Apps:** Der Intune-Zwischenspeicher ist ein internes Detail und kein offizielles
Inventar. Er kann veraltet sein. Eine erfolgreiche Installation beweist nicht, dass eine App
funktioniert. Für wichtige Apps solltest du eigene Prüfungen anlegen.

## Reparaturen

Die Prüfungen lesen nur. Damit eine Zeile die Schaltfläche *Beheben* zeigt, lege ein
Reparaturskript in `Sources\Scripts_to_run` ab (ein eigenes Skript wird nach
`Config\Scripts_to_run` installiert, siehe [Eigene Skripte](#eigene-skripte-der-firma)) und tragen
es in `Health_Config.xml` ein:

```xml
<Remediations>
  <Remediation Id="IME" Script="SelfX_Intune_RestartService.ps1" />
  <Remediation Id="Service" Name="Spooler" Script="SelfX_Printer_ClearQueue.ps1" When="NotOK" OtherSessions="Block" TerminalServer="Hide" TimeoutSeconds="420" />
  <Remediation Id="Compliance" Script="SelfX_Defender_UpdateSignature.ps1" When="NotOK" Causes="Signatures" />
</Remediations>
```

| Attribut | Bedeutung |
|---|---|
| `Id` | Art der Prüfung, zum Beispiel `IME`, `Defender`, `Disk`, `Updates`, `PendingReboot`. |
| `Name` | Optional. Der genaue technische Name der Zeile. Ohne `Name` gilt die Reparatur für alle Zeilen dieser Art. |
| `Script` | Skript in `Scripts_to_run`. Pflicht, außer `Settings` ist gesetzt. |
| `Settings` | Statt `Script`: Der Button öffnet nur eine Seite der Einstellungen-App **als angemeldeter Nutzer**. Nichts läuft als SYSTEM, der Dienst wird nicht gefragt. Der Wert ist eine Seite aus einer festen Liste im Code von SelfX (heute nur `windowsupdate-action`, die Seite *Nach Updates suchen*); die Adresse `ms-settings:<Seite>` baut SelfX selbst. Jeder andere Wert lässt die Statusprüfung mit einem Fehler enden. Nie zusammen mit `Script`, `UserScript`, `TimeoutSeconds` oder `OtherSessions`; nie Teil von *Alle Probleme beheben*. |
| `When` | `NotOK`: nur anbieten, solange die Zeile nicht in Ordnung ist. `Always` (Standard): immer anbieten. Bei `NotOK` lehnt auch der Dienst die Reparatur für einen normalen Nutzer ab (Antwort `ERROR NotNeeded`, Hinweis im Fenster), außer der Status-Cache führt die Zeile als nicht in Ordnung und diese Zeile selbst wurde in den letzten 60 Minuten geprüft (ihre eigene Zeit im Cache, nicht die Zeit der Datei); Administratoren mit erhöhten Rechten und ein Skript, das zugleich `System`-Aktion des Katalogs ist, sind nicht eingeschränkt. Bei der Zeile `Applications` heißt „nicht in Ordnung“ nur `Error` (eine fehlgeschlagene App oder ein hängender Download) oder `Pending`: Bei `Unknown` (noch kein IME-Cache, Installationen laufen noch) bieten weder das Fenster noch der Dienst die App-Wiederholung an. |
| `Causes` | Optional, nur für `Id="Compliance"`, nur mit `Script`, nie mit `Settings`. Die Reparatur wird nur angeboten, wenn `Check-Compliance.ps1` mindestens eine dieser Ursachen meldet (Zeile `SELFX-CAUSES`). Werte: `Enrollment`, `BitLocker`, `SecureBoot`, `Tpm`, `Firewall`, `Defender`, `Signatures`, `OsVersion`, mit Komma ohne Leerzeichen, keine Doppelten. Mitgeliefert: `Signatures`. Ein ungültiger Wert stoppt die Statussammlung wie bei den anderen Attributen. Ohne das Attribut wird die Reparatur bei jeder Ursache angeboten. |
| `TimeoutSeconds` | Zeitlimit, 1 bis 7200 Sekunden. Standard 900. |
| `OtherSessions` | `Block` wie bei Aktionen. Die mitgelieferte Konfiguration setzt es für `PendingReboot`, `Applications` und `SearchIndex`. |
| `TerminalServer` | Pflicht: `Show` oder `Hide` wie bei Aktionen. `Hide` blendet auch den Teil `UserScript` aus. Alle mitgelieferten Reparaturen sind `Hide`. |
| `UserScript` | Optional. Ein erster Teil, den SelfX **als angemeldeter Nutzer** vor `Script` ausführt. Der Dienst führt ihn nie aus. Es muss ein Skript mit `Context : User` sein und darf nicht dieselbe Datei wie `Script` sein. Eine Reparatur mit `UserScript` hat eine eigene Bestätigung und ist nie Teil von *Alle Probleme beheben*. |

**So läuft eine Reparatur:** Der Nutzer bestätigt. Der Dienst prüft, ob das Skript in der
geschützten Liste steht, und führt es als SYSTEM aus. Nutzer können keine eigenen Skripte,
Pfade oder Argumente übergeben. Nach der Reparatur prüft SelfX nur die betroffene Zeile
erneut. Das Ergebnis dieser Prüfung zählt, nicht der Exitcode des Skripts.

**Mitgelieferte Reparaturen:**

- **Defender-Signaturen** (`SelfX_Defender_UpdateSignature.ps1`): aktualisiert die
  Virenschutz-Signaturen. Braucht eine erreichbare Update-Quelle.
- **Updates** (`Settings="windowsupdate-action"`): Der Button *Windows Update öffnen* öffnet für
  den angemeldeten Nutzer die Seite *Nach Updates suchen* der Einstellungen-App. Dort sucht, lädt
  und installiert Windows Update; die Update-Richtlinien des Geräts gelten. SelfX installiert
  selbst nichts, der Dienst ist nicht beteiligt. Updates der Microsoft-Store-Apps startet SelfX
  nicht mehr. Ist die Einstellungen-App per Richtlinie eingeschränkt (*Sichtbarkeit der
  Einstellungsseiten*), entscheidet Windows, was der Nutzer sieht. Ein nötiger Neustart erscheint
  in der Zeile *Neustart ausstehend*.
- **Neustart** (`SelfX_Device_Restart.ps1`): Der Nutzer bekommt eine Warnung. Windows startet
  etwa 30 Sekunden nach der Bestätigung neu. Der Neustart ist nie Teil von *Alle Probleme
  beheben*.
- **App-Wiederholung** (`SelfX_Apps_RetryInstall.ps1`): setzt das gespeicherte Ergebnis und den
  Wiederholungsplan einer fehlgeschlagenen Intune-App zurück und startet die Intune Management Extension
  neu (`OtherSessions="Block"`). Es wird keine App deinstalliert. Auf der Karte kann der Nutzer **eine**
  App erneut versuchen: eine fehlgeschlagene App oder eine App, deren Download hängt (`StalledMinutes`
  von `<Applications>`, 30-1440, Standard 120; ein hängender Download ist eine Download-Datei
  `Content\Incoming\<App-ID>_<Revision>.bin` der Intune Management Extension, die sich so lange nicht
  geändert hat). Das Fenster schickt nur die ID der App (`APPRETRY <App-ID>`); der Dienst nimmt sie nur
  an, wenn seine eigene Lesung des lokalen IME-Caches die App als nicht installiert führt, und das Skript
  setzt nur die Einträge dieser App zurück, solange sie noch fehlgeschlagen ist oder hängt (sonst ändert
  es nichts und startet die Intune Management Extension nicht neu). *Alle Probleme beheben* versucht
  weiterhin alle fehlgeschlagenen Apps. Mit dem mitgelieferten `When="NotOK"` erscheint der Knopf nur bei
  einer fehlgeschlagenen App oder einem hängenden Download, nicht solange die Zeile *Unbekannt* ist. Fehlt der
  Dienst Intune Management Extension (Gerät noch nicht registriert), ändert das Skript nichts und endet mit
  Exit-Code 3: Das Fenster zeigt *Nicht mehr nötig* mit „Der Intune-Dienst ist auf diesem Gerät nicht
  installiert.“, ohne Ticket-Angebot. `TerminalServer="Hide"`: Intune installiert auf Windows Server
  keine Apps.
  Der Cache enthält auch die Apps anderer Nutzer, und Ausgabe und Skriptprotokoll der Aktion landen im Bericht des Nutzers, der sie
  gestartet hat. Die Ausgabe nennt deshalb nur die Anzahl (*Installation retried for N app(s).*); das Protokoll nennt je App die ID, ob der
  Schlüssel ein Geräte- oder ein Nutzerschlüssel ist, den Zustand und den Fehlercode. Weder ein App-Name noch eine Nutzer-Objekt-ID steht
  darin. Ein Fehler nennt nur den Typ der Ausnahme, nie einen Registrypfad. Die App-Namen sieht ein Administrator im Intune Admin Center.
- **Speicherplatz freigeben** (`SelfX_Device_FreeSpaceUser.ps1`, danach `SelfX_Device_FreeSpace.ps1`): in der
  Zeile von Laufwerk `C:`, solange sie nicht in Ordnung ist. Der Nutzer sieht eine Bestätigung, die
  aufzählt, was gelöscht wird. Dann:
  1. Als Nutzer: leert den eigenen Papierkorb (nicht rückgängig zu machen), löscht die eigenen
     temporären Dateien und löscht den eigenen Teams-Cache nur, wenn Teams geschlossen ist. Teams wird
     nie geschlossen; läuft es, bleibt der Cache erhalten und SelfX sagt das.
  2. Als SYSTEM: `Dism.exe /Online /Cleanup-Image /StartComponentCleanup` mit festen Argumenten (nie
     `/ResetBase`, installierte Updates bleiben deinstallierbar), der Delivery-Optimization-Cache
     (`Delete-DeliveryOptimizationCache`, angeheftete Dateien bleiben) und Einträge älter als
     `MinimumAgeDays` in `Windows\Temp` und in den Intune-Inhaltsordnern (`Content\Incoming`,
     `Content\Staging`, `Windows\IMECache`). Die alten Einträge löscht `SelfXService.exe /cleanold:`: Es
     öffnet jeden Eintrag einmal, ohne einer Verknüpfung zu folgen, und löscht über dieses Handle, nur
     unterhalb dieser vier festen Ordner. Die Intune-Ordner werden übersprungen, solange
     `AgentExecutor.exe` oder `msiexec.exe` läuft oder dort in den letzten `ImeQuietMinutes` etwas
     geändert wurde. Das ist eine Heuristik; Windows bietet keine Abfrage für „keine Installation läuft“.
     Nutzer können in `Windows\Temp` schreiben. Ein Eintrag, den ein anderes Programm hält, bleibt liegen und
     hält das Löschen nicht auf. Der Helfer hört je Ordner nach 240 Sekunden von selbst auf und lässt den Rest für
     den nächsten Lauf. In seltenen Fällen wartet das Löschen selbst auf eine gehaltene Datei; dann beendet das
     Skript den Helfer nach 300 Sekunden und macht mit dem nächsten Ordner weiter. SelfX sagt dann, dass nicht
     alles geklappt hat, und das Protokoll nennt den Ordner.

  Am Ende zeigt SelfX den freien Platz vorher und nachher. Das kann bis zu einer Stunde dauern (DISM). Es
  ist nie Teil von *Alle Probleme beheben*. Liegt Windows nicht auf `C:`, ändere `Name` der Reparatur.
  Schwellen in `Health_Config.xml`:

  ```xml
  <DiskCleanup MinimumAgeDays="7" ImeQuietMinutes="60" />
  ```

  | Attribut | Standard | Bedeutung |
  |---|---|---|
  | `MinimumAgeDays` | `7` | Nur Einträge, die älter sind, werden in `Windows\Temp` und in den Intune-Inhalten gelöscht (1 bis 365). |
  | `ImeQuietMinutes` | `60` | Die Intune-Inhalte werden übersprungen, wenn sich dort in dieser Zeit etwas geändert hat (1 bis 1440). |

  Ein ungültiger Wert stoppt den SYSTEM-Teil, bevor etwas gelöscht wird. Eine Datei gilt nur als alt,
  wenn Erstellungs-, Schreib- und Änderungszeit alle älter als `MinimumAgeDays` sind.

## Geräteprotokolle für den Support

Mit *Protokolle an Support senden* sammelt SelfX alle Protokolle, die für eine
Fehleranalyse nötig sind. Danach öffnet sich eine E-Mail an den Support. Das klassische Outlook hängt den
Bericht an; mit einem anderen Mailprogramm öffnet sich der Ordner mit dem Bericht und der Nutzer hängt die
Datei selbst an (ein `mailto:`-Link kann keine Datei mitnehmen). **Nichts wird automatisch gesendet.** Der
Nutzer beschreibt das Problem und sendet die E-Mail selbst.

**Ablauf:**

1. Der Nutzer bestätigt. Der Dienst führt `SelfX_Device_CollectLogs.ps1` als SYSTEM aus.
2. Das Skript erstellt den Bericht in `%ProgramData%\SelfXService\Reports\<Nutzer-SID>`, als `.zip`
   (Standard) oder `.txt` (`DeviceLogs_Compress`).
3. Der Ordner ist geschützt: Vollzugriff für SYSTEM und Administratoren, Lesen nur für den
   anfragenden Nutzer. Berichte, die älter als 7 Tage sind, löscht der Dienst einmal am Tag.
4. Die Oberfläche kopiert den Bericht in den [Ordner des Nutzers](#ordner-des-nutzers) und öffnet die E-Mail. Bei
   eingeschaltetem Ticket ist der Empfänger die Adresse, an die auch das Ticket geht (die passende Zuordnung, sonst
   `Ticket_Mail`); bei ausgeschaltetem Ticket ist es `Support_Mail` (siehe [Hilfe-Fenster](#hilfe-fenster)).
5. Welches Mailprogramm sich öffnet:
   - *Klassisches Outlook:* Empfänger, Betreff, Text und der Bericht als Anhang.
   - *`outlook.exe /a`* (klassisches Outlook ohne Programmierschnittstelle): der Bericht als Anhang; den Empfänger trägt
     der Nutzer ein.
   - *Neues Outlook oder anderes Mailprogramm:* Empfänger, Betreff und ein Text, der keinen Anhang behauptet. Der Explorer
     öffnet den Ordner mit markiertem Bericht; der Nutzer hängt ihn an. Ein Text, der für den Link zu lang ist, wird um
     ganze Zeilen gekürzt und endet mit einem Hinweis, der die Datei nennt.
6. Das Ergebnis zeigt bei jedem Ausgang die [Vorgangsnummer](#vorgangsnummer) des Sammelns; damit findet der Support den
   Bericht dieses Laufs.

<a id="ordner-des-nutzers"></a>
**Ordner des Nutzers (Ticket-Datei und Kopie des Berichts).** SelfX legt die Datei des Tickets
(`TicketInfo-<Gerät>-<Zeit>.txt`, der ganze Text des Tickets) und die Kopie des Berichts
(`DeviceLogs-<Gerät>-<Zeit>.zip` oder `.txt`) in einen Ordner im eigenen *Downloads*-Ordner des Nutzers: `SelfX-Berichte`
auf Deutsch, `SelfX Reports` auf Englisch (UI-Schlüssel `Report_Folder_Name` der Fenstersprache). Das Ergebnis nennt nur
die Datei und *Downloads › SelfX-Berichte*, nie den ganzen Pfad des Profils.

- Der Ordner wird nur genutzt, wenn *Downloads* ein lokaler Ordner auf einem festen Laufwerk (kein Netzwerkpfad, kein
  Netz- oder Wechsellaufwerk) im Profil des Nutzers ist, wenn weder *Downloads* noch ein Ordner zwischen Profil und
  *Downloads* noch der Ordner darunter eine Junction oder ein Link ist, wenn *Downloads* nicht in einem OneDrive-Ordner liegt
  (der Bericht enthält Protokolle und soll nicht synchronisiert werden), wenn der Ordner dem Nutzer gehört und wenn kein
  anderes Konto ein Recht darauf hat. Sonst nimmt SelfX `%LOCALAPPDATA%\SelfX\Reports` (mit denselben Prüfungen), nennt
  „einem SelfX-Ordner deines Benutzerprofils“ und schreibt den Grund (nicht den Pfad) ins Nutzerlog. Ein *Downloads*-Ordner,
  der aus dem Profil verschoben wurde (zum Beispiel nach `D:\Downloads`), wird deshalb nicht genutzt: Dort können andere Konten
  neue Ordner oft lesen.
- Rechte: SelfX legt den Ordner mit Rechten nur für den Nutzer, SYSTEM und die Administratoren an, nicht von oben geerbt. Ein
  vorhandener Ordner, auf den ein anderes Konto ein Recht hat (auch eine Regel, die nur neue Dateien erben würden), wird nicht
  genutzt. Alles läuft mit den Rechten des angemeldeten Nutzers; kein SYSTEM-Prozess schreibt dort.
- Dateien, die eine frühere Version in einen Ordner geschrieben hat, den SelfX jetzt ablehnt, bleiben dort mit ihren Rechten;
  SelfX löscht oder ändert sie nicht. Lösche sie von Hand, wenn andere Konten den Ordner lesen können.
- Dateien werden als neue Dateien geschrieben; SelfX folgt dort nie einem Link. Beim nächsten Ticket oder Bericht löscht
  SelfX eigene Dateien dieser beiden Namensmuster, die älter als 14 Tage sind, in diesem Ordner und im früheren Ordner
  `%LOCALAPPDATA%\SelfX\Reports`; nie andere Dateien, Ordner oder Dateien eines anderen Kontos und nichts durch einen Link.
  Es gibt keinen Zeitgeber und kein Aufräumen beim Start. Ein Ordner mit dem Namen einer früher gewählten Sprache bleibt
  stehen.
- Die Ticket-Datei enthält den ganzen Text des Tickets, mit der Beschreibung des Nutzers.
- Lässt sich weder *Downloads* noch der Rückfallordner nutzen, öffnet sich kein Mailprogramm: Das Ergebnis sagt, dass SelfX
  keinen Ordner für die Datei anlegen konnte, das Nutzerlog nennt den Grund. Fehlermeldungen erscheinen in Anzeige und Log
  ohne Pfade.
- Die Deinstallation entfernt den Ordner nicht: Er gehört zu den Daten des Nutzers.

**Was ein normaler Nutzer sieht:** Der Bericht wird pro Nutzer gekürzt. Administratoren mit
erhöhten Rechten erhalten den vollständigen Bericht. Normale Nutzer sehen:

| Bereich | Administrator | Normaler Nutzer |
|---|---|---|
| Sitzungen, Profile, Prozesse | alle | nur die eigenen |
| Konto der Geräteregistrierung, Kennungen | ja | nein (nur Typ und Status) |
| Befehlszeilen von Prozessen | ja | nein (nur Name und Startzeit) |
| Inhalt der Intune- und Windows-Update-Protokolle | ja | nein (nur Dateiname, Größe, Zeit) |
| Text der Ereignisse | ja | nein (nur Zeit, Kennung, Stufe, Anbieter) |
| E-Mail-Adressen und Namen anderer Nutzer | unverändert | ersetzt |
| SelfX-Geräteprotokolle | ja | nein |
| Eigene SelfX-Nutzerprotokolle | ja | ja |
| Eigene Aktionen (`Own-Actions.txt`) | nein (der Administrator-Bericht enthält die vollständigen Protokolle) | ja, nur die eigenen Aktionen, gefiltert |
| Problembericht (`SelfX-Problembericht.md`) | ja, für das eigene Konto, gefiltert | ja, gefiltert |
| `SelfXService.Requests.log`, die älteren Dateien `.old`, `.2.old`, `.3.old` beider Dienstprotokolle und Lauf-Dateien aus `Logs\Runs` (Debug-Modus) | ja, ungefiltert (Lauf-Dateien: letzte `DeviceLogs_Days` Tage, je 1 MB, innerhalb der 30 MB) | nein |

Im Nutzermodus werden E-Mail-Adressen und fremde SIDs vor dem Schreiben ersetzt, auch an
Stellen, die nicht ausdrücklich gekürzt werden. Die ausgelassenen Bereiche sind im Bericht
selbst vermerkt.

**Die Zusammenfassung der Ereignisprotokolle** (Abschnitt 8) zeigt Fehler und Warnungen der
letzten `DeviceLogs_Days` Tage, gezählt nach Anbieter und Ereignis-Kennung. Der Meldungstext
fehlt bewusst, weil er Namen, Pfade und Adressen enthalten kann.

**SelfX-Protokolle im Bericht:** Der Dienst fügt als SYSTEM die Protokolle aus
`%ProgramData%\SelfXService\Logs` hinzu (nur für Administratoren, ohne Nutzerordner). SelfX fügt im
Fenster die Protokolle des eigenen Nutzers hinzu. Auf einem PC stammen sie aus `Logs\Users\<SID>`; hat
dieser Ordner im Zeitraum kein Protokoll, nimmt SelfX stattdessen die eigenen Protokolle aus `%LOCALAPPDATA%\SelfX\Logs` (der Rückfall des
Protokolls, siehe [Ort des Nutzerprotokolls](#terminal-server-log-place)), mit denselben Prüfungen: kein Link, nur Dateien des Nutzers,
gefiltert wie der Rest. Die Nutzerordner werden nie als SYSTEM
gelesen. Ein Nutzer könnte sie sonst über Verknüpfungen auf geschützte Dateien umlenken.

**Eigene Aktionen eines normalen Nutzers.** Das Sammelskript (SYSTEM) fügt dem Bericht eines normalen Nutzers zwei Teile hinzu.
Der Nutzer ist der, den der Dienst am Pipe-Client gelesen hat (`SELFX_CALLER_SID`); eine Anfrage kann keinen anderen nennen.

- *Eigene Aktionen* (`SelfX-Logs\Own-Actions.txt` in der `.zip`, ein Abschnitt in der `.txt`): Bei eingeschaltetem Debug-Modus die
  Lauf-Dateien aus `Logs\Runs`, deren Kopfzeile `Caller SID` der SID des Nutzers entspricht (höchstens 20 Aktionen der letzten 7 Tage,
  je 200 Ausgabezeilen, 1 MB je Datei). Die Zuordnung kommt aus dem Inhalt, den der Dienst geschrieben hat, nie aus einem Dateinamen;
  eine Datei, deren Name und Inhalt nicht zusammenpassen, ein Link oder eine Datei eines anderen Nutzers, eines Hintergrundlaufs oder einer
  Statusprüfung wird übersprungen. Ohne Debug-Modus gibt es keine Lauf-Dateien: Der Abschnitt enthält dann die End- und Ablehnungszeilen der
  eigenen Aktionen aus `SelfXService.log` und `SelfXService.Requests.log` mit ihren älteren Dateien (Zeit, Skript, Ergebnis, Vorgangsnummer,
  Grundcode einer Ablehnung; höchstens 30; die ganze Ausgabe einer Aktion aus dem Anfrageprotokoll) und die Zeilen der
  Skriptprotokolle mit einer dieser Vorgangsnummern. Hat der Dienst nach dem Ende von PowerShell Prozesse einer Aktion beendet, zeigt ihre
  Zeile (oder ihre Lauf-Datei) `R33: <n> processes ended`. Der Dienst schreibt die SID des Aufrufers vor dem Kontonamen in diese Zeilen (`for <SID>`,
  `from <SID>`); das Sammelskript vergleicht nur diese SID. Zeilen ohne SID werden nie
  zugeordnet; eine feste Zeile im Abschnitt sagt das. Eine Vorgangsnummer wird nur verwendet, wenn der Dienst sie diesem Nutzer zugewiesen hat.
  `Logs` und `Logs\Runs` werden nur gelesen, wenn sie Ordner (kein Link) sind, die nur SYSTEM und Administratoren besitzen und ändern dürfen;
  sonst sagt eine feste Zeile, dass nichts gelesen wurde.
- *Problembericht* (`SelfX-Problembericht.md`): feste Felder (SelfX-Version aus `SelfX.Code.json`, Windows-Build, Modus, Vertrauensmodus,
  Aktions-IDs aller Katalogeinträge, die das Skript starten, Skript, Exitcode, Vorgangsnummer, Grundcode, Zeiten) und die letzten 80 gefilterten
  Protokollzeilen der gewählten Aktion. Die Regel, für beide Quellen: die neueste fehlgeschlagene Aktion (Exitcode ungleich 0, Zeitlimit,
  Ablehnung), sonst die neueste; Statusprüfungen nie. Eine feste Zeile im Bericht sagt das, und dass die Vorgangsnummer von der im Ticket
  abweichen kann. Felder werden maskiert und geprüft; die Protokollzeilen stehen in einem eingerückten Codeblock, so dass keine Zeile zu
  einer Überschrift, einem Link oder HTML werden kann. Ein erhöhter Administrator bekommt den Problembericht für die Aktionen des eigenen
  Kontos auch (gefiltert), aber kein `Own-Actions.txt`.

Beide Teile laufen durch den Datenschutzfilter (`Sources\SelfXPrivacy.ps1`), dieselbe Grundlage wie der Text für Copilot Chat: Profilpfade (auch
mit `/` und mit Leerzeichen) werden `%USERPROFILE%` oder `C:\Users\<user>`, Kontonamen ab drei Zeichen, `DOMÄNE\Name`, `<Gerät>\Name` und UPNs
Platzhalter, SIDs *User-1*, *User-2* (dieselbe SID bekommt im Bericht immer denselben Namen), IPv4-, IPv6- und MAC-Adressen, der Server eines
UNC-Pfads, Hostnamen der eigenen DNS-Domäne, Bearer-Token, JWT-Form, `password=`, `secret=`, `...key=` (bis zum Leerzeichen) und
Verbindungszeichenfolgen (`Server`, `Host` und `Database` nur zusammen mit einem weiteren Teil). Der Gerätename bleibt. Jede Zeile ist auf 4000
Zeichen und 2 Sekunden je Muster begrenzt, alle Zeilen eines Berichts auf 30 Sekunden; eine Zeile, die der Filter nicht verarbeiten kann, wird
ersetzt, und nach den 30 Sekunden beendet eine feste Zeile den Teil; eine ungefilterte Zeile wird nie geschrieben.
<a id="privacy-filter-limits"></a>**Der Filter ist nicht vollständig.** Er ist eine Liste von Mustern, keine Liste erlaubter Wörter. Stehen bleiben: der Name einer Person
im Freitext, ein Servername ohne Domäne außerhalb eines UNC-Pfads, Hostnamen auf einem Gerät ohne primäres DNS-Suffix, Hostnamen anderer
Domänen und Mandanten-Adressen ohne `@`, GUIDs (Mandant, Gerät), ein kurzes Geheimnis ohne Schlüsselnamen davor. Ein Wert, der wie ein Hash
aussieht, kann fälschlich entfernt werden.

**Aktionen, die das ganze Gerät lesen.** Zwei Aktionen laufen als SYSTEM für jeden Nutzer und lesen Daten aller Nutzer des Geräts. Ihre
Ausgabe und ihr Skriptprotokoll gehören zum Bericht des Nutzers, der sie gestartet hat; sie nennen deshalb nichts von anderen Nutzern:
*App-Installationen erneut versuchen* (`SelfX_Apps_RetryInstall.ps1`, siehe oben) und *Defender-Schnellscan*
(`SelfX_Defender_QuickScan.ps1`). Der Schnellscan prüft das ganze Gerät; seine Ausgabe sagt, wie viele Bedrohungen Defender gefunden hat, und
verweist auf die Windows-Sicherheit, sein Protokoll nennt nur die Anzahl, nie einen Bedrohungsnamen oder einen
Dateipfad. Fehler beider Aktionen nennen nur den Typ der Ausnahme.

Ordnerrechte und Ablageort des Berichts ändern sich nicht.

**Exitcodes des Sammelskripts:** `0` Bericht erstellt, `1` Fehler, `2` anfragender Nutzer unbekannt.

<a id="network-measurements"></a>
## Netzwerk-Messungen

Optional und standardmäßig aus. Die Datei `Network_Test_Config.xml` fügt auf der Seite *Systeminformationen*
im Bereich Netzwerk den **Verbindungstest** hinzu. Er beantwortet die Frage jedes Support-Anrufs: Liegt es am
WLAN oder Router, am Internet, an den Microsoft-Diensten für die Geräteverwaltung oder am Firmennetz (VPN)?

- **Vier Zeilen** mit Ampelsymbol: *Lokales Netzwerk (WLAN, Router)*, *Internet*, *Microsoft-Dienste (Intune,
  Entra ID)*, *Firmennetz*, dazu eine fünfte Zeile für die [Netzlaufwerke](#network-drives), wenn du diese Stufe
  einschaltest. Jede zeigt *erreichbar*, *teilweise erreichbar*, *nicht erreichbar* oder
  *nicht gemessen*.
- **Ein Satz**, der sagt, was vermutlich nicht stimmt, zum Beispiel „Das Internet ist nicht erreichbar.“, „Das
  Internet funktioniert, das Firmennetz ist nicht erreichbar: VPN prüfen.“ oder „Alles ist erreichbar.“.
- **Einzelwerte** je Ziel: Dauer der Namensauflösung und Zeit bis zum Aufbau einer TCP-Verbindung. Das
  Standardgateway wird mit einem Ping gemessen.

Die Zeilen und der Satz gehören zu *Kopieren*, *Exportieren*, dem Support-Bericht und dem Ticket.

```xml
<Network_Test_Config>
  <Settings Enabled="True" Gateway="True" Microsoft="True" HostNames="True" Drives="False" Samples="3" TimeoutMs="2000" />
  <Targets>
    <Target Label="Intune-Dienst" Host="manage.microsoft.com" Port="443" Group="Microsoft" />
    <Target Label="VPN-Gateway" Host="vpn.example.org" Port="443" Group="Company" Kind="Vpn" />
    <Target Label="Dateiserver" Host="files.example.org" Port="445" Group="Company" Kind="Intranet" />
  </Targets>
</Network_Test_Config>
```

| Einstellung | Bedeutung |
|---|---|
| `Enabled` | `True` schaltet die Messungen ein. Standard: `False`. |
| `Gateway` | `True`: Antwortzeit zum Standardgateway messen (Gruppe *Local*). |
| `Microsoft` | `True` (Standard): die Ziele der Gruppe *Microsoft* messen. `False` lässt die Gruppe weg. |
| `HostNames` | `True` (Standard): die Zeilen zeigen Hostname und Port. `False`: nur das Ergebnis wird gezeigt, damit interne Hostnamen nicht in *Kopieren*, *Exportieren* und im Ticket stehen. |
| `Drives` | `True`: eine weitere Stufe prüft die Dateiserver der Netzlaufwerke, siehe [Netzlaufwerke](#network-drives). Standard: `False`. |
| `Samples` | Messungen je Wert (1 bis 5, Standard 3). |
| `TimeoutMs` | Wartezeit je Messung (200 bis 5000 ms, Standard 2000). |

| Attribut eines Ziels | Bedeutung |
|---|---|
| `Label` | Anzeigename (Buchstaben, Ziffern, `.`, `_`, `-`, Leerzeichen; bis 40 Zeichen; keine Bezeichnung doppelt). |
| `Host` | Ein DNS-Name oder eine IPv4-Adresse, ohne `https://`, ohne Pfad, ohne Port. |
| `Port` | Optional (1 bis 65535). Mit Port wird auch die Zeit bis zum Aufbau einer TCP-Verbindung gemessen. Eine IPv4-Adresse braucht einen Port. |
| `Group` | Zu welcher Zeile das Ziel gehört: `Local` (Drucker, lokales Gerät), `Internet` (öffentliche Adresse), `Microsoft` (Microsoft-Dienst) oder `Company` (Firmennetz). Ohne Gruppe wird das Ziel gemessen und angezeigt, zählt aber nicht für das Ergebnis. |
| `Kind` | Nur mit `Group="Company"`: `Vpn` (über VPN erreichbar: der Hinweis lautet „VPN prüfen“) oder `Intranet` (am Standort erreichbar: der Hinweis bittet, die Netzwerkverbindung am Standort zu prüfen). |

Es werden höchstens **12 Ziele** gelesen. Die Datei wird mit vier Zielen der Gruppe *Microsoft* (TCP 443)
ausgeliefert: `manage.microsoft.com` (Intune), `login.microsoftonline.com` und `graph.windows.net` (Entra-ID-
Anmeldung und -Verzeichnis) sowie `enterpriseregistration.windows.net` (Geräteregistrierung). Quelle ist der
Microsoft-Learn-Artikel *Network endpoints for Microsoft Intune* (geprüft am 27.11.2026); Microsoft ändert die
Liste von Zeit zu Zeit, vergleiche sie, bevor du dich darauf verlässt. Die Gruppe schaltest du mit
`Microsoft="False"` ab.

**Wie der Satz gewählt wird:** Der Router antwortet nicht und das Internet ist nicht erreichbar: *WLAN oder
Router*. Das Internet ist nicht erreichbar: *Internet*. Das Internet funktioniert, die Microsoft-Dienste sind nicht
erreichbar: *Microsoft-Dienste* (Firewall oder Proxy prüfen). Das Internet funktioniert, das Firmennetz ist nicht
erreichbar: *VPN prüfen* (`Kind="Vpn"`) oder *Netzwerkverbindung am Standort prüfen* (`Kind="Intranet"`). Manche
Firewalls verwerfen Ping: Ein Gateway, das nicht antwortet, während das Internet funktioniert, wird **nicht** als
„Router ausgefallen“ gemeldet. Der Test *Internet erreichbar* der Systeminformationen zählt als ein Internet-Ziel.

**Ziele wählen:** Du bestimmst, was gemessen wird. Ein **Firmenname** zeigt, ob VPN oder Standort funktionieren.
Nimm nur Adressen, die deine Organisation betreibt oder die Microsoft dokumentiert. Benutzer können Ziele
weder hinzufügen noch ändern.

**Sicherheit:** Die Ziele stammen nur aus der Datei, die nur Administratoren ändern können. `Host`, `Port`,
`Group` und `Kind` werden streng geprüft. Das Gerät sendet nur eine Namensabfrage, Ping-Pakete an das Gateway und
Verbindungsversuche zu den Zielen (sofort wieder geschlossen). Es werden keine Daten übertragen und kein Durchsatz
gemessen. Der gesamte Lauf endet nach **15 Sekunden**; Ziele, die bis dahin nicht erreicht wurden, erscheinen als
*nicht gemessen*. Die Datei kann jeder Benutzer auf dem Gerät lesen: keine geheimen Namen eintragen. Der
Assistent schreibt sie von der Seite *Verbindungstest* (siehe [Paketassistent](Assistent.md)).

**Vor dem Verteilen prüfen:** `tools\Test-SelfXNetworkMeasure.ps1` zeigt Einstellungen, Ziele mit Gruppe und Art
und ungültige Einträge. Mit `-Run` führt es die Messungen einmal auf dem aktuellen Gerät aus und gibt die
Zeilen und den Satz aus.

<a id="network-drives"></a>
### Netzlaufwerke

Die Zeile *Netzlaufwerke* der Seite *Systeminformationen* zeigt immer die Buchstaben der Netzlaufwerke des Nutzers. Dazu
gehören Laufwerke, die eine Gruppenrichtlinie oder ein Anmeldeskript verbunden hat, und gemerkte Laufwerke, die gerade
nicht verbunden sind; sie sind gekennzeichnet, zum Beispiel `P: (nicht verbunden)`. Zwei Einstellungen zeigen mehr. Beide sind standardmäßig aus:

| Einstellung | Datei | Wirkung |
|---|---|---|
| `SystemInfo_Drive_Paths` = `True` | `Tool_Config.xml` | Die Zeile zeigt Buchstabe und Netzwerkpfad, zum Beispiel `H: \\files.example.org\home`. Geht auch ohne den Verbindungstest. |
| `Drives="True"` | `Network_Test_Config.xml` | Eine weitere Stufe im Verbindungstest: Ist der Dateiserver jedes Laufwerks auf TCP-Port 445 erreichbar? Braucht `Enabled="True"`. Mit `HostNames="True"` (Standard) nennen ihre Zeilen die Server, auch wenn `SystemInfo_Drive_Paths` aus ist. |

**Was die Stufe tut:** SelfX fragt den Namen des Servers ab und baut eine TCP-Verbindung zu Port 445 auf. Es schließt die
Verbindung sofort wieder und sendet nichts darüber. Es meldet sich nicht an (kein Kerberos, kein NTLM), startet keine
SMB-Sitzung und öffnet keine Freigabe und keine Datei. Laufwerke auf demselben Server teilen sich eine Verbindung.
Höchstens 8 Server werden angesprochen, jeder mit der Wartezeit `TimeoutMs`, innerhalb der 15 Sekunden des ganzen Laufs.
Die Stufe läuft zuletzt und wartet höchstens den Rest dieser Zeit; ein Server, der bis dahin nicht an der Reihe war oder auf den
nicht die volle Wartezeit gewartet wurde, erscheint als *nicht gemessen*. Deine eigenen Ziele davor können die 15 Sekunden um eine
Wartezeit überziehen, weil ihre Grenze vor jeder Messung geprüft wird.

**Was der Nutzer sieht:** die Stufe *Netzlaufwerke* nach *Firma* und eine Zeile je Laufwerk (*Dateiserver von H:*).
Funktionieren Internet und Firmennetz, aber kein Dateiserver antwortet, sagt das der Satz. Ohne Netzlaufwerk gibt es weder
Stufe noch Zeile.

**Firewall:** Erlaube ausgehend **TCP 445** von den Geräten zu den Dateiservern, auch über das VPN, und die Antworten
dieser Verbindungen (eine zustandsbehaftete Firewall macht das von selbst). Beschränke die Regel auf die Dateiserver. Öffne
TCP 445 nie ins Internet. Die Namensabfrage braucht wie bisher DNS (Port 53) zu deinen DNS-Servern.

**Ticket und Copilot Chat:** Das Ticket nennt die Server nur als `<server 1>`, `<server 2>`; derselbe Server hat dieselbe
Nummer. Der Name der Freigabe bleibt. Enthält der Rest des Pfads ein `@`, und bei Laufwerken von SSHFS-Win
(`\\sshfs\benutzer@server`), zeigt das Ticket nur den Buchstaben. Der Text für Copilot Chat enthält weder die Netzlaufwerke noch das Ergebnis der
Prüfung. Schreibt der Nutzer den Namen eines dieser Server in die Beschreibung, wird auch daraus `<server 1>`.
Eine Ausnahme: Heißt ein Server wie ein Alltagswort (zum Beispiel `mail`, `office` oder `backup`), bleibt das einzelne Wort in der
Beschreibung stehen; `\\mail`, `mail.example.org` und `mail:445` werden ersetzt. Die Wörter sind eine feste Liste in `CopilotPrompt.ps1`. *Kopieren*
und *Exportieren* auf der Seite *Systeminformationen* enthalten die echten Namen; mit `HostNames="False"` zeigen die Zeilen
der Prüfung gar keine Namen. Im Ticket nicht ersetzt werden Texte, die der Nutzer schreibt, und Ziele, die du selbst in
`Network_Test_Config.xml` einträgst.

**Grenzen:**

- Eine Antwort auf Port 445 sagt, dass der Server erreichbar ist. Sie sagt nicht, dass der Nutzer die Freigabe öffnen darf.
- DFS: Ein Pfad, der mit der eigenen Domäne beginnt (`\\example.org\dfs\...`, verglichen mit `USERDNSDOMAIN` und `USERDOMAIN`),
  führt zuerst zu einem Domänencontroller. SelfX spricht ihn nicht an und zeigt *nicht geprüft*; das Laufwerk zählt nicht für das
  Ergebnis. Den Dateiserver dahinter kann die Prüfung nicht sehen. Ein DFS-Stamm auf einem einzelnen Server, eine andere Domäne und
  ein Gerät, dessen Anmeldung diese zwei Namen nicht setzt, werden nicht erkannt: Dort erreicht die Prüfung den Server des Namens,
  nicht den dahinter.
- Ein WebDAV-Laufwerk erkennt SelfX am `@` im Servernamen (`\\server@SSL\...`) oder am Ordner `DavWWWRoot`. Ein
  WebDAV-Laufwerk ohne beides sieht aus wie ein Dateiserver und wird auf TCP 445 geprüft.
- Laufwerke von WebDAV, Remotedesktop, Citrix, VMware, VirtualBox, WSL und SSHFS-Win stehen in der Liste, werden aber nicht geprüft.
  Ein Server, der SMB nur über QUIC oder auf einem anderen Port anbietet, erscheint als nicht erreichbar.
- Windows führt die Laufwerke je Anmeldesitzung. Wird SelfX als Administrator gestartet, können Laufwerke der normalen
  Sitzung fehlen. SelfX zeigt dann kein *nicht verbunden*, weil es falsch sein könnte.
- *Nicht verbunden* ist das, was Windows meldet: ein gemerktes Laufwerk, das nicht wiederhergestellt wurde. Ein Laufwerk, dessen Server
  während der Sitzung ausfällt, kann weiter als verbunden gelten; das zeigt die Prüfung der Dateiserver.

**Ausschalten:** Das Fenster liest die Einstellungen bei jedem Start. Gespeicherte Zeilen mit Servernamen, deren Einstellung jetzt
aus ist, lässt es weg. Die Datei `%LOCALAPPDATA%\SelfX\SystemInfo.json` des Nutzers wird nach der nächsten Erfassung neu geschrieben.
Das Statussymbol erfasst einmal je Stunde. Es liest `SystemInfo_Drive_Paths` nur beim Start und kann die Pfade deshalb bis zur
nächsten Anmeldung wieder in diese Datei schreiben; das Fenster zeigt sie nicht. `Drives` liest es bei jeder Erfassung.

**Richtlinie:** `SystemInfo_Drive_Paths` und `Network_Drives` lassen sich nur auf `Off` setzen ([Richtlinien](Policies.md)).

<a id="ticket"></a>
## Ticket per E-Mail

Optional und standardmäßig aus (`Ticket_Enabled` = `False`). Ist die Funktion an, zeigt der
Hilfe-Dialog die Zeile *Problem melden* mit der Schaltfläche *Ticket erstellen*.

**Ablauf (ohne erhöhte Rechte):**

1. Der Nutzer beschreibt das Problem (bis 3000 Zeichen).
2. SelfX fügt **immer** die Geräteinformationen hinzu: Gerätename, Windows-Version, SelfX-Version
   und die Angaben aus Systeminformationen und Gerätestatus. Der Nutzer kann sie nicht abwählen.
3. Die E-Mail wird **nur angezeigt**. Der Nutzer prüft sie und sendet sie selbst.

**Übergabe an das Mailprogramm:**

- *Klassisches Outlook:* Empfänger, Betreff, Text und die Datei `TicketInfo-<Gerät>-<Zeit>.txt`
  (der ganze Text des Tickets) als Anhang.
- *Neues Outlook oder anderes Mailprogramm:* Empfänger, Betreff und Text, kein Anhang (ein `mailto:`-Link kann keine
  Datei mitnehmen). Der Explorer öffnet den [Ordner des Nutzers](#ordner-des-nutzers) mit markierter Datei; der Nutzer
  hängt sie an. Manche Mailprogramme öffnen keinen Link mit mehr als etwa 1.800 Zeichen. Dann lässt SelfX die
  Geräteinformation als Ganzes weg und kürzt danach die Beschreibung von hinten um ganze Zeilen (eine einzelne lange
  Zeile an der letzten Wortgrenze, die noch passt); die Beschreibung bleibt ein geschlossener Block, die festen Felder
  bleiben immer.
  Ein Hinweis am Ende des Textes sagt, dass er gekürzt ist, und nennt die Datei mit dem ganzen Text.

**Aufbau des Betreffs:** `[<Ticket_Subject_Tag> <Art>] <Gerät>`, zum Beispiel `[SelfX Störung] PC-0815`. Mit einer
Gerätekategorie ist es `[<Ticket_Subject_Tag> <Art>] <Kategorie> - <Gerät>`. Die Art ist ein Wort in der Sprache des
Fensters (*Störung*, *Incident*, *Incidencia* ...). Das hilft bei Filtern.

Hat eine Zuordnung aus `Ticket_Config.xml` gegriffen, nennt der Betreff sie nach dem Gerätenamen: bei einer `GroupTag`-Regel (auch
mit `Category`) den Group Tag des Geräts, bei einer `OU`-Regel den ersten `OU=`-Teil der OU des Geräts, zum Beispiel
`[SelfX Störung] PC-0815 – DE-IT1-BER` oder `[SelfX Störung] PC-0815 – Berlin` bei `OU=Berlin,OU=Clients,DC=contoso,DC=com`.
Ohne passende Regel (Standard-Empfänger, eine am Gerät gesetzte Adresse oder die Adresse der Organisation aus der Richtlinie) und
auf einem Terminalserver wird nichts angehängt. Der Name einer Entra-Gruppe wird nie verwendet. Der Wert ist nur ein einfacher Name:
Buchstaben und Ziffern jeder Sprache, `.`, `_`, `-` und Leerzeichen, höchstens 64 Zeichen; ein OU-Name mit anderen Zeichen (zum
Beispiel `&`, `%` oder einem maskierten Komma) wird weggelassen. Der Betreff nennt nie die Aktion oder die Vorgangsnummer; die stehen
als Felder im Text.

**Text der E-Mail:** Die Bezeichnungen (*Zeitpunkt*, *Computer*, *Windows-Build*, *SelfX-Version*, *Vorgangsnummer* und
die übrigen) und die Überschriften *Nutzerbeschreibung* und *Geräteinformation* stehen in der Sprache des Fensters.
Der Zeitpunkt ist die Ortszeit des PCs mit dem Versatz zu UTC, im Datumsformat der Fenstersprache, zum Beispiel
`01.12.2026 19:52 Uhr (UTC+01:00)`; eine Einstellung dafür gibt es nicht. Beschreibung des Nutzers und
Geräteinformationen stehen je in einem Block: eine Zeile mit einem zufälligen Code (zum Beispiel
`────────── 4F7A2C9E ──────────`; der Code hat 8 Zeichen aus 0-9 und A-F), eine Leerzeile, der Text mit jeder Zeile um
vier Leerzeichen eingerückt, eine Leerzeile und dieselbe Zeile mit dem Code noch einmal:

```text
Nutzerbeschreibung:
────────── 4F7A2C9E ──────────

    Outlook startet nicht.
    Seit Montag.

────────── 4F7A2C9E ──────────
```

Vor der Beschreibung listet der Block *Bereits versucht* die Lösungen auf, die der Nutzer seit dem Öffnen des Fensters gestartet hat:
höchstens die 8 neuesten, je eine Zeile mit Uhrzeit, Name, Ergebnis, einem *Nein* auf *Hat das geholfen?* und der Vorgangsnummer eines Laufs
als SYSTEM. Der Nutzer sieht die Liste im Ticket-Dialog und kann sie weglassen. Lösungen zu einem Problem, das der Nutzer als gelöst
markiert hat, stehen nicht darin. Eine Einstellung dafür gibt es nicht. Ein Mailprogramm, das nur einen kurzen Text annimmt, bekommt die
Liste nur, solange Platz für die Beschreibung bleibt; die Datei enthält sie immer.

```text
Bereits versucht:
- 14:05 Teams startet nicht: Das hat geklappt. Hat das geholfen? Nein.
- 14:07 Netzwerkverbindung neu starten: Das hat nicht geklappt. Vorgangsnummer K7M2QX4P.
```

Welche Lösung SelfX nach einem *Nein* nennt, steht fest im Code (`$Script:SelfXNextSolutions` in `SelfXFlow.ps1`) und richtet sich nach der
Textgruppe (`Plain`) des Katalogeintrags. SelfX nennt nur Einträge, die dein Katalog auf diesem Gerät anbietet. Eigene Einträge ohne eine
dieser Textgruppen führen zum Ticket.

Der Code wird gewählt, nachdem der Text feststeht, und kommt in ihm nie vor. Ein getippter Text kann die Schlusszeile
deshalb nicht nachbauen und keine eigenen Felder anfügen. Eine Zeile, die wie eine Schlusszeile aussieht, oder ein
falsches Feld wie `Computer: EVIL` steht im Text ebenfalls eingerückt und ist im Block gut zu erkennen. Ein
Ticketsystem, das Markdown darstellt, zeigt den Block wörtlich als Code: Ein Link, ein Bild oder HTML im Text, zum
Beispiel im Namen eines WLANs aus den Geräteinformationen, wird nicht ausgeführt. Es gibt keine Markdown-Zäune. Die
Einrückung kostet bei einem Geräteblock mit rund 40 Zeilen etwa 150 Zeichen. Die E-Mail mit der Datei als Anhang
(klassisches Outlook) ist davon nicht begrenzt; braucht ein Mailprogramm einen kürzeren Text, fällt der Geräteblock
zuerst als Ganzes weg. Filter eines Ticketsystems, die die englischen Bezeichnungen lesen, müssen für die anderen Sprachen angepasst werden.

**Wer die E-Mail erhält.** Die Reihenfolge, von der höchsten Priorität:

1. **Registrywerte pro Gerät:** `TicketMail` (und optional `TicketCc`) in
   `HKLM\SOFTWARE\SelfX\Support`, von einem Administrator von Hand gesetzt. Dann zeigt das Hilfe-Fenster kein
   Telefon und keine Zeiten einer Zuordnung. Die Skripte des Paket-Assistenten setzen sie nie.
2. **Zuordnungen in `Ticket_Config.xml`.**
3. **`Ticket_Mail`** in `Tool_Config.xml`, sonst **`Support_Mail`**.

Wie Zuordnungen für mehrere Teams funktionieren und wie du sie mit Intune oder Active Directory einrichtest,
steht unter [Mehrere Organisationen](#multi-org).

Jede Adresse muss genau eine einfache Adresse sein. Ungültige Werte werden übersprungen. Der
Empfänger steht im Dialog. Der Nutzer kann ihn nicht ändern.

**Zuordnungen in `Ticket_Config.xml`.** Eine Zuordnung ist genau ein Group Tag oder genau eine OU, optional mit
einer Gerätekategorie, und immer ein Support-Postfach. Eine Kategorie allein ist keine Zuordnung. Der
Paket-Assistent schreibt die Datei; von Hand sieht sie so aus:

```xml
<Unit Id="U1" Mail="ber@example.com" Phone="+49 30 5555" Hours="Mo.-Fr. 08:00-17:00" />
<Unit Id="U2" Mail="kiosk@example.com" />
<Rule Source="GroupTag" Match="DE-BER" Category="Kiosk" Unit="U2" />
<Rule Source="GroupTag" Match="DE-BER" Unit="U1" />
<Rule Source="OU" Match="OU=Hamburg,OU=Standorte" Unit="U1" />
```

- `Unit` enthält den Kontakt: Empfänger (Pflicht), optional `Cc`, `Phone` (Ziffern, Leerzeichen und
  `+ ( ) . / -`, 3 bis 30 Zeichen) und `Hours` (Freitext bis 60 Zeichen). Telefon und Zeiten erscheinen nur im
  [Hilfe-Fenster](#hilfe-fenster) der passenden Geräte. Ein ungültiger Wert wird nicht angezeigt und im Protokoll
  vermerkt.
- `Rule` ist eine Zuordnung. `Source` ist `GroupTag` oder `OU`. `Match` ist der genaue Wert (Groß-/Kleinschreibung
  egal). Bei einer OU sind es ein oder mehrere ganze Bestandteile des Distinguished Name: `OU=Berlin` passt auf
  `OU=Berlin` und die OUs darunter, nie auf `OU=Berlin-Nord`. Statt `Match` können Profis einen `Regex` nutzen
  (wird überall im Wert gesucht, bis 300 Zeichen, Zeitlimit 200 ms).
- `Category` (optional) verfeinert die Regel: Auch die Gerätekategorie muss passen. **Eine Regel mit Kategorie
  gewinnt vor derselben Regel ohne**, egal wo sie steht: SelfX prüft erst alle Regeln mit Kategorie, dann die
  übrigen; in jeder Gruppe gewinnt der erste Treffer in der Datei.
- Ungültige Einträge werden übersprungen und im SelfX-Protokoll vermerkt. `Source="Category"` wird abgelehnt.
- Das Ticket nennt im Feld *Zuordnung* (im englischen Ticket *Assignment*), warum es an dieses Postfach geht, zum Beispiel
  `Zuordnung: U1, Rule 2 (GroupTag)`. Die Form `<Id>, Rule <n> (...)` ist ein technischer Wert und bleibt in jeder
  Sprache englisch, damit ein Ticketsystem ihn auswerten kann. Eine Adresse, die für das Gerät in der Registry steht,
  ergibt den Satz *auf diesem Gerät festgelegte Adresse* (im englischen Ticket *address set on this device*); ohne
  Treffer fehlt das Feld. Die Feldnamen folgen der Sprache des Fensters (siehe „Text der E-Mail“).
- **Vor der Verteilung prüfen:** `tools\Test-SelfXTicketRouting.ps1 -GroupTag ... -Category ... -OU ...` zeigt,
  welche Regel greift, mit oder ohne Kategorie, und warnt vor doppelten Zuordnungen. Das Skript sendet nichts.

**Postfächer:** Verwende nur gemeinsame Funktionspostfächer. `Ticket_Config.xml` liegt auf
jedem Gerät und kann von jedem Nutzer gelesen werden. Adressen, die nicht jeder sehen soll,
gehören in die Registrywerte pro Gerät.

**Sicherheit:** Empfänger und Kopie kommen nur aus den Administrator-Dateien und der Registry.
Felder werden bereinigt: keine Zeilenumbrüche im Betreff und feste Längen. Freitext und
Geräteinformationen stehen in Codeblöcken, damit ein Ticketsystem daraus keine Befehle ausführt.
Teste vor dem Einschalten, ob dein Ticketsystem das so behandelt. Das Protokoll nennt nur
das Ergebnis, nie den Text.

<a id="multi-org"></a>
## Mehrere Organisationen

Das brauchst du, wenn sich mehrere IT-Teams, Standorte oder Organisationen ein SelfX-Paket teilen und jedes die
Tickets seiner eigenen Geräte bekommen soll. Bei einer Organisation brauchst du nichts davon: Das Ticket geht an
`Ticket_Mail` oder `Support_Mail`. Ohne Zuordnungen kann je Organisationseinheit eine Gruppenrichtlinie oder je Gerätegruppe ein
Intune-Profil die Adresse jeder Organisation setzen ([Richtlinien: mehrere Organisationen](Policies.md#mehrere-organisationen));
sie gilt vor den Zuordnungen.

**Das Modell in einem Satz:** Eine *Zuordnung* ist genau ein Group Tag **oder** genau eine OU, wahlweise plus eine
Intune-Gerätekategorie, und immer ein Support-Postfach.

| Teil | Pflicht | Beispiel |
|---|---|---|
| Group Tag (Autopilot) **oder** OU (Hybrid-Geräte) | eins von beiden | `DE-BER` oder `OU=Hamburg` |
| Gerätekategorie (Intune) | optional | `Kiosk` |
| Support-Postfach | ja | `ber@contoso.example` |
| Cc, Telefon, Servicezeiten | optional | `+49 30 5555 100`, `Mo.-Fr. 08:00-17:00` |

Eine Kategorie allein ist keine Zuordnung. Eine Zuordnung mit Kategorie gewinnt vor derselben ohne.

**Was je Zuordnung wechselt, was gleich bleibt.** Je Zuordnung: Empfänger, Cc, Telefon und Servicezeiten. Sie
gelten für die Ticket-Mail, das Hilfe-Fenster und die Mail mit den Geräteprotokollen. Alles andere ist für alle
Geräte des Pakets gleich: Name der Organisation, Werkzeugname, Logo, Farben, Wiki, Copilot und `Support_Mail`
(das ist dann nur noch der Kontakt bei Problemen mit SelfX selbst). Ein Erscheinungsbild je Organisation gibt es
nicht.

### So findet SelfX das Postfach

SelfX fragt weder Entra ID noch Active Directory noch Microsoft Graph. Es liest nur zwei lokale Werte in `HKLM`.
Deshalb braucht es kein Token und keine App-Registrierung, und Nutzer können das Ergebnis nicht ändern.

```mermaid
flowchart LR
  A[Entra-Gerät: Group Tag oder Kategorie] --> B[Dynamische Gerätegruppe]
  B --> C[Intune-Plattformskript, SYSTEM]
  C --> D["HKLM\SOFTWARE\SelfX\Support"]
  E[AD-Computerkonto in einer OU] --> F[Gruppenrichtlinien-Client von Windows, mit Kontakt zu einem DC]
  F --> G["HKLM\...\Group Policy\State\Machine"]
  D --> H[SelfX]
  G --> H
  H --> I[Support-Postfach]
```

*Das Bild: Intune schreibt Group Tag und Kategorie über ein Skript; Windows selbst schreibt die OU, wenn es die
Gruppenrichtlinien anwendet. SelfX liest beides und wählt das Postfach.*

| Wert | Wo SelfX ihn liest | Wer ihn schreibt | Geeignet für |
|---|---|---|---|
| Group Tag | `HKLM\SOFTWARE\SelfX\Support`, Wert `GroupTag` | je Group Tag ein Intune-Plattformskript (Paket-Assistent) | Autopilot- und Cloud-Geräte |
| OU | `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Group Policy\State\Machine`, Wert `Distinguished-Name` (ohne den Computernamen) | Windows, wenn es die Gruppenrichtlinien anwendet | Hybrid-Geräte, die regelmäßig einen Domänencontroller sehen |
| Kategorie | `HKLM\SOFTWARE\SelfX\Support`, Wert `Category` | je Kategorie ein Intune-Plattformskript (Paket-Assistent) | nur als Zusatz zu Group Tag oder OU |

Der Group Tag von Autopilot ist das Attribut `OrderID` des Entra-Geräts. Andere „Geräte-Tags“ gibt es in Entra nicht.

**Die Reihenfolge der Entscheidung** (nur unter Windows 11 und nur mit `Ticket_Enabled` = `True`):

1. `TicketMail` / `TicketCc`, von Hand gesetzt in `HKLM\SOFTWARE\SelfX\Support`. Dann erscheinen kein Telefon und
   keine Servicezeiten.
2. Zuordnungen **mit** Kategorie, in der Reihenfolge der Datei. Der erste Treffer gewinnt.
3. Zuordnungen **ohne** Kategorie, in der Reihenfolge der Datei. Der erste Treffer gewinnt.
4. `Ticket_Mail` aus `Tool_Config.xml`.
5. `Support_Mail` aus `Tool_Config.xml`.

Auf einem Terminalserver nutzt SelfX nie Zuordnungen; dort gilt `TerminalServer_Support_Mail`.

<a id="multi-org-ou"></a>
### Woher SelfX die OU kennt

SelfX baut keine Verbindung zu einem Domänencontroller auf. Windows schreibt den Wert, wenn es die
Computerrichtlinie anwendet: beim Start und im Hintergrund alle 90 Minuten plus bis zu 30 Minuten
([Microsoft Learn](https://learn.microsoft.com/windows/client-management/mdm/policy-csp-admx-grouppolicy#grouppolicyrefreshrate)).
Dafür braucht Windows Kontakt zu einem Domänencontroller (im Büro oder per VPN). Danach bleibt der Wert auch ohne
Kontakt stehen. Microsoft dokumentiert diesen Schlüssel nicht offiziell; er ist seit vielen Windows-Versionen
stabil.

| Situation | Was SelfX sieht |
|---|---|
| Richtlinie mit DC-Kontakt angewendet | die aktuelle OU |
| Homeoffice ohne VPN | die zuletzt bekannte OU |
| Computerkonto in eine andere OU verschoben | die alte OU, bis Windows die Richtlinie wieder mit DC-Kontakt anwendet |
| nur Entra Join, oder Richtlinie lief noch nie | keine OU: SelfX geht zur nächsten Stufe der Reihenfolge |

> **Empfehlung:** Nimm die OU nur für Geräte, die regelmäßig einen Domänencontroller sehen (am Standort oder mit
> Always On VPN). Für Geräte, die lange ohne DC arbeiten, und für Cloud-Geräte nimm den Group Tag: Intune setzt
> ihn über das Internet. Für Hybrid-Geräte im Mischbetrieb lege beide Zuordnungen an.

**Beispiel:** Das Notebook NB-0815 wandert von `OU=Berlin` nach `OU=Hamburg`, aber sein Nutzer arbeitet seit zwei
Wochen ohne VPN. SelfX sieht weiter `OU=Berlin` und schickt Tickets nach Berlin. Lösung: VPN verbinden,
`gpupdate /target:computer` ausführen und erneut prüfen. `gpresult /r /scope computer` zeigt, wann die Richtlinie
zuletzt angewendet wurde. Mit einer Zuordnung per Group Tag stimmt das Ticket, sobald das Intune-Skript gelaufen
ist.

Die OU wird in ganzen Teilen des Distinguished Name verglichen: `OU=Hamburg` trifft `OU=Clients,OU=Hamburg,…`, nie
`OU=Hamburg-Nord`. Schreib die OU so, wie sie im `distinguishedName` des Geräts steht; maskierte Zeichen wie `\,`
werden so verglichen, wie sie dastehen.

### Einrichten

**Cloud-Geräte (Autopilot):**

1. Schalte im Paket-Assistenten das Ticket ein und beantworte *Müssen Tickets anderer Organisationen oder Standorte
   an andere Postfächer gehen?* mit *Ja*. Dann trag die Zuordnungen ein.
2. Der Assistent schreibt `Ticket_Config.xml`, je Group Tag ein Skript (`Set-SelfXGroupTag-<Tag>.ps1`) und je
   Kategorie eins (`Set-SelfXCategory-<Kategorie>.ps1`) und nennt zu jedem Skript die Regel der dynamischen Gruppe.
3. Leg die dynamischen Gerätegruppen und die Plattformskripte an, wie in der
   [Installation](Installation.md#ticket-zuordnung-per-intune) beschrieben.
4. Prüf das Ergebnis (unten).

**Hybrid-Geräte:** Trag im Assistenten OU-Zuordnungen ein. Eine OU braucht kein Skript, nur Kategorien brauchen
eins. Warte, bis Windows die Richtlinie angewendet hat, und prüf dann.

### Beispiel: Contoso

| Zuordnung | Postfach |
|---|---|
| Group Tag `DE-BER` | `ber@contoso.example` |
| Group Tag `DE-BER` + Kategorie `Kiosk` | `kiosk@contoso.example` |
| OU `OU=Hamburg` | `hh@contoso.example` |
| OU `OU=Hamburg` + Kategorie `Kiosk` | `kiosk-hh@contoso.example` |

Prüf es vor der Verteilung mit `tools\Test-SelfXTicketRouting.ps1`. Es liest die Datei und sendet nichts:

```text
PS> .\Test-SelfXTicketRouting.ps1 -ConfigPath .\Ticket_Config.xml -OU 'OU=Clients,OU=Hamburg,DC=contoso,DC=example' -Category Kiosk
File: .\Ticket_Config.xml
Units: 4, rules: 4
Unit:  U4
To:    kiosk-hh@contoso.example
Cc:
Phone:
Hours:
By:    Rule 2 (OU+Category), with category
Ticket: Assignment: U4, Rule 2 (OU+Category)

PS> .\Test-SelfXTicketRouting.ps1 -ConfigPath .\Ticket_Config.xml -Category Kiosk
File: .\Ticket_Config.xml
Units: 4, rules: 4
No rule matches: the e-mail goes to Ticket_Mail (or Support_Mail) of Tool_Config.xml.
```

| Gerät | Postfach | Telefon im Hilfe-Fenster |
|---|---|---|
| Group Tag `DE-BER` | `ber@contoso.example` | ja, wenn eingetragen |
| Group Tag `DE-BER`, Kategorie `Kiosk` | `kiosk@contoso.example` | ja, wenn eingetragen |
| OU unter `OU=Hamburg` | `hh@contoso.example` | ja, wenn eingetragen |
| OU unter `OU=Hamburg`, Kategorie `Kiosk` | `kiosk-hh@contoso.example` | ja, wenn eingetragen |
| nur Kategorie `Kiosk` | `Ticket_Mail` / `Support_Mail` | nein |

### Prüfen und Fehler suchen

Auf dem Gerät: `Get-ItemProperty 'HKLM:\SOFTWARE\SelfX\Support'` und
`Get-ItemPropertyValue 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Group Policy\State\Machine' -Name 'Distinguished-Name'`.
Das SelfX-Protokoll nennt das Ergebnis, nie die Adresse: `Ticket recipient: assignment of the device: U3, Rule 4 (OU)`
oder `Ticket recipient: default recipient`. Ungültige Einträge erscheinen als Warnung, die mit `Ticket_Config.xml:`
beginnt.

| Was du siehst | Ursache | Was du tust |
|---|---|---|
| Tickets gehen an das Standard-Postfach | kein Wert in der Registry oder keine Zuordnung trifft | beide Registry-Schlüssel prüfen und `Test-SelfXTicketRouting.ps1` mit den Werten aufrufen |
| Tickets gehen an das falsche Team | Gruppen einer Art überschneiden sich | ein Gerät hat einen Group Tag und höchstens eine Kategorie; Gruppen trennen |
| Die Kategorie wirkt nicht | Skript fehlt oder Gruppe falsch | Wert `Category` prüfen; Gruppenregel `device.deviceCategory -eq "…"` prüfen |
| Altes Team nach Umzug in eine andere OU | OU ist veraltet (siehe [oben](#multi-org-ou)) | VPN, `gpupdate /target:computer` oder den Group Tag nutzen |
| OU ist leer | Gerät ist nur Entra-verbunden | den Group Tag nutzen |
| Tickets eines neuen Geräts gehen an das Standard-Postfach | das Gerät hat noch keinen Group Tag (Skript nicht gelaufen oder `OrderID` passt nicht zur Gruppenregel) und keine OU | Gerät in der dynamischen Gruppe und die Skript-Zuweisung prüfen; siehe [Installation](Installation.md#ticket-zuordnung-per-intune) |
| Telefon und Servicezeiten fehlen | `TicketMail` ist von Hand in der Registry gesetzt | `TicketMail` / `TicketCc` entfernen, wenn die Zuordnung gelten soll |
| Alter Wert nach Wechsel von Group Tag oder Kategorie | ein Skript setzt seinen Wert und entfernt ihn nie | alten Wert entfernen; siehe [Installation](Installation.md#ticket-zuordnung-per-intune) |
| Ein Wert wird nicht beachtet | ungültiger Wert (Buchstaben, Ziffern, Leerzeichen, `. _ -`, bis 64 Zeichen) | Wert korrigieren; Umlaute sind nicht erlaubt |

**Grenzen:** kein Erscheinungsbild je Organisation; keine Zuordnungen auf einem Terminalserver; die OU nur für
Hybrid-Geräte und nur so aktuell wie die letzte Anwendung der Richtlinie; Gruppenwechsel in Entra dauern eine Weile;
die Ticket-Funktion muss an sein.

**Sicherheit:** Nimm nur Funktionspostfächer. `Ticket_Config.xml` kann jeder Nutzer lesen; Adressen, die nicht
jeder sehen soll, gehören in die Registry (dann ohne Telefon und Servicezeiten). Die beiden Registry-Schlüssel
können nur Administratoren und SYSTEM schreiben. SelfX prüft jeden Wert beim Lesen. Der Nutzer sieht den
Empfänger und sendet die Mail selbst; ein falscher Wert führt höchstens zu einem falschen Empfänger, nie zu mehr
Rechten.

<a id="wiki"></a>
## Firmen-Wiki

Optional und standardmäßig aus (`Wiki_Enabled` = `False`). Ist die Funktion an und `Wiki_Url` gültig, zeigt
SelfX in der Navigation die Schaltfläche *Firmen-Wiki*. Ein Klick öffnet die Adresse im Standard-Webbrowser
des Nutzers, zum Beispiel eine Seite mit Tipps und Tricks deiner Firma. SelfX sendet dabei keine Daten.

| Einstellung | Bedeutung |
| --- | --- |
| `Wiki_Enabled` | `False` (Standard) oder `True`. |
| `Wiki_Url` | Adresse des Wikis. Nur `https://`, ohne Benutzername und Kennwort, höchstens 2000 Zeichen. Ist sie ungültig, wird die Schaltfläche nicht angezeigt und eine Warnung ins Protokoll geschrieben. |
| `Wiki_Name` | Optional. Name auf der Schaltfläche, bis 40 Zeichen. Leer = Text „Firmen-Wiki“ in der Sprache des Nutzers. |

Die Schaltfläche läuft im Nutzerkontext, der Dienst ist nicht beteiligt. Der Assistent (`tools\New-SelfXPackage.ps1`)
fragt die drei Werte ab.

<a id="copilot"></a>
## Copilot Chat

Optional und standardmäßig aus (`Copilot_Enabled` = `False`). Ist die Funktion an, zeigt der
Hilfe-Dialog die Zeile *Copilot Chat fragen* mit der Schaltfläche *Text vorbereiten* (bei eingeschaltetem Ticket unter dem Ticket).
**Nicht auf einem Terminalserver:** Auf Windows Server bietet SelfX Copilot Chat nie an, auch nicht mit
`Copilot_Enabled` = `True` (mit Warnung im Protokoll), damit keine Angaben eines Servers in Copilot Chat
gelangen. Der Paket-Assistent fragt bei einem Paket für Windows Server nicht danach.
Copilot Chat ist die Chat-Funktion in Microsoft 365. **SelfX nutzt keine Schnittstelle und kein
Token.** Der Nutzer fügt den Text selbst in Copilot Chat ein.

**Ablauf:**

Der Dialog hat drei Schritte mit der Anzeige „Schritt 1 von 3“. Er bleibt offen, während der Nutzer im Browser
arbeitet.

1. *Beschreiben:* Der Nutzer beschreibt das Problem mit eigenen Worten (optional, bis 1000 Zeichen) und wählt
   *Weiter*. SelfX baut den Text.
2. *Prüfen:* SelfX zeigt den fertigen Text in einer Vorschau. Der Nutzer kann ihn lesen und ändern (*Zurück* führt
   zu Schritt 1). *Kopieren und Copilot öffnen* kopiert den Text und öffnet die Adresse aus `Copilot_Url`.
3. *In Copilot einfügen:* Der Dialog zeigt, was im Browser zu tun ist (mit dem Firmenkonto anmelden, in das
   Eingabefeld klicken, Strg+V, senden, nur verstandene Schritte ausführen, keine Befehle eingeben). *Text erneut
   kopieren* kopiert den Text noch einmal, *Copilot erneut öffnen* öffnet dieselbe geprüfte Adresse noch einmal
   (nichts anderes). *Hilfe bei Problemen* erklärt drei Fälle: Copilot öffnet sich nicht, Copilot verlangt eine
   Anmeldung oder ist nicht verfügbar, Einfügen klappt nicht. SelfX prüft nicht, ob Copilot erreichbar ist, und
   greift selbst nicht auf das Netz zu.

Danach fragt der Dialog *Hat das geholfen?* *Ja, Problem gelöst* schließt den Dialog. *Nein, Ticket erstellen*
schließt ihn und öffnet den Ticket-Dialog (nur mit `Ticket_Enabled` und gültiger Ticket-Adresse; sonst heißt die
Schaltfläche *Nein, Support kontaktieren* und der Dialog zeigt die Adresse des Supports aus dem Hilfe-Fenster,
oder öffnet das Hilfe-Fenster, wenn es keine gibt). Im Ticket steht dann der Vermerk „Copilot Chat wurde versucht“
(als Feld `Copilot Chat: tried`; abwählbar) und die Beschreibung aus Schritt 1 (Häkchen *Meine Beschreibung
übernehmen*, an; bereinigt wie jede andere Ticketbeschreibung). Die Antwort von Copilot wird nie übernommen oder
gespeichert. Das Protokoll nennt nur Ereignisse ohne Inhalt: Text vorbereitet (Größe), kopiert, geöffnet, erneut
kopiert, erneut geöffnet, geholfen ja/nein, Ticket aus Copilot Chat.

**Einstiege** (nur mit `Copilot_Enabled`, gültiger `Copilot_Url` und Modus Client): das Hilfe-Fenster (unter dem
Ticket, mit dem Hinweis „Schnelle Hilfe, bevor du ein Ticket erstellst“), die Schaltfläche in der Navigation, die
Meldungsleiste nach einer fehlgeschlagenen Aktion („Nicht gelöst? Copilot fragen“) und die Seite *Gerätestatus*,
wenn mindestens eine Karte einen Fehler oder eine Warnung („Bald erledigen“) zeigt. Ein fehlendes Skript, ein
fehlender Bericht und ein nicht erreichbarer Dienst sind keine fehlgeschlagene Aktion und zeigen kein Angebot. Der
Dialog kann mit einer vorgegebenen Beschreibung in Schritt 2 starten; sie wird wie eine getippte bereinigt.

**Was im Text steht:** Windows-Version und Build, SelfX-Version und Sprache, Tage seit dem
letzten Neustart, Laufwerke (belegt in Prozent, frei in GB), der Gerätestatus und die Art der
Netzwerkverbindung (LAN, WLAN, Mobilfunk, VPN) sowie die Art des Proxys.

**Was nicht im Text steht:** Gerätename, Nutzername, Domäne, E-Mail-Adressen, IP- und
MAC-Adressen, Seriennummern, Protokolle, die VLAN-ID (sie steht in den *Systeminformationen* und im
Ticket, nicht im Text für Copilot), die [Netzlaufwerke](#network-drives). Taucht so etwas in der Beschreibung auf, ersetzt SelfX
es durch Platzhalter (zum Beispiel `<email>`). Die Erkennung ist nicht vollständig. Deshalb
sieht der Nutzer den Text vor dem Kopieren. Der Text ist auf 6000 Zeichen begrenzt.

Grenzen der Platzhalter:

- Namen, die der Nutzer selbst in die Beschreibung schreibt (zum Beispiel eines Kollegen), werden nicht
  ersetzt. Schritt 1 bittet darum, keine Namen zu schreiben.
- Eine Versionsnummer mit vier Teilen bis 255 hintereinander (zum Beispiel 4.18.2.1 oder 1.2.3.4.5) sieht wie
  eine IPv4-Adresse aus und wird ganz durch `<ip>` ersetzt. Versionsnummern wie 1.463.553.0 bleiben.
- Auf einem PC ohne Domäne (Arbeitsgruppe) wird der Rechnername durch `<device>` ersetzt, nicht durch
  `<domain>`.
- Die Zeilen zum Gerätestatus sind englisch, auch wenn das Fenster eine andere Sprache zeigt, damit Copilot sie
  auf jedem Gerät gleich liest.

| Einstellung | Bedeutung |
|---|---|
| `Copilot_Enabled` | `False` (Standard) oder `True`. |
| `Copilot_Url` | Adresse, die geöffnet wird. Standard `https://copilot.cloud.microsoft`. Muss mit `https://` beginnen, darf keine Zugangsdaten enthalten und höchstens 500 Zeichen haben. |
| `Copilot_Audience` | `User` (Standard): einfache Antworten. `Admin`: technische Antworten für IT-Personal. |
| `Copilot_Include_AppNames` | `True` (Standard): Namen fehlerhafter Firmen-Apps dürfen im Text stehen (nur Apps des Geräts und Apps, die in `Health_Config.xml` benannt sind; Apps von Nutzerkonten werden nicht genannt). `False`: nur ohne Namen und Fehlercodes. |
| `Copilot_Clear_Clipboard` | `False` (Standard) oder `True`: SelfX leert die Zwischenablage später. Siehe unten. |
| `Copilot_Clear_Clipboard_Seconds` | 30 bis 600, Standard 180. |
| `TerminalServer_Copilot` | Nur `Off` (Standard): Auf Windows Server wird Copilot Chat nie angeboten. Jeder andere Wert gilt als `Off`, und SelfX schreibt eine Warnung ins Protokoll. |

**Zwischenablage leeren (optional):** Mit `Copilot_Clear_Clipboard` = `True` startet SelfX beim
Kopieren einen Zeitgeber. Nach Ablauf leert SelfX die Zwischenablage, aber nur, wenn der Text
dieses Kopiervorgangs noch darin steht. SelfX liest dafür keinen anderen Inhalt. Hat der Nutzer
inzwischen etwas anderes kopiert, bleibt es unverändert.

Grenzen, die du kennen solltest:

- SelfX kann nicht erkennen, ob der Nutzer den Text eingefügt hat. Deshalb ist die Zeit mit
  180 Sekunden so gewählt, dass auch Anmeldung und Bestätigung in Copilot Chat Platz haben.
- Schließt der Nutzer SelfX früher, leert SelfX die Zwischenablage beim Schließen, mit derselben
  Prüfung (nur solange der Text dieses Kopiervorgangs darin steht). Füge den Text also in Copilot
  Chat ein, bevor du SelfX schließt. Hält gerade ein anderes Programm die Zwischenablage, versucht
  SelfX es noch einmal und schließt dann ohne Leeren (Warnung im Log).
- Der Verlauf der Zwischenablage (Win+V) wird nicht geleert. Dorthin gelangt der Text laut
  Windows-Bitte gar nicht erst. Das ersetzt keine DLP-Lösung.

**Anweisung an Copilot anpassen:** Die Anweisung steht in den Sprachdateien unter
`Copilot_Prompt_User` (für Nutzer) und `Copilot_Prompt_Admin` (für IT-Personal). Der Platzhalter
`{DATA}` muss genau einmal vorkommen. Der Text darf höchstens 3000 Zeichen haben. Hält er sich
nicht daran, nimmt SelfX den eingebauten Text.

**Sicherheit:** Die Adresse kommt nur aus `Tool_Config.xml`, die nur Administratoren ändern können.
SelfX stellt keine Netzwerkverbindung her und ruft keinen Dienst auf. Der Text wird aus lokalen
Werten erstellt. Das Protokoll nennt nur Zielgruppe, Länge und Host, nie den Text. Entscheide
vor dem Einschalten, ob deine Richtlinien erlauben, Text aus SelfX in Copilot Chat einzufügen.

<a id="logs"></a>
## Protokolle und Aufbewahrung

SelfX schreibt Protokolle nach `%ProgramData%\SelfXService\Logs`. Es gibt pro Skript und Tag eine Datei
`<Skript>_<Datum>.log`. Jede Zeile hat die Ortszeit des Geräts:

```text
2026-11-06 13:29:56.522 | Info    |  52068 | SelfX 3.1.1 opened: language de (setting de), page ''.
2026-11-06 13:30:04.426 | Warning |  52068 | Message (Warning): Windows restarts in about 30 seconds. ...
```

| Ordner | Inhalt | Lesbar für |
|---|---|---|
| `Logs` | Skripte als SYSTEM, `SelfXService.log` (Prüfspur des Dienstes), `SelfXService.Requests.log` (Anfragen, Ablehnungen, ganze Ausgabe der Aktionen), `Install.log`, `Uninstall.log` | SYSTEM und Administratoren |
| `Logs\Users\<SID>` | Skripte des Nutzers: Fenster, Statussymbol, Nutzeraktionen (auf einem PC; auf dem Terminalserver nur als Rückfall) | der Nutzer, SYSTEM und Administratoren |
| `%LOCALAPPDATA%\SelfX\Logs` | Dieselben Protokolle des Nutzers auf dem Terminalserver (Rückfall auf einem PC); siehe [Ort des Nutzerprotokolls](#terminal-server-log-place) | der Nutzer und Administratoren (Rechte des Profils); SYSTEM liest dort nie |
| `Logs\Runs` | Lauf-Dateien des [Debug-Modus](#debug-mode) (nur solange ein Administrator ihn eingeschaltet hat) | SYSTEM und Administratoren |

Das Fenster protokolliert seinen Start, jede Aktion und jede angezeigte Meldung. Protokolliert
werden auch das Ergebnis jeder Aktion und Sprachwechsel. Die Protokolle enthalten keine
Passwörter und keine Geheimnisse.

**Eine Meldung, ein Eintrag:** Jeder Eintrag beginnt mit seiner Uhrzeit. Eine Meldung mit Zeilenumbruch geht in der
nächsten Zeile weiter, eingerückt unter dem Text des Eintrags. Steuerzeichen (auch das Escape-Zeichen eines Terminals; der Tabulator bleibt)
und die Zeilen- und Absatztrenner von Unicode werden durch `?` ersetzt, wie in `SelfXService.log`. So kann kein Text,
der in ein Protokoll gelangt, zum Beispiel aus einer Fehlermeldung, einen eigenen Eintrag vortäuschen. Dieselbe
Funktion erledigt das für das Fenster, das Statussymbol und alle Skripte.

**Aufbewahrung:** Dateien, die älter sind als `Log_Retention_Days` (Standard **90** Tage), werden
gelöscht:

- Der Dienst löscht alte Protokolle in `Logs` einmal am Tag.
- Jeder Nutzer löscht alte Dateien in seinem eigenen Ordner, höchstens einmal am Tag. Der Dienst
  löscht dort nie. Ein Löschen als SYSTEM dürfte keinem Link folgen, den ein Nutzer angelegt hat.

`Uninstall.ps1` behält die Protokolle. Mit `-RemoveLogs` werden sie gelöscht.

**Eine Aktion als SYSTEM wiederfinden:** über die Vorgangsnummer. Was sie ist und wie sie vom Ticket zum Lauf führt: [Vorgangsnummer](#vorgangsnummer). Eine abgelehnte Anfrage hat am Anfang ihrer Zeile in `SelfXService.Requests.log` einen Grundcode (`[R15] ...`). Liste der Codes: [Architektur](Architecture.md#pipe-protokoll).

**Zwei Dienstprotokolle:** `SelfXService.log` ist die Prüfspur: Zeilen des Dienstes, die Start- und Endzeile jeder Aktion als SYSTEM
mit höchstens 8 Zeilen (256 Zeichen) ihrer Ausgabe und die Probleme der Prüfungen vor einem Start. `SelfXService.Requests.log` enthält,
was Anfragen auslösen: Ablehnungen (20 Zeilen je Minute, der Rest gezählt), Fehler von Anfragen und Verbindungen, die Statusprüfungen des
Fensters und die ganze Ausgabe jeder Aktion. Ein Nutzer kann höchstens 20 System-Aktionen je Stunde starten (dann `BUSY`, R39); jedes
Problem der Prüfungen vor einem Start kommt höchstens einmal je Grundcode und Stunde in `SelfXService.log`, und beide Grenzen gelten über
einen Neustart hinweg (`Cache\AuditLimits.json`). Jede Datei
rotiert bei 5 MB und behält drei ältere Dateien (`.old`, `.2.old`, `.3.old`; zusammen höchstens 40 MB). Details und Rechnung:
[Architektur](Architecture.md#two-service-logs).

**Windows-Ereignisprotokoll:** Der Dienst schreibt außerdem Ereignisse in ein eigenes Protokoll *SelfX*
(Ereignisanzeige: *Anwendungs- und Dienstprotokolle*): Sicherheitsereignisse, Aktionen als SYSTEM (gestartet,
erfolgreich, fehlgeschlagen) und Zeilen des Gerätestatus, die auf *Fehler* wechseln. Jeder angemeldete Nutzer
kann dieses Protokoll lesen; es enthält deshalb keine Nutzernamen und keine Detailtexte. Die SID des Nutzers,
der eine Aktion gestartet hat, steht nur mit `EventLog_CallerSid` = `True` darin; schalte das nur ein, wenn
dein SIEM sie braucht und deine Regeln für personenbezogene Daten es erlauben. `Uninstall.ps1` entfernt das
Protokoll. IDs und Felder: [Installationsanleitung](Installation.md#windows-ereignisprotokoll).

<a id="vorgangsnummer"></a>
## Vorgangsnummer

Die Vorgangsnummer verbindet einen Lauf eines Skripts als SYSTEM mit allem, was er hinterlässt: dem Ticket des Nutzers,
den Logs und den Windows-Ereignissen. Mit ihr findest du genau diesen Lauf, auch wenn mehrere Nutzer oder mehrere
Läufe desselben Tages im Log stehen. Uhrzeiten musst du nicht vergleichen.

**Was sie ist.** Der Dienst vergibt eine Vorgangsnummer mit 8 Zeichen (zum Beispiel `K7M2QX4P`), jedes Mal wenn er
ein Skript als SYSTEM startet. Er zieht die Zeichen zufällig aus `23456789ABCDEFGHJKMNPQRSTVWXYZ` (ohne 0, 1, I, L, O, U).
Sie ist kein Zähler und enthält weder Namen noch SID, Zeit oder Gerät. Sie berechtigt zu nichts: Keine Anfrage enthält
eine, und der Dienst liest nie eine. Das Fenster bekommt sie nur für `RUN` und `APPRETRY` zurück. Nutzeraktionen haben keine.
Technische Einzelheiten: [Architektur](Architecture.md#pipe-protokoll).

**Wo der Nutzer sie sieht.** Nach einem Fehlschlag oder einem Zeitlimit zeigt die Zeile des Ergebnisses sie.
*Protokolle an Support senden* zeigt sie bei jedem Ausgang, damit der Support den Bericht dieses Laufs findet. Ein Ticket,
das der Nutzer aus diesem Ergebnis öffnet (auch über *Copilot fragen* und dann *Nein, Ticket erstellen*), trägt sie im
Feld *Vorgangsnummer* (im englischen Ticket `Run ID`), mit dem Namen der Lösung bzw. der Zeile des Gerätestatus, zum Beispiel
`Vorgangsnummer: K7M2QX4P (Netzwerkverbindung neu starten)`. Ein Ticket aus dem Hilfe-Fenster oder der Navigation oder nach
einer Nutzeraktion hat dieses Feld nicht. Jedes Ticket kann außerdem auflisten, was der Nutzer seit dem Öffnen des Fensters versucht hat
(*Bereits versucht*); dort steht die Vorgangsnummer hinter jedem Lauf als SYSTEM.

**Vom Ticket zum Lauf.** Nimm die Nummer aus dem Ticket, dann:

1. `SelfXService.log` in `%ProgramData%\SelfXService\Logs` hat eine Start- und eine Endzeile des Laufs. Sie nennen das Skript,
   wer es angefordert hat, die Zeit, den Exitcode und die Laufzeit sowie die Zeiten der Datei- bzw. Signaturprüfung. War die Ausgabe
   länger als 8 Zeilen oder 256 Zeichen, steht die ganze Ausgabe in `SelfXService.Requests.log` unter `Output of run K7M2QX4P ...`.
2. Jede Zeile, die das Skript selbst geschrieben hat, beginnt mit `[Run K7M2QX4P]`. Sie stehen im Skriptlog
   `<Skript>_<Datum>.log` im selben Ordner und zeigen, was das Skript getan hat und wo es scheiterte.
3. Die Ereignisse 4010 (Start), 4011 (Erfolg) und 4012 (Fehlschlag) im Windows-Protokoll *SelfX* tragen die Nummer in
   ihrem letzten Feld. Im SIEM filterst du auf dieses Feld (Felder: [Installation](Installation.md#felder-für-ein-siem)).
4. Das Fenster hat zum Ergebnis eine eigene Logzeile in `Logs\Users\<SID>` geschrieben; sie endet genauso, mit `run K7M2QX4P`.

Die Maschinenlogs in `Logs` kannst du nur als Administrator lesen. Die Ereignisse kann jeder Nutzer lesen.

```powershell
# Start- und Endzeile des Laufs im Dienstlog und seine ganze Ausgabe im Anfrageprotokoll (als Administrator).
$runId = 'K7M2QX4P'
Select-String -LiteralPath (Join-Path $env:ProgramData 'SelfXService\Logs\SelfXService.log') -Pattern "run $runId" -SimpleMatch
Select-String -LiteralPath (Join-Path $env:ProgramData 'SelfXService\Logs\SelfXService.Requests.log') -Pattern "Output of run $runId" -SimpleMatch -Context 0, 40

# Was das Skript geschrieben hat: alle Skriptlogs des Ordners (als Administrator).
Get-ChildItem -LiteralPath (Join-Path $env:ProgramData 'SelfXService\Logs') -Filter '*.log' -File |
    Select-String -Pattern "[Run $runId]" -SimpleMatch

# Die drei Ereignisse des Laufs.
Get-WinEvent -FilterHashtable @{ LogName = 'SelfX'; Id = 4010, 4011, 4012 } |
    Where-Object { $_.Properties[$_.Properties.Count - 1].Value -ceq $runId } |
    Select-Object TimeCreated, Id, @{ Name = 'Script'; Expression = { $_.Properties[1].Value } }
```

**Was sie nicht ist.** Sie ist nicht die Nummer deines Ticketsystems. Die Hintergrundprüfung und `HEALTH` haben auch
Vorgangsnummern, aber nur in den Logs, nie in einem Ticket. Sie ersetzt nicht die Geräteprotokolle, die *Protokolle deines Geräts sammeln und per E-Mail an den Support senden* sammelt.

<a id="debug-mode"></a>
## Debug-Modus

Wenn sich ein Fehler mit den normalen Protokollen nicht finden lässt, kann ein Administrator für begrenzte Zeit einen
Debug-Modus des Dienstes einschalten.

**Einschalten.** Setze den Wert `DebugUntilUtc` (Text, `REG_SZ`) in `HKLM\SOFTWARE\SelfX\Diagnostics` auf einen Zeitpunkt in
UTC im Format `yyyy-MM-ddTHH:mm:ssZ`, zum Beispiel `2026-12-05T16:00:00Z`. Beispielskript für Intune:
[Debug-Modus mit Intune](Installation.md#debug-mode-with-intune).

- Die Installation legt den Schlüssel mit den Rechten des Vertrauensankers an (Eigentümer Administratoren; SYSTEM und
  Administratoren dürfen ändern, Nutzer lesen; Rechte nicht geerbt); die Deinstallation entfernt ihn. Es muss nur der Wert
  gesetzt werden.
- Der Dienst nutzt den Schlüssel nur, wenn ausschließlich SYSTEM und Administratoren ihn besitzen oder ändern dürfen (dieselbe
  Prüfung wie beim Vertrauensanker). Sonst bleibt der Debug-Modus aus, und der Dienst schreibt Ereignis 4018.
- Er gilt höchstens 72 Stunden nach der letzten Änderung des Schlüssels; ein späterer Zeitpunkt wird gekappt. Danach endet er
  von selbst. Früher beenden: Wert löschen. Ein Update von SelfX lässt einen Schlüssel, der wie erwartet ist, unverändert. Entfernt
  die Installation fremde Werte oder einen Unterschlüssel, bleibt der Wert, und die 72 Stunden beginnen ab diesem Zeitpunkt neu.
  Muss sie Eigentümer oder Rechte reparieren, löscht sie auch den Wert (Debug-Modus aus): Ein anderes Konto könnte ihn
  geschrieben haben. Liegt die
  letzte Änderung des Schlüssels mehr als 5 Minuten nach der Uhr des Geräts (die Uhr wurde zurückgestellt), ist sie ungültig:
  Der Debug-Modus bleibt aus.
- Ein und Aus sind die Ereignisse 4016 und 4017 im Protokoll *SelfX* ([Windows-Ereignisprotokoll](Installation.md#windows-ereignisprotokoll)).
- Auch eine Richtlinie kann ihn einschalten: `DebugUntilUtc` in `HKLM\SOFTWARE\Policies\SelfX` ([Richtlinien](Policies.md#die-werte)).
  Dort zählen die 72 Stunden ab dem ersten Mal, an dem der Dienst den Wert sieht.
- Keine Anfrage an den Dienst und keine Datei des Pakets kann ihn schalten. Er ist keine Einstellung in `Tool_Config.xml`.

Solange er an ist:

| Was | Wo | Grenze |
|---|---|---|
| Eine Lauf-Datei je Aktion als SYSTEM: Standard- und Fehlerausgabe, Exitcode, SID des Aufrufers, Zeiten | `Logs\Runs\<Zeit>-<Vorgangsnummer>-<Skript>.log` | 1 MB je Datei, 200 Dateien, 14 Tage |
| Eine Trace-Zeile je Anfrage an den Dienst: Art der Anfrage, Länge, Antwort, Grundcode, Dauer | `SelfXService.Requests.log` | 20 Zeilen pro Minute, der Rest in einer Summenzeile |
| Der Dienst setzt für die Skripte `SELFX_DEBUG` = `1`, und `Write-SelfXLog` kennt die Stufe `Debug`. Die mitgelieferten Skripte schreiben noch keine Zeilen dieser Stufe; eigene Skripte der Firma können sie nutzen. | `Logs\<Skript>_<Datum>.log` | wie jedes Protokoll |

Die Hintergrundprüfung bekommt keinen Debug-Modus. Ein Lauf, der im Debug-Modus begonnen hat, behält ihn bis zu seinem Ende.
Alte Lauf-Dateien werden einmal am Tag gelöscht, auch nach dem Ende des Debug-Modus. Die Dienstprotokolle behalten im
Debug-Modus ihre Größe (5 MB je Datei, je drei ältere Dateien, in jedem Modus); die älteren Dateien bleiben bei
`Log_Retention_Days`. Nur SYSTEM und Administratoren können `Logs\Runs` lesen; ist der
Ordner eine Verknüpfung oder hat ein anderes Konto ein Recht darauf, entsteht keine Lauf-Datei (eine Zeile in `SelfXService.log`).

Die Grenze von 200 Lauf-Dateien gilt für alle Läufe aller Nutzer: Viele Läufe verdrängen ältere Dateien. Start und Ende jedes
Laufs bleiben in `SelfXService.log`.

*Protokolle deines Geräts sammeln und per E-Mail an den Support senden* nimmt je Protokolldatei nur die letzten 2 MB auf. Für einen erhöhten Administrator nimmt es auch
`SelfXService.Requests.log`, die älteren Dateien beider Dienstprotokolle und die Lauf-Dateien aus `Logs\Runs` auf (ungefiltert, siehe [Geräteprotokolle für den Support](#geräteprotokolle-für-den-support)).
Ein normaler Nutzer bekommt beides nicht; sein Bericht enthält nur die eigenen Aktionen, gefiltert.

Größe: Ein Lauf belegt in `SelfXService.log` etwa 1 KB (etwa 1,5 KB mit Ausgabe außerhalb von ASCII). Der Trace fügt
`SelfXService.Requests.log` höchstens 2,6 KB pro Minute hinzu, 11,2 MB in 72 Stunden; diese Datei und ihre drei älteren Dateien
(je 5 MB) fassen das. Auf der Platte sind das höchstens 40 MB für beide Dienstprotokolle und 200 MB für Lauf-Dateien.

**Für Nutzer: ausführlich protokollieren.** In den *Einstellungen* kann jeder Nutzer *Ausführlich protokollieren (24 Stunden)*
einschalten. Dann schreiben Fenster und Statussymbol dieses Nutzers zusätzlich die Stufe `Debug` in seine eigenen Protokolle in
`Logs\Users\<SID>`, die er ohnehin lesen darf: je Anfrage an den Dienst eine Zeile (Art der Anfrage, Skript einer Aktion, Art
der Antwort, Exitcode, Dauer), den Wechsel einer Seite und die Antwort einer Aktion (Status, Exitcode, Dauer). Die Werte einer
Anfrage (Name einer Prüfung, ID einer App) und der Text einer Antwort werden nie geschrieben. Der Schalter liegt in
`HKCU\Software\SelfX` (`VerboseLogUntilUtc`) und endet nach 24 Stunden von selbst. Er schaltet nie den Dienst, schreibt nichts
nach `HKLM` und ändert nichts in `Logs\Runs`. Auf einem Terminalserver gilt dasselbe. Eine Richtlinie
(`User_Verbose_Log_Allowed` deaktiviert, [Richtlinien](Policies.md#die-werte)) graut den Schalter für alle Nutzer aus.

**Nie im Protokoll, auch nicht im Debug-Modus:** Inhalte von Nutzerdateien, die Zwischenablage, Tokens, Kennwörter und der
Text einer abgelehnten Anfrage. Neue Felder: Eine Lauf-Datei enthält Vorgangsnummer, Skript, SID des Aufrufers, erhöht oder
nicht, Start- und Endzeit (UTC), Ergebnis, Dauer der Prüfungen, Prozessstart, Laufzeit, die Zahl der Prozesse, die der
Dienst nach dem Ende von PowerShell beendet hat (nur wenn es welche gab, Grundcode `R33`), und die Ausgabe (`out` und `err`,
jede Zeile gesäubert wie im Dienstprotokoll). Eine Trace-Zeile enthält die Art der Anfrage (`PING`, `STATUS`, `HEALTH`,
`RUN`, `APPRETRY` oder `other`), ihre Länge, die Art der Antwort, den Grundcode und die Dauer.

<a id="branding"></a>
## Branding

Firmenlogo, Symbol und Farben stehen im Bereich `Branding` von `Tool_Config.xml`. Kopiere die
Bilder vor dem Paketieren nach `SelfX Service\Sources\Branding` (installiert nach
`%ProgramFiles%\SelfXService\Config\Branding`). Ein Wert, der mit `Branding\` beginnt, wird in
`Config\Branding` gesucht; ein anderer relativer Wert ist ein Standardbild von SelfX in `App`
(zum Beispiel `Repair.ico`, `logo.png`); ein vollständiger Pfad wird unverändert verwendet. Ein
relativer Wert mit `..` wird ignoriert. Ein Bild direkt in `Sources` (außerhalb von `Branding`)
hat keine Dateiklasse und bricht den Paketbau ab. Alle Schlüssel sind optional.

Die mitgelieferte `Tool_Config.xml` enthält **Platzhalter**: das Logo „YOUR LOGO“ und die Kontakte
`support@example.com` und `+1 555 0100`. Ersetze sie vor dem Paketieren durch deine Werte, oder leere sie,
um sie auszublenden. Die Firmenfarben und `Tool_Color` sind leer: SelfX zeigt seinen Akzent (`Ui_Accent`, Standard *Pink*).

| Schlüssel | Standard | Bedeutung |
|---|---|---|
| `Brand_Logo` | leer (kein Logo) | Logo oben in der Navigation. PNG, JPG, BMP, GIF oder ICO. Ein transparentes PNG passt zu beiden Designs am besten. |
| `Brand_Logo_Height` | `40` | Höhe in der Navigation (16 bis 120 Pixel). |
| `Brand_Icon` | `Repair.ico` | Symbol von Fenster, Taskleiste und Verknüpfungen. Eine 256 × 256-Pixel-`.ico` ergibt ein scharfes Bild. Das mitgelieferte `Repair.ico` ist eine pinke Kachel mit weißem Schlüssel (Taskleistenknopf, Verknüpfungen, Apps & Features); mit diesem Wert ist das Symbol im Fenster (Titelleiste, Alt+Tab) der SelfX-Schlüssel im Akzent (es wechselt mit dem Akzent). Jeder andere Wert wird unverändert gezeigt. Das Statussymbol zeigt immer den SelfX-Schlüssel. |
| `Brand_Accent_Color` | leer (nutzt `Tool_Color`, dann `Ui_Accent`) | Firmenfarbe als `#RRGGBB` für Schaltflächen und Auswahl im Fenster. Die Textfarbe wählt SelfX automatisch. Nie für das Statussymbol. |
| `Brand_TitleBar_Color` | Mica | Farbe der Titelleiste als `#RRGGBB`. Windows zeichnet sie hinter den Fensterknöpfen und wählt helle oder dunkle Symbole der Knöpfe selbst. Leer = Mica, oder der Fensterhintergrund, wo Mica aus ist (Kontrastmodus, Transparenzeffekte aus, Remotesitzung). Auf Windows ohne `DWMWA_CAPTION_COLOR` (Windows Server 2022) und ohne `SelfXNative.dll` malt das Fenster die Farbe selbst; sie reicht dann nicht unter die Fensterknöpfe. |
| `Brand_Run_Button_Color` | Akzentfarbe | Farbe der Start-Schaltflächen und von *Beheben*. |
| `Brand_Info_Button_Color` | Akzentfarbe | Farbe der Symbole „Mehr Informationen“. |

```xml
<Brand_Logo>Branding\contoso.png</Brand_Logo>
<Brand_Logo_Height>48</Brand_Logo_Height>
<Brand_Icon>Branding\contoso.ico</Brand_Icon>
<Brand_Accent_Color>#E20074</Brand_Accent_Color>
<Brand_TitleBar_Color>#3A0021</Brand_TitleBar_Color>
```

SelfX behält jede Fläche in der eingestellten Farbe. Nur Text und Symbole in einer Firmenfarbe (Akzent, *Mehr Informationen*)
und der Rand der Start-Buttons werden heller oder dunkler, wenn sie sonst nicht lesbar wären (WCAG AA: 4,5:1 für Text, 3:1 für
Ränder); Text auf einer farbigen Fläche ist weiß oder schwarz, je nachdem, was lesbar ist. Mit einem Kontrastdesign von Windows
nutzt SelfX nur die Farben von Windows und keine Firmenfarbe.

**Akzent des Fensters, in dieser Reihenfolge:** `Brand_Accent_Color` (gültiges `#RRGGBB`), sonst `Tool_Color` (benannte Farbe; ein
unbekannter Name bleibt beim bisherigen Cyan), sonst der Akzent *Pink* oder *Blau*: die Wahl des Nutzers (`HKCU\Software\SelfX`,
Wert `Accent`; nur `Pink` oder `Blue`, alles andere gilt als nicht gesetzt), sonst `Ui_Accent`, sonst *Pink*. Das Statussymbol
nutzt nur den Akzent, nie eine Firmenfarbe. Hinweis: `Tool_Color` kennt eigene benannte Farben, die ebenfalls `Pink` und `Blue`
heißen; das sind andere Farbtöne und nicht die Akzente von `Ui_Accent`. Ein gesetztes `Tool_Color` gewinnt immer gegen `Ui_Accent`.

## Sprachen

Die Basissprache ist Deutsch. Mit `Tool_Language` = `Auto` folgt SelfX der Anzeigesprache von
Windows. Nutzer können unter „Einstellungen“ unten in der Navigation selbst eine Sprache wählen. Die Texte
stehen in `Sources\Languages\<Sprache>.xml`. Es gibt Dateien für 24 Sprachen, darunter Deutsch,
Englisch, Französisch, Spanisch, Italienisch, Niederländisch, Polnisch, Türkisch, Arabisch
(rechts nach links) und Chinesisch.

Englisch ist die Referenz und der Rückfall. Die übrigen Sprachen wurden maschinell übersetzt.
**Lass sie vor einem Rollout von Muttersprachlern prüfen.**

**Anrede.** Deutsch spricht den Nutzer mit *Du* an, und SelfX redet von sich in der Ich-Form. Ein deutscher Text ist die Ausnahme: der Hinweis am Ende einer gekürzten Ticket- oder Bericht-E-Mail (`Mail_Cut_Text`) steht in der *Sie*-Form, weil er in der E-Mail an den Support steht. Jede andere Sprache
bleibt in allen Texten bei einer Form, damit ein Text nie zwei Formen mischt:

| Regel | Sprachen |
|---|---|
| Höfliche Form | Französisch (*vous*), Spanisch (*usted*), Italienisch (*Lei*), Portugiesisch (dritte Person, *o seu*), Niederländisch (*u*), Russisch (*вы*), Ukrainisch (*ви*), Türkisch (*siz*), Indonesisch (*Anda*, und *saya* für SelfX), Hindi (*आप*), Urdu (*آپ*), Persisch (*شما*), Bengalisch (*আপনি*), Chinesisch (*您*), Koreanisch (Endung *-ㅂ니다*, nicht *-해요*), Vietnamesisch (*bạn* für den Nutzer, *tôi* für SelfX), Japanisch (*です/ます*) |
| Vertraute Form | Polnisch (*ty*). Die polnischen Dateien nutzen sie in allen Texten, wie es polnische Firmensoftware meist tut. |
| Kein Unterschied | Englisch, Thai, Arabisch, Suaheli |

`Test-LanguageFiles.ps1` prüft die Regel mit einer Wortliste je Sprache (Pronomen, Possessiva und die gefundenen
Verbformen). Grammatik versteht der Test nicht: Ein neuer Text kann trotzdem falsch sein. Japanisch prüft der Test nicht:
Die Höflichkeit steckt dort in den Verbendungen, die eine Wortliste nicht beurteilen kann. Schreibe einen eigenen
Textersatz in der Form seiner Sprache. Der Hinweis in der Leiste des Fensters (`Reboot_Alert`) sagt in jeder Sprache
dasselbe: das Gerät täglich neu starten.

**Welche Sprache gilt?** SelfX prüft der Reihe nach:

1. Die Wahl des Nutzers. *Automatisch* heißt: weiter mit Schritt 2. Die Wahl wird ignoriert, wenn
   `Show_Language_Setting` = `False` ist.
2. `Tool_Language` in `Tool_Config.xml`.
3. Die übergeordnete Sprache. `de-CH` nutzt `de.xml`, `pt-BR` nutzt `pt.xml`.
4. Passt nichts, gilt `de.xml`.

Fehlt ein Text in der gewählten Sprache, erscheint er auf Englisch. Eine Beschriftung bleibt
also nie leer.

**Aufbau einer Sprachdatei:**

| Abschnitt | Inhalt |
|---|---|
| `UI` | Texte von Fenster, Dialogen, Meldungen, Gerätestatus und Statussymbol. `{0}` und `{1}` sind Platzhalter. |
| `SystemInfo` | Beschriftungen der Systeminformationen. |
| `Catalog/Categories` | Namen der Kategorien. |
| `Catalog/Actions` | `Name`, `Explanation` und `Alerte_MSG` je Aktions-`Id`. |
| `Catalog/Plain` | Eine `Group` je Skript (und `Fix_<Id>` je Reparatur-Schaltfläche aus `Health_Config.xml`) mit den Feldern `What`, `Why`, `Keeps`, `Loses` (`Nothing="true"`, wenn nichts verloren gehen kann), `Duration`, `Running`, `Success`, `Failure`; optional `What_TerminalServer`, `Finding`, `NotNeeded`. Endet eine Nutzeraktion oder eine Systemaktion der Lösungsliste mit Exit-Code 3, zeigt das Fenster ihren `NotNeeded`-Text als *Nicht mehr nötig* (nichts geändert, kein Ticket); ohne `NotNeeded`-Text ist Exit-Code 3 ein Fehlschlag (eine Systemaktion mit Sonderreparatur behält ihre eigenen Codes). Das gilt auch für den Knopf *Beheben* an der Zeile Intune-Dienst (`Fix_IME`, die Beispiel-Reparatur `IME` aus `Health_Config.xml`). So enden die Aktionen für eine fehlende App: siehe [Apps, die nicht installiert sind](#apps-die-nicht-installiert-sind). Ich-Form für SelfX, Du-Form für den Nutzer; ein Satz hat höchstens 14 Wörter. |
| `Catalog/Search` | Ein `Entry` je Aktions-`Id` (und `Fix_<Id>`) mit 6 bis 40 `Keyword`-Elementen: so beschreibt ein Laie das Problem, zum Beispiel *Teams startet nicht* oder *kein Ton*. Je Sprache eigens geschrieben, nicht Wort für Wort übersetzt. Ein Suchwort ist Text mit 2 bis 60 Zeichen, ohne Steuerzeichen, Formatzeichen (außer U+200C und U+200D), Markup (`<`, `>`) und Doppelte. Es füllt nur die Suche und startet nie etwas. |

**Apps, die nicht installiert sind:**

<a id="apps-die-nicht-installiert-sind"></a>

Die Aktionen für eine App enden mit Exit-Code 3, und das Fenster zeigt *Nicht mehr nötig* mit dem `NotNeeded`-Text der
Gruppe, wenn die App fehlt. Dann wird nichts geschlossen, gestartet, entfernt oder geschrieben. SelfX fragt dafür nicht
das Netzwerk ab und startet kein Programm; es liest das Dateisystem, die Registry (nur Office) und die Prozessliste der
eigenen Sitzung.

| Aktion (Skript) | Die App gilt als installiert, wenn |
|---|---|
| Teams (`SelfX_Teams_ResetCache.ps1`) | in der eigenen Sitzung ein Teams-Prozess läuft oder `%LOCALAPPDATA%\Packages\MSTeams_8wekyb3d8bbwe`, `%APPDATA%\Microsoft\Teams` oder `%LOCALAPPDATA%\Microsoft\Teams\current\Teams.exe` existiert |
| Word, Excel, klassisches Outlook (`SelfX_Word_Reboot.ps1`, `SelfX_Excel_Reboot.ps1`, `SelfX_Excel_NewInstance.ps1`, `SelfX_Outlook_Reboot.ps1`, `SelfX_Outlook_TeamsAddIn.ps1`, `SelfX_Outlook_CleanAutoComplete.ps1`) | die App in der eigenen Sitzung läuft oder ein gültiger Programmpfad gefunden wird (App Paths oder `InstallRoot` der Office-Version, unter Program Files; siehe `SelfXOffice.ps1`). Das neue Outlook ist nicht das klassische Outlook. |
| Chrome (`SelfX_Browser_ClearChromeCache.ps1`) | ein `chrome`-Prozess läuft, `chrome.exe` unter Program Files oder in `%LOCALAPPDATA%\Google\Chrome\Application` existiert oder `%LOCALAPPDATA%\Google\Chrome\User Data` existiert |
| Firefox (`SelfX_Browser_ClearFirefoxCache.ps1`) | ein `firefox`-Prozess läuft, `firefox.exe` unter Program Files oder in `%LOCALAPPDATA%\Mozilla Firefox` existiert oder ein Ordner `Mozilla\Firefox\Profiles` unter `%LOCALAPPDATA%` oder `%APPDATA%` existiert |
| OneDrive (`SelfX_OneDrive_Reboot.ps1`, `_Reset.ps1`, `_Run.ps1`) | `OneDrive.exe` im Pfad des laufenden Prozesses, in `%LOCALAPPDATA%\Microsoft\OneDrive` oder unter Program Files (`Microsoft OneDrive`) existiert |
| Office-Lizenzdaten (`SelfX_Office_ResetLicence.ps1`) | ein Lizenzordner existiert (`%LOCALAPPDATA%\Microsoft\Office\Licenses` oder `<Version>\Licensing`); sonst wird nichts geschlossen |
| Intune-Dienst (`SelfX_Intune_RestartService.ps1`, System; *Intune-Dienst neu starten* und *Intune synchronisieren* in der Lösungsliste, und der Knopf *Beheben* an der Zeile Intune-Dienst, wenn die Reparatur `IME` eingeschaltet ist) | der Dienst `IntuneManagementExtension` existiert |

Die Neustart-Aktionen für Word, Excel und das klassische Outlook sowie die Add-in-Aktion für Outlook starten die App, wenn sie
installiert ist, aber nicht läuft (geprüfter Programmpfad, kein Argument), damit der Text der Gruppe stimmt: Nach der
Add-in-Aktion ist das Add-in eingeschaltet und Outlook läuft. Läuft nur das neue Outlook, wird das klassische Outlook gestartet;
das neue Outlook bleibt unberührt.
Die Add-in-Aktion für Outlook schreibt ohne klassisches Outlook keinen Registry-Schlüssel und keinen Wert. Ein Teams, das
installiert, aber auf dem Gerät nie gestartet wurde, hat keinen Datenordner und erscheint als nicht installiert. Firefox aus dem
Microsoft Store hat seine Profile unter `%LOCALAPPDATA%\Packages\Mozilla.Firefox_...`: Läuft es nicht, meldet die Aktion „nicht
installiert“ (sie hätte dort nichts gelöscht). Für Edge gibt es diese Prüfung nicht (Edge gehört zu Windows).

**Neue Sprache hinzufügen:**

1. Kopiere `en.xml` nach `<Sprache>.xml`, zum Beispiel `cs.xml`.
2. Setze `Culture`, `Name` und `NativeName` am Wurzelelement. Für Schriften von rechts nach
   links setze `FlowDirection="RightToLeft"`.
3. Übersetze die Texte. Behalte Element-Namen, Kennungen und Platzhalter bei.
4. Prüfe die Datei:

   ```powershell
   & '.\SelfX Service\Test-LanguageFiles.ps1' -Culture cs
   ```

   Die Prüfung meldet fehlende Schlüssel, defekte Platzhalter und unbekannte Katalogeinträge.

Eine eigene Sprachdatei (eine Kultur, die SelfX nicht mitbringt) ist Konfiguration: Sie wird nach
`%ProgramFiles%\SelfXService\Config\Languages` installiert. SelfX bietet sie neben den mitgelieferten
Sprachen (`App\Languages`) an. Eine eigene Datei mit dem Namen einer mitgelieferten Sprache wird
ignoriert; die mitgelieferte Datei gilt.

Um einen einzelnen Text für dein Unternehmen zu ändern, zum Beispiel den Haupttitel, bearbeite
keine mitgelieferte Sprachdatei. Nutze eine Text-Überschreibung (nächster Abschnitt).

### Einzelne Texte ändern (Text-Überschreibungen)

Die mitgelieferten Sprachdateien (`App\Languages`) sind Code: Sie kommen mit jedem Release, und
eine geänderte Datei passte nicht mehr zu `SelfX.Code.json`. Deine eigene Formulierung gehört
deshalb in eine optionale **Text-Überschreibung** (Konfiguration): die Datei
`Texts\<Sprache>.xml` in `Sources` des Pakets, installiert nach `%ProgramFiles%\SelfXService\Config\Texts`.
Eine Änderung braucht eine neue Konfiguration, keine neue Code-Version, und ein neues SelfX-Release
überschreibt sie nicht.

Beispiel `Texts\de.xml` (nur die Texte, die du änderst):

```xml
<?xml version="1.0" encoding="utf-8"?>
<SelfX_Language Culture="de">
	<UI>
		<Main_Title_Text>Hast du ein Problem mit deinem Gerät? Wir helfen.</Main_Title_Text>
		<Action_Success_Text>Erledigt: {0}</Action_Success_Text>
	</UI>
	<Catalog>
		<Categories><Category Id="Device">Geräte</Category></Categories>
	</Catalog>
</SelfX_Language>
```

So funktioniert es:

- Die Datei hat das Format einer Sprachdatei, enthält aber nur die Texte, die du änderst. Die
  Abschnitte sind `UI`, `SystemInfo` und `Catalog` (`Categories`, `Messages`, `Actions` mit `Name`,
  `Explanation`, `Alerte_MSG`). Die Kennungen sind die aus `en.xml` und `de.xml`.
- SelfX lädt erst die mitgelieferte Datei, dann die Überschreibung. Der Name der Überschreibung ist
  die Kultur der **geladenen mitgelieferten Datei**: Ein Nutzer mit `de-CH` bekommt `de.xml` und damit
  `Texts\de.xml`. Eine Überschreibung ändert nur ihre eigene Sprache; lege also je Sprache, die du
  ändern wollen, eine Datei an (eine englische Überschreibung ändert keine deutschen Texte).
- `Culture` muss dem Dateinamen entsprechen. Andere Attribute des Wurzelelements (`NativeName`,
  `FlowDirection`) werden ignoriert. Eine Überschreibung kann keine Sprache hinzufügen und keine
  mitgelieferte Datei ersetzen; für eine eigene Sprache nutze `Languages\<Sprache>.xml`.
- Ein Text gilt nur, wenn alles Folgende zutrifft; sonst behält SelfX den mitgelieferten Text:
  - Er ist nicht leer und nicht länger als **1500 Zeichen**.
  - Er enthält **kein Markup**: kein `<` und keine Folge wie `&amp;` oder `&#60;` im angezeigten Text (ein einfaches `&`
    ist in Ordnung, in der XML-Datei schreibe es als `&amp;`; ein `>` ist erlaubt).
  - Er enthält keine Steuerzeichen.
  - Er hat dieselben **Platzhalter** wie der mitgelieferte Text (`{0}` bleibt `{0}`, `{1:D2}` bleibt `{1:D2}`),
    und `SystemInfo_Export_Filter` behält seine Anzahl `|`-Trenner.
  - Seine Kennung kommt nur einmal vor.
- Die Copilot-Prompts (`Copilot_Prompt_User`, `Copilot_Prompt_Admin`) lassen sich nicht überschreiben.
- `Flow_Confirm_EscHint` (der Hinweis unter einer Bestätigung) markiert die Taste und die Antwort mit `[b]...[/b]`, zum Beispiel
  `[b]Esc[/b] bricht ab. Ohne dein „[b]Ja[/b]“ passiert nichts.` Diese beiden Teile erscheinen fett. Ein Text ohne genau zwei markierte
  Teile erscheint ohne Markierungen normal.
- `Explanation` einer Aktion: Die erste Zeile ist der Kurztext in der Liste. *Was macht diese Lösung?* zeigt die Klartexte der
  Aktion; die weiteren Zeilen von `Explanation` stehen darunter, eine längere eigene Erklärung bleibt also sichtbar.
- Eine Kennung, die keine mitgelieferte Datei kennt, wird **ignoriert** und im Protokoll des Nutzers
  vermerkt (`Logs\Users\<SID>`, siehe [Protokolle und Aufbewahrung](#protokolle-und-aufbewahrung)). Das
  Protokoll nennt Kennung und Grund, nie den Text.
- Die Datei muss gültiges XML ohne DTD sein, höchstens 512 KB groß und kein Link. Sonst nutzt SelfX
  sie gar nicht.
- Die Dateien in `Texts` stehen wie deine übrigen Konfigurationsdateien in `SelfX.Config.json`. Etwas
  anderes darf nicht im Ordner liegen (der Paketbau bricht bei einer Datei ab, die nicht
  `<Kultur>.xml` heißt).

Prüfe deine Überschreibung, bevor du das Paket baust. Die Prüfung nutzt denselben Code wie SelfX
und meldet, was SelfX ignorieren würde:

```powershell
& '.\SelfX Service\Test-LanguageFiles.ps1' -Culture de
```

Fehler sind Dateien und Texte, die SelfX nicht verwenden würde (ungültige Datei, Markup, falsche
Platzhalter, zu lang); Warnungen sind unbekannte Kennungen und eine Überschreibung ohne
mitgelieferte Sprachdatei gleichen Namens.

## Änderungen sicher ausliefern

1. Sichere die aktuellen XML-Dateien und Skripte.
2. Prüfe, dass alle XML-Dateien gültig bleiben.
3. Prüfe, dass jedes Skript, das du eintragst, im Paket liegt.
4. Teste Aktionen und Bestätigungstexte auf einem Testgerät, als Standardnutzer.
5. Führe die Tests aus (siehe [Installationsanleitung](Installation.md#schritt-4-testen)).
6. Liefere Änderungen nur als **neue Paketversion** aus (siehe
   [Installationsanleitung](Installation.md#schritt-2-paket-erstellen)).

SelfX lädt keine Konfiguration aus dem Netzwerk nach. Jede Änderung ist im Paket nachvollziehbar.

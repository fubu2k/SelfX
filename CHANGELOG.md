# Änderungsprotokoll

[English](CHANGELOG.en.md) | **Deutsch**

Was sich von einer Version von SelfX Service zur nächsten ändert. Den Verlauf jeder Datei findest du in ihrem
Kopf.

Die Version ist die eine Zeile von `SelfX Service\Version.txt`. `Detection.ps1` muss denselben Wert enthalten,
sonst erkennt Intune das Update nicht (das Paketieren prüft das). Ein Release bekommt das Tag `v<Version>`; der
Release-Workflow prüft, dass Tag und `Version.txt` übereinstimmen.

## 3.1.1 (unveröffentlicht)

Das erste Release von SelfX Service als eigenständiges Produkt: ein ruhiges, geführtes Fenster für Nutzer, ein
Paket-Assistent, der jedes Feld erklärt, ein gehärteter lokaler Dienst und ein Intune-Paket. SelfX läuft
on-premises mit Intune-Anbindung. Terminalserver werden als Vorschau unterstützt.

### Voraussetzungen und Einführung

Für Administratoren, vor der ersten Verteilung:

1. **Windows 11 25H2** (Build 26200) oder neuer. Auf älteren Versionen bricht der Installer ohne Änderung ab. Leg
   in Intune die Voraussetzungsregel an.
2. **PowerShell 7.6 (LTS) als MSI**, maschinenweit im Standardordner, als eigene Win32-App verteilt und als Abhängigkeit
   von SelfX gesetzt. Nicht die MSIX- oder Store-Variante (auch nicht `winget install` ohne `--installer-type wix`). Ab
   PowerShell 7.7 veröffentlicht Microsoft kein MSI mehr; 7.6 wird bis 14. November 2028 unterstützt. Ohne PowerShell 7 wird
   SelfX trotzdem installiert, Autopilot ist also nicht betroffen, aber es startet kein Skript. So installierst du es:
   Installationsanleitung, *Voraussetzungen*.
3. **Bau dein Paket** mit dem Paket-Assistenten aus dem Nutzlast-Archiv `SelfX-Service-<Version>-payload.zip`. Du
   brauchst kein .NET SDK; auf den Geräten wird nichts kompiliert.
4. **Lade** die `.intunewin` und das Erkennungsskript hoch, die der Assistent schreibt.
5. **AppLocker oder App Control:** Gib die Programme mit den Hash-Regeln frei, die der Build mitliefert, oder mit
   Herausgeberregeln für ein signiertes Paket.

Standardwerte, die du kennen solltest: Die Sprache des Fensters ist Deutsch (`Tool_Language` = `de`), die Farbe ist
*Pink* (`Ui_Accent`), der Hinweis vor störenden Aktionen ist an (`Disturb_Warning`), Ticket, Copilot Chat und
Firmen-Wiki sind aus. Verknüpfung und Eintrag unter Apps & Features heißen *SelfX Service*.

### Oberfläche

- Ruhiges Design mit runden Karten, hellem und dunklem Erscheinungsbild und den Farben *Pink* oder *Blau*; jeder
  Nutzer kann sie unter *Einstellungen* wählen. Eine Firmenfarbe funktioniert weiter.
- Geführte Bedienung: eine Startseite, die sagt, wie es dem Gerät geht, eine Suche mit häufigen Problemen und zu
  jeder Lösung eine kurze Bestätigung in der Zeile: was passiert, was bleibt, was verloren gehen kann und wie lange
  es dauert. Ohne *Ja* läuft nichts.
- Das Ergebnis bleibt in der Zeile, mit dem nächsten Schritt: *Ticket erstellen*, *Noch einmal versuchen* oder
  *Copilot fragen*. Bei Fehlern steht eine Vorgangsnummer für den Support dabei.
- Eine offene Bestätigung ist immer ganz zu sehen, mit dem Namen ihrer Lösung, wenn er Platz hat, auch in einem
  kleinen Fenster und im Gerätestatus. Die Tastatur steht auf ihrer Frage, ein Rahmen zeigt das. Esc gibt die
  Tastatur an *Starten* zurück.
- *Protokolle an Support senden* aus dem Menü des Statussymbols holt das SelfX-Fenster nach vorn und öffnet die
  Bestätigung in der Lösungsliste. Ein zweiter Klick lässt eine offene Bestätigung offen, statt sie neu zu öffnen.
- Eine Aktion für eine App, die nicht auf dem Gerät ist (Teams, Word, Excel, klassisches Outlook, Chrome, Firefox,
  OneDrive, die Office-Lizenzdaten, der Intune-Dienst), meldet nicht mehr „Das hat geklappt“. Das Fenster zeigt
  *Nicht mehr nötig* mit dem Grund, zum Beispiel „Word ist auf diesem Gerät nicht installiert“, in allen 24 Sprachen.
  Dann wird nichts geschlossen, gestartet oder geschrieben: Die Add-in-Aktion für Outlook legt ohne Outlook keine
  Registry-Schlüssel mehr an, und das Zurücksetzen der Lizenz schließt Office nicht mehr, wenn es nichts zu entfernen
  gibt. Bei fehlendem OneDrive oder fehlendem Intune-Dienst rät SelfX nicht mehr zum Neustart des Geräts. Das gilt für die
  Lösungen aus der Liste und für den Knopf *Beheben* an der Zeile Intune-Dienst im Gerätestatus (die Beispiel-Reparatur
  `IME` aus `Health_Config.xml`, die dazu eigene Texte in der Bestätigung bekommt).
- Die Karte *Firmen-Apps* bietet *Erneut versuchen* nur noch bei einer fehlgeschlagenen App oder einem hängenden Download an.
  Solange die Zeile *Unbekannt* ist (noch keine Intune-Apps, Installationen laufen noch), gibt es keinen Knopf, und auch der
  Dienst lehnt die App-Wiederholung über die Pipe für einen normalen Nutzer ab (`ERROR NotNeeded`). Ohne Intune Management
  Extension ändert die App-Wiederholung nichts und zeigt *Nicht mehr nötig* mit „Der Intune-Dienst ist auf diesem Gerät nicht
  installiert.“ (Exit-Code 3, kein Ticket-Angebot) statt „Das hat nicht geklappt … Starte dein Gerät neu“, in allen 24 Sprachen.
  Noch nicht auf einem Gerät mit installiertem Paket geprüft.
- Die Neustart-Aktionen für Word, Excel und das klassische Outlook sowie die Add-in-Aktion für Outlook melden nicht mehr
  „neu gestartet“, wenn die App nicht lief: Sie starten sie (geprüfter Programmpfad, kein Argument), damit der Text stimmt.
  Läuft nur das neue Outlook, wird das klassische Outlook gestartet; das neue Outlook bleibt unberührt.
- Eine Sprachausgabe findet nach jeder Änderung alle Teile einer Lösung in der Liste: die Bestätigung mit *Ja* und
  *Abbrechen*, die Schritte einer laufenden Lösung, das Ergebnis und den Start-Knopf, auch nach einer Suche. Vorher
  gingen sie verloren, sobald die Liste neu gezeichnet wurde, und eine Sprachausgabe konnte den Start-Knopf einer
  anderen Lösung auslösen. Die Textfelder im Ticket und in Copilot Chat werden mit ihrer Beschriftung und der
  Einleitung vorgelesen, die Tastatur steht beim Öffnen im ersten Feld. In Copilot Chat geht die Tastatur nach
  *Weiter* und *Zurück* auf das erste Element des Schritts, damit eine Sprachausgabe den neuen Schritt vorliest.
- Eine Sprachausgabe liest jeden Knopf und jeden Listeneintrag mit dem Namen dessen, wozu er gehört: *Teams:
  starten* und *Teams: Was macht diese Lösung?* statt in jeder Zeile desselben Knopfnamens, *BitLocker (C:): Fehler*
  mit dem Detail als Hilfetext statt des Texts des Datenobjekts, benannte Felder im Hilfe-Fenster und ein benannter
  Vorschau-Knopf im Paket-Assistenten. Das Statussymbol zeigt als Namen nur noch den aktuellen Text, nicht mehr den
  alten und den neuen nacheinander. Gemessen auf Windows 11 26H2 (Build 26300): Der Name ist der Tooltip, mit dem das
  Symbol eingeblendet wurde, gefolgt vom aktuellen; SelfX blendet das Symbol jetzt mit leerem Tooltip ein und setzt
  den Text danach, das Symbol wird nie ausgeblendet und die Tastatur bleibt darauf. Nach einem Neustart der
  Taskleiste (explorer.exe) können beim Ersatzsymbol von PowerShell wieder alter und neuer Text zu hören sein, bis SelfX
  neu startet; das Symbol am Fenster von `SelfX.exe` legt SelfX auch dann zuerst mit leerem Tooltip an. Nicht auf einem
  Gerät ausprobiert: Sprachausgabe auf der Startseite, im Gerätestatus, im Hilfe-Fenster und am Statussymbol. Im
  Hilfe-Fenster liest eine Sprachausgabe den Satz der Fernhilfe-Zeile mit dem Namen des Werkzeugs (zum Beispiel
  *Remotehilfe (Quick Assist)*) statt mit dem allgemeinen *Kontaktangabe*.
- In den *Einstellungen* liest eine Sprachausgabe jede Sprache der Liste mit ihrem sichtbaren Namen, zum Beispiel
  *English* oder *Automatisch (Deutsch)*, statt des Texts des Datenobjekts (*@{Culture=en; Text=English}*). Nicht mit
  einer Sprachausgabe auf einem Gerät ausprobiert.
- Texte in einfacher Sprache auf Deutsch (mit „du“) und Englisch; insgesamt 24 Sprachen.
- Tastatur, Sprachausgabe, Textgröße, Kontrastdesigns und Animationseinstellungen von Windows werden beachtet. Der
  Fensterrahmen von Windows 11 bleibt auf jedem Monitor scharf.
- Neue Lösungen, unter anderem: Schnellscan mit Microsoft Defender, Office-Lizenz zurücksetzen,
  Outlook-AutoVervollständigen, kein Ton, ein Fenster außerhalb des Bildschirms, eine zweite Excel-Instanz,
  Citrix Workspace neu starten, Gruppenrichtlinien aktualisieren, Kennwort zurücksetzen und Sicherheitsinformationen
  als Links. Insgesamt 66 Lösungen.
- Gerätestatus mit *Speicher freigeben* (vorher und nachher), *Suche neu aufbauen* für die Windows-Suche, erneuter
  Versuch für eine einzelne Firmen-App, Klartext zu App-Fehlercodes. Die Zeile *Updates* öffnet *Nach Updates
  suchen* in den Einstellungen.
- Hilfe-Fenster mit den Support-Kontakten, *Problem melden* (Ticket per E-Mail; der Nutzer sieht die E-Mail und
  sendet sie selbst), Copilot Chat in drei geführten Schritten und Remote Help oder Quick Assist. Hilfe-Fenster
  und Ticket nennen dieselbe zuständige Adresse: ohne passende Zuordnung ist das `Ticket_Mail` (leer =
  `Support_Mail`), bei ausgeschaltetem Ticket `Support_Mail`. Das Hilfe-Fenster zeigt nur diese eine Adresse, und
  die E-Mail mit den Geräteprotokollen geht ebenfalls dorthin. SelfX bestimmt die Adresse jedes Mal neu, wenn sich
  Hilfe-Fenster, Ticket oder die E-Mail mit den Geräteprotokollen öffnen; ein Group Tag, den Intune später setzt,
  gilt so ohne Neustart. Geändert gegenüber 3.1.0: Ohne passende Zuordnung nutzten Hilfe-Fenster und die E-Mail mit
  den Geräteprotokollen dort `Support_Mail`, jetzt `Ticket_Mail`.
- Die Ticket-E-Mail ist in der Sprache des Fensters geschrieben: die Bezeichnungen der Felder (zum Beispiel
  *Zeitpunkt*, *Computer*, *Windows-Build*, *SelfX-Version*, *Vorgangsnummer*), die Überschriften *Nutzerbeschreibung*
  und *Geräteinformation*, der Satz für eine auf dem Gerät festgelegte Adresse (Feld *Zuordnung*) und die Art im Betreff gibt es in allen 24 Sprachen. Der Zeitpunkt ist die Ortszeit des PCs mit
  dem Versatz zu UTC im Datumsformat der Fenstersprache, im Deutschen zum Beispiel `01.12.2026 19:52 Uhr (UTC+01:00)`;
  eine Einstellung dafür gibt es nicht. Der Betreff lautet `[<Ticket_Subject_Tag> <Art>] <Gerät>` (zum Beispiel
  `[SelfX Störung] PC-0815`) statt `[SelfX][Störung] PC-0815`. Beschreibung des Nutzers und Geräteinformationen stehen
  nicht mehr in Markdown-Zäunen: Jeder Block steht zwischen zwei Zeilen mit demselben zufälligen Code, den ein
  getippter Text nicht nachbauen kann, und jede Zeile des Textes ist nach einer Leerzeile um vier Leerzeichen
  eingerückt; ein Ticketsystem, das Markdown darstellt, zeigt den Block deshalb wörtlich (kein Link, Bild oder HTML aus
  dem Text oder aus dem Namen eines WLANs). Geändert gegenüber 3.1.0: Filter oder Regeln eines Ticketsystems, die die
  englischen Bezeichnungen, den Betreff `[<Kennzeichen>][<Art>]` oder die Zeit in UTC lesen, müssen angepasst werden.
- Das Ticket trägt nur dann eine Vorgangsnummer, wenn es aus dem Ergebnis eines Laufs als SYSTEM geöffnet wird, und dann
  mit dem Namen der Lösung bzw. der Zeile des Gerätestatus, zum Beispiel `Vorgangsnummer: K7M2QX4P (Netzwerkverbindung neu
  starten)`. Das gilt auch für das Ticket, das aus *Copilot fragen* dieses Ergebnisses entsteht, und für ein Ergebnis, dessen
  Zeile die Nummer nicht zeigt. Ein Ticket aus dem Hilfe-Dialog, der Navigation oder Copilot Chat von einer anderen Stelle, oder
  nach einer Nutzeraktion, trägt keine. Vorher hängte das Fenster jedem Ticket die Vorgangsnummer der letzten Aktion als SYSTEM
  der Sitzung an; ein Ticket zu einer fehlgeschlagenen Nutzeraktion konnte so die Nummer eines anderen Laufs nennen. Das
  Fenster vergisst die Nummer, wenn das Ergebnis geschlossen oder die Lösung neu gestartet wird. Nicht auf einem Gerät
  ausprobiert: ein Ticket mit dem Mailprogramm (Entwurf) nach einer Aktion als SYSTEM und nach einer Nutzeraktion sowie das
  Ticket nach *Copilot fragen*.
- Ohne klassisches Outlook versprechen das Ticket und *Protokolle an Support senden* keinen Anhang mehr, den das
  Mailprogramm nicht anfügen kann: Ein `mailto:`-Link kann keine Datei mitnehmen. Die Texte der Lösung, ihrer
  Bestätigung, des Tooltips, des Ticket-Dialogs und der E-Mail sagen jetzt, dass das klassische Outlook die Datei
  anhängt und der Nutzer sie bei einem anderen Mailprogramm selbst anhängt; das Ergebnis nennt die Datei und öffnet
  den Ordner mit markierter Datei. Die E-Mail mit den Geräteprotokollen beginnt mit „Hallo,“ und behauptet bei mailto
  keinen Anhang. In allen 24 Sprachen.
- Die Ticket-Datei und die Kopie des Berichts liegen in einem Ordner im eigenen *Downloads*-Ordner des Nutzers,
  *Downloads › SelfX-Berichte* (*SelfX Reports* auf Englisch), statt in `%LOCALAPPDATA%\SelfX\Reports`; das Ergebnis
  zeigt diesen Namen, nicht den Pfad des Profils. SelfX nutzt den Ordner nur, wenn er lokal ist, kein Link, nicht in
  OneDrive liegt und dem Nutzer gehört; sonst bleibt es bei `%LOCALAPPDATA%\SelfX\Reports`. Beim nächsten Ticket oder
  Bericht löscht SelfX eigene Dateien dort, die älter als 14 Tage sind, und dieselben Dateien im früheren Ordner
  `%LOCALAPPDATA%\SelfX\Reports` (vorher wurde jede ältere Datei sofort gelöscht); einen Zeitgeber gibt es nicht, und ein
  Ordner mit dem Namen einer früher gewählten Sprache bleibt stehen. Die Ticket-Datei enthält jetzt den ganzen Text des
  Tickets mit der Beschreibung.
- Ein Ticket-Text, der für das Mailprogramm zu lang ist, wird nicht mehr mitten in der Zeile mit `[...]` abgeschnitten:
  SelfX lässt die Geräteinformation als Ganzes weg, kürzt danach die Beschreibung von hinten um ganze Zeilen (eine
  einzelne lange Zeile an einer Wortgrenze) und beendet den Text mit einem Hinweis, der die Datei nennt; die festen
  Felder bleiben immer. Das Ergebnis von *Protokolle an Support senden* zeigt bei jedem Ausgang die Vorgangsnummer. Ohne
  nutzbaren Ordner öffnet sich kein Mailprogramm und das Ergebnis sagt das; Fehlermeldungen zeigen den Pfad des Profils
  nicht mehr. Geändert gegenüber 3.1.0: Dateien in `%LOCALAPPDATA%\SelfX\Reports` werden nicht mehr genutzt, wenn der
  Downloads-Ordner nutzbar ist. Der Ticket-Dialog sagt nicht mehr, dass die E-Mail immer die Geräteinformationen
  enthält: Mit einem anderen Mailprogramm stehen sie nur in der Datei. Nicht auf einem Gerät geprüft: Thunderbird und das neue Outlook als Mailprogramm, ein
  Downloads-Ordner in OneDrive oder auf einer Netzwerkfreigabe.
- Neuer Abschnitt *Vorgangsnummer* in der Konfigurationsanleitung: was die Nummer ist und wie sie vom Ticket zum Lauf im
  Dienstlog, im Skriptlog, in den Ereignissen 4010 bis 4012 und im Log des Fensters führt (mit PowerShell-Beispielen).
- Die *Systeminformationen* zeigen in der Gruppe *Netzwerk* die Zeile *VLAN-ID*, wenn ein aktiver Netzwerkadapter ein
  VLAN-Tag trägt (1 bis 4094; mehrere Tags werden aufgelistet). Ohne Tag oder wenn die Adapter nicht gelesen werden
  können, gibt es keine Zeile. Der Wert kommt aus der VLAN-ID des Netzwerkadapters, die ein normaler Nutzer lesen kann;
  es erscheint nur ein Tag, das Windows selbst setzt. Ein VLAN, das der Switch-Port, 802.1X oder ein WLAN zuweist, ist
  auf dem PC nicht sichtbar und ergibt keine Zeile; ein Tag, das ein Treiber nur in einer eigenen Einstellung hält,
  womöglich auch nicht. Die Zeile gehört zu den Geräteinformationen im Ticket. Der Text für Copilot Chat enthält die
  VLAN-ID nicht. Auf einem Terminalserver folgt die Zeile den übrigen Serverzeilen: Nur Administratoren mit erhöhten
  Rechten sehen sie. Nicht auf einem Gerät ausprobiert: ein Adapter mit echtem VLAN-Tag (Hyper-V, Treibereinstellung,
  Teaming) und ein Terminalserver.
- Der Text für Copilot Chat nennt Windows mit Edition so wie die *Systeminformationen* (zum Beispiel
  „Windows 11 Pro“, auch dort, wo die Registry noch „Windows 10“ sagt), lässt Versionsnummern und
  Laufwerksbuchstaben stehen und ersetzt nur echte IPv4- und IPv6-Adressen, auch neben einem Doppelpunkt
  („fe80::1:“ wird „<ip>:“). Auf einem PC ohne Domäne steht der Rechnername als Gerät, nicht als Domäne. Schritt 1 und die
  Erklärung sagen, was ersetzt wird: E-Mail-Adressen, Netzwerkadressen, Benutzerordner, Freigaben, Gerätename, Konto
  und Domäne.
- Statussymbol neben der Uhr: ein Schraubenschlüssel mit einem Ring, der den Status in Farbe und Form zeigt.
- Das Statussymbol heißt unter *Einstellungen > Personalisierung > Taskleiste > Andere Taskleistensymbole* jetzt
  *SelfX Service* und hat dort eine eigene Einstellung. Bisher stand dort *PowerShell 7*, und die Wahl galt für jedes
  Symbol eines PowerShell-Skripts. Windows benennt ein Symbol nach dem Programm, dem sein Fenster gehört (gemessen auf
  Windows 11 26H2, Build 26300). `SelfX.exe /tray` läuft deshalb weiter, solange das Statussymbol läuft, und das
  Symbol hängt an einem versteckten Fenster von `SelfX.exe` mit einer festen GUID; die Wahl „anzeigen“ bleibt so nach
  Updates erhalten. Je angemeldetem Nutzer läuft ein Prozess `SelfX.exe` mehr. Nach dem Update auf diese Version legt
  Windows den Eintrag *SelfX Service* einmal neu an: `Tray_Pin_Icon` setzt ihn wie bisher neben die Uhr, eine eigene
  Wahl unter *PowerShell 7* wird nicht übernommen. Ein Klick, die Eingabetaste oder die Leertaste auf dem Symbol
  öffnen jetzt den Gerätestatus (bisher nur ein Doppelklick; ein Doppelklick öffnet ihn einmal), das Menü öffnet sich
  auch per Tastatur (Umschalt+F10 oder Menütaste). Wird das Statussymbol direkt über PowerShell gestartet oder lehnt
  die Prüfung das Fenster ab, gehört es wie bisher PowerShell (Logzeile; dort öffnet weiter nur der Doppelklick).
  `Tray_Pin_Icon` findet den Eintrag des Symbols jetzt auch, wenn Windows den Pfad mit einem bekannten Ordner davor
  speichert, und schreibt eine Logzeile, wenn es keinen fand. Die Deinstallation beendet auch `SelfX.exe`, erkannt
  an Befehlszeile oder Programmdatei. Auf einem Gerät mit einer Kopie
  der Installation geprüft: Name in den Einstellungen, Menü (Maus und Tastatur), Klick, Doppelklick, Eingabetaste,
  Leertaste und Neustart der Taskleiste. Nicht geprüft: das installierte Paket, das Update, der Klick auf eine
  Benachrichtigung und die Sprachausgabe am Symbol.
- **Statussymbol: neues Fenster kommt nach vorn, Name nach dem Verschieben, Platz nach einem Rückfall (B57, B58, B59).**
  Ein Klick, die Eingabetaste oder die Leertaste auf dem Symbol bei geschlossenem SelfX startete das Fenster zwar über
  den anderen, aber nicht aktiv: Die Tastatur blieb in der Taskleiste, und das Fenster hatte keinen Taskleistenknopf,
  bis man hineinklickte. Zwei Ursachen (gemessen auf Windows 11 26H2, Build 26300): Das Symbol gab sein Recht, nach
  vorn zu kommen, 1 bis 10 ms nach dem Start an den neuen PowerShell-Prozess weiter, wenn Windows es noch ablehnt
  (Fehler 87); und WPF zeigt ein versteckt gestartetes Fenster, ohne es zu aktivieren, auch wenn es nach vorn darf. Das
  Symbol fragt jetzt erneut, nur für denselben Prozess, höchstens 10-mal im Abstand von 100 ms, und das Fenster
  aktiviert sich beim ersten Anzeigen einmal selbst, wenn es nicht aktiv ist. Die Logzeile „SelfX may come to the
  front“ sagt nur dann True, wenn Windows das Recht angenommen hat, sonst False mit dem Fehlercode. Hat der Nutzer das
  Symbol in den Windows-Einstellungen zwischen Überlauf und Platz neben der Uhr verschoben, las ein Screenreader nach
  dem nächsten Statuswechsel den alten und den neuen Text als Namen; das Symbol prüft seinen Eintrag jetzt alle
  10 Sekunden und legt sich nach so einem Verschieben einmal neu an (Logzeile „Status icon moved by the user“). Die Wahl
  des Nutzers wird nie geändert. Endet `SelfX.exe`, während das Symbol läuft, bekommt jetzt auch das Symbol von
  PowerShell innerhalb von 20 Sekunden `Tray_Pin_Icon` und seine Logzeile (bisher nur in den ersten 20 Sekunden nach dem
  Start, es blieb deshalb ohne Logzeile im Überlauf). Noch nicht auf einem Gerät mit installiertem Paket geprüft (nur
  mit einer Kopie der Installation und einer Test-GUID); nicht mit der Sprachausgabe geprüft.
- Die Protokollzeile „Status not available“ des Statussymbols nennt immer einen Grund. Direkt nach der Anmeldung,
  vor der ersten Statusprüfung, steht dort ein Infoeintrag („no data yet“) statt einer Warnung ohne Grund. Bricht
  die Statusprüfung selbst ab, ist der Grund der Typ des Fehlers (nicht sein Text, der Pfade enthalten kann); liefert
  sie nichts, sagt der Grund das. Einen Fehlertext, den die Statusprüfung selbst meldet, protokolliert SelfX ohne Pfade (Laufwerks- und Netzwerkpfade werden zu „<path>“, höchstens 200 Zeichen); das Banner im Fenster zeigt denselben Text, auch wenn der Statusjob im Fenster selbst abbricht. Wechselt der Zustand von „no data yet“ zu einem echten Problem, steht der Grund
  einmal als Warnung im Protokoll. Derselbe Zustand wird nur einmal protokolliert.
- *Alle Probleme beheben* im Gerätestatus fragt wie jede Lösung: eine Frage unter dem Banner (kein Dialog) mit den
  Reparaturen und dem, was jede tut, den Folgen nur dort, wo eine Reparatur welche hat, und den Reparaturen, die gerade
  nicht möglich sind, mit Begründung. *Ja, 3 Probleme beheben* startet die Reparaturen nacheinander; Esc oder
  *Abbrechen* ändert nichts. Öffnen, Abbrechen und Start stehen im Nutzerlog.
- „Dein Gerät ist langsam“ nennt den frei gewordenen Platz im Ergebnis („Ich habe 25,7 GB freigegeben.“). Die Größe zählt
  jede gelöschte Datei unter dem temporären Ordner, in allen Unterordnern; was geblieben ist (Dateien in Benutzung), wird
  abgezogen. Der Papierkorb wird wie bisher geleert, aber nicht mitgezählt, weil Windows dafür keine Größe meldet. Unter
  1 MB nennt das Ergebnis keine Größe. Die Protokollzeile nennt die Größe aller gelöschten Dateien statt nur der ersten
  Ebene. Eine Datei in Benutzung hält die Löschung der übrigen Dateien im selben Ordner nicht mehr auf. Der neue Text
  liegt in allen 24 Sprachdateien.
- Antwortet der SelfX-Dienst nicht (die Prüfung des Dienstes schlägt fehl), sagt der Satz oben auf der Startseite *Den Gerätestatus kann ich gerade nicht
  abrufen* (wie das Statussymbol) und bietet kein *Jetzt ansehen* an; der Zähler am *Gerätestatus* verschwindet.
  Bisher blieben die Zeilen der letzten erfolgreichen Prüfung stehen, und das alte Ergebnis erschien wie ein aktuelles.
  Die Zeilen bleiben auf der Seite Gerätestatus mit ihrer Zeit *Zuletzt geprüft* sichtbar. Antwortet der Dienst wieder,
  gilt wieder der echte Stand. Daten, die älter sind als drei Intervalle der Hintergrundprüfung (mindestens 30 Minuten;
  60 Minuten, wenn die Hintergrundprüfung pausiert), erscheinen mit ihrer Zeit (*Stand 10:15: …*), auch im Tooltip des
  Zählers. Das Banner der Seite *Gerätestatus* nennt die Zeit alter Zeilen ebenso. Scheitert eine Prüfung, während der Dienst antwortet (zum Beispiel ein abgelehntes *Alle prüfen*), ändert
  das nur die Empfehlung, wie bisher. Die zwei neuen Texte liegen in allen 24 Sprachdateien; die Texte *Stand* in
  Spanisch, Italienisch und Französisch enthalten keine Präposition mehr, die nur zu einer Uhrzeit passt. Nicht auf einem Gerät geprüft: Dienst stoppen und
  starten bei offenem Fenster (manuelle Testanleitung im Pull Request).
- **Gerätestatus in einfachen Worten.** Die Karten und der Hinweis im Tray zeigen einen kurzen Satz in der Sprache des
  Nutzers (zum Beispiel *Laufwerk C: ist nicht verschlüsselt.*, *Kein Neustart nötig.*, *Noch keine Intune-Apps auf
  diesem Gerät.*) statt des technischen englischen Details. Das Detail bleibt unverändert im Status-Cache, im Protokoll,
  auf der Supportseite und in der Intune-Erkennung; ein Wert, den SelfX nicht kennt, ergibt einen neutralen Satz. Das
  Laufwerk steht nur einmal da (*C:* statt *C::*); das Fenster liest auch das alte Detail eines Status-Caches mit
  *C::*, das ein Update stehen lässt. Der Text einer Firmenprüfung (`Script`, `Compliance`) erscheint, wie das Skript ihn
  schreibt (höchstens 400 Zeichen, sonst mit „…“); der Dienst kennzeichnet die letzte Ausgabezeile eines solchen Skripts
  (`DetailSource` = `Script` im Status-Cache), nur ein gekennzeichneter Text erscheint. Die Meldungen von SelfX und von .NET,
  der Exitcode und ein Text mit einem absoluten Pfad (Laufwerk oder UNC) zeigt die Karte nicht, dort steht der neutrale Satz
  (auch bei einem Status-Cache einer älteren Version, der keine Kennzeichnung hat, bis zur nächsten Prüfung). Die eigene Prüfung `Compliance` nennt
  die nicht erfüllten Punkte in Worten, auch wenn der Dienst ihre Ausgabe gekürzt hat. Bei einer einzelnen App steht
  *Installierte Apps: 1. Alle sind in Ordnung.* statt „Alle 1 Apps“. Die 44 neuen Texte liegen in allen 24 Sprachdateien.
  Bekannte Grenze: Die *Systeminformationen* zeigen weiter das technische Detail.
  Nicht auf einem Gerät geprüft: die Karten auf einem Test-PC (manuelle Testanleitung im Pull Request).
- Der Hinweis in der Leiste des Fensters bittet in allen 24 Sprachen um einen täglichen Neustart. Vorher stand in
  Deutsch täglich und in den anderen 23 Sprachen einmal pro Woche. Jede Sprache bleibt jetzt in allen Texten bei einer
  Anrede (höfliche Form in den meisten Sprachen, vertraute Form in Polnisch und Deutsch; die Regeln stehen im
  Konfigurationsleitfaden unter *Sprachen*), und `Test-LanguageFiles.ps1` meldet eine Mischung.
- Eine Änderung der Bildschirm-Skalierung bei offenem Fenster (zum Beispiel 150 % auf 200 %) lässt den Inhalt nicht
  mehr in einer Ecke des Fensters stehen oder rechts und unten abgeschnitten. Das Fenster wartet, bis Windows und WPF
  fertig sind, ändert seine Größe um ein Pixel und zurück, damit der Inhalt in der echten Größe neu ausgelegt wird,
  und prüft das Ergebnis; das Nutzerlog hat eine Zeile je Änderung. Ein maximiertes Fenster wird nur geprüft (Windows
  passt es selbst an), ein minimiertes bekommt die Änderung beim Wiederherstellen. Nach so einer Änderung kommt die
  beim Schließen gespeicherte Fenstergröße aus der echten Größe des Fensters; vorher konnte eine viel zu große Größe
  gespeichert werden. Ohne die native Bibliothek ändert sich nichts. Auf einem Gerät geprüft (ein Bildschirm): 100,
  150 und 200 % in beide Richtungen, maximiert, angedockt, minimiert, mit offener Bestätigung sowie Schließen und
  erneutes Öffnen. Nicht auf einem Gerät geprüft: ein zweiter Bildschirm mit anderer Skalierung, ein Terminalserver
  oder eine neu verbundene Remotesitzung.
- Das Fenstersymbol (Titelleiste, Taskleiste, Alt+Tab) ist jetzt der Schraubenschlüssel im Akzent, gezeichnet aus derselben Quelle
  wie das Statussymbol (16 bis 256 Pixel), statt des festen blauen Symbols. Der Schlüssel in der Titelleiste hat den Ton mit dem
  höheren Kontrast zum Hintergrund der Titelleiste (Design des Fensters oder Brand_TitleBar_Color); Taskleiste und Alt+Tab behalten
  den Ton der Taskleiste. Ein Wechsel von *Pink* und *Blau* unter *Einstellungen* ändert das Symbol bei offenem Fenster sofort, ebenso
  ein Wechsel des Designs oder des Windows-Modus der Taskleiste. Nur das mitgelieferte Brand_Icon (Repair.ico) wird ersetzt; ein
  eigenes Symbol deiner Firma bleibt, auch wenn seine Datei fehlt und stattdessen das mitgelieferte Symbol gilt (dann folgt es dem
  Akzent). Verknüpfungen und SelfX.exe behalten das Standardsymbol Repair.ico; eine angeheftete Taskleistenschaltfläche kann es
  ebenfalls zeigen. Ohne SelfX_Styles.xaml bleibt das Dateisymbol. Noch nicht auf einem Gerät geprüft: Akzentwechsel bei offenem
  Fenster, Alt+Tab, 100 und 150 % Skalierung, helle und dunkle Taskleiste, die angeheftete Taskleistenschaltfläche und hoher Kontrast.
- Bei größerer Textgröße (zum Beispiel 150 % oder 200 %) bricht die Navigation kein Wort mehr mitten im Wort um (vorher
  wurde *Systeminformationen* bei 150 % zu *Systeminformation-en*). Ihre Breite folgt dem längsten Wort jedes Textes samt
  dem Platz darum, in jeder Sprache; würde sie mehr als 40 % des Fensters belegen, zeigt sie nur die Symbole, wie unter
  900 Pixeln. Die Symbole der Navigation, der Suche und der Info-Schaltflächen wachsen mit der Textgröße (aus 16 Pixeln
  werden bei 150 % 24 und bei 200 % 32); die übrigen Symbole behalten ihre Größe. Die schmale Navigation (nur Symbole) zeigt das ganze Symbol jeder Schaltfläche; vorher
  waren die Symbole von Ticket, Hilfe und Einstellungen abgeschnitten (2 Pixel bei 100 %, 6 Pixel bei 200 %). Japanischer und
  chinesischer Text ohne Leerzeichen zählt je Zeichen; Thai, das Windows an jedem Zeichen umbricht, kann bei großer Textgröße
  nur die Symbole zeigen. Die Navigation ordnet sich neu an, wenn der Zähler des Gerätestatus erscheint oder eine zweite Ziffer
  bekommt (vorher konnte ein Wort daneben brechen, in Italienisch, Portugiesisch, Indonesisch und Bengalisch bei 225 %). Keine neuen Texte. Nicht auf einem Gerät
  geprüft: das Fenster bei 150 % und 200 % Textgröße in Deutsch und in einer Sprache mit langen Wörtern sowie die Fotos
  für die Dokumentation (manuelle Testanleitung im Pull Request).
- **Hinweis in einer gekürzten E-Mail auf Deutsch: Sie-Form.** Der Hinweis am Ende einer Ticket- oder Bericht-E-Mail, die für den Link zu lang war („Hängen Sie die Datei … an“), steht auf Deutsch jetzt in der Sie-Form, weil er in der E-Mail an den Support steht. Die Texte des Fensters bleiben in der Du-Form. Es ändert sich nur der deutsche Text.
- **Anzahl der Lösungen bei null oder einem Treffer.** Ohne passende Lösung zeigte die Zahl „{0} Lösung(en) verfügbar“ mit unersetztem Platzhalter. Die Ursache lag in der Textfunktion: Ein einzelnes Argument 0 oder ein leerer Text galt als „kein Argument“, der Text wurde nicht formatiert. Sie formatiert jetzt, sobald mindestens ein Argument da ist (das gilt für jeden Text mit einem Argument; die übrigen Aufrufe wurden geprüft, bei keinem stand bisher ein Platzhalter). Die Zahl hat einen eigenen kurzen Text ohne Treffer („Keine passende Lösung gefunden.“, den Rat gibt der Hinweis der Suche) und einen für einen Treffer; ab zwei Treffern steht die Zahl. Die Mehrzahl in Deutsch und Englisch ist korrigiert. Die Texte sind in allen 24 Sprachdateien enthalten. Nicht auf einem Gerät geprüft: das Fenster mit einer Suche ohne Treffer, mit einem Treffer und mit mehreren, in Deutsch und einer weiteren Sprache, und der Text bei 150 % Textgröße.
- **Gerätestatus: Knopf der Firmenregeln nur bei veralteten Signaturen.** Die Zeile *Firmenregeln* bot die Signaturaktualisierung bei jeder Ursache an, auch auf einem nicht eingeschriebenen Gerät oder bei ausgeschaltetem BitLocker, wo sie nicht hilft. Jetzt erscheint der Knopf *Virensignaturen laden* nur, wenn `Check-Compliance.ps1` veraltete Signaturen meldet (neues Attribut `Causes="Signatures"` der Remediation, neue Ausgabezeile `SELFX-CAUSES`). Bei den übrigen Ursachen zeigt die Karte, was zu tun ist (Unternehmensportal öffnen), und hat keinen Knopf; sind Signaturen eine von mehreren Ursachen, bleibt der Knopf, und die Karte ergänzt, dass SelfX die übrigen Punkte nicht beheben kann. Der Dienst bleibt unverändert und kennt die Ursachen nicht: Sie entscheiden nur, was das Fenster zeigt. Text der Karte, Cache, Inventar und die Zeile von `Detect-SelfXHealth.ps1` bleiben, wie sie waren. Geändertes Verhalten: Eine selbst gepflegte `Health_Config.xml` ohne `Causes` behält das alte Verhalten (Knopf bei jeder Ursache, jetzt mit dem neuen Namen); ein eigenes Prüfskript für die Firmenregeln ohne die Zeile `SELFX-CAUSES` verliert den Knopf, solange die Remediation `Causes` hat. Nicht auf einem Gerät geprüft: der Gerätestatus mit Firmenregeln auf dem Entwicklungs-PC (nicht eingeschrieben, BitLocker aus) und mit veralteten Signaturen (manuelle Testanleitung im Pull Request).

- **Pinkes Standardsymbol.** Das mitgelieferte Symbol (`Repair.ico`, auch der Rückfall des Statussymbols `icon_systray.ico`) ist
  jetzt eine pinke Kachel (das Pink des Fensters, #D6336C) mit weißem Schraubenschlüssel statt des blauen Symbols. Es wird von
  `tools\New-SelfXDefaultIcon.ps1` aus demselben Schlüssel wie Fenster und Statussymbol gezeichnet (16 bis 256 Pixel, scharfe Kanten
  in kleinen Größen); ein Test prüft, dass die Dateien der Ausgabe des Werkzeugs entsprechen. `SelfX.exe` trägt das Symbol jetzt auch,
  so zeigen es der Explorer und eine angeheftete Taskleistenschaltfläche. Verknüpfungen und Apps & Features nehmen die neue Datei.
  Das Fenster (Titelleiste, Alt+Tab) behält den Schlüssel im Akzent.
- **Taskleistenknopf zeigt die pinke Kachel.** Der laufende Taskleistenknopf zeigte das blaue Dateisymbol statt des Schlüssels im
  Akzent, weil Windows dafür das Relaunch-Symbol des Fensters nimmt (auch wenn SelfX läuft). Das bleibt so: Der Knopf zeigt jetzt die
  pinke Kachel, auch beim Akzent *Blau* (siehe Bekannte Grenzen). Falsch waren nur die Kommentare im Code; das Verhalten ist dokumentiert.
- **Bestätigungen in allen Sprachen.** Die Abschnitte der Bestätigung (*Das passiert*, *Das bleibt unverändert*, *Das kann verloren
  gehen*, *So lange dauert es*) und die Texte während und nach einem Lauf waren in 22 der 24 Sprachen Englisch. Sie sind jetzt
  übersetzt (maschinell, Anrede je Sprache wie bisher).
- **Zwischenablage beim Schließen.** Mit `Copilot_Clear_Clipboard` verlässt der kopierte Copilot-Text die Zwischenablage jetzt auch,
  wenn SelfX vor Ablauf der Zeit geschlossen wird (auch wenn das Fenster mit einem Fehler endet), mit derselben Prüfung: nur solange
  der Text dieses Kopiervorgangs noch darin steht. Geändertes Verhalten: Vorher blieb der Text nach dem Schließen stehen; füge ihn in
  Copilot Chat ein, bevor du SelfX schließt.
- **Maximiertes Fenster nach einer Änderung der Skalierung.** Ein maximiertes Fenster legte seinen Inhalt nach einer Änderung der
  Anzeigeskalierung (zum Beispiel 150 auf 200 %) nur in einen Teil des Fensters und schrieb eine Warnung ins Log. Es bekommt jetzt
  eine eigene Größenmeldung und füllt das Fenster wieder; es bleibt maximiert.
- **Kontrastmodus: Titelleiste lesbar.** In einem Kontrastdesign waren Schlüssel und Titeltext der Titelleiste kaum zu sehen
  (Kontrast bis 1,02:1), weil Windows die Titelleiste in seiner Titelfarbe zeichnet. Beide nehmen jetzt die Textfarbe der
  Windows-Titelleiste, für das aktive und das inaktive Fenster. Ein Wechsel zu einem anderen Kontrastdesign bei offenem Fenster
  ändert jetzt auch die Farben des Fensters (vorher blieben die Farben des ersten Kontrastdesigns).
- **Weitere Symbole wachsen mit der Textgröße.** Die Symbole des Statuskopfs, der Hinweisleiste und der Schaltfläche *Hilfe und
  Support* (keine Treffer) wachsen jetzt wie die übrigen Symbole mit der Textgröße.
- **Die Aktion zum Senden der Protokolle steht nur noch einmal in der Liste.** *Protokolle deines Geräts sammeln und per E-Mail an
  den Support senden* (und die Sitzungsvariante auf einem Terminalserver) erschien doppelt, einmal als einfache und einmal als
  speziellere Lösung, weil die beiden Einträge verschiedene Namen hatten. Beide Einträge haben jetzt in Katalog und allen
  Sprachdateien denselben Namen; die Liste zeigt die Aktion einmal, die Suchwörter beider bleiben erhalten. Was die Aktion tut,
  ändert sich nicht.
- Noch nicht auf einem Gerät mit installiertem Paket geprüft: das neue Symbol in Explorer, Startmenü, Desktop, Apps & Features und
  im Rückfall des Statussymbols; der Taskleistenknopf mit *Pink* und *Blau*; die Bestätigungen in anderen Sprachen; die Zwischenablage
  beim Schließen; maximiert bei 150 und 200 %; die Kontrastdesigns; die Textgröße 200 %. Gemessen mit dem Fenster aus dem Branch:
  Taskleistenknopf mit und ohne Relaunch-Symbol, maximiert 150 auf 200 % und 200 auf 150 %.

### Paket-Assistent

- Ein Fenster (und eine Konsolenfassung für die Automatisierung), das das ganze Paket in einem Lauf baut:
  `.intunewin`, Erkennungsskript und eine kurze Anleitung für Intune oder für einen Server.
- Jedes Feld hat eine Erklärung (*Was trage ich hier ein?*): wofür es ist, wo es erscheint, ein Beispiel und was
  passiert, wenn es leer bleibt. F1 öffnet sie; ein Schalter zeigt alle Erklärungen. In der Konsole zeigt `?` sie.
- Seiten für das Erscheinungsbild mit Vorschau, Support-Kontakte, Ticket und Zuordnungen, Verbindungsprüfung,
  Hinweis vor störenden Aktionen, Terminalserver und Signatur (Zertifikat und Zeitstempeldienst).
- Ein zweites Paket nur mit der Konfiguration (`Install.ps1 -ConfigOnly`), damit eine geänderte Einstellung nicht
  das volle Paket braucht.
- Das Fenster startet auch aus einer PowerShell-7-Sitzung: `Start-SelfXPackageWizard.cmd` leert den geerbten `PSModulePath`
  für den eigenen Prozess, damit Windows PowerShell 5.1 seine eigenen Module nimmt (vorher brach der Bau mit *Get-FileHash
  wurde nicht erkannt* ab). Die Programme, die der Assistent und die Bau-Werkzeuge in Windows PowerShell starten, tun dasselbe.
  Nimmt Windows PowerShell trotzdem ein Kernmodul aus einem PowerShell-7-Ordner, bricht der Assistent am Anfang mit einer
  klaren Meldung ab und baut nichts.
- Das Fenster hat im Dunkelmodus von Windows eine dunkle Titelleiste und folgt einem Wechsel von Windows bei offenem Fenster:
  hell oder dunkel und Kontrastmodus an oder aus werden innerhalb von etwa zwei Sekunden übernommen (Fläche, Vorschau und
  Titelleiste). Die Titelleiste nutzt `SelfXNative.dll`, die Bibliothek des SelfX-Fensters, geladen mit derselben Prüfung wie im
  SelfX-Fenster (`SelfXNative.ps1`, gegen die Liste der Programme); sie braucht PowerShell 7, deshalb startet
  `Start-SelfXPackageWizard.cmd` jetzt PowerShell 7 aus seinem Ordner unter `%ProgramFiles%`, wenn es dort installiert ist (nie über
  den Suchpfad), sonst Windows PowerShell 5.1. Ohne PowerShell 7, ohne
  gebaute Programme oder nach einer fehlgeschlagenen Prüfung behält die Titelleiste die Farben von Windows, das Fenster arbeitet wie bisher,
  und die Konsole zeigt eine Zeile.
  Noch nicht auf einem Gerät geprüft: der Wechsel der Windows-Einstellung bei offenem Fenster (Gerätetest) und das Fenster aus dem
  Nutzlast-Archiv.

- Die Konsolenfassung des Assistenten zeigt Hinweis-, Erklär- und Fragezeilen in Farben, die auf vier Hintergründen
  mindestens 4,5:1 erreichen: Blau von Windows PowerShell 5.1 (mit der aktuellen und mit der alten Farbpalette),
  klassisches Blau und Schwarz von Windows Terminal. Die Erklärzeilen sind jetzt grün statt dunkelgrau, Überschriften
  und Empfehlungen hellcyan statt dunkelcyan. Die Farben stehen an einer Stelle; ein Test prüft jeden Wert der Tabelle
  und dass Hilfe- und Fragezeilen keine eigene Farbe setzen. Rote Fehlzeilen sind nicht Teil dieser Änderung. Auf
  einem Gerät noch nicht geprüft: die Konsole in Windows PowerShell 5.1 und in Windows Terminal (Foto für die Doku).
- Der Assistent zeigt für Auswahlwerte lesbare Texte: die Gruppen (Lokal, Internet, Microsoft, Firma) und Arten (Keine,
  VPN, Intranet) der Netzwerkziele und die Paketart (Vollständig, Vollständig, Konfiguration getrennt, Nur
  Konfiguration). Die Erklärungen zu Gruppe, Art und Paketart nennen den Text, den die Liste zeigt; wo ein Wert getippt
  wird, folgt der englische Wert in Klammern (zum Beispiel *Firma (Company)*). Die Erklärung der Farbe sagt jetzt wie die Liste *Blau*. Die gespeicherten Werte bleiben englisch; eine
  Antwortdatei mit den englischen Werten lädt wie bisher. Die Empfehlung zu den Hostnamen der Messung passt jetzt zum
  Standard (Ja). Die Zusammenfassung vor dem Bau zeigt Ja und Nein in Worten, die Zeile der Netzwerkziele in der Sprache
  des Assistenten und vor jedem Wert die Beschriftung mit dem Namen der Antwort in Klammern (*Netzwerkmessung
  (NetworkEnabled)*), in der Konsole und im Fenster gleich; die Zeilen sind nach der Beschriftung sortiert, nicht nach dem Namen der Antwort. Fehler aus einer Antwortdatei (falscher Wert, unbekannte Antwort, falsches Netzwerkziel oder falsche
  Zuordnung, unbekannte Antwort, fehlende oder ungültige Datei) stehen in der Sprache des Assistenten. Die drei Knöpfe, die den Ausgabeordner in der Intune-Anleitung
  kopieren, heißen *Pfad des Ordners mit den … kopieren* (Regeldateien, Überwachungsdateien, Plattformskripten). Der Hinweis unter einem Schalter liegt nicht mehr unter dessen Fokusrahmen, und der rote
  Hinweis einer Seite verschwindet, sobald die Ursache behoben ist; nach einem Wechsel der Sprache steht er in der neuen Sprache. Die Erklärung zum Defender-Ausschluss nennt fünf Dateien
  wie der Assistent. Ein Test mit mehrfachem *Weiter* und *Zurück* auf der Seite der Netzwerkziele behält alle Ziele; der
  gemeldete Verlust ließ sich nicht nachstellen. Auf einem Gerät noch nicht geprüft: der komplette Durchlauf des Fensters
  mit diesen Änderungen.

- Konsolen-Assistent: Fehlerzeilen beginnen mit „Fehler:“ (englisch `Error:`) und sind gelb, auch wenn die Sprachdateien nicht geladen werden können. Rot ist auf dem Blau von Windows PowerShell 5.1 kaum lesbar (3,8 bis 3,9:1), deshalb ist keine Fehlerzeile der Werkzeuge mehr rot; das gilt auch für die Fehlerzeile von `Get-SelfXAsrEvents.ps1`. Der Hinweis nach einer doppelten Zuordnung gehört zu ihrer Fehlerzeile, und die Zeile beginnt nicht mehr mit „Dieser Wert ist nicht gültig“. Eine kaputte Antwortdatei wird mit der Zeile des Fehlers und einem kurzen Hinweis gemeldet, ohne den technischen Text des JSON-Lesers (der war teils englisch und zeigte ein Stück der Datei). Geprüft in der Konsole von Windows PowerShell 5.1, in der Konsole von PowerShell 7 und im Windows Terminal mit beiden (Präfix sichtbar, Zeile gelb). Noch nicht geprüft: ein Screenreader.

- Ja/Nein-Fragen im Fenster des Paket-Assistenten brechen in die nächste Zeile um, statt abgeschnitten zu werden (zum
  Beispiel die Fragen zu Intune-Remediations und zur Inventardatei); Screenreader lesen weiter die ganze Frage. Die
  Antwortdatei eines Laufs heißt jetzt `selfx-answers-<Version>.json` wie die anderen Dateien des Laufs, auch auf der
  Ergebnisseite und als Vorschlag von *Antworten speichern*. *Antworten laden* und `-AnswerFile` nehmen jede JSON-Datei; ein
  Ausgabeordner eines älteren Laufs mit `selfx-answers.json` wird weiter erkannt und ersetzt, andere Namen nicht. Noch nicht auf
  einem Gerät probiert: das Fenster schmal und breit, ein Screenreader, Speichern, Laden und ein neuer Bau in einen alten
  Ausgabeordner.

### Dienst und Sicherheit

- Der Quelltext des Dienstes ist jetzt der Ordner `Service\SelfXService`: eine Klasse in mehreren Dateien, nach Aufgaben geteilt (Pipe,
  Anfragen, Regeln, Dateiprüfung, Vertrauen, Skriptstart, Job, Ereignisse, Aufräumen, Debug-Modus, Richtlinien), dazu `SafeTree.cs`,
  `SelfXTrust.cs` und `Program.cs`. Der Dienst tut dasselbe wie vorher: dieselben Typen, Methoden, Konstanten und Grenzwerte; ein Vergleich
  der gebauten Programme fand in jeder Methode denselben Code (nur die Reihenfolge unabhängiger Zuweisungen der statischen Felder ist anders). `SelfX.Binaries.json` nennt jede Datei des Ordners. `Install.ps1`, der
  Paketbau und der Paket-Assistent lehnen ein Paket mit einer geänderten, fehlenden oder zusätzlichen Datei in diesem Ordner, einem
  Unterordner, einer anderen Datei oder einem Link dort ab. Nicht auf einem Gerät ausprobiert: Installation und Update mit so gebautem
  Paket (die Prüfungen liefen in den Tests).
- Während einer Anfrage liest der Dienst `Issues_List.xml`, `Health_Config.xml` und `Tool_Config.xml` höchstens einmal (vorher las ein `RUN`
  eines normalen Nutzers den Katalog und `Health_Config.xml` je zweimal und `Tool_Config.xml` bis zu zweimal). Alle Prüfungen der Anfrage
  sehen denselben Stand einer Datei und entscheiden wie vorher, in derselben Reihenfolge. Eine neue Konfiguration gilt ab der nächsten
  Anfrage: Eine laufende Anfrage behält die Werte aus `Tool_Config.xml`, die sie zu ihrem Beginn gelesen hat. Die Dateiprüfung vor einem
  Start liest die Dateien von der Platte, und die zwei Einstellungen, die nach dieser Prüfung gebraucht werden, werden dann neu aus der Datei
  gelesen (`Service_FileCheck`, und `TerminalServer_Health` für die Inventardatei). Außerhalb einer Anfrage (Hintergrundprüfung, Aufräumen)
  liest jeder Leser die Datei selbst, wie bisher.
- Ereignis 4013 meldet bekannte Fehler nach einem Neustart des Dienstes nicht mehr erneut. Nach jeder Prüfung hält der Dienst die gemeldeten Zeilen in
  `ProgramData\SelfX\Cache\Health.reported.json` fest (Art, Name und Status) und übernimmt die Datei beim nächsten Start, wenn sie höchstens 24 Stunden
  alt ist; gemeldet werden nur Zeilen, die sich seitdem geändert haben. Ein Fehler, der nie gemeldet wurde (der Dienst endete zwischen Prüfung und
  Ereignis, oder die Drosselung hat das Ereignis ausgelassen), wird nach dem Neustart weiter gemeldet. Ereignis 4014 arbeitet genauso: Der
  Dienst hält den letzten Zustand je Intune-App in `ProgramData\SelfX\Cache\Apps.reported.json` fest (nur App-ID und Zustand), eine weiter
  fehlgeschlagene App wird nach einem Neustart nicht erneut gemeldet, und eine App, deren Ereignis ausgelassen wurde, meldet die nächste Prüfung. Eine App, die der
  Cache nicht mehr führt, vergisst der Dienst; die Grenze von 200 Apps hält so keine neue App auf. Die Hintergrundprüfung schreibt nach dem Start einmal eine
  Zeile, wenn sie noch nicht läuft, weil die letzte volle Prüfung jünger als das Intervall ist (nach dem ersten Lauf der Hintergrundprüfung nicht mehr;
  `StartDelaySeconds` ist der früheste Zeitpunkt der ersten Prüfung, fällig ist sie ein Intervall nach der letzten vollen Prüfung, jetzt in
  `Health_Config.xml` und der Konfigurationsanleitung beschrieben), mit dem Zeitpunkt der nächsten Prüfung. Eine Einzelprüfung einer Zeile durch einen
  Nutzer verschiebt die Hintergrundprüfung nicht mehr: Das Intervall zählt ab der letzten Hintergrundprüfung oder vollen Prüfung eines Nutzers, nach dem
  Start des Dienstes ab der Zeit des letzten Status. Nicht auf einem Gerät ausprobiert.

- Eine `HEALTH`-Anfrage belegt nicht mehr den Platz von `RUN`. Vorher konnten wiederholte `HEALTH <Id>`-Anfragen mehrerer
  Nutzer den Platz so lange besetzen, dass eine Reparatur eines anderen Nutzers `BUSY` bekam. `HEALTH` hat jetzt einen
  eigenen Platz; eine Anfrage darf auf eine laufende Prüfung warten, jede weitere bekommt sofort `BUSY` (Logcode `R34`,
  Grenze `MaxWaitingHealthRequests`). Eine laufende Reparatur hält `HEALTH` weiterhin fern. Ein gefiltertes `HEALTH` kommt
  nie aus dem Cache, der Status nach einer Reparatur bleibt also frisch. Jeder Nutzer hat höchstens eine `HEALTH`-Anfrage in Arbeit
  (laufend oder wartend, Grenze `MaxHealthRequestsPerUser`); eine weitere Anfrage desselben Nutzers bekommt sofort `BUSY` (Logcode
  `R05`, Ereignis 4002), ein Konto kann also nicht die laufende Prüfung und den Warteplatz zugleich halten. Eine Anfrage, die gewartet hat,
  wird abgelehnt (`R06`), wenn während ihrer Wartezeit eine Reparatur gestartet ist. Nicht mit zwei
  angemeldeten Nutzern auf einem Gerät ausprobiert.

- Der Bericht eines normalen Nutzers enthält jetzt die eigenen Aktionen des Nutzers (`Own-Actions.txt`) und einen Problembericht
  (`SelfX-Problembericht.md`). Eine Aktion gehört einem Nutzer nur über die SID, die der Dienst geschrieben hat: im Kopf einer Lauf-Datei
  des Debug-Modus oder in Start-, End- und Ablehnungszeile von `SelfXService.log`. Andere Nutzer, Hintergrundläufe und Statusprüfungen
  erscheinen nie. Ein Datenschutzfilter (`SelfXPrivacy.ps1`), den auch der Text für Copilot Chat nutzt, ersetzt Profilpfade, Konten, SIDs
  (*User-1*, *User-2*), IP- und MAC-Adressen, den Server eines UNC-Pfads, Hostnamen der eigenen Domäne und Geheimnisse; er hat je Bericht
  ein Zeitlimit von 30 Sekunden. Der Filter ist nicht vollständig; die Anleitungen nennen, was stehen bleiben kann. Neues Issue-Formular
  `bug_report.yml`; SelfX erstellt selbst nie ein Issue.
- Geändertes Verhalten: Start-, End- und Ablehnungszeile einer Aktion in `SelfXService.log` nennen die SID des Aufrufers vor dem
  Kontonamen (`for <SID>`, `from <SID>`). Werkzeuge, die diese Zeilen lesen, müssen die neue Form nehmen. Zeilen eines älteren Dienstes
  haben keine SID und werden nie einem Nutzer zugeordnet.
- Geändertes Verhalten: *Protokolle an den Support senden* gibt einem erhöhten Administrator auch `SelfXService.log.2.old`, `.3.old`, die
  Lauf-Dateien aus `Logs\Runs` (ungefiltert, innerhalb der 30 MB) und den Problembericht des eigenen Kontos. `Logs` und `Logs\Runs` werden
  nur gelesen, wenn nur SYSTEM und Administratoren sie ändern können. Der Problembericht nimmt die SelfX-Version aus `SelfX.Code.json` und
  nennt die Regel, nach der die Aktion gewählt wurde. Sein Feld „Mode“ zeigt jetzt `Client` oder `TerminalServer`; vorher stand dort immer `unknown`.
- Auf einem Gerät mit Windows 11 und einem Konto geprüft: der Bericht mit und ohne Debug-Modus, der Bericht eines erhöhten
  Administrators und die neuen Logzeilen des Dienstes. Noch nicht auf einem Gerät geprüft: zwei Konten auf einem Gerät (auch zwei
  Konten mit gleichem Namen), `DeviceLogs_Compress` = `False`, ein Terminalserver.
- Geändertes Verhalten: *App-Installationen erneut versuchen* und *Defender-Schnellscan* nennen nichts mehr von anderen Nutzern. Die
  Ausgabe der App-Wiederholung nennt nur die Anzahl der Apps; ihr Protokoll nennt die App-ID, die Art des Schlüssels (Gerät oder Nutzer),
  den Zustand und den Fehlercode, keinen App-Namen und keine Nutzer-Objekt-ID. Der Schnellscan nennt die Anzahl der Bedrohungen und
  verweist auf die Windows-Sicherheit; sein Protokoll nennt nur die Anzahl, keinen Bedrohungsnamen. Fehler
  nennen nur den Typ der Ausnahme, nie ihren Text (einen Registrypfad, einen Dateipfad). Die Exitcodes ändern sich nicht. Der Text
  *Nicht mehr nötig* der App-Wiederholung bleibt gleich. Zeilen, die eine ältere Version ins Skriptprotokoll geschrieben hat, können noch
  Namen enthalten; sie bleiben (gefiltert) im Bericht des Nutzers, der die Aktion gestartet hat, bis `DeviceLogs_Days` vergangen ist.
- Geändertes Verhalten: Die Zeile *Firmen-Apps* des Gerätestatus nennt nur Apps des Geräts und Apps, die `Health_Config.xml` benennt.
  Jede andere App eines Nutzerkontos wird als *App of a user account* mit ihrem Fehlercode gezählt und wird nicht mehr für den Neuversuch
  einer einzelnen App angeboten (*Alle Probleme beheben* versucht weiterhin alle fehlgeschlagenen Apps). Vorher nannte die Zeile auch Apps
  anderer Nutzer. Dasselbe gilt für den Text für Copilot Chat. Ein Schlüssel des Intune-Caches, den SelfX nicht erkennt, oder ein Cache,
  der nicht gelesen werden kann, ergibt jetzt einen festen Text in der Zeile statt des Schlüsselpfads.
- Zusätzlich noch nicht auf einem Gerät geprüft: die App-Wiederholung mit einer fehlgeschlagenen App (auch im Cache eines zweiten Kontos),
  der Neuversuch einer App aus der Statuszeile, der Defender-Schnellscan mit einer Testdatei im Profil eines zweiten Kontos, der Bericht
  nach diesen Aktionen, die Zeile *Firmen-Apps* mit einer App eines zweiten Kontos.
- Der Dienst startet nur Skripte, die im installierten Katalog als Systemaktion stehen. Nutzer können nie einen
  Pfad, Code oder Argumente übergeben.
- Vor jedem Skriptstart prüft der Dienst die Rechte der Installation und die installierten Dateien gegen die
  Dateilisten. Code und Konfiguration liegen in zwei Ordnern (`App` und `Config`) mit eigenen Dateilisten.
- Vertrauen per Hash oder per Signatur; AppLocker-Herausgeberregeln und App Control for Business (WDAC) werden
  unterstützt.
- Die Pipe nimmt nur lokale Nutzer an, begrenzt die Verbindungen je Nutzer und gibt jeder Anfrage eine Frist. Das
  Fenster prüft, dass es mit dem echten Dienst spricht, und schickt Aktionen nur an einen bestätigten Dienst.
- Mehrere Nutzer auf einem Gerät: Störende Aktionen sind gesperrt, solange ein anderer Nutzer angemeldet ist (auch
  in einer getrennten Sitzung); der Bericht mit den Geräteprotokollen enthält nur die eigenen Daten des anfragenden
  Nutzers.
- Der Lösch-Helfer folgt nie Junctions, auch nicht, wenn ein Ordner getauscht wird, während er offen ist.
- Der Dienst behält `SeLoadDriverPrivilege` nur für den Neustart der Netzwerkadapter: Direkt nach jedem Start
  entfernt er das Recht aus jedem anderen Skript, das er ausführt; ein Skript, das es noch hat, wird beendet
  (Ereignis 4012 mit dem Ergebnis `PrivilegeError`).
- *Netzwerkverbindung neu starten* startet die physischen Adapter neu, die verbunden oder getrennt sind (Kabel und
  WLAN, keine abgeschalteten, VPN- oder Hyper-V-Adapter), wartet bis zu 60 Sekunden, bis die vorher verbundenen
  wieder verbunden sind, und meldet nur Erfolg, wenn mindestens ein Adapter wieder verbunden ist. Die Bestätigung
  nennt die Adapter des Geräts (Kabel und WLAN) statt aller Adapter.
- Eigenes Windows-Ereignisprotokoll *SelfX* mit Vorgangsnummer, Gründen und Zeiten für Aktionen als SYSTEM, für
  Defender for Endpoint oder ein SIEM.
- Begrenzte Ereignisse: 4099 mit der Zahl der ausgelassenen Einträge wird etwa 15 Sekunden nach dem Ende des
  Zeitfensters geschrieben, auch wenn kein weiteres Ereignis dieser ID folgt, und für jede offene Zahl sofort, wenn
  der Dienst stoppt oder Windows herunterfährt. Vorher kam die Zahl erst mit dem nächsten Ereignis derselben ID und
  ging beim Stoppen verloren. Grenzen und Ereignis-IDs bleiben gleich. Noch nicht auf einem Gerät geprüft: der
  Zeitgeber, der Neustart des Dienstes und das Herunterfahren von Windows.
- Abgelehnte Anfragen im Monitoring: 4099 zählt jede abgelehnte Anfrage, auch die, die `SelfXService.log` wegen seiner
  Grenze von 20 Zeilen je Minute nicht einzeln schreibt (25 abgelehnte Anfragen ergeben 10× 4002 und ein 4099 mit 15
  statt 10). Die Zeile `Rate limit: n further rejected request(s) ...` im Log kommt spätestens etwa 15 Sekunden nach
  dem Ende der Minute und beim Stoppen des Dienstes, nicht erst mit der nächsten Ablehnung, und geht beim Neustart
  nicht mehr verloren. Grenzen, Ereignis-IDs, Texte und Antworten bleiben gleich; das Ereignisprotokoll bekommt nicht
  mehr Einträge als vorher. Noch nicht auf einem Gerät mit installiertem Paket geprüft.
- `SelfXService.log` ist lesbar: Der Dienst startet jede PowerShell mit `NO_COLOR=1` und ohne geerbtes `TERM`, `COLORTERM`,
  `FORCE_COLOR` oder `CLICOLOR_FORCE`; Fehler und Ausgabe von PowerShell stehen als Klartext im Protokoll und nicht mehr als
  `?[31;1m` und `?[0m`. Ein Programm, das ein Skript startet, erbt `NO_COLOR` ebenfalls; eines, das es ignoriert, kann weiter
  Farbcodes schreiben, die als `?[...` erscheinen. Ein Escape-Zeichen in der Ausgabe eines Skripts wird weiterhin durch `?` ersetzt. Noch nicht auf einem Gerät geprüft: eine fehlschlagende Aktion (zum Beispiel Neustart des Intune-Dienstes) im
  Protokoll eines installierten Dienstes.
- Die Vorgangsnummer steht auch in den Skriptlogs: Jedes Skript, das der Dienst startet, bekommt sie in `SELFX_RUN_ID`,
  und jede Zeile eines Skriptlogs, das `Write-SelfXLog` in `%ProgramData%\SelfX\Logs` schreibt, beginnt die Meldung mit
  `[Run <Vorgangsnummer>]`, auch bei *Protokolle an den Support senden*. Nur der Sammler `Collect-DeviceLogs.ps1`, den diese
  Aktion als Unterprozess startet, schreibt kein eigenes Log; sein Bericht trägt keine Nummer. Ein Skriptlog gehört damit
  ohne Uhrzeitvergleich zu seinem Lauf. Der Dienst entfernt vorher jede `SELFX_*`-Variable aus
  seiner eigenen Umgebung, damit nur seine eigenen Werte ein Skript erreichen; ein Wert in anderer Form wird mit einer
  Warnzeile ignoriert. Nutzerlogs bleiben, wie sie sind. Noch nicht auf einem Gerät geprüft: eine Aktion und die
  Hintergrundprüfung mit installiertem Dienst.
- Eine Meldung ist ein Eintrag in den Logs des Fensters, des Statussymbols und der Skripte (`Write-SelfXLog`). Wie in
  `SelfXService.log` werden ESC, jedes andere Steuerzeichen, U+0085, U+2028 und U+2029 durch `?` ersetzt. Ein Text mit
  einem davon kann dadurch keinen Eintrag mehr zerreißen oder einen eigenen vortäuschen (vorher konnte ein Anzeigeprogramm
  ihn als neue Zeile mit eigener Uhrzeit zeigen). Ein Zeilenumbruch (auch ein einzelnes CR, das vorher weggelassen wurde)
  geht weiter in einer eingerückten Zeile. Der Tabulator bleibt, die Länge wird nicht gekürzt. Eine Funktion erledigt das
  für alle. Noch nicht auf einem Gerät geprüft: das Fenster und ein installierter Dienst mit einer Meldung, die solche
  Zeichen enthält (zum Beispiel der französische Neustart-Hinweis).
- Lizenztexte auf jedem Gerät in `App\Licenses`. Die .NET-Laufzeit in den beiden Single-File-Programmen steht unter der
  Microsoft .NET Library License; ihr Text wird mitgeliefert, und die Hinweisdateien erklären, welche Teile MIT sind und welche
  unter den Bedingungen von Microsoft stehen. `THIRD-PARTY-NOTICES.txt` im Repository enthält die Lizenzen der Teile anderer
  Hersteller mit ihren Texten. Sie wird nach `App\Licenses` installiert und liegt im Nutzlast-Archiv. Wer SelfX Service herunterlädt, installiert, nutzt oder weitergibt, erkennt sie an.
- Jedes Paket enthält die Lizenztexte: das vollständige Paket in `App\Licenses`, das Konfigurationspaket in `Licenses`
  (wird nicht installiert; auf dem Gerät bleiben die Texte des vollständigen Pakets). Der Paket-Assistent baut kein Paket aus
  einer Nutzlast ohne sie, und der Release-Build stoppt, wenn einer fehlt.
- Auch die Dateien, die einzeln weitergegeben werden, nennen ihre Lizenz: Die Release-Datei mit den administrativen Vorlagen
  enthält `LICENSE.md`, und das Erkennungsskript sowie `tools\Intune\Detect-SelfXHealth.ps1` nennen im Kopf die MIT-Lizenz und
  das Quell-Repository.
- Keine fremde DLL und keine Windows-SDK-Projektion auf dem Gerät. Die NuGet-Pakete des Builds kommen nur von
  nuget.org mit Pflicht-Signatur des Repositorys.
- Debug-Modus auf Zeit. Ein Administrator schaltet ihn mit `DebugUntilUtc` in `HKLM\SOFTWARE\SelfX\Diagnostics`
  ein (ein Zeitpunkt in UTC, zum Beispiel per Intune-Skript). Die Installation legt diesen Schlüssel mit den Rechten des
  Vertrauensankers an (eine Reparatur unsicherer Rechte löscht auch den Wert) und die Deinstallation entfernt ihn; es muss also
  nur der Wert gesetzt werden. Der Dienst nutzt den
  Schlüssel nur, wenn ausschließlich SYSTEM und Administratoren ihn ändern dürfen, und höchstens 72 Stunden nach seiner
  letzten Änderung; danach endet er von selbst. Solange er an ist, bekommt jede Aktion als SYSTEM eine Lauf-Datei in
  `Logs\Runs` (Ausgabe, Exitcode, Aufrufer, Zeiten; 1 MB, 200 Dateien für alle Läufe, 14 Tage; nur SYSTEM und
  Administratoren können sie lesen), jede Anfrage an den Dienst eine Trace-Zeile ohne ihren Text (20 pro Minute), und
  `SelfXService.log` hält 16 MB mit drei älteren Dateien (die zwei zusätzlichen werden 14 Tage nach dem Debug-Modus gelöscht).
  Der Dienst setzt `SELFX_DEBUG` = `1`, und `Write-SelfXLog` kennt die Stufe `Debug`; die mitgelieferten Skripte schreiben
  noch keine Zeilen dieser Stufe, eigene Skripte der Firma können sie nutzen. Ereignisse 4016 (ein), 4017 (aus) und 4018
  (Schlüssel nicht geschützt). Keine Anfrage an den Dienst kann ihn schalten, und an dem, was erlaubt ist, ändert sich nichts.
  *Protokolle an den Support senden* sammelt die zusätzlichen Protokolldateien und die Lauf-Dateien nicht; Administratoren
  lesen sie in `%ProgramData%\SelfX\Logs`. Noch nicht auf einem Gerät geprüft: das Einschalten per Intune-Skript, eine
  fehlschlagende Aktion mit ihrer Lauf-Datei, das Ende nach Ablauf der Zeit, der Schlüssel nach Installation, Update und
  Deinstallation.
- Ausführliche Protokolle für Nutzer. In den *Einstellungen* kann jeder Nutzer *Ausführlich protokollieren (24 Stunden)*
  einschalten. Dann schreiben Fenster und Statussymbol Zeilen der Stufe `Debug` in die eigenen Protokolle des Nutzers: jede
  Anfrage an den Dienst (Art, Skript einer Aktion, Art der Antwort, Exitcode, Dauer, nie ihre Werte oder der Text der Antwort),
  den Wechsel einer Seite und die Antwort einer Aktion. Der Schalter liegt in `HKCU\Software\SelfX`, endet nach 24 Stunden von
  selbst und schaltet nie den Dienst. Noch nicht auf einem Gerät geprüft: der Schalter als normaler Nutzer und auf einem
  Terminalserver, das Ende nach 24 Stunden in einem offenen Fenster.
- Die Statusmeldung des Fensters und des Tray-Symbols (Fehlertext des Statusjobs) ersetzt U+0080 bis U+009F wie die übrigen Steuerzeichen. Vorher ging alles außer U+0085 durch. Normaler Text bleibt unverändert.
- Prozesse, die eine System-Aktion direkt startet, überleben ihren Lauf nicht mehr. Jeder Lauf (Aktion, erneute
  App-Installation, Prüfung, Hintergrundprüfung) hat ein eigenes Job-Objekt; Prozesse, die ein Skript direkt startet (und ihre
  Nachfahren), gehören dazu, und ein Start mit `CREATE_BREAKAWAY_FROM_JOB` scheitert darin. Bei einer Zeitüberschreitung und
  beim Stoppen des Dienstes beendet der Dienst den Job und damit jeden Prozess des Laufs, auch einen, dessen Elternprozess
  schon beendet ist (vorher fand `taskkill` nur Prozesse unter einem noch laufenden Elternprozess). Geändertes Verhalten:
  Prozesse des Laufs, die 500 ms nach dem Ende von PowerShell noch laufen, werden beendet; die Logzeile hat den Grundcode
  `R33` und die Vorgangsnummer, die Endzeile endet mit `, R33: <n> processes ended`, das Ergebnis bleibt der Exitcode. Ein
  Prozess, der innerhalb der 500 ms von selbst endet, wird nicht gemeldet; mit Rest dauert der Lauf bis zu 500 ms länger. Ein
  Lauf, den der Stopp beendet, bekommt die Logzeile `[R21] Run <Vorgangsnummer> ... was ended because the service is
  stopping.` (Antwort und Ereignis unverändert). Ein Dienst, den ein Skript neu startet, eine geplante Aufgabe und ein Prozess,
  den WMI oder eine andere Komponente für das Skript startet, sind nicht im Job und laufen weiter. Ein Lauf, dessen Job-Objekt
  sich nicht anlegen lässt, startet nicht (`R32`, Antwort *Process control is not available*). Der Dienst startet `taskkill`
  nicht mehr (`HealthStatus.ps1` beendet eine Prüfung über ihrem Zeitlimit weiter damit). Details:
  [Architektur](docs/de/Architecture.md#job-objekt-je-lauf). Mit dem installierten Paket auf einem Gerät geprüft, außer
  *Speicher freigeben* mit kurzem Zeitlimit.
- Die eigenen Aktionen im Bericht der Geräteprotokolle zeigen `R33: <n> processes ended`, wenn der Dienst nach dem Ende von
  PowerShell Prozesse einer Aktion beendet hat (aus der Endzeile des Dienstprotokolls und aus der Lauf-Datei). Eine Lauf-Datei mit
  dieser Zeile wird übernommen; ohne diese Änderung wäre sie übersprungen worden. Mit dem installierten Paket auf einem Gerät
  geprüft.

### Installation und Betrieb

- Richtlinien: Eine Gruppenrichtlinie oder Intune kann Einstellungen von SelfX ohne neues Paket setzen. Neue administrative Vorlage
  `SelfX.admx` mit `en-US` und `de-DE` (Release-Datei `SelfX-Service-<Version>-policy.zip`, auch im Nutzlast-Archiv). Die Werte
  liegen unter `HKLM\SOFTWARE\Policies\SelfX` (nur Computer) und gelten vor den Konfigurationsdateien: Support-Kontakt und
  -Zeiten, Telefonnummern an oder aus (neue Einstellung `Show_Support_Phone`, auch in `Tool_Config.xml` und im Paket-Assistenten),
  Ticket an oder aus und seine Adressen, eine eigene Support-Adresse je Organisation (`Ticket_Org_Mail`, `Ticket_Org_Cc`: je
  Organisationseinheit eine Gruppenrichtlinie oder je Gerätegruppe ein Intune-Profil; nach einer am Gerät gesetzten Adresse, vor
  den Zuordnungen aus `Ticket_Config.xml`), die Seiten und Schalter des Fensters, Sprache, Design und Akzent (Pink oder Blau), das
  Statussymbol, Copilot Chat mit seiner Adresse, das Firmen-Wiki, die Prüfungen von Intune Management Extension, BitLocker und
  Defender, das Inventar, die Netzwerkmessungen, die Aufbewahrung der Protokolle, die Geräteprotokolle, die SID in den Ereignissen,
  ausführliche Protokolle der Nutzer an oder aus, der Debug-Modus des Dienstes und eine Liste gesperrter Aktionen. Jeder Wert wird
  wie der Wert der Datei geprüft; ein ungültiger Wert wird verworfen. Der Schlüssel zählt nur, wenn ausschließlich SYSTEM und
  Administratoren ihn besitzen oder ändern dürfen (die Prüfung des Vertrauensankers); sonst gilt keine Richtlinie, und der Dienst
  schreibt das neue Ereignis 4019. Eine Richtlinie fügt nie ein Skript, einen Pfad oder eine Aktion hinzu: Eine gesperrte Aktion
  blendet das Fenster aus, und der Dienst lehnt sie für jeden Nutzer ab, auch für Administratoren (Logcode `R35`);
  Terminalserver-Einstellungen gehen nur auf `Off`. Der Debug-Modus einer Richtlinie gilt höchstens 72 Stunden ab dem ersten Mal,
  an dem der Dienst den Wert sieht (`ProgramData\SelfX\Cache\Policy.debug.txt`). Das Fenster zeigt in den Einstellungen *Einige
  Einstellungen werden von deiner Organisation verwaltet*. Siehe [Richtlinien](docs/de/Policies.md).
- Richtlinien, Nacharbeit: Eine Reparatur des Gerätestatus, deren Skript oder Nutzerteil gesperrt ist, wird nicht mehr angeboten
  (kein Knopf, nicht in *Alle Probleme beheben*, nicht gezählt). Sperrbar sind nur Aktionen des Katalogs; im gelieferten Paket hat
  keine Reparatur einen Katalogeintrag, `BlockedActions` sperrt also keine davon (eine ganze Prüfung schaltest du mit `Health_IME`,
  `Health_BitLocker` oder `Health_Defender` ab). IDs in `BlockedActions` werden ohne Groß- und Kleinschreibung verglichen, im
  Fenster und im Dienst; eine ID, die kein Katalogeintrag trägt, sperrt nichts und steht einmal in den Protokollen. Der Hinweis
  *Einige Einstellungen werden von deiner Organisation verwaltet* erscheint jetzt bei jedem Wert der Richtlinie (auch Prüfungen,
  Netzwerk, Adresse der Organisation und Debug-Modus); Sprache, Design, Farbe und Statussymbol bleiben Vorgaben, die Nutzer ändern
  können. Die *Einstellungen* stehen immer in der Navigation, auch wenn Darstellung, Statussymbol und Info abgeschaltet sind
  (vorher waren der Schalter *Ausführliche Protokolle* und die Sprache dann nicht erreichbar). Ein Eintrag des ersten Sehens von
  `DebugUntilUtc`, der da, aber nicht lesbar oder nicht in seiner festen Form ist, hält den Debug-Modus der Richtlinie aus; vorher
  wurde er ersetzt, und die 72 Stunden begannen neu. Ereignis 4019, das die Drosselung der Sicherheitsereignisse weggelassen hat,
  wird bei einer späteren Prüfung geschrieben.
- Richtlinien, zweite Nacharbeit. Geändertes Verhalten: Ist *Designauswahl für Nutzer* (`Show_Theme_Button`) deaktiviert, gelten nur
  `Tool_Theme` und `Ui_Accent`, im Fenster und im Statussymbol; ein vorher gespeichertes Design oder eine Farbe eines Nutzers wird
  ignoriert (nicht gelöscht). Geändertes Verhalten: Ist *Seite Gerätestatus* (`Show_Status_Page`) deaktiviert, zeigt auch das
  Statussymbol keinen Gerätestatus (neutrales Symbol, nur der Name, kein Status im Menü, keine Statusabfrage, keine Benachrichtigungen
  über Probleme); ein Doppelklick und ein Klick auf eine Benachrichtigung öffnen die Startseite; der Hinweis nach einem Update bleibt.
  Die vier Zahlenfelder der Vorlage bieten den Wert des Pakets an (90, 7, 60 und 180). Die Hilfetexte sagen, was *Deaktiviert* und
  *Nicht konfiguriert* bewirken, nennen andere Einstellungen mit ihrem Anzeigenamen, sagen, welche Farben des Pakets bleiben, und
  beschreiben den Start des Statussymbols richtig. Ein leerer Eintrag des ersten Mals von `DebugUntilUtc` gilt als fehlend: Der
  Dienst schreibt einen neuen, und die 72 Stunden beginnen dann. Der Dienst liest den Katalog für unbekannte IDs von `BlockedActions`
  nur nach einer Änderung der Liste oder der Datei neu; die Dateien gemeldeter Zustände liegen auf dem Datenträger, bevor sie
  umbenannt werden. Eine Prüfung von IME, Defender oder BitLocker, die eine Richtlinie oder `Health_Config.xml` ausschaltet, verschwindet
  sofort aus Fenster und Statussymbol: Ihre Zeilen fallen auch aus dem gespeicherten Status weg (vorher blieben sie bis zur nächsten
  vollständigen Prüfung, bis zu 15 Minuten, und zählten als Fehler).
- Die mitgelieferte Sprache ist `Auto` (die Anzeigesprache von Windows des Nutzers); vorher war es `de`.
- `Install.ps1` und `Uninstall.ps1` enden jetzt mit einem klaren Exitcode für Intune: 0 für Erfolg, 1618 für einen vorübergehenden Fehler und 1 für
  jeden anderen Fehler. Vorübergehend sind nur ein Ordner, der sich nicht umbenennen lässt, weil eine Datei darin offen ist oder der Zugriff
  verweigert wird (ein fehlender Ordner oder ein vorhandenes Ziel nicht), ein Dienst, der bei der Installation nicht binnen 60 Sekunden stoppt oder nicht verschwindet,
  und Dateien, die andere Programme bei der Deinstallation noch halten. Intune behandelt 1618 als *Wiederholen* (drei Versuche im Abstand von fünf
  Minuten). Ein abgelehntes Paket, eine falsche Signatur oder ein falscher Hash, ein nicht unterstütztes Windows, unsichere Rechte eines Ordners, ein
  Dienst, den `sc.exe` bei der Deinstallation nicht löschen kann, und ein Rückweg, der im selben Lauf scheitert, sind nie vorübergehend; eine
  erforderliche App, die mit 1 scheiterte, bietet Intune innerhalb von etwa 24 Stunden erneut an. Setzt ein späterer Lauf ein unterbrochenes Update
  fort und sein Rückweg scheitert an einem Ordner oder Dienst in Benutzung, endet er mit 1618, und der nächste Versuch setzt fort. Fehlt PowerShell 7,
  bleibt die Installation in Windows PowerShell 5.1 mit Exitcode 0. Die Ausgabe des Builds, die Anleitung des Paketassistenten und die
  Installationsanleitung nennen die Codes; die Anleitung sagt auch, wo der Grund eines Fehlers steht (die Prüfungen vor dem Start des Protokolls
  schreiben kein Log). Nicht auf einem Gerät ausprobiert: der erneute Versuch in Intune nach einem gesperrten Ordner, ein Update und eine
  Deinstallation mit offener Datei.

- **PowerShell 7 zuerst.** `Install.ps1`, `Uninstall.ps1` und `Collect-DeviceLogs.ps1` werden weiter mit Windows PowerShell 5.1
  gestartet, laufen aber in PowerShell 7 weiter, wenn es da ist: einmal, am festen Pfad `%ProgramFiles%\PowerShell\7\pwsh.exe`,
  nur mit Mindestversion, sicheren Rechten, ohne Link und mit gültiger Signatur des Signierers Microsoft Corporation unter einer
  von zwei Microsoft-Wurzeln, und nur wenn es in einer kurzen Probe direkt davor startet und antwortet (`-Version`, 30 Sekunden),
  mit fester Befehlszeile, in `System32` und mit dem Exitcode von PowerShell 7 für Intune. Ein Pfad-Parameter (`-InstallFolder`,
  `-OutputPath`) wird nur als vollständiger Pfad weitergegeben. Eine 32-Bit-Windows-PowerShell startet PowerShell 7 nie. Ohne nutzbares PowerShell 7 bleibt der Lauf mit einer Warnung in Windows PowerShell 5.1; ein
  unsicheres PowerShell 7 stoppt die Installation weiterhin. `Install.log`, `Uninstall.log` und der Bericht der Geräteprotokolle
  nennen die PowerShell des Laufs. Der Installationsbefehl in Intune bleibt gleich.
- **Installation von Hand aus einem PowerShell-7-Fenster.** Windows PowerShell 5.1, aus PowerShell 7 über `Start-Process` oder
  `cmd.exe` gestartet, erbt die Modulordner von PowerShell 7; der Installer brach dann mit „Get-FileHash … nicht erkannt“ ab.
  Die Skripte berechnen SHA256 jetzt über .NET und laden `Microsoft.PowerShell.Security` aus dem Ordner von Windows PowerShell
  selbst, damit klappt es. Die CI lässt die Installer-Tests auch in dieser Lage laufen.
- Das Windows-Ereignisprotokoll *SelfX* wird über .NET angelegt und entfernt (PowerShell 7 hat kein `New-EventLog`); die
  Registrierung ist dieselbe wie bisher (Nachrichtendatei von .NET Framework).
- `Uninstall.ps1`, aus dem Installationsordner gestartet (`%ProgramFiles%\SelfX\App`), verlässt den Ordner, bevor es in
  PowerShell 7 weiterläuft; so lässt sich der Ordner löschen. `Install.ps1` beendet die wartende Windows PowerShell 5.1 nicht mehr,
  wenn das Paket unterhalb des Installationsordners liegt.
- Neue Option in der Anleitung: Der Installationsbefehl kann `pwsh.exe` direkt starten (mit PowerShell 7 als Abhängigkeit);
  Standard bleibt `powershell.exe`.
- `Install.ps1` und `Uninstall.ps1` brechen ab, wenn `-InstallFolder` kein vollständiger Pfad ist (zum Beispiel `.` oder `SelfX`).
  Vorher las `Uninstall.ps1` einen solchen Pfad im Windows-Ordner und löschte dort.
- `Install.ps1` und `Uninstall.ps1` brechen außerdem vor jeder Änderung ab, wenn `-InstallFolder` eine Laufwerks- oder Freigabewurzel,
  den Windows-Ordner oder einen Ordner darunter, Programme, Programme (x86), ProgramData, einen Pfad mit `.`- oder `..`-Abschnitten, `/`
  oder Gerätepräfix oder einen vorhandenen Ordner mit anderem Inhalt als SelfX nennt. Vorher löschte die Deinstallation einen solchen
  Ordner, und ein Update verschob seinen ganzen Inhalt und löschte ihn. Angenommen wird ein Ordner, der nicht existiert, leer ist, SelfX
  enthält, einen Arbeitsordner eines Updates neben sich hat oder unter „Apps & Features“ genannt ist.

- **Update mit Rückweg.** Ein Update kopiert und prüft die neue Version zuerst neben der installierten; erst dann stoppt der
  Dienst, und die Dateien werden durch Umbenennen getauscht. Scheitert ein späterer Schritt, kommt die Version von vorher mit ihrem
  Dienst und Statussymbol zurück, und die Installation endet mit Exitcode 1. Ein Lauf, der mittendrin stoppte (Strom weg), wird
  beim nächsten Lauf zurückgenommen oder fertiggestellt; solange er nicht fertig ist, meldet die Erkennung „nicht installiert“. Der
  Pfad von `SelfX.exe` bleibt gleich, damit bleiben der Taskleisten-Eintrag des Statussymbols und „immer anzeigen“. Der Dienst
  bleibt angemeldet, wenn sein Pfad gleich ist und er als LocalSystem in einem eigenen Prozess läuft; ein anderes Konto oder ein
  anderer Typ legt ihn neu an. Ein Rückweg, der stoppt (zum Beispiel am Dienst), setzt der nächste Lauf fort, ohne die alten
  Dateien für neue zu halten; eine nicht lesbare Zustandsdatei gilt nie als „keine Installation“. Das Update gilt als vollständig,
  sobald der geschützte Ordner `SelfX.UpdateDone` existiert. Nach einem abgebrochenen Update wird das Paket mit dem Vertrauensmodus
  verglichen, zu dem das Gerät zurückkehrt. Jede Prüfung, die nichts ändert, läuft, bevor `%ProgramData%\SelfX` vorbereitet wird.
  Ein Konfigurationspaket wird abgelehnt, solange ein Update nicht fertig ist. Die Deinstallation entfernt die Arbeitsordner.
- Das Statussymbol zeigt keinen Hinweis „aktualisiert“, wenn die installierte Version älter ist als die, die der Nutzer zuletzt
  gesehen hat (ein älteres Paket oder die Version von vorher nach einem gescheiterten Update).
- Das Konfigurationspaket setzt die Rechte nur noch für den Ordner `Config` zurück, nicht mehr für alles darunter.

- Die Erkennungsprüfung der Paket-Testsuite wird auf einem Gerät mit installiertem SelfX als übersprungen gemeldet; die übrigen Prüfungen laufen weiter. Ohne Installation bleibt die Prüfung aktiv.

- Dienst und Starter sind .NET-10-Programme (eigenständig). Sie werden einmal mit `tools\Build-SelfXBinaries.ps1`
  gebaut und bei der Installation per Hash geprüft.
- **Mehrere Organisationen:** Tickets gehen per Autopilot-Group-Tag oder OU an das richtige Team, wahlweise
  eingegrenzt durch eine Intune-Gerätekategorie. Jede Zuordnung hat ihr eigenes Postfach, Cc, Telefon und ihre
  Servicezeiten. Der Assistent schreibt die Konfiguration und je Group Tag und je Kategorie ein
  Intune-Plattformskript.
- **Terminalserver (Vorschau):** Windows Server 2022 und 2025 als Sitzungshost. SelfX übernimmt den Modus von
  Windows, bietet nur Aktionen für die eigene Sitzung an und kann eine feste Support-Adresse nutzen. Installation
  ohne Intune.
- **Terminalserver: Protokolle der eigenen Sitzung.** Die Geräteprotokolle (*Protokolle an den Support senden* als
  Systemaktion) bleiben auf einem Terminalserver ausgeblendet, und der Dienst lehnt sie ab. Eine neue Nutzeraktion
  *Protokolle deiner Sitzung an den Support senden* baut ein Paket nur aus dem eigenen Konto und der eigenen Sitzung: der
  Name des Servers, die Systeminformationen der Sitzung ohne die übrigen Server-Zeilen, die eigenen SelfX-Protokolle, die
  SelfX-Version und der Modus. Keine Protokolle der Maschine, keine Ereignisprotokolle, nichts von anderen Nutzern, kein
  Aufruf des Dienstes. Auf einem Terminalserver öffnen der Knopf und die Kachel *Protokolle an Support senden* diese
  Aktion und sagen das in ihrem Tooltip. Der Datenschutz-Filter läuft über jede Zeile, die neuesten Protokolle zuerst; er
  ersetzt Benutzernamen, Adressen und erkennbare Geheimnisse, lässt den Namen des Servers stehen und arbeitet mit
  Mustern, findet also nicht alles (zum Beispiel den Namen einer Person in einem Text). Grenzen: 1 MB je Protokoll, 10 MB
  insgesamt, die 40 neuesten Dateien und 30 Sekunden Filterzeit für das ganze Paket; auf einem Test-PC waren die 30
  Sekunden nach etwa 1 MB Protokolltext erreicht, die neuesten Protokolle kommen also vollständig, ältere gekürzt.
  `Notes.txt` im Paket nennt jede erreichte Grenze und jedes ausgelassene Protokoll (zum Beispiel eines, das sich beim
  Lesen geändert hat). Das Paket wird wie die anderen Berichte in *Downloads › SelfX-Berichte* gespeichert (Aufbewahrung
  14 Tage) und wie bisher per E-Mail übergeben; ohne nutzbaren Ordner sagt das Ergebnis das. Das Ticket trägt das Paket
  nicht. Neues optionales Katalogelement `Environment` (`TerminalServer`): Ein solcher Eintrag wird auf einem PC nie
  angeboten. Texte in allen 24 Sprachen. Neuer Test `Test-SessionLogs.ps1`. Nicht auf einem Terminalserver mit zwei
  Sitzungen geprüft.
- **Terminalserver: Statussymbol standardmäßig aus, Nutzerprotokoll im Profil (geändertes Verhalten).** Auf Windows Server startet das
  Statussymbol nicht mehr von selbst: kein Run-Eintrag `SelfXTray`, kein automatischer Start aus dem Fenster, und `SelfX_Tray.ps1` beendet sich sofort. Die neue
  Einstellung `TerminalServer_Tray` = `On` in `Tool_Config.xml` bringt das Symbol wie bisher zurück; der Paket-Assistent fragt sie in einem Paket für
  Windows Server ab (Standard `Off`). Das Statussymbol eines PCs bleibt unverändert. Nach einem Update wird der Run-Eintrag eines Terminalservers entfernt,
  außer die Einstellung ist `On`; ein Update beendet laufende Symbole in allen Sitzungen, und ohne `On` starten sie nicht wieder. Ebenfalls auf dem Terminalserver geht das Nutzerprotokoll (Fenster, Statussymbol, Aktionen des
  Nutzers) nach `%LOCALAPPDATA%\SelfX\Logs` des Nutzers, damit Citrix Profile Management und FSLogix es mitnehmen können; auf einem PC bleibt es in
  `ProgramData\SelfX\Logs\Users\<SID>`. Eine Funktion legt die Reihenfolge für den Schreiber und beide Berichte fest; einen Link an der Stelle des
  Ordners oder an der Stelle von `SelfX` darüber lehnen der Schreiber und beide Berichte ab, und SYSTEM liest oder löscht nie im Profil. Eine Sitzung des
  Nutzers löscht alte Protokolle (nach `Log_Retention_Days`) auch am anderen Ort, zum Beispiel die einer früheren Version in `Logs\Users\<SID>`, nur wenn
  der Ordner existiert und dieselben Prüfungen besteht; dort wird nichts angelegt und keinem Link gefolgt. Auch auf einem PC geändert: Der Gerätebericht
  nimmt die eigenen Protokolle aus `%LOCALAPPDATA%\SelfX\Logs`, wenn `Logs\Users\<SID>` im Zeitraum kein Protokoll hat. Ist der Text des Modus
  unerwartet, behandelt SelfX ihn wie einen Terminalserver (fail closed). Neue Tests
  `Test-TrayDefault.ps1` und `Test-UserLogPlace.ps1`. Dokumentation (Deutsch und Englisch): die Einstellung, der Logort, veröffentlichte Anwendungen
  und ein Abschnitt zu Citrix Profile Management und FSLogix mit den Aussagen der Herstellerdokumentation. Nicht auf einem Sitzungshost getestet: Es gibt
  keine Messwerte von einem Sitzungshost, keine veröffentlichte Anwendung, kein Citrix Profile Management und keine FSLogix-Sitzung; auch die Frage des
  Assistenten und das Aufräumen des anderen Orts wurden nicht auf einem Sitzungshost probiert.
- `tools\New-SelfXDefaultIcon.ps1` und sein Test laden `PresentationFramework`: Ohne die Assembly scheiterte das Lesen von `SelfX_Styles.xaml`,
  wenn kein anderer Teil des Prozesses sie geladen hatte, und das Werkzeug endete mit einem Fehler.
- Gerätestatus in Intune-Remediations (`tools\Intune\Detect-SelfXHealth.ps1`) und eine Inventardatei für Log
  Analytics.
- Die Prüfungen Intune-Dienst (IME), Defender und BitLocker lassen sich in `Health_Config.xml` abschalten
  (`<IME Enabled="false" />` usw.). Der Paket-Assistent fragt danach (Standard an; bei einem Paket für Windows Server ist
  der Intune-Dienst standardmäßig aus) und legt ein fehlendes Element an. Eine abgeschaltete Prüfung hat keine Zeile im
  Gerätestatus und keinen Reparatur-Knopf, das Statussymbol zählt sie nicht, ihr Feld in der Inventardatei bleibt leer,
  und das Erkennungsskript lässt ihre Art weg. Vorher hatten Geräte ohne Intune Management Extension, ohne
  BitLocker-Pflicht oder mit dem Virenschutz eines anderen Herstellers dauerhaft ein rotes Statussymbol. Ein fehlender oder
  ungültiger Wert oder ein doppeltes Element lässt die Prüfung an (mit einer Warnung im Log). Die Zeile Firmenregeln prüft
  Registrierung, BitLocker und Defender selbst und bleibt auf *Bald erledigen*, bis `$Require` in `Check-Compliance.ps1`
  passt. Eine erneute Prüfung einer Zeile, deren Prüfung inzwischen abgeschaltet ist, startet nach der kurzen Pause des
  Dienstes eine vollständige Prüfung, damit sie nicht abgelehnt wird. Noch nicht auf einem Gerät probiert: das
  Statussymbol *OK* und *Warnung* mit einem Konfigurationspaket, das die Prüfungen abschaltet (nur automatische Tests).
- Update und Deinstallation schließen vorher die offenen Fenster und Statussymbole; die Deinstallation entfernt alle
  Verknüpfungen von SelfX.
- Nach einem Update zeigt das Statussymbol jedem Nutzer einen kurzen Hinweis: *SelfX Service wurde aktualisiert. Öffne es
  bei Bedarf erneut.* (B55). Ein Update beendet ein offenes Fenster und öffnet es nicht wieder. Das Symbol vergleicht seine
  Version mit der, die der Nutzer zuletzt gesehen hat (`HKCU\Software\SelfX\LastSeenVersion`), und zeigt den Hinweis etwa
  eine halbe Minute nach dem Start, einmal pro Update. Ist für den Nutzer nichts gespeichert (Nutzer, der SelfX nie benutzt
  hat, oder erster Start einer Version, die den Wert kennt), kommt keiner; ein Gerät, das von einer Version ohne diesen Wert
  aktualisiert wird, zeigt den Hinweis also beim ersten Mal nicht. Die Deinstallation lässt die Einstellungen der Nutzer
  stehen, der Hinweis kann daher auch nach einer Deinstallation und Neuinstallation einer anderen Version kommen. Bei
  ausgeschalteten Benachrichtigungen kommt keiner (die Version wird trotzdem gemerkt). Bei ausgeblendetem Symbol
  (`TrayIcon` = `0`) wird nichts gemerkt, der Hinweis kommt verspätet, wenn das Symbol wieder eingeblendet wird.
  Das Fenster wird nicht geöffnet. Neuer Text `Tray_Updated_Text` in allen 24 Sprachdateien. Bei einer manuellen
  Installation als Administrator startet das Symbol bei der nächsten Anmeldung und zeigt den Hinweis dann. Nicht auf einem
  Gerät geprüft: das Update als SYSTEM bei offenem Fenster (Gerätetest des Schritts), die Verteilung eines Updates über
  Intune, der Hinweis mit mehreren angemeldeten Nutzern und in anderen Sprachen.
- Releases baut der Release-Workflow mit `tools\SelfXRelease.Common.ps1`: das Nutzlast-Archiv
  `SelfX-Service-<Version>-payload.zip`, `SHA256SUMS.txt` und die Versionshinweise aus dem englischen
  Änderungsprotokoll.

### Dokumentation

- *Richtlinien*, mehrere Organisationen: warum der Editor eine Support-Adresse zeigt, und Schritt für Schritt je
  Organisationseinheit eine Gruppenrichtlinie oder je dynamischer Gerätegruppe (Gruppentag) ein Intune-Profil. Der Hilfetext der
  Microsoft-Ziele der Netzwerkmessungen nennt die vier Ziele.
- Neue Seite *Richtlinien* (zentraler Speicher im Active Directory, Intune-Import in Schritten mit den Grenzen der Vorschau, mehrere
  Organisationen, die Werte); die Konfigurationsanleitung zeigt, welche Einstellungen eine Richtlinie setzen kann; die Architektur
  nennt den Richtlinienschlüssel als einzige Ausnahme von „Konfiguration nur in `Config`“.
- README, Installation, Konfiguration, Paket-Assistent, Überwachung, Codesignatur-Zertifikat, Architektur und
  Benutzerhandbuch auf Englisch und Deutsch, mit neuen Bildern.
- Neuer Abschnitt *Mehrere Organisationen* in der Konfigurationsanleitung; neues `CONTRIBUTING`.
- Tests prüfen, dass jedes Bild und jeder Verweis zwischen den Dokumenten stimmt.
- Die Überwachungsanleitung zeigt die Ausgabe der Erkennung mit allen Prüfungsarten in der Reihenfolge des Skripts und nennt,
  wann `FailedApps` erscheint. Die deutsche Konfigurationsanleitung zitiert den Hinweis vor störenden Aktionen so, wie ihn das
  Fenster zeigt.
- Die Installationsanleitung sagt in einem hervorgehobenen Kasten, wie PowerShell 7 zu installieren ist (7.6 LTS als MSI,
  maschinenweit, Standardordner, Rechte unverändert, vor SelfX, aktuell halten), und erklärt, welche PowerShell die
  Installation ausführt.
- Texte für Menschen sagen *PowerShell 7* (die aktuelle Version, MSI von Microsoft) statt einer Versionsnummer: README,
  Installation, die Intune-Anleitung des Assistenten. Die Mindestversion steht einmal, in der Installationsanleitung,
  Kapitel 3.2, mit ihrem Grund. Sie ist unverändert: Eine ältere PowerShell 7 startet nichts als SYSTEM. Der Dienst
  antwortet in diesem Fall jetzt `ERROR Your PowerShell 7 is too old` (kein Fenster vergleicht diesen Text; der Grundcode bleibt
  R25), und seine Logzeile nennt die gefundene und die Mindestversion.

### Bekannte Grenzen

- Richtlinien: mit den automatischen Tests (Testschlüssel unter `HKCU`) auf einem Entwicklungs-PC probiert. Noch nicht auf einem Gerät probiert: eine Gruppenrichtlinie einer Domäne, der Intune-Import von `SelfX.admx` (Vorschau)
  und die Rechte des Schlüssels, den Intune anlegt, die Liste *Gesperrte Aktionen* über Intune und die Wirkung ohne Neuinstallation in
  Fenster und Statussymbol. Die Nacharbeit (Reparaturen eines gesperrten Skripts, IDs ohne Groß- und Kleinschreibung, der Hinweis
  in den Einstellungen, der Eintrag des Debug-Modus, 4019 nach der Drosselung) ist nur mit den automatischen Tests probiert. Ein
  Schlüssel, der kurz ohne Wert ist, während Windows die Richtlinie neu schreibt, hebt für diesen Moment jede Sperre auf. Die zweite
  Nacharbeit ist auf einem Entwicklungs-PC mit dem lokalen Gruppenrichtlinien-Editor und in den Schlüssel geschriebenen Werten
  probiert: die Vorlagen im Editor (Zahlenfelder mit dem Wert des Pakets; einen Wert unter dem Minimum setzt der Editor auf das
  Minimum), Aktiviert, Deaktiviert und Nicht konfiguriert bei Text, Zahl und Auswahl (Deaktiviert und Nicht konfiguriert schreiben
  keinen Wert), die Rechte des Schlüssels, gesperrte Aktionen auch für Administratoren (`R35`), unbekannte IDs, der Debug-Modus
  mit den 72 Stunden und dem leeren, gelöschten und falschen Eintrag, Ereignis 4019 bei einem Schlüssel, den Nutzer ändern können,
  die Designauswahl aus in Fenster und Statussymbol und das Statussymbol ohne Gerätestatus. Nicht probiert: Intune, eine
  Gruppenrichtlinie einer Domäne und ein Terminalserver.
- PowerShell 7 zuerst: mit den automatischen Tests und auf einem Entwicklungs-PC als SYSTEM über eine geplante Aufgabe und als
  Administrator probiert (Installation, Update, Deinstallation, Protokollsammlung), jeweils mit einem echten Neustart von Windows
  PowerShell 5.1 in PowerShell 7. Noch nicht probiert: ein Gerät ohne PowerShell 7, ein beschädigtes PowerShell 7 (die Probe vor
  dem Neustart), der Installationsbefehl, der `pwsh.exe` direkt startet, Intune, Autopilot / ESP und Windows Server. Welche
  PowerShell Intune für Erkennungsskripte nutzt, wurde auf keinem Gerät gesehen (Microsoft Learn nennt nur die Wahl 32 oder 64 Bit).
- Das PowerShell 7, das Microsoft mit der nächsten Windows-Version mitliefern will, ist ein MSIX-Paket; SelfX nutzt es nicht
  (Stand Dezember 2026).

- Update von einer Version vor 3.1.0, das nach dem Tausch scheitert: Die Dateien kommen zurück, ihren Dienst meldet der Installer
  aber nicht wieder an; ein Dienst, der für dieses Programm noch angemeldet ist, wird gestartet.
- Update mit Rückweg: mit den automatischen Tests geprüft; auf einem Gerät noch nicht ausprobiert (Update bei offenem Fenster und
  Statussymbol, gesperrte Datei, mittendrin beendetes Update), nicht mit Autopilot / ESP und nicht auf Windows Server.
- Der Terminalserver-Modus ist eine Vorschau, bis er auf einem Server getestet ist.
- Der Taskleistenknopf des Fensters zeigt das pinke Standardsymbol, auch beim Akzent *Blau*: Windows nimmt für den Knopf das Symbol
  des Programms (Relaunch-Symbol), nicht das Symbol des Fensters. Titelleiste und Alt+Tab folgen dem Akzent.
- Begrenzte Ereignisse (4099): Endet der Dienst hart (Absturz, Stromausfall, Ende des Herunterfahrens, bevor der
  Dienst gestoppt ist), und für Einträge, die in den letzten Augenblicken des Stoppens begrenzt werden, kann die Zahl
  der ausgelassenen fehlen. `SelfXService.log` hält abgelehnte Anfragen mit eigener Grenze fest.
- Paket-Assistent: Schaltest du den Kontrastmodus bei offenem Assistenten an oder aus, wird das innerhalb von etwa zwei
  Sekunden übernommen; nach einem Wechsel von einem Kontrastdesign zu einem anderen musst du den Assistenten neu öffnen.
- Paket-Assistent in Windows PowerShell 5.1: Die Titelleiste bleibt im Dunkelmodus hell (`SelfXNative.dll` braucht PowerShell 7).
- Die OU für Ticket-Zuordnungen ist nur so aktuell wie die letzte Anwendung der Gruppenrichtlinien mit Kontakt zu
  einem Domänencontroller.
- Ein Wert, den ein Zuordnungsskript gesetzt hat, bleibt in der Registry, wenn ein Gerät seinen Group Tag oder
  seine Kategorie verliert.
- Der Text für Copilot Chat ersetzt keine Namen, die der Nutzer in die Beschreibung schreibt (der Hinweis, keine Namen
  zu schreiben, bleibt). Eine Versionsnummer mit vier Teilen bis 255 hintereinander (zum Beispiel 4.18.2.1 oder
  1.2.3.4.5) sieht wie eine IPv4-Adresse aus und wird ganz ersetzt. Die Zeilen zum Gerätestatus in diesem Text sind englisch, auch wenn das Fenster
  eine andere Sprache zeigt.
- Eine App gilt als installiert, wenn ihr Programm oder ihr Datenordner vorhanden ist oder sie in der eigenen Sitzung
  läuft (Office: Programmregistrierung; keine Abfrage im Netzwerk). Ein Teams, das installiert, aber auf dem Gerät nie
  gestartet wurde, erscheint als nicht installiert. Firefox aus dem Microsoft Store hat seine Profile unter
  `%LOCALAPPDATA%\Packages`: Läuft es nicht, meldet die Aktion „nicht installiert“ (sie hätte dort nichts gelöscht).
- Ohne den Intune-Dienst behält das Ereignis 4012 des Dienstes Exit-Code 3. Exit-Code 3 einer System-Aktion bedeutet
  „nichts zu tun“ (siehe [Überwachung](docs/de/Monitoring.md)).
- Nicht auf einem Gerät geprüft: die geänderten Texte in anderen Sprachen als Deutsch und Englisch (Hinweisleiste,
  Anrede). Die Übersetzungen sind maschinell und nicht von Muttersprachlern geprüft.
- Nicht auf einem Gerät geprüft: der Weg „die App fehlt“ (*Nicht mehr nötig*, B3-1 bis B3-4 des Gerätetests) und die
  Erkennung der installierten Apps (neues Teams, Chrome, Firefox, OneDrive, Neustart einer App, die nicht läuft).
- Nicht auf einem Gerät geprüft: der Windows-Name auf Windows Server und auf einem Domänen-PC; dieselbe Adresse in
  Hilfe-Fenster, Ticket und E-Mail mit den Geräteprotokollen mit und ohne Adresse des Geräts in der Registry.
- Ob Windows das SelfX-Fenster nach einem Klick auf das Statussymbol nach vorn holen lässt, entscheidet Windows
  (zum Beispiel ein Klick oder eine Taste woanders direkt danach, eine Vollbild-App, ein offenes Menü). Darf es
  nicht, blinkt der Taskleisten-Knopf von SelfX. Ein offenes Fenster wird direkt gefragt und antwortet innerhalb
  einer halben Sekunde.
- Nicht auf einem Gerät mit dem installierten Paket geprüft: das SelfX-Fenster kommt vom Statussymbol aus nach vorn,
  der Rahmen um eine offene Bestätigung, die Bestätigung einer Reparatur im Gerätestatus in einem kleinen Fenster und
  die Bestätigung mit einer Sprachausgabe.
- Nicht auf einem Gerät mit dem installierten Paket geprüft: Lösungsliste, Ticket und Copilot Chat mit der
  Sprachausgabe (Narrator); der Test prüft Liste und Ticket-Dialog mit einem UI-Automation-Client.
- Nicht auf einem Gerät geprüft: der frei gewordene Platz bei *Dein Gerät ist langsam* mit einem großen temporären
  Ordner, einer gesperrten Datei und in Englisch.
- Nicht auf einem Gerät geprüft: die Ticket-E-Mail in den 22 Sprachen außer Deutsch und Englisch in einem Mailprogramm und das
  Aussehen der eingerückten Blöcke in einem Ticketsystem, das die E-Mail als Markdown darstellt.
- Nicht auf einem Gerät geprüft: die Frage von *Alle Probleme beheben* (Aussehen bei kleinem Fenster und großer Schrift, Fokus, Narrator).

### Herkunft

SelfX wurde von Damien Van Robaeys entwickelt; Wolfgang Baeck hat darauf SelfX Service aufgebaut
([wbaeck/SelfX](https://github.com/wbaeck/SelfX)). Siehe die [README](README.de.md#herkunft-und-dank).

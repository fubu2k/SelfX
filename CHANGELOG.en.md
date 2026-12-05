# Changelog

**English** | [Deutsch](CHANGELOG.md)

What changes from one version of SelfX Service to the next. The history of each file is in its header.

The version is the one line of `SelfX Service\Version.txt`. `Detection.ps1` must contain the same value, otherwise
Intune does not detect the update (the packaging checks this). A release gets the tag `v<version>`; the release
workflow checks that tag and `Version.txt` match.

## 3.1.1 (unreleased)

The first release of SelfX Service as a product of its own: a calm, guided window for users, a package wizard
that explains every field, a hardened local service and one Intune package. SelfX runs on-premises with Intune
integration. Terminal servers are supported as a preview.

### Requirements and roll-out

For administrators, before the first deployment:

1. **Windows 11 25H2** (build 26200) or newer. On older versions the installer stops without a change. Add the
   requirement rule in Intune.
2. **PowerShell 7.6 (LTS) as MSI**, machine-wide in the default folder, deployed as its own Win32 app and set as a dependency
   of SelfX. Not the MSIX or Store version (also not `winget install` without `--installer-type wix`). Microsoft publishes
   no MSI from PowerShell 7.7 on; 7.6 is supported until 14 November 2028. Without PowerShell 7 SelfX is still installed,
   so Autopilot is not affected, but no script starts. How to install it: installation guide, *Requirements*.
3. **Build your package** with the package wizard from the payload archive `SelfX-Service-<version>-payload.zip`.
   You need no .NET SDK; nothing is compiled on the devices.
4. **Upload** the `.intunewin` and the detection script that the wizard writes.
5. **AppLocker or App Control:** allow the programs with the hash rules that come with the build, or with publisher
   rules for a signed package.

Defaults to know: the language of the window is German (`Tool_Language` = `de`), the color is *Pink*
(`Ui_Accent`), the hint before disruptive actions is on (`Disturb_Warning`), ticket, Copilot Chat and company wiki
are off. The shortcut and the entry under Apps & features are named *SelfX Service*.

### User interface

- Calm design with rounded cards, a light and a dark appearance and the colors *Pink* or *Blue*; each user can
  choose them under *Settings*. A company color still works.
- Guided use: a start page that says how the device is doing, a search with common problems, and for every solution
  a short confirmation in the row: what happens, what stays, what can be lost and how long it takes. Nothing runs
  without *Yes*.
- The result stays in the row with the next step: *Create a ticket*, *Try again* or *Ask Copilot*. Failed runs show
  a run ID for the support.
- An open confirmation is always in view as a whole, with the name of its solution when it fits, also in a small
  window and on the device status. The keyboard is on its question, a frame marks it. Esc gives the keyboard back to
  *Start*.
- *Send logs to support* from the menu of the status icon brings the SelfX window to the front and opens the
  confirmation in the list of solutions. A second click keeps an open confirmation instead of opening it again.
- An action for an app that is not on the device (Teams, Word, Excel, classic Outlook, Chrome, Firefox, OneDrive, the
  Office license data, the Intune service) no longer says "That worked". The window shows *Not needed any more* with
  the reason, for example "Word is not installed on this device", in all 24 languages. Nothing is closed, started
  or written then: the add-in action for Outlook no longer creates registry keys without Outlook, and the license
  reset no longer closes Office when there is nothing to remove. A missing OneDrive or Intune service no longer
  advises to restart the device. This holds for the solutions in the list and for the *Fix* button of the Intune service row in
  the device status (the example repair `IME` of `Health_Config.xml`, which also gets its own texts in the confirmation).
- The card *Company apps* offers *Try again* only for a failed app or a stalled download. While the row is *Unknown*
  (no Intune apps yet, installations still running) there is no button, and the service refuses the app retry through the
  pipe for a normal user too (`ERROR NotNeeded`). Without the Intune Management Extension the app retry changes nothing and
  shows *Not needed any more* with "The Intune service is not installed on this device." (exit code 3, no ticket offer),
  instead of "That did not work ... Restart your device", in all 24 languages. Not tried on a device with the installed package.
- The restart actions for Word, Excel and classic Outlook, and the Outlook add-in action, no longer say "restarted" when the app
  was not running: they start it (checked program path, no argument), so the text is true. When only the new Outlook runs,
  classic Outlook is started and the new Outlook is not touched.
- Screen readers find every part of a solution in the list after each change: the confirmation with *Yes* and
  *Cancel*, the steps of a running solution, the result and the start button, also after a search. Before, they lost
  them as soon as the list was drawn again, and a screen reader could press the start button of another solution.
  The text boxes of the ticket and of Copilot Chat are read with their label and the introduction, and the keyboard
  starts in the first box. In Copilot Chat the keyboard moves to the first element of each step after *Next* and
  *Back*, so a screen reader reads the new step.
- Screen readers read every button and list item with the name of what it belongs to: *Teams: start* and *Teams:
  what does this solution do?* instead of the same button name in every row, *BitLocker (C:): Error* with the detail
  as help text instead of the text of the data object, named boxes in the help window and a named preview button in
  the package wizard. The status icon shows only the current text as its name, no longer the old and the new one
  after each other. Measured on Windows 11 26H2 (build 26300): the name is the tooltip the icon was shown with,
  followed by the current one; SelfX now shows the icon with an empty tooltip and then sets the text, so the icon is
  never hidden and the keyboard focus stays on it. After a restart of the taskbar (explorer.exe) the old and the new
  text can be read again with the fallback icon of PowerShell until SelfX starts anew; the icon on the window of
  `SelfX.exe` is added with an empty tooltip first then too. Not tried on a device: Narrator on the start page, the device
  status, the help window and the status icon. In the help window the sentence of the remote help row is read with
  the name of the remote help tool (for example *Quick Assist*) instead of the general *Contact detail*.
- In the *Settings*, screen readers read every language of the list with its visible name, for example *English* or
  *Automatisch (Deutsch)*, instead of the text of the data object (*@{Culture=en; Text=English}*). Not tried with a
  screen reader on a device.
- Plain-language texts in German (with "du") and English; 24 languages in total.
- Keyboard, screen readers, text size, contrast themes and animation settings of Windows are followed. The window
  frame of Windows 11 stays sharp on every monitor.
- New solutions, among others: Microsoft Defender quick scan, Office licence reset, Outlook auto-complete, no sound,
  a window outside the screen, a second Excel instance, Citrix Workspace restart, Group Policy update, password reset
  and security info as links. In total 66 solutions.
- Device status with *Free up space* (before and after), *Rebuild search* for Windows search, retry of a single
  company app, plain text for app error codes. The row *Updates* opens *Check for updates* in Settings.
- Help window with the support contacts, *Report a problem* (ticket by e-mail; the user sees the e-mail and sends it),
  Copilot Chat in three guided steps, and Remote Help or Quick Assist. The help window and the ticket name the same
  responsible address: without a matching assignment that is `Ticket_Mail` (empty = `Support_Mail`), with the ticket
  off `Support_Mail`. The help window shows only this one address, and the e-mail with the device logs goes there too.
  SelfX determines the address again each time the help window, the ticket or the device logs e-mail opens, so a group
  tag set later through Intune applies without a restart. Changed compared with 3.1.0: without a matching assignment
  the help window and the device logs e-mail used `Support_Mail` there, now they use `Ticket_Mail`.
- The ticket e-mail is written in the language of the window: the labels of the fields (for example *Time*,
  *Computer*, *Windows build*, *SelfX version*, *Run ID*), the headings *Description of the user* and *Device
  information*, the sentence for an address set on this device (field *Assignment*) and the type in the subject exist in all 24 languages. The time is the local time of the PC with its
  offset from UTC in the date format of the window language, for example `01.12.2026 19:52 Uhr (UTC+01:00)` in German;
  there is no setting for it. The subject is `[<Ticket_Subject_Tag> <type>] <device>` (for example
  `[SelfX Incident] PC-0815`) instead of `[SelfX][Incident] PC-0815`. The description of the user and the device
  information no longer stand in Markdown fences: each block is between two lines with the same random code, which a
  typed text cannot rebuild, and every line of the text is indented by four spaces after an empty line, so a ticket
  system that shows Markdown shows the block as it is (no link, image or HTML from the text or from the name of a Wi-Fi).
  Changed compared with 3.1.0: filters or rules of a ticket system that read the English
  labels, the subject `[<tag>][<type>]` or the time in UTC must be adapted.
- The ticket carries a run ID only when it is opened from the result of a System run, and then with the name of the
  solution or of the line of the device status, for example `Run ID: K7M2QX4P (Restart the network connection)`. This
  also holds for the ticket that comes from *Ask Copilot* of that result, and for a result whose row does not show the
  number. A ticket from the help window, the navigation or Copilot Chat from another place, or after a user action,
  carries none. Before, the window added the run ID of the last System action of the session to every ticket, so a
  ticket about a failed user action could name the run of another action. The window forgets the number when the result
  is closed or the solution is started again. Not tried on a device: a ticket with the e-mail program (draft) after a
  System action and after a user action, and the ticket after *Ask Copilot*.
- Without classic Outlook, the ticket and *Send logs to support* no longer promise an attachment that the mail program
  cannot add: a `mailto:` link cannot carry a file. The texts of the solution, its confirmation, the tooltip, the ticket
  dialog and the e-mail now say that classic Outlook attaches the file and that with another mail program the user
  attaches it; the result names the file and opens the folder with the file selected. The device logs e-mail starts
  with "Hello," and, for mailto, does not say "attached". In all 24 languages.
- The ticket file and the copy of the device logs report are in a folder of the user's own *Downloads* folder,
  *Downloads › SelfX Reports* (*SelfX-Berichte* in German), instead of `%LOCALAPPDATA%\SelfX\Reports`; the result shows
  that name, not the path of the profile. SelfX uses the folder only when it is local, not a link, not inside OneDrive
  and owned by the user; otherwise it keeps `%LOCALAPPDATA%\SelfX\Reports`. When the user creates the next ticket or report,
  SelfX deletes its own files there that are older than 14 days, and the same files in the former folder
  `%LOCALAPPDATA%\SelfX\Reports` (before, every older file was deleted at once); there is no timer, and a folder with the
  name of a language chosen earlier stays. The ticket file now holds the whole text of the ticket, with the description.
- A ticket text that is too long for the mail program is no longer cut in the middle of a line with `[...]`: SelfX
  leaves out the device information as a whole, then shortens the description by whole lines from the end (a single long
  line at a word boundary), and ends the text with a note that names the file; the fixed fields always stay. The result
  of *Send logs to support* shows the run ID for every outcome. Without a usable folder the mail program is not opened and
  the result says so; error messages no longer show the path of the profile. Changed compared with 3.1.0: files in
  `%LOCALAPPDATA%\SelfX\Reports` are no longer used when the Downloads folder can be used. The ticket dialog no longer says
  that the e-mail always contains the device information: with another mail program they are only in the file. Not tried on a device: Thunderbird and the new Outlook as mail program, a Downloads folder in OneDrive or on
  a network share.
- New section *Run ID* in the configuration guide: what the number is and how it leads from a ticket to the run in the
  service log, the script log, the events 4010 to 4012 and the log of the window (with PowerShell examples).
- *System information* shows the row *VLAN ID* in the *Network* group when an active network adapter carries a VLAN tag
  (1 to 4094; several tags are listed). Without a tag, or when the adapters cannot be read, there is no row. The value
  comes from the VLAN ID of the network adapter, which a normal user can read; only a tag that Windows itself sets
  appears. A VLAN that the switch port, 802.1X or a Wi-Fi network assigns is not visible on the PC and gives no row,
  and a tag that a driver keeps only in a setting of its own may give none either. The row is part of the device
  information in the ticket. The text for Copilot Chat does not contain the VLAN ID. On a terminal server the row
  follows the other server rows: only elevated administrators see it. Not tried on a device: an adapter with a real
  VLAN tag (Hyper-V, a driver setting, teaming) and a terminal server.
- The text for Copilot Chat names Windows with its edition the same way as *System information* (for example
  "Windows 11 Pro", also where the registry still says "Windows 10"), keeps version numbers and drive letters, and
  replaces only real IPv4 and IPv6 addresses, also next to a colon ("fe80::1:" becomes "<ip>:"). On a PC without a
  domain the computer name is shown as the device, not as the domain. Step 1 and the explanation say
  what is replaced: e-mail addresses, network addresses, user folders, shares, the device name, the account and the
  domain.
- Status icon next to the clock: a wrench with a ring that shows the status in color and shape.
- The status icon is now called *SelfX Service* in *Settings > Personalization > Taskbar > Other system tray icons*
  and has a setting of its own there. Before, the entry was *PowerShell 7*, and the choice applied to every icon of a
  PowerShell script. Windows names an icon after the program that owns its window (measured on Windows 11 26H2, build
  26300). `SelfX.exe /tray` therefore keeps running while the status icon runs, and the icon belongs to a hidden window
  of `SelfX.exe` with a fixed GUID, so the choice "show" stays after updates. One more `SelfX.exe` process runs per
  signed-in user. After the update to this version Windows creates the entry *SelfX Service* once: `Tray_Pin_Icon`
  puts it next to the clock as before, an own choice under *PowerShell 7* is not taken over. A click, Enter or Space on
  the icon now open the device status (before only a double click; a double click opens it once), and the menu also
  opens by keyboard (Shift+F10 or the menu key). When the status icon is started directly through PowerShell or the
  check refuses the window, it belongs to PowerShell as before (log line; there only a double click opens it).
  `Tray_Pin_Icon` now also finds the entry of the icon when Windows stores its path with a known folder in front, and
  writes a log line when it found none. The uninstallation also ends `SelfX.exe`, found by command line or program
  file. Tried
  on a device with a copy of the installation: name in Settings, menu (mouse and keyboard), click, double click,
  Enter, Space and a restart of the taskbar. Not tried: the installed package, the update, a click on a notification
  and a screen reader on the icon.
- **Status icon: a new window comes to the front, the name after a move, the place after a fallback (B57, B58, B59).**
  A click, Enter or Space on the icon while SelfX was closed started the window on top of the others, but not active:
  the keyboard stayed in the taskbar and the window had no taskbar button until it was clicked. Two causes (measured on
  Windows 11 26H2, build 26300): the icon passed its right to come to the front to the new PowerShell process 1 to 10 ms
  after the start, when Windows still refuses it (error 87); and WPF shows a window that was started hidden without
  activating it, also when it may come to the front. The icon now asks again for the same process only, at most 10 times
  100 ms apart, and the window activates itself once at its first rendering when it is not active. The log line
  "SelfX may come to the front" says True only when Windows accepted the right, otherwise False with the error code.
  When the user moved the icon between the overflow and the place next to the clock in the Windows settings, a screen
  reader read the old and the new text as its name after the next change of the status; the icon now checks its entry
  every 10 seconds and adds itself again once after such a move (log line "Status icon moved by the user"). The choice
  of the user is never changed. When `SelfX.exe` ends while the icon runs, the icon of PowerShell now also gets
  `Tray_Pin_Icon` and its log line within 20 seconds (before only in the first 20 seconds after the start, so it stayed
  in the overflow without a log line). Not yet tried on a device with the installed package (only with a copy of the
  installation and a test GUID); not tried with Narrator.
- The status icon's log line "Status not available" always gives a reason. Right after sign-in, before the first
  status check, it is an information entry ("no data yet") instead of a warning with an empty reason. When the
  status check itself breaks off, the reason is the type of the error (not its text, which can contain paths); when
  it returns nothing, the reason says so. An error text that the status check reports itself is logged without paths (drive and network paths become "<path>", at most 200 characters), and the banner in the window shows the same text, also when the status job breaks off in the window itself. If the state changes from "no data yet" to a real problem, the reason is logged once
  as a warning. The same state is logged only once.
- *Fix all problems* on the device status asks like every solution: a question under the banner (no dialog) with the
  repairs and what each one does, the consequences only where a repair has them, and repairs that are not possible
  right now with their reason. *Yes, fix 3 problems* starts the repairs one after another; Escape or *Cancel*
  changes nothing. Opening, cancelling and starting are in the user log.
- "Your device is running slow" names the freed space in the result ("I have freed 25.7 GB."). The size counts every
  file that was deleted below the temporary folder, in all subfolders; what stayed (files in use) is subtracted. The
  recycle bin is emptied as before but not counted, because Windows reports no size for it. Below 1 MB the result
  has no size. The log line gives the size of all deleted files instead of the first level only. A file in use no
  longer stops the removal of the other files in the same folder. The new text exists in all 24 language files.
- When the SelfX service does not answer (the check of the service fails), the sentence at the top of the start page says *I cannot get the device
  status right now* (like the status icon) and offers no *Have a look now*, and the counter at *Device status* is
  gone. Before, the rows of the last successful check stayed and the old result was shown as if it were current. The
  rows stay on the device status page with their *Last checked* time. When the service answers again, the real
  state counts again. Data that is older than three intervals of the background check (at least 30 minutes; 60
  minutes when the background check is paused) is shown with its time (*As of 10:15: …*), also in the tooltip of the
  counter. The banner of the *Device status* page names the time of old rows in the same way. A check that fails while the service answers (for example a refused *Check all*) only changes the
  recommendation, as before. The two new texts exist in all 24 language files; the Spanish, Italian and French
  *As of* texts no longer contain a preposition that only fits a time of day. Not tried on a device: stopping and starting the
  service with a window open (manual test in the pull request).
- **Device status in plain words.** The cards and the tray notice show a short sentence in the language of the user
  (for example *Drive C: is not encrypted.*, *No restart needed.*, *No Intune apps on this device yet.*) instead of
  the technical English detail. The detail stays as it was in the status cache, the log, the support page and the
  Intune detection; a value that SelfX does not know gives a neutral sentence. The drive is named once (*C:* instead of
  *C::*); the window also reads the old detail of a status cache with *C::* that an update leaves in place. The text of
  a company check (`Script`, `Compliance`) is shown as the script wrote it (at most 400 characters, otherwise with
  "…"); the service marks the last output line of such a script (`DetailSource` = `Script` in the status cache) and
  only a marked text is shown. The messages of SelfX and of .NET, the exit code and a text with an absolute path (drive
  or UNC) are not shown on the card, the neutral sentence takes their place (also for a status cache of an older
  version, which has no mark, until the next check). The own check `Compliance` names the points that are not met in words, also when
  the service has cut its output. A single app reads *Installed apps: 1. All are in order.* instead of "All 1 apps". The
  44 new texts exist in all 24 language files. Known limit: *System information* still shows the technical detail.
  Not tried on a device: the cards on a test PC (manual test in the pull request).
- The notice in the bar of the window asks for a restart every day in all 24 languages. Before, German said every
  day and the other 23 languages said once a week. Every language now keeps one form of address in all texts
  (polite form in most languages, informal form in Polish and German; the rules are in the configuration guide under
  *Languages*), and `Test-LanguageFiles.ps1` reports a mix.
- Changing the display scaling while the window is open (for example 150 % to 200 %) no longer leaves the content
  in a corner of the window or cut off on the right and at the bottom. The window waits until Windows and WPF are
  done, changes its size by one pixel and back so the content is laid out again at the real size, and checks the
  result; the user log has one line per change. A maximized window is only checked (Windows sizes it itself), a
  minimized one gets the change when it is restored. After such a change the window size saved on closing comes
  from the real size of the window; before, a much too large size could be saved. Nothing is changed without the
  native library. Tried on a device (one monitor): 100, 150 and 200 % in both directions, maximized, snapped,
  minimized, an open confirmation and closing and opening again. Not tried on a device: a second monitor with another
  scaling, a terminal server or a reconnected remote session.
- The window icon (title bar, taskbar, Alt+Tab) is now the wrench in the accent, drawn from the same source as the status icon
  (16 to 256 pixels), instead of the fixed blue icon. The wrench in the title bar has the tone with the higher contrast against the
  background of the title bar (the design of the window or Brand_TitleBar_Color); taskbar and Alt+Tab keep the tone of the taskbar.
  Switching between *Pink* and *Blue* under *Settings* changes the icon at once while the window is open, and so does a change of the
  design or of the Windows mode of the taskbar. Only the delivered Brand_Icon (Repair.ico) is replaced; an icon of your own company
  stays, also when its file is missing and the delivered icon is used instead (then it follows the accent). Shortcuts and SelfX.exe
  keep the default icon Repair.ico; a pinned taskbar button may also show it. Without SelfX_Styles.xaml the file icon stays.
  Not tried on a device yet: change of the accent while the window is open, Alt+Tab, 100 and 150 % scaling, light and dark taskbar,
  the pinned taskbar button and high contrast.
- With a larger text size (for example 150 % or 200 %) the navigation no longer breaks a word in the middle (before, German
  *Systeminformationen* became *Systeminformation-en* at 150 %). Its width follows the longest word of each text with the
  space around it, in every language; when it would take more than 40 % of the window, it shows only the symbols, as it
  does below 900 pixels. The symbols of the navigation, the search and the information buttons grow with the text size
  (16 pixels become 24 at 150 % and 32 at 200 %); the other symbols keep their size. The narrow navigation (symbols only) shows the whole symbol of every button; before, the
  symbols of ticket, help and settings were cut off (2 pixels at 100 %, 6 pixels at 200 %). Japanese and Chinese text
  without spaces counts per character; Thai, which Windows breaks at any character, may show only the symbols at a large
  text size. The navigation lays itself out again when the counter of the device status appears or gets a second digit
  (before, a word next to it could break in Italian, Portuguese, Indonesian and Bengali at 225 %). No new texts. Not tried on a device:
  the window at 150 % and 200 % text size in German and in a language with long words, and the photos for the
  documentation (manual test in the pull request).
- **Note in a shortened e-mail in German: formal address.** The note at the end of a ticket or report e-mail that was too long for the link ("Attach the file ...") now uses the formal form (Sie) in German, because it stands in the e-mail to the support. The texts of the window stay in the Du form. Only the German text changes.
- **Solution count with no or one hit.** With no matching solution the count showed "{0} action(s) available" with the placeholder unfilled. The cause was in the text function: a single argument 0 or an empty text counted as "no argument", so the text was not formatted. It now formats whenever there is at least one argument (this applies to every text with one argument; the other calls were checked and none showed a placeholder before). The count has its own short text for no hit ("No matching solution found.", the advice comes from the hint of the search) and for one hit; the number text is used from two hits. German and English plural forms are corrected. The texts are in all 24 language files. Not tried on a device: the window with a search without a hit, with one hit and with several hits in German and one more language, and the text at 150 % text size.
- **Device status: the button of the company rules only for outdated signatures.** The row *Company rules* offered the signature update for every cause, also on a device that is not enrolled or has BitLocker off, where it cannot help. Now the button *Update virus signatures* appears only when `Check-Compliance.ps1` reports outdated signatures (new attribute `Causes="Signatures"` of the remediation, new output line `SELFX-CAUSES`). For the other causes the card shows what to do (open the Company Portal) and has no button; if signatures are one cause among several, the button stays and the card adds that the other points cannot be fixed by SelfX. The service is unchanged and does not know the causes: they only decide what the window shows. The text of the card, the cache, the inventory and the line of `Detect-SelfXHealth.ps1` stay as they were. Changed behaviour: a `Health_Config.xml` of your own without `Causes` keeps the old behaviour (button for every cause, now with the new name); a check script of your own for the company rules without the line `SELFX-CAUSES` loses the button as long as the remediation has `Causes`. Not tried on a device: the device status with company rules on the development PC (not enrolled, BitLocker off) and with outdated signatures (manual test in the pull request).

- **Pink default icon.** The delivered icon (`Repair.ico`, also for the status icon fallback `icon_systray.ico`) is now a pink
  tile (the pink of the window, #D6336C) with a white wrench instead of the blue icon. It is drawn by `tools\New-SelfXDefaultIcon.ps1`
  from the same wrench as the window and the status icon (16 to 256 pixels, sharp edges at small sizes); a test checks that the
  files equal the output of the tool. `SelfX.exe` now carries the icon too, so Explorer and a pinned taskbar button show it.
  Shortcuts and Apps & Features use the new file. The window (title bar, Alt+Tab) keeps the wrench in the accent.
- **Taskbar button shows the pink tile.** The running taskbar button showed the blue file icon instead of the wrench in the accent,
  because Windows takes the relaunch icon of the window for it (also when SelfX runs). This stays so: the button now shows the pink
  tile, also with the accent *Blue* (see Known limits). Only the comments of the code were wrong; the behaviour is documented.
- **Confirmations in every language.** The parts of the confirmation (*What happens*, *What stays unchanged*, *What can be lost*,
  *How long it takes*) and the texts while and after a solution runs were English in 22 of the 24 languages. They are now
  translated (machine translation, form of address of each language as before).
- **Clipboard on closing.** With `Copilot_Clear_Clipboard` the copied Copilot text now also leaves the clipboard when SelfX is
  closed before the time runs out (also when the window ends with an error), with the same check: only while the text of this copy
  is still there. Changed behaviour: before, the text stayed after closing; paste it into Copilot Chat before you close SelfX.
- **Maximized window after a change of the scaling.** A maximized window laid its content out in only a part of the window after
  a change of the display scaling (for example 150 to 200 %) and logged a warning. It now gets its own size message and fills the
  window again; it stays maximized.
- **High contrast: title bar readable.** In a contrast theme the wrench and the title text of the title bar were hardly visible
  (contrast down to 1.02:1), because Windows draws the title bar in its caption color. Both now use the text color of the Windows
  title bar, for the active and the inactive window. A change to another contrast theme while the window is open now also
  changes the colors of the window (before, it kept the colors of the first contrast theme).
- **More symbols grow with the text size.** The symbols of the status head, the hint bar and the button *Help and support* (no
  search result) now grow with the text size like the other symbols.
- **The send-logs action is listed once.** *Collect the device logs and send them to the support by e-mail* (and the session
  variant on a terminal server) appeared twice in the list, once as a simple and once as a more specific solution, because the
  two entries had different names. Both entries now have one name in the catalogue and in all language files, so the list shows
  the action once; the search words of both are kept. Nothing changes in what the action does.
- Not tried on a device with the installed package: the new icon in Explorer, Start menu, desktop, Apps & Features and the tray
  fallback; the taskbar button with *Pink* and *Blue*; the confirmations in other languages; the clipboard on closing; maximized
  at 150 and 200 %; the contrast themes; the text size of 200 %. Measured with the window of the branch: the taskbar button with
  and without relaunch icon, maximized 150 to 200 % and 200 to 150 %.

### Package wizard

- A window (and a console version for automation) that builds the whole package in one run: `.intunewin`, detection
  script and a short guide for Intune or for a server.
- Every field has an explanation (*What do I enter here?*): what it is for, where it appears, an example and what
  happens when it stays empty. F1 opens it; a switch shows all explanations. In the console `?` shows them.
- Pages for branding with preview, support contacts, ticket and assignments, connection check, hint before
  disruptive actions, terminal server and signature (certificate and time stamp service).
- A second package with only the configuration (`Install.ps1 -ConfigOnly`), so a change of settings does not need
  the full package.
- The window starts from a PowerShell 7 session as well: `Start-SelfXPackageWizard.cmd` clears the inherited `PSModulePath`
  for its own process, so Windows PowerShell 5.1 uses its own modules (before, the build stopped with *Get-FileHash was
  not recognized*). The programs the wizard and the build tools start in Windows PowerShell do the same. If Windows PowerShell
  still takes a core module from a PowerShell 7 folder, the wizard stops at the start with a plain message and builds nothing.
- The window has a dark title bar in the dark mode of Windows and follows a change of Windows while it is open: light or dark and
  high contrast on or off are taken over within about two seconds (surface, preview and title bar). The title bar uses
  `SelfXNative.dll`, the library of the SelfX window, loaded with the same check as the SelfX window (`SelfXNative.ps1`, against the
  list of the programs); it needs PowerShell 7, so `Start-SelfXPackageWizard.cmd` now starts PowerShell 7 from its folder under
  `%ProgramFiles%` when it is
  installed there (never from the search path) and Windows PowerShell 5.1 otherwise. Without PowerShell 7, without built programs
  or after a failed check the title bar keeps the colors of Windows, the window works as before and the console shows one line.
  Not tried on a device yet: the title bar with the installed Windows setting changed while the window is open (device test) and the window from the
  payload archive.

- The console version of the wizard shows its hint, explanation and question lines in colors that reach at least 4.5:1
  on four backgrounds: the blue of Windows PowerShell 5.1 (with the current and with the legacy palette), the classic
  blue and the black of Windows Terminal. The explanation lines are now green instead of dark gray, headings and
  recommendations light cyan instead of dark cyan. The colors are set in one place; a test checks every value of the
  table and that the help and question lines set no color of their own. Red error lines are not part of this change.
  Not tried on a device yet: the console in Windows PowerShell 5.1 and in Windows Terminal (photo for the documentation).
- The wizard shows readable texts for choices: the network target groups (Local, Internet, Microsoft, Company) and
  kinds (None, VPN, Intranet) and the package kind (Full, Full, configuration separate, Configuration only). The explanations of group, kind and package kind name the text
  the list shows; where a value is typed, the English value follows in brackets (for example *Firma (Company)* in the
  German wizard). In the German wizard the explanation also says *Blue* like the list. The stored values stay English, so an answer file
  with the English values loads as before. The recommendation for the host names of the measurement now fits the default
  (yes). The summary before the build shows yes and no in words, the network target line in the wizard language and, before each
  value, the label with the name of the answer in brackets (*Network measurement (NetworkEnabled)*), the same in the
  console and in the window. The lines are sorted by the label of the language, not by the name of the answer.
  Errors of an answer file (wrong value, unknown answer, wrong network target or assignment, unknown answer, missing or invalid file) are shown in the language of
  the wizard. The three buttons that copy the output folder in the Intune guide are named *Copy path of the folder with the … files* (rule files, monitoring files, platform scripts). The hint under a
  switch no longer sits under its focus frame, and the red hint of a page disappears as soon as the cause is corrected; after a change of the language it is shown in the new language.
  The explanation of the Defender exclusion names five files, like the wizard. A test with repeated *Next* and *Back* on
  the page of the network targets keeps all targets; the loss that was reported could not be reproduced.
  Not tried on a device yet: the complete walk through the window with these changes.

- Console wizard: error lines start with `Error:` (German `Fehler:`) and are yellow, also when the language files cannot be loaded. Red is hard to read on the blue of Windows PowerShell 5.1 (3.8 to 3.9:1), so no error line in the tools is red any more; this includes the error line of `Get-SelfXAsrEvents.ps1`. The hint after a duplicate assignment is part of its error line, and the line no longer starts with "This value is not valid". A broken answer file is reported with the line of the error and a short hint, without the technical text of the JSON reader (it was partly English and showed a piece of the file). Checked in the console of Windows PowerShell 5.1, in the console of PowerShell 7 and in Windows Terminal with both (prefix visible, line yellow). Not checked yet: a screen reader.

- Yes/no questions of the package wizard window wrap onto the next line instead of being cut off (for example the
  questions about Intune Remediations and the inventory file); screen readers still read the whole question. The answer
  file of a run is now named `selfx-answers-<version>.json` like the other files of the run, also on the result page and
  as the suggestion of *Save answers*. *Load answers* and `-AnswerFile` take any JSON file; an output folder of an older
  run with `selfx-answers.json` is still recognized and replaced, other names are not. Not tried on a device yet: the
  window with narrow and wide sizes, a screen reader, saving, loading and a new build into an old output folder.

### Service and security

- The source of the service is now the folder `Service\SelfXService`: one class in several files, split by task (pipe, requests,
  rules, file check, trust, script start, job, events, housekeeping, debug mode, policies), plus `SafeTree.cs`, `SelfXTrust.cs` and
  `Program.cs`. The service does the same as before: the same types, methods, constants and limits; a comparison of the built
  programs found the same code in every method (only the order of independent assignments of the static fields differs). `SelfX.Binaries.json` lists every file of the folder. `Install.ps1`, the package
  build and the package wizard refuse a package with a changed, missing or additional file in that folder, a sub folder, another file
  or a link there. Not tried on a device: installation and update with a package built this way (the checks ran in the tests).
- During one request the service reads `Issues_List.xml`, `Health_Config.xml` and `Tool_Config.xml` at most once (before, a `RUN` of a
  normal user read the catalog and `Health_Config.xml` twice each and `Tool_Config.xml` up to twice). All checks of the request see the
  same state of a file and decide as before, in the same order. A new configuration applies from the next request: a running request
  keeps the values of `Tool_Config.xml` that it read at its start. The file check before a start reads the files on the disk, and the
  two settings used after that check are read from the file again (`Service_FileCheck`, and `TerminalServer_Health` for the inventory
  file). Outside a request (background check, housekeeping) every reader reads the file itself, as before.
- Event 4013 no longer reports known errors again after each restart of the service. After every check the service records the rows that it
  reported in `ProgramData\SelfX\Cache\Health.reported.json` (type, name and status only) and takes that file over at its next start when it
  is at most 24 hours old, so only rows that changed since then are reported. An error that was never reported (the service stopped between
  the check and the event, or the rate limit left the event out) is still reported after the restart. Event 4014 works the same way:
  the service records the last state per Intune app in `ProgramData\SelfX\Cache\Apps.reported.json` (app ID and state only), so an app that is
  still failed is not reported again after a restart, and an app whose event was left out is reported by the next check. An app that the
  cache no longer lists is forgotten, so the limit of 200 apps never blocks a new one. The background check now writes a line once after a start
  when it does not run yet because the last full check is younger than the interval, with the time of the next check; after the first
  background run of the service the line is not written again. `StartDelaySeconds` is the earliest time of the first check, which is due
  one interval after the last full check (now described in `Health_Config.xml` and the configuration guide). A single check of one row by a user
  no longer delays the background check: the interval counts from the last background check or full check of a user, and after the start of
  the service from the time of the last status. Not tried on a device.

- A `HEALTH` request no longer takes the slot of `RUN`. Before, repeated `HEALTH <Id>` requests of several users could keep
  the slot busy so that a repair of another user got `BUSY`. `HEALTH` now has its own slot; one request may wait for a
  health run in progress, every further one gets `BUSY` at once (log code `R34`, limit `MaxWaitingHealthRequests`). A
  running repair still keeps `HEALTH` away. A filtered `HEALTH` is never taken from the cache, so the status after a repair
  stays fresh. Each user has at most one `HEALTH` request in progress (running or waiting, limit `MaxHealthRequestsPerUser`); a
  further request of the same user gets `BUSY` at once (log code `R05`, event 4002), so one account cannot hold the running check
  and the waiting place together. A request that waited is refused (`R06`) when a repair started during its wait. Not tried on a device with two signed-in users.

- The report of a normal user now holds the user's own actions (`Own-Actions.txt`) and a problem report
  (`SelfX-Problembericht.md`). An action belongs to a user only by the SID that the service wrote: in the head of a run file of
  the debug mode, or in the start line, the end line and the refusals of `SelfXService.log`. Other users, background runs and
  status checks never appear. One privacy filter (`SelfXPrivacy.ps1`), also used by the text for Copilot Chat, replaces
  profile paths, accounts, SIDs (*User-1*, *User-2*), IP and MAC addresses, the server of a UNC path, host names of the own domain
  and secrets; it has a time limit of 30 seconds per report. The filter is not complete; the guides list what can stay.
  New issue form `bug_report.yml`; SelfX never creates an issue itself.
- Changed behaviour: the start line, the end line and the refusals of an action in `SelfXService.log` name the SID of the
  caller before the account name (`for <SID>`, `from <SID>`). Tools that read these lines must take the new form. Lines of an
  older service have no SID and are never assigned to a user.
- Changed behaviour: *Send logs to support* gives an elevated administrator also `SelfXService.log.2.old`, `.3.old`, the run
  files of `Logs\Runs` (unfiltered, within the 30 MB) and the problem report of the own account. `Logs` and `Logs\Runs` are read
  only when only SYSTEM and administrators can change them. The problem report takes the SelfX version from `SelfX.Code.json`
  and names the rule that chose the action. Its field "Mode" now shows `Client` or `TerminalServer`; it always showed `unknown` before.
- Tried on one Windows 11 device with one account: the report with and without the debug mode, the report of an elevated
  administrator and the new log lines of the service. Not tried on a device yet: two accounts on one device (also two accounts
  with the same name), `DeviceLogs_Compress` = `False`, a terminal server.
- Changed behaviour: *Retry app installations* and *Defender quick scan* name nothing of other users any more. The output of the app
  retry gives only the number of apps; its log gives the app ID, the kind of key (device or user), the state and the error code, no app
  name and no user object ID. The quick scan gives the number of threats and points to Windows Security; its log gives only the number,
  no threat name. Errors give only the type of the exception, never its text (a registry path, a file path). Exit
  codes do not change. The text *Not needed any more* of the app retry is unchanged. Lines that an older version wrote to the script
  log can still hold names; they stay in the report of the user who started the action (filtered) until `DeviceLogs_Days` has passed.
- Changed behaviour: the row *Company apps* of the device status names only apps of the device and apps that `Health_Config.xml` names.
  Every other app of a user account is counted as *App of a user account* with its error code and is no longer offered for the retry
  of one app (*Fix all problems* still retries all failed apps). Before, the row also named apps of other users. The same applies to
  the text for Copilot Chat. A key of the Intune cache that SelfX does not recognize, or a cache that cannot be read, now gives a fixed
  text in the row instead of the key path.
- Also not tried on a device yet: the app retry with a failed app (also in the cache of a second account), the retry of one app from the status
  row, the Defender quick scan with a test file in the profile of a second account, the report after these actions, the row *Company apps*
  with an app of a second account.
- The service runs only scripts that are listed as system actions in the installed catalogue. Users can never pass
  a path, code or arguments.
- Before every script start the service checks the rights of the installation and the installed files against the
  file lists. Code and configuration are in two folders (`App` and `Config`) with their own file lists.
- Trust by hash or by signature; AppLocker publisher rules and App Control for Business (WDAC) are supported.
- The pipe accepts only local users, limits connections per user and gives every request one deadline. The window
  checks that it talks to the real service and sends actions only to a confirmed service.
- Several users on one device: disturbing actions are blocked while another user is signed in (also in a
  disconnected session); the device logs report contains only the own data of the requesting user.
- The delete helper never follows junctions, also not when a folder is swapped while it is open.
- The service keeps `SeLoadDriverPrivilege` only for restarting the network adapters: right after every start it
  removes the right from every other script it runs; a script that still has it is ended (event 4012 with the result
  `PrivilegeError`).
- *Restart the network adapters* restarts the physical adapters that are connected or disconnected (cable and Wi-Fi,
  not disabled, VPN or Hyper-V adapters), waits up to 60 seconds until those that were connected are connected again
  and reports success only when at least one adapter is connected again. The confirmation names the adapters of the
  device (cable and Wi-Fi) instead of all adapters.
- Own Windows event log *SelfX* with run ID, reason codes and times for actions as SYSTEM, for Defender for Endpoint
  or a SIEM.
- Rate limited events: 4099 with the number of entries left out is written about 15 seconds after the window has
  ended, also when no further event of that ID follows, and for every open count at once when the service stops or
  Windows shuts down. Before, the count was written only with the next event of the same ID and was lost on a stop.
  Limits and event IDs are unchanged. Not yet tried on a device: the timer, the restart of the service and the
  shutdown of Windows.
- Rejected requests in monitoring: 4099 counts every rejected request, also those that `SelfXService.log` does not
  write one by one because of its limit of 20 lines per minute (25 rejected requests give 10 x 4002 and one 4099 with
  15 instead of 10). The line `Rate limit: n further rejected request(s) ...` in the log comes about 15 seconds after
  the end of the minute at the latest and when the service stops, not only with the next rejection, and is no longer
  lost on a restart. Limits, event IDs, texts and answers are unchanged; the event log gets no more entries than
  before. Not yet tried on a device with the installed package.
- `SelfXService.log` is readable: the service starts every PowerShell it runs with `NO_COLOR=1` and without an inherited
  `TERM`, `COLORTERM`, `FORCE_COLOR` or `CLICOLOR_FORCE`, so errors and other output of PowerShell are plain text and no
  longer show up as `?[31;1m` and `?[0m`. A program that a script starts inherits `NO_COLOR` too; one that ignores it can
  still write colour codes, which show up as `?[...`. An escape character in a script's output is still replaced by `?`. Not
  yet tried on a device: a failing action (for example restarting the Intune service) in the log of an installed service.
- The run ID is in the script logs too: every script that the service starts gets it in `SELFX_RUN_ID`, and every line
  of a script log that `Write-SelfXLog` writes in `%ProgramData%\SelfX\Logs` starts its message with `[Run <run id>]`, also
  for *Send logs to support*. Only the collector `Collect-DeviceLogs.ps1`, which that action starts as a child process,
  writes no log of its own; its report has no run ID. A script log now belongs to its run without comparing times. The service first removes every `SELFX_*` variable of its own environment, so only its
  own values reach a script; a value in another form is ignored with a warning line. User logs stay as they were. Not
  yet tried on a device: an action and the background check with an installed service.
- One message is one entry in the logs of the window, the status icon and the scripts (`Write-SelfXLog`). Like in
  `SelfXService.log`, ESC, every other control character, U+0085, U+2028 and U+2029 are replaced by `?`, so a text with
  one of them can no longer break an entry or fake one of its own (before, a viewer could show it as a new line with its
  own time). A line break (also a CR alone, which was dropped before) still continues on an indented line. The tab stays
  and the length is not cut. One function does this for all of them. Not yet tried on a device: the window and an
  installed service with a message that holds such characters (for example the French restart hint).
- Licence texts on every device in `App\Licenses`. The .NET runtime inside the two single-file programs is under the Microsoft
  .NET Library License; its text is shipped and the notice files explain which parts are MIT and which are Microsoft's terms.
  `THIRD-PARTY-NOTICES.txt` in the repository holds the licenses of the third-party parts with their texts. It is installed into `App\Licenses` and is part of the payload archive. Whoever downloads,
  installs, uses or passes on SelfX Service accepts them.
- Every package carries the licence texts: the full package in `App\Licenses`, the configuration package in `Licenses`
  (not installed; the device keeps the texts of the full package). The package wizard builds no package from a payload
  without them, and the release build stops when one is missing.
- The files that are handed out on their own name their licence too: the release file with the administrative templates
  holds `LICENSE.md`, and the detection script and `tools\Intune\Detect-SelfXHealth.ps1` name the MIT License and the source
  repository in their header.
- No third-party DLL and no Windows SDK projection on the device. NuGet packages of the build come only from
  nuget.org with a required repository signature.
- Debug mode for a limited time. An administrator switches it on with `DebugUntilUtc` in
  `HKLM\SOFTWARE\SelfX\Diagnostics` (a time in UTC, for example with an Intune script). The installation creates this key with
  the rights of the trust anchor (a repair of unsafe rights also deletes the value) and the uninstallation removes it, so only
  the value has to be set. The service uses the key
  only when SYSTEM and Administrators are the only accounts that may change it, and for at most 72 hours after its last
  change; then it ends by itself. While it is on, every action as SYSTEM gets a run file in `Logs\Runs` (output, exit code,
  caller, times; 1 MB, 200 files for all runs, 14 days; only SYSTEM and Administrators can read it), every request to the
  service gets a trace line without its text (20 per minute), and `SelfXService.log` keeps 16 MB with three older files (the
  two extra ones are deleted 14 days after the debug mode). The service sets `SELFX_DEBUG` = `1` and `Write-SelfXLog` knows
  the level `Debug`; the scripts that come with SelfX write no lines of this level yet, own scripts of the company can.
  Events 4016 (on), 4017 (off) and 4018 (key not protected). No request to the service can switch it, and nothing that is
  allowed changes. *Send logs to support* does not collect the extra log files and the run files; administrators read them
  in `%ProgramData%\SelfX\Logs`. Not yet tried on a device: the switch with an Intune script, a failing action with its run
  file, the end after the time, the key after installation, update and uninstallation.
- Detailed logging for users. In *Settings* every user can switch on *Detailed logging (24 hours)*. Then the window and the
  status icon write lines of the level `Debug` into the user's own logs: every request to the service (kind, script of an
  action, kind of the answer, exit code, duration, never its values or the text of the answer), the change of a page and the
  answer of an action. The switch is stored in `HKCU\Software\SelfX`, ends by itself after 24 hours and never switches the
  service. Not yet tried on a device: the switch as a normal user and on a terminal server, the end after 24 hours in an open
  window.
- The status message of the window and the tray (error text of the status job) replaces U+0080 to U+009F like the other control characters. Before, all of them passed except U+0085. Plain text is unchanged.
- Processes that a System action starts directly no longer outlive its run. Every run (action, app retry, health check,
  background check) has its own job object; processes that a script starts directly (and their descendants) belong to it,
  and a start with `CREATE_BREAKAWAY_FROM_JOB` fails in it. At a timeout and when the service stops, the service ends the
  job and with it every process of the run, also one whose parent has already ended (before, `taskkill` found only
  processes below a living parent). Changed behaviour: processes of the run that still run 500 ms after PowerShell ended are
  ended; the log line has the reason code `R33` and the run ID, the end line ends with `, R33: <n> processes ended`, the
  result stays the exit code. A process that ends by itself within the 500 ms is not reported; with a rest the run takes up
  to 500 ms longer. A run that the stop ends gets the log line `[R21] Run <run id> ... was ended because the service is
  stopping.` (answer and event unchanged). A service that a script restarts, a scheduled task and a process that WMI or
  another component starts for the script are not in the job and keep running. A run whose job object cannot be created
  does not start (`R32`, answer *Process control is not available*). The service no longer starts `taskkill`
  (`HealthStatus.ps1` still ends a check over its time limit with it). Details:
  [Architecture](docs/Architecture.md#job-object-per-run). Tried on a device with the installed package, except *Free up
  space* with a short time limit.
- The own actions in the device logs report show `R33: <n> processes ended` when the service ended processes of an action
  after PowerShell had ended (from the end line of the service log and from the run file). A run file with this line is
  taken; without this change it would have been skipped. Tried on a device with the installed package.

### Installation and operation

- Policies: a group policy or Intune can set settings of SelfX without a new package. New administrative template
  `SelfX.admx` with `en-US` and `de-DE` (release file `SelfX-Service-<version>-policy.zip`, also in the payload archive). The
  values are below `HKLM\SOFTWARE\Policies\SelfX` (computer only) and come before the configuration files: support contact and
  hours, the phone numbers on or off (new setting `Show_Support_Phone`, also in `Tool_Config.xml` and the package wizard), ticket
  on or off and its addresses, an own support address per organization (`Ticket_Org_Mail`, `Ticket_Org_Cc`: one group policy per
  organizational unit or one Intune profile per device group; after an address set on the device, before the assignments of
  `Ticket_Config.xml`), the pages and switches of the window, language, design and accent (Pink or Blue), the status icon, Copilot
  Chat with its address, the company wiki, the checks of the Intune Management Extension, BitLocker and Defender, the inventory, the
  network measurements, the log retention, the device logs, the SID in the events, detailed logging of the users on or off, the
  debug mode of the service and a list of blocked actions. Each value is checked like the value of the file; an invalid value is
  dropped. The key counts only when SYSTEM and Administrators are the only accounts that own it or may change it (the check of the
  trust anchor); otherwise no policy applies and the service writes the new event 4019. A policy never adds a script, a path or
  an action: a blocked action is hidden in the window and refused by the service for every user, also for administrators (log
  code `R35`); terminal server settings can only be set to `Off`. The debug mode of a policy lasts at most 72 hours from the first
  time the service sees the value (`ProgramData\SelfX\Cache\Policy.debug.txt`). The window shows *Some settings are managed by
  your organization* in the settings. See [Policies](docs/Policies.md).
- Policies, follow-up: a repair of the device status whose script or part of the user is blocked is no longer offered (no button,
  not in *Fix all problems*, not counted). Only actions of the catalogue can be blocked; in the delivered package no repair has a
  catalogue entry, so `BlockedActions` blocks none of them (a whole check is switched off with `Health_IME`, `Health_BitLocker`
  or `Health_Defender`). Ids of `BlockedActions` are compared without case, in the window and in the service; an Id that no
  catalogue entry carries blocks nothing and is named once in the logs. The note *Some settings are managed by your
  organization* now shows for every value of the policy (also the checks, the network, the organization address and the debug
  mode); language, design, color and the status icon stay defaults that users can change. *Settings* are always shown in the
  navigation, also when appearance, status icon and information are switched off (before, the switch *Detailed logging* and the
  language could not be reached then). The record of the first time of `DebugUntilUtc` that exists but cannot be read, or is not
  in its fixed form, keeps the debug mode of the policy off; before, it was replaced and the 72 hours started again. Event 4019
  that the rate limit of the security events left out is written at a later check.
- Policies, second follow-up. Changed behaviour: with *Design choice for users* (`Show_Theme_Button`) disabled, only `Tool_Theme`
  and `Ui_Accent` apply, in the window and the status icon; a design or color that a user saved before is ignored (not deleted).
  Changed behaviour: with *Device status page* (`Show_Status_Page`) disabled, the status icon shows no device status either
  (neutral icon, only the name, no status in its menu, no status query, no notifications about problems); a double click and a
  click on a notification open the start page; the notice after an update stays. The four number fields of the template offer the
  value of the package (90, 7, 60 and 180). The help texts say what *Disabled* and *Not configured* do, name other settings by
  their display name, say which package colors stay, and describe the start of the status icon correctly. An empty record of the
  first time of `DebugUntilUtc` counts as missing: the service writes a new one and the 72 hours start then. The service reads the
  catalogue for unknown Ids of `BlockedActions` again only after a change of the list or of the file; the files of reported states
  reach the disk before they are renamed. A check of IME, Defender or BitLocker that a policy or `Health_Config.xml` switches off
  leaves the window and the status icon at once: its rows are dropped from the stored status too (before, they stayed until the next
  full check, up to 15 minutes, and were counted as errors).
- The delivered language is `Auto` (the Windows display language of the user); before it was `de`.
- `Install.ps1` and `Uninstall.ps1` now end with a clear exit code for Intune: 0 for success, 1618 for a transient failure and 1 for every
  other failure. Transient are only a folder that cannot be renamed because a file in it is open or the access is refused (a missing
  folder or a target that exists is not), a service that does not stop within 60 seconds or does not disappear at the installation, and files that
  other programs still hold at the uninstallation. Intune treats 1618 as *Retry* (three tries, five minutes apart). A refused package,
  a wrong signature or hash, an unsupported Windows, unsafe rights of a folder, a service that `sc.exe` cannot delete at the
  uninstallation and a way back that fails in the same run are never transient; Intune offers a required app that failed with 1 again
  within about 24 hours. When a later run continues an interrupted update and its way back stops at a folder or the service in use, it
  ends with 1618 and the next try continues. A missing PowerShell 7 still leaves the installation in Windows PowerShell 5.1 with exit
  code 0. The build output, the guide of the package wizard and the installation guide name the codes; the guide also says where the
  reason of a failure is (the checks before the log starts write no log). Not tried on a device: the retry in Intune after a locked
  folder, an update and an uninstallation with an open file.

- **PowerShell 7 first.** `Install.ps1`, `Uninstall.ps1` and `Collect-DeviceLogs.ps1` are still started with Windows
  PowerShell 5.1, but go on in PowerShell 7 when it is there: once, at the fixed path `%ProgramFiles%\PowerShell\7\pwsh.exe`,
  only when it has the minimum version, safe rights, no link and a valid signature of the signer Microsoft Corporation under one
  of two Microsoft roots, and only when it starts and answers in a short probe just before (`-Version`, 30 seconds), with a fixed
  command line, in `System32`, and with the exit code of PowerShell 7 for Intune. A path parameter (`-InstallFolder`,
  `-OutputPath`) is passed on only as a full path. A 32-bit Windows PowerShell never starts PowerShell 7. Without a usable PowerShell 7 the run stays in Windows PowerShell 5.1 with a warning;
  an unsafe PowerShell 7 still stops the installation. `Install.log`, `Uninstall.log` and the device logs report name the
  PowerShell of the run. The Intune install command does not change.
- **Installation by hand from a PowerShell 7 window.** Windows PowerShell 5.1 started from PowerShell 7 through `Start-Process`
  or `cmd.exe` inherits the module folders of PowerShell 7; the installer then stopped with "Get-FileHash … not recognized".
  The scripts now compute SHA256 through .NET and load `Microsoft.PowerShell.Security` from the folder of Windows PowerShell
  itself, so this works. The CI runs the installer tests in this situation too.
- The Windows event log *SelfX* is prepared and removed through .NET (PowerShell 7 has no `New-EventLog`); the registration is
  the same as before (message file of the .NET Framework).
- `Uninstall.ps1` started from the install folder (`%ProgramFiles%\SelfX\App`) leaves the folder before it goes on in
  PowerShell 7, so the folder can be deleted. `Install.ps1` no longer ends the waiting Windows PowerShell 5.1 when the package
  lies below the install folder.
- New option in the guide: the install command can start `pwsh.exe` directly (with PowerShell 7 as a dependency); the default
  stays `powershell.exe`.
- `Install.ps1` and `Uninstall.ps1` stop when `-InstallFolder` is not a full path (for example `.` or `SelfX`). Before,
  `Uninstall.ps1` read such a path in the Windows folder and deleted there.
- `Install.ps1` and `Uninstall.ps1` also stop before any change when `-InstallFolder` names a drive or share root, the Windows folder
  or a folder below it, Program Files, Program Files (x86), ProgramData, a path with `.` or `..` segments, `/` or a device prefix, or
  an existing folder with other content than SelfX. Before, the uninstallation deleted such a folder and an update moved its whole
  content aside and deleted it. A folder that does not exist, is empty, holds SelfX, has a work folder of an update next to it or is
  named in Apps & Features is accepted.

- **Update with a way back.** An update copies and checks the new version next to the installed one first; only then the service
  stops and the files are exchanged by renames. When a later step fails, the version of before comes back with its service and
  status icon, and the installation ends with exit code 1. A run that stopped in the middle (power loss) is undone or finished by
  the next run; while it is unfinished, the detection reports "not installed". The path of `SelfX.exe` stays the same, so the
  taskbar entry of the status icon and "always show" stay. The service stays registered when its path is the same and it runs as
  LocalSystem in its own process; another account or type registers it anew. A way back that stops (for example at the service) is
  continued by the next run without taking the old files for new ones; a state file that cannot be read never counts as "no
  installation". The update counts as complete once the protected folder `SelfX.UpdateDone` exists. After an interrupted update the
  package is compared with the trust mode the device goes back to. Every check that changes nothing runs before
  `%ProgramData%\SelfX` is prepared. A configuration package is refused while an update did not finish. Uninstall removes the work
  folders.
- The status icon shows no "updated" notice when the installed version is older than the one the user saw last (an older
  package, or the version of before after a failed update).
- The configuration package resets the rights of the folder `Config` only, no longer of everything below it.

- The detection check of the package test suite is reported as skipped on a device with SelfX installed; the other checks run. Without installation the check stays active.

- The service and the starter are .NET 10 programs (self-contained). They are built once with
  `tools\Build-SelfXBinaries.ps1` and checked by hash during installation.
- **Several organizations:** tickets go to the right team by Autopilot group tag or OU, optionally narrowed by an
  Intune device category. Each assignment has its own mailbox, Cc, phone and hours. The wizard writes the
  configuration and one Intune platform script per group tag and per category.
- **Terminal servers (preview):** Windows Server 2022 and 2025 as a session host. SelfX takes the mode from Windows,
  offers only actions for the own session and can use one fixed support address. Installed without Intune.
- **Terminal servers: logs of the own session.** The device logs (*Send logs to support* as a system action) stay
  hidden on a terminal server, and the service refuses them. A new user action *Send the logs of your session to the
  support* builds a package only from the own account and session: the name of the server, the system information of
  the session without the other server rows, the own SelfX logs, the SelfX version and the mode. No machine logs, no
  event logs, nothing of other users, no call to the service. On a terminal server the button and the tile *Send logs
  to support* open this action and say so in their tooltip. The privacy filter runs over every line, the newest logs
  first; it replaces user names, addresses and recognizable secrets, keeps the name of the server and works with
  patterns, so it does not find everything (for example the name of a person in a text). Limits: 1 MB per log, 10 MB
  in total, the 40 newest files and 30 seconds of filtering for the whole package; on a test PC the 30 seconds were
  reached after about 1 MB of log text, so the newest logs come complete and older ones are cut. `Notes.txt` in the
  package names every limit that was reached and every log that was left out (for example a log that changed while it
  was read). The package is saved in *Downloads › SelfX Reports* like the other reports (retention 14 days) and handed
  over by e-mail as before; without a usable folder the result says so. The ticket does not carry the package. New
  optional catalogue element `Environment` (`TerminalServer`): such an entry is never offered on a PC. Texts in all 24
  languages. New test `Test-SessionLogs.ps1`. Not tried on a terminal server with two sessions.
- **Terminal servers: status icon off by default, user log in the profile (changed behaviour).** On Windows Server the status icon
  no longer starts by default: no Run entry `SelfXTray`, no automatic start from the window, and `SelfX_Tray.ps1` ends at once. The new
  setting `TerminalServer_Tray` = `On` in `Tool_Config.xml` brings the icon back as before; the package wizard asks for it in a package for
  Windows Server (default `Off`). The status icon of a PC is unchanged. After an update the Run entry of a terminal server is removed unless
  the setting is `On`; an update ends the running icons in all sessions, and without `On` they do not start again. Also on a terminal server the user log (window, status icon, actions of the
  user) goes to `%LOCALAPPDATA%\SelfX\Logs` of the user, so Citrix Profile Management and FSLogix can take it along; on a PC it stays in
  `ProgramData\SelfX\Logs\Users\<SID>`. One function decides the order for the writer and for both reports; a link in the place of the
  folder or of `SelfX` above it is rejected by the writer and by both reports, and SYSTEM never reads or deletes in the profile. A session of the
  user also deletes old logs (after `Log_Retention_Days`) at the other place, for example the logs of an earlier version in `Logs\Users\<SID>`,
  only when that folder exists and passes the same checks; nothing is created there and no link is followed. Changed on a PC too: the device
  report adds the user's own logs from `%LOCALAPPDATA%\SelfX\Logs` when `Logs\Users\<SID>` has no log of the period. If the mode text is
  unexpected, SelfX treats it as a terminal server (fail closed). New tests
  `Test-TrayDefault.ps1` and `Test-UserLogPlace.ps1`. Documentation (English and German): the setting, the log place, published applications
  and a section on Citrix Profile Management and FSLogix with the statements of the vendor documentation. Not tested on a session host: there
  are no measured values from a session host, no published application, no Citrix Profile Management and no FSLogix session; the question of the
  wizard and the housekeeping of the other place were not tried on a session host either.
- `tools\New-SelfXDefaultIcon.ps1` and its test load `PresentationFramework`: without it, reading `SelfX_Styles.xaml` failed whenever no
  other part of the process had loaded the assembly, and the tool ended with an error.
- Device status in Intune Remediations (`tools\Intune\Detect-SelfXHealth.ps1`) and an inventory file for Log
  Analytics.
- The checks Intune service (IME), Defender and BitLocker can be switched off in `Health_Config.xml`
  (`<IME Enabled="false" />` and so on). The package wizard asks for them (default on; the Intune service is off by default
  for a Windows Server package) and adds a missing element. A check that is off has no row in the device status and no
  repair button, the status icon does not count it, its field in the inventory file stays empty, and the detection script
  leaves its type out. Before, devices without the Intune Management Extension, without a BitLocker requirement or with the
  antivirus of another vendor always had a red status icon. A missing or invalid value, or the element twice, keeps the
  check on (with a warning in the log). The compliance row checks the enrollment, BitLocker and Defender itself and stays
  *Pending* until `$Require` in `Check-Compliance.ps1` matches. A recheck of a row whose check was switched off meanwhile
  starts a full check after the short pause of the service, so it is not refused. Not tried on a device yet: the status
  icon *OK* and *Warning* with a configuration package that switches the checks off (automatic tests only).
- An update or uninstall closes the open windows and status icons first; the uninstall removes all SelfX
  shortcuts.
- After an update the status icon shows each user one short notification, *SelfX Service was updated. Open it
  again if you need it.* (B55). An update ends an open window and does not open it again. The icon compares its version
  with the one the user saw last (`HKCU\Software\SelfX\LastSeenVersion`) and shows the notice about half a minute after
  it started, once per update. There is none when nothing is stored for the user (a user who never used SelfX, or the
  first start of a version that knows the value), so a device updated from a version without this value shows no notice
  the first time. The uninstaller keeps the settings of the users, so the notice can also come after an uninstall and a
  new installation of another version. There is none when notifications are switched off (the version is remembered
  anyway). With the icon hidden (`TrayIcon` = `0`) nothing is remembered and the notice comes late, when the icon is shown
  again. The window is not opened. New text
  `Tray_Updated_Text` in all 24 language files. With a manual installation as administrator the icon starts at the next
  sign-in and shows the notice then. Not tried on a device: the update as SYSTEM with an open window (device test of the
  step), the roll-out of an update through Intune, the notice with several signed-in users and in other languages.
- Releases are built by the release workflow with `tools\SelfXRelease.Common.ps1`: the payload archive
  `SelfX-Service-<version>-payload.zip`, `SHA256SUMS.txt` and the release notes from this file.

### Documentation

- *Policies*, several organizations: why the editor shows one support address, and step by step one group policy per
  organizational unit or one Intune profile per dynamic device group (group tag). The help text of the Microsoft targets of the
  network measurements names the four targets.
- New page *Policies* (Active Directory central store, Intune import in steps with the limits of the preview, several
  organizations, the values); the configuration guide shows which settings a policy can set; the architecture names the policy
  key as the one exception to "configuration only in `Config`".
- README, installation, configuration, package wizard, monitoring, code signing certificate, architecture and user
  manual in English and German, with new screenshots.
- New section *Multiple organizations* in the configuration guide; new `CONTRIBUTING`.
- Tests check that every picture and every link between the documents is valid.
- The monitoring guide shows the detection output with all check types in the order of the script and says when
  `FailedApps` appears. The German configuration guide quotes the hint before disruptive actions as the window shows it.
- The installation guide says in a highlighted box how to install PowerShell 7 (7.6 LTS as MSI, machine-wide, default folder,
  rights unchanged, before SelfX, kept up to date) and explains which PowerShell runs the installation.
- Texts for people say *PowerShell 7* (the current version, MSI from Microsoft) instead of a version number: README,
  installation, the Intune guide of the wizard. The minimum version stands once, in the installation guide, chapter
  3.2, with its reason. It is unchanged: an older PowerShell 7 starts nothing as SYSTEM. The service now answers
  `ERROR Your PowerShell 7 is too old` in that case (no window compares this text; the reason code stays R25), and its log
  line names the found and the minimum version.

### Known limits

- Policies: tried with the automatic tests (test key below `HKCU`) on a development PC. Not yet tried on a device: a group policy of a domain, the Intune import of `SelfX.admx` (preview) and the rights of the key that Intune creates, the
  list *Blocked actions* through Intune, and the effect without a new installation in the window and the status icon. The
  follow-up (repairs of a blocked script, Ids without case, the note in the settings, the record of the debug mode, 4019 after the
  rate limit) is tried with the automatic tests only. A key with no value for a moment, while Windows writes the policy again,
  lifts every block for that moment. The second follow-up was tried on a development PC with the local group policy editor and
  values written to the key: the templates in the editor (number fields with the value of the package; a value below the minimum
  is set to the minimum by the editor), enabled, disabled and not configured for a text, a number and a choice (disabled and not
  configured write no value), the rights of the key, blocked actions also for administrators (`R35`), unknown Ids, the debug mode
  with the 72 hours and the empty, deleted and wrong record, event 4019 for a key that users can change, the design choice off in
  the window and the status icon, and the status icon without the device status. Not tried: Intune, a group policy of a domain and
  a terminal server.
- PowerShell 7 first: tried with the automatic tests and on a development PC as SYSTEM through a scheduled task and as an
  administrator (installation, update, uninstallation, log collection), each with a real restart from Windows PowerShell 5.1
  into PowerShell 7. Not yet tried: a device without PowerShell 7, a broken PowerShell 7 (the probe before the restart), the
  install command that starts `pwsh.exe` directly, Intune, Autopilot / ESP and Windows Server. Which PowerShell Intune uses
  for detection scripts was not seen on a device (Microsoft Learn names only the choice of 32 or 64 bit).
- The PowerShell 7 that Microsoft plans to ship with the next Windows version is an MSIX package; SelfX does not use it (state
  of December 2026).

- Update from a version before 3.1.0 that fails after the exchange: the files come back, but the installer does not register
  their service again; a service that is still registered for that program is started.
- Update with a way back: tried with the automatic tests; not yet tried on a device (update with an open window and status icon,
  a locked file, an update ended in the middle), not with Autopilot / ESP and not on Windows Server.
- Terminal server mode is a preview until it has been tested on a server.
- The taskbar button of the window shows the pink default icon, also with the accent *Blue*: Windows takes the icon of the
  program (relaunch icon) for the button, not the icon of the window. Title bar and Alt+Tab follow the accent.
- Rate limited events (4099): when the service ends hard (crash, power loss, end of a Windows shutdown before the
  service has stopped) and for entries limited in the last moments of a stop, the number left out can be missing.
  `SelfXService.log` keeps rejected requests with its own limit.
- Package wizard: turning the high contrast mode on or off while the wizard is open is taken over within about two
  seconds; a change from one high contrast theme to another needs the wizard to be opened again.
- Package wizard in Windows PowerShell 5.1: the title bar stays light in the dark mode (`SelfXNative.dll` needs PowerShell 7).
- The OU for ticket assignments is only as current as the last Group Policy run with contact to a domain controller.
- A value set by an assignment script stays in the registry when a device loses its group tag or category.
- The text for Copilot Chat does not replace names that the user types into the description (the notice not to write
  names stays). A version number with four parts up to 255 in a row (for example 4.18.2.1 or 1.2.3.4.5) looks like an
  IPv4 address and is replaced as a whole. The device status rows in this text are English, also when the window shows another language.
- An app counts as installed when its program or its data folder exists or it is running in the own session (Office:
  program registration; no query on the network). A Teams that is installed but was never started on the device is
  shown as not installed. Firefox from the Microsoft Store keeps its profiles below `%LOCALAPPDATA%\Packages`: when it does not
  run, the action reports "not installed" (it would have removed nothing there).
- Without the Intune service the event 4012 of the service keeps exit code 3. Exit code 3 of a System action means
  "nothing to do" (see [Monitoring](docs/Monitoring.md)).
- Not tried on a device: the changed texts in a language other than German and English (notice bar, form of address). The
  translations are machine-made and have not been checked by native speakers.
- Not tried on a device: the way "the app is missing" (*Not needed any more*, B3-1 to B3-4 of the device test) and the
  recognition of the apps that are installed (new Teams, Chrome, Firefox, OneDrive, restart of an app that does not run).
- Not tried on a device: the Windows name on Windows Server and on a domain-joined PC; the same address in the help
  window, the ticket and the device logs e-mail with and without an address of the device in the registry.
- Whether Windows lets the SelfX window come to the front after a click on the status icon depends on Windows
  (for example a click or a key somewhere else right after it, a full-screen app, an open menu). If it may not, the
  taskbar button of SelfX flashes. An open window is asked directly and answers within half a second.
- Not tried on a device with the installed package: the SelfX window coming to the front from the status icon, the
  frame around an open confirmation, the confirmation of a repair on the device status in a small window, and the
  confirmation with a screen reader.
- Not tried on a device with the installed package: the list of solutions, the ticket and Copilot Chat with Narrator
  (the test checks the list and the ticket dialog with a UI Automation client).
- Not tried on a device: the freed space of *Your device is running slow* with a large temporary folder, a file in
  use and in English.
- Not tried on a device: the ticket e-mail in the 22 languages other than German and English in a mail program, and the
  look of the indented blocks in a ticket system that shows the e-mail as Markdown.
- Not tried on a device: the question of *Fix all problems* (look at a small window with large text, the focus, screen reader).

### Origin

SelfX was created by Damien Van Robaeys; Wolfgang Baeck built SelfX Service on it
([wbaeck/SelfX](https://github.com/wbaeck/SelfX)). See the [README](README.md#upstream-and-credits).

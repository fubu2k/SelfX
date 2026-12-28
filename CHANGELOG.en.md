# Changelog

**English** | [Deutsch](CHANGELOG.md)

What changes from one version of SelfX Service to the next. The history of each file is in its header.

The version is the one line of `SelfX Service\Version.txt`. `Detection.ps1` must contain the same value, otherwise
Intune does not detect the update (the packaging checks this). A release gets the tag `v<version>`; the release
workflow checks that tag and `Version.txt` match.

## 3.2.1 (2026-12-28)

### Before you update

1. **Upload the new detection script.** Use `SelfX-Service-3.2.1.Detection.ps1` of the release (or of your build) together with the
   package.
2. **SIEM:** devices whose Secure Boot certificates are not renewed yet write event 4025 once after the update.
3. **Only for the new policy `Health_SecureBoot`:** use the administrative templates of this release (`SelfX-Service-3.2.1-admx.zip`). Without
   the policy keep the templates you have.
   - Group policy: replace the files in the central store. Existing policies stay valid.
   - Intune: it does not replace an imported template. Note the settings of your SelfX profiles, delete the profiles and the old template,
     import the new one and create the profiles again. Until then no SelfX policy of Intune applies, also no blocked action
     ([Policies](docs/Policies.md#intune-import-the-template)).

### Event log

- **New event 4024:** Windows could not install an update at least twice. The event names the KB number, the error code, the number of
  attempts and the update ID.
- **New event 4025:** the Secure Boot certificates of 2023 are not in place on the device. The event names the status and the error code.
- Both are warnings in the event log *SelfX* and come from the background check, so also without an open window. The service writes them only
  when something changes, and again after a start when its last check is more than 24 hours old
  ([Installation](docs/Installation.md#windows-event-log)).
- The device status and the window look as before.

### Policies

- **New:** `Health_SecureBoot` switches the check of the Secure Boot certificates off by group policy or Intune. The row then disappears from
  the device status, and the service does not write event 4025. Until now only `Health_Config.xml` of the package could do that. The policy comes
  before the file ([Policies](docs/Policies.md)).

### Not tried on a device

- The events with an update that really failed several times, and with Secure Boot certificates that are not renewed. Both were tested with
  simulated values.
- The new policy, set by a group policy or by Intune.

## 3.2.0 (2026-12-28)

### Before you update

1. **Upload the new detection script.** Use `SelfX-Service-3.2.0.Detection.ps1` of the release (or of your build) together with the
   package.
2. **Intune Remediations:** replace the detection script with the new `tools\Intune\Detect-SelfXHealth.ps1`. It knows the new row
   *Secure Boot certificates*.
3. **Log Analytics:** add the column `SecureBoot` to the table before you use the new `tools\Intune\SelfX-Inventory-DCR.json`
   ([Monitoring](docs/Monitoring.md)).
4. **Check your own texts:** 35 entries of the catalogue no longer have a row of their own, the window shows only their name. If your
   company changed the explanation or the confirmation of one of them in `Config\Texts`, move the text to the simple solution, for example
   from `D_Teams_Camera` to `Q_Teams`.

### Window

- **Changed:** the list of solutions is shorter: one row per solution. Until now 20 entries started the same Teams repair, and OneDrive
  and Intune had several entries for one repair as well. 35 entries now belong to the simple solution with the same script.
- The search finds the same problems as before. The solution then says **Also for:** and names the problem that fits, for example *The
  Teams camera is frozen or not visible*. *What does this solution do?* lists all of them.
- Every action Id stays valid, also in the policy `BlockedActions`. A catalogue of your company looks as before. The new
  optional element is `Part_Of` ([Configuration](docs/Configuration.md#actions-troubleshooting)).

### Solutions

- **New: "Did that help?"** After a solution that worked, SelfX asks whether the problem is gone. After *No* it names the next solution that
  fits, for example clearing the name cache (DNS) after a Teams repair. The user confirms it as always. Without a further solution the ticket is the next step.
  The answers stay in the window and are gone when it closes; only the log of the user on the device has a line
  ([User manual](docs/User-Manual.md)).
- New solution *Teams, Outlook or OneDrive keep asking you to sign in*. SelfX checks the sign-in of the work account in Windows. If it was not
  renewed for more than four hours, SelfX asks the user to lock and unlock the PC. If that does not help, a second start repairs the sign-in
  package of Windows. Files, password, PIN and passkeys stay unchanged
  ([Configuration](docs/Configuration.md#sign-in-prompts)).
- The solution runs with the rights of the user. It is shown only on devices that are joined to Microsoft Entra ID, also hybrid joined,
  and not on a terminal server.
- To block it, enter `D_Account_SignInPrompts` in the policy *Blocked actions*.

### Device status

- **Updates to install** now also shows when Windows could not install an open update several times: KB number, number of attempts, time of
  the last attempt and error code. The same details are in the system information and in the ticket. SelfX reads them from the local update
  history of Windows and changes nothing. The status stays *Pending*.
- **New:** the row *Secure Boot certificates* shows whether Windows has replaced the Secure Boot certificates of 2011, which expired between
  June and October 2026, with those of 2023. If not, or if the renewal failed, the row is *Pending* and the user tells the support.
  Devices whose certificates are not renewed yet therefore show a warning after the update. The check only reads and offers no repair.
  Switch it off with `<SecureBoot Enabled="false" />` in `Health_Config.xml`
  ([Configuration](docs/Configuration.md#secure-boot-certificates-secureboot)).
- Intune Remediations and the inventory file have the new type `SecureBoot`.

### Ticket

- **New: the ticket lists what was tried** since the window was opened: time, solution, result, the answer *No* and the run ID. The user
  sees the list in the ticket dialog and can switch it off ([Configuration](docs/Configuration.md)).

### Not tried on a device

- The shorter list in an installed SelfX, and the 22 machine-translated texts for *Also for*.
- The question, the next solution and the ticket with the list in the installed window, and the e-mail in classic and new Outlook.
- The new solution on a device that is joined to Microsoft Entra ID: the real token, the renewal by lock and unlock, and the
  repair of the sign-in package.
- The message about an update that failed several times, on a device where an update really did.
- The states *not started*, *in progress* and *failed* of the row *Secure Boot certificates* were tested with simulated values only.

## 3.1.6 (2026-12-26)

### Before you update

1. **Upload the new detection script.** Use `SelfX-Service-3.1.6.Detection.ps1` of the release (or of your build) together with the
   package.

The finding behind this version was found and fixed with Claude Security.

### Service

- A signed-in user can no longer stop the SelfX actions of a device by locking `pwsh.exe` or another file of PowerShell 7. The service now
  keeps these files open for reading while it runs, and Windows refuses such a lock. What stays: a file that was locked before the service
  started is free again only when that program closes it ([Architecture](docs/Architecture.md#known-limits-files-that-every-user-may-read)).
- **Changed:** an update of PowerShell 7 with its MSI stops the SelfX service for a moment and starts it again. Windows does not have to
  restart. A SelfX action that runs as SYSTEM at that moment ends. In the test on Windows 11 25H2 the service was back after about
  25 seconds. The window and the status icon stay open and use the old PowerShell 7 until they are opened again or the user signs in again.
- **Changed:** settings of PowerShell 7 for the whole device in `powershell.config.json` (for example `Set-ExecutionPolicy -Scope
  LocalMachine`) can be written only while the SelfX service is stopped. Group policies work as before
  ([Installation](docs/Installation.md#32-powershell-7-as-its-own-win32-app)).

### Not tried on a device

- The update of PowerShell 7 with a running SelfX service (7.6.10 to 7.6.11, MSI installed silently as SYSTEM) was tested on virtual
  machines with Windows 11 25H2 for ARM and Windows Server 2025 (x64), without an error and without a restart of Windows. Not tried: Windows 11
  on x64, the update through Intune or Microsoft Update, and the use of a window that stayed open during the update.

## 3.1.5 (2026-12-25)

### Before you update

1. **Upload the new detection script.** Use `SelfX-Service-3.1.5.Detection.ps1` of the release (or of your build) together with the
   package.
2. **Intune Remediations:** replace the detection script with the new `tools\Intune\Detect-SelfXHealth.ps1`.
3. **Inventory file for Log Analytics** (off by default): the file moved to
   `C:\Program Files\SelfXService.Inventory\SelfX.Inventory.json`. Change the file pattern of your data collection rule to this path, or
   use the new `tools\Intune\SelfX-Inventory-DCR.json`. Until then the rule collects no new lines.
4. **`Uninstall.ps1 -RemoveLogs`** ends with 1618 instead of 0 when a file in the data folder stays in use. The next run finishes it.

The security fixes in this version were found and fixed with Claude Security.

### Service

- A signed-in user can no longer keep the service waiting by holding a file or folder that every user may read (`pwsh.exe`, the folders
  above it, `App`, `Config`) with an oplock. The service opens them and reads their rights without waiting.
- The rights check of the folders above the installation and above PowerShell 7 also refuses an account that may delete such a folder or
  has full generic access.
- The daily clean-up of old files deletes a file only when nobody else has it open, and cancels a deletion that waits longer than
  2 seconds.
- A check name with control characters or line breaks is refused. *Check again* uses the last full status only when a full check
  ran in the last minute; before, the check of a single row counted too.
- **Changed:** the inventory file is in a folder below `Program Files`. Before, a standard user could create the folder in `ProgramData`
  on a device without SelfX and write lines that the collector took.

### Installation and uninstallation

- `Install.ps1` checks before it stops the service that no other program holds the program file of the installed version. If one does,
  it ends with 1618 and the installed version keeps running.
- The work folders of an update give users no right. They get their read rights only after the exchange and after the check of the files.
- The way back also starts the former service when its registration cannot be written; the next run finishes the way back.
- The shortcut is written in a private folder and then moved to its place.
- **Changed:** only SYSTEM and administrators can write to the event log *SelfX* or clear it. Before, every signed-in user could write
  events under the name of SelfX.
- `Uninstall.ps1` uses the delete tool of the private copy and has a time limit for the removal of the program folder. With `-RemoveLogs`
  it protects and empties the data folder also when a user holds a file in it.

### Window and status icon

- **Changed:** a window with administrator rights opens links, pages of the Settings app and the e-mail to the support only with the
  normal rights of the signed-in user. When that is not possible, they do not open.
- **Changed:** the status icon ends at once when it is started with administrator rights that the desktop does not have. An elevated
  window no longer starts it.
- A window or status icon with administrator rights loads PowerShell modules only from folders that only administrators can change.
- The report of the device management goes into a folder that only this user and administrators can open, and is made without `cmd.exe`.
- The support report is taken only from a folder and a file that belong to SYSTEM or administrators, and never through a link.
- System information: the user name and password in a proxy address are hidden whatever characters the password contains. The CSV export
  also makes a formula after a separator inside a value plain text.

### Device logs and logs

- The collector reads log files and crash reports with a time limit, crash reports only up to 64 KB and never through a link. A held or
  prepared file in `C:\Windows\Temp` no longer stops the report or receives it.
- The report of a user lists only the sessions of that user, compared by SID.
- The user gets the right to read the own report folder only when the report is complete.
- A log of the machine takes at most 10 MB per day; its last line says so.

### Package and Intune tools

- `IntuneWinAppUtil.exe` runs as a private copy whose signature is checked directly before the start. Files next to the original, such as
  a `.config` file, have no effect.
- The package wizard no longer moves its result into a folder that someone else created at the output place. It stops instead.
- `Detect-SelfXHealth.ps1` reads its interval only from the private copy of the configuration.

### Tests and known limits

- The changes have tests in the scripts of the repository. The CI installs, updates and removes SelfX on a Windows Server runner and now
  also checks the rights of the installed folders and of the event log there.
- **Not tried on a device:** a real standard user who holds files during an update or a health check, links and the e-mail from an elevated
  window, the Azure Monitor Agent with the new path of the inventory file.
- Still open: a user who holds `pwsh.exe` open without read sharing stops every System action, and a user who holds a file of `App` or
  `Config` open stops the update (1618). See
  [Architecture](docs/Architecture.md#known-limits-files-that-every-user-may-read).

## 3.1.4 (2026-12-20)

### Before you update

1. **Upload the new detection script.** Use `SelfX-Service-3.1.4.Detection.ps1` of the release (or of your build) together with the
   package. The detection of 3.1.3 does not know the fallback data folder and reads the file lists without a time limit.
2. **Intune Remediations:** replace the detection script with the new `tools\Intune\Detect-SelfXHealth.ps1`. It also finds a fallback
   data folder.
3. **Elevated windows:** user actions no longer run with administrator rights. With UAC off, with the built-in Administrator without
   Admin Approval Mode or as another administrator than the signed-in user, they do not start. Start SelfX without "Run as administrator".
4. **`Uninstall.ps1 -RemoveLogs`** now ends with 1 when it cannot protect the data folder, for example when the folder belongs to another
   account or when SelfX was uninstalled before without `-RemoveLogs`.

The security fixes in this version (the sections *Uninstallation* to *Device logs*) were found and fixed with Claude Security.

### Out-of-office reply

- New solution *Set up your out-of-office reply* (category Outlook): it opens the page for the automatic replies of the mailbox in the
  browser of the user. The user signs in there and switches the reply on; SelfX sees neither the sign-in nor the text. The confirmation
  also names *File* > *Automatic Replies* in classic Outlook. It runs as the user, without the service, and is also offered on a terminal
  server.
- The address is the new setting `Link_OutOfOffice` in `Tool_Config.xml`. It is **empty by default, so the solution is not shown** until
  you enter the https address of your page (Exchange Online or your own Exchange server). How to find it:
  [Configuration](docs/Configuration.md#out-of-office). The address is checked like the other link actions: https only, no user name, no
  spaces, at most 2000 characters; anything else hides the solution with a warning in the log.
- A policy cannot set the address. To block the solution, enter `D_Outlook_OutOfOffice` in the policy *Blocked actions*.
- **Changed for every link of SelfX** (support website, publisher, wiki, link actions, mail addresses of the help window): an address with
  an invisible, formatting or control character or a space of another kind (for example a no-break space, a zero-width space or a
  character that changes the reading direction) is refused, also in the host name. Such a link is not shown.
  Before, some of these characters stayed in the host name of the opened address.
- Firewall: outgoing TCP 443 from the devices to the mail server or Exchange Online (the browser opens the page).
- The search finds it with words such as *out-of-office message*, *automatic reply* and *vacation* in all 24 languages. Without an
  address no other solution fits one of these terms with all its words; a search with several words can still list solutions that fit
  some of them.
- The package wizard does not ask for link addresses (nor for the two that existed before); enter the address in `Tool_Config.xml` like
  the other `Link_` values.
- Tested with `Test-SupportLinks.ps1`, `Test-Policy.ps1`, `Test-Catalog.ps1`, `Test-GuidedStart.ps1`, `Test-LanguageFiles.ps1` and `Test-Disturb.ps1`.
  Not tried on a device: opening a real page of Exchange Online or of an own Exchange server, the solution on a terminal server.

### Keyboard layout

- New solution *The keyboard types wrong characters* (for example Y and Z swapped): SelfX sets the keyboard of the user back to the layout
  of the Windows display language. It runs as the user, without the service, and changes only the own profile; it is also offered on a
  terminal server.
- The target is the first layout of the entry of the language list that belongs to the display language, whatever keyboard it is
  (German (Switzerland) stays German (Switzerland), English with a German keyboard stays a German keyboard), else the default layout of
  the language from a fixed table. Layouts of other languages stay installed. When everything is already set, SelfX changes nothing.
- After the change the window makes the layout the active one of the session while it is in front, for a layout such as `0407:00000407`
  (language and keyboard with the same ID). When that does not work, the result says that the setting is changed and that Windows+Space
  switches the keyboard. A program that was already open may take the layout only after a switch to its window.
- The module International comes from the system folder only, and every command used must be the cmdlet of Windows; a module of the
  same name in a module folder of the user is not used.
- If the IT set the language settings (policy *Hide the select language group options*) or Windows refuses the change, SelfX changes
  nothing and says so. Without a display language or a layout that can be set (for example an input method editor), it changes nothing
  either. When a step fails, SelfX sets the settings from before again; when that fails too, the result is a failure and the user log
  says so.
- The search finds it with words such as *keyboard wrong*, *Y and Z swapped* and *keyboard layout* in all 24 languages. A search for a
  keyboard that does not work at all does not list it first.
- To block the action, enter `D_Device_KeyboardLayout` in the policy *Blocked actions*.
- Tested with `Test-KeyboardLayout.ps1` (new), `Test-NativeLoad.ps1`, `Test-GuidedRun.ps1`, `Test-GuidedStart.ps1` and `Test-Catalog.ps1`,
  with a simulated language list; the test of the module International only reads the language list in processes of its own. Not tried
  on a device: the change of the keyboard in a real session, a substitute layout (Dvorak), programs that were already open, a policy of
  the IT, a terminal server session.
- The window reads the language list entry by entry. Windows returns the list as one object; before, the window took that whole
  object as the first entry, so a first language without a layout could take the layout of the next language. The test of the module
  International also reads the list by entries and passes with more than one language.

### Uninstallation

- `Uninstall.ps1 -RemoveLogs` no longer deletes `%ProgramData%\SelfXService` itself to create it again in a second step. In between, a
  standard user could create the folder, hold it open and own it, and the run still ended with 0. Now the folder stays: it first gets its
  final owner and rights (only SYSTEM and the administrators), then everything in it is deleted. The result is the same as before: an
  empty folder that only SYSTEM and the administrators can open.
- **Changed behaviour:** when the folder cannot be protected (for example because it belongs to another account and is in use), it is not
  emptied, the output names it and the run ends with 1 (before: 0). An entry that stays in use in the protected folder is named, as before;
  the exit code does not change for it.
- Tested with `Test-Uninstall.ps1` (with a stand-in for the delete helper) and `Test-SafeDelete.ps1`. Not tried on a device: `-RemoveLogs`
  under Intune, by hand as an administrator, and with a user who creates the folder during the uninstallation. Tried in Windows Sandbox
  as SYSTEM: `-RemoveLogs` on an installed SelfX and without a usable .NET runtime.
- `-RemoveLogs` after an uninstallation without it: the delete helper is gone with the program folder, so the data folder is not touched.
  The output now says that the helper is missing and how to empty the folder (install again and uninstall with `-RemoveLogs`, or delete it
  as an administrator). Before, it spoke of a problem with the owner and the rights of the folder. The exit code stays 1.

### Detection

- A signed-in user can no longer decide the result of the detection (`Detection.ps1`). Every user may read `App\SelfX.Code.json` and
  `Config\SelfX.Config.json`, so a user could keep one of them open, lock it or hold an oplock on it. The detection then reported SelfX as
  not installed (Intune or Configuration Manager installed it again and again) or waited without end. Now it reads these two lists with a
  time limit of 10 seconds. A list that is still in use after 3 tries, or that is not read in time, is judged by its private copy in
  `System`, which users cannot open and which must then have the same size. The private copies and every other read error are handled as
  before.
- Changed behaviour: a list in `App` or `Config` that another program keeps in use, or whose read takes longer than 10 seconds, no longer
  means "not installed" when its private copy is in order and has the same size; the detection writes a line about it into its log. A
  run of the detection takes a little longer, because the two lists are read in a runspace of their own. The fix works only with the new
  detection script: upload `SelfX-Service-<version>.Detection.ps1` of the build together with the update.
- New checks in `Test-Detection.ps1`: a list kept open without read sharing, with a locked range and under an oplock that is never
  released; a private copy in use; a list that may not be read. Not tried on a device: a lock or an oplock of a standard user during a
  real run of the detection by Intune or Configuration Manager.

### Service and security

- The daily clean-up of old device log reports (`%ProgramData%\SelfXService\Reports`, reports older than 7 days) no longer runs on the
  thread of the background health check, and the service waits at most 60 seconds for each folder of a user. Before, a user who kept an
  own old report open so that its delete had to wait (an oplock that the program never releases) stopped that thread until the service
  restarted: no background health check, no check of the rights of the data folder and of the .NET runtime, no clean-up of logs and run
  files and no restart for a .NET update. A user who held the own report folder open without sharing ended the clean-up of all folders
  after it, every day while the folder was held.
- Now such a folder is left and the other folders are cleaned. While the clean-up of that folder still waits, later runs skip only this
  folder; when the program releases the report, the waiting clean-up finishes. When folders were left, `SelfXService.log` gets one line
  per run with their number. A report or folder that is in use without such a wait (for example open in a program that does not share
  it) is left until a later day as well.
- Changed: the clean-up opens the folders and reports through handles without following a link, like the other clean-ups of the service.
  A read-only report stays, as before.
- Tested with `Test-ServicePipe.ps1` (a report held with a read-handle oplock, a folder held without sharing, a read-only report) and
  `Test-SafeDelete.ps1`. Not tried on a device.

### Teams

- *Solve an issue with Teams* (`SelfX_Teams_ResetCache.ps1`) and the Teams restart (`SelfX_Teams_Reboot.ps1`) start the classic Teams
  again only from its own program: `Microsoft\Teams\current\Teams.exe` below Program Files or in the profile (`%LOCALAPPDATA%`). Before,
  they started again whatever program ran under the name Teams in the session, and every account that can start a program there can give
  its own program that name. Such a program is now closed but not started again (a warning in the user log); the new Teams is started
  through its app ID instead when it is installed.
- **Changed:** when the window runs elevated (for example an administrator who helps in the session of a user), the classic Teams of the
  profile is closed but not started again, because the account can change that file without elevation. A classic Teams below Program Files
  is still started again. The new Teams is not affected.
- Tested with `Test-OfficeHelper.ps1` and `Test-Scripts.ps1`. Not tried on a device: a real classic Teams, an elevated window in the
  session of another user.

### Further fixes from the security review

- **Update of the service registration:** `Install.ps1` no longer deletes the service `SelfXService` and creates it again when its path,
  account or type differs. It stops the service and changes it in place (`Win32_Service.Change`), removes `RequiredPrivileges` for the
  setting `Default`, and reads the registration back before the start. Before, a standard user who held a handle on the service kept the
  deleted service "marked for deletion", and the update and the way back failed with no service that could start. **Changed:** a change
  that fails now leaves the old service registered and usable; the log line says "changed in place" instead of "registered".
- **Rebuild of the search index:** the row *Search index* of the device status and `SelfX_Search_ResetIndex.ps1` measure only the
  `SearchIndexer.exe` that the service `WSearch` runs (process ID from the service control manager, session 0). Before, a user could start
  an own program named SearchIndexer and make SYSTEM rebuild the index. When the service process cannot be found, the value is *Unknown*.
- **Device logs report as SYSTEM:** when the report file cannot be created, the collector stops at that point. It no longer sets rights
  by name on a file or link in `C:\Windows\Temp` that a user may have placed there; the rights of a new report are set when it is created
  and again through the same handle.
- **Clean-up of old reports in the device log action:** an old report or report folder that a user keeps open no longer makes the action
  fail for every other user. Such an entry is skipped and counted; the collection goes on.
- Tested with `Test-InstallBinaries.ps1`, `Test-HealthStatus.ps1`, `Test-Scripts.ps1`, `Test-CollectorOutput.ps1` and
  `Test-DeviceLogs.ps1` (with stand-ins). Not tried on a device: an update with a user who holds a handle on the
  service, a real `Win32_Service.Change`.

### User actions never run elevated

- When an administrator starts SelfX with "Run as administrator", user actions (catalogue entries with `Context` = `User`, for example
  the browser and Teams actions) and the user part of *Free up space* now run with the normal, unelevated rights of the same user. Before, they ran with administrator rights. These scripts work on paths that
  unelevated programs of the same account can change (environment variables such as `TEMP` and `LOCALAPPDATA` in
  `HKCU\Environment`, links in the profile), so such a program could make an elevated run delete or start something it could not
  reach itself.
- The window uses the token of the desktop shell (Explorer) of the same user and session. **Changed behaviour:** when that is not
  possible, the user action does not start (result *not started*, a warning in the user log). This happens when SelfX runs elevated as
  another administrator than the signed-in user, when UAC is off or with the built-in Administrator without Admin Approval Mode, and
  when no desktop shell runs. Start SelfX without "Run as administrator" in these cases. A window that is not elevated starts user
  actions as before. System actions are not affected.
- Tested with `Test-UI.ps1` (static checks and a stand-in for the elevation check). Not tried on a device: an elevated window with a
  real user action, UAC off, the window of another administrator in the session of a user.

### Installation and uninstallation under the install lock

- A signed-in user can no longer keep `Install.ps1` or `Uninstall.ps1` waiting without end. Both hold the install lock while they run, so a
  run that waits blocks every later installation, update and uninstallation.
- The delete helper of `SelfXService.exe` (`/securedata:`, `/cleandata:`, `/removetree:`) ends itself after 5 minutes. Before, an own
  report in `Reports\<SID>` on which the user held an oplock that is never released kept it waiting for good. **Changed:** when that
  happens while the data folder is prepared, `Install.ps1` ends with 1618 (Intune tries again later) instead of waiting. A program that
  lets go of the file in time changes nothing.
- `Install.ps1 -ConfigOnly` and the update take the delete helper and its list from the private copy `System\App`, `Uninstall.ps1`
  reads `Tool_Config.xml` from `System\Config` first. Users cannot open these copies, so they cannot hold them.
- A folder `Reports\<SID>` that its user may only read and keeps open without sharing no longer stops every installation and update. It
  is kept and named, like a folder that a user may change.
- Tested with `Test-ExitCodes.ps1` (a stand-in for the helper) and `Test-SafeDelete.ps1` (a folder held without sharing; needs the built
  helper). Tried in Windows Sandbox as SYSTEM: an update while a standard user held an own report with a read-handle oplock (exit code 0,
  the report stayed). Not tried on a device: a real oplock of a user during an installation by Intune.

### Data folder that another account holds

- A standard user could create `%ProgramData%\SelfXService` before the installation and make every installation and the move from
  the old folders fail: by keeping the folder open, by giving it rules that shut SYSTEM out, or by filling it with a tree too deep to
  remove. Now `Install.ps1` leaves such a folder alone and creates its data folder as `%ProgramData%\SelfXService.<32 characters>` (a
  random name nobody can know in advance). It notes the name in `HKLM\SOFTWARE\SelfX\Service` (value `DataFolder`, only SYSTEM and
  administrators can change it).
- The service, the scripts, the detection (`Detection.ps1`), the device log action and the detection script of Intune Remediations
  (`tools\Intune\Detect-SelfXHealth.ps1`) all take the folder from that value, and only while the key is protected and the name has
  exactly this form. Otherwise they use `%ProgramData%\SelfXService` as before. A later update keeps using the folder it chose.
- **Changed behaviour:** on such a device the logs, the cache, the reports and the inventory file are in the other folder; the data
  collection rule `SelfX-Inventory-DCR.json` does not collect the inventory file there. Upload the new
  `SelfX-Service-<version>.Detection.ps1` and the new `Detect-SelfXHealth.ps1`. `Uninstall.ps1` leaves the folder as before (with
  `-RemoveLogs` empty and protected) and keeps the key with the value `DataFolder` only while the folder exists, so a new installation
  uses that folder again instead of leaving it behind.
- Tested with `Test-Detection.ps1` (the same block in all readers) and `Test-InstallBinaries.ps1` (publishing in a test key). Tried
  in Windows Sandbox as SYSTEM: an installation while a standard user held `%ProgramData%\SelfXService` (fallback folder, service, pipe
  and detection), an update and a new installation that use the same folder. Not tried on a device: the action scripts in the fallback
  folder.

### Device logs: Teams installer logs with a time limit

- The section of the Teams installer logs of the device log report (`Collect-DeviceLogs.ps1`, run as SYSTEM) searches `C:\Windows\Temp`
  and other folders where users can create or read files. A user who held such a file with an oplock that is never released kept the
  collection, and with it the single action slot of the service, waiting until the time limit of the action (30 minutes). Now this
  section runs on its own and is left out after 120 seconds, with one line in the report; the rest of the report is collected as before.
- Tested with `Test-UserView.ps1` (static checks). Not tried on a device: a real oplock during a collection.

### Status icon after the installation

- The installation no longer waits for the status icon. Install.ps1 starts the status icon in the sessions of the signed-in users.
  Until now the status icon and its PowerShell kept the output file or pipe of the calling script open (for example the log of an
  Intune or SCCM wrapper). A wrapper that waits for the end of that output then waited until the status icon was closed, and its log
  file stayed in use. The status icon now starts without the standard handles of the installer.
- Tested with `Test-InstallBinaries.ps1` and with an installation as SYSTEM in Windows Sandbox (wrapper with a file and with a pipe
  for the output). Not tried on a device: a real installation through Intune or SCCM.

### Known limits

- Two availability limits that every user can cause are documented and not closed yet: a user who holds `pwsh.exe` of PowerShell 7
  open without read sharing stops every System action, and a user who holds a file of `App` or `Config` open stops the update (1618)
  and can stop its way back. See [Architecture](docs/Architecture.md#known-limits-files-that-every-user-may-read).

## 3.1.3 (2026-12-09)

### Before you update

1. **First the .NET 10 runtime, then SelfX.** The programs no longer bring a .NET runtime. The devices need the .NET 10 runtime (x64), 10.0.16 or
   a newer 10.0 patch, machine-wide. Deploy it as its own Win32 app and as a dependency of SelfX ([Installation, 3.3](docs/Installation.md#33-net-10-runtime-as-its-own-win32-app)),
   and switch on Microsoft Update or WSUS for it. Without it the update changes nothing (exit code 1618) and the installed version keeps
   running. App Control and AppLocker with DLL rules must allow the Microsoft-signed files of the runtime.
2. **`Support_Teams` is gone.** SelfX opens no Teams chat any more. Remove the setting from your `Tool_Config.xml`. A value that is left
   there is ignored, with one warning in the user log at each start.
3. **Answer files of the package wizard:** delete the line `SupportTeams` when it has a value; the wizard stops at such a file. An empty
   line is skipped.
4. **Policy *Support in Teams*:** set it to *Not configured* before you replace the administrative templates (`SelfX.admx`,
   `SelfX.adml`). Otherwise the value stays in `HKLM\SOFTWARE\Policies\SelfX`. SelfX ignores it and names it in the log.
5. **Rules with the former path.** The program moves from `%ProgramFiles%\SelfX` to `%ProgramFiles%\SelfXService`, the data from
   `%ProgramData%\SelfX` to `%ProgramData%\SelfXService`. Change every rule that names the former path to the new one before you roll out
   this version: ASR exclusions, path rules in AppLocker and App Control, the published application on a terminal server, the data
   collection rule of the inventory and the detection script of Intune Remediations. A rule with the former path can block SelfX after the
   update. Users must pin a shortcut on the taskbar again. To go back to an older version, first uninstall this one with its own
   `Uninstall.ps1`.

### .NET runtime

- `SelfXService.exe` and `SelfX.exe` use the .NET 10 runtime of the device. A security update of .NET comes through Microsoft Update or WSUS and needs no new
  SelfX package. SelfX does not download or install the runtime. Only the native starter of .NET is still inside the programs; it is
  renewed with a new SelfX version.
- `Install.ps1` checks the runtime before it changes anything: version, default folder, rights (only SYSTEM, administrators and TrustedInstaller may
  change it), no link, and a start of the checked program with it. Missing or too old: exit code 1618. Unsafe, in another folder or not
  usable: exit code 1. `-ConfigOnly` makes the same check.
- `Detection.ps1` reports SelfX as not installed while the runtime is missing, so Intune installs it again together with its dependency.
- `Uninstall.ps1` also works without the runtime: the service, the registration and the program are removed, `%ProgramData%\SelfXService` stays with its rights
  (exit code 0). It never removes the runtime.
- The service names its runtime in `SelfXService.log`. When a newer 10.0 patch is installed, it restarts by itself as soon as nothing runs and nobody
  waits, at most once per version and day. A window that waits for its turn tries again by itself.
- Variables that influence a .NET program (`DOTNET_*`, `CORECLR_*`, `COMPlus_*`, `COREHOST_*`) reach neither the helper nor the scripts that the service starts.
- `SelfX.exe` shows no message box when the runtime is missing; it ends at once.
- The service checks the rights of the runtime it runs with at its start and every 5 minutes. While users may change it, it starts no action and no check
  as SYSTEM (reason code R43, event 4021). A folder above the runtime that users may delete counts as unsafe too.
- A machine variable `DOTNET_ROLL_FORWARD`, `DOTNET_ROLL_FORWARD_TO_PRERELEASE` or `DOTNET_ROLL_FORWARD_ON_NO_CANDIDATE_FX` with another value than
  `LatestPatch` stops `Install.ps1` with exit code 1, and the service does not restart itself for a new patch while it is set. A start on a runtime that
  the service does not accept writes event 4023.
- When the restart for a new patch changes nothing (an installation holds the lock), the service is free again at once and tries later. When the
  service does not start again after the restart, event 4022 is written. A lock file that a power loss left behind no longer blocks the restart.
- `Uninstall.ps1` takes the lock of `Install.ps1`: while an installation or a restart of the service runs, it changes nothing and ends with 1618. Without
  the runtime it removes a work folder of an interrupted update only when every entry in it is as the installation creates it; an entry in use ends
  the run with 1618.
- When `Install.ps1` stops for a missing runtime, the line also goes into `Install.log`, but only while `%ProgramData%\SelfXService` is protected.
- The documentation installs PowerShell 7 with `USE_MU=1`, so Microsoft Update or WSUS updates it too. Devices with `USE_MU=0` need a new installation
  for that.
- Tested with `Test-DotNetRuntime.ps1`, `Test-ServicePipe.ps1` and, on a Windows Server runner of the CI, with the real service and the real `Install.ps1` of this build (only the copy of 3.1.2 reads the desktop of the server by its real name): the update from 3.1.2, the way back, a
  newer patch (a copy of the runtime folder) and the uninstallation without the runtime. Not tried on a device: Windows 11 without .NET through Intune,
  Autopilot, a real .NET update through Microsoft Update or WSUS, App Control and AppLocker, ARM64. The CI job also checks a runtime that users may
  change (event 4021) and an uninstallation while the lock is held; not tried on a device: both of these, event 4022 and event 4023.

### Window

- The help window no longer opens a Teams chat. The repair actions for Teams stay as they are.
- New: the help window can open a support agent, an automatic assistant in Microsoft 365 Copilot (*Open agent*). The agent takes the
  request and passes it on to the admin group, and an admin contacts the user. This is set up in the agent. SelfX only opens it and
  sends no text and no device data.
- `Support_Agent` takes only the agent ID; SelfX builds the link itself. It is off by default. Without a valid ID there is no row. On a
  terminal server the agent is never offered.
- A click and a failed start are in the user log, without the agent ID and the link. When the agent cannot be opened, the row says so.
- Tested with `Test-SupportLinks.ps1`, `Test-UI.ps1` and `Test-LanguageFiles.ps1`. Not tried on a device: opening a real agent (browser
  and Copilot app), an agent that is not shared with the user, the row with Narrator and at 200 % text size, a terminal server.
- *System information*, row *Network drives*: the letters now include remembered drives that are not connected; they are
  marked *not connected* (not when SelfX runs as administrator). New setting
  `SystemInfo_Drive_Paths` (off by default): the row also shows the network path, also of drives that a group policy connected.
- New optional stage of the connection check, off by default (`Drives` in `Network_Test_Config.xml`): for each network drive SelfX tests
  whether its file server can be reached on TCP 445. It only opens and closes the connection: no sign-in, no NTLM, no SMB session, no
  access to a share or a file. The firewall must allow outgoing TCP 445 to the file servers.
- The stage never contacts WebDAV drives (`@` in the server name or the folder `DavWWWRoot`) and paths of the own domain (DFS). It
  shows a DFS path as *not checked*, not as a failure. It keeps the time limit of the whole run.
- Stored rows with server names are no longer shown after their setting was switched off.
- The ticket names these servers only as `<server 1>`, `<server 2>`. For drives of SSHFS-Win and paths with an `@` behind the server it
  shows only the letter. SSHFS-Win drives are never contacted. The text for Copilot Chat contains no network drives; a name of one
  of these servers in the description becomes `<server n>`, a network path becomes `<share>`, also with umlauts in the server name. An everyday word such as `mail` stays when a server has that name. On a terminal server the paths and the check are only for elevated
  administrators.
- `SelfXNative.dll` has one more call, `GetDriveRemoteName` (`WNetGetConnectionW`): it reads the state and the path of a
  drive letter from Windows. Built with `Build-SelfXBinaries.ps1` and tested with `Test-NativeLoad.ps1`, `Test-ServicePipe.ps1`,
  `Test-SafeDelete.ps1` and `Test-InstallBinaries.ps1`.
- Tested with `Test-NetworkMeasure.ps1`, `Test-HealthStatus.ps1`, `Test-CopilotPrompt.ps1`, `Test-GuidedRun.ps1`, `Test-NativeLoad.ps1` and
  `Test-LanguageFiles.ps1`. Not tried on a device: drives of a group policy, a real file server in a domain and through a VPN, a DFS
  path with the file server behind it on and off, the new stage with Narrator and at 200 % text size, a terminal server, a drive of SSHFS-Win. Also not tried:
  whether Windows itself uses the network when SelfX reads the list and the paths of the drives (connected, not connected, WebDAV with
  the service WebClient); a network capture is part of the manual tests.
- The placeholder of the search (with *Ctrl+F*) and the name of the button that clears the search were shown in English in 22 languages.
  They now come from the language file. Tested with `Test-LanguageFiles.ps1` and `Test-UI.ps1`.
- Changed behaviour: when the device status cannot be read (the service does not answer), the window shows only "The SelfX service is not
  running" and no longer the technical error text of .NET below it. The error text goes to the user log, for the status read every minute
  once per text. Tested with `Test-HealthStatus.ps1`; seen on a device before the change.
- *Your device is running slow* named more freed space than the drive gained. A file in `TEMP` that a running program holds open is deleted, but
  Windows frees its space only when the program closes it. Such a file is no longer counted. Tested with `Test-Scripts.ps1`; the cause was
  measured on a device (400 MB counted, nothing freed until the program closed the file).
- The time of the saved system information and the end of the pause after a rebuild of the search now always name the date. Before, Spanish,
  Italian, Portuguese, French and Turkish read wrongly, because their words fit either only a time or only a date. Times follow the
  regional format of Windows, as before. Tested with `Test-HealthStatus.ps1` and `Test-LanguageFiles.ps1`.

### Print queue

- New solution *The printer does not print or a print job is stuck*: SelfX stops the print service, deletes the waiting print jobs of the
  device and starts the service again. All waiting jobs are lost, also those of other users; the confirmation says so.
- A normal user cannot start it while another user is signed in (active or disconnected session). It does not exist on a terminal server.
- If the print service is disabled or missing, SelfX changes nothing and says *Not possible right now*. With another spool folder it
  only restarts the service. A service that does not stop is never ended by force.
- Only job files directly in the spool folder of Windows are deleted, by the new mode `/cleanspool` of `SelfXService.exe`: without a path
  argument, through handles and without following a link. The log has numbers and states only.
- A program that holds a job file can delay the deletion for at most 75 seconds. Then the print service starts again, and some jobs may be left.
- If the action is ended by its time limit, the window says that the print service may need a restart of the device, and offers another try.
- The search finds it with words such as *printer does not print*, *print job stuck* and *print queue*. In ten languages the common problem
  for the printer now says only *printer*, so it shows this solution and the update of the company settings.
- To block the action, enter `D_Device_PrinterQueue` in the policy *Blocked actions*.
- Tested with `Test-PrinterQueue.ps1` (new), `Test-SafeDelete.ps1`, `Test-ServicePipe.ps1`, `Test-GuidedRun.ps1` and `Test-GuidedStart.ps1`,
  with simulated services. Not tried on a device: real stuck print jobs, a disabled print service, a second signed-in user, a
  print service that does not stop.

### Pages of the Windows settings

- Six new solutions open a page of the Windows settings and say in two or three sentences what to do there: *The microphone does not
  work*, *The camera does not work in apps or the browser*, *A Bluetooth device does not connect*, *The scanner is missing or not found*,
  *A second monitor is not detected* and *Forgot your PIN, or fingerprint or face does not work*. SelfX changes nothing itself.
- New `Context` = `Settings` in `Issues_List.xml` with the element `Settings`: the name of a page of a fixed list in the code
  (`privacy-microphone`, `privacy-webcam`, `bluetooth`, `printers`, `display`, `signinoptions`). SelfX builds the address itself; the catalogue
  cannot name an address, a protocol, a parameter or a program. Any other value hides the action, with a warning in the user log.
  `Script`, `Link`, `TimeoutSeconds`, `OtherSessions`, `Disruptive`, `Post_Action` and `Environment` are not allowed there.
- The page opens for the signed-in user after the confirmation, without steps and without the service. The result says *Page opened*,
  never that the problem is solved. If the page cannot be opened, the row says so.
- A company can block pages of the Settings app (*Settings Page Visibility*). Windows then shows the start page; the result tells the user
  what to do when the page is missing (open Help and support). SelfX does not read this policy.
- The page of the device status stays *Check for updates* only. The camera in Teams and *No sound* keep their solutions; the search lists
  them first.
- Not offered on a terminal server. To block one of them, enter its Id in the policy *Blocked actions*.
- An older version of SelfX shows these solutions with a catalogue copied by hand, but *Start* does nothing there. A configuration package
  of the wizard is refused on a device whose installed code has a lower version number than the package (`MinCodeVersion`).
- Tested with `Test-Catalog.ps1`, `Test-GuidedRun.ps1`, `Test-GuidedStart.ps1`, `Test-Policy.ps1`, `Test-ServicePipe.ps1` and
  `Test-LanguageFiles.ps1`. Not tried on a device yet: the six pages on Windows 11 25H2 and 26H2, a page blocked by policy, keyboard,
  German and English. The texts of the other 22 languages are machine translations.

### Free up space

- Fixed: a program that held a file in `Windows\Temp` in a certain way (oplock) could keep *Free up space* waiting until its time limit of
  one hour. During that time no other System action could run. Such a file is now left
  alone, or it delays the deletion for at most 300 seconds.
- The deletion of old files has a time limit for each folder: after 240 seconds the rest is left for the next run. If the deletion itself
  waits for another program, it is ended after 300 seconds, and the next folder follows.
- Tested with `Test-SafeDelete.ps1` (held files and folders in a temporary folder) and `Test-Scripts.ps1`. Tried on a device: the delete
  helper alone, while a normal user holds a file in `Windows\Temp` open (it ends after a few seconds, the held file stays). Not tried on a
  device: the whole action with a held file in `Windows\Temp`.

### Own texts of the company

- An own text file of the company (`Texts\<culture>.xml`) may now have 512 KB instead of 256 KB, because two delivered language files come close
  to the former limit.

### Policies and package wizard

- New policy *No support agent* (`Support_Agent`): it can only switch the agent off. The agent ID comes only from the package. The policy
  *Support in Teams* is removed. Tested with `Test-Policy.ps1`. Not tried on a device: the changed templates in a group policy and in
  Intune.
- New policies *No network paths of the network drives* (`SystemInfo_Drive_Paths`) and *No check of the network drives*
  (`Network_Drives`): they can only switch the two functions off. Tested with `Test-Policy.ps1`; not tried on a device.
- Package wizard, page *Connection check*: two new switches, *Check network drives* and *Paths of network drives*, both off by default. An
  answer file without them keeps both off.
- Package wizard: the field *Support agent (agent ID)* replaces the Teams contact, only for Windows 11. Tested with
  `Test-SelfXPackageWizard.ps1` and `Test-SelfXWizardGui.ps1`.
- Changed behaviour: the release file with the administrative templates is now `SelfX-Service-<version>-admx.zip` (before `-policy.zip`).
  Its contents are the same. Tested with `Test-SelfXRelease.ps1`; the release workflow runs with the next release.
- The release notes are shorter: the table of the downloads comes right after what the device needs, then the steps *Before you update*,
  the topics of the version and a link to both changelogs for the details, and at the end the check of the files. Tested with
  `Test-SelfXRelease.ps1`; the release workflow runs with the next release.
- The window of the package wizard (`Start-SelfXPackageWizard.cmd`) no longer leaves an empty console window open next to it: the start
  file hands the window to PowerShell with a hidden console and ends at once. Tested with `Test-SelfXWizardGui.ps1`.

### Installation

- Windows Server 2022 and 2025 with Desktop Experience are recognised again. `Install.ps1` read the value `ServerGuiShell` below
  `ServerLevels`, but Windows writes `Server-Gui-Shell`, so the installation stopped on every server with "Server Core is not supported"
  (also 3.1.2). Both names count now. Server Core and the Minimal Server Interface are still refused. Tested on the Windows Server 2022 and
  2025 runners of GitHub; not tried on a terminal server of a company.
- SelfX has its own folders: the program is in `%ProgramFiles%\SelfXService` and the data (logs, reports, status cache, inventory) in
  `%ProgramData%\SelfXService`. Before, both were called `SelfX`. Service, pipe, event log, registry keys, policies and the folders in
  the profile of a user keep their names.
- The update moves an installation of 3.1.0 to 3.1.2 by itself. The former version keeps its files until the new one is complete. When a
  step fails, or the device loses power, its service, shortcuts, status icon and entry in Apps & features are registered again.
- At the end the update removes `App`, `Config` and `System` from `%ProgramFiles%\SelfX`, only with the file lists of SelfX; every
  other file there stays. From `%ProgramData%\SelfX` it removes `Reports`, `Cache` and `Inventory`, only while the folder has the rights
  that SelfX gave it. The former logs stay; `Uninstall.ps1 -RemoveLogs` removes them.
- Changed behaviour: rules that name the path need the new one (ASR exclusions, AppLocker or App Control path rules, the published
  application on a terminal server, the data collection rule of the inventory, the detection script of Intune Remediations). A
  shortcut that a user pinned to the taskbar must be pinned again.
- The status icon has a new GUID, because Windows binds the GUID to the path of the program. The choice of a user to hide or show it in the
  taskbar settings starts anew.
- A configuration package (`-ConfigOnly`) writes its log only into a data folder with the rights of SelfX. Otherwise it stops before it
  changes anything; install the full package first.
- `Uninstall.ps1` also removes a version in the former folders. When a file of it is in use, it ends with 1618 (try again).
- Fixed: after an uninstallation that ended with 1618 because a file was in use, every further uninstallation and every new installation
  ended with 1. `Uninstall.ps1` now deletes `App\SelfXService.exe` last, so the next run recognises the folder and can finish. A folder
  with other files is still refused. When a new installation fails on such a rest, no service is registered from it.
  Tried on a device with Windows 11, with a file held open by a normal user. Not tried: the new attempt through Intune.
- Tested with `Test-InstallBinaries.ps1`, `Test-Uninstall.ps1`, `Test-ExitCodes.ps1`, `Test-Detection.ps1` and `Test-TrayPin.ps1`, and on
  a device with Windows 11: the move from 3.1.2, a failed and an interrupted move, the status icon, the configuration package and the
  uninstallation. Not tried on a device: the move through Intune and Autopilot, from 3.1.0 and 3.1.1, and on a terminal server.

### Programs

- .NET 10.0.16 instead of 10.0.15 (security update of December 2026) in `SelfXService.exe` and `SelfX.exe`. The build needs a .NET SDK
  with this version, for example 10.0.405. The workflows of the repository now install exactly this SDK instead of using the one of the runner.

### Service and security

- The service now checks its data folder as strictly as the scripts: when an account other than SYSTEM and the administrators may change
  `%ProgramData%\SelfXService`, `Logs`, `Cache` or `Inventory`, it writes no log and no status there and starts no health check (event 4004).
  Before, only a link or a foreign owner counted. The installation never sets such a right. Rights to read do not matter.
  If you gave another account write access there, remove it before the update. Tested with `Test-ServicePipe.ps1`; not tried on a device.
- The service checks these rights at its start, every minute and before every action or check (before: at the start and once a day).
  A right given later stops the logs within a minute, and after the repair the service writes again without a restart. Tested with
  `Test-ServicePipe.ps1`; not tried on a device. On a device with the former check, a right given while the service ran was not noticed.
- In addition, every log line and every read of the saved status checks the data folder just before. A right given between two checks stops
  them at once, not up to a minute later (event 4004). On a device, a status read from memory and one line in `SelfXService.Requests.log`
  were still possible in that minute. Tested with `Test-ServicePipe.ps1`; not tried on a device after the change.

## 3.1.2 (2026-12-07)

This version fixes security findings in the service, the installation, the detection, the uninstallation, the reports and the
package wizard. They were found and fixed with Claude Security. The section *Service and security* describes the changes.

### Before you update

1. **Install the full package.** A configuration package (`-ConfigOnly`) stops without a change on an installation before 3.1.2.
2. **Upload the new detection script** together with the new `.intunewin`. The installation takes about twice the disk space.
3. **Adjust helpdesk rules** that compare the subject of an e-mail: the subject of the device logs e-mail starts with `[SelfX]`.
   The session report of a terminal server has the subject of a ticket (`[<Ticket_Tag> Session logs] <server>`) while the ticket is
   on, otherwise it starts with `[SelfX]` too. The subject of a ticket can name the group tag or the OU.
4. **Change an existing data collection rule by hand** when you use the sample `SelfX-Inventory-DCR.json`.
5. **Start with a pilot group.** The points marked *Not tried on a device* below were only covered by the automatic tests.

### Documentation

- The README and the user manual now have a section on accessibility: contrast mode, text size, scaling, keyboard use,
  screen reader names and status shown without colour. It lists what is checked on a device and what is not yet tested.

### Service and security

- The log line of a device status row in the machine log (`%ProgramData%\SelfX\Logs`) names the drive or service in brackets,
  for example `Disk (C:): OK - ...`. Before, a drive letter was followed by the colon of the line (`Disk C:: ...`). Only the log text
  changed; the detail, the status cache, the inventory and the detection script of Intune Remediations stay the same. Tested with
  `Test-HealthStatus.ps1`; not looked at in the log of an installed device.
- Policies: `Tool_Color`, `Brand_TitleBar_Color`, `Brand_Run_Button_Color` and `Brand_Info_Button_Color` are listed as settings
  that a policy never sets; the check in `Test-Policy.ps1` covers them. `TerminalServer_Tray` is not a policy value, and the
  policy help and the policy documentation say so. Only the documentation and the list of names changed, not the behaviour.
- The data folder `%ProgramData%\SelfX` is prepared in one step by the delete helper of the package (`SelfXService.exe /securedata:`),
  on one handle of the folder that does not follow a link, so no link can be swapped in between. A missing folder is created with its
  final owner (Administrators) and rights (SYSTEM and administrators full control, not inherited). An existing folder is kept only when
  it is a real folder that SYSTEM, the administrators or TrustedInstaller own and that no other account may change; then owner and
  rights are set first and the content is cleaned after that (links and entries of other owners are deleted, `Logs\Users` stays).
  Before, the folder was cleaned while users could still write to it, so a folder that a user created there (for example `Reports`)
  could survive the installation and SYSTEM later worked in it.
- Changed behaviour: a data folder that is a link or a file, that another account owns (also the own account of an administrator, for
  example after taking ownership) or that another account may change is deleted with its content (logs, reports, cache, inventory) and
  created new. When such a folder is in use by another program, the installation stops with an error.
- SYSTEM uses `ProgramData\SelfX`, `Logs`, `Reports` and the report folder of a user only when it is a real folder that SYSTEM, the
  administrators or the own account own and that no other account may change. Otherwise the logs of SYSTEM and of elevated
  administrators (`SelfXLog.ps1`) write nothing, the detection (`Detection.ps1`) writes no log line, and the device logs report ends
  with an error. The cleaning of old reports leaves such a folder of another user alone. Not tried on a device: installation and update
  over a data folder of another owner or over a folder in use, and the checks of `Test-InstallBinaries.ps1` that need administrator
  rights (the tests without administrator rights passed).
- `Uninstall.ps1 -RemoveLogs` deletes `%ProgramData%\SelfX` with the delete helper of the service, before the install folder is
  removed, and no longer by path at the end. A user can create that folder (for example again before the next try after exit code
  1618) and could swap a folder in it for a junction while it was deleted. Without the helper (install folder already gone) the
  folder stays. `Uninstall.log` then ends before the folder is deleted.
- The service reads and starts only a private copy of the installation, `%ProgramFiles%\SelfX\System\App` and `System\Config`,
  which only SYSTEM and administrators can open. Before, every user could read the files that the service checks and starts, so a
  user could open one of them in a way that nobody else could read it (or lock a part of it), and then no SYSTEM action started for
  any user. `Install.ps1` writes the copy with its final rights from the first moment and checks it with the same lists as `App` and
  `Config`; the service checks before every start that no other account can open anything in it (event 4005 otherwise).
- Changed behaviour: the installation takes about twice the disk space (each file is there twice). The window, the status icon and
  the users keep using `App` and `Config`. A configuration package (`-ConfigOnly`) also exchanges `System\Config`; on an
  installation without `System` (before 3.1.2) it stops without a change: install the full package first. Detection reports SelfX
  as not installed when the private copy is missing or holds another version, so Intune installs the full package again.
  `Uninstall.ps1` also removes the new work folders `SelfX.SystemConfigStage` and `SelfX.SystemConfigOld`.
- Tried on a device with the private copy (short test of 3.1.2): installation, update from 3.1.1, `-ConfigOnly` and uninstallation.
  Not tried on a device: Autopilot, and a lock of a second signed-in user on a file of `App` or `Config` while an action starts (the
  tests without administrator rights passed, the lock test with the account of the test).
- A repair with `When="NotOK"` starts for a normal user only while the row that shows the problem was itself checked in the last 60
  minutes (its own time in the status cache). Before, the write time of the whole status cache decided: a check of a single other row
  gives the file a new time but keeps the old rows, so a row that was not OK hours ago could still unlock its repair.
- Changed behaviour: a not-OK row that is older than 60 minutes no longer unlocks its repair, also when the status cache itself is new;
  a row without a readable time counts as old. The window then says that the repair is not needed now and to run the check again; a
  new check of the row offers the repair again while the problem is still there. Elevated administrators are not restricted. Not tried
  on a device: a repair after a check of a single other row on a device that runs on battery.
- Device logs report of a normal user: the section `Win32Apps state of the analyzed apps` shows only the keys of the device and of the
  requesting user. The Intune Management Extension names the keys of a user by the Entra object ID of that user, not by the SID, so
  the keys of other users (with their object IDs, app states and error codes) were part of the report before. The own object ID is
  computed on the device from the own Entra SID (`S-1-12-1-...`), without a lookup; a key of any other form is left out, and the count
  of the keys names only the own and the device keys.
- Changed behaviour: for a local or domain account (also on a hybrid joined device) the object ID is not known on the device, so the
  report of that user shows in this section only the device keys and keys named by the own SID. Administrators still get every key.
  Not tried on a device: a shared device with several Entra users and a hybrid joined device (the tests use made-up keys).
- The window and the status icon send `PING`, `STATUS` and `HEALTH` only when the pipe server is confirmed as the running
  `SelfXService`, as actions already did. Before, these requests were still sent when the check could not run (`SelfXNative.dll` not
  loaded, the service cannot be queried): a local user who created the pipe name while the service was stopped could show another
  user a false device status with text of their own.
- Changed behaviour: when the check cannot run, SelfX shows the service as not available and shows no device status (before, the
  status was read and only actions were blocked). Not tried on a device: a window or status icon without `SelfXNative.dll`.
- The pipe name `SelfX.Service` can no longer be blocked by another user. Windows does not protect pipe names, so any user could
  create a pipe under it while the service was stopped (update, restart, crash); the service then accepted no connections at all,
  for every user, until that pipe was gone. Now the service listens on a fallback name instead (`SelfX.Service.` and 32 random
  hexadecimal characters, created with the same rights and never joining a pipe of another process) and publishes it in the new key
  `HKLM\SOFTWARE\SelfX\Service` (value `PipeName`). `Install.ps1` creates the key with the rights of the trust anchor (owner
  Administrators, SYSTEM and administrators full control, users read); `Uninstall.ps1` removes it. The service writes only into this
  key and only while it is protected; the window and the status icon read it only then and accept only the exact form of a fallback
  name. On a published name the window and the status icon send a request only when the pipe server is confirmed as the running service,
  also for the status; when that fails before anything was sent, they try the fixed name once. No request, file or environment
  variable can choose the name.
- The service now also creates every further instance of its pipe while one of its own instances still exists, so the name is never
  free between two connections.
- When the service stops, it ends its wait for a connection with a connection that allows only the anonymous token (impersonation
  level `Anonymous`) and only to its own current name. Before, that connection allowed full impersonation, so a pipe of another
  process under the name could have acted with the account of the service.
- Changed behaviour: when the fixed name is held, event 4001 says that the service accepts connections on a fallback name (before: no
  connections until the name is free). New event 4020 (warning): the key `HKLM\SOFTWARE\SelfX\Service` is not protected or cannot be
  written; the name is not published. Windows and status icons that were already running before the update use the fixed name until
  they are restarted (sign out and in, or restart the device); while another process holds the fixed name they cannot reach the
  service. When the service is stopped and has published a fallback name, a window waits up to twice the connection time before it
  reports that the service is not available.
- Not tried on a device: a second signed-in user who holds the pipe name during an update, the publication in `HKLM` under the Service
  Control Manager, and the window and the status icon on a fallback name (the tests use a test pipe and a test key below `HKCU`).
- The service writes two logs in `%ProgramData%\SelfX\Logs`. `SelfXService.log` is the audit trail: lines of the service, the start
  and end line of every action as SYSTEM (with the SID of the caller and the run ID) and the problems of the checks before a start.
  The new `SelfXService.Requests.log` takes everything a request can cause: every refusal, also *busy* (R19), request errors (R31),
  connection and listener errors, the status checks of the window (`HEALTH`), the trace of the debug mode and the whole output of every
  action. Before, a *busy* refusal, a request error and a connection error were written without a limit, so one user whose own action
  held the run slot could fill and rotate `SelfXService.log` in minutes and push the start and end lines of the own actions out of it.
- All lines of requests share the limit of 20 lines a minute; the rest is counted in one summary line. A problem of the checks before
  a start (reason codes R21 to R30, R32 and R42) is written to the audit log at most once per reason code and hour, whoever caused it (an
  action, a status check of the window, the background check) and whatever its text; every further line of that code in the hour
  goes to the request log. Before, every try wrote its line to `SelfXService.log`.
- New reason code R40: an installed file that the check before a start must read is in use by another program (every user who may
  read the file can open it so that nobody else can read it). One line of fixed text without the file name goes to the request log
  (limited, no event of its own; events 4005 and 4007 of the check are written as before). Before, such a file was "not readable" and
  its line (R30, R29 in trust mode Signature) went to the audit log on every try. The start is refused as before (with
  `Service_FileCheck` = `Audit` a listed file is started anyway, as before). While a user holds a file, no action as SYSTEM and no
  status check starts; that was the same before.
- New limit: one caller SID can start at most 20 actions as SYSTEM (`RUN` and *Try again* of an app together) in a sliding hour. A
  further request gets *busy* (reason code R39, event 4002). A caller whose SID cannot be read gets nothing but `PING` and `STATUS`
  (R36, see below); no limit per user falls back to the user name.
- Both hourly limits are kept over a restart of the service or of the device: the service writes the start times per caller SID and
  the time of each check problem line in the audit log to `%ProgramData%\SelfX\Cache\AuditLimits.json` (SYSTEM and administrators
  only; SIDs, reason codes and times, nothing else) and reads it once when it starts. A record that cannot be read or is not in the
  form that the service writes is not used: both limits start empty, and one line of the audit log says so.
- The arithmetic: an action adds about 1 KB to the audit log (about 1.5 KB with output outside ASCII), at most 20 per hour and user,
  so about 20 KB an hour (30 KB). The check problems add at most 12 lines an hour for all users together, about 7.5 KB (about 22 KB
  with text outside ASCII); status checks, refusals and errors add nothing. That is at most about 28 KB an hour or 670 KB a day.
  Both logs rotate at 5 MB and keep three older files (`.old`, `.2.old`, `.3.old`), at most 40 MB on the disk. A line of the audit log
  is pushed out only after at least 15 MB of later lines: one user who sends requests nonstop needs about 23 days for that (about
  12 days with text outside ASCII). A restart of the device adds about 1 KB of start and stop lines of the service and takes about a
  minute: a user who also restarts the device without a pause needs about 7 days (about 6 days). `Log_Retention_Days` (default 90)
  deletes older files as before.
- *Send logs to support* reads both logs and all their older files. The own actions of a user are still assigned only by the SID; the
  whole output of an own action comes from the request log. The administrator report always holds `SelfXService.Requests.log` and the
  older files of both logs.
- Changed behaviour: the end line of an action in `SelfXService.log` keeps at most 8 lines and 256 characters of the output, then the
  line `[output shortened; the whole output of run <run id> is in SelfXService.Requests.log]`. Refusals, the lines of `HEALTH` and the
  trace are no longer in `SelfXService.log`. A refused invalid name (R11) shows 64 characters of the request and its length (before up
  to 600 characters). *Busy*, request, connection and listener errors are left out above 20 lines a minute (still counted). An elevated
  administrator is limited to 20 actions per hour too. The debug mode no longer makes the log larger (16 MB per file before); the older
  files `.2.old` and `.3.old` now stay until `Log_Retention_Days` instead of 14 days after the debug mode. The text of the events 4002
  and 4008 names `SelfXService.Requests.log`. Answers that the window compares, event IDs and the meaning of the reason codes did not
  change.
- Changed behaviour: a user who started 20 actions as SYSTEM in the last hour gets *busy* (R39) until the oldest start is one hour old,
  also after a restart of the service or of the device; before, there was no such limit. A check problem of the same reason code is in `SelfXService.log`
  only once an hour (also for actions and after a restart); its further lines are in `SelfXService.Requests.log`, where at most 20
  lines a minute are kept. A file in use by another program is logged as R40 instead of R30 or R29, in `SelfXService.Requests.log`
  only. The service writes the new file `Cache\AuditLimits.json`.
- Not tried on a device: a flood of requests against the installed service, the hourly limit with the window of a normal user (the
  window shows *busy* and tries again as with R18 and R19), the hourly limit over a real restart of the device, a caller whose token
  gives no SID, an installed file held open by another program (R40), and *Send logs to support* with both logs after a rotation. The
  tests of `Test-ServicePipe.ps1`, `Test-OwnRuns.ps1`, `Test-DeviceLogs.ps1` and `Test-HealthStatus.ps1` passed.
- One user can no longer keep the service to themselves by starting the next long action (for example the quick scan) right after the
  last one. System actions, app retries and checks of the device status now wait in one queue, in the order in which they asked: one
  place per user, at most 16 users. When the running action or check ends, the first one in the queue has 20 seconds to start; every
  other request gets *busy* then (log code `R37`) and joins the queue at the end. The user who just had a turn comes after everyone who
  waits. A place in the queue ends when its user does not ask again within 20 seconds. The background check joins the queue after it
  found the service busy three times in a row; it no longer waits for a low processor load when it is its turn or after it was postponed
  five times in a row because of the load.
- A repair still starts while a check of the device status runs, as before, when nobody waits for a System action. Only while another
  user waits for a System action before it, it waits for its turn (log code `R38`), so the free place goes to the user who waits and not
  to the one who asks again fastest. Users who wait for a check do not hold a repair back.
- The log line of a System action or app retry that is refused because another action runs (log code `R19`) now counts towards the
  limit of 20 refused requests per minute, like every other refusal; the rest is counted in one line. Before, it was written every time,
  so a window that asks again every 5 seconds could fill `SelfXService.log`.
- Changed behaviour: the window and the status icon wait for their turn. While a System action, an app retry or a check of the device
  status waits, the window says "Something else is running on this device right now. Your request waits for its turn and then starts by
  itself. Please keep this window open." and the status icon says "Something else is running on this device right now. Your request
  waits for its turn and then starts by itself." (both in all 24 languages). Both ask the service again every 5 seconds, for at most 130
  minutes; *busy* is shown only after that. *Fix all problems* waits as well instead of stopping. A check may also have to wait for
  actions of other users, so the window cannot start a repair and the status shown is not refreshed while it waits.
- A request to the service from a program whose user cannot be identified (pipe client at the impersonation level `Anonymous`) gets
  nothing but `PING` and `STATUS`; every other request is refused (log code `R36`, event 4002). Before, such a caller was counted by a
  name instead of a SID. The window and the status icon are identified as before.
- Not tried on a device: two signed-in users at the same time (fast user switching or a terminal server) where one starts long actions
  one after the other and the other waits; the waiting text in the window and the status icon; the background check under a high
  processor load.
- Another program can no longer take over the pipe of the service while the service runs. Before, the service closed its only
  waiting pipe instance and paused for one second when a program connected and closed again at once, and it closed a refused
  connection before it created the next instance. In that moment any program of a signed-in user could create a pipe of its own
  under the name `SelfX.Service`, and the service stayed unreachable for every user, without event 4001. Now the service always
  holds a pipe instance of its own: the next one exists before a connection is handled, refused or closed, and an instance whose
  program closed before the service accepted it waits again at once, without a pause. Changed behaviour: such a connection gets the
  log line `A connection was closed by its client before the service accepted it; the pipe waits again.` (rate limited together
  with the rejected requests, no event) instead of a `Listener error` line. A program that connects and closes in a loop no longer
  keeps the window and the status icon away from the service. Event 4001 still means that the name was taken before the service
  could create its first instance. Not tried on a device (the automatic tests ran).
- A repair of the device status as SYSTEM no longer starts while its check is switched off. Before, a user could start the repair
  of the check IME, Defender or BitLocker through the service although the policy (`Health_IME`, `Health_Defender`,
  `Health_BitLocker` = 0) or `Enabled="false"` in `Health_Config.xml` had switched that check off and the window showed no repair.
  The service now uses the same rule as the window: the policy first, then the file. Changed behaviour: a value of these three
  policies that is set but not valid, or a policy key that cannot be read, switches the check off for the service (fail closed); a
  script that the catalogue also lists as a System action is not affected.
- The detection (`Detection.ps1`) writes its log line only while the install folder exists. It opens the log file first, then checks
  `ProgramData\SelfX` and `Logs` again and reads the owner of the open file before it writes. Before, a folder swapped between the
  check and the write was not seen. Changed behaviour: before the first installation and after an uninstallation the detection
  writes no log.
- `Uninstall.ps1` writes `Uninstall.log` only when `ProgramData\SelfX` and `Logs` are real folders that only SYSTEM and the
  administrators can change. With `-RemoveLogs` the data folder is deleted also on a run that ends with 1618; before the retry a
  standard user could create `Logs` and turn it into a link that the transcript of SYSTEM followed. Changed behaviour: such a run
  writes no `Uninstall.log`.
- *Send logs to support* reads the logs of a user from `Logs\Users\<SID>` only when that user owns the folder (the same rule as the
  writer), and checks the owner of each log file at the open file before it reads it. Before, another local user could create the
  folder of a SID first and place files of their choice in the report of that user.
- Package wizard: the work folder of a build is created with rights for the own account, SYSTEM and the administrators only. The
  work folder, the earlier output folder and the temporary payload are deleted without following a link, and only when no other
  account can change them. Before, Windows PowerShell 5.1 followed a junction that another user of the build machine had planted in
  the output folder and deleted files outside it. Changed behaviour: an output folder of an earlier version that other accounts can
  change is not deleted; it is renamed to `.selfx-old-<id>` next to the output folder and a warning names it, to be checked and
  deleted by hand. A new output folder can only be opened by the own account, SYSTEM and the administrators.
- Not tried on a device: the detection and the uninstallation under Intune, a retry of the uninstallation after 1618 with a planted
  folder, a report on a device with two users, and the wizard on a shared build machine (the automatic tests ran, in Windows
  PowerShell 5.1 and PowerShell 7).
- A blocked action (`BlockedActions` of the policy) stays blocked while group policy writes the list again. Group policy deletes the
  values of the list and writes them again each time it applies the policy, also with `gpupdate /force` without a change; a request
  in that moment found no block, and the service ran the blocked action as SYSTEM. Now the service takes a reading of the list as
  final only when the list was last written at least 60 seconds before, and a missing list or policy key only when it found it
  missing for 60 seconds without a break. Until then every Id that the service read in the list before stays blocked, also while the
  list is empty, only partly written, missing or cannot be read. Such a request is refused for every user with the reason code `R41`
  in `SelfXService.Requests.log`.
- Changed behaviour: an Id that an administrator removes from `BlockedActions` is allowed once the list has not been written for
  60 seconds, or about a minute and a half at most after the whole list or policy key was removed (before: at once); while group
  policy keeps writing the list, or while the key cannot be read, it stays blocked. When the
  clock of the device is set back, the time of the last write lies in the future and the Ids stay blocked until the clock passes it
  by 60 seconds. An unprotected policy key (event 4019) still lifts every block at once. Not tried on a device: a block during
  `gpupdate /force` with a real group policy; the tests build the states of the list in a test key.

- A report that a user holds open in a program (or a folder of theirs in `ProgramData\SelfX\Reports`) no longer stops the
  installation and every update. Before, the clean-up of the data folder asked for the right to delete every entry, also an entry it
  keeps, and a file held open without share-delete ended the installation with exit code 1. Now an entry of SYSTEM or the
  administrators is checked without that right; an entry to remove that is in use in a folder that its user may change anyway is
  kept and named in the log of the installation (`SELFX-SAFEDELETE-INUSE`), the rest is removed. Elsewhere an entry in use is still an
  error. Not changed: a `ProgramData\SelfX` that a standard user created before the first installation and holds open still stops the
  installation (delete it as an administrator, or sign out that user).
- *Send logs to support* and the ticket use the folder in *Downloads* only when *Downloads* lies inside the profile of the user, with
  no link between the profile and it, and only while no other account has a right on the folder. A new folder is created with rights
  for the user, SYSTEM and the administrators only. Before, a *Downloads* folder moved to another drive (for example `D:\Downloads`)
  passed the checks, and the reports there took the rights of that drive, which often let other users read them. Changed behaviour:
  such a *Downloads* folder is not used; SelfX takes `%LOCALAPPDATA%\SelfX\Reports` (with the same checks). Files that an earlier
  version wrote there stay as they are; delete them by hand when other accounts can read the folder.
- `Uninstall.ps1 -RemoveLogs` leaves an empty `%ProgramData%\SelfX` that only SYSTEM and the administrators can open. Before, a
  standard user could create the folder after the uninstallation and write an inventory file that a data collection rule took in.
  The sample rule `SelfX-Inventory-DCR.json` now drops rows of another schema and sets a time in the future to the time of ingestion;
  `docs/Monitoring.md` says to associate the rule only with devices that have SelfX installed. Rows of a device where SelfX was never
  installed still cannot be trusted. Change the transformation of an existing rule by hand.
- The log of SelfX parts that run as SYSTEM or as an administrator (`%ProgramData%\SelfX\Logs`) checks every line on the open file:
  the data folder and `Logs` are checked before and after the file is opened (no link, owner SYSTEM or the administrators, no other
  account may change them), and the owner and rights of the open file itself. When a check fails, the line is not written. Before,
  the folders were checked once at the start by their path.
- SYSTEM actions start only with a PowerShell 7 signed by Microsoft. Before every start the service now checks the signature of
  `pwsh.exe` the same way `Install.ps1` does: a valid signature, one of the two Microsoft root certificates and the signer Microsoft
  Corporation. The file stays locked against changes until the script ends. Otherwise nothing starts: the answer is
  `ERROR PowerShell 7 is not trusted`, the reason code R42, event 4003. This check works offline, so it does not check whether a
  certificate was revoked. Event 4003 is also written when `pwsh.exe` cannot be opened for the check, for example because another
  program holds it. Before, a `pwsh.exe` held this way was reported as too old (R25), without an event.
- A SYSTEM action that the stop of the service ends now gives event 4012 with the result `ServiceStopped` and no exit code.
  Before, it showed the exit code 1 that Windows sets when it ends the process.
- `Install.ps1` runs only once at a time. A second run, for example Intune and a run by hand, changes nothing while the first run is
  still going and ends with exit code 1618, so Intune tries again later. The lock is the file `<install folder>.InstallLock` next to
  the install folder. It goes away when the run ends.
- The service holds the job object of a run in a handle type that Windows closes exactly once. No behaviour changes.
- Tried on a device (short test of 3.1.2): a stop of the service during an action (event 4012), and a second `Install.ps1` started
  by hand while one runs (1618). Not tried on a device: a PowerShell 7 update while the service runs, and two runs of `Install.ps1` at
  the same time under Intune (the automatic tests ran).
- The device logs report reads the own user logs through the same check as the session report: only below the own log
  folders, no folder and no link, and at the open file a plain file owned by the user. Before, only the owner was checked at
  the open file.
- The session report works only in PowerShell 7, like the window. The branches for Windows PowerShell 5.1 were removed.
- With the ticket on, the e-mail of the session report on a terminal server goes the way of a ticket: to the ticket address of
  the device with its Cc, with the subject of a ticket (`[<Ticket_Tag> Session logs] <server>`) and the fixed fields of a ticket
  above the text. With the ticket off, it goes to `Support_Mail` as before; its subject now starts with `[SelfX]`, so the
  e-mail can be recognized and filtered. New text `SessionReport_Ticket_Kind` in all 24 languages.
- The subject of the device logs e-mail now starts with `[SelfX]` too (for example `[SelfX] Device logs from PC-0815`). A
  helpdesk rule that matched the old subject must be adjusted.
- The texts of the session report were proofread in all 24 languages. German: "Mit dem klassischen Outlook wird der Bericht
  gleich angehängt" (also in the texts of the device logs and the ticket).
- Not tried on a device: the e-mail of the session report with the ticket on and ticket routing on a terminal server (the
  automatic tests ran).
- Tried on a device (short test of 3.1.2): an update while the user holds the own device report open. Not tried on a device: a moved
  *Downloads* folder on a second drive, `-RemoveLogs` under
  Intune and the new transformation in a Log Analytics workspace (the automatic tests ran).

### For users

- In Arabic, Persian and Urdu, titles with a Latin part in brackets are shown in the right order in the cards of the device status and
  in the list of solutions, for example a drive (`(C:)`) or a program name (`(chkdsk)`). Before, the colon or a bracket could appear on
  the wrong side. Screen readers, logs and reports keep the plain text. Tested with `Test-UI.ps1`, which also measures the drawn order of
  the characters; not looked at in the window of an installed device.
- In French, Spanish and Italian, SelfX addresses the user with the polite form, as the language rule says. Seven texts still
  used the informal form: the ticket note (`Ticket_Row_Text`) in French and Spanish, and single sentences in Spanish and Italian.
  The meaning does not change.
- The search with several words now looks for any of the words when no solution fits all of them. It still shows only the solutions
  that fit all words when there are some. Otherwise it lists the solutions that fit at least one word, and a hint says that no solution
  fits all words; it also offers *Help and support*. A word that fits more than half of the offered solutions (for example *not*) does
  not count, from 10 solutions on. Solutions with more matching words come first, then those with rarer words. A pointer to the device
  status stands above the hint. A search with one word, a search without any hit and an empty search work as before. New text
  `Search_Partial_Text` in all 24 language files.
- Changed behaviour: a word without a letter or a digit (a sign such as `-`, or an invisible character) no longer counts in any search.
  Before, such a word fitted every solution: alone it listed the whole catalogue, and next to a word without a hit it listed everything.
  A search of only such words now shows the normal list. The pointer to the device status now also stands above the text "I found
  nothing".
- New search words in all 24 languages: slow Outlook, Word, Excel, Wi-Fi, internet and computer, an e-mail program that hangs, e-mail
  that does not work, no sound in the headset, a missing program or software. In German and English also other words for computer and
  password, spellings of e-mail and everyday words.
- Tested with `Test-GuidedStart.ps1` (searches of the delivered catalogue in German and English, the rule for common words, the order,
  signs and invisible characters, a blocked action) and `Test-UI.ps1` (the hint at 200 % text size in German and French); not tried in
  the window of an installed device, not tried with Narrator.

### For IT

- The subject of a ticket names the assignment that the routing used, after the device name: the group tag of the device, or the
  first `OU=` part of its OU (for example `[SelfX Incident] PC-0815 – DE-IT1-BER`). Without a matching rule of
  `Ticket_Config.xml` (default recipient, address set on the device, address of the policy) nothing is added. Only a plain name of
  at most 64 characters is used; an OU name with other characters is left out. The subject names neither the action nor the run ID.
- Changed behaviour: filters of a ticket system that compare the whole subject must allow the added part.
- Not tried on a device: the ticket draft in a mail program with a group tag, with an OU and without a match (the automatic tests
  passed).

## 3.1.1 (2026-12-05)

The first release of SelfX Service as a product of its own: a calm, guided window for users, a package wizard that
explains every field, a hardened local service and one Intune package. SelfX runs on-premises with Intune integration.
Terminal servers are supported as a preview.

### Before the first roll-out

1. **Windows 11 25H2** (build 26200) or newer. On older versions the installer stops without a change. Add the
   requirement rule in Intune.
2. **PowerShell 7 as MSI** (7.6 LTS; Microsoft publishes no MSI from 7.7 on), machine-wide in the default folder, as its
   own Win32 app and as a dependency of SelfX. Not the MSIX or Store version. Without PowerShell 7 SelfX is still
   installed, so Autopilot is not affected, but no script starts. Details: [Installation](docs/Installation.md#requirements).
3. **Build your package** with the package wizard from `SelfX-Service-<version>-payload.zip`. You need no .NET SDK;
   nothing is compiled on the devices.
4. **Upload** the `.intunewin` and the detection script that the wizard writes.
5. **AppLocker or App Control:** allow the programs with the hash rules of the build, or with publisher rules for a
   signed package.

Defaults to know: the language follows Windows (`Tool_Language` = `Auto`), the color is *Pink* (`Ui_Accent`), the hint
before disruptive actions is on (`Disturb_Warning`), ticket, Copilot Chat and company wiki are off. Shortcut and entry
under Apps & features are named *SelfX Service*.

### For users

- **Calm, guided window** with rounded cards, light and dark appearance and the colors *Pink* or *Blue*. The start page
  says how the device is doing; a search finds common problems.
- **Confirm first:** every solution says in its row what happens, what stays, what can be lost and how long it takes.
  Nothing runs without *Yes*. The result stays in the row with the next step: *Create a ticket*, *Try again* or *Ask
  Copilot*.
- **More than 60 solutions**, among them Defender quick scan, Office licence reset, Outlook auto-complete, no sound, a
  window outside the screen, a second Excel instance, Citrix Workspace restart, Group Policy update, and password reset
  and security info as links. An action for an app that is not on the device says *Not needed any more* and changes
  nothing.
- **Device status** in plain words, with a **Fix** button where a repair exists, *Fix all problems* with one
  confirmation, *Free up space* with the freed size, *Rebuild search*, and the retry of a single company app.
- **System information** with the connection chain and, where Windows sets one, the VLAN ID of the network adapter.
- **Help window:** support contacts, ticket by e-mail, Copilot Chat in three guided steps, Remote Help or Quick Assist.
  The user sees every e-mail and sends it; SelfX sends nothing by itself.
- **Ticket and device logs:** written in the language of the window, with the run ID of a failed System action.
  Without classic Outlook the texts say that the user attaches the file. Files go to *Downloads › SelfX Reports* and are
  removed after 14 days.
- **Status icon** next to the clock with its own entry *SelfX Service* in the taskbar settings; a short notice after an
  update.
- **Accessible:** keyboard, screen readers, text size, contrast themes and display scaling; 24 languages (machine
  translations outside German and English). *Detailed logging (24 hours)* can be switched on by every user.

### For IT

- **Package wizard** (window and console): builds `.intunewin`, detection script and a short Intune or server guide in
  one run. Every field has an explanation. Optional second package with only the configuration
  (`Install.ps1 -ConfigOnly`).
- **Policies:** group policy or Intune can set settings without a new package (`SelfX.admx` with `en-US` and `de-DE`,
  release file `SelfX-Service-<version>-policy.zip`): support contacts, ticket, pages, design, checks, logs and a list
  of blocked actions. A policy never adds a script, a path or an action. See [Policies](docs/Policies.md).
- **Tickets to the right team:** one assignment is one OU or one Autopilot group tag, optionally with an Intune device
  category, and has its own mailbox. See [Multiple organizations](docs/Configuration.md#multiple-organizations).
- **Monitoring:** device status in Intune Remediations (`tools\Intune\Detect-SelfXHealth.ps1`), an inventory file for
  Log Analytics and the Windows event log *SelfX* with run IDs and reason codes. See [Monitoring](docs/Monitoring.md).
- **Debug mode** for a limited time (at most 72 hours), switched by an administrator through a protected registry key or a
  policy. See [Debug mode](docs/Configuration.md#debug-mode).
- **Checks can be switched off:** the Intune service, Defender and BitLocker in `Health_Config.xml`, for devices that do
  not need them.
- **Terminal servers (preview):** Windows Server 2022 and 2025 as session host. SelfX offers only actions for the own
  session, the status icon is off by default, and users send the logs of their own session. The user log stays in the
  profile for Citrix Profile Management and FSLogix. Installed without Intune.

### Installation and update

- **PowerShell 7 first:** `Install.ps1`, `Uninstall.ps1` and `Collect-DeviceLogs.ps1` are started with Windows
  PowerShell 5.1 and go on in PowerShell 7 after a check of path, rights, version and Microsoft signature. Without a
  usable PowerShell 7 they stay in Windows PowerShell 5.1. The Intune install command does not change.
- **Update with a way back:** the new version is copied and checked first, then exchanged by renames. When a step fails,
  the version of before comes back; an interrupted update is finished or undone by the next run.
- **Clear exit codes for Intune:** 0 success, 1618 transient failure (Intune tries again), 1 every other failure.
- The installer stops before any change when `-InstallFolder` is no full path or names a system folder or a folder with
  other content.
- Update and uninstallation close open windows and status icons first.
- Releases are built by the release workflow with `tools\SelfXRelease.Common.ps1`: payload archive
  `SelfX-Service-<version>-payload.zip`, the policy archive, an SBOM and `SHA256SUMS.txt`.

### Service and security

- The service runs only scripts that are listed as System actions in the installed catalogue. Users never pass a path,
  code or arguments.
- Before every start the service checks the rights of the installation and the files against their lists. Code (`App`)
  and configuration (`Config`) have their own file lists. Trust by hash or by signature; AppLocker and App Control for
  Business (WDAC) are supported.
- The pipe accepts only local users, limits connections and requests per user and gives every request one deadline.
  Health checks have their own slot and do not block repairs.
- **One job object per run:** processes a System script leaves behind are ended with the run.
- **Several users on one device:** disturbing actions are blocked while another user is signed in, also in a
  disconnected session. The device logs report contains only the user's own data and own actions; a privacy filter
  replaces names, addresses and secrets.
- `SeLoadDriverPrivilege` stays only for the restart of the network adapters.
- No third-party DLL on the device. The programs are built once (.NET 10, self-contained) and checked by hash; NuGet
  packages come only from nuget.org with a required signature.
- Every package carries the licence texts (`App\Licenses`, `Licenses` in the configuration package).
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

- README, installation, configuration, package wizard, policies, monitoring, code signing, architecture and user manual
  in English and German, with screenshots.
- New sections on the run ID, the debug mode, multiple organizations, terminal servers with Citrix and FSLogix, and the
  PowerShell 7 requirement.

### Known limits

- **Terminal servers** are a preview until they have been tested on a server (Windows Server, Citrix VDA, FSLogix,
  Citrix Profile Management).
- **Not yet tried on a device:** the Intune import of `SelfX.admx` and a group policy of a domain, the roll-out of an
  update through Intune, Autopilot / ESP with the PowerShell 7 restart, two signed-in users on one device, and screen
  readers on every page.
- Translations outside German and English are machine-made and not checked by native speakers.
- The taskbar button of the window shows the pink default icon, also with the accent *Blue* (Windows takes the program
  icon). Title bar and Alt+Tab follow the accent.
- The OU of a ticket assignment is as current as the last Group Policy run with contact to a domain controller. A value set
  by an assignment script stays when a device loses its group tag or category.
- The text for Copilot Chat does not replace names that the user types into the description.
- An app counts as installed when its program or data folder exists. A new Teams that was never started is shown as not
  installed.
- The PowerShell 7 that Microsoft plans to ship with Windows as an MSIX package is not used by SelfX.

### Origin

SelfX was created by Damien Van Robaeys; Wolfgang Baeck built SelfX Service on it
([wbaeck/SelfX](https://github.com/wbaeck/SelfX)). See the [README](README.md#upstream-and-credits).

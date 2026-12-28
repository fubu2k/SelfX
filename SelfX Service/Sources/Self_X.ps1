<#
.SYNOPSIS
    SelfX Service - self-service troubleshooting window for the signed-in user.

.DESCRIPTION
    Modern, resizable window with three areas in the navigation bar on the left:
      - Troubleshooting   : catalogue of known issues (Issues_List.xml) in a simplified or detailed view.
                            The user selects an issue and runs the matching repair script from Scripts_to_run:
                              - Actions with Context "User" run directly as the signed-in user; SelfX watches the
                                script until it has ended and shows its result.
                              - Actions with Context "System" are sent to the local SelfX service
                                (SelfXService.exe, runs as SYSTEM), which only accepts scripts listed in the
                                installed catalogue. They are marked with a shield icon.
      - Device status     : status cards of the local health checks (HealthStatus.ps1 in the service) with
                            "Fix" (administrator-configured repair) and "Check again". The status of the
                            background checks of the service is shown immediately (STATUS request).
      - System information: read-only device details for the support team (SystemInfo.ps1). The last
                            collected information is shown immediately from a per-user cache and updated
                            in the background. Copy and export include the status.
    Buttons are icons with explaining tooltips. A help dialog shows the support contacts (hours, phone,
    mail, support agent, website / ticket system), the settings dialog switches the language, the theme and
    the tray icon.

    Everything is installed locally; the window works without any network connection.
    Settings and branding (company logo, colors) come from Tool_Config.xml (Branding.ps1). All texts are
    loaded from Languages\<culture>.xml (Localization.ps1): in the language chosen by the user in the
    settings (HKCU\Software\SelfX\Language, unless Show_Language_Setting is False), otherwise in
    Tool_Language or the Windows display language of the user. German (base language) is used when the language is not
    available; English is the fallback for missing texts. After a change of the language SelfX restarts itself on the same page. Only one window runs
    per user: starting SelfX again (for example from the tray icon) brings the open window to the front.

.PARAMETER Page
    Page to show: Troubleshooting (default), Status, SystemInfo or SendLogs (opens the confirmation of the
    "send device logs" action). Used by the tray icon.

.NOTES
    Name    : Self_X.ps1
    Package : SelfX Service
    Context : User (started from the SelfX shortcut or the tray icon)
    Version : 3.2.3

    History:
    Version  Date        Author               Change
    -------  ----------  -------------------  ------------------------------------------------------------
    1.0.0    2022-10-04  Damien Van Robaeys   Initial version (SelfX, http://www.systanddeploy.com)
    3.1.0    2026-11-27  fubu2k               Code and configuration in two folders (App, Config): settings, catalog, ticket routing, network targets,
                                              images and own scripts and language files are resolved by SelfXPaths.ps1
    3.1.0    2026-11-27  fubu2k               Text overrides: Config\Texts\<culture>.xml replaces single texts of the language file (Localization.ps1)
    3.1.0    2026-11-27  fubu2k               System information: status symbol (OK, warning, error) at the end of a row with a status; used by the connection check
    3.1.0    2026-11-27  fubu2k               Repairs with two parts (Health_Config.xml UserScript): one confirmation, the part of the user, then the SYSTEM part
                                              through the service; "Free up space" lists what is deleted and shows the free space before and after;
                                              such repairs are never part of "Fix all problems"
    3.1.0    2026-11-27  fubu2k               Environment_Mode TerminalServer (Tool_Config.xml): actions and repairs not classified TerminalServer Show are not
                                              shown (SelfXEnvironment.ps1); a refusal of the service (ERROR TerminalServer) has its own message
    3.1.0    2026-11-28  fubu2k               Assist_Config.xml and Ai_EntryMode are read (AssistPolicy.ps1); Copilot availability comes from Get-SelfXAiAvailability (no change in behaviour)
    3.1.0    2026-11-28  fubu2k               TerminalServer_Health (Off or AdminOnly): page Device status only when the user may see it; system information,
                                              ticket and text for Copilot without rows of the class Server for normal users and without the
                                              kinds of connection (Get-SelfXViewScope)
    3.1.0    2026-11-28  fubu2k               The mode comes from Windows (Get-SelfXEnvironmentMode), not from Environment_Mode of Tool_Config.xml
    3.1.0    2026-11-28  fubu2k               Terminal server: TerminalServer_Support_Mail is the support e-mail, the ticket recipient and the address in
                                              the help window; no ticket routing there (Get-SelfXSupportContact)
    3.1.0    2026-11-28  fubu2k               Disturb_Warning (Tool_Config.xml): before an action marked <Disruptive> and before the restart the confirmation adds a
                                              hint when the own session looks busy (presentation, full screen, quiet time; SelfXDisturb.ps1). Nothing is blocked
    3.1.0    2026-11-28  fubu2k               Card "Company apps": "Try again" offers the failed apps and the apps with a stalled download one by one (one app:
                                              confirmation; several: a choice). Only the ID of the chosen app goes to the service (APPRETRY), which checks it
                                              against its own reading of the IME cache. "Fix all problems" still retries all failed apps
    3.1.0    2026-11-28  fubu2k               Answer NotNeeded of the service (the check of a repair is OK in the status cache): information instead of an error
    3.1.0    2026-11-28  fubu2k               Greeting above the title (Greeting_Name: FirstName or Off; UserName.ps1): neutral at once, the first name of the
                                              user from Windows.System.User is added from a short process of its own within 2 seconds (the window loads
                                              no WinRT library); only TextBlock.Text, not logged, not saved, not sent to the service
    3.1.0    2026-11-28  fubu2k               Taskbar identity through the built SelfXNative.dll (SelfXNative.ps1, hash check before loading); no
                                              Add-Type with source text any more. Without the library: no own taskbar identity, a warning in the log
    3.1.0    2026-11-28  fubu2k               Help window: "Open a ticket" first and highlighted with the responsible address below it; with the ticket on,
                                              the address, phone and hours of the own support unit (same routing as the ticket, Windows 11 only,
                                              Get-SelfXHelpContact); Support_Mail then only under "Problems with SelfX itself"; the device logs e-mail
                                              goes to the address of the unit, otherwise Support_Mail. Publisher (Provider_Name, Provider_Url) as
                                              "Provided by" in the help and about windows (TextBlock.Text only). Copilot Chat is not offered on a
                                              terminal server
    3.1.0    2026-11-28  fubu2k               Copilot Chat hand-over in three steps (describe, check, paste into Copilot) that stays open during the work
                                              in the browser, with "Did that help?" (no: ticket with a note and the description, or the support address),
                                              help for problems and a start at step 2 with a given description. More entry points: message bar after a
                                              failed action and the status page with an error or a warning (Test-SelfXCopilotOffer). Nothing is sent, the
                                              clipboard is not read, the answer of Copilot is not taken over
    3.1.0    2026-11-28  fubu2k               DiagnosticPayload.ps1 loaded (payload of the on-premises AI interface, no user interface yet); when a
                                              catalogue action ends, one log line with fixed fields (ACTION-RESULT v1: SID, action ID, result, exit
                                              code, origin) for the history of the payload
    3.1.0    2026-11-29  fubu2k               Device status: a repair that is not possible at the moment (FixBlocked) shows its reason and a disabled
                                              button; blocked rows and the row SearchIndex (Windows search) are never part of "Fix all"
    3.1.0    2026-11-29  fubu2k               On-premises AI interface removed: AssistPolicy.ps1, DiagnosticPayload.ps1, Assist_Config.xml, Ai_EntryMode and
                                              the history lines (ACTION-RESULT) are gone; Copilot Chat availability from Get-SelfXCopilotAvailability
                                              (CopilotPrompt.ps1), behaviour unchanged
    3.1.0    2026-11-29  fubu2k               Device status, row Updates: the button opens the page "Check for updates" of the Settings app in the
                                              context of the user (Remediation Settings, fixed list of Get-SelfXSettingsUri); SelfX no longer installs
                                              updates through the service (SelfX_Updates_Install.ps1 removed). Such rows are never part of "Fix all"
    3.1.0    2026-11-29  fubu2k               Greeting always neutral (Greeting_Neutral): the first name lookup (UserName.ps1, Windows.System.User) is removed
                                              with the Windows SDK projection; an old Greeting_Name setting has no effect and writes a warning in the log
    3.1.0    2026-11-29  fubu2k               Device status, row Windows search: button "Rebuild search", own confirmation without a default button (Esc
                                              cancels), result and blocking texts per exit code of SelfX_Search_ResetIndex.ps1; never part of "Fix all"
    3.1.0    2026-11-29  fubu2k               Run ID of the service (protocol 1.3.0): the log line of a System action names it; the run ID of the last
                                              System action that returned one goes into the ticket (field "Run ID"). No change to the texts of the window
    3.1.0    2026-11-29  fubu2k               Product name SelfX Service: default of Tool_Name (fallback when the setting is missing) is SelfX Service
    3.1.0    2026-11-30  fubu2k               Window frame of Windows 11: the UI thread is Per Monitor v2 aware (Initialize-SelfXDpi before the first
                                              WPF object); Windows draws minimize, maximize and close (SingleBorderWindow, glass frame over the whole
                                              window: Snap layouts, Alt+Space); Mica behind title bar and navigation with opaque fallback
                                              (Get-SelfXMaterialMode); frame follows the theme; the title bar is transparent and its color is the
                                              caption color of Windows (Brand_TitleBar_Color); title bar as high as the caption buttons. Help and
                                              settings with text in the navigation, the information about SelfX in the settings
    3.1.0    2026-11-30  fubu2k               Review of the window frame: where the caption color does not work, the window paints the title bar
                                              left of the caption buttons (Set-SelfXTitleBand); with a caption color the title bar ends with the
                                              band of Windows (Get-SelfXTitleBarHeight); without the library as high as the caption buttons; drag
                                              area from the resize border; margin while maximized from the position of the window; the caption
                                              color follows the mode in effect; the log names only what Windows accepted; help and settings in
                                              Set-SelfXNavButtons; the information is greyed out after a new language was chosen
    3.1.0    2026-11-30  fubu2k               UI foundation: design tokens (radii, type ramp and minimum sizes from Branding.ps1, multiplied with the
                                              text size of Windows, also after a change while the window is open); colors of the high contrast
                                              mode from Windows (no company color, also not as caption color); focus ring of its own on every
                                              control; Ctrl+F, Escape and F1; no default button in the confirmation (the text has the focus,
                                              after closing a dialog the focus goes back); names for screen readers on every button with a
                                              symbol or template, live regions (message bar, device status, system information, "Running"),
                                              headings and dialogs marked; badge and service state with symbol and text; no fixed heights of
                                              texts, navigation and tiles grow with the text; no turning symbols when Windows has animations
                                              off (resting clock)
    3.1.0    2026-11-30  fubu2k               Review of the UI foundation: the badge of the device status lies below the symbol in the narrow
                                              navigation (never cut off) and keeps its gap to the text in the wide one; content of a ScrollViewer
                                              keeps 4 pixels so the focus ring is not cut off (confirmation, choice of an app, tool tiles, languages)
    3.1.0    2026-11-30  fubu2k               Accent Pink or Blue: Brand_Accent_Color, else Tool_Color, else the choice of the user (HKCU Accent,
                                              Pink or Blue, anything else counts as not set), else Ui_Accent of Tool_Config.xml, else Pink (log
                                              line for a missing or invalid Ui_Accent); Blue brings the night blue dark surfaces; switch Color in
                                              the settings, effective at once in the window, the status icon draws itself again
    3.1.0    2026-11-30  fubu2k               Review: a log line when the status icon does not run while the accent changes (no silent catch)
    3.1.0    2026-11-30  fubu2k               Guided start page: status head with one sentence and at most one recommendation (from the status cache,
                                              neutral without a device status); label "What is not working?" and problem chips that only fill the
                                              search; the search finds name, short text and search words of all solutions; "Show more solutions"
                                              replaces the category filter and the simplified/detailed switch (Default_Solution_Mode Detailed = open
                                              at the start); "What does this solution do?" opens the explanation in the row instead of a dialog.
                                              Device status: a blocked repair shows a lock and "Not possible right now: <reason>"; a repair that
                                              opens the Settings app has the symbol E8A7 and "opens the Settings"
    3.1.0    2026-11-30  fubu2k               Review of the guided start page: search words as a flat list, solutions with the same name and script once
                                              (also within the more specific ones) with all their search words; search with up to 8 words in any
                                              field; hint without a hit (clear the search, help) and a pointer to the device status for a repair;
                                              status head: a Settings button is no "I can fix", OK only without unknown rows, "look at" while the
                                              service does not answer, recommendation below the sentence when it is narrow; chip state for screen
                                              readers and round focus ring; focus ring kept in view while scrolling; further lines of the catalogue
                                              explanation in the row; style Segment removed
    3.1.0    2026-11-30  fubu2k               Guided run (SelfXFlow.ps1): "Start" and "Fix" open a confirmation in the row instead of a dialog (what
                                              happens, what stays, what can be lost, how long; shield line for actions with SYSTEM rights; hint
                                              of SelfXDisturb.ps1 as a warning line of its own; button "Yes, ..." of the text group, no default
                                              button, Escape cancels and gives the focus back to "Start"); one confirmation at a time, every other
                                              start button locked, typing in the search, a chip, "Show more solutions" or another page closes it.
                                              Honest phases (confirmed, running with the time so far and the expected duration, checking the
                                              result when a status check follows, result) without percentages and without a stop button; result
                                              kinds with symbol, sentence and next step (ticket first, Copilot Chat beside it on the client, try
                                              again); busy, another user signed in and "not needed" show "I changed nothing." without phases; the
                                              run ID of the service in the text of a failure and a timeout, never the text of the answer. Line
                                              "Running: ..." / "Done: ..." with "Show" above every page. Free space before and now of "Free up
                                              space" as two bars. Connection check of the system information as a chain Local, Internet,
                                              Microsoft, Company with the verdict. Actions with the shield are locked while the service does not
                                              answer. The name of a System script goes into the background runspace as a variable. Every catch
                                              of the window writes a log line (no silent catch). The three step tiles of the start page are removed
    3.1.0    2026-11-30  fubu2k               Review of the guided run: a start that the window cannot make (script not found, process or runspace
                                              not created, link not opened) ends at once with NotStarted ("I changed nothing.", no check phase);
                                              "Free up space" after its part of the user is Partial for every status but Success; the text of a
                                              repair only when the card runs the standard script; result of the report e-mail with ticket and
                                              try again; "Try again" only when the card can start; line above the pages with the kind of the
                                              result and as a live region; one announcement per result; a second answer changes nothing; no
                                              language change while a user action or a check runs; reason of a locked start button
    3.1.0    2026-11-30  fubu2k               Help window: "Create a ticket" stays highlighted, below it a quiet line for remote help (Remote Help,
                                              else Quick Assist; the same choice, visibility and start as the tile, Start-SelfXRemoteHelp), the
                                              contacts as quiet rows below; intro text that points to the ticket. Remote help on a terminal server
                                              only with TerminalServer_RemoteHelp On (Get-SelfXRemoteHelpOffer); Quick Assist also as the Store app
    3.1.0    2026-11-30  fubu2k               Review of the help window: the button of remote help below its sentence with wrapping text; a failed start
                                              shows Support_Remote_Failed in the row (live region, error color) instead of the message bar; the
                                              sentence is no tab stop; Start-SelfXRemoteHelp starts nothing for an unknown tool
    3.1.1    2026-12-01  fubu2k               The window no longer closes after "Yes": the turning symbol (BusyGlyph) swaps whole transforms in 24 fixed
                                              frames instead of animating the angle of a transform from the style, which failed
                                              when a row was drawn again during a run ("cannot animate an immutable object"); errors of the animation
                                              system are handled and logged with their type (Invoke-SelfXDisplayErrorGuard), the window stays open. Hint
                                              below the confirmation with the key and the answer bold (Split-SelfXBoldText). Greeting_Name is not read any more
    3.1.1    2026-12-01  fubu2k               A user action that ends with exit code 3 and has a NotNeeded text shows "Not needed any more"
                                              instead of a failure (Get-SelfXUserActionStatus)
    3.1.2    2026-12-01  fubu2k               Ticket routing: the ticket gets the field "Assignment" (-RoutingSource); log texts and comments name
                                              the assignment of the device
    3.1.2    2026-12-02  fubu2k               B33: an open confirmation comes into view whole and gets a visible frame while the keyboard is in it;
                                              a row that is not drawn yet is tried again, a failure is logged; "Send logs" of the status
                                              icon keeps an open confirmation (no detour over the system information); ShowPage is
                                              removed after reading and at the first start; WindowProcessId for the status icon
    3.1.2    2026-12-02  fubu2k               B33, review: WindowProcessStart next to WindowProcessId; the frame of the confirmation is twice as thick
                                              while the keyboard is in it; no retry and no log line for the repair button of a card that is not
                                              there; "focus not taken" is logged only for the active window
    3.1.2    2026-12-02  fubu2k               B24: the ticket dialog takes its recipient from Get-SelfXResponsibleTarget, the same function the help
                                              window uses for the responsible address
    3.1.2    2026-12-02  fubu2k               Follow-up to B24: Update-SelfXHelpContact determines the contact again when the help window, the ticket,
                                              Copilot Chat ("No") or the device logs e-mail opens; the ticket takes its recipient from the same result
                                              (Target); when the values of the device cannot be read, all of them use the default recipient of the ticket
    3.1.2    2026-12-02  fubu2k               B41: the list of solutions is filled again through Update-SelfXActionRows (no Items.Refresh): the kept row
                                              peers are dropped (a peer a client still holds comes back with its state reset), so UI Automation sees the
                                              confirmation, the phases, the result and the start button of every row after each change and search;
                                              the text boxes of the ticket and Copilot Chat dialogs are named by their labels, and the keyboard focus
                                              starts in the first text box
    3.1.2    2026-12-02  fubu2k               B41, review: Copilot Chat puts the keyboard focus on the first element of every step it shows
                                              (Get-SelfXCopilotStepFocus, Set-SelfXCopilotStepFocus; step 3 text can take the focus); the description
                                              boxes of the ticket and Copilot Chat get the introduction as help text (Set-SelfXFieldHelp); comment why
                                              the status cards are new objects; comment of Update-SelfXActionRows says what WPF does with held peers
    3.1.2    2026-12-02  fubu2k               B30, follow-up: the error text of a status job that breaks off (EndInvoke) goes through
                                              ConvertTo-SelfXStatusMessage as well (log line and banner: no paths, at most 200 characters)
    3.1.2    2026-12-02  fubu2k               Text group Fix_IME for the repair button of the Intune service row (SelfX_Intune_RestartService.ps1):
                                              its texts in the confirmation, and exit code 3 (service not installed) shows "Not needed any more"
    3.1.3    2026-12-02  fubu2k               B17, B21, B25: the start, info, repair and check buttons name their solution or card (Get-SelfXActionAutomationNames,
                                              Get-SelfXCardAutomationNames); list items of solutions, device status, system information and connection chain get a readable
                                              name through an ItemContainerStyle instead of the text of the data object; the read-only boxes of the help window have names
                                              (Set-SelfXHelpRowNames)
    3.1.4    2026-12-03  fubu2k               Help window: the sentence of the remote help row is named by the remote help tool for screen readers
                                              (Set-SelfXHelpRemoteRow -Name), no longer as the general "Contact detail"
    3.1.5    2026-12-02  fubu2k               B45: "Your device is running slow" names the freed space in the result (the script reports it in one output
                                              line, read after the run; text Device_Slow_Freed)
    3.1.6    2026-12-03  fubu2k               B26: the ticket gets the texts of the window language and its culture (Get-SelfXTicketTexts, -Texts, -Culture);
                                              labels, time and subject of the ticket e-mail are no longer fixed English
    3.1.7    2026-12-03  fubu2k               B44: "Fix all problems" asks inline under the banner (like every solution) instead of a modal Yes/No
                                              dialog: the repairs with what each one does, consequences only where a repair has them, repairs
                                              that are not possible right now with their reason, "Yes, n problems: fix them" (singular and
                                              plural), Escape and "Cancel"; open, cancel and start are in the user log; the start buttons are
                                              locked while it is open; it closes when the page changes, another confirmation opens or the
                                              repairs of the status change. The list comes from Get-SelfXFixAllConfirm (SelfXFlow.ps1)
                                              Review: the start buttons are free again after "Yes" and after the question closed because the repairs
                                              changed (the rows are drawn again, not inside the status view); the focus goes to the page title
                                              after "Yes" and to the button after such a close; a repair of the company without a text group
                                              shows a neutral text (Flow_FixAll_What_Company); the question lies in the scroll area of the cards
                                              and comes into view whole; the banner scrolls with them (only the page title stays fixed); "Fix all
                                              problems" moves below the text of the banner when it would take more than half of its width
                                              (Update-SelfXBannerLayout)
    3.1.8    2026-12-03  fubu2k               B32: switching the status icon on in Settings starts it through SelfX.exe /tray (the icon belongs to
                                              SelfX.exe and shows as "SelfX Service" in the settings of the taskbar); without SelfX.exe as before
    3.1.9    2026-12-03  fubu2k               B52: when the service does not answer, the status head says "I cannot get the device status right now" (like
                                              the tray), without "Have a look now", and the counter at the device status is gone; the old rows stay
                                              on the status page with their time. Data older than a few intervals carries its time in the status
                                              head and in the tooltip of the counter. When the service is back, the real state counts again
                                              (Get-SelfXStatusFreshness, Get-SelfXStatusBadge)
    3.1.9    2026-12-03  fubu2k               B52 review: the banner title of the device status page carries the time of old rows (Get-SelfXStatusBannerTitle);
    3.1.9    2026-12-03  fubu2k               B52 review: "service does not answer" only when the PING fails (Get-SelfXStatusFreshness -ServiceUp, fail closed;
                                              Get-SelfXStatusHead -ServiceDown); a failed check while the service answers only changes the recommendation
    3.1.9    2026-12-03  fubu2k               B55 review: the version reader keeps the rules of Get-TrayToolVersion (comment only)
    3.1.10   2026-12-03  fubu2k               B46: the ticket carries a run ID only when it is opened from the result of a System run, with the name of the line
                                              ("<run ID> (<name>)"), directly or through "Ask Copilot" of that result; the number lives in the flow of that
                                              result (Flow.RunId) and is dropped when the result is closed; a ticket from the help window, the navigation or
                                              Copilot Chat from another place carries none (no run ID variable for the whole session; the dialog drops its copy when closed)
    3.1.11   2026-12-03  fubu2k               B34: after a change of the display scaling while the window is open, the content fills the window
                                              again: once WPF is done, the window is re-synced (Invoke-SelfXWindowResync, one pixel and back),
                                              the title bar is measured again and the layout is checked against the client size (at most two more
                                              tries, then a warning in the log); several changes in a row give one run, a minimized window is
                                              skipped (Request-SelfXDpiResync, Invoke-SelfXDpiResyncStep); a maximized window is only checked
                                              (Windows sizes it itself); after such a change the size saved on closing comes from the real
                                              pixels (Get-SelfXClosingBounds), the size of a maximized window is then not saved
    3.1.12   2026-12-03  fubu2k               B22: the status cards (and their names for screen readers) show DetailText, the sentence in the language of the user
                                              (SystemInfo.ps1); Detail stays the technical text for the log
    3.1.13   2026-12-03  fubu2k               B54: a single recheck that returns no row of the check (only the placeholder Collection, for example the check was
                                              switched off in Health_Config.xml since the last full check) starts a full check instead of merging
    3.1.14   2026-12-03  fubu2k               B54 review: the full check after such a single recheck waits for the pause of the service per user
                                              ($Global:SelfX_HealthRetryDelayMs, longer than HealthCooldownSeconds) instead of getting BUSY (R05, event 4002);
                                              meanwhile the check counts as running; the decision is Get-SelfXSingleCheckFollowUp
    3.1.15   2026-12-03  fubu2k               B27/B43: ticket file and copy of the device logs report in the folder of the user (Downloads\<Report_Folder_Name>,
                                              Resolve-SelfXUserReportFolder); the result names the file and that folder, not the whole path; the device logs
                                              e-mail has its own text for mailto (Report_Mail_Body_Manual) and both mailto texts end with Mail_Cut_Text when
                                              shortened; the result of "Send logs" shows the run ID (also in the message bar)
    3.1.15   2026-12-03  fubu2k               B-2-R: Invoke-SelfXTicketSend (ticket without a usable folder: no mail program, Report_Folder_Failed_Text, log with the
                                              reason); "Send logs" without a folder: status NoFolder, the mail program is not opened; error messages of both
                                              ways shown and logged through ConvertTo-SelfXStatusMessage (no path)
    3.1.16   2026-12-03  fubu2k               B40: the icon of the window (title bar, taskbar, Alt+Tab) is the wrench in the accent like the status icon, at 16 to 256
                                              pixels, and changes with the accent while the window is open and with the tone of the taskbar (Update-SelfXWindowIcon); only the delivered
                                              Brand_Icon (Repair.ico) is replaced, another icon of the company stays; shortcuts and the pinned button keep the file icon
    3.1.17   2026-12-03  fubu2k               B35, B36: the navigation is as wide as the longest word of its texts needs (Get-SelfXNavNeededWidth, Get-SelfXLongestWordWidth,
                                              Get-SelfXNavWidth -NeededWidth), so no word breaks inside itself at a larger text size; icons only when it would take more than 40 %
                                              of the window; the symbols of the navigation, the search and the information buttons come from the type ramp (IconNav ...)
                                              B35/B36 review: the narrow navigation is as wide as the symbols of its shown buttons need (Get-SelfXNavNarrowNeededWidth, Get-SelfXNavWidth
                                              -NarrowNeededWidth); Japanese and Chinese text without spaces counts per character, Thai as a whole word (Get-SelfXLongestWordWidth); the status
                                              view lays the navigation out again when the counter appears or changes its digits; the widths take the symbol sizes from the type ramp
    3.1.18   2026-12-03  fubu2k               B18: the solution count has its own texts for no hit and for one hit (Get-SelfXActionCountText; keys Available_Actions_None and
                                              Available_Actions_One); the number text is used from two hits
    3.1.19   2026-12-03  fubu2k               B23: the button of the row "Company rules" is named "Update virus signatures" (Health_Signatures_Button) and exists only when the
                                              service reported a cause that the repair fixes (Health_Config.xml, Remediation Causes); for the other causes the card shows
                                              what to do (field Advice, Get-SelfXComplianceAdvice) under its text, without a button
    3.1.20   2026-12-03  fubu2k               B56: every language of the language list in the settings is named by its visible text for screen readers
                                              (AutomationProperties.Name from Text), not by the text of its data object
    3.1.21   2026-12-03  fubu2k               B57: a window that is not active at its first rendering activates itself once (a hidden start left it inactive
                                              and without a taskbar button)
    3.1.22   2026-12-03  fubu2k               R1: switch "Detailed logging (24 hours)" in the settings (VerboseSwitch): writes the end time VerboseLogUntilUtc
                                              (UTC, 24 hours ahead) to HKCU\Software\SelfX or removes it; only the logs of this user get the level Debug
                                              (SelfXLog.ps1); never the service, nothing in HKLM or Logs\Runs
    3.1.22   2026-12-03  fubu2k               R1 user switch: lines of the level Debug for a change of the page and for the answer of an action
                                              (status, exit code, phases, duration since the confirmation); the runspaces of the requests load SelfXLog.ps1
    3.1.23   2026-12-03  fubu2k               B64: comments of the taskbar identity corrected (with the relaunch icon the button shows Repair.ico, now the pink
                                              tile). B66: closing the window empties the Copilot text from the clipboard like the timer (Clear-SelfXClipboardOnClose,
                                              also when the window ends with an error). B68: high contrast mode: title text and title bar icon in the caption
                                              text color of Windows, active and inactive (Update-SelfXCaptionColors, redraw on activation); a change to another
                                              contrast theme while the window is open applies its colors (Get-SelfXHighContrastKey). B69: symbols of the
                                              status head (IconStatusHead), the hint bar (IconBar) and the button "Help and support" (IconSmall) follow the text size.
                                              B67: a maximized window that does not fit its layout after a change of the scaling gets its own WM_SIZE
                                              (Invoke-SelfXMaximizedResync) and stays maximized
    3.1.24   2026-12-04  fubu2k               R8b: terminal server: catalogue field Environment (entries for a terminal server only), Post_Action MailSessionReport (session report of the own account: script, mail step Invoke-SelfXSessionReportMail, tooltip), the Send logs button opens it on a terminal server
    3.1.25   2026-12-04  fubu2k               R8b-R: on a terminal server the tile "Send logs to support" of the system information also gets the tooltip of the session report; exit code of the missing folder of the session report shows Report_Folder_Failed_Text
    3.1.26   2026-12-04  fubu2k               R5b: on a terminal server the status icon setting is shown, and the icon started, only with TerminalServer_Tray = On (Test-SelfXTrayAllowedInMode)
    3.1.27   2026-12-04  fubu2k               R5b-R: the device report gets the mode of the window (SelfXMail Mode): its background runspace has no
                                              SelfXEnvironment.ps1, so the order of the places of the user logs comes from the window
    3.1.28   2026-12-04  fubu2k               R4: policy of SelfX (HKLM\SOFTWARE\Policies\SelfX, SelfXPolicy.ps1) before Tool_Config.xml; actions of blocked
                                              scripts (BlockedActions) are removed from the catalog in memory; Show_Support_Phone hides every phone
                                              number of the help window; User_Verbose_Log_Allowed = 0 greys out the switch of detailed logging;
                                              the settings name the settings managed by the organization (PolicyNote)
    3.1.29   2026-12-04  fubu2k               R4-R: a repair of the device status whose script or part of the user is blocked by the policy is not
                                              offered (no button, not in "Fix all problems", not counted); Ids of BlockedActions without case; an Id
                                              that no catalog entry carries is logged; the note "managed by your organization" shows for every
                                              applied value of the policy (Test-SelfXPolicyNoteShown); the settings button is always shown (the
                                              switch of detailed logging is always part of the settings)
    3.1.30   2026-12-04  fubu2k               R4-R2: with the design choice off (Show_Theme_Button = False) only Tool_Theme and Ui_Accent count, the choice
                                              of the user is neither read nor deleted (Resolve-SelfXThemeChoice); the page Device status follows the
                                              shared rule of window and status icon (Test-SelfXStatusPageShown)
    3.1.31   2026-12-04  fubu2k               R4-R2: rows of checks switched off by the policy or Health_Config.xml are dropped from the status cache
                                              (Get-SelfXHealthSwitchedOff, Get-SelfXStatusData -SwitchedOff): not shown and not counted before the next full check
    3.1.32   2026-12-06  fubu2k               F10: System actions, app retries and the checks of the device status (Full, Single) wait for their turn at
                                              the service (-WaitForTurn: the background runspace asks again every 5 s while the answer is BUSY); while
                                              they wait, the message bar, the note of a guided run (Get-SelfXFlowRunNote, Flow_Timer) and the line
                                              below the title of the status page say so (Service_Waiting_Text); "Fix all problems" waits as well
    3.1.33   2026-12-06  fubu2k               Ticket path of the session report: with the ticket on, the e-mail of the session report goes to the ticket
                                              address with its Cc, the subject of a ticket (SessionReport_Ticket_Kind) and the fixed fields of a ticket
                                              in front of the text (New-SelfXTicket); with the ticket off it goes to Support_Mail with its own
                                              subject, which now starts with the fixed marker [SelfX]; the subject of the device logs e-mail starts
                                              with [SelfX] as well
    3.1.34   2026-12-06  fubu2k               F2: the ticket subject names the assignment that the routing used after the device name
                                              (-SubjectAssignment from Assignment of Get-SelfXResponsibleTarget); nothing without a matching rule
    3.1.35   2026-12-06  fubu2k               B61: the cards of the device status and the rows of the solutions show Title (Get-SelfXDisplayTitle,
                                              Localization.ps1): a Latin bracket group of a right-to-left title keeps its order; Property and Name
                                              stay the plain text for screen readers, logs and repairs
    3.1.36   2026-12-06  fubu2k               F7: when no solution fits all words of a search, the search looks for any of the words
                                              (Get-SelfXActionView, Partial) and lists the solutions with the most matching words first (Get-SelfXActionWordHits);
                                              the hint says so (Search_Partial_Text); one word, a hit for all words or no hit at all stay as they were
    3.1.37   2026-12-06  fubu2k               F7 review (R1, R2, R5, R6, R8): the search for any word uses each word once
                                              (Get-SelfXAnyWords), ignores a word that fits more than half of the offered solutions (from 10
                                              solutions on) and lists rare words first among equal counts (Get-SelfXActionWordHits reads every text once);
                                              the hint for some words also offers "Help and support"; the pointer to the device status stands above the
                                              hint (also for Tab and screen readers)
                                              Every search (also with all words) uses only words with a letter or a digit (Get-SelfXSearchWords): a word of
                                              only signs or invisible characters fitted every solution; a search of only such words counts as empty
    3.1.38   2026-12-07  fubu2k               F3: no Teams chat in the help window any more; a value in Support_Teams is ignored (one warning at the start).
                                              New row "Support agent" (Support_Agent: ID of an agent in Microsoft 365 Copilot, off by default, never
                                              on a terminal server): SelfX opens the agent and sends nothing; log lines without ID and link
    3.1.39   2026-12-07  fubu2k               F5: network drives with their path (SystemInfo_Drive_Paths), optional stage of the connection chain; the ticket and the text for
                                              Copilot Chat name the file servers as <server n>
    3.1.40   2026-12-07  fubu2k               F5: cached rows with the name of a file server are shown only while their setting is on
    3.1.41   2026-12-08  fubu2k               Comments only: folders ProgramFiles\SelfXService and ProgramData\SelfXService
    3.1.42   2026-12-08  fubu2k               F9: results of the action "printer does not print" (SelfX_Printer_ClearQueue.ps1): own texts when the print service is switched
                                              off or uses another spool folder; as a repair of a company it has the texts of the action and is never part of "Fix all problems"
    3.1.43   2026-12-09  fubu2k               Device status: when the status cannot be read (the service does not answer), the banner shows only the fixed
                                              text; the cleaned error text goes to the user log only (it was a technical .NET message)
    3.1.44   2026-12-09  fubu2k               The time of the saved system information and the end of the pause of the search rebuild always with the date
                                              (Format-SelfXTime -WithDate): the texts of several languages fit only a date
    3.1.45   2026-12-09  fubu2k               Settings pages: catalogue actions with Context Settings open a page of the Settings app as the user (fixed list,
                                              Get-SelfXCatalogSettingsUri); an unknown page hides the action (warning in the user log); the result
                                              "Page opened" (kind Opened) never says that the problem is solved; a failed start stands in the row;
                                              its text (Plain:Opened) is the text of the group or none, never the text of a success
    3.1.46   2026-12-10  fubu2k               F12: action "The keyboard types wrong characters" (SelfX_Keyboard_ResetLayout.ps1): the confirmation and the
                                              text "already set" name the display language in the language of the window when they are the same;
                                              after exit code 0 or 3 the window activates the layout in the running session while it is in front
                                              (Invoke-SelfXKeyboardSessionLayout; 3 becomes a success when that changed the layout); own texts for 10 and 11
                                              and for a change that the session did not take at once (Keyboard_Layout_Saved)
    3.1.47   2026-12-13  fubu2k               F1, F22, F37, F38, F39: user actions and the user part of a repair start with -UserAction, so an elevated
                                              window runs them with the unelevated token of the same user or not at all
    3.1.48   2026-12-25  fubu2k               Elevated window: links and pages of the Settings app open only with the unelevated token of the desktop of the same
                                              user (Open-SelfXUriUnelevated), the status icon is never started elevated, modules load only from folders of
                                              administrators, the MDM report goes into a folder that only this user and administrators can open and is made
                                              without cmd.exe. The report step gets the report folder from the window (a data folder with a fallback name)
    3.1.49   2026-12-28  fubu2k               One solution per script: entries of the catalogue with Part_Of have no row of their own
                                              (Get-SelfXActionOwners, Get-SelfXOwnerRows, Get-SelfXActionView). The search finds the same entries in the same
                                              order as before and shows their solution, with the names that fit under "Also for"; the explanation of
                                              the solution lists all of them
    3.2.0    2026-12-28  fubu2k               "Did that help?" below the result of a solution (Get-SelfXFollowUp): "No" names the next solution
                                              (Get-SelfXNextSolution) or the support; the ticket names what was tried in this window (switch in the dialog)
    3.2.1    2026-12-28  fubu2k               Requires=EntraJoined: the action is shown only on a device joined to Microsoft Entra ID; the action "keep asking
                                              you to sign in" has its own text when the user locks and unlocks the PC first
    3.2.2    2026-12-28  fubu2k               Icon of the row SecureBoot (Secure Boot certificates)
    3.2.3    2026-12-28  fubu2k               "Did that help?" after a partial result: the ticket is offered once beside the next solution and not after "Yes";
                                              the ticket names every retried app on its own
#>
param(
	[ValidateSet('', 'Troubleshooting', 'Status', 'SystemInfo', 'SendLogs')]
	[string]$Page = ''
)

# Elevated window: only module folders that administrators can change. PowerShell puts the folder Documents\PowerShell\Modules of the user first,
# and a command that is not loaded yet would be taken from there with administrator rights. No cmdlet before this line. Every new runspace
# adds the folder of the user again, so the background scripts start with the same lines.
$Global:SelfX_ModulePath = {
	If([Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.SecurityIdentifier]::new('S-1-5-32-544')))
		{
			[Environment]::SetEnvironmentVariable('PSModulePath', [string]::Join(';', [string[]]@([IO.Path]::Combine($PSHOME, 'Modules'),
				[IO.Path]::Combine([Environment]::GetFolderPath('ProgramFiles'), 'PowerShell\Modules'), [IO.Path]::Combine([Environment]::GetFolderPath('ProgramFiles'), 'WindowsPowerShell\Modules'),
				[IO.Path]::Combine([Environment]::SystemDirectory, 'WindowsPowerShell\v1.0\Modules'))), [EnvironmentVariableTarget]::Process)
		}
}
. $Global:SelfX_ModulePath

# Work in the code folder (App). The configuration (Config) is resolved by SelfXPaths.ps1, never relative to the working folder.
$Global:Current_Folder = Split-Path $MyInvocation.MyCommand.Path
Set-Location -LiteralPath $Current_Folder
[Environment]::CurrentDirectory = $Current_Folder

Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
# System.Windows.Forms only for the work area of the screen of a maximized window (Screen.FromHandle, Get-SelfXMaximizedMargin).
Add-Type -AssemblyName System.Windows.Forms

#******************************************************************************
# Per-user settings (theme, tray icon, window size) in HKCU\Software\SelfX
#******************************************************************************
$Global:SelfX_UserKey = 'HKCU:\Software\SelfX'

Function Get-SelfXUserSetting
	{
		param([string]$Name, $Default = $null)
		Try
			{
				If(-not (Test-Path -LiteralPath $Global:SelfX_UserKey)) { return $Default }
				# A missing value is normal (the default is used); only a key that cannot be read is logged.
				$Item = Get-ItemProperty -LiteralPath $Global:SelfX_UserKey -ErrorAction Stop
				$Property = $Item.PSObject.Properties[$Name]
				If($Property -and ($null -ne $Property.Value) -and ("$($Property.Value)" -ne '')) { return $Property.Value }
			}
		Catch { Write-SelfXLog "Setting '$Name' of the user was not read ($($_.Exception.GetType().Name)): the default is used." Warning }
		return $Default
	}

Function Set-SelfXUserSetting
	{
		param([string]$Name, $Value)
		Try
			{
				If(-not (Test-Path -LiteralPath $Global:SelfX_UserKey)) { New-Item -Path $Global:SelfX_UserKey -Force | Out-Null }
				Set-ItemProperty -LiteralPath $Global:SelfX_UserKey -Name $Name -Value $Value
			}
		Catch { Write-SelfXLog "Setting '$Name' of the user was not saved ($($_.Exception.GetType().Name))." Warning }
	}

Function Remove-SelfXUserSetting
	{
		param([string]$Name)
		Try
			{
				If(-not (Test-Path -LiteralPath $Global:SelfX_UserKey)) { return }
				$Item = Get-ItemProperty -LiteralPath $Global:SelfX_UserKey -ErrorAction Stop
				If($Item.PSObject.Properties[$Name]) { Remove-ItemProperty -LiteralPath $Global:SelfX_UserKey -Name $Name -ErrorAction Stop }
			}
		Catch { Write-SelfXLog "Setting '$Name' of the user was not removed ($($_.Exception.GetType().Name))." Warning }
	}

#******************************************************************************
# One window per user: a second start shows the open window (and the requested page)
#******************************************************************************
$Global:SelfX_GuiMutex = New-Object System.Threading.Mutex($false, 'Local\SelfX.Gui')
$IsFirstInstance = $false
Try { $IsFirstInstance = $Global:SelfX_GuiMutex.WaitOne(0) } Catch [System.Threading.AbandonedMutexException] { $IsFirstInstance = $true }
$Global:SelfX_ShowEvent = New-Object System.Threading.EventWaitHandle($false, [System.Threading.EventResetMode]::AutoReset, 'Local\SelfX.Gui.Show')
If(-not $IsFirstInstance)
	{
		Set-SelfXUserSetting 'ShowPage' $(If($Page) { $Page } Else { 'Activate' })
		[void]$Global:SelfX_ShowEvent.Set()
		exit
	}
# The first window: a request left over from an earlier window never acts (the page of this start is the parameter -Page). The status
# icon reads the process ID to let this window come to the front (AllowSetForegroundWindow) and to send it a request; it is removed when
# the window closes. The start time goes with it: a process ID that is left over (update, crash) may belong to another process later.
Remove-SelfXUserSetting 'ShowPage'
Set-SelfXUserSetting 'WindowProcessId' $PID
Try { Set-SelfXUserSetting 'WindowProcessStart' ([string][System.Diagnostics.Process]::GetCurrentProcess().StartTime.ToFileTimeUtc()) }
Catch { Write-SelfXLog "Start time of the window not saved ($($_.Exception.GetType().Name)); the status icon starts SelfX instead of asking this window." Warning }

#******************************************************************************
# Own taskbar identity: without it Windows groups the window with powershell.exe and shows the PowerShell
# icon. With an own AppUserModelID and the relaunch properties of the window, the taskbar button (running and pinned) shows the
# relaunch icon Repair.ico (the pink tile; measured on Windows 11 build 26300, Microsoft Learn: System.AppUserModel.RelaunchIconResource
# is the icon of the taskbar group "whether that application is running or not"), and a pinned SelfX starts SelfX.exe again.
#******************************************************************************
$Global:SelfX_AppId = 'SelfX.SelfService'
# The native calls come from SelfXNative.dll (folder Native), checked against SelfX.Code.json before it is loaded (SelfXNative.ps1);
# nothing is compiled on the device. The pipe client uses the same library to confirm the service before it sends an action.
. "$Current_Folder\SelfXNative.ps1"
$Global:SelfX_Native = Initialize-SelfXNative -InstallFolder $Current_Folder
# Before the first window is created, so the taskbar never shows the PowerShell button.
If($Global:SelfX_Native) { [void][SelfX.SelfXNative]::SetProcessAppId($Global:SelfX_AppId) }
# DPI: pwsh.exe starts system aware and cannot become Per Monitor v2 as a process. The UI thread can: every window it creates from now
# on is sharp on every monitor and follows a change of the scaling. Must run before the first WPF object (the window keeps the level of
# the thread that created it). Without the library the window stays system aware (logged below).
$Global:SelfX_Dpi = Initialize-SelfXDpi

# SelfX Service runs fully offline: catalog and scripts are installed locally and never downloaded.
# Client and helper scripts are also passed as text to background runspaces (no execution policy check there).
# The runspaces of the requests get the logger too: their lines of the level Debug go into the log of this window (R1 user switch).
$Global:SelfXClient_Script = (Get-Content -LiteralPath "$Current_Folder\SelfXPolicy.ps1" -Raw) + "`r`n" + (Get-Content -LiteralPath "$Current_Folder\SelfXLog.ps1" -Raw) + "`r`n" + (Get-Content -LiteralPath "$Current_Folder\SelfXServiceClient.ps1" -Raw)
$Global:SelfXClient_Script = $Global:SelfX_ModulePath.ToString() + "`r`n" + $Global:SelfXClient_Script
$Global:SelfXSupportReport_Script = Get-Content -LiteralPath "$Current_Folder\SupportReport.ps1" -Raw
# Paths of the configuration (folder Config next to App), the images and the own scripts of the company
. "$Current_Folder\SelfXPaths.ps1"
# R4: policies of SelfX (HKLM\SOFTWARE\Policies\SelfX): the fixed list of values, checked; nothing runs when the file is loaded
. "$Current_Folder\SelfXPolicy.ps1"
. "$Current_Folder\SelfXEnvironment.ps1"
. "$Current_Folder\SelfXDisturb.ps1"
# Guided run of a solution: confirmation, phases and result (pure functions, nothing runs when the file is loaded)
. "$Current_Folder\SelfXFlow.ps1"
. "$Current_Folder\SelfXServiceClient.ps1"
. "$Current_Folder\Branding.ps1"
. "$Current_Folder\Localization.ps1"
. "$Current_Folder\SelfXNetwork.ps1"
# Ticket e-mail (functions only, nothing runs when they are loaded)
. "$Current_Folder\SupportReport.ps1"
. "$Current_Folder\TicketMail.ps1"
. "$Current_Folder\SupportLinks.ps1"
. "$Current_Folder\TicketSend.ps1"
. "$Current_Folder\SystemInfo.ps1"
# Optional hand-over to Copilot Chat (functions only, nothing runs when they are loaded)
. "$Current_Folder\CopilotPrompt.ps1"
. "$Current_Folder\CopilotFacts.ps1"
. "$Current_Folder\CopilotClipboard.ps1"
# Logging of the window to ProgramData\SelfXService\Logs\Users\<SID> (SelfXLog.ps1)
. "$Current_Folder\SelfXLog.ps1"
Initialize-SelfXLog -Component 'SelfX'
If(-not $Global:SelfX_Native) { Write-SelfXLog 'SelfXNative.dll was not loaded (missing, changed or blocked): no own taskbar identity, and actions through the service cannot be sent.' Warning }
Write-SelfXLog "DPI awareness of the window thread: $($Global:SelfX_Dpi.Before) -> $($Global:SelfX_Dpi.After) ($($Global:SelfX_Dpi.Result))." $(If($Global:SelfX_Dpi.Result -eq 'PerMonitorV2') { 'Info' } Else { 'Warning' })
$Global:SysInfo_Script = $Global:SelfXClient_Script + "`r`n" + (Get-Content -LiteralPath "$Current_Folder\SelfXNetwork.ps1" -Raw) + "`r`n" + (Get-Content -LiteralPath "$Current_Folder\SystemInfo.ps1" -Raw)

#******************************************************************************
# Settings (Tool_Config.xml), language and action catalogue
#******************************************************************************
$Config_XML = New-Object System.Xml.XmlDocument
$Config_XML.XmlResolver = $null
$XmlSettings = New-Object System.Xml.XmlReaderSettings
$XmlSettings.DtdProcessing = [System.Xml.DtdProcessing]::Prohibit
$XmlSettings.XmlResolver = $null
$XmlReader = [System.Xml.XmlReader]::Create((Get-SelfXConfigPath -Name 'Tool_Config.xml' -CodeRoot $Current_Folder), $XmlSettings)
Try { $Config_XML.Load($XmlReader) } Finally { $XmlReader.Dispose() }
$GUI_Config = $Config_XML.GUI_Config
# R4: the policy of SelfX comes before Tool_Config.xml. Its checked values are written into the loaded document (in memory only), so
# every setting below reads the policy first; a value that is not valid was dropped and the file applies. Read once per start.
$Global:SelfX_Policy = Get-SelfXPolicy
$Global:SelfX_PolicyManaged = @(Add-SelfXPolicyToConfig -Document $Config_XML -File 'Tool_Config.xml' -Policy $Global:SelfX_Policy)
Write-SelfXPolicyLog $Global:SelfX_Policy

# Returns a setting of Tool_Config.xml, or Default when it is missing or empty
Function Get-SelfXText($Name, $Default)
	{
		$Value = $GUI_Config.$Name
		If([string]::IsNullOrWhiteSpace($Value)) { return $Default }
		return $Value.Trim()
	}

Function Get-SelfXConfigValue
	{
		param([string]$Name, [string]$Default)
		return (Get-SelfXText $Name $Default)
	}

# Language: choice of the user (SelfX > Settings), else Tool_Language (default Auto = Windows display language), German as base language, English as fallback for missing texts
$Show_Language_Setting = (Get-SelfXText "Show_Language_Setting" "True") -eq 'True'
# Bundled language files (App\Languages) first, then own language files of the company (Config\Languages).
$Global:SelfX_LanguageFolder = Get-SelfXLanguageFolders -CodeRoot $Current_Folder
$Global:SelfX_Language_Setting = Resolve-SelfXLanguageSetting -ConfigLanguage (Get-SelfXText "Tool_Language" "Auto") `
	-UserLanguage ([string](Get-SelfXUserSetting 'Language' '')) -AllowUserChoice $Show_Language_Setting -LanguageFolder $Global:SelfX_LanguageFolder
# Optional text overrides of the company (Config\Texts\<culture>.xml) replace single texts of the bundled language file.
$SelfX_UI_Language = Initialize-SelfXLanguage -LanguageFolder $Global:SelfX_LanguageFolder -Language $Global:SelfX_Language_Setting -TextOverrideFolder (Get-SelfXTextOverrideFolder -CodeRoot $Current_Folder)

# Action catalogue: base data and English texts. Names, categories and messages are translated per language.
$List_Issues_XML = New-Object System.Xml.XmlDocument
$List_Issues_XML.XmlResolver = $null
$XmlSettings = New-Object System.Xml.XmlReaderSettings
$XmlSettings.DtdProcessing = [System.Xml.DtdProcessing]::Prohibit
$XmlSettings.XmlResolver = $null
$XmlReader = [System.Xml.XmlReader]::Create((Get-SelfXConfigPath -Name 'Issues_List.xml' -CodeRoot $Current_Folder), $XmlSettings)
Try { $List_Issues_XML.Load($XmlReader) } Finally { $XmlReader.Dispose() }
# R4: actions blocked by the policy (BlockedActions). A blocked Id blocks its script as a whole: every entry of the script (and the
# blocked entry itself, also a link) is removed from the catalog in memory, so no list, search or tile offers it. The service refuses the
# script as well, also for administrators; the window is no security boundary.
# R4-R: the blocked scripts are taken BEFORE the entries are removed (afterwards the catalog no longer names them): the device status
# offers no repair with one of them (Test-SelfXPolicyRepairBlocked). Ids that no entry carries block nothing; one line names them.
$Global:SelfX_PolicyBlockedScripts = Get-SelfXPolicyBlockedScripts -Policy $Global:SelfX_Policy -Catalog $List_Issues_XML
$Policy_UnknownIds = @(Get-SelfXPolicyUnknownIds -Policy $Global:SelfX_Policy -Catalog $List_Issues_XML)
If($Policy_UnknownIds.Count -gt 0) { Write-SelfXLog ("Policy: BlockedActions names $($Policy_UnknownIds.Count) Id(s) that no catalog entry carries; they block nothing: " + (@($Policy_UnknownIds | Select-Object -First 10) -join ', ') + $(If($Policy_UnknownIds.Count -gt 10) { " and $($Policy_UnknownIds.Count - 10) more" } Else { '' }) + '.') 'Warning' }
$Blocked_Count = Remove-SelfXPolicyBlockedActions -Policy $Global:SelfX_Policy -Catalog $List_Issues_XML
If($Blocked_Count -gt 0) { Write-SelfXLog "Policy: $Blocked_Count catalog entries of blocked actions are not shown." }
$Global:SelfX_Quick_Actions = @(Get-SelfXLocalizedActions -Catalog $List_Issues_XML -Section 'Quick_Solution')
$Global:SelfX_Detailed_Actions = @(Get-SelfXLocalizedActions -Catalog $List_Issues_XML -Section 'Detailed_Solution')
# Link actions (Context Link) open an https address from Tool_Config.xml (key Link_<Name>). An action whose setting is empty,
# "Off" or not a valid https address is not shown (the reason is logged).
Function Select-SelfXLinkActions
	{
		param($Actions)
		foreach($Action in $Actions)
			{
				If($Action.Context -ne 'Link') { $Action; continue }
				$Link = Resolve-SelfXCatalogLink -Key $Action.Link -Value (Get-SelfXText $Action.Link '')
				If($Link.State -eq 'Ok') { $Action; continue }
				If($Link.State -ne 'Off') { Write-SelfXLog "Action '$($Action.Id)' is not shown: setting '$($Action.Link)' is $($Link.State) (an https address is required)." 'Warning' }
			}
	}
$Global:SelfX_Quick_Actions = @(Select-SelfXLinkActions $Global:SelfX_Quick_Actions)
$Global:SelfX_Detailed_Actions = @(Select-SelfXLinkActions $Global:SelfX_Detailed_Actions)
# Settings actions (Context Settings) open a page of the Settings app as the user. The field Settings only chooses a page of the fixed
# list of the code (Get-SelfXCatalogSettingsUri); any other value hides the action (the value itself is not logged).
Function Select-SelfXSettingsActions
	{
		param($Actions)
		foreach($Action in $Actions)
			{
				If($Action.Context -ne 'Settings') { $Action; continue }
				If(Get-SelfXCatalogSettingsUri ([string]$Action.Settings)) { $Action; continue }
				Write-SelfXLog "Action '$($Action.Id)' is not shown: its Settings value is not a page of the fixed list of SelfX." 'Warning'
			}
	}
$Global:SelfX_Quick_Actions = @(Select-SelfXSettingsActions $Global:SelfX_Quick_Actions)
$Global:SelfX_Detailed_Actions = @(Select-SelfXSettingsActions $Global:SelfX_Detailed_Actions)
# An action with <Requires>DomainJoined</Requires> is shown only on a domain or hybrid joined device (Win32_ComputerSystem.PartOfDomain),
# one with <Requires>EntraJoined</Requires> only on a device joined to Microsoft Entra ID (NetGetAadJoinInformation in SelfXNative.dll).
# Only a clear "not joined" hides it: if the state cannot be read, the action stays visible (its script checks again and ends with exit 3).
Function Select-SelfXRequirementActions
	{
		param($Actions, $DomainJoined, $EntraJoined)
		foreach($Action in $Actions)
			{
				If(($Action.Requires -eq 'DomainJoined') -and ($DomainJoined -eq $false)) { Write-SelfXLog "Action '$($Action.Id)' is not shown: it needs a domain or hybrid joined device."; continue }
				If(($Action.Requires -eq 'EntraJoined') -and ($EntraJoined -eq $false)) { Write-SelfXLog "Action '$($Action.Id)' is not shown: it needs a device joined to Microsoft Entra ID."; continue }
				$Action
			}
	}
$SelfX_Needs_Domain = @(@($Global:SelfX_Quick_Actions) + @($Global:SelfX_Detailed_Actions) | Where-Object { $_.Requires -eq 'DomainJoined' }).Count -gt 0
$SelfX_Domain_Joined = $null
If($SelfX_Needs_Domain)
	{
		Try { $SelfX_Domain_Joined = [bool](Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction Stop).PartOfDomain }
		Catch { Write-SelfXLog "Domain membership could not be read: $($_.Exception.Message)" 'Warning' }
	}
$SelfX_Needs_Entra = @(@($Global:SelfX_Quick_Actions) + @($Global:SelfX_Detailed_Actions) | Where-Object { $_.Requires -eq 'EntraJoined' }).Count -gt 0
$SelfX_Entra_Joined = $null
If($SelfX_Needs_Entra -and $Global:SelfX_Native)
	{
		$SelfX_Entra_State = [SelfX.SelfXNative]::GetEntraJoinState()
		If($SelfX_Entra_State -ge 0) { $SelfX_Entra_Joined = ($SelfX_Entra_State -eq 1) }
		Else { Write-SelfXLog 'The state of the device in Microsoft Entra ID could not be read.' 'Warning' }
	}
$Global:SelfX_Quick_Actions = @(Select-SelfXRequirementActions $Global:SelfX_Quick_Actions $SelfX_Domain_Joined $SelfX_Entra_Joined)
$Global:SelfX_Detailed_Actions = @(Select-SelfXRequirementActions $Global:SelfX_Detailed_Actions $SelfX_Domain_Joined $SelfX_Entra_Joined)
# Mode from Windows (SelfXEnvironment.ps1): on Windows Server and other session hosts (TerminalServer) only actions classified
# <TerminalServer>Show</TerminalServer> are shown; they affect only the own session or profile. The service refuses the other
# System actions for every caller, so hiding them here keeps the list clear; it is not the security boundary.
$Global:SelfX_Environment = Get-SelfXEnvironmentMode
If(-not $Global:SelfX_Environment.Valid) { Write-SelfXLog "The product type of Windows cannot be read; SelfX works as on a terminal server." 'Warning' }
Function Select-SelfXEnvironmentActions
	{
		param($Actions, [string]$Mode)
		foreach($Action in $Actions)
			{
				If(-not (Test-SelfXEntryInEnvironment $Mode $Action.Environment)) { Write-SelfXLog "Action '$($Action.Id)' is not shown: it belongs to another mode (Environment)."; continue }
				If(Test-SelfXShownInEnvironment $Mode $Action.TerminalServer) { $Action; continue }
				Write-SelfXLog "Action '$($Action.Id)' is not shown: it is not classified TerminalServer Show (terminal server)."
			}
	}
$Global:SelfX_Quick_Actions = @(Select-SelfXEnvironmentActions $Global:SelfX_Quick_Actions $Global:SelfX_Environment.Mode)
$Global:SelfX_Detailed_Actions = @(Select-SelfXEnvironmentActions $Global:SelfX_Detailed_Actions $Global:SelfX_Environment.Mode)
# Repairs of the device status: with TerminalServer only those classified TerminalServer="Show" in Health_Config.xml. The health
# collection clears the others too; this second check also covers a status cache written before the mode was changed.
$Global:SelfX_RemediationClassification = Get-SelfXRemediationClassification -HealthConfigPath (Get-SelfXConfigPath -Name 'Health_Config.xml' -CodeRoot $Current_Folder)
# R4-R2: checks switched off by the policy or Health_Config.xml (IME, Defender, BitLocker). Their rows are dropped from the status cache, which
# may still hold them from the last full check before the switch (SystemInfo.ps1, Get-SelfXHealthSwitchedOff).
$Global:SelfX_HealthSwitchedOff = @(Get-SelfXHealthSwitchedOff -Path (Get-SelfXConfigPath -Name 'Health_Config.xml' -CodeRoot $Current_Folder) -Policy $Global:SelfX_Policy)
If($Global:SelfX_HealthSwitchedOff.Count) { Write-SelfXLog "Device status: switched-off checks are not shown, also not from the status cache: $($Global:SelfX_HealthSwitchedOff -join ', ')." }
# R4-R: one line per start with the number of repairs that the policy blocks (script names of the installed catalog only).
$Policy_BlockedRepairs = @(@($Global:SelfX_PolicyBlockedScripts) | Where-Object { $Global:SelfX_RemediationClassification.ContainsKey("$_".ToLowerInvariant()) } | Sort-Object)
If($Policy_BlockedRepairs.Count -gt 0) { Write-SelfXLog "Policy: $($Policy_BlockedRepairs.Count) repair(s) of the device status are not offered (blocked script): $($Policy_BlockedRepairs -join ', ')." }
# Mode TerminalServer: the device status and the server rows describe the server, not the place of work of the user.
# TerminalServer_Health (Off or AdminOnly) decides about the device status; normal users see only rows of the class User. The service
# checks the device status on its own (HEALTH, STATUS); the rest is collected with the rights of the user, so hiding it keeps the view
# and the ticket lean, it is not a security boundary.
$Global:SelfX_HealthAccess = ConvertTo-SelfXHealthAccess $Global:SelfX_Environment.Mode (Get-SelfXText 'TerminalServer_Health' '')
$Global:SelfX_View = Get-SelfXViewScope -Mode $Global:SelfX_Environment.Mode -HealthAccess $Global:SelfX_HealthAccess -IsAdmin (Test-SelfXElevatedAdministrator)
If($Global:SelfX_View.TerminalServer) { Write-SelfXLog "Terminal server: device status $(If($Global:SelfX_View.Health) { 'shown' } Else { 'not shown' }) (TerminalServer_Health $($Global:SelfX_HealthAccess)), server rows $(If($Global:SelfX_View.ServerRows) { 'shown' } Else { 'not shown' })." }

# The version of the code: ToolVersion of SelfX.Code.json in the install folder (Tool_Config.xml no longer carries it; an old Tool_Version
# element there is ignored). Display only: a missing or unreadable list shows '?' and is logged, it never stops the window.
# Same rules as Get-TrayToolVersion in SelfX_Tray.ps1 (pattern, limit of 1 MB; that one returns '' where this one returns $null): keep both alike.
# Test-TrayUpdateNotice.ps1 compares them.
Function Get-SelfXToolVersion
	{
		param([string]$InstallFolder)
		Try
			{
				$ListPath = Join-Path $InstallFolder 'SelfX.Code.json'
				$Item = Get-Item -LiteralPath $ListPath -Force -ErrorAction Stop
				If($Item.PSIsContainer -or $Item.Length -gt 1048576) { return $null }
				$Version = "$((Get-Content -LiteralPath $ListPath -Raw | ConvertFrom-Json).ToolVersion)".Trim()
				If($Version -match '^[0-9A-Za-z.\-]{1,30}\z') { return $Version }
			}
		Catch { Write-SelfXLog "The version was not read from SelfX.Code.json ($($_.Exception.GetType().Name))." Warning }
		return $null
	}
$Tool_Version = Get-SelfXToolVersion $Current_Folder
If(-not $Tool_Version)
	{
		$Tool_Version = '?'
		Write-SelfXLog 'The version could not be read from SelfX.Code.json.' 'Warning'
	}
Write-SelfXLog "SelfX $Tool_Version opened: language $($SelfX_UI_Language.Culture) (setting $Global:SelfX_Language_Setting), page '$Page'."
$Tool_Name = Get-SelfXText "Tool_Name" "SelfX Service"
# Hint before a disruptive action when the own session looks busy (presentation, full screen, quiet time); only a text, nothing is blocked.
$Global:SelfX_DisturbWarning = (Get-SelfXText "Disturb_Warning" "True") -ne 'False'
$Support_Phone_number = Get-SelfXText "Support_Phone_number" ""
# Show_Support_Phone = False hides every phone number of the help window (the global one and the one of an assignment).
$Global:SelfX_ShowSupportPhone = (Get-SelfXText "Show_Support_Phone" "True") -ne 'False'
# Support e-mail and ticket recipient only from the configuration (TicketSend.ps1, Get-SelfXSupportContact): Ticket_Mail empty =
# Support_Mail. On a terminal server TerminalServer_Support_Mail replaces both (also in the help window) and the ticket routing is not used.
$Global:SelfX_Support = Get-SelfXSupportContact -Mode $Global:SelfX_Environment.Mode -SupportMail (Get-SelfXText "Support_Mail" "") -TicketMail (Get-SelfXText "Ticket_Mail" "") -TerminalServerMail (Get-SelfXText "TerminalServer_Support_Mail" "")
If(-not $Global:SelfX_Support.Valid) { Write-SelfXLog "Terminal server: TerminalServer_Support_Mail is not one plain e-mail address; Support_Mail and Ticket_Mail are used, without ticket routing." 'Warning' }
$Support_Mail = $Global:SelfX_Support.SupportMail
# Ticket by e-mail (off by default)
$Ticket_Mail = $Global:SelfX_Support.TicketMail
$Ticket_Tag = (Get-SelfXText "Ticket_Subject_Tag" "SelfX").Trim()
$Ticket_Available = ((Get-SelfXText "Ticket_Enabled" "False") -eq 'True') -and (Test-SelfXTicketAddress $Ticket_Mail)
# Routing of the assignments (Ticket_Config.xml); a file that cannot be used leaves the default recipient
$Ticket_Routing = $null
If($Ticket_Available -and $Global:SelfX_Support.UseRouting)
	{
		Try
			{
				$Ticket_Routing = Read-SelfXTicketConfig -Path (Get-SelfXConfigPath -Name 'Ticket_Config.xml' -CodeRoot $Current_Folder)
				foreach($Ticket_Error in $Ticket_Routing.Errors) { Write-SelfXLog "Ticket_Config.xml: $Ticket_Error" 'Warning' }
			}
		Catch { Write-SelfXLog "Ticket_Config.xml could not be read: $($_.Exception.Message)" 'Warning' }
	}
# Contact of the help window, recipient of the ticket and recipient of the device logs e-mail (TicketSend.ps1, Get-SelfXHelpContact and
# Get-SelfXResponsibleTarget): all three name the same address. With the ticket on: the address of the device in the registry, the
# assignment of the device (with its phone and hours), otherwise Ticket_Mail (empty = Support_Mail) with the global Support_Phone_number and
# Support_Hours. With the ticket off: Support_Mail. On a terminal server UseRouting is off, so it stays the fixed address of
# Get-SelfXSupportContact. Determined again each time the help window, the ticket, Copilot Chat ("No") or the device logs e-mail opens, so
# that a group tag or an address set later through Intune applies without a restart of SelfX.
Function Update-SelfXHelpContact
	{
		$Hours = Get-SelfXText "Support_Hours" ""
		Try { $Contact = Get-SelfXHelpContact -Contact $Global:SelfX_Support -TicketAvailable $Ticket_Available -Routing $Ticket_Routing -Phone $Support_Phone_number -Hours $Hours }
		Catch
			{
				# The values of the device cannot be read: everything uses the default recipient of the ticket (Ticket_Mail, with the ticket
				# off Support_Mail), the same as without a matching assignment.
				Write-SelfXLog "The assignment of the device could not be determined: $($_.Exception.Message)" 'Warning'
				$No_Device = [pscustomobject]@{ GroupTag = ''; Category = ''; OU = ''; Mail = ''; Cc = '' }
				$Contact = Get-SelfXHelpContact -Contact $Global:SelfX_Support -TicketAvailable $Ticket_Available -Routing $null -DeviceValues $No_Device -Phone $Support_Phone_number -Hours $Hours
			}
		$Previous = $Global:SelfX_HelpContact
		$Changed = ($null -eq $Previous) -or ("$($Previous.Source)|$($Previous.Unit)|$($Previous.Mail)" -cne "$($Contact.Source)|$($Contact.Unit)|$($Contact.Mail)")
		If($Changed -and $Contact.Organization) { Write-SelfXLog "Help window: assignment of the device: $(ConvertTo-SelfXTicketAssignmentText -Unit $Contact.Unit -Source $Contact.Source)." }
		ElseIf($Changed -and $null -ne $Previous) { Write-SelfXLog "Help window: no assignment of the device any more, default recipient." }
		If($Global:SelfX_ShowSupportPhone -eq $False -and $Contact.PSObject.Properties['Phone']) { $Contact.Phone = '' }
		$Global:SelfX_HelpContact = $Contact
		# Recipient of the device logs e-mail: the same address as the ticket (with the ticket off Support_Mail).
		$Script:Report_Mail = $Contact.ReportMail
		return $Contact
	}
$Global:SelfX_HelpContact = $null
$Report_Mail = ''
$null = Update-SelfXHelpContact
# Publisher of the package ("Provided by {0}" in the help and about windows; SupportLinks.ps1). Off when Provider_Name is empty.
$Provider = Get-SelfXProviderSettings -Name (Get-SelfXText "Provider_Name" "") -Url (Get-SelfXText "Provider_Url" "")
foreach($Provider_Warning in $Provider.Warnings) { Write-SelfXLog $Provider_Warning 'Warning' }
# Company wiki (off by default): the button opens the configured https address in the web browser (SupportLinks.ps1)
$Wiki = Get-SelfXWikiSettings -Enabled (Get-SelfXText "Wiki_Enabled" "False") -Url (Get-SelfXText "Wiki_Url" "") -Name (Get-SelfXText "Wiki_Name" "")
foreach($Wiki_Warning in $Wiki.Warnings) { Write-SelfXLog $Wiki_Warning 'Warning' }
# Support agent (off by default): SelfX builds the link from the agent ID and only opens it; nothing is sent or copied (SupportLinks.ps1).
# Independent of Copilot_Enabled, which is about the text that SelfX prepares for Copilot Chat. A policy can only switch the agent off.
$Support_Agent = Get-SelfXSupportAgent -Mode $Global:SelfX_Environment.Mode -Value (Get-SelfXText "Support_Agent" "")
If($Support_Agent.State -ceq 'Invalid') { Write-SelfXLog 'Support_Agent is not the ID of an agent: the support agent is not offered.' 'Warning' }
ElseIf($Support_Agent.State -ceq 'TerminalServer') { Write-SelfXLog 'Terminal server: the support agent is not offered (Support_Agent is ignored).' 'Warning' }
# Setting of earlier versions: read only for this one warning at the start, never used and never logged.
If(Get-SelfXText "Support_Teams" "") { Write-SelfXLog 'Support_Teams is ignored: SelfX opens no Teams chat any more. Remove the setting from Tool_Config.xml.' 'Warning' }
# Hand-over to Copilot Chat (off by default): only an https address from the configuration is opened, the user pastes the text
$Copilot_Url = (Get-SelfXText "Copilot_Url" "https://copilot.cloud.microsoft").Trim()
# Availability from one place (CopilotPrompt.ps1): never on a terminal server (only mode Client), the text would describe a server for many
# users and carry its facts to Copilot Chat. TerminalServer_Copilot accepts only Off.
$Copilot_State = Get-SelfXCopilotAvailability -Mode $Global:SelfX_Environment.Mode -Enabled (Get-SelfXText "Copilot_Enabled" "False") -Url $Copilot_Url -TerminalServerCopilot (Get-SelfXText "TerminalServer_Copilot" "Off")
$Copilot_Available = [bool]$Copilot_State.Available
foreach($Copilot_Warning in $Copilot_State.Warnings) { Write-SelfXLog $Copilot_Warning 'Warning' }
If((Get-SelfXText "Copilot_Enabled" "False") -eq 'True')
	{
		If($Copilot_State.Reason -ceq 'TerminalServer') { Write-SelfXLog 'Terminal server: Copilot Chat is not offered (Copilot_Enabled is ignored).' 'Warning' }
		ElseIf($Copilot_State.Reason -ceq 'Url') { Write-SelfXLog 'Copilot_Url is not a valid https address: the Copilot Chat button is not shown.' 'Warning' }
	}
$Copilot_Audience = If((Get-SelfXText "Copilot_Audience" "User") -eq 'Admin') { 'Admin' } Else { 'User' }
$Copilot_AppNames = (Get-SelfXText "Copilot_Include_AppNames" "True") -eq 'True'
# Optional: empty the clipboard after a time, if the text of this copy is still on it (off by default)
$Copilot_ClearClipboard = (Get-SelfXText "Copilot_Clear_Clipboard" "False") -eq 'True'
$Copilot_ClearSetting = ConvertTo-SelfXClipboardClearSeconds (Get-SelfXText "Copilot_Clear_Clipboard_Seconds" "180")
$Copilot_ClearSeconds = $Copilot_ClearSetting.Seconds
If($Copilot_ClearClipboard -and -not $Copilot_ClearSetting.Valid) { Write-SelfXLog 'Copilot_Clear_Clipboard_Seconds is not a whole number from 30 to 600: 180 seconds are used.' 'Warning' }
$Run_Solution_Text = Get-SelfXString 'Warning_Click_Run_Solution_Text'
$Service_Running_Text = Get-SelfXString 'Service_Running_Text'
$Service_Unavailable_Text = Get-SelfXString 'Service_Unavailable_Text'
$Service_Busy_Text = Get-SelfXString 'Service_Busy_Text'
$Service_OtherSessions_Text = Get-SelfXString 'Service_OtherSessions_Text'
$Global:SysInfo_Texts = Get-SelfXSystemInfoTexts
$SysInfo_Test_Host = Get-SelfXText "SystemInfo_Internet_Test_Host" "www.msftconnecttest.com"
$SysInfo_Test_Port = [int](Get-SelfXText "SystemInfo_Internet_Test_Port" "80")
$SysInfo_Drive_Paths = ((Get-SelfXText "SystemInfo_Drive_Paths" "False") -eq "True")

# Icons (Segoe Fluent Icons / Segoe MDL2 Assets) of the categories, status checks and information sections
$Global:SelfX_CategoryGlyphs = @{ Teams = 0xE8BD; Office = 0xE8A5; OneDrive = 0xE753; Outlook = 0xE715; Device = 0xE7F4; Intune = 0xE821; Browser = 0xE774; Store = 0xE719 }
$Global:SelfX_HealthGlyphs = @{ IME = 0xE821; Defender = 0xEA18; Compliance = 0xE9D5; Applications = 0xE71D; Disk = 0xEDA2; BitLocker = 0xE72E; SecureBoot = 0xEB95
	PendingReboot = 0xE777; Updates = 0xE895; SearchIndex = 0xE721; Service = 0xE713; Custom = 0xE9D9; Collection = 0xE7BA }
$Global:SelfX_InfoGlyphs = @{}
# Category names are the localized labels of SystemInfo.ps1 (defaults overlaid with the language file).
Set-SelfXInfoText $Global:SysInfo_Texts
foreach($Pair in @(@('Category_Device', 0xE7F4), @('Category_Windows', 0xE770), @('Category_User', 0xE77B), @('Category_Network', 0xE701), @('Category_Report', 0xE9F9)))
	{
		$Global:SelfX_InfoGlyphs[[string](Get-SelfXInfoText $Pair[0])] = [string][char]$Pair[1]
	}

#******************************************************************************
# Shared styles of the main window and the dialogs (colors come from the theme dictionary)
#******************************************************************************
$Global:SelfX_StylesXaml = @'
    <!-- Design tokens (constant text; colors, the type ramp and minimum sizes come from the theme dictionary of Branding.ps1) -->
    <CornerRadius x:Key="RadiusPage">16,0,0,0</CornerRadius>
    <CornerRadius x:Key="RadiusCard">14</CornerRadius>
    <CornerRadius x:Key="RadiusControl">8</CornerRadius>
    <CornerRadius x:Key="RadiusFocus">10</CornerRadius>
    <CornerRadius x:Key="RadiusPill">20</CornerRadius>
    <CornerRadius x:Key="RadiusPillFocus">24</CornerRadius>
    <Thickness x:Key="StrokeThickness">1</Thickness>
    <FontFamily x:Key="Icons">Segoe Fluent Icons, Segoe MDL2 Assets</FontFamily>
    <!-- Keyboard focus: two rings (outer 2 px, inner 1 px) in colors of their own, independent of accent and branding. The ring is
         drawn 4 pixels outside the element in the adorner layer. Inside a ScrollViewer that layer belongs to the ScrollContentPresenter,
         which cuts at its edge: content of a ScrollViewer keeps 4 pixels to the edge (the ScrollViewer gives them back with -4). -->
    <Style x:Key="SelfXFocus">
      <Setter Property="Control.Template">
        <Setter.Value>
          <ControlTemplate>
            <Border Margin="-4" CornerRadius="{StaticResource RadiusFocus}" BorderThickness="2" BorderBrush="{DynamicResource FocusOuter}" SnapsToDevicePixels="True">
              <Border CornerRadius="{StaticResource RadiusControl}" BorderThickness="1" BorderBrush="{DynamicResource FocusInner}"/>
            </Border>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <!-- The same two rings, round for elements with round ends (problem chips). -->
    <Style x:Key="SelfXFocusPill">
      <Setter Property="Control.Template">
        <Setter.Value>
          <ControlTemplate>
            <Border Margin="-4" CornerRadius="{StaticResource RadiusPillFocus}" BorderThickness="2" BorderBrush="{DynamicResource FocusOuter}" SnapsToDevicePixels="True">
              <Border CornerRadius="{StaticResource RadiusPill}" BorderThickness="1" BorderBrush="{DynamicResource FocusInner}"/>
            </Border>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style TargetType="TextBox">
      <Setter Property="FocusVisualStyle" Value="{StaticResource SelfXFocus}"/>
    </Style>
    <Style x:Key="Glyph" TargetType="TextBlock">
      <Setter Property="FontFamily" Value="{StaticResource Icons}"/>
      <Setter Property="VerticalAlignment" Value="Center"/>
      <Setter Property="HorizontalAlignment" Value="Center"/>
    </Style>
    <!-- Running state: a turning symbol, or a resting clock when Windows has animations off or the high contrast mode is on.
         The animation sets the whole RenderTransform to one fixed RotateTransform per frame (24 frames of 15 degrees) and never changes a
         transform in place. WPF can start it while a row is drawn again and the style is not applied yet; an animation of the angle
         of the transform then met a frozen transform and ended the window (3.1.0). -->
    <Style x:Key="BusyGlyph" TargetType="TextBlock" BasedOn="{StaticResource Glyph}">
      <Setter Property="Text" Value="&#xE916;"/>
      <Setter Property="RenderTransformOrigin" Value="0.5,0.5"/>
      <Style.Triggers>
        <MultiDataTrigger>
          <MultiDataTrigger.Conditions>
            <Condition Binding="{Binding Path=(SystemParameters.ClientAreaAnimation)}" Value="True"/>
            <Condition Binding="{Binding Path=(SystemParameters.HighContrast)}" Value="False"/>
            <Condition Binding="{Binding IsVisible, RelativeSource={RelativeSource Self}}" Value="True"/>
          </MultiDataTrigger.Conditions>
          <Setter Property="Text" Value="&#xE895;"/>
          <MultiDataTrigger.EnterActions>
            <BeginStoryboard Name="BusySpin">
              <Storyboard>
                <ObjectAnimationUsingKeyFrames Storyboard.TargetProperty="RenderTransform" Duration="0:0:1.2" RepeatBehavior="Forever">
                  <DiscreteObjectKeyFrame KeyTime="0:0:0"><DiscreteObjectKeyFrame.Value><RotateTransform Angle="0"/></DiscreteObjectKeyFrame.Value></DiscreteObjectKeyFrame>
                  <DiscreteObjectKeyFrame KeyTime="0:0:0.05"><DiscreteObjectKeyFrame.Value><RotateTransform Angle="15"/></DiscreteObjectKeyFrame.Value></DiscreteObjectKeyFrame>
                  <DiscreteObjectKeyFrame KeyTime="0:0:0.1"><DiscreteObjectKeyFrame.Value><RotateTransform Angle="30"/></DiscreteObjectKeyFrame.Value></DiscreteObjectKeyFrame>
                  <DiscreteObjectKeyFrame KeyTime="0:0:0.15"><DiscreteObjectKeyFrame.Value><RotateTransform Angle="45"/></DiscreteObjectKeyFrame.Value></DiscreteObjectKeyFrame>
                  <DiscreteObjectKeyFrame KeyTime="0:0:0.2"><DiscreteObjectKeyFrame.Value><RotateTransform Angle="60"/></DiscreteObjectKeyFrame.Value></DiscreteObjectKeyFrame>
                  <DiscreteObjectKeyFrame KeyTime="0:0:0.25"><DiscreteObjectKeyFrame.Value><RotateTransform Angle="75"/></DiscreteObjectKeyFrame.Value></DiscreteObjectKeyFrame>
                  <DiscreteObjectKeyFrame KeyTime="0:0:0.3"><DiscreteObjectKeyFrame.Value><RotateTransform Angle="90"/></DiscreteObjectKeyFrame.Value></DiscreteObjectKeyFrame>
                  <DiscreteObjectKeyFrame KeyTime="0:0:0.35"><DiscreteObjectKeyFrame.Value><RotateTransform Angle="105"/></DiscreteObjectKeyFrame.Value></DiscreteObjectKeyFrame>
                  <DiscreteObjectKeyFrame KeyTime="0:0:0.4"><DiscreteObjectKeyFrame.Value><RotateTransform Angle="120"/></DiscreteObjectKeyFrame.Value></DiscreteObjectKeyFrame>
                  <DiscreteObjectKeyFrame KeyTime="0:0:0.45"><DiscreteObjectKeyFrame.Value><RotateTransform Angle="135"/></DiscreteObjectKeyFrame.Value></DiscreteObjectKeyFrame>
                  <DiscreteObjectKeyFrame KeyTime="0:0:0.5"><DiscreteObjectKeyFrame.Value><RotateTransform Angle="150"/></DiscreteObjectKeyFrame.Value></DiscreteObjectKeyFrame>
                  <DiscreteObjectKeyFrame KeyTime="0:0:0.55"><DiscreteObjectKeyFrame.Value><RotateTransform Angle="165"/></DiscreteObjectKeyFrame.Value></DiscreteObjectKeyFrame>
                  <DiscreteObjectKeyFrame KeyTime="0:0:0.6"><DiscreteObjectKeyFrame.Value><RotateTransform Angle="180"/></DiscreteObjectKeyFrame.Value></DiscreteObjectKeyFrame>
                  <DiscreteObjectKeyFrame KeyTime="0:0:0.65"><DiscreteObjectKeyFrame.Value><RotateTransform Angle="195"/></DiscreteObjectKeyFrame.Value></DiscreteObjectKeyFrame>
                  <DiscreteObjectKeyFrame KeyTime="0:0:0.7"><DiscreteObjectKeyFrame.Value><RotateTransform Angle="210"/></DiscreteObjectKeyFrame.Value></DiscreteObjectKeyFrame>
                  <DiscreteObjectKeyFrame KeyTime="0:0:0.75"><DiscreteObjectKeyFrame.Value><RotateTransform Angle="225"/></DiscreteObjectKeyFrame.Value></DiscreteObjectKeyFrame>
                  <DiscreteObjectKeyFrame KeyTime="0:0:0.8"><DiscreteObjectKeyFrame.Value><RotateTransform Angle="240"/></DiscreteObjectKeyFrame.Value></DiscreteObjectKeyFrame>
                  <DiscreteObjectKeyFrame KeyTime="0:0:0.85"><DiscreteObjectKeyFrame.Value><RotateTransform Angle="255"/></DiscreteObjectKeyFrame.Value></DiscreteObjectKeyFrame>
                  <DiscreteObjectKeyFrame KeyTime="0:0:0.9"><DiscreteObjectKeyFrame.Value><RotateTransform Angle="270"/></DiscreteObjectKeyFrame.Value></DiscreteObjectKeyFrame>
                  <DiscreteObjectKeyFrame KeyTime="0:0:0.95"><DiscreteObjectKeyFrame.Value><RotateTransform Angle="285"/></DiscreteObjectKeyFrame.Value></DiscreteObjectKeyFrame>
                  <DiscreteObjectKeyFrame KeyTime="0:0:1"><DiscreteObjectKeyFrame.Value><RotateTransform Angle="300"/></DiscreteObjectKeyFrame.Value></DiscreteObjectKeyFrame>
                  <DiscreteObjectKeyFrame KeyTime="0:0:1.05"><DiscreteObjectKeyFrame.Value><RotateTransform Angle="315"/></DiscreteObjectKeyFrame.Value></DiscreteObjectKeyFrame>
                  <DiscreteObjectKeyFrame KeyTime="0:0:1.1"><DiscreteObjectKeyFrame.Value><RotateTransform Angle="330"/></DiscreteObjectKeyFrame.Value></DiscreteObjectKeyFrame>
                  <DiscreteObjectKeyFrame KeyTime="0:0:1.15"><DiscreteObjectKeyFrame.Value><RotateTransform Angle="345"/></DiscreteObjectKeyFrame.Value></DiscreteObjectKeyFrame>
                </ObjectAnimationUsingKeyFrames>
              </Storyboard>
            </BeginStoryboard>
          </MultiDataTrigger.EnterActions>
          <MultiDataTrigger.ExitActions><StopStoryboard BeginStoryboardName="BusySpin"/></MultiDataTrigger.ExitActions>
        </MultiDataTrigger>
      </Style.Triggers>
    </Style>
    <Style TargetType="ToolTip">
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ToolTip">
            <Border Background="{DynamicResource Surface}" BorderBrush="{DynamicResource StrokeStrong}" BorderThickness="{StaticResource StrokeThickness}" CornerRadius="{StaticResource RadiusControl}" Padding="12,8" MaxWidth="360">
              <TextBlock Text="{Binding Content, RelativeSource={RelativeSource TemplatedParent}}" TextWrapping="Wrap" FontSize="{DynamicResource FontCaption}" Foreground="{DynamicResource TextPrimary}"/>
            </Border>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="Card" TargetType="Border">
      <Setter Property="Background" Value="{DynamicResource Surface}"/>
      <Setter Property="BorderBrush" Value="{DynamicResource Stroke}"/>
      <Setter Property="BorderThickness" Value="{StaticResource StrokeThickness}"/>
      <Setter Property="CornerRadius" Value="{StaticResource RadiusCard}"/>
    </Style>
    <Style x:Key="BaseButton" TargetType="Button">
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Padding" Value="16,8"/>
      <Setter Property="MinHeight" Value="{DynamicResource HitMin}"/>
      <Setter Property="Foreground" Value="{DynamicResource TextPrimary}"/>
      <Setter Property="Background" Value="{DynamicResource SurfaceAlt}"/>
      <Setter Property="BorderBrush" Value="{DynamicResource StrokeStrong}"/>
      <Setter Property="BorderThickness" Value="{StaticResource StrokeThickness}"/>
      <Setter Property="FocusVisualStyle" Value="{StaticResource SelfXFocus}"/>
      <Setter Property="ToolTipService.InitialShowDelay" Value="350"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border Name="Bd" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}"
                    BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="{StaticResource RadiusControl}" Padding="{TemplateBinding Padding}">
              <ContentPresenter HorizontalAlignment="{TemplateBinding HorizontalContentAlignment}" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="Bd" Property="Opacity" Value="0.85"/></Trigger>
              <Trigger Property="IsPressed" Value="True"><Setter TargetName="Bd" Property="Opacity" Value="0.7"/></Trigger>
              <Trigger Property="IsEnabled" Value="False"><Setter TargetName="Bd" Property="Opacity" Value="0.45"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <!-- "Start", repairs and "Fix all": area in Brand_Run_Button_Color (else the accent), a border that stands out on every surface. -->
    <Style x:Key="PrimaryButton" TargetType="Button" BasedOn="{StaticResource BaseButton}">
      <Setter Property="Background" Value="{DynamicResource RunButton}"/>
      <Setter Property="BorderBrush" Value="{DynamicResource RunButtonBorder}"/>
      <Setter Property="Foreground" Value="{DynamicResource RunButtonFg}"/>
      <Setter Property="MinHeight" Value="{DynamicResource HitComfort}"/>
    </Style>
    <Style x:Key="IconButton" TargetType="Button" BasedOn="{StaticResource BaseButton}">
      <Setter Property="Background" Value="Transparent"/>
      <Setter Property="BorderBrush" Value="Transparent"/>
      <Setter Property="Width" Value="40"/>
      <Setter Property="Height" Value="40"/>
      <Setter Property="MinHeight" Value="0"/>
      <Setter Property="Padding" Value="0"/>
      <Setter Property="HorizontalContentAlignment" Value="Center"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border Name="Bd" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="{StaticResource RadiusControl}">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="Bd" Property="Background" Value="{DynamicResource HoverBg}"/></Trigger>
              <Trigger Property="IsPressed" Value="True"><Setter TargetName="Bd" Property="Background" Value="{DynamicResource SelectedBg}"/></Trigger>
              <Trigger Property="IsEnabled" Value="False"><Setter TargetName="Bd" Property="Opacity" Value="0.4"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="OutlineIconButton" TargetType="Button" BasedOn="{StaticResource IconButton}">
      <Setter Property="Background" Value="{DynamicResource SurfaceAlt}"/>
      <Setter Property="BorderBrush" Value="{DynamicResource StrokeStrong}"/>
      <Setter Property="BorderThickness" Value="{StaticResource StrokeThickness}"/>
    </Style>
    <Style x:Key="AccentIconButton" TargetType="Button" BasedOn="{StaticResource BaseButton}">
      <Setter Property="Width" Value="40"/>
      <Setter Property="Height" Value="40"/>
      <Setter Property="MinHeight" Value="0"/>
      <Setter Property="Padding" Value="0"/>
      <Setter Property="Background" Value="{DynamicResource RunButton}"/>
      <Setter Property="BorderBrush" Value="{DynamicResource RunButtonBorder}"/>
      <Setter Property="Foreground" Value="{DynamicResource RunButtonFg}"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border Name="Bd" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="20">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="Bd" Property="Opacity" Value="0.85"/></Trigger>
              <Trigger Property="IsPressed" Value="True"><Setter TargetName="Bd" Property="Opacity" Value="0.7"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <!-- The one recommendation of a page ("Have a look now"): area in the accent, a border that stands out on every surface. -->
    <Style x:Key="AccentButton" TargetType="Button" BasedOn="{StaticResource BaseButton}">
      <Setter Property="Background" Value="{DynamicResource Accent}"/>
      <Setter Property="BorderBrush" Value="{DynamicResource PrimaryBorder}"/>
      <Setter Property="Foreground" Value="{DynamicResource AccentFg}"/>
      <Setter Property="MinHeight" Value="{DynamicResource HitComfort}"/>
    </Style>
    <!-- Problem chip: only fills the search, it never starts anything. Selected (search = its text): SelectedBg, bold, border in AccentText. -->
    <Style x:Key="ChipButton" TargetType="Button" BasedOn="{StaticResource BaseButton}">
      <Setter Property="FocusVisualStyle" Value="{StaticResource SelfXFocusPill}"/>
      <Setter Property="Margin" Value="0,0,8,8"/>
      <Setter Property="Padding" Value="16,6"/>
      <Setter Property="MinHeight" Value="{DynamicResource HitMin}"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border Name="Bd" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}"
                    CornerRadius="{StaticResource RadiusPill}" Padding="{TemplateBinding Padding}">
              <ContentPresenter VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="Bd" Property="Background" Value="{DynamicResource HoverBg}"/></Trigger>
              <Trigger Property="IsPressed" Value="True"><Setter TargetName="Bd" Property="Background" Value="{DynamicResource SelectedBg}"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <!-- Text button without an area ("What does this solution do?", "Show more solutions"): the hover area shows that it is a button. -->
    <Style x:Key="LinkButton" TargetType="Button" BasedOn="{StaticResource BaseButton}">
      <Setter Property="Background" Value="Transparent"/>
      <Setter Property="BorderBrush" Value="Transparent"/>
      <Setter Property="Padding" Value="8,4"/>
      <Setter Property="HorizontalAlignment" Value="Left"/>
      <Style.Triggers>
        <Trigger Property="IsMouseOver" Value="True"><Setter Property="Background" Value="{DynamicResource HoverBg}"/></Trigger>
      </Style.Triggers>
    </Style>
    <Style x:Key="NavButton" TargetType="Button" BasedOn="{StaticResource BaseButton}">
      <Setter Property="Background" Value="Transparent"/>
      <Setter Property="BorderBrush" Value="Transparent"/>
      <Setter Property="Padding" Value="12,8"/>
      <Setter Property="MinHeight" Value="{DynamicResource HitComfort}"/>
      <Setter Property="HorizontalAlignment" Value="Stretch"/>
      <Setter Property="HorizontalContentAlignment" Value="Stretch"/>
      <Style.Triggers>
        <Trigger Property="IsMouseOver" Value="True"><Setter Property="Background" Value="{DynamicResource HoverBg}"/></Trigger>
      </Style.Triggers>
    </Style>
    <Style x:Key="ToolTile" TargetType="Button" BasedOn="{StaticResource BaseButton}">
      <Setter Property="MinWidth" Value="{DynamicResource ToolTileWidth}"/>
      <Setter Property="MaxWidth" Value="{DynamicResource ToolTileMaxWidth}"/>
      <Setter Property="MinHeight" Value="{DynamicResource ToolTileMinHeight}"/>
      <Setter Property="Margin" Value="0,0,12,12"/>
      <Setter Property="Padding" Value="8,12"/>
      <Setter Property="Background" Value="{DynamicResource Surface}"/>
      <Setter Property="HorizontalContentAlignment" Value="Center"/>
    </Style>
    <Style x:Key="NavItem" TargetType="RadioButton">
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Foreground" Value="{DynamicResource TextPrimary}"/>
      <Setter Property="Margin" Value="0,2"/>
      <Setter Property="MinHeight" Value="{DynamicResource HitComfort}"/>
      <Setter Property="FocusVisualStyle" Value="{StaticResource SelfXFocus}"/>
      <Setter Property="ToolTipService.InitialShowDelay" Value="350"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="RadioButton">
            <Border Name="Bd" Background="Transparent" CornerRadius="{StaticResource RadiusControl}" Padding="0,8">
              <Grid>
                <Rectangle Name="Ind" Width="3" Height="16" RadiusX="1.5" RadiusY="1.5" Fill="{DynamicResource PrimaryBorder}" HorizontalAlignment="Left" Visibility="Hidden"/>
                <ContentPresenter Margin="12,0,8,0" VerticalAlignment="Center"/>
              </Grid>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="Bd" Property="Background" Value="{DynamicResource HoverBg}"/></Trigger>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="Bd" Property="Background" Value="{DynamicResource SelectedBg}"/>
                <Setter TargetName="Ind" Property="Visibility" Value="Visible"/>
                <Setter Property="FontWeight" Value="SemiBold"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="Pill" TargetType="RadioButton">
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Margin" Value="0,0,8,8"/>
      <Setter Property="MinHeight" Value="{DynamicResource HitMin}"/>
      <Setter Property="Foreground" Value="{DynamicResource TextPrimary}"/>
      <Setter Property="FocusVisualStyle" Value="{StaticResource SelfXFocus}"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="RadioButton">
            <Border Name="Bd" CornerRadius="{StaticResource RadiusPill}" Padding="16,6" Background="{DynamicResource SurfaceAlt}" BorderBrush="{DynamicResource StrokeStrong}" BorderThickness="{StaticResource StrokeThickness}">
              <ContentPresenter TextElement.Foreground="{TemplateBinding Foreground}" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="Bd" Property="Background" Value="{DynamicResource HoverBg}"/></Trigger>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="Bd" Property="Background" Value="{DynamicResource Accent}"/>
                <Setter TargetName="Bd" Property="BorderBrush" Value="{DynamicResource PrimaryBorder}"/>
                <Setter Property="Foreground" Value="{DynamicResource AccentFg}"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="Switch" TargetType="CheckBox">
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="MinHeight" Value="{DynamicResource HitMin}"/>
      <Setter Property="Foreground" Value="{DynamicResource TextPrimary}"/>
      <Setter Property="FocusVisualStyle" Value="{StaticResource SelfXFocus}"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="CheckBox">
            <DockPanel Background="Transparent">
              <Border Name="Track" DockPanel.Dock="Left" Width="40" Height="20" CornerRadius="10" BorderThickness="{StaticResource StrokeThickness}"
                      BorderBrush="{DynamicResource TextSecondary}" Background="Transparent" VerticalAlignment="Center" Margin="0,0,10,0">
                <Ellipse Name="Knob" Width="12" Height="12" Margin="4,0" HorizontalAlignment="Left" Fill="{DynamicResource TextSecondary}"/>
              </Border>
              <ContentPresenter VerticalAlignment="Center"/>
            </DockPanel>
            <ControlTemplate.Triggers>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="Track" Property="Background" Value="{DynamicResource Accent}"/>
                <Setter TargetName="Track" Property="BorderBrush" Value="{DynamicResource PrimaryBorder}"/>
                <Setter TargetName="Knob" Property="HorizontalAlignment" Value="Right"/>
                <Setter TargetName="Knob" Property="Fill" Value="{DynamicResource AccentFg}"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style TargetType="ScrollBar">
      <Setter Property="Width" Value="10"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ScrollBar">
            <Grid Background="Transparent">
              <Track Name="PART_Track" IsDirectionReversed="True">
                <Track.Thumb>
                  <Thumb>
                    <Thumb.Template>
                      <ControlTemplate TargetType="Thumb">
                        <Border CornerRadius="3" Margin="3,2" Background="{DynamicResource ScrollThumb}"/>
                      </ControlTemplate>
                    </Thumb.Template>
                  </Thumb>
                </Track.Thumb>
              </Track>
            </Grid>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="SubText" TargetType="TextBlock">
      <Setter Property="Foreground" Value="{DynamicResource TextSecondary}"/>
      <Setter Property="TextWrapping" Value="Wrap"/>
    </Style>
    <Style x:Key="Caption" TargetType="TextBlock">
      <Setter Property="FontSize" Value="{DynamicResource FontCaption}"/>
      <Setter Property="TextWrapping" Value="Wrap"/>
    </Style>
    <Style x:Key="PageTitle" TargetType="TextBlock">
      <Setter Property="FontSize" Value="{DynamicResource FontTitle}"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="FontFamily" Value="Segoe UI Variable Display, Segoe UI"/>
      <Setter Property="TextWrapping" Value="Wrap"/>
      <Setter Property="AutomationProperties.HeadingLevel" Value="Level1"/>
    </Style>
    <Style x:Key="CardTitle" TargetType="TextBlock">
      <Setter Property="FontSize" Value="{DynamicResource FontBody}"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="TextWrapping" Value="Wrap"/>
      <Setter Property="AutomationProperties.HeadingLevel" Value="Level2"/>
    </Style>
    <!-- Buttons without a style of their own look like BaseButton (minimum size, focus ring, border with 3:1). -->
    <Style TargetType="Button" BasedOn="{StaticResource BaseButton}"/>
'@

# Item templates of the main window: action row, status card and information card.
$Global:SelfX_TemplatesXaml = @'
    <!-- Names of the list items for screen readers (B21). Without a name an item is read as the text of its data object ("@{Property=...}").
         ContentPresenter is the container that an ItemsControl makes for every item; the name and the help text come from the item. -->
    <Style x:Key="ActionItemContainer" TargetType="ContentPresenter">
      <Setter Property="AutomationProperties.Name" Value="{Binding Name}"/>
      <Setter Property="AutomationProperties.HelpText" Value="{Binding RowHelp}"/>
    </Style>
    <Style x:Key="CardItemContainer" TargetType="ContentPresenter">
      <Setter Property="AutomationProperties.Name" Value="{Binding ItemName}"/>
      <Setter Property="AutomationProperties.HelpText" Value="{Binding ItemHelp}"/>
    </Style>
    <Style x:Key="InfoCardItemContainer" TargetType="ContentPresenter">
      <Setter Property="AutomationProperties.Name" Value="{Binding Title}"/>
    </Style>
    <Style x:Key="InfoRowItemContainer" TargetType="ContentPresenter">
      <Setter Property="AutomationProperties.Name" Value="{Binding Property}"/>
      <Setter Property="AutomationProperties.HelpText" Value="{Binding Value}"/>
    </Style>
    <Style x:Key="StageItemContainer" TargetType="ContentPresenter">
      <Setter Property="AutomationProperties.Name" Value="{Binding Label}"/>
      <Setter Property="AutomationProperties.HelpText" Value="{Binding StateText}"/>
    </Style>
    <Style x:Key="FixAllRepairItemContainer" TargetType="ContentPresenter">
      <Setter Property="AutomationProperties.Name" Value="{Binding Name}"/>
      <Setter Property="AutomationProperties.HelpText" Value="{Binding What}"/>
    </Style>
    <Style x:Key="FixAllConsItemContainer" TargetType="ContentPresenter">
      <Setter Property="AutomationProperties.Name" Value="{Binding Name}"/>
      <Setter Property="AutomationProperties.HelpText" Value="{Binding Text}"/>
    </Style>
    <Style x:Key="FixAllBlockedItemContainer" TargetType="ContentPresenter">
      <Setter Property="AutomationProperties.Name" Value="{Binding Name}"/>
      <Setter Property="AutomationProperties.HelpText" Value="{Binding Reason}"/>
    </Style>

    <DataTemplate x:Key="ActionTemplate">
      <Border Name="Row" Style="{StaticResource Card}" Padding="16,14" Margin="0,0,0,10">
        <Grid>
          <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
          <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
          <Border Width="46" Height="46" CornerRadius="13" Background="{DynamicResource AccentSoft}" VerticalAlignment="Center">
            <TextBlock Style="{StaticResource Glyph}" Text="{Binding Glyph}" FontSize="20" Foreground="{DynamicResource AccentText}"/>
          </Border>
          <StackPanel Grid.Column="1" Margin="16,0,12,0" VerticalAlignment="Center">
            <TextBlock Text="{Binding Title}" Style="{StaticResource CardTitle}"/>
            <!-- Two lines at a text size of 100 %, the whole text with a larger text size (ShortTextMaxHeight, Set-SelfXTypeResources). -->
            <TextBlock Text="{Binding ShortExplanation}" Foreground="{DynamicResource TextSecondary}" Margin="0,4,0,0" TextWrapping="Wrap" TextTrimming="CharacterEllipsis" MaxHeight="{DynamicResource ShortTextMaxHeight}"/>
            <!-- Search only: the problems of the catalogue that fit the search and belong to this solution (SearchMatch, Get-SelfXOwnerRows). -->
            <TextBlock Name="SearchMatchText" Foreground="{DynamicResource TextSecondary}" Margin="0,4,0,0" TextWrapping="Wrap"><Run Text="{DynamicResource Str_Also_For}" FontWeight="SemiBold"/><Run Text=" "/><Run Text="{Binding SearchMatch, Mode=OneWay}"/></TextBlock>
            <!-- Action with the shield while the service does not answer: a lock and "Not possible right now: ..." (start button locked). -->
            <DockPanel Name="ServiceDownNote" Visibility="Collapsed" Margin="0,6,0,0">
              <TextBlock Style="{StaticResource Glyph}" Text="&#xE72E;" FontSize="13" VerticalAlignment="Top" Margin="0,3,8,0" Foreground="{DynamicResource TextSecondary}"/>
              <TextBlock Text="{Binding ServiceDownText}" TextWrapping="Wrap" Foreground="{DynamicResource TextSecondary}"/>
            </DockPanel>
            <!-- "What does this solution do?": opens the plain explanation in the row (no dialog). Texts only from the language files. -->
            <Button Name="InfoButton" Tag="Info" Style="{StaticResource LinkButton}" Margin="-8,4,0,0" AutomationProperties.Name="{Binding InfoShowName}">
              <StackPanel Orientation="Horizontal">
                <TextBlock Style="{StaticResource Glyph}" Text="&#xE946;" FontSize="{DynamicResource IconSmall}" Foreground="{DynamicResource InfoIcon}"/>
                <TextBlock Name="InfoButtonText" Text="{DynamicResource Str_Info_Show}" Margin="8,0,0,0" TextWrapping="Wrap"/>
              </StackPanel>
            </Button>
            <StackPanel Name="InfoPanel" Visibility="Collapsed" Margin="0,4,0,2">
              <TextBlock Text="{DynamicResource Str_Plain_What_Label}" FontWeight="SemiBold" TextWrapping="Wrap"/>
              <TextBlock Text="{Binding InfoWhat}" Foreground="{DynamicResource TextSecondary}" TextWrapping="Wrap" Margin="0,2,0,0"/>
              <TextBlock Name="InfoWhyLabel" Text="{DynamicResource Str_Plain_Why_Label}" FontWeight="SemiBold" TextWrapping="Wrap" Margin="0,8,0,0"/>
              <TextBlock Name="InfoWhyText" Text="{Binding InfoWhy}" Foreground="{DynamicResource TextSecondary}" TextWrapping="Wrap" Margin="0,2,0,0"/>
              <TextBlock Name="InfoMoreText" Text="{Binding InfoMore}" Foreground="{DynamicResource TextSecondary}" TextWrapping="Wrap" Margin="0,8,0,0"/>
              <TextBlock Name="AlsoForLabel" Text="{DynamicResource Str_Also_For}" FontWeight="SemiBold" TextWrapping="Wrap" Margin="0,8,0,0"/>
              <TextBlock Name="AlsoForText" Text="{Binding AlsoFor}" Foreground="{DynamicResource TextSecondary}" TextWrapping="Wrap" Margin="0,2,0,0"/>
            </StackPanel>
          </StackPanel>
          <StackPanel Grid.Column="2" Orientation="Horizontal" VerticalAlignment="Center">
            <TextBlock Name="CategoryText" Text="{Binding Category}" Foreground="{DynamicResource TextSecondary}" FontSize="{DynamicResource FontCaption}" VerticalAlignment="Center" Margin="0,0,10,0"/>
            <TextBlock Name="RunningText" Text="{DynamicResource Str_Action_Running}" Foreground="{DynamicResource AccentText}" FontSize="{DynamicResource FontCaption}" FontWeight="SemiBold" VerticalAlignment="Center" Margin="0,0,10,0" Visibility="Collapsed"
                       AutomationProperties.LiveSetting="Polite"/>
            <Border Name="Shield" Visibility="Collapsed" Background="Transparent" ToolTip="{DynamicResource Str_Shield}" Margin="0,0,6,0" Padding="4">
              <TextBlock Style="{StaticResource Glyph}" Text="&#xEA18;" FontSize="15" Foreground="{DynamicResource AccentText}"/>
            </Border>
            <!-- While the action runs: running symbol instead of the play icon (turning, or a clock without animations), button locked. -->
            <Button Name="RunButton" Tag="Run" Style="{StaticResource AccentIconButton}" ToolTip="{DynamicResource Str_Tooltip_Run}" AutomationProperties.Name="{Binding RunName}" ToolTipService.ShowOnDisabled="True">
              <Grid>
                <TextBlock Name="RunGlyph" Style="{StaticResource Glyph}" Text="&#xE768;" FontSize="14" Margin="2,0,0,0" Foreground="{DynamicResource RunButtonFg}"/>
                <TextBlock Name="RunSpin" Style="{StaticResource BusyGlyph}" FontSize="15" Foreground="{DynamicResource RunButtonFg}" Visibility="Collapsed"/>
              </Grid>
            </Button>
          </StackPanel>
          <Grid Grid.Row="1" Grid.ColumnSpan="3">
<!--__FLOW__-->
          </Grid>
        </Grid>
      </Border>
      <DataTemplate.Triggers>
        <DataTrigger Binding="{Binding Context}" Value="System"><Setter TargetName="Shield" Property="Visibility" Value="Visible"/></DataTrigger>
        <!-- A confirmation is open (in this or another row): every start button is locked until it is closed. -->
        <DataTrigger Binding="{Binding StartLocked}" Value="True">
          <Setter TargetName="RunButton" Property="IsEnabled" Value="False"/><Setter TargetName="RunButton" Property="Opacity" Value="0.45"/>
          <Setter TargetName="RunButton" Property="ToolTip" Value="{DynamicResource Str_Flow_Locked_Hint}"/><Setter TargetName="RunButton" Property="AutomationProperties.HelpText" Value="{DynamicResource Str_Flow_Locked_Hint}"/>
        </DataTrigger>
        <DataTrigger Binding="{Binding ServiceDown}" Value="True">
          <Setter TargetName="RunButton" Property="IsEnabled" Value="False"/><Setter TargetName="RunButton" Property="Opacity" Value="0.45"/><Setter TargetName="ServiceDownNote" Property="Visibility" Value="Visible"/>
        </DataTrigger>
<!--__FLOW_TRIGGERS__-->
        <DataTrigger Binding="{Binding InfoOpen}" Value="True">
          <Setter TargetName="InfoPanel" Property="Visibility" Value="Visible"/>
          <Setter TargetName="InfoButtonText" Property="Text" Value="{DynamicResource Str_Info_Hide}"/>
          <Setter TargetName="InfoButton" Property="AutomationProperties.Name" Value="{Binding InfoHideName}"/>
        </DataTrigger>
        <DataTrigger Binding="{Binding InfoWhy}" Value=""><Setter TargetName="InfoWhyLabel" Property="Visibility" Value="Collapsed"/><Setter TargetName="InfoWhyText" Property="Visibility" Value="Collapsed"/></DataTrigger>
        <DataTrigger Binding="{Binding InfoMore}" Value=""><Setter TargetName="InfoMoreText" Property="Visibility" Value="Collapsed"/></DataTrigger>
        <DataTrigger Binding="{Binding AlsoFor}" Value=""><Setter TargetName="AlsoForLabel" Property="Visibility" Value="Collapsed"/><Setter TargetName="AlsoForText" Property="Visibility" Value="Collapsed"/></DataTrigger>
        <DataTrigger Binding="{Binding SearchMatch}" Value=""><Setter TargetName="SearchMatchText" Property="Visibility" Value="Collapsed"/></DataTrigger>
        <Trigger SourceName="Row" Property="IsMouseOver" Value="True"><Setter TargetName="Row" Property="BorderBrush" Value="{DynamicResource PrimaryBorder}"/></Trigger>
        <DataTrigger Binding="{Binding Running}" Value="True">
          <Setter TargetName="RunGlyph" Property="Visibility" Value="Collapsed"/>
          <Setter TargetName="RunSpin" Property="Visibility" Value="Visible"/>
          <Setter TargetName="RunButton" Property="IsEnabled" Value="False"/>
          <Setter TargetName="RunButton" Property="ToolTip" Value="{DynamicResource Str_Action_Running}"/>
          <Setter TargetName="RunningText" Property="Visibility" Value="Visible"/>
          <Setter TargetName="CategoryText" Property="Visibility" Value="Collapsed"/>
          <Setter TargetName="Row" Property="BorderBrush" Value="{DynamicResource PrimaryBorder}"/>
        </DataTrigger>
      </DataTemplate.Triggers>
    </DataTemplate>

    <DataTemplate x:Key="StatusTemplate">
      <Border Style="{StaticResource Card}" Width="{DynamicResource StatusCardWidth}" Margin="0,0,14,14" Padding="20,18">
        <Grid>
          <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
          <DockPanel>
            <Border Name="Chip" DockPanel.Dock="Right" CornerRadius="13" Padding="10,4" VerticalAlignment="Top" Background="{DynamicResource OkBg}">
              <StackPanel Orientation="Horizontal">
                <TextBlock Name="ChipGlyph" Style="{StaticResource Glyph}" Text="&#xE73E;" FontSize="11" Margin="0,0,5,0" Foreground="{DynamicResource OkFg}"/>
                <TextBlock Name="ChipText" Text="{DynamicResource Str_Health_OK}" FontSize="{DynamicResource FontCaption}" FontWeight="SemiBold" Foreground="{DynamicResource OkFg}"/>
              </StackPanel>
            </Border>
            <TextBlock Name="Icon" Style="{StaticResource Glyph}" Text="{Binding Glyph}" FontSize="20" VerticalAlignment="Top" Foreground="{DynamicResource OkFg}"/>
            <TextBlock Text="{Binding Title}" Style="{StaticResource CardTitle}" Margin="12,1,8,0"/>
          </DockPanel>
          <!-- The whole detail, without a height limit (a larger text size never cuts it off). -->
          <TextBlock Grid.Row="1" Text="{Binding Detail}" TextWrapping="Wrap" Foreground="{DynamicResource TextSecondary}" Margin="0,10,0,12"/>
          <StackPanel Grid.Row="2">
          <!-- Repair assigned but not possible at the moment (FixBlocked): a lock and "Not possible right now: <reason>", as plain text only. -->
          <DockPanel Name="FixBlockedNote" Visibility="Collapsed" Margin="0,0,0,10">
            <TextBlock Style="{StaticResource Glyph}" Text="&#xE72E;" FontSize="13" VerticalAlignment="Top" Margin="0,3,8,0" Foreground="{DynamicResource TextSecondary}"/>
            <TextBlock Text="{Binding FixBlockedText}" TextWrapping="Wrap" Foreground="{DynamicResource TextSecondary}"/>
          </DockPanel>
          <StackPanel Orientation="Horizontal">
            <!-- A repair that opens the Settings app (SettingsPage) shows the symbol E8A7 and the second line "opens the Settings". -->
            <Button Name="Fix" Tag="Fix" Style="{StaticResource PrimaryButton}" Visibility="Collapsed" Margin="0,0,8,0" ToolTip="{DynamicResource Str_Tooltip_Fix}" ToolTipService.ShowOnDisabled="True"
                    IsEnabled="{Binding FixEnabled}" AutomationProperties.Name="{Binding FixName}" AutomationProperties.HelpText="{Binding FixHelp}">
              <StackPanel Orientation="Horizontal">
                <Grid VerticalAlignment="Top" Margin="0,2,0,0">
                  <TextBlock Name="FixIcon" Style="{StaticResource Glyph}" Text="{Binding FixGlyph}" FontSize="13" Foreground="{DynamicResource RunButtonFg}"/>
                  <TextBlock Name="FixSpin" Style="{StaticResource BusyGlyph}" FontSize="13" Foreground="{DynamicResource RunButtonFg}" Visibility="Collapsed"/>
                </Grid>
                <StackPanel Margin="8,0,0,0">
                  <TextBlock Text="{Binding FixText}" Foreground="{DynamicResource RunButtonFg}" TextWrapping="Wrap"/>
                  <TextBlock Name="FixHint" Text="{DynamicResource Str_Settings_Hint}" FontSize="{DynamicResource FontCaption}" Foreground="{DynamicResource RunButtonFg}" TextWrapping="Wrap" Visibility="Collapsed"/>
                </StackPanel>
              </StackPanel>
            </Button>
            <Button Name="CheckButton" Tag="Check" Style="{StaticResource OutlineIconButton}" ToolTip="{DynamicResource Str_Check_Tooltip}" AutomationProperties.Name="{Binding CheckName}">
              <TextBlock Style="{StaticResource Glyph}" Text="&#xE72C;" FontSize="14"/>
            </Button>
          </StackPanel>
<!--__FLOW__-->
          </StackPanel>
        </Grid>
      </Border>
      <DataTemplate.Triggers>
        <DataTrigger Binding="{Binding HasFix}" Value="True"><Setter TargetName="Fix" Property="Visibility" Value="Visible"/></DataTrigger>
<!--__FLOW_TRIGGERS__-->
        <DataTrigger Binding="{Binding HasBlock}" Value="True"><Setter TargetName="FixBlockedNote" Property="Visibility" Value="Visible"/></DataTrigger>
        <!-- A question is open in a row: the repair is locked until it is answered; the reason as tooltip (and HelpText through FixHelp). -->
        <DataTrigger Binding="{Binding FixLocked}" Value="True"><Setter TargetName="Fix" Property="ToolTip" Value="{DynamicResource Str_Flow_Locked_Hint}"/></DataTrigger>
        <DataTrigger Binding="{Binding IsSettings}" Value="True"><Setter TargetName="FixHint" Property="Visibility" Value="Visible"/></DataTrigger>
        <!-- The repair of this card runs: running symbol (BusyGlyph) and "Running ..." until the service has answered. -->
        <DataTrigger Binding="{Binding Running}" Value="True">
          <Setter TargetName="FixIcon" Property="Visibility" Value="Collapsed"/>
          <Setter TargetName="FixSpin" Property="Visibility" Value="Visible"/>
          <Setter TargetName="Fix" Property="ToolTip" Value="{DynamicResource Str_Action_Running}"/>
        </DataTrigger>
        <DataTrigger Binding="{Binding Status}" Value="Pending">
          <Setter TargetName="Chip" Property="Background" Value="{DynamicResource WarnBg}"/>
          <Setter TargetName="ChipText" Property="Foreground" Value="{DynamicResource WarnFg}"/>
          <Setter TargetName="ChipText" Property="Text" Value="{DynamicResource Str_Health_Pending}"/>
          <Setter TargetName="ChipGlyph" Property="Text" Value="&#xE7BA;"/>
          <Setter TargetName="ChipGlyph" Property="Foreground" Value="{DynamicResource WarnFg}"/>
          <Setter TargetName="Icon" Property="Foreground" Value="{DynamicResource WarnFg}"/>
        </DataTrigger>
        <DataTrigger Binding="{Binding Status}" Value="Error">
          <Setter TargetName="Chip" Property="Background" Value="{DynamicResource ErrBg}"/>
          <Setter TargetName="ChipText" Property="Foreground" Value="{DynamicResource ErrFg}"/>
          <Setter TargetName="ChipText" Property="Text" Value="{DynamicResource Str_Health_Error}"/>
          <Setter TargetName="ChipGlyph" Property="Text" Value="&#xEA39;"/>
          <Setter TargetName="ChipGlyph" Property="Foreground" Value="{DynamicResource ErrFg}"/>
          <Setter TargetName="Icon" Property="Foreground" Value="{DynamicResource ErrFg}"/>
        </DataTrigger>
        <DataTrigger Binding="{Binding Status}" Value="Unknown">
          <Setter TargetName="Chip" Property="Background" Value="{DynamicResource NeutralBg}"/>
          <Setter TargetName="ChipText" Property="Foreground" Value="{DynamicResource NeutralFg}"/>
          <Setter TargetName="ChipText" Property="Text" Value="{DynamicResource Str_Health_Unknown}"/>
          <Setter TargetName="ChipGlyph" Property="Text" Value="&#xE9CE;"/>
          <Setter TargetName="ChipGlyph" Property="Foreground" Value="{DynamicResource NeutralFg}"/>
          <Setter TargetName="Icon" Property="Foreground" Value="{DynamicResource NeutralFg}"/>
        </DataTrigger>
      </DataTemplate.Triggers>
    </DataTemplate>

    <DataTemplate x:Key="InfoTemplate">
      <Border Style="{StaticResource Card}" Width="{DynamicResource InfoCardWidth}" Margin="0,0,14,14" Padding="20,16">
        <StackPanel Grid.IsSharedSizeScope="True">
          <StackPanel Orientation="Horizontal" Margin="0,0,0,8">
            <TextBlock Style="{StaticResource Glyph}" Text="{Binding Glyph}" FontSize="16" Foreground="{DynamicResource AccentText}"/>
            <TextBlock Text="{Binding Title}" Style="{StaticResource CardTitle}" Margin="10,0,0,0"/>
          </StackPanel>
          <ItemsControl ItemsSource="{Binding Rows}" ItemContainerStyle="{StaticResource InfoRowItemContainer}">
            <ItemsControl.ItemTemplate>
              <DataTemplate>
                <Grid Margin="0,3" Background="Transparent" Cursor="Hand" ToolTip="{DynamicResource Str_Copy_Hint}">
                  <Grid.ColumnDefinitions><ColumnDefinition Width="Auto" SharedSizeGroup="Label"/><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                  <TextBlock Text="{Binding Property}" Foreground="{DynamicResource TextSecondary}" Margin="0,0,16,0" TextWrapping="Wrap" MaxWidth="220"/>
                  <TextBlock Grid.Column="1" Text="{Binding Value}" TextWrapping="Wrap" FlowDirection="LeftToRight"/>
                  <TextBlock Name="StatusGlyph" Grid.Column="2" Style="{StaticResource Glyph}" FontSize="14" Margin="10,1,0,0" VerticalAlignment="Top" Visibility="Collapsed"/>
                </Grid>
                <DataTemplate.Triggers>
                  <DataTrigger Binding="{Binding Status}" Value="OK">
                    <Setter TargetName="StatusGlyph" Property="Visibility" Value="Visible"/>
                    <Setter TargetName="StatusGlyph" Property="Text" Value="&#xE73E;"/>
                    <Setter TargetName="StatusGlyph" Property="Foreground" Value="{DynamicResource OkFg}"/>
                    <Setter TargetName="StatusGlyph" Property="ToolTip" Value="{DynamicResource Str_Health_OK}"/>
                    <Setter TargetName="StatusGlyph" Property="AutomationProperties.Name" Value="{DynamicResource Str_Health_OK}"/>
                  </DataTrigger>
                  <DataTrigger Binding="{Binding Status}" Value="Pending">
                    <Setter TargetName="StatusGlyph" Property="Visibility" Value="Visible"/>
                    <Setter TargetName="StatusGlyph" Property="Text" Value="&#xE7BA;"/>
                    <Setter TargetName="StatusGlyph" Property="Foreground" Value="{DynamicResource WarnFg}"/>
                    <Setter TargetName="StatusGlyph" Property="ToolTip" Value="{DynamicResource Str_Health_Pending}"/>
                    <Setter TargetName="StatusGlyph" Property="AutomationProperties.Name" Value="{DynamicResource Str_Health_Pending}"/>
                  </DataTrigger>
                  <DataTrigger Binding="{Binding Status}" Value="Error">
                    <Setter TargetName="StatusGlyph" Property="Visibility" Value="Visible"/>
                    <Setter TargetName="StatusGlyph" Property="Text" Value="&#xEA39;"/>
                    <Setter TargetName="StatusGlyph" Property="Foreground" Value="{DynamicResource ErrFg}"/>
                    <Setter TargetName="StatusGlyph" Property="ToolTip" Value="{DynamicResource Str_Health_Error}"/>
                    <Setter TargetName="StatusGlyph" Property="AutomationProperties.Name" Value="{DynamicResource Str_Health_Error}"/>
                  </DataTrigger>
                </DataTemplate.Triggers>
              </DataTemplate>
            </ItemsControl.ItemTemplate>
          </ItemsControl>
        </StackPanel>
      </Border>
    </DataTemplate>

    <ItemsPanelTemplate x:Key="Wrap"><WrapPanel/></ItemsPanelTemplate>
'@

# Area of the guided run (confirmation, phases, result) and its triggers: the same in the row of a solution and in a status card.
$Global:SelfX_FlowXaml = @'
            <!-- Guided run (SelfXFlow.ps1): confirmation, phases and result in the row. Texts only from the language files and the catalogue.
                 No stop button: a started action runs until it ends or the service ends it after its time limit. -->
            <StackPanel Name="FlowPanel" Visibility="Collapsed" Margin="0,12,0,0">
              <Border Name="ConfirmPanel" CornerRadius="{StaticResource RadiusControl}" Background="{DynamicResource SurfaceAlt}" Visibility="Collapsed">
                <!-- Frame in the color of the focus ring while the keyboard is in the confirmation: also visible when the window set the focus
                     (the focus ring of the question shows only after a key; B33). Twice as thick, like the frame of the search box, so it
                     does not rest on the color alone; the padding gives the pixel back, so nothing moves. -->
                <Border.Style>
                  <Style TargetType="Border">
                    <Setter Property="BorderBrush" Value="{DynamicResource StrokeStrong}"/>
                    <Setter Property="BorderThickness" Value="1"/>
                    <Setter Property="Padding" Value="14,12"/>
                    <Style.Triggers>
                      <Trigger Property="IsKeyboardFocusWithin" Value="True">
                        <Setter Property="BorderBrush" Value="{DynamicResource FocusOuter}"/>
                        <Setter Property="BorderThickness" Value="2"/>
                        <Setter Property="Padding" Value="13,11"/>
                      </Trigger>
                    </Style.Triggers>
                  </Style>
                </Border.Style>
                <StackPanel>
                  <!-- The keyboard focus starts on the question: Enter never confirms by accident, screen readers read it first. -->
                  <TextBlock Name="ConfirmText" Text="{DynamicResource Str_Flow_Confirm_Question}" FontWeight="SemiBold" TextWrapping="Wrap" Focusable="True"
                             FocusVisualStyle="{StaticResource SelfXFocus}" AutomationProperties.HeadingLevel="Level3"/>
                  <StackPanel Name="ConfirmWhatPanel">
                    <TextBlock Text="{DynamicResource Str_Plain_What_Label}" FontWeight="SemiBold" TextWrapping="Wrap" Margin="0,8,0,0"/>
                    <TextBlock Text="{Binding ConfirmWhat}" Foreground="{DynamicResource TextSecondary}" TextWrapping="Wrap" Margin="0,2,0,0"/>
                  </StackPanel>
                  <StackPanel Name="ConfirmKeepsPanel">
                    <TextBlock Text="{DynamicResource Str_Plain_Keeps_Label}" FontWeight="SemiBold" TextWrapping="Wrap" Margin="0,8,0,0"/>
                    <TextBlock Text="{Binding ConfirmKeeps}" Foreground="{DynamicResource TextSecondary}" TextWrapping="Wrap" Margin="0,2,0,0"/>
                  </StackPanel>
                  <StackPanel Name="ConfirmLosesPanel">
                    <TextBlock Text="{DynamicResource Str_Plain_Loses_Label}" FontWeight="SemiBold" TextWrapping="Wrap" Margin="0,8,0,0"/>
                    <TextBlock Text="{Binding ConfirmLoses}" Foreground="{DynamicResource TextSecondary}" TextWrapping="Wrap" Margin="0,2,0,0"/>
                  </StackPanel>
                  <StackPanel Name="ConfirmDurationPanel">
                    <TextBlock Text="{DynamicResource Str_Plain_Duration_Label}" FontWeight="SemiBold" TextWrapping="Wrap" Margin="0,8,0,0"/>
                    <TextBlock Text="{Binding ConfirmDuration}" Foreground="{DynamicResource TextSecondary}" TextWrapping="Wrap" Margin="0,2,0,0"/>
                  </StackPanel>
                  <!-- Hint of SelfXDisturb.ps1 (meeting, presentation, full screen): a warning line of its own. -->
                  <Border Name="ConfirmWarningPanel" CornerRadius="{StaticResource RadiusControl}" Background="{DynamicResource WarnBg}" Padding="10,8" Margin="0,10,0,0">
                    <DockPanel>
                      <TextBlock Style="{StaticResource Glyph}" Text="&#xE7BA;" FontSize="14" VerticalAlignment="Top" Margin="0,2,8,0" Foreground="{DynamicResource WarnFg}"/>
                      <TextBlock Text="{Binding ConfirmWarning}" TextWrapping="Wrap" Foreground="{DynamicResource WarnFg}"/>
                    </DockPanel>
                  </Border>
                  <!-- Action through the service (SYSTEM): shield and "runs to the end, cannot be stopped". -->
                  <DockPanel Name="ConfirmSystemPanel" Margin="0,10,0,0" Visibility="Collapsed">
                    <TextBlock Style="{StaticResource Glyph}" Text="&#xEA18;" FontSize="14" VerticalAlignment="Top" Margin="0,2,8,0" Foreground="{DynamicResource AccentText}"/>
                    <TextBlock Text="{DynamicResource Str_Flow_System_Note}" TextWrapping="Wrap"/>
                  </DockPanel>
                  <!-- No default button: only a click (or Enter / Space on the focused button) confirms; Escape cancels. -->
                  <WrapPanel Margin="0,12,0,0">
                    <Button Name="ConfirmYes" Tag="FlowYes" Style="{StaticResource AccentButton}" Margin="0,0,8,8" AutomationProperties.Name="{Binding ConfirmYes}">
                      <TextBlock Text="{Binding ConfirmYes}" Foreground="{DynamicResource AccentFg}" TextWrapping="Wrap"/>
                    </Button>
                    <Button Name="ConfirmNo" Tag="FlowNo" Style="{StaticResource BaseButton}" Margin="0,0,8,8" AutomationProperties.Name="{DynamicResource Str_Flow_Cancel}">
                      <TextBlock Text="{DynamicResource Str_Flow_Cancel}" TextWrapping="Wrap"/>
                    </Button>
                  </WrapPanel>
                  <!-- Hint below the confirmation: the key (Esc) and the answer (Yes) bold, from [b]...[/b] of the language file (Split-SelfXBoldText). -->
                  <TextBlock Style="{StaticResource Caption}" Foreground="{DynamicResource TextSecondary}"><Run Text="{DynamicResource Str_Flow_Confirm_EscHint_0}"/><Run Text="{DynamicResource Str_Flow_Confirm_EscHint_1}" FontWeight="Bold" Foreground="{DynamicResource TextPrimary}"/><Run Text="{DynamicResource Str_Flow_Confirm_EscHint_2}"/><Run Text="{DynamicResource Str_Flow_Confirm_EscHint_3}" FontWeight="Bold" Foreground="{DynamicResource TextPrimary}"/><Run Text="{DynamicResource Str_Flow_Confirm_EscHint_4}"/></TextBlock>
                </StackPanel>
              </Border>
              <!-- Phases: only what the window knows itself (the pipe reports no progress). No percentage, no stop button. -->
              <StackPanel Name="PhasePanel" Visibility="Collapsed">
                <DockPanel Name="Phase1" Margin="0,0,0,6">
                  <Grid Width="20" VerticalAlignment="Top" Margin="0,2,8,0">
                    <TextBlock Name="Phase1Glyph" Style="{StaticResource Glyph}" Text="{Binding P1Glyph}" FontSize="14" Foreground="{DynamicResource TextSecondary}"/>
                    <TextBlock Name="Phase1Busy" Style="{StaticResource BusyGlyph}" FontSize="14" Foreground="{DynamicResource AccentText}" Visibility="Collapsed"/>
                  </Grid>
                  <StackPanel>
                    <TextBlock Name="Phase1Text" Text="{DynamicResource Str_Flow_Phase_Confirmed}" TextWrapping="Wrap" Foreground="{DynamicResource TextSecondary}"/>
                  </StackPanel>
                </DockPanel>
                <DockPanel Name="Phase2" Margin="0,0,0,6">
                  <Grid Width="20" VerticalAlignment="Top" Margin="0,2,8,0">
                    <TextBlock Name="Phase2Glyph" Style="{StaticResource Glyph}" Text="{Binding P2Glyph}" FontSize="14" Foreground="{DynamicResource TextSecondary}"/>
                    <TextBlock Name="Phase2Busy" Style="{StaticResource BusyGlyph}" FontSize="14" Foreground="{DynamicResource AccentText}" Visibility="Collapsed"/>
                  </Grid>
                  <StackPanel>
                    <TextBlock Name="Phase2Text" Text="{DynamicResource Str_Flow_Phase_Running}" TextWrapping="Wrap" Foreground="{DynamicResource TextSecondary}"/>
                    <StackPanel Name="RunDetails" Margin="0,4,0,0" Visibility="Collapsed">
                      <!-- The keyboard focus goes here after "Yes"; screen readers read the sentence (live region). -->
                      <TextBlock Name="RunText" Text="{Binding RunText}" TextWrapping="Wrap" Focusable="True" FocusVisualStyle="{StaticResource SelfXFocus}" AutomationProperties.LiveSetting="Polite"/>
                      <TextBlock Name="FlowElapsed" Text="{Binding ElapsedText}" Foreground="{DynamicResource TextSecondary}" TextWrapping="Wrap" Margin="0,4,0,0"/>
                      <TextBlock Name="ExpectedText" Text="{Binding ExpectedText}" Foreground="{DynamicResource TextSecondary}" TextWrapping="Wrap" Margin="0,2,0,0"/>
                      <TextBlock Name="RunNote" Text="{Binding RunNote}" Foreground="{DynamicResource TextSecondary}" TextWrapping="Wrap" Margin="0,2,0,0"/>
                      <TextBlock Text="{DynamicResource Str_Flow_Running_Hint}" Style="{StaticResource Caption}" Foreground="{DynamicResource TextSecondary}" Margin="0,6,0,0"/>
                    </StackPanel>
                  </StackPanel>
                </DockPanel>
                <DockPanel Name="Phase3" Margin="0,0,0,6">
                  <Grid Width="20" VerticalAlignment="Top" Margin="0,2,8,0">
                    <TextBlock Name="Phase3Glyph" Style="{StaticResource Glyph}" Text="{Binding P3Glyph}" FontSize="14" Foreground="{DynamicResource TextSecondary}"/>
                    <TextBlock Name="Phase3Busy" Style="{StaticResource BusyGlyph}" FontSize="14" Foreground="{DynamicResource AccentText}" Visibility="Collapsed"/>
                  </Grid>
                  <StackPanel>
                    <TextBlock Name="Phase3Text" Text="{DynamicResource Str_Flow_Phase_Checking}" TextWrapping="Wrap" Foreground="{DynamicResource TextSecondary}"/>
                  </StackPanel>
                </DockPanel>
                <DockPanel Name="Phase4" Margin="0,0,0,6">
                  <Grid Width="20" VerticalAlignment="Top" Margin="0,2,8,0">
                    <TextBlock Name="Phase4Glyph" Style="{StaticResource Glyph}" Text="{Binding P4Glyph}" FontSize="14" Foreground="{DynamicResource TextSecondary}"/>
                    <TextBlock Name="Phase4Busy" Style="{StaticResource BusyGlyph}" FontSize="14" Foreground="{DynamicResource AccentText}" Visibility="Collapsed"/>
                  </Grid>
                  <StackPanel>
                    <TextBlock Name="Phase4Text" Text="{DynamicResource Str_Flow_Phase_Result}" TextWrapping="Wrap" Foreground="{DynamicResource TextSecondary}"/>
                  </StackPanel>
                </DockPanel>
              </StackPanel>
              <!-- Result: symbol, sentence and the next step. -->
              <Border Name="ResultPanel" CornerRadius="{StaticResource RadiusControl}" Background="{DynamicResource SurfaceAlt}" BorderBrush="{DynamicResource StrokeStrong}"
                      BorderThickness="{StaticResource StrokeThickness}" Padding="14,12" Margin="0,6,0,0" Visibility="Collapsed">
                <StackPanel>
                  <DockPanel>
                    <TextBlock Name="ResultGlyph" Style="{StaticResource Glyph}" Text="{Binding ResultGlyph}" FontSize="18" VerticalAlignment="Top" Margin="0,1,10,0" Foreground="{DynamicResource TextSecondary}"/>
                    <!-- Screen readers hear title and sentence together (ResultSpeech), once: by the focus or by the live region. -->
                    <TextBlock Name="ResultTitle" Text="{Binding ResultTitle}" FontWeight="SemiBold" TextWrapping="Wrap" Focusable="True" FocusVisualStyle="{StaticResource SelfXFocus}"
                               AutomationProperties.Name="{Binding ResultSpeech}" AutomationProperties.LiveSetting="Polite" AutomationProperties.HeadingLevel="Level3"/>
                  </DockPanel>
                  <TextBlock Name="ResultText" Text="{Binding ResultText}" TextWrapping="Wrap" Margin="0,6,0,0"/>
                  <TextBlock Name="ResultNoChange" Text="{DynamicResource Str_Flow_NoChange}" TextWrapping="Wrap" Margin="0,4,0,0" Foreground="{DynamicResource TextSecondary}" Visibility="Collapsed"/>
                  <!-- "Free up space": free space before and now as two bars, the number and the words beside them (never the color alone). -->
                  <StackPanel Name="FreePanel" Margin="0,10,0,0" Visibility="Collapsed">
                    <TextBlock Name="FreeGained" Text="{Binding FreeGainedText}" FontSize="{DynamicResource FontSubtitle}" FontWeight="SemiBold" Foreground="{DynamicResource OkFg}" TextWrapping="Wrap" Visibility="Collapsed"/>
                    <TextBlock Text="{Binding FreeBeforeText}" TextWrapping="Wrap" Margin="0,6,0,2"/>
                    <Border Height="10" CornerRadius="5" Background="{DynamicResource Surface}" BorderBrush="{DynamicResource StrokeStrong}" BorderThickness="{StaticResource StrokeThickness}">
                      <Border CornerRadius="4" Background="{DynamicResource TextSecondary}" HorizontalAlignment="Stretch" RenderTransformOrigin="0,0.5">
                        <Border.RenderTransform><ScaleTransform ScaleX="{Binding FreeBeforeRatio}"/></Border.RenderTransform>
                      </Border>
                    </Border>
                    <TextBlock Text="{Binding FreeAfterText}" TextWrapping="Wrap" Margin="0,8,0,2"/>
                    <Border Height="10" CornerRadius="5" Background="{DynamicResource Surface}" BorderBrush="{DynamicResource StrokeStrong}" BorderThickness="{StaticResource StrokeThickness}">
                      <Border CornerRadius="4" Background="{DynamicResource OkFg}" HorizontalAlignment="Stretch" RenderTransformOrigin="0,0.5">
                        <Border.RenderTransform><ScaleTransform ScaleX="{Binding FreeAfterRatio}"/></Border.RenderTransform>
                      </Border>
                    </Border>
                  </StackPanel>
                  <TextBlock Name="ResultExitCode" Text="{Binding ResultExitCode}" Foreground="{DynamicResource TextSecondary}" TextWrapping="Wrap" Margin="0,6,0,0"/>
                  <!-- Run ID of the service for the support: selectable, so it can be copied. -->
                  <TextBox Name="ResultRunId" Text="{Binding ResultRunId, Mode=OneWay}" IsReadOnly="True" BorderThickness="0" Background="Transparent" Padding="0" Margin="0,2,0,0"
                           Foreground="{DynamicResource TextSecondary}" TextWrapping="Wrap"/>
                  <!-- "Did that help?": only after a solution of the list; the answer stays in the window (Get-SelfXFollowUp). -->
                  <StackPanel Name="HelpedPanel" Margin="0,12,0,0" Visibility="Collapsed">
                    <TextBlock Name="HelpedText" Text="{Binding HelpedText}" FontWeight="SemiBold" TextWrapping="Wrap" Focusable="True" FocusVisualStyle="{StaticResource SelfXFocus}"/>
                    <WrapPanel Name="HelpedAsk" Margin="0,8,0,0" Visibility="Collapsed">
                      <Button Name="HelpedYes" Tag="FlowHelpedYes" Style="{StaticResource BaseButton}" Margin="0,0,8,8" AutomationProperties.Name="{DynamicResource Str_Flow_Helped_Yes}">
                        <TextBlock Text="{DynamicResource Str_Flow_Helped_Yes}" TextWrapping="Wrap"/>
                      </Button>
                      <Button Name="HelpedNo" Tag="FlowHelpedNo" Style="{StaticResource BaseButton}" Margin="0,0,8,8" AutomationProperties.Name="{DynamicResource Str_Flow_Helped_No}">
                        <TextBlock Text="{DynamicResource Str_Flow_Helped_No}" TextWrapping="Wrap"/>
                      </Button>
                    </WrapPanel>
                    <WrapPanel Name="HelpedNext" Margin="0,8,0,0" Visibility="Collapsed">
                      <Button Name="FlowNext" Tag="FlowNext" Style="{StaticResource AccentButton}" Margin="0,0,8,8" AutomationProperties.Name="{DynamicResource Str_Flow_Next}">
                        <TextBlock Text="{DynamicResource Str_Flow_Next}" Foreground="{DynamicResource AccentFg}" TextWrapping="Wrap"/>
                      </Button>
                      <Button Name="HelpedTicket" Tag="FlowTicket" Style="{StaticResource BaseButton}" Margin="0,0,8,8" Visibility="Collapsed" AutomationProperties.Name="{DynamicResource Str_Flow_Ticket}">
                        <TextBlock Text="{DynamicResource Str_Flow_Ticket}" TextWrapping="Wrap"/>
                      </Button>
                    </WrapPanel>
                  </StackPanel>
                  <WrapPanel Margin="0,8,0,0">
                    <Button Name="FlowTicket" Tag="FlowTicket" Style="{StaticResource AccentButton}" Margin="0,0,8,8" Visibility="Collapsed" AutomationProperties.Name="{DynamicResource Str_Flow_Ticket}">
                      <TextBlock Text="{DynamicResource Str_Flow_Ticket}" Foreground="{DynamicResource AccentFg}" TextWrapping="Wrap"/>
                    </Button>
                    <Button Name="FlowCopilot" Tag="FlowCopilot" Style="{StaticResource BaseButton}" Margin="0,0,8,8" Visibility="Collapsed" AutomationProperties.Name="{DynamicResource Str_Flow_Copilot}">
                      <TextBlock Text="{DynamicResource Str_Flow_Copilot}" TextWrapping="Wrap"/>
                    </Button>
                    <Button Name="FlowRetry" Tag="FlowRetry" Style="{StaticResource BaseButton}" Margin="0,0,8,8" Visibility="Collapsed" AutomationProperties.Name="{DynamicResource Str_Flow_Retry}">
                      <TextBlock Text="{DynamicResource Str_Flow_Retry}" TextWrapping="Wrap"/>
                    </Button>
                    <Button Name="FlowClose" Tag="FlowClose" Style="{StaticResource BaseButton}" Margin="0,0,8,8" AutomationProperties.Name="{DynamicResource Str_Flow_Close}">
                      <TextBlock Text="{DynamicResource Str_Flow_Close}" TextWrapping="Wrap"/>
                    </Button>
                  </WrapPanel>
                </StackPanel>
              </Border>
            </StackPanel>
'@
$Global:SelfX_FlowTriggersXaml = @'
        <!-- Guided run: what the row shows in each phase (SelfXFlow.ps1). -->
        <DataTrigger Binding="{Binding FlowPhase}" Value="Confirm"><Setter TargetName="FlowPanel" Property="Visibility" Value="Visible"/><Setter TargetName="ConfirmPanel" Property="Visibility" Value="Visible"/></DataTrigger>
        <DataTrigger Binding="{Binding FlowPhase}" Value="Running"><Setter TargetName="FlowPanel" Property="Visibility" Value="Visible"/><Setter TargetName="PhasePanel" Property="Visibility" Value="Visible"/><Setter TargetName="RunDetails" Property="Visibility" Value="Visible"/></DataTrigger>
        <DataTrigger Binding="{Binding FlowPhase}" Value="Checking"><Setter TargetName="FlowPanel" Property="Visibility" Value="Visible"/><Setter TargetName="PhasePanel" Property="Visibility" Value="Visible"/></DataTrigger>
        <DataTrigger Binding="{Binding FlowPhase}" Value="Result"><Setter TargetName="FlowPanel" Property="Visibility" Value="Visible"/><Setter TargetName="PhasePanel" Property="Visibility" Value="Visible"/><Setter TargetName="ResultPanel" Property="Visibility" Value="Visible"/></DataTrigger>
        <DataTrigger Binding="{Binding ConfirmKeeps}" Value=""><Setter TargetName="ConfirmKeepsPanel" Property="Visibility" Value="Collapsed"/></DataTrigger>
        <DataTrigger Binding="{Binding ConfirmLoses}" Value=""><Setter TargetName="ConfirmLosesPanel" Property="Visibility" Value="Collapsed"/></DataTrigger>
        <DataTrigger Binding="{Binding ConfirmDuration}" Value=""><Setter TargetName="ConfirmDurationPanel" Property="Visibility" Value="Collapsed"/></DataTrigger>
        <DataTrigger Binding="{Binding ConfirmWarning}" Value=""><Setter TargetName="ConfirmWarningPanel" Property="Visibility" Value="Collapsed"/></DataTrigger>
        <DataTrigger Binding="{Binding ConfirmSystem}" Value="True"><Setter TargetName="ConfirmSystemPanel" Property="Visibility" Value="Visible"/></DataTrigger>
        <DataTrigger Binding="{Binding P1Mark}" Value="Hidden"><Setter TargetName="Phase1" Property="Visibility" Value="Collapsed"/></DataTrigger>
        <DataTrigger Binding="{Binding P1Mark}" Value="Done"><Setter TargetName="Phase1Glyph" Property="Foreground" Value="{DynamicResource OkFg}"/></DataTrigger>
        <DataTrigger Binding="{Binding P1Mark}" Value="Active"><Setter TargetName="Phase1Glyph" Property="Visibility" Value="Collapsed"/><Setter TargetName="Phase1Busy" Property="Visibility" Value="Visible"/><Setter TargetName="Phase1Text" Property="FontWeight" Value="SemiBold"/><Setter TargetName="Phase1Text" Property="Foreground" Value="{DynamicResource TextPrimary}"/></DataTrigger>
        <DataTrigger Binding="{Binding P2Mark}" Value="Hidden"><Setter TargetName="Phase2" Property="Visibility" Value="Collapsed"/></DataTrigger>
        <DataTrigger Binding="{Binding P2Mark}" Value="Done"><Setter TargetName="Phase2Glyph" Property="Foreground" Value="{DynamicResource OkFg}"/></DataTrigger>
        <DataTrigger Binding="{Binding P2Mark}" Value="Active"><Setter TargetName="Phase2Glyph" Property="Visibility" Value="Collapsed"/><Setter TargetName="Phase2Busy" Property="Visibility" Value="Visible"/><Setter TargetName="Phase2Text" Property="FontWeight" Value="SemiBold"/><Setter TargetName="Phase2Text" Property="Foreground" Value="{DynamicResource TextPrimary}"/></DataTrigger>
        <DataTrigger Binding="{Binding P3Mark}" Value="Hidden"><Setter TargetName="Phase3" Property="Visibility" Value="Collapsed"/></DataTrigger>
        <DataTrigger Binding="{Binding P3Mark}" Value="Done"><Setter TargetName="Phase3Glyph" Property="Foreground" Value="{DynamicResource OkFg}"/></DataTrigger>
        <DataTrigger Binding="{Binding P3Mark}" Value="Active"><Setter TargetName="Phase3Glyph" Property="Visibility" Value="Collapsed"/><Setter TargetName="Phase3Busy" Property="Visibility" Value="Visible"/><Setter TargetName="Phase3Text" Property="FontWeight" Value="SemiBold"/><Setter TargetName="Phase3Text" Property="Foreground" Value="{DynamicResource TextPrimary}"/></DataTrigger>
        <DataTrigger Binding="{Binding P4Mark}" Value="Hidden"><Setter TargetName="Phase4" Property="Visibility" Value="Collapsed"/></DataTrigger>
        <DataTrigger Binding="{Binding P4Mark}" Value="Done"><Setter TargetName="Phase4Glyph" Property="Foreground" Value="{DynamicResource OkFg}"/></DataTrigger>
        <DataTrigger Binding="{Binding P4Mark}" Value="Active"><Setter TargetName="Phase4Glyph" Property="Visibility" Value="Collapsed"/><Setter TargetName="Phase4Busy" Property="Visibility" Value="Visible"/><Setter TargetName="Phase4Text" Property="FontWeight" Value="SemiBold"/><Setter TargetName="Phase4Text" Property="Foreground" Value="{DynamicResource TextPrimary}"/></DataTrigger>
        <DataTrigger Binding="{Binding ResultKind}" Value="Success"><Setter TargetName="ResultGlyph" Property="Foreground" Value="{DynamicResource OkFg}"/></DataTrigger>
        <DataTrigger Binding="{Binding ResultKind}" Value="NotNeeded"><Setter TargetName="ResultGlyph" Property="Foreground" Value="{DynamicResource OkFg}"/></DataTrigger>
        <DataTrigger Binding="{Binding ResultKind}" Value="Failed"><Setter TargetName="ResultGlyph" Property="Foreground" Value="{DynamicResource ErrFg}"/></DataTrigger>
        <DataTrigger Binding="{Binding ResultKind}" Value="Timeout"><Setter TargetName="ResultGlyph" Property="Foreground" Value="{DynamicResource ErrFg}"/></DataTrigger>
        <DataTrigger Binding="{Binding ResultKind}" Value="Partial"><Setter TargetName="ResultGlyph" Property="Foreground" Value="{DynamicResource WarnFg}"/></DataTrigger>
        <DataTrigger Binding="{Binding ResultKind}" Value="Busy"><Setter TargetName="ResultGlyph" Property="Foreground" Value="{DynamicResource WarnFg}"/></DataTrigger>
        <DataTrigger Binding="{Binding ResultKind}" Value="NotPossible"><Setter TargetName="ResultGlyph" Property="Foreground" Value="{DynamicResource WarnFg}"/></DataTrigger>
        <DataTrigger Binding="{Binding ResultKind}" Value="Attention"><Setter TargetName="ResultGlyph" Property="Foreground" Value="{DynamicResource WarnFg}"/></DataTrigger>
        <DataTrigger Binding="{Binding ResultKind}" Value="Opened"><Setter TargetName="ResultGlyph" Property="Foreground" Value="{DynamicResource OkFg}"/></DataTrigger>
        <DataTrigger Binding="{Binding ResultNoChange}" Value="True"><Setter TargetName="ResultNoChange" Property="Visibility" Value="Visible"/></DataTrigger>
        <DataTrigger Binding="{Binding ResultExitCode}" Value=""><Setter TargetName="ResultExitCode" Property="Visibility" Value="Collapsed"/></DataTrigger>
        <DataTrigger Binding="{Binding ResultRunId}" Value=""><Setter TargetName="ResultRunId" Property="Visibility" Value="Collapsed"/></DataTrigger>
        <DataTrigger Binding="{Binding ExpectedText}" Value=""><Setter TargetName="ExpectedText" Property="Visibility" Value="Collapsed"/></DataTrigger>
        <DataTrigger Binding="{Binding RunNote}" Value=""><Setter TargetName="RunNote" Property="Visibility" Value="Collapsed"/></DataTrigger>
        <DataTrigger Binding="{Binding HelpedShow}" Value="True"><Setter TargetName="HelpedPanel" Property="Visibility" Value="Visible"/></DataTrigger>
        <DataTrigger Binding="{Binding HelpedStage}" Value="Ask"><Setter TargetName="HelpedAsk" Property="Visibility" Value="Visible"/></DataTrigger>
        <DataTrigger Binding="{Binding HelpedStage}" Value="Next"><Setter TargetName="HelpedNext" Property="Visibility" Value="Visible"/></DataTrigger>
        <DataTrigger Binding="{Binding HelpedTicket}" Value="True"><Setter TargetName="HelpedTicket" Property="Visibility" Value="Visible"/></DataTrigger>
        <DataTrigger Binding="{Binding NextTicket}" Value="True"><Setter TargetName="FlowTicket" Property="Visibility" Value="Visible"/></DataTrigger>
        <DataTrigger Binding="{Binding NextCopilot}" Value="True"><Setter TargetName="FlowCopilot" Property="Visibility" Value="Visible"/></DataTrigger>
        <DataTrigger Binding="{Binding NextRetry}" Value="True"><Setter TargetName="FlowRetry" Property="Visibility" Value="Visible"/></DataTrigger>
        <DataTrigger Binding="{Binding FreeShow}" Value="True"><Setter TargetName="FreePanel" Property="Visibility" Value="Visible"/></DataTrigger>
        <DataTrigger Binding="{Binding FreeGainedShow}" Value="True"><Setter TargetName="FreeGained" Property="Visibility" Value="Visible"/></DataTrigger>
'@
$Global:SelfX_TemplatesXaml = $Global:SelfX_TemplatesXaml.Replace('<!--__FLOW__-->', $Global:SelfX_FlowXaml).Replace('<!--__FLOW_TRIGGERS__-->', $Global:SelfX_FlowTriggersXaml)

# "Loading" symbol of a page header: turning, or a resting clock when Windows has animations off (BusyGlyph).
Function Get-SelfXSpinnerXaml
	{
		param([string]$Name)
		return @"
<TextBlock Name="$Name" Style="{StaticResource BusyGlyph}" FontSize="16" Margin="0,0,10,0" Visibility="Collapsed" Foreground="{DynamicResource AccentText}"/>
"@
	}

#******************************************************************************
# Main window
#******************************************************************************
$MainXaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="SelfX" Width="1000" Height="680" MinWidth="640" MinHeight="480"
        WindowStyle="SingleBorderWindow" ResizeMode="CanResize" WindowStartupLocation="CenterScreen"
        Background="Transparent" FontFamily="Segoe UI Variable Text, Segoe UI" FontSize="{DynamicResource FontBody}"
        Foreground="{DynamicResource TextPrimary}" UseLayoutRounding="True" TextOptions.TextFormattingMode="Display">
  <!-- Windows draws minimize, maximize and close (with Snap layouts, Alt+Space, high contrast). The glass frame covers the whole window
       so that Mica reaches the title bar and the navigation; the height of the title bar follows the caption buttons (Update-SelfXTitleBar).
       Windows draws its caption buttons only where the window is transparent: the color of the title bar comes from Windows (caption
       color, Update-SelfXWindowMaterial). Where the caption color does not work, TitleBand paints the title bar left of the caption
       buttons (Set-SelfXTitleBand); the place of the buttons stays transparent. -->
  <WindowChrome.WindowChrome>
    <WindowChrome CaptionHeight="32" ResizeBorderThickness="6" GlassFrameThickness="-1" CornerRadius="0" UseAeroCaptionButtons="True"/>
  </WindowChrome.WindowChrome>
  <Window.Resources>
__STYLES__
__TEMPLATES__
  </Window.Resources>

  <Border Name="Root" Background="Transparent" BorderThickness="0">
    <Grid>
      <Grid.RowDefinitions><RowDefinition Name="TitleRow" Height="32"/><RowDefinition Height="*"/></Grid.RowDefinitions>
      <Grid.ColumnDefinitions><ColumnDefinition Name="NavColumn" Width="220"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
      <!-- Background of the navigation: transparent with Mica, the opaque window color otherwise -->
      <Border Name="BodyBg" Grid.Row="1" Grid.ColumnSpan="2" Background="{DynamicResource WindowBg}"/>

      <!-- Title bar: no own buttons, the right part belongs to the caption buttons of Windows. TitleBand stays transparent while the
           caption color of Windows works, otherwise it is opaque in TitleBarBg left of the caption buttons. -->
      <Border Name="TitleBand" Grid.ColumnSpan="2" Background="Transparent"/>
      <DockPanel Name="TitleBar" Grid.ColumnSpan="2" Background="Transparent">
        <StackPanel Name="TitleContent" Orientation="Horizontal" Margin="14,0,0,0" VerticalAlignment="Center">
          <Image Name="AppIcon" Width="18" Height="18"/>
          <TextBlock Name="TitleText" Text="SelfX" FontWeight="SemiBold" Margin="10,0,0,0" VerticalAlignment="Center" Foreground="{DynamicResource TitleBarFg}"/>
        </StackPanel>
      </DockPanel>

      <!-- Navigation -->
      <Grid Grid.Row="1" Margin="8,6,8,10">
        <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
        <StackPanel>
          <Image Name="Brand_Logo" Height="40" MaxWidth="196" Margin="10,4,10,14" HorizontalAlignment="Left" Stretch="Uniform" Visibility="Collapsed"/>
          <!-- Texts wrap inside the navigation (no width limit of their own); the name for screen readers is the visible text. -->
          <RadioButton Name="Nav_Actions" Style="{StaticResource NavItem}" GroupName="Nav" IsChecked="True" AutomationProperties.Name="{Binding Text, ElementName=NavText1}">
            <DockPanel>
              <TextBlock Style="{StaticResource Glyph}" Text="&#xE90F;" FontSize="{DynamicResource IconNav}" Width="{DynamicResource IconNavBox}" VerticalAlignment="Top" Margin="0,2,0,0"/>
              <TextBlock Name="NavText1" Margin="12,0,0,0" VerticalAlignment="Center" TextWrapping="Wrap"/>
            </DockPanel>
          </RadioButton>
          <RadioButton Name="Nav_Status" Style="{StaticResource NavItem}" GroupName="Nav" AutomationProperties.Name="{Binding Text, ElementName=NavText2}">
            <DockPanel>
              <!-- Number of problems: a number and a color; screen readers hear the sentence of the status page (HelpText of Nav_Status).
                   First child: docked below the symbol in the narrow navigation it gets the whole width (Update-SelfXLayout). -->
              <Border Name="NavBadge" DockPanel.Dock="Right" CornerRadius="{StaticResource RadiusPill}" Background="{DynamicResource ErrSolid}" MinWidth="18" MinHeight="18" Padding="5,0"
                      VerticalAlignment="Center" Margin="8,0,0,0" Visibility="Collapsed">
                <TextBlock Name="NavBadgeText" FontSize="{DynamicResource FontCaption}" FontWeight="Bold" Foreground="{DynamicResource ErrSolidFg}" HorizontalAlignment="Center" VerticalAlignment="Center"/>
              </Border>
              <TextBlock Style="{StaticResource Glyph}" Text="&#xEB51;" FontSize="{DynamicResource IconNav}" Width="{DynamicResource IconNavBox}" VerticalAlignment="Top" Margin="0,2,0,0"/>
              <TextBlock Name="NavText2" Margin="12,0,0,0" VerticalAlignment="Center" TextWrapping="Wrap"/>
            </DockPanel>
          </RadioButton>
          <RadioButton Name="Nav_Info" Style="{StaticResource NavItem}" GroupName="Nav" AutomationProperties.Name="{Binding Text, ElementName=NavText3}">
            <DockPanel>
              <TextBlock Style="{StaticResource Glyph}" Text="&#xE7F4;" FontSize="{DynamicResource IconNav}" Width="{DynamicResource IconNavBox}" VerticalAlignment="Top" Margin="0,2,0,0"/>
              <TextBlock Name="NavText3" Margin="12,0,0,0" VerticalAlignment="Center" TextWrapping="Wrap"/>
            </DockPanel>
          </RadioButton>
        </StackPanel>
        <StackPanel Grid.Row="2">
          <Button Name="Btn_Ticket" Style="{StaticResource PrimaryButton}" HorizontalAlignment="Stretch" HorizontalContentAlignment="Stretch" Margin="0,0,0,8" Padding="14,10" Visibility="Collapsed"
                  AutomationProperties.Name="{Binding Text, ElementName=NavText5}">
            <DockPanel>
              <TextBlock Style="{StaticResource Glyph}" Text="&#xE7C3;" FontSize="{DynamicResource IconNav}" VerticalAlignment="Top" Margin="0,2,0,0" Foreground="{DynamicResource RunButtonFg}"/>
              <TextBlock Name="NavText5" Margin="10,0,0,0" TextWrapping="Wrap" FontWeight="SemiBold" Foreground="{DynamicResource RunButtonFg}"/>
            </DockPanel>
          </Button>
          <Button Name="Btn_Copilot" Style="{StaticResource BaseButton}" HorizontalAlignment="Stretch" HorizontalContentAlignment="Stretch" Margin="0,0,0,8" Padding="14,10" Visibility="Collapsed"
                  AutomationProperties.Name="{Binding Text, ElementName=NavText6}">
            <DockPanel>
              <TextBlock Style="{StaticResource Glyph}" Text="&#xE8F2;" FontSize="{DynamicResource IconNav}" VerticalAlignment="Top" Margin="0,2,0,0" Foreground="{DynamicResource AccentText}"/>
              <TextBlock Name="NavText6" Margin="10,0,0,0" TextWrapping="Wrap"/>
            </DockPanel>
          </Button>
          <Button Name="Btn_Wiki" Style="{StaticResource BaseButton}" HorizontalAlignment="Stretch" HorizontalContentAlignment="Stretch" Margin="0,0,0,8" Padding="14,10" Visibility="Collapsed"
                  AutomationProperties.Name="{Binding Text, ElementName=NavText7}">
            <DockPanel>
              <TextBlock Style="{StaticResource Glyph}" Text="&#xE736;" FontSize="{DynamicResource IconNav}" VerticalAlignment="Top" Margin="0,2,0,0" Foreground="{DynamicResource AccentText}"/>
              <TextBlock Name="NavText7" Margin="10,0,0,0" TextWrapping="Wrap"/>
            </DockPanel>
          </Button>
          <Button Name="Btn_SendLogs" Style="{StaticResource BaseButton}" HorizontalAlignment="Stretch" HorizontalContentAlignment="Stretch" Margin="0,0,0,10" Padding="12,8"
                  AutomationProperties.Name="{Binding Text, ElementName=NavText4}">
            <DockPanel>
              <TextBlock Style="{StaticResource Glyph}" Text="&#xE724;" FontSize="{DynamicResource IconSmall}" VerticalAlignment="Top" Margin="0,2,0,0"/>
              <TextBlock Name="NavText4" Margin="10,0,0,0" TextWrapping="Wrap"/>
            </DockPanel>
          </Button>
          <!-- Help and settings with a word next to the symbol: a symbol alone is not understood by everybody -->
          <Button Name="Btn_Help" Style="{StaticResource NavButton}" Margin="0,0,0,2" AutomationProperties.Name="{Binding Text, ElementName=NavTextHelp}">
            <DockPanel>
              <TextBlock Style="{StaticResource Glyph}" Text="&#xE897;" FontSize="{DynamicResource IconNav}" Width="{DynamicResource IconNavBox}" VerticalAlignment="Top" Margin="0,2,0,0"/>
              <TextBlock Name="NavTextHelp" Margin="10,0,0,0" TextWrapping="Wrap" VerticalAlignment="Center"/>
            </DockPanel>
          </Button>
          <Button Name="Btn_Settings" Style="{StaticResource NavButton}" Margin="0,0,0,10" AutomationProperties.Name="{Binding Text, ElementName=NavTextSettings}">
            <DockPanel>
              <TextBlock Style="{StaticResource Glyph}" Text="&#xE713;" FontSize="{DynamicResource IconNav}" Width="{DynamicResource IconNavBox}" VerticalAlignment="Top" Margin="0,2,0,0"/>
              <TextBlock Name="NavTextSettings" Margin="10,0,0,0" TextWrapping="Wrap" VerticalAlignment="Center"/>
            </DockPanel>
          </Button>
          <!-- State of the service: color, symbol and text (Update-SelfXServiceStatus). -->
          <Border Name="ServicePill" CornerRadius="{StaticResource RadiusControl}" Background="{DynamicResource SurfaceAlt}" Padding="10,7">
            <DockPanel>
              <TextBlock Name="ServiceDot" Style="{StaticResource Glyph}" Text="&#xE9CE;" FontSize="{DynamicResource IconDot}" VerticalAlignment="Top" Margin="0,3,0,0" Foreground="{DynamicResource NeutralFg}"/>
              <StackPanel Name="ServiceText" Margin="10,0,0,0">
                <TextBlock Name="ServiceLabel" Style="{StaticResource Caption}"/>
                <TextBlock Name="VersionLabel" Style="{StaticResource Caption}" Foreground="{DynamicResource TextSecondary}"/>
              </StackPanel>
            </DockPanel>
          </Border>
        </StackPanel>
      </Grid>

      <!-- Content -->
      <!-- Content: opaque, rounded only at the top left corner where it meets the title bar and the navigation. -->
      <Border Grid.Row="1" Grid.Column="1" Background="{DynamicResource ContentBg}" CornerRadius="{StaticResource RadiusPage}" BorderBrush="{DynamicResource Stroke}" BorderThickness="1,1,0,0">
        <Grid Margin="32,26,20,16">
          <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>

          <!-- Line above every page while a solution runs or its result was not seen, and its row is not in view (Get-SelfXRunBar).
               "Show" opens the page of the solution and brings its row into view. -->
          <Border Name="RunBar" CornerRadius="{StaticResource RadiusControl}" Background="{DynamicResource SurfaceAlt}" BorderBrush="{DynamicResource StrokeStrong}" BorderThickness="{StaticResource StrokeThickness}"
                  Padding="12,4" Margin="0,0,12,12" Visibility="Collapsed">
            <DockPanel>
              <Button Name="RunBar_Show" DockPanel.Dock="Right" Style="{StaticResource BaseButton}" VerticalAlignment="Center" Margin="12,0,0,0" AutomationProperties.Name="{Binding Text, ElementName=RunBar_ShowText}">
                <TextBlock Name="RunBar_ShowText" TextWrapping="Wrap"/>
              </Button>
              <Grid VerticalAlignment="Center" Margin="0,0,10,0">
                <TextBlock Name="RunBar_Busy" Style="{StaticResource BusyGlyph}" FontSize="14" Foreground="{DynamicResource AccentText}"/>
                <TextBlock Name="RunBar_Done" Style="{StaticResource Glyph}" Text="&#xE73E;" FontSize="14" Foreground="{DynamicResource OkFg}" Visibility="Collapsed"/>
              </Grid>
              <TextBlock Name="RunBar_Text" VerticalAlignment="Center" TextWrapping="Wrap" Margin="0,8" AutomationProperties.LiveSetting="Polite"/>
            </DockPanel>
          </Border>

          <!-- Page: troubleshooting. One scrolling column: header, status head, search with chips, solutions, "Show more solutions".
               4 pixels left for the focus ring of the first chip (the ScrollViewer cuts at its edge, it gives them back with -4). -->
          <Grid Name="Page_Actions" Grid.Row="1">
          <ScrollViewer Name="Page_Actions_Scroll" VerticalScrollBarVisibility="Auto" Margin="-4,0,0,0">
            <StackPanel Name="Page_Actions_Content" Margin="4,0,12,0">
              <TextBlock Name="Greeting" Style="{StaticResource SubText}" Margin="0,0,0,2"/>
              <TextBlock Name="Main_Title" Style="{StaticResource PageTitle}"/>
              <TextBlock Name="Subtitle" Style="{StaticResource SubText}" Margin="0,4,0,0"/>

              <!-- Status head: one sentence about the device and at most one recommendation (Update-SelfXStatusHead, data only from the
                   status cache). Color, symbol and text; without a device status (terminal server) a neutral sentence without a symbol. -->
              <Border Name="StatusHead" CornerRadius="{StaticResource RadiusCard}" Background="{DynamicResource SurfaceAlt}" BorderBrush="{DynamicResource Stroke}" BorderThickness="{StaticResource StrokeThickness}" Padding="16,12" Margin="0,16,0,0">
                <!-- The recommendation stands right of the sentence; when it would take more than half of the width it moves below the
                     sentence (Update-SelfXStatusHeadLayout), so the sentence never shrinks to a few pixels. -->
                <Grid Name="StatusHead_Grid">
                  <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                  <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
                  <DockPanel VerticalAlignment="Center">
                    <TextBlock Name="StatusHead_Glyph" Style="{StaticResource Glyph}" FontSize="{DynamicResource IconStatusHead}" Margin="0,0,12,0" VerticalAlignment="Center" Visibility="Collapsed"/>
                    <TextBlock Name="StatusHead_Text" FontWeight="SemiBold" TextWrapping="Wrap" VerticalAlignment="Center" AutomationProperties.LiveSetting="Polite"/>
                  </DockPanel>
                  <Button Name="StatusHead_Action" Grid.Column="1" Style="{StaticResource AccentButton}" VerticalAlignment="Center" HorizontalAlignment="Left" Margin="12,0,0,0" Visibility="Collapsed"
                          AutomationProperties.Name="{Binding Text, ElementName=StatusHead_ActionText}">
                    <TextBlock Name="StatusHead_ActionText" Foreground="{DynamicResource AccentFg}" TextWrapping="Wrap"/>
                  </Button>
                </Grid>
              </Border>

              <!-- Search with a visible label; the label is also the name of the search field for screen readers. -->
              <TextBlock Name="SearchLabel" Style="{StaticResource CardTitle}" Margin="0,20,0,8"/>
              <!-- Search: grows with the text size (MinHeight); the whole field shows the focus ring while the text box has the keyboard focus. -->
              <Border Name="SearchBox" CornerRadius="{StaticResource RadiusControl}" Background="{DynamicResource Surface}" MinHeight="{DynamicResource SearchMinHeight}">
                <Border.Style>
                  <Style TargetType="Border">
                    <Setter Property="BorderBrush" Value="{DynamicResource StrokeStrong}"/>
                    <Setter Property="BorderThickness" Value="1"/>
                    <Setter Property="Padding" Value="1"/>
                    <Style.Triggers>
                      <Trigger Property="IsKeyboardFocusWithin" Value="True">
                        <Setter Property="BorderBrush" Value="{DynamicResource FocusOuter}"/>
                        <Setter Property="BorderThickness" Value="2"/>
                        <Setter Property="Padding" Value="0"/>
                      </Trigger>
                    </Style.Triggers>
                  </Style>
                </Border.Style>
                <Grid Margin="10,0,4,0">
                  <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                  <TextBlock Style="{StaticResource Glyph}" Text="&#xE721;" FontSize="{DynamicResource IconSearch}" Foreground="{DynamicResource TextSecondary}"/>
                  <TextBlock Name="SearchHint" Grid.Column="1" Margin="10,0,0,0" VerticalAlignment="Center" TextWrapping="Wrap" Foreground="{DynamicResource TextSecondary}" IsHitTestVisible="False"/>
                  <TextBox Name="FilterTextBox" Grid.Column="1" Margin="6,0,0,0" Background="Transparent" BorderThickness="0" VerticalAlignment="Center" FocusVisualStyle="{x:Null}" MaxLength="100"
                           Foreground="{DynamicResource TextPrimary}" CaretBrush="{DynamicResource TextPrimary}" AutomationProperties.Name="{Binding Text, ElementName=SearchLabel}"
                           AutomationProperties.HelpText="{Binding Text, ElementName=SearchHint}"/>
                  <Button Name="Btn_ClearSearch" Grid.Column="2" Style="{StaticResource IconButton}" Visibility="Collapsed" AutomationProperties.Name="{Binding ToolTip, RelativeSource={RelativeSource Self}}">
                    <TextBlock Style="{StaticResource Glyph}" Text="&#xE711;" FontSize="{DynamicResource IconClear}"/>
                  </Button>
                </Grid>
              </Border>
              <!-- Problem chips (fixed list in the code, texts from the language files): Tab reaches each chip, the arrow keys move between them. -->
              <TextBlock Name="ChipsLabel" Style="{StaticResource Caption}" Foreground="{DynamicResource TextSecondary}" Margin="0,12,0,6"/>
              <WrapPanel Name="ProblemChips" KeyboardNavigation.DirectionalNavigation="Cycle"/>

              <TextBlock Name="Actions_Count" Foreground="{DynamicResource TextSecondary}" Margin="0,10,0,8"/>
              <!-- Hint of the search (Get-SelfXSearchHint): a pointer to a repair of the device status first, then no solution found or only some words. Texts only from
                   the language files; the buttons only clear the search, open the help window or show the device status page. -->
              <Border Name="SearchHintPanel" Style="{StaticResource Card}" Padding="16,14" Margin="0,0,0,10" Visibility="Collapsed">
                <StackPanel>
                  <DockPanel Name="StatusPointerPanel">
                    <Button Name="Btn_SearchStatus" DockPanel.Dock="Right" Style="{StaticResource BaseButton}" VerticalAlignment="Center" Margin="12,0,0,0" AutomationProperties.Name="{Binding Text, ElementName=Btn_SearchStatus_Text}">
                      <TextBlock Name="Btn_SearchStatus_Text" TextWrapping="Wrap"/>
                    </Button>
                    <TextBlock Style="{StaticResource Glyph}" Text="&#xEB51;" FontSize="16" VerticalAlignment="Center" Margin="0,0,12,0" Foreground="{DynamicResource AccentText}"/>
                    <TextBlock Name="StatusPointer_Text" TextWrapping="Wrap" VerticalAlignment="Center" AutomationProperties.LiveSetting="Polite"/>
                  </DockPanel>
                  <StackPanel Name="NoResultsPanel">
                    <DockPanel>
                      <TextBlock Style="{StaticResource Glyph}" Text="&#xE721;" FontSize="{DynamicResource IconNav}" VerticalAlignment="Top" Margin="0,2,12,0" Foreground="{DynamicResource TextSecondary}"/>
                      <TextBlock Name="NoResults_Text" TextWrapping="Wrap" AutomationProperties.LiveSetting="Polite"/>
                    </DockPanel>
                    <WrapPanel Margin="0,10,0,0">
                      <Button Name="Btn_SearchClear" Style="{StaticResource BaseButton}" Margin="0,0,8,0" AutomationProperties.Name="{Binding Text, ElementName=Btn_SearchClear_Text}">
                        <TextBlock Name="Btn_SearchClear_Text" TextWrapping="Wrap"/>
                      </Button>
                      <Button Name="Btn_SearchHelp" Style="{StaticResource BaseButton}" AutomationProperties.Name="{Binding Text, ElementName=Btn_SearchHelp_Text}">
                        <StackPanel Orientation="Horizontal">
                          <TextBlock Style="{StaticResource Glyph}" Text="&#xE897;" FontSize="{DynamicResource IconSmall}" VerticalAlignment="Center" Foreground="{DynamicResource AccentText}"/>
                          <TextBlock Name="Btn_SearchHelp_Text" Margin="8,0,0,0" TextWrapping="Wrap"/>
                        </StackPanel>
                      </Button>
                    </WrapPanel>
                  </StackPanel>
                </StackPanel>
              </Border>
              <ItemsControl Name="ActionsList" ItemTemplate="{StaticResource ActionTemplate}" ItemContainerStyle="{StaticResource ActionItemContainer}" Focusable="False"/>
              <!-- "Show more solutions (n)": opens the more specific solutions of the catalogue below the list; the search always finds all. -->
              <StackPanel Name="MoreSolutions" Margin="0,2,0,12">
                <Button Name="Btn_MoreSolutions" Style="{StaticResource LinkButton}" AutomationProperties.Name="{Binding Text, ElementName=Btn_MoreSolutions_Text}">
                  <StackPanel Orientation="Horizontal">
                    <TextBlock Name="Btn_MoreSolutions_Glyph" Style="{StaticResource Glyph}" Text="&#xE70D;" FontSize="12" Foreground="{DynamicResource AccentText}"/>
                    <TextBlock Name="Btn_MoreSolutions_Text" Margin="8,0,0,0" FontWeight="SemiBold" TextWrapping="Wrap"/>
                  </StackPanel>
                </Button>
                <TextBlock Name="MoreSolutions_Hint" Style="{StaticResource SubText}" Margin="8,2,0,0"/>
              </StackPanel>
            </StackPanel>
          </ScrollViewer>
          </Grid>

          <!-- Page: device status -->
          <Grid Name="Page_Status" Grid.Row="1" Visibility="Collapsed">
            <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/></Grid.RowDefinitions>
            <DockPanel Margin="0,0,12,0">
              <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center">
__SPIN_STATUS__
                <Button Name="Btn_CheckAll" Style="{StaticResource OutlineIconButton}" AutomationProperties.Name="{Binding ToolTip, RelativeSource={RelativeSource Self}}">
                  <TextBlock Style="{StaticResource Glyph}" Text="&#xE72C;" FontSize="15"/>
                </Button>
              </StackPanel>
              <StackPanel>
                <TextBlock Name="Status_Title" Style="{StaticResource PageTitle}" Focusable="True" KeyboardNavigation.IsTabStop="False" FocusVisualStyle="{StaticResource SelfXFocus}"/>
                <TextBlock Name="Status_Subtitle" Style="{StaticResource SubText}" Margin="0,4,0,0"/>
              </StackPanel>
            </DockPanel>
            <!-- Banner, question of "Fix all problems" and cards scroll together: with a large text size in a small window only the
                 title of the page stays fixed. -->
            <ScrollViewer Name="Page_Status_Scroll" Grid.Row="1" VerticalScrollBarVisibility="Auto">
              <StackPanel>
                <Border Name="Status_Banner" CornerRadius="{StaticResource RadiusCard}" Background="{DynamicResource InfoBg}" Padding="20,16" Margin="0,18,24,16">
                  <DockPanel>
                    <Button Name="Btn_FixAll" DockPanel.Dock="Right" Style="{StaticResource PrimaryButton}" VerticalAlignment="Center" Margin="12,0,0,0" Visibility="Collapsed"
                            AutomationProperties.Name="{Binding Text, ElementName=Btn_FixAll_Text}">
                      <StackPanel Orientation="Horizontal">
                        <TextBlock Style="{StaticResource Glyph}" Text="&#xE90F;" FontSize="13" Foreground="{DynamicResource RunButtonFg}"/>
                        <TextBlock Name="Btn_FixAll_Text" Margin="8,0,0,0" Foreground="{DynamicResource RunButtonFg}"/>
                      </StackPanel>
                    </Button>
                    <TextBlock Name="Status_BannerGlyph" Style="{StaticResource Glyph}" Text="&#xE946;" FontSize="18" Margin="0,0,12,0" VerticalAlignment="Top"/>
                    <StackPanel>
                      <!-- Result of the checks: read out by screen readers when it changes (Send-SelfXLiveRegion). -->
                      <TextBlock Name="Status_BannerTitle" FontWeight="SemiBold" TextWrapping="Wrap" AutomationProperties.LiveSetting="Polite"/>
                      <TextBlock Name="Status_BannerText" Style="{StaticResource SubText}" Margin="0,2,0,0"/>
                      <Button Name="Btn_StatusCopilot" Style="{StaticResource BaseButton}" HorizontalAlignment="Left" Margin="0,10,0,0" Padding="12,5" Visibility="Collapsed"/>
                    </StackPanel>
                  </DockPanel>
                </Border>
                <!-- "Fix all problems": the question stands here, above the cards in their scroll area (a long question with large text can be scrolled, its buttons stay reachable), like the confirmation of every solution (B44): what each repair does, the consequences
                     only where a repair has them, the repairs that stay out with their reason. Texts only from the language files. No default button. -->
                <Border Name="FixAllConfirm" CornerRadius="{StaticResource RadiusControl}" Background="{DynamicResource SurfaceAlt}" Margin="0,0,24,16" Visibility="Collapsed">
                  <Border.Style>
                    <Style TargetType="Border">
                      <Setter Property="BorderBrush" Value="{DynamicResource StrokeStrong}"/>
                      <Setter Property="BorderThickness" Value="1"/>
                      <Setter Property="Padding" Value="14,12"/>
                      <Style.Triggers>
                        <Trigger Property="IsKeyboardFocusWithin" Value="True">
                          <Setter Property="BorderBrush" Value="{DynamicResource FocusOuter}"/>
                          <Setter Property="BorderThickness" Value="2"/>
                          <Setter Property="Padding" Value="13,11"/>
                        </Trigger>
                      </Style.Triggers>
                    </Style>
                  </Border.Style>
                  <StackPanel>
                    <TextBlock Name="FixAll_Question" Text="{DynamicResource Str_Flow_Confirm_Question}" FontWeight="SemiBold" TextWrapping="Wrap" Focusable="True"
                               FocusVisualStyle="{StaticResource SelfXFocus}" AutomationProperties.HeadingLevel="Level3"/>
                    <TextBlock Name="FixAll_Intro" TextWrapping="Wrap" Margin="0,8,0,0"/>
                    <ItemsControl Name="FixAll_Items" Focusable="False" ItemContainerStyle="{StaticResource FixAllRepairItemContainer}" Margin="0,2,0,0">
                      <ItemsControl.ItemTemplate>
                        <DataTemplate>
                          <StackPanel Margin="0,6,0,0">
                            <TextBlock Text="{Binding Name}" FontWeight="SemiBold" TextWrapping="Wrap"/>
                            <TextBlock Text="{Binding What}" Foreground="{DynamicResource TextSecondary}" TextWrapping="Wrap" Margin="0,2,0,0"/>
                          </StackPanel>
                        </DataTemplate>
                      </ItemsControl.ItemTemplate>
                    </ItemsControl>
                    <StackPanel Name="FixAll_ConsPanel" Visibility="Collapsed">
                      <TextBlock Text="{DynamicResource Str_Plain_Loses_Label}" FontWeight="SemiBold" TextWrapping="Wrap" Margin="0,10,0,0"/>
                      <ItemsControl Name="FixAll_Cons" Focusable="False" ItemContainerStyle="{StaticResource FixAllConsItemContainer}">
                        <ItemsControl.ItemTemplate>
                          <DataTemplate>
                            <TextBlock Foreground="{DynamicResource TextSecondary}" TextWrapping="Wrap" Margin="0,2,0,0"><Run Text="{Binding Name, Mode=OneWay}" FontWeight="SemiBold"/><Run Text=": "/><Run Text="{Binding Text, Mode=OneWay}"/></TextBlock>
                          </DataTemplate>
                        </ItemsControl.ItemTemplate>
                      </ItemsControl>
                    </StackPanel>
                    <StackPanel Name="FixAll_BlockedPanel" Visibility="Collapsed">
                      <TextBlock Text="{DynamicResource Str_Flow_FixAll_Blocked_Label}" FontWeight="SemiBold" TextWrapping="Wrap" Margin="0,10,0,0"/>
                      <ItemsControl Name="FixAll_Blocked" Focusable="False" ItemContainerStyle="{StaticResource FixAllBlockedItemContainer}">
                        <ItemsControl.ItemTemplate>
                          <DataTemplate>
                            <TextBlock Foreground="{DynamicResource TextSecondary}" TextWrapping="Wrap" Margin="0,2,0,0"><Run Text="{Binding Name, Mode=OneWay}" FontWeight="SemiBold"/><Run Text=": "/><Run Text="{Binding Reason, Mode=OneWay}"/></TextBlock>
                          </DataTemplate>
                        </ItemsControl.ItemTemplate>
                      </ItemsControl>
                    </StackPanel>
                    <TextBlock Text="{DynamicResource Str_Flow_FixAll_After}" TextWrapping="Wrap" Margin="0,10,0,0"/>
                    <DockPanel Margin="0,10,0,0">
                      <TextBlock Style="{StaticResource Glyph}" Text="&#xEA18;" FontSize="14" VerticalAlignment="Top" Margin="0,2,8,0" Foreground="{DynamicResource AccentText}"/>
                      <TextBlock Text="{DynamicResource Str_Flow_System_Note}" TextWrapping="Wrap"/>
                    </DockPanel>
                    <WrapPanel Margin="0,12,0,0">
                      <Button Name="FixAll_Yes" Style="{StaticResource AccentButton}" Margin="0,0,8,8" AutomationProperties.Name="{Binding Text, ElementName=FixAll_Yes_Text}">
                        <TextBlock Name="FixAll_Yes_Text" Foreground="{DynamicResource AccentFg}" TextWrapping="Wrap"/>
                      </Button>
                      <Button Name="FixAll_No" Style="{StaticResource BaseButton}" Margin="0,0,8,8" AutomationProperties.Name="{DynamicResource Str_Flow_Cancel}">
                        <TextBlock Text="{DynamicResource Str_Flow_Cancel}" TextWrapping="Wrap"/>
                      </Button>
                    </WrapPanel>
                    <TextBlock Style="{StaticResource Caption}" Foreground="{DynamicResource TextSecondary}"><Run Text="{DynamicResource Str_Flow_Confirm_EscHint_0}"/><Run Text="{DynamicResource Str_Flow_Confirm_EscHint_1}" FontWeight="Bold" Foreground="{DynamicResource TextPrimary}"/><Run Text="{DynamicResource Str_Flow_Confirm_EscHint_2}"/><Run Text="{DynamicResource Str_Flow_Confirm_EscHint_3}" FontWeight="Bold" Foreground="{DynamicResource TextPrimary}"/><Run Text="{DynamicResource Str_Flow_Confirm_EscHint_4}"/></TextBlock>
                  </StackPanel>
                </Border>
                <ItemsControl Name="StatusCards" ItemTemplate="{StaticResource StatusTemplate}" ItemContainerStyle="{StaticResource CardItemContainer}" ItemsPanel="{StaticResource Wrap}"/>
              </StackPanel>
            </ScrollViewer>
          </Grid>

          <!-- Page: system information -->
          <Grid Name="Page_Info" Grid.Row="1" Visibility="Collapsed">
            <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
            <DockPanel Margin="0,0,12,14">
              <StackPanel DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center">
__SPIN_INFO__
                <Button Name="SysInfo_Refresh" Style="{StaticResource OutlineIconButton}" Margin="0,0,6,0" AutomationProperties.Name="{Binding ToolTip, RelativeSource={RelativeSource Self}}"><TextBlock Style="{StaticResource Glyph}" Text="&#xE72C;" FontSize="15"/></Button>
                <Button Name="SysInfo_Copy" Style="{StaticResource OutlineIconButton}" Margin="0,0,6,0" AutomationProperties.Name="{Binding ToolTip, RelativeSource={RelativeSource Self}}"><TextBlock Style="{StaticResource Glyph}" Text="&#xE8C8;" FontSize="15"/></Button>
                <Button Name="SysInfo_Export" Style="{StaticResource OutlineIconButton}" AutomationProperties.Name="{Binding ToolTip, RelativeSource={RelativeSource Self}}"><TextBlock Style="{StaticResource Glyph}" Text="&#xE74E;" FontSize="15"/></Button>
              </StackPanel>
              <StackPanel>
                <TextBlock Name="SysInfo_Title" Style="{StaticResource PageTitle}"/>
                <TextBlock Name="SysInfo_Status" Style="{StaticResource SubText}" Margin="0,4,0,0" AutomationProperties.LiveSetting="Polite"/>
              </StackPanel>
            </DockPanel>
            <!-- 4 pixels for the focus ring of the first tool tile of a row (the ScrollViewer cuts at its edge); same alignment as before. -->
            <ScrollViewer Grid.Row="1" Grid.RowSpan="2" VerticalScrollBarVisibility="Auto" Margin="-4,0,0,0">
              <StackPanel Margin="4,0,0,0">
                <!-- Connection check as a chain Local -> Internet -> Microsoft -> Company, optionally -> network drives (Get-SelfXConnectionChain), only when the check ran.
                     Each stage with symbol, word and a sentence; the verdict as a sentence. "Check again" collects the information again. -->
                <Border Name="Chain_Card" Style="{StaticResource Card}" Padding="20,16" Margin="0,0,12,14" Visibility="Collapsed">
                  <StackPanel>
                    <DockPanel>
                      <Button Name="Chain_Recheck" DockPanel.Dock="Right" Style="{StaticResource BaseButton}" VerticalAlignment="Top" Margin="12,0,0,0" AutomationProperties.Name="{Binding Text, ElementName=Chain_RecheckText}">
                        <TextBlock Name="Chain_RecheckText" TextWrapping="Wrap"/>
                      </Button>
                      <TextBlock Name="Chain_Title" Style="{StaticResource CardTitle}" VerticalAlignment="Center"/>
                    </DockPanel>
                    <DockPanel Margin="0,10,0,12">
                      <TextBlock Name="Chain_VerdictGlyph" Style="{StaticResource Glyph}" FontSize="16" VerticalAlignment="Top" Margin="0,2,10,0"/>
                      <TextBlock Name="Chain_Verdict" FontWeight="SemiBold" TextWrapping="Wrap" AutomationProperties.LiveSetting="Polite"/>
                    </DockPanel>
                    <ItemsControl Name="Chain_Stages" ItemContainerStyle="{StaticResource StageItemContainer}" Focusable="False">
                      <ItemsControl.ItemTemplate>
                        <DataTemplate>
                          <Grid>
                            <Grid.ColumnDefinitions><ColumnDefinition Width="28"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                            <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
                            <TextBlock Name="StageGlyph" Style="{StaticResource Glyph}" Text="{Binding Glyph}" FontSize="16" HorizontalAlignment="Center" Margin="0,2,0,0" Foreground="{DynamicResource NeutralFg}"/>
                            <!-- Line to the next stage: decoration only. -->
                            <Rectangle Name="StageLine" Grid.Row="1" Width="2" MinHeight="14" Fill="{DynamicResource StrokeStrong}" HorizontalAlignment="Center" Margin="0,4,0,4"/>
                            <StackPanel Grid.Column="1" Grid.RowSpan="2" Margin="6,0,0,10">
                              <TextBlock TextWrapping="Wrap"><Run Text="{Binding Label, Mode=OneWay}" FontWeight="SemiBold"/><Run Text="  "/><Run Text="{Binding StateText, Mode=OneWay}"/></TextBlock>
                              <TextBlock Text="{Binding Explain}" Style="{StaticResource SubText}" Margin="0,2,0,0"/>
                              <TextBlock Text="{Binding Value}" Style="{StaticResource Caption}" Foreground="{DynamicResource TextSecondary}" Margin="0,2,0,0"/>
                            </StackPanel>
                          </Grid>
                          <DataTemplate.Triggers>
                            <DataTrigger Binding="{Binding State}" Value="OK"><Setter TargetName="StageGlyph" Property="Foreground" Value="{DynamicResource OkFg}"/></DataTrigger>
                            <DataTrigger Binding="{Binding State}" Value="Pending"><Setter TargetName="StageGlyph" Property="Foreground" Value="{DynamicResource WarnFg}"/></DataTrigger>
                            <DataTrigger Binding="{Binding State}" Value="Error"><Setter TargetName="StageGlyph" Property="Foreground" Value="{DynamicResource ErrFg}"/></DataTrigger>
                            <DataTrigger Binding="{Binding Last}" Value="True"><Setter TargetName="StageLine" Property="Visibility" Value="Collapsed"/></DataTrigger>
                          </DataTemplate.Triggers>
                        </DataTemplate>
                      </ItemsControl.ItemTemplate>
                    </ItemsControl>
                  </StackPanel>
                </Border>
                <ItemsControl Name="InfoCards" ItemTemplate="{StaticResource InfoTemplate}" ItemContainerStyle="{StaticResource InfoCardItemContainer}" ItemsPanel="{StaticResource Wrap}"/>
                <StackPanel Name="SysInfo_Actions" Margin="0,8,12,0">
              <TextBlock Name="Tools_Title" Style="{StaticResource CardTitle}" Margin="0,0,0,8"/>
              <WrapPanel>
                <Button Name="SysInfo_SyncApps" Style="{StaticResource ToolTile}" AutomationProperties.Name="{Binding Text, ElementName=SysInfo_SyncApps_Label}"><StackPanel><TextBlock Style="{StaticResource Glyph}" Text="&#xE895;" FontSize="20" Foreground="{DynamicResource AccentText}"/><TextBlock Name="SysInfo_SyncApps_Label" Style="{StaticResource Caption}" TextAlignment="Center" Margin="0,6,0,0"/></StackPanel></Button>
                <Button Name="SysInfo_SyncCompliance" Style="{StaticResource ToolTile}" AutomationProperties.Name="{Binding Text, ElementName=SysInfo_SyncCompliance_Label}"><StackPanel><TextBlock Style="{StaticResource Glyph}" Text="&#xE9D5;" FontSize="20" Foreground="{DynamicResource AccentText}"/><TextBlock Name="SysInfo_SyncCompliance_Label" Style="{StaticResource Caption}" TextAlignment="Center" Margin="0,6,0,0"/></StackPanel></Button>
                <Button Name="SysInfo_CompanyPortal" Style="{StaticResource ToolTile}" AutomationProperties.Name="{Binding Text, ElementName=SysInfo_CompanyPortal_Label}"><StackPanel><TextBlock Style="{StaticResource Glyph}" Text="&#xE719;" FontSize="20" Foreground="{DynamicResource AccentText}"/><TextBlock Name="SysInfo_CompanyPortal_Label" Style="{StaticResource Caption}" TextAlignment="Center" Margin="0,6,0,0"/></StackPanel></Button>
                <Button Name="SysInfo_QuickAssist" Style="{StaticResource ToolTile}" AutomationProperties.Name="{Binding Text, ElementName=SysInfo_QuickAssist_Label}"><StackPanel><TextBlock Style="{StaticResource Glyph}" Text="&#xE716;" FontSize="20" Foreground="{DynamicResource AccentText}"/><TextBlock Name="SysInfo_QuickAssist_Label" Style="{StaticResource Caption}" TextAlignment="Center" Margin="0,6,0,0"/></StackPanel></Button>
                <Button Name="SysInfo_MdmDiagnostics" Style="{StaticResource ToolTile}" AutomationProperties.Name="{Binding Text, ElementName=SysInfo_MdmDiagnostics_Label}"><StackPanel><TextBlock Style="{StaticResource Glyph}" Text="&#xE9F9;" FontSize="20" Foreground="{DynamicResource AccentText}"/><TextBlock Name="SysInfo_MdmDiagnostics_Label" Style="{StaticResource Caption}" TextAlignment="Center" Margin="0,6,0,0"/></StackPanel></Button>
                <Button Name="SysInfo_SendLogs" Style="{StaticResource ToolTile}" AutomationProperties.Name="{Binding Text, ElementName=SysInfo_SendLogs_Label}"><StackPanel><TextBlock Style="{StaticResource Glyph}" Text="&#xE724;" FontSize="20" Foreground="{DynamicResource AccentText}"/><TextBlock Name="SysInfo_SendLogs_Label" Style="{StaticResource Caption}" TextAlignment="Center" Margin="0,6,0,0"/></StackPanel></Button>
              </WrapPanel>
                </StackPanel>
              </StackPanel>
            </ScrollViewer>
          </Grid>

          <!-- Message bar: results of actions and the reboot reminder -->
          <Border Grid.Row="2" Name="InfoBar" CornerRadius="{StaticResource RadiusCard}" Background="{DynamicResource InfoBg}" BorderBrush="{DynamicResource Stroke}" BorderThickness="1" Padding="12,4" Margin="0,10,12,0" Visibility="Collapsed">
            <DockPanel>
              <Button Name="InfoBar_Close" DockPanel.Dock="Right" Style="{StaticResource IconButton}" AutomationProperties.Name="{Binding ToolTip, RelativeSource={RelativeSource Self}}"><TextBlock Style="{StaticResource Glyph}" Text="&#xE711;" FontSize="{DynamicResource IconClear}"/></Button>
              <Button Name="InfoBar_Copilot" DockPanel.Dock="Right" Style="{StaticResource BaseButton}" Padding="12,4" Margin="10,0,10,0" VerticalAlignment="Center" Visibility="Collapsed"/>
              <TextBlock Name="InfoBar_Glyph" Style="{StaticResource Glyph}" Text="&#xE946;" FontSize="{DynamicResource IconBar}" Margin="0,0,10,0" VerticalAlignment="Center"/>
              <!-- Results of actions: read out by screen readers when they change (Send-SelfXLiveRegion). -->
              <TextBlock Name="InfoBar_Text" VerticalAlignment="Center" TextWrapping="Wrap" Margin="0,8" AutomationProperties.LiveSetting="Polite"/>
            </DockPanel>
          </Border>
        </Grid>
      </Border>
    </Grid>
  </Border>
</Window>
'@
$MainXaml = $MainXaml.Replace('__STYLES__', $Global:SelfX_StylesXaml).Replace('__TEMPLATES__', $Global:SelfX_TemplatesXaml)
$MainXaml = $MainXaml.Replace('__SPIN_STATUS__', (Get-SelfXSpinnerXaml 'Status_Spinner')).Replace('__SPIN_INFO__', (Get-SelfXSpinnerXaml 'SysInfo_Spinner'))
[xml]$XamlMainWindow = $MainXaml

# Theme dictionary: brushes and texts used by DynamicResource in all windows of SelfX
$Global:SelfX_Theme = New-Object System.Windows.ResourceDictionary

# Create the window and a PowerShell variable for every named control
$Form = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $XamlMainWindow))
$Form.Resources.MergedDictionaries.Add($Global:SelfX_Theme)
$XamlMainWindow.SelectNodes("//*[@Name]") | ForEach-Object {
	$Control = $Form.FindName($_.Name)
	If($Control -ne $null) { Set-Variable -Name "$($_.Name)" -Value $Control -Scope Script }
}

#******************************************************************************
# Theme and branding (Branding section of Tool_Config.xml, theme of the user)
#******************************************************************************
# Accent of the window: Brand_Accent_Color, else Tool_Color, else the accent Pink or Blue (choice of the user in SelfX > Settings, else
# Ui_Accent of Tool_Config.xml, else Pink). The colors of Pink and Blue come from SelfX_Styles.xaml (Branding.ps1, fixed path in the code
# folder). Without that file the former default color Cyan is used. With the design choice off (Show_Theme_Button = False, also by
# policy) only Tool_Theme and Ui_Accent count: the choice of the user is neither read nor deleted. The switch is read once, here.
$Show_Theme_Setting = (Get-SelfXText "Show_Theme_Button" "True") -eq 'True'
$Global:SelfX_AccentChoice = Resolve-SelfXAccentChoice -UserValue $(If($Show_Theme_Setting) { Get-SelfXUserSetting 'Accent' '' } Else { '' }) -ConfigValue (Get-SelfXText 'Ui_Accent' '') -AllowUserChoice $Show_Theme_Setting
If($Global:SelfX_AccentChoice.ConfigState -eq 'Invalid') { Write-SelfXLog 'Ui_Accent in Tool_Config.xml is neither Pink nor Blue: Pink is used.' Warning }
ElseIf($Global:SelfX_AccentChoice.ConfigState -eq 'Missing') { Write-SelfXLog 'Ui_Accent is not set in Tool_Config.xml: Pink is used.' }
Function Update-SelfXWindowAccent
	{
		$Global:SelfX_WindowAccent = Get-SelfXWindowAccent -BrandColor (Get-SelfXText "Brand_Accent_Color" "") -ToolColor (Get-SelfXText "Tool_Color" "") -AccentName $Global:SelfX_AccentChoice.Name
		$Global:SelfX_Accent = $Global:SelfX_WindowAccent.Color
	}
Update-SelfXWindowAccent
Write-SelfXLog "Accent of the window: $($Global:SelfX_WindowAccent.Source) (choice $($Global:SelfX_AccentChoice.Name) from $($Global:SelfX_AccentChoice.Source))."
If($Global:SelfX_WindowAccent.Source -eq 'Fallback') { Write-SelfXLog $Script:SelfXStylesWarning Warning }

# Accent chosen by the user in the settings (Pink or Blue only): saved per user, effective at once in the window; the status icon is
# asked to draw itself again (it reads the choice at every drawing).
Function Set-SelfXUserAccent
	{
		param([ValidateSet('Pink', 'Blue')][string]$Name)
		Set-SelfXUserSetting 'Accent' $Name
		$Global:SelfX_AccentChoice = Resolve-SelfXAccentChoice -UserValue $Name -ConfigValue (Get-SelfXText 'Ui_Accent' '')
		Update-SelfXWindowAccent
		Set-SelfXTheme $Global:SelfX_ThemeChoice
		Update-SelfXWindowIcon
		Write-SelfXLog "Accent of the user: $Name."
		Try { $Signal = [System.Threading.EventWaitHandle]::OpenExisting('Local\SelfX.Tray.Command'); [void]$Signal.Set(); $Signal.Dispose() }
		Catch { Write-SelfXLog 'Status icon not running: it uses the new accent at its next start.' }
	}

# App mode of Windows (Settings > Personalization > Colors). Without the value Windows uses light.
Function Get-SelfXSystemTheme
	{
		$Value = $null
		# Read every 2 seconds by the theme timer: a missing value is normal (light); a key that cannot be read is logged once.
		Try
			{
				$Item = Get-ItemProperty -LiteralPath 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' -ErrorAction Stop
				If($Item.PSObject.Properties['AppsUseLightTheme']) { $Value = $Item.AppsUseLightTheme }
			}
		Catch
			{
				If(-not $Global:SelfX_ThemeReadLogged) { $Global:SelfX_ThemeReadLogged = $True; Write-SelfXLog "App mode of Windows not read ($($_.Exception.GetType().Name)): light is used." }
			}
		If("$Value" -eq '0') { return 'Dark' }
		return 'Light'
	}

# Theme choice Auto (as Windows), Dark or Light; anything else uses Auto.
Function Resolve-SelfXTheme
	{
		param([string]$Theme)
		If($Theme -eq 'Dark') { return 'Dark' }
		If($Theme -eq 'Light') { return 'Light' }
		return (Get-SelfXSystemTheme)
	}

# Applies the theme. In the high contrast mode of Windows every color comes from the system colors (the branding is not used);
# TextScale is the text size of Windows (Get-SelfXTextScale), WPF does not follow it by itself.
Function Set-SelfXTheme
	{
		param([string]$Theme)
		If($Theme -notin @('Auto', 'Dark', 'Light')) { $Theme = 'Auto' }
		$Global:SelfX_ThemeChoice = $Theme
		$Effective = Resolve-SelfXTheme $Theme
		$Global:SelfX_CurrentTheme = $Effective
		$Global:SelfX_HighContrast = [bool][System.Windows.SystemParameters]::HighContrast
		# B68: the colors of the contrast theme in use, so a change to another contrast theme is noticed (Update-SelfXAutoTheme).
		$Global:SelfX_HighContrastKey = $(If($Global:SelfX_HighContrast) { Get-SelfXHighContrastKey } Else { '' })
		$Global:SelfX_TextScale = Get-SelfXTextScale
		If($Global:SelfX_HighContrast) { $Colors = New-SelfXHighContrastColors }
		Else
			{
				$Colors = New-SelfXThemeColors -Theme $Effective -Accent $Global:SelfX_Accent -TitleBarColor (Get-SelfXText "Brand_TitleBar_Color" "") `
					-RunButtonColor (Get-SelfXText "Brand_Run_Button_Color" "") -InfoButtonColor (Get-SelfXText "Brand_Info_Button_Color" "") `
					-DarkSurfaces $(If($Global:SelfX_WindowAccent) { $Global:SelfX_WindowAccent.DarkSurfaces } Else { 'Neutral' })
			}
		Set-SelfXThemeResources -Dictionary $Global:SelfX_Theme -Colors $Colors -TextScale $Global:SelfX_TextScale
		Update-SelfXWindowMaterial -Force
		# The title bar color changes with the design: the tone of the icon in the title bar follows (not defined yet during the first call).
		# B68: a change of the design (also of the contrast theme) draws the icon again and sets the caption colors of the current state.
		$Global:SelfX_WindowIconKey = ''
		If(Get-Command Update-SelfXCaptionColors -ErrorAction SilentlyContinue) { Update-SelfXCaptionColors }
		If(Get-Command Update-SelfXWindowIcon -ErrorAction SilentlyContinue) { Update-SelfXWindowIcon }
	}

#******************************************************************************
# Window frame of Windows 11: Mica behind the title bar and the navigation, the frame mode (light or dark caption buttons) and the
# height of the title bar from the caption buttons. Every unclear case uses the opaque colors of the theme (Get-SelfXMaterialMode).
#******************************************************************************
$Global:SelfX_Hwnd = [IntPtr]::Zero
$Global:SelfX_MaterialKey = ''
Function Update-SelfXWindowMaterial
	{
		param([switch]$Force)
		If(($null -eq $Global:SelfX_Hwnd) -or ($Global:SelfX_Hwnd -eq [IntPtr]::Zero)) { return }
		$DarkFrame = $Global:SelfX_CurrentTheme -eq 'Dark'
		$Wanted = Get-SelfXMaterialMode -HighContrast ([System.Windows.SystemParameters]::HighContrast) -TransparencyEnabled (Get-SelfXTransparencyEnabled) `
			-RemoteSession ([System.Windows.SystemParameters]::IsRemoteSession) -NativeAvailable ([bool]$Global:SelfX_Native)
		# Caption band behind the caption buttons (Get-SelfXCaptionColor): Brand_TitleBar_Color, else the opaque window color (Solid), else
		# Mica (-1). Windows picks light or dark button glyphs for this color itself.
		# In the high contrast mode the company color is not used, also not as caption color.
		$Brand = $(If($Global:SelfX_HighContrast) { '' } Else { Get-SelfXText "Brand_TitleBar_Color" "" })
		$WindowColor = $(If($Global:SelfX_Theme['WindowBg'] -is [System.Windows.Media.SolidColorBrush]) { $C = $Global:SelfX_Theme['WindowBg'].Color; '#{0:X2}{1:X2}{2:X2}' -f $C.R, $C.G, $C.B } Else { '' })
		$Caption = Get-SelfXCaptionColor -BrandColor $Brand -Mode $Wanted -WindowColor $WindowColor
		$Key = "$Wanted|$DarkFrame|$Caption"
		If((-not $Force) -and ($Key -eq $Global:SelfX_MaterialKey)) { return }
		$Result = Set-SelfXWindowMaterial -Handle $Global:SelfX_Hwnd -Mode $Wanted -DarkFrame $DarkFrame -CaptionColor $Caption
		# Windows refused Mica: the caption color follows the mode that is in effect (the opaque window color, not the default of Windows).
		If($Result.Mode -ne $Wanted)
			{
				$Caption = Get-SelfXCaptionColor -BrandColor $Brand -Mode $Result.Mode -WindowColor $WindowColor
				$Result = Set-SelfXWindowMaterial -Handle $Global:SelfX_Hwnd -Mode $Result.Mode -DarkFrame $DarkFrame -CaptionColor $Caption
			}
		# The log names only what Windows accepted.
		If($Key -ne $Global:SelfX_MaterialKey)
			{
				$FrameText = $(If($Result.DarkFrameApplied) { $(If($DarkFrame) { 'dark' } Else { 'light' }) } Else { 'not applied' })
				$CaptionText = $(If(-not $Result.CaptionApplied) { 'not applied' } ElseIf($Caption -ge 0) { '#{0:X6}' -f $Caption } Else { 'Windows' })
				Write-SelfXLog "Window frame: $($Result.Mode) (wanted $Wanted), frame $FrameText, caption color $CaptionText."
			}
		$Global:SelfX_MaterialKey = $Key
		$Global:SelfX_CaptionApplied = [bool]$Result.CaptionApplied
		$Global:SelfX_CaptionColorApplied = [bool]$Result.CaptionApplied -and ($Caption -ge 0)
		# Mica shows only where the window is transparent: the navigation (and the title bar without Brand_TitleBar_Color). The content
		# area and the cards stay opaque.
		If($Result.Mode -eq 'Mica') { $BodyBg.Background = [System.Windows.Media.Brushes]::Transparent }
		Else { $BodyBg.SetResourceReference([System.Windows.Controls.Border]::BackgroundProperty, 'WindowBg') }
		Update-SelfXTitleBar
	}

# The title bar is exactly as high as the caption buttons of Windows (they are drawn at the top edge, not centered), and its text keeps
# clear of them. Read at runtime: the buttons change with the scaling, the maximized state and Windows versions.
Function Update-SelfXTitleBar
	{
		If(($null -eq $Global:SelfX_Hwnd) -or ($Global:SelfX_Hwnd -eq [IntPtr]::Zero) -or ($Form.WindowState -eq 'Minimized')) { return }
		$Dpi = [System.Windows.Media.VisualTreeHelper]::GetDpi($Form)
		$Maximized = $Form.WindowState -eq 'Maximized'
		# Maximized, the window reaches beyond the screen by the frame of Windows: the root keeps the content on the screen.
		$Margin = $(If($Maximized) { Get-SelfXMaximizedMargin } Else { 0 })
		If($Root.Margin.Top -ne $Margin) { $Root.Margin = [System.Windows.Thickness]::new($Margin) }
		$Bounds = Get-SelfXCaptionButtonBounds -Handle $Global:SelfX_Hwnd
		$Metrics = Get-SelfXCaptionFrameMetrics -Handle $Global:SelfX_Hwnd
		# Without the library the caption buttons are as high as the non-client area of a standard window (caption, sizing border and
		# the frame above it, from the system metrics), so they are never cut off.
		$Fallback = [System.Windows.SystemParameters]::WindowNonClientFrameThickness.Top + [System.Windows.SystemParameters]::WindowResizeBorderThickness.Top
		$Height = Get-SelfXTitleBarHeight -DpiScale $Dpi.DpiScaleY -Maximized $Maximized -OverhangPx ($Margin * $Dpi.DpiScaleY) `
			-ButtonBottom $(If($Bounds) { $Bounds.Bottom } Else { 0 }) -CaptionColorApplied ([bool]$Global:SelfX_CaptionColorApplied) `
			-CaptionPx $(If($Metrics) { $Metrics.Caption } Else { 0 }) -SizeFramePx $(If($Metrics) { $Metrics.SizeFrame } Else { 0 }) `
			-PaddedBorderPx $(If($Metrics) { $Metrics.PaddedBorder } Else { 0 }) -VisibleBorderPx $(If($Metrics) { $Metrics.VisibleBorder } Else { 0 }) `
			-FallbackHeight $Fallback
		$TitleRow.Height = [System.Windows.GridLength]::new($Height)
		$Chrome = [System.Windows.Shell.WindowChrome]::GetWindowChrome($Form)
		# The caption area of WindowChrome starts at the bottom edge of the top resize border (Microsoft Learn, CaptionHeight), not at the
		# top edge of the window: the drag area ends with the visible title bar.
		If($Chrome)
			{
				$CaptionHeight = [Math]::Max([double]0, [double]($Height + $Margin - $Chrome.ResizeBorderThickness.Top))
				If($Chrome.CaptionHeight -ne $CaptionHeight) { $Chrome.CaptionHeight = $CaptionHeight }
			}
		# Space of the caption buttons: from their left edge to the right edge of the window, measured from the root.
		# Without the library a generous estimate from the system metrics (Get-SelfXCaptionButtonFallbackWidth), never narrower than the buttons.
		$Reserve = Get-SelfXCaptionButtonFallbackWidth -ButtonWidth ([System.Windows.SystemParameters]::WindowCaptionButtonWidth) -CaptionHeight ([System.Windows.SystemParameters]::WindowCaptionHeight) `
			-FrameRight ([System.Windows.SystemParameters]::WindowNonClientFrameThickness.Right) -ResizeRight ([System.Windows.SystemParameters]::WindowResizeBorderThickness.Right)
		If($Bounds -and ($Form.ActualWidth -gt 0)) { $Reserve = [Math]::Max([double]0, [double](($Form.ActualWidth * $Dpi.DpiScaleX - $Bounds.Left) / $Dpi.DpiScaleX - $Margin)) }
		$Reserve = [Math]::Ceiling($Reserve)
		Set-SelfXTitleBand -Reserve $Reserve
		# The caption buttons stay on the right edge of the screen also for right-to-left languages, where WPF mirrors the layout:
		# then the logical left margin is the physical right one.
		$Gap = $Reserve + 8
		$TitleContent.Margin = $(If($Form.FlowDirection -eq 'RightToLeft') { [System.Windows.Thickness]::new(14 + $Gap, 0, 0, 0) } Else { [System.Windows.Thickness]::new(14, 0, $Gap, 0) })
	}

# Title bar painted by the window when the caption color of Windows does not work (no library, a refused hash, Windows without
# DWMWA_CAPTION_COLOR): opaque in TitleBarBg left of the caption buttons, so the title text (TitleBarFg) is always readable. The place of
# the buttons stays transparent, Windows shows them only there. With a working caption color the title bar stays transparent.
Function Set-SelfXTitleBand
	{
		param([double]$Reserve)
		If($Global:SelfX_CaptionApplied)
			{
				$TitleBand.Background = [System.Windows.Media.Brushes]::Transparent
				$TitleBand.Margin = [System.Windows.Thickness]::new(0)
				return
			}
		$TitleBand.SetResourceReference([System.Windows.Controls.Border]::BackgroundProperty, 'TitleBarBg')
		$TitleBand.Margin = $(If($Form.FlowDirection -eq 'RightToLeft') { [System.Windows.Thickness]::new($Reserve, 0, 0, 0) } Else { [System.Windows.Thickness]::new(0, 0, $Reserve, 0) })
	}

# Margin of the root while maximized (device independent units): the overhang of the window beyond the work area of its screen, read
# from the position of the window; else the sizing and padded border of Windows; else the resize border of the system metrics.
Function Get-SelfXMaximizedMargin
	{
		$Dpi = [System.Windows.Media.VisualTreeHelper]::GetDpi($Form)
		Try
			{
				$Origin = $Form.PointToScreen([System.Windows.Point]::new(0, 0))
				$Work = [System.Windows.Forms.Screen]::FromHandle($Global:SelfX_Hwnd).WorkingArea
				$Overhang = Get-SelfXMaximizedOverhang -WindowLeft $Origin.X -WindowTop $Origin.Y -WorkLeft $Work.Left -WorkTop $Work.Top
				If($null -ne $Overhang) { return $Overhang / $Dpi.DpiScaleY }
			}
		Catch { Write-SelfXLog "Position of the maximized window not read: $($_.Exception.GetType().Name)" Warning }
		$Metrics = Get-SelfXCaptionFrameMetrics -Handle $Global:SelfX_Hwnd
		If($Metrics) { return ($Metrics.SizeFrame + $Metrics.PaddedBorder) / $Dpi.DpiScaleY }
		return [System.Windows.SystemParameters]::WindowResizeBorderThickness.Top
	}

# Theme Auto: follow a change of the Windows app mode while SelfX is open. The frame follows the high contrast mode, the transparency
# effects and a remote session while the window is open; the colors follow the high contrast mode and the sizes the text size of Windows.
Function Update-SelfXAutoTheme
	{
		# B68: also a change from one contrast theme to another (the high contrast mode stays on, its colors change).
		$OtherContrastTheme = $Global:SelfX_HighContrast -and [bool][System.Windows.SystemParameters]::HighContrast -and ((Get-SelfXHighContrastKey) -ne $Global:SelfX_HighContrastKey)
		If(([bool][System.Windows.SystemParameters]::HighContrast -ne $Global:SelfX_HighContrast) -or ((Get-SelfXTextScale) -ne $Global:SelfX_TextScale) -or $OtherContrastTheme)
			{
				Set-SelfXTheme $Global:SelfX_ThemeChoice
				Write-SelfXLog "Display of Windows changed: high contrast $Global:SelfX_HighContrast$(If($OtherContrastTheme) { ' (other contrast theme)' }), text size $Global:SelfX_TextScale %."
				If(Get-Command Update-SelfXLayout -ErrorAction SilentlyContinue) { Update-SelfXLayout }
				return
			}
		Update-SelfXWindowMaterial
		Update-SelfXWindowIcon
		If($Global:SelfX_ThemeChoice -ne 'Auto') { return }
		If((Get-SelfXSystemTheme) -ne $Global:SelfX_CurrentTheme) { Set-SelfXTheme 'Auto' }
	}
Set-SelfXTheme (Resolve-SelfXThemeChoice -UserValue $(If($Show_Theme_Setting) { Get-SelfXUserSetting 'Theme' '' } Else { '' }) -ConfigValue (Get-SelfXText "Tool_Theme" "Auto") -AllowUserChoice $Show_Theme_Setting)
# Animations of the window (turning symbols) only when Windows has animation effects on and no high contrast theme; otherwise a resting
# clock (style BusyGlyph, it follows a change while the window is open).
Write-SelfXLog "Display: text size $Global:SelfX_TextScale %, high contrast $Global:SelfX_HighContrast, animations $([bool]([System.Windows.SystemParameters]::ClientAreaAnimation -and -not [System.Windows.SystemParameters]::HighContrast))."
$Theme_Timer = New-Object System.Windows.Threading.DispatcherTimer
$Theme_Timer.Interval = [TimeSpan]::FromSeconds(2)
$Theme_Timer.Add_Tick({ Update-SelfXAutoTheme })
$Theme_Timer.Start()

$Brand_Logo_Image = Get-SelfXImage -FileName (Get-SelfXText "Brand_Logo" "") -BaseFolder $Current_Folder
If($Brand_Logo_Image -ne $null)
	{
		$Brand_Logo.Source = $Brand_Logo_Image
		$Brand_Logo_Height = 0
		If([int]::TryParse((Get-SelfXText "Brand_Logo_Height" "40"), [ref]$Brand_Logo_Height) -and ($Brand_Logo_Height -ge 16) -and ($Brand_Logo_Height -le 120))
			{
				$Brand_Logo.Height = $Brand_Logo_Height
			}
		$Brand_Logo.Visibility = "Visible"
	}
$Brand_Icon_Image = Get-SelfXImage -FileName (Get-SelfXText "Brand_Icon" "Repair.ico") -BaseFolder $Current_Folder
If($Brand_Icon_Image -ne $null) { $Form.Icon = $Brand_Icon_Image; $AppIcon.Source = $Brand_Icon_Image }
# Taskbar: the window icon (all sizes of an .ico) and the relaunch data of a pinned SelfX.
$Global:SelfX_Icon_Path = Get-SelfXImagePath -Value (Get-SelfXText "Brand_Icon" "Repair.ico") -CodeRoot $Current_Folder
If(-not $Global:SelfX_Icon_Path) { $Global:SelfX_Icon_Path = Join-Path $Current_Folder 'Repair.ico' }
If(($Global:SelfX_Icon_Path -notlike '*.ico') -or -not (Test-Path -LiteralPath $Global:SelfX_Icon_Path -PathType Leaf)) { $Global:SelfX_Icon_Path = Join-Path $Current_Folder 'Repair.ico' }
If(Test-Path -LiteralPath $Global:SelfX_Icon_Path -PathType Leaf)
	{
		Try { $Form.Icon = [System.Windows.Media.Imaging.BitmapFrame]::Create((New-Object Uri $Global:SelfX_Icon_Path)) }
		Catch { Write-SelfXLog "Window icon not loaded ($($_.Exception.GetType().Name)): the icon of the brand image stays." Warning }
	}
# The icon of the window (title bar, Alt+Tab) is the wrench in the accent like the status icon (same drawing source, 16 to 256
# pixels) and follows the choice of the accent while the window is open and the tone of the taskbar. Only the delivered Brand_Icon
# (Repair.ico) is replaced; another icon of the company stays. The taskbar button, shortcuts, SelfX.exe and a pinned button show the
# file icon (the pink tile of Repair.ico, also with the accent Blue): the relaunch icon of SetWindowIdentity below decides the button
# (B64). Without SelfX_Styles.xaml the file icon stays as well.
$Global:SelfX_IconFollowsAccent = Test-SelfXIconFollowsAccent -IconPath $Global:SelfX_Icon_Path -DefaultPath (Join-Path $Current_Folder 'Repair.ico')
$Global:SelfX_WindowIconKey = ''
Function Update-SelfXWindowIcon
	{
		If(-not $Global:SelfX_IconFollowsAccent) { return }
		$Taskbar = Get-SelfXTaskbarTheme
		# The title bar has its own background (TitleBarBg of the theme: Brand_TitleBar_Color, else the window color; with Mica the window color
		# is the best known value): its tone is chosen by contrast, the icon of the window (taskbar, Alt+Tab) keeps the tone of the taskbar.
		$TitleTone = $Taskbar
		# B68: in the contrast mode Windows draws the title bar in its caption color (active or inactive): the wrench of the title bar takes
		# the caption text color, like the title text. Outside the contrast mode nothing changes.
		$Caption = $null
		If($Global:SelfX_HighContrast) { $Caption = Get-SelfXHighContrastCaption -Active ([bool]$Form.IsActive) }
		If($null -ne $Caption) { $TitleTone = 'Contrast' }
		ElseIf($Global:SelfX_Theme['TitleBarBg'] -is [System.Windows.Media.SolidColorBrush]) { $TitleTone = Get-SelfXWindowIconTone -AccentName $Global:SelfX_AccentChoice.Name -TitleBarBg $Global:SelfX_Theme['TitleBarBg'].Color -Fallback $Taskbar }
		$CaptionKey = $(If($null -ne $Caption) { "$($Caption.Background)/$($Caption.Foreground)" } Else { '' })
		$Key = "$($Global:SelfX_AccentChoice.Name)|$Taskbar|$TitleTone|$CaptionKey"
		If($Key -eq $Global:SelfX_WindowIconKey) { return }
		# The key is remembered also after a failure, so a broken drawing is logged once and not every 2 seconds.
		$Global:SelfX_WindowIconKey = $Key
		Try
			{
				$Frame = New-SelfXWindowIconFrame -AccentName $Global:SelfX_AccentChoice.Name -Taskbar $Taskbar
				If($null -eq $Frame) { return }
				$Form.Icon = $Frame
				# Title bar of the window: the picture at 64 pixels, scaled down by WPF to 18 device independent pixels, in the tone of the title bar.
				$TitleFrame = $Frame
				If($null -ne $Caption) { $TitleFrame = New-SelfXWindowIconFrame -KeyColor $Caption.Foreground }
				ElseIf($TitleTone -ne $Taskbar) { $TitleFrame = New-SelfXWindowIconFrame -AccentName $Global:SelfX_AccentChoice.Name -Taskbar $TitleTone }
				If($null -ne $TitleFrame)
					{
						$Title = @($TitleFrame.Decoder.Frames | Where-Object { $_.PixelWidth -eq 64 })[0]
						If($null -ne $Title) { $AppIcon.Source = $Title }
					}
				If($null -ne $Caption) { $TitleTone = 'Contrast ({0}, caption text #{1:X2}{2:X2}{3:X2})' -f $(If($Form.IsActive) { 'active' } Else { 'inactive' }), $Caption.Foreground.R, $Caption.Foreground.G, $Caption.Foreground.B }
				Write-SelfXLog "Window icon drawn: accent $($Global:SelfX_AccentChoice.Name), taskbar $Taskbar, title bar $TitleTone."
			}
		Catch { Write-SelfXLog "Window icon not drawn in the accent ($($_.Exception.GetType().Name)): the file icon stays." Warning }
	}
# B68: title text and title bar of the contrast mode in the caption colors of Windows for the active or inactive window (New-SelfXHighContrastColors
# sets the active ones). Only a change is written; outside the contrast mode nothing happens.
Function Update-SelfXCaptionColors
	{
		If(-not $Global:SelfX_HighContrast) { return }
		$Caption = Get-SelfXHighContrastCaption -Active ([bool]$Form.IsActive)
		If($null -eq $Caption) { return }
		foreach($Pair in @(@('TitleBarBg', $Caption.Background), @('TitleBarFg', $Caption.Foreground)))
			{
				$Current = $Global:SelfX_Theme[$Pair[0]]
				If(($Current -is [System.Windows.Media.SolidColorBrush]) -and ($Current.Color -eq $Pair[1])) { continue }
				$Brush = [System.Windows.Media.SolidColorBrush]::new([System.Windows.Media.Color]$Pair[1])
				$Brush.Freeze()
				$Global:SelfX_Theme[$Pair[0]] = [System.Windows.Media.Brush]$Brush
			}
	}
Update-SelfXWindowIcon
# B68: the caption of the contrast mode differs for the active and the inactive window: text and icon of the title bar follow.
$Form.Add_Activated({ Update-SelfXCaptionColors; Update-SelfXWindowIcon })
$Form.Add_Deactivated({ Update-SelfXCaptionColors; Update-SelfXWindowIcon })
$Form.Add_SourceInitialized({
	Try
		{
			$Handle = (New-Object System.Windows.Interop.WindowInteropHelper($Form)).Handle
			$Launcher = Join-Path $Current_Folder 'SelfX.exe'
			$Command = $(If(Test-Path -LiteralPath $Launcher -PathType Leaf) { "`"$Launcher`"" } Else { '' })
			If(-not $Global:SelfX_Native) { return }
			If(-not [SelfX.SelfXNative]::SetWindowIdentity($Handle, $Global:SelfX_AppId, $Command, $Tool_Name, "$Global:SelfX_Icon_Path,0")) { Write-SelfXLog 'Taskbar identity not set.' Warning }
		}
	Catch { Write-SelfXLog "Taskbar identity not set: $($_.Exception.Message)" Warning }
})
# Frame of the window as soon as it has a handle (before it is shown, so it never flashes in the wrong colors).
$Form.Add_SourceInitialized({
	$Global:SelfX_Hwnd = (New-Object System.Windows.Interop.WindowInteropHelper($Form)).Handle
	If($Global:SelfX_Native) { Write-SelfXLog "DPI awareness of the window: $([SelfX.SelfXNative]::GetWindowDpiLevel($Global:SelfX_Hwnd))." }
	Update-SelfXWindowMaterial -Force
})
$Form.Add_Loaded({ Update-SelfXTitleBar })
# B34: after a change of the display scaling while the window is open, WPF sets the window to the rectangle that Windows suggests but lays
# the content out with the old pixel size of the window (pwsh.exe is system aware, only this thread is Per Monitor v2; measured on Windows
# 11 build 26300: 150 -> 200 % gave a layout of 830 x 560 in a window of 1106 x 747). Once WPF is done, the window is re-synced: one pixel
# narrower and back (Invoke-SelfXWindowResync), so WPF lays the content out at the real size; then the title bar is measured again (it
# needs the right width of the window). The layout is checked against the client size; it does not fit, at most
# $Script:SelfXDpiResyncMaxTries more tries follow, then a warning. Width and Height of the window are never set here: after a change WPF
# converts them with an old DPI ratio (1107 device independent units gave 2952 instead of 2214 pixels at 200 %).
$Script:SelfXDpiResyncDelayMs = 400
$Script:SelfXDpiResyncMaxTries = 2
$Global:SelfX_DpiResync = $null
$Global:SelfX_DpiChangedWhileOpen = $false
$Global:SelfX_DpiResyncTimer = New-Object System.Windows.Threading.DispatcherTimer
$Global:SelfX_DpiResyncTimer.Interval = [TimeSpan]::FromMilliseconds($Script:SelfXDpiResyncDelayMs)
# The wait lets WPF finish the change (it sets the window size and lays out once more); ContextIdle runs after layout and rendering.
$Global:SelfX_DpiResyncTimer.Add_Tick({
	$Global:SelfX_DpiResyncTimer.Stop()
	$Form.Dispatcher.BeginInvoke([Action]{ Invoke-SelfXDpiResyncStep }, [System.Windows.Threading.DispatcherPriority]::ContextIdle) | Out-Null
})
Function Request-SelfXDpiResync
	{
		param([double]$OldDpi, [double]$NewDpi)
		If($OldDpi -eq $NewDpi) { return }
		# After a change WPF keeps an old DPI ratio for RestoreBounds: the size to save on closing comes from the real pixels.
		$Global:SelfX_DpiChangedWhileOpen = $true
		# One run for several changes in a row: a new change starts the wait again and keeps the DPI before the first change.
		If($null -eq $Global:SelfX_DpiResync) { $Global:SelfX_DpiResync = @{ From = $OldDpi; To = $NewDpi; Tries = 0 } }
		Else { $Global:SelfX_DpiResync.To = $NewDpi; $Global:SelfX_DpiResync.Tries = 0 }
		$Global:SelfX_DpiResyncTimer.Stop()
		$Global:SelfX_DpiResyncTimer.Start()
	}
Function Invoke-SelfXDpiResyncStep
	{
		$State = $Global:SelfX_DpiResync
		If($null -eq $State) { return }
		$Change = "$([int]$State.From) -> $([int]$State.To) DPI"
		If(($null -eq $Global:SelfX_Hwnd) -or ($Global:SelfX_Hwnd -eq [IntPtr]::Zero)) { $Global:SelfX_DpiResync = $null; return }
		# Minimized there is nothing to lay out; restoring the window sends its real size to WPF.
		If($Form.WindowState -eq 'Minimized')
			{
				$Global:SelfX_DpiResync = $null
				Write-SelfXLog "Display scaling changed while the window is minimized ($Change): no re-sync."
				return
			}
		# Maximized, Windows sizes the window itself and WPF often follows: the layout is checked first, the window is re-synced only when
		# it does not fit (B67: then with its own WM_SIZE). A normal window is always re-synced first, because WPF may still lay it out with
		# the old size.
		If(($State.Tries -gt 0) -or ($Form.WindowState -eq 'Maximized'))
			{
				$Dpi = [int][Math]::Round([System.Windows.Media.VisualTreeHelper]::GetDpi($Form).PixelsPerInchX)
				$Client = Get-SelfXClientSize -Handle $Global:SelfX_Hwnd
				If($Client -and (Test-SelfXLayoutFit -LayoutWidth $Form.ActualWidth -LayoutHeight $Form.ActualHeight -Dpi $Dpi -ClientWidth $Client.Width -ClientHeight $Client.Height))
					{
						$Global:SelfX_DpiResync = $null
						Write-SelfXLog "Display scaling changed while the window is open ($Change): the layout follows the window ($($State.Tries) re-sync, $($Form.WindowState))."
						return
					}
				If($State.Tries -gt $Script:SelfXDpiResyncMaxTries)
					{
						$Global:SelfX_DpiResync = $null
						Write-SelfXLog "Display scaling changed while the window is open ($Change): the layout still does not fit the window after $($State.Tries) re-syncs." Warning
						return
					}
			}
		$State.Tries++
		# B67: Windows keeps the size of a maximized window, so the step of one pixel has no effect there (measured on Windows 11 build
		# 26300); a maximized window gets its own WM_SIZE with its client size instead and stays maximized.
		If($Form.WindowState -eq 'Maximized') { $Resynced = Invoke-SelfXMaximizedResync -Handle $Global:SelfX_Hwnd }
		Else { $Resynced = Invoke-SelfXWindowResync -Handle $Global:SelfX_Hwnd }
		If(-not $Resynced)
			{
				$Global:SelfX_DpiResync = $null
				Write-SelfXLog "Display scaling changed while the window is open ($Change): the window could not be re-synced (no library or refused by Windows)." Warning
				return
			}
		Update-SelfXTitleBar
		# Check after WPF laid the content out at the new size.
		$Global:SelfX_DpiResyncTimer.Start()
	}
$Form.Add_DpiChanged({
	param($DpiSender, $DpiArgs)
	$Form.Dispatcher.BeginInvoke([Action]{ Update-SelfXTitleBar }, [System.Windows.Threading.DispatcherPriority]::Loaded) | Out-Null
	Request-SelfXDpiResync -OldDpi $DpiArgs.OldDpi.PixelsPerInchX -NewDpi $DpiArgs.NewDpi.PixelsPerInchX
})

#******************************************************************************
# Texts of the window (language file) and texts used by templates and tooltips
#******************************************************************************
# Splits a text with two bold parts ("[b]Esc[/b] cancels. Nothing happens without your “[b]Yes[/b]”.") into five parts: plain, bold,
# plain, bold, plain. The parts are only set as Run.Text, never read as XAML. Any other text (no marks, one pair, nested or open marks,
# for example an own text in Config\Texts) is shown plain in the first part, without the marks.
Function Split-SelfXBoldText
	{
		param([AllowEmptyString()][string]$Text)
		$Plain = '(?:(?!\[/?b\]).)*'
		$Bold = '(?:(?!\[/?b\]).)+'
		$Match = [regex]::Match($Text, "^($Plain)\[b\]($Bold)\[/b\]($Plain)\[b\]($Bold)\[/b\]($Plain)$", [System.Text.RegularExpressions.RegexOptions]::Singleline)
		If($Match.Success) { return @($Match.Groups[1].Value, $Match.Groups[2].Value, $Match.Groups[3].Value, $Match.Groups[4].Value, $Match.Groups[5].Value) }
		return @(($Text -replace '\[/?b\]', ''), '', '', '', '')
	}

$Form.FlowDirection = $SelfX_UI_Language.FlowDirection
# The language tag lets WPF pick the right fonts for Chinese, Japanese, Korean, Arabic, Hindi, Thai ...
Try { $Form.Language = [System.Windows.Markup.XmlLanguage]::GetLanguage($SelfX_UI_Language.Culture) }
Catch { Write-SelfXLog "Language tag of the window not set ($($_.Exception.GetType().Name)): WPF chooses the fonts itself." Warning }

foreach($Pair in @(
	@('Str_Tooltip_Run', 'Tooltip_Run'), @('Str_Action_Running', 'Action_Running_Label'), @('Str_Shield', 'Shield_ToolTip'),
	@('Str_Info_Show', 'Plain_Explain_Button'), @('Str_Info_Hide', 'Solution_Info_Hide'), @('Str_Also_For', 'Also_For_Label'), @('Str_Plain_What_Label', 'Plain_What_Label'), @('Str_Plain_Why_Label', 'Plain_Why_Label'),
	@('Str_Fix', 'Health_Fix'), @('Str_Tooltip_Fix', 'Tooltip_Fix'), @('Str_Flow_Locked_Hint', 'Flow_Locked_Hint'), @('Str_Check_Tooltip', 'Health_Check_Tooltip'), @('Str_Settings_Hint', 'Health_Settings_Hint'),
	@('Str_Copy_Hint', 'SystemInfo_Hint_Text'),
	@('Str_Flow_Confirm_Question', 'Flow_Confirm_Question'), @('Str_Flow_System_Note', 'Flow_System_Note'),
	@('Str_Flow_FixAll_Blocked_Label', 'Flow_FixAll_Blocked_Label'), @('Str_Flow_FixAll_After', 'Flow_FixAll_After'),
	@('Str_Flow_Cancel', 'Button_Cancel'), @('Str_Plain_Keeps_Label', 'Plain_Keeps_Label'), @('Str_Plain_Loses_Label', 'Plain_Loses_Label'),
	@('Str_Plain_Duration_Label', 'Plain_Duration_Label'), @('Str_Flow_Phase_Confirmed', 'Flow_Phase_Confirmed'), @('Str_Flow_Phase_Running', 'Flow_Phase_Running'),
	@('Str_Flow_Phase_Checking', 'Flow_Phase_Checking'), @('Str_Flow_Phase_Result', 'Flow_Phase_Result'), @('Str_Flow_Running_Hint', 'Flow_Running_Hint'),
	@('Str_Flow_NoChange', 'Flow_NoChange'), @('Str_Flow_Copilot', 'Copilot_Guide_Entry_Failed'), @('Str_Flow_Retry', 'Flow_Retry'),
	@('Str_Flow_Helped_Yes', 'Copilot_Guide_Yes_Button'), @('Str_Flow_Helped_No', 'Flow_Helped_No'), @('Str_Flow_Next', 'Flow_Next_Button'), @('Str_Flow_Close', 'Close_Button_Text')))
	{
		$Global:SelfX_Theme[$Pair[0]] = [string](Get-SelfXString $Pair[1])
	}
foreach($State in 'OK', 'Pending', 'Error', 'Unknown') { $Global:SelfX_Theme["Str_Health_$State"] = [string](Get-SelfXInfoText "Health_$State") }
$EscHintParts = Split-SelfXBoldText ([string](Get-SelfXString 'Flow_Confirm_EscHint'))
$Global:SelfX_Theme['Str_Flow_Confirm_EscHint'] = -join $EscHintParts
for($Index = 0; $Index -lt 5; $Index++) { $Global:SelfX_Theme["Str_Flow_Confirm_EscHint_$Index"] = $EscHintParts[$Index] }

$Main_Title_Text = Get-SelfXString 'Main_Title_Text'
$Main_Title.Text = $(If((Get-SelfXText "Show_Computer_Name_MainGUI" "False") -eq 'True') { "$Main_Title_Text ($env:COMPUTERNAME)" } Else { $Main_Title_Text })
$Form.Title = $(If((Get-SelfXText "Show_Computer_Name_title_bar" "False") -eq 'True') { "$Tool_Name ($env:COMPUTERNAME)" } Else { $Tool_Name })
# Right-to-left languages: keep Latin names with brackets (a company name such as "Contoso Help (IT)") in the right order
If($SelfX_UI_Language.FlowDirection -eq 'RightToLeft')
	{
		$LRM = [string][char]0x200E
		$Form.Title = $LRM + $Form.Title + $LRM
	}
$TitleText.Text = $Form.Title
$Subtitle.Text = Get-SelfXString 'Subtitle_Text'
# Greeting: always the neutral text (no name of the user is read). Set only through TextBlock.Text.
$Greeting.Text = [string](Get-SelfXString 'Greeting_Neutral')
$NavText1.Text = Get-SelfXString 'Troubleshooting_Tab_Text'
$NavText2.Text = Get-SelfXString 'Nav_Status_Text'
$NavText3.Text = Get-SelfXString 'SystemInfo_Tab_Text'
$NavText4.Text = Get-SelfXString 'SystemInfo_SendLogs_Text'
$NavText5.Text = Get-SelfXString 'Help_Ticket_Text'
$NavText6.Text = Get-SelfXString 'Copilot_Row_Label'
$NavText7.Text = $(If($Wiki.Name) { $Wiki.Name } Else { Get-SelfXString 'Wiki_Row_Label' })
$Btn_Ticket.ToolTip = Get-SelfXString 'Help_Ticket_Tooltip'
$Btn_Copilot.ToolTip = Get-SelfXString 'Copilot_Row_Text'
$InfoBar_Copilot.Content = Get-SelfXString 'Copilot_Guide_Entry_Failed'
$Btn_StatusCopilot.Content = Get-SelfXString 'Copilot_Row_Label'
$Btn_Wiki.ToolTip = Get-SelfXString 'Wiki_Row_Text'
$Btn_SendLogs.ToolTip = Get-SelfXString 'Tooltip_SendLogs'
$VersionLabel.Text = Get-SelfXString 'Version_Text' $Tool_Version
$SearchLabel.Text = Get-SelfXString 'Search_Label'
$ChipsLabel.Text = Get-SelfXString 'Problem_Chips_Label'
$StatusHead_ActionText.Text = Get-SelfXString 'StatusHead_Action'
$MoreSolutions_Hint.Text = Get-SelfXString 'More_Solutions_Hint'
$Btn_SearchClear_Text.Text = Get-SelfXString 'Search_Clear_Button'
$Btn_SearchHelp_Text.Text = Get-SelfXString 'Nav_Help_Text'
$Btn_SearchStatus_Text.Text = Get-SelfXString 'Search_Status_Button'
$RunBar_ShowText.Text = Get-SelfXString 'Flow_RunBar_Show'
$Chain_Title.Text = Get-SelfXString 'Flow_Chain_Title'
$Chain_RecheckText.Text = Get-SelfXString 'Flow_Chain_Recheck'
# Placeholder with the keyboard shortcut (Ctrl+F); screen readers hear it as help text of the search field, its name is the label above it.
$SearchHint.Text = Get-SelfXString 'Search_Hint_Shortcut' (Get-SelfXString 'Issue_filter_KeyWord_Text')
$Btn_ClearSearch.ToolTip = Get-SelfXString 'Search_Clear_Name'
$Status_Title.Text = Get-SelfXString 'Nav_Status_Text'
$Btn_CheckAll.ToolTip = Get-SelfXString 'Status_CheckAll_Tooltip'
$Btn_FixAll_Text.Text = Get-SelfXString 'Status_FixAll'
$Btn_FixAll.ToolTip = Get-SelfXString 'Status_FixAll_Tooltip'
$SysInfo_Title.Text = Get-SelfXString 'SystemInfo_Title_Text'
$SysInfo_Refresh.ToolTip = (Get-SelfXString 'SystemInfo_Refresh_Text') + ': ' + (Get-SelfXString 'Tooltip_Refresh')
$SysInfo_Copy.ToolTip = (Get-SelfXString 'SystemInfo_Copy_Text') + ': ' + (Get-SelfXString 'Tooltip_Copy')
$SysInfo_Export.ToolTip = (Get-SelfXString 'SystemInfo_Export_Text') + ': ' + (Get-SelfXString 'Tooltip_Export')
# Remote support tool of the tile (Remote Help, else Quick Assist). Remote Help counts as installed when RemoteHelp.exe
# in the Program Files folder (writable only by administrators) is a plain file, no link, and validly signed by
# Microsoft Corporation. Then only Remote Help is offered and Quick Assist is not (one standard in the company).
Function Get-SelfXRemoteHelpPath
	{
		param([string]$Path = (Join-Path $env:ProgramFiles 'Remote Help\RemoteHelp.exe'), [string]$SubjectPattern = 'CN=Microsoft Corporation,*')
		Try
			{
				$Item = Get-Item -LiteralPath $Path -Force -ErrorAction Stop
				If($Item.PSIsContainer -or ($Item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { return $null }
				$Signature = Get-AuthenticodeSignature -LiteralPath $Item.FullName
				If($Signature.Status -ne 'Valid' -or -not $Signature.SignerCertificate -or $Signature.SignerCertificate.Subject -notlike $SubjectPattern) { return $null }
				return $Item.FullName
			}
		Catch { return $null }
	}

# Quick Assist on current Windows is the Microsoft Store app MicrosoftCorporationII.QuickAssist (family name with the publisher ID of
# Microsoft); older builds have System32\quickassist.exe. Read only, for the signed-in user. $False when the packages cannot be read.
Function Test-SelfXQuickAssistPackage
	{
		Try
			{
				$Packages = @(Get-AppxPackage -Name 'MicrosoftCorporationII.QuickAssist' -ErrorAction Stop | Where-Object { "$($_.PackageFamilyName)" -ceq 'MicrosoftCorporationII.QuickAssist_8wekyb3d8bbwe' -and "$($_.Status)" -eq 'Ok' })
				return ($Packages.Count -gt 0)
			}
		Catch
			{
				Write-SelfXLog "Quick Assist: the installed apps could not be read ($($_.Exception.GetType().Name))." 'Warning'
				return $False
			}
	}

# One decision for the tile (System information -> Tools) and the row of the help window: both are shown or both are hidden, and both
# offer the same tool. Never more than one: Remote Help when Get-SelfXRemoteHelpPath found the checked file, else Quick Assist.
#  - Show_SystemInfo_Intune_Actions not True: neither (the tile is part of the tools).
#  - Client (exactly): shown, as before, also when Quick Assist is not installed (the start then opens ms-quick-assist:).
#  - Any other mode (TerminalServer): only with TerminalServer_RemoteHelp On, and only when Remote Help or Quick Assist (System32 file or
#    Store app) is there; otherwise neither, with a log line and no message to the user.
# TerminalServer_RemoteHelp: On or Off (case ignored); missing or empty = Off; any other value = Off and a warning (the value is not
# logged). It can only hide the tile or allow it; it never names a program, a path or an argument.
# -QuickAssistExe and -QuickAssistPackage are probes (the tests replace them); the Store app is read only when it decides something.
Function Get-SelfXRemoteHelpOffer
	{
		param(
			[AllowEmptyString()][string]$Mode,
			[bool]$ShowTools,
			[AllowNull()][AllowEmptyString()][string]$Setting,
			[AllowNull()][AllowEmptyString()][string]$RemoteHelpPath,
			[scriptblock]$QuickAssistExe = { Test-Path -LiteralPath (Join-Path ([Environment]::GetFolderPath('System')) 'quickassist.exe') -PathType Leaf },
			[scriptblock]$QuickAssistPackage = { Test-SelfXQuickAssistPackage }
		)
		$Logs = New-Object System.Collections.Generic.List[object]
		$Value = "$Setting".Trim()
		$SettingOn = $Value -ieq 'On'
		If($Value -and -not $SettingOn -and $Value -ine 'Off') { $Logs.Add([pscustomobject]@{ Level = 'Warning'; Text = 'TerminalServer_RemoteHelp accepts only Off or On; Off is used.' }) }
		$Tool = $(If("$RemoteHelpPath".Trim()) { 'RemoteHelp' } Else { 'QuickAssist' })
		$Visible = $False
		$Reason = ''
		If(-not $ShowTools) { $Reason = 'Tools' }
		ElseIf($Mode -ceq 'Client') { $Visible = $True }
		ElseIf(-not $SettingOn) { $Reason = 'Setting'; $Logs.Add([pscustomobject]@{ Level = 'Info'; Text = 'Terminal server: remote help is not shown (TerminalServer_RemoteHelp is not On).' }) }
		ElseIf($Tool -ceq 'RemoteHelp') { $Visible = $True }
		Else
			{
				$Found = $False
				Try { $Found = [bool](& $QuickAssistExe) -or [bool](& $QuickAssistPackage) }
				Catch { $Logs.Add([pscustomobject]@{ Level = 'Warning'; Text = "Terminal server: Quick Assist could not be checked ($($_.Exception.GetType().Name))." }) }
				If($Found) { $Visible = $True }
				Else { $Reason = 'NotInstalled'; $Logs.Add([pscustomobject]@{ Level = 'Info'; Text = 'Terminal server: TerminalServer_RemoteHelp is On, but neither Remote Help nor Quick Assist is installed; remote help is not shown.' }) }
			}
		return [pscustomobject]@{
			Visible = $Visible
			Tool    = $(If($Visible) { $Tool } Else { '' })
			Path    = $(If($Visible -and $Tool -ceq 'RemoteHelp') { "$RemoteHelpPath".Trim() } Else { '' })
			Reason  = $Reason
			Logs    = $Logs.ToArray()
		}
	}

# Name of the remote help tool as the tile shows it; '' for anything but the two tools of the offer.
Function Get-SelfXRemoteHelpName
	{
		param([AllowEmptyString()][string]$Tool)
		Switch -CaseSensitive ("$Tool") { 'RemoteHelp' { return (Get-SelfXString 'SystemInfo_RemoteHelp_Text') } 'QuickAssist' { return (Get-SelfXString 'SystemInfo_QuickAssist_Text') } }
		return ''
	}

# Start from the row of the help window. The help window is modal over the main window, so a failure is shown in the row itself: the
# field Note with a plain sentence (Support_Remote_Failed, never the message of Windows), in the error color and as a live region.
# Only the type of the error goes to the log. A later start that works hides the sentence again.
Function Invoke-SelfXHelpRemoteHelp
	{
		param($Note, [AllowEmptyString()][string]$Tool = $Global:SelfX_RemoteHelp.Tool)
		Try
			{
				Start-SelfXRemoteHelp
				If($Note) { $Note.Visibility = 'Collapsed' }
			}
		Catch
			{
				Write-SelfXLog "Remote help could not be started ($($_.Exception.GetType().Name))." 'Warning'
				If(-not $Note) { return }
				$Note.Text = Get-SelfXString 'Support_Remote_Failed' (Get-SelfXRemoteHelpName $Tool)
				$Note.SetResourceReference([System.Windows.Controls.Control]::ForegroundProperty, 'ErrFg')
				[System.Windows.Automation.AutomationProperties]::SetLiveSetting($Note, [System.Windows.Automation.AutomationLiveSetting]::Polite)
				$Note.Visibility = 'Visible'
				Send-SelfXLiveRegion $Note
			}
	}

# Opens the support agent from the row of the help window: only the link that Get-SelfXSupportAgent built, nothing is sent or copied. Click
# and failure are logged without the ID and the link: the ID is in the configuration, and logs go to the support. The message of Windows
# would repeat the link, so a failure shows a fixed sentence in the row (error color, live region) and only its type goes to the log.
Function Invoke-SelfXHelpAgent
	{
		param([string]$Uri, $Note)
		$Safe_Uri = $(If(Test-SelfXSupportAgentUri $Uri) { Get-SelfXSafeUri $Uri } Else { $null })
		If(-not $Safe_Uri) { Write-SelfXLog 'The support agent was not opened: the link is not the one of SelfX.' 'Warning'; return }
		Write-SelfXLog 'Help window: the user opens the support agent.'
		Try
			{
				If(-not (Open-SelfXUriUnelevated $Safe_Uri)) { Start-Process $Safe_Uri }
				If($Note) { $Note.Visibility = 'Collapsed' }
			}
		Catch
			{
				Write-SelfXLog "The support agent could not be opened ($($_.Exception.GetType().Name))." 'Warning'
				If(-not $Note) { return }
				$Note.Text = Get-SelfXString 'Support_Agent_Failed'
				$Note.SetResourceReference([System.Windows.Controls.Control]::ForegroundProperty, 'ErrFg')
				[System.Windows.Automation.AutomationProperties]::SetLiveSetting($Note, [System.Windows.Automation.AutomationLiveSetting]::Polite)
				$Note.Visibility = 'Visible'
				Send-SelfXLiveRegion $Note
			}
	}

# The one way to start remote help (the tile and the help window call it). Starts only the tool of the offer: the checked RemoteHelp.exe,
# or Quick Assist as System32\quickassist.exe, else the fixed address ms-quick-assist: (the Store app). Any other tool starts nothing.
# No argument, nothing from the configuration or from the user. Throws when Windows cannot start it; the caller shows the error.
Function Start-SelfXRemoteHelp
	{
		param($Offer = $Global:SelfX_RemoteHelp)
		If(-not $Offer -or -not $Offer.Visible) { Write-SelfXLog 'Remote help was not started: it is not offered on this device.' 'Warning'; return }
		If($Offer.Tool -ceq 'RemoteHelp')
			{
				Start-Process -FilePath $Offer.Path
				Write-SelfXLog 'Remote Help started.'
				return
			}
		# Fail closed: only the two tools of the offer; any other value starts nothing (the value is not logged).
		If($Offer.Tool -cne 'QuickAssist') { Write-SelfXLog 'Remote help was not started: the tool of the offer is not known.' 'Warning'; return }
		$QuickAssist_Exe = Join-Path ([Environment]::GetFolderPath('System')) 'quickassist.exe'
		If(Test-Path -LiteralPath $QuickAssist_Exe -PathType Leaf) { Start-Process -FilePath $QuickAssist_Exe }
		ElseIf(-not (Open-SelfXUriUnelevated 'ms-quick-assist:')) { Start-Process -FilePath 'ms-quick-assist:' }
		Write-SelfXLog 'Quick Assist started.'
	}

$Global:SelfX_RemoteHelp = Get-SelfXRemoteHelpOffer -Mode $Global:SelfX_Environment.Mode -ShowTools ((Get-SelfXText "Show_SystemInfo_Intune_Actions" "True") -eq 'True') `
	-Setting (Get-SelfXText "TerminalServer_RemoteHelp" "") -RemoteHelpPath (Get-SelfXRemoteHelpPath)
foreach($Line in $Global:SelfX_RemoteHelp.Logs) { Write-SelfXLog $Line.Text $Line.Level }
$Tools_Title.Text = Get-SelfXString 'Tools_Title_Text'
foreach($Tool in 'SyncApps', 'SyncCompliance', 'CompanyPortal', 'QuickAssist', 'MdmDiagnostics', 'SendLogs')
	{
		(Get-Variable "SysInfo_$($Tool)_Label").Value.Text = Get-SelfXString "SystemInfo_$($Tool)_Text"
		(Get-Variable "SysInfo_$Tool").Value.ToolTip = Get-SelfXString "Tooltip_$Tool"
	}
If($Global:SelfX_RemoteHelp.Tool -ceq 'RemoteHelp')
	{
		$SysInfo_QuickAssist_Label.Text = Get-SelfXString 'SystemInfo_RemoteHelp_Text'
		$SysInfo_QuickAssist.ToolTip = Get-SelfXString 'Tooltip_RemoteHelp'
	}
# The help window shows its row only when the tile is visible (Get-SelfXRemoteHelpOffer).
If(-not $Global:SelfX_RemoteHelp.Visible) { $SysInfo_QuickAssist.Visibility = 'Collapsed' }
$InfoBar_Close.ToolTip = Get-SelfXString 'Close_Button_Text'
# Next step after a failure: "Create a ticket" with the ticket function, else "Help and support" (the same help window as the navigation).
$Global:SelfX_Theme['Str_Flow_Ticket'] = [string]$(If($Ticket_Available) { Get-SelfXString 'Ticket_Button' } Else { Get-SelfXString 'Nav_Help_Text' })

# Entry points of the Copilot hand-over: only when it is available (switched on, valid address, mode Client). The message bar offers it after a failed
# action, the status page when at least one card shows an error or a warning ("Fix soon"). The help window and the navigation button are always there.
Function Test-SelfXCopilotOffer
	{
		param([bool]$Available, [ValidateSet('ActionFailed', 'Status')][string]$Entry, [int]$Issues = 0)
		If(-not $Available) { return $False }
		If($Entry -eq 'Status') { return ($Issues -gt 0) }
		return $True
	}

#******************************************************************************
# Message bar. $msgbar keeps the methods of the former alert bar (Clear, SetSuccessAlert, ...).
#******************************************************************************
Function Show-SelfXMessageBar
	{
		param([ValidateSet('Info', 'Success', 'Warning', 'Error')][string]$Kind, [string]$Text, [bool]$AskCopilot = $False)
		$Look = @{ Info = @('InfoBg', 'AccentText', 0xE946); Success = @('OkBg', 'OkFg', 0xE930); Warning = @('WarnBg', 'WarnFg', 0xE7BA); Error = @('ErrBg', 'ErrFg', 0xEA39) }[$Kind]
		$InfoBar.SetResourceReference([System.Windows.Controls.Border]::BackgroundProperty, $Look[0])
		$InfoBar_Glyph.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, $Look[1])
		$InfoBar_Glyph.Text = [string][char]$Look[2]
		# "Not solved? Ask Copilot" only after a failed action (the caller says so) and only when Copilot Chat is available.
		$InfoBar_Copilot.Visibility = $(If($Kind -eq 'Error' -and $AskCopilot -and (Test-SelfXCopilotOffer -Available $Copilot_Available -Entry 'ActionFailed')) { 'Visible' } Else { 'Collapsed' })
		$InfoBar.Visibility = 'Visible'
		# Visible first, then the text: screen readers announce every message, also the same text a second time (live region).
		$InfoBar_Text.Text = ''
		$InfoBar_Text.Text = $Text
		# Every message of the window is logged, so the support can follow what the user saw.
		Write-SelfXLog "Message ($Kind): $Text" $(Switch($Kind) { 'Error' { 'Error' } 'Warning' { 'Warning' } Default { 'Info' } })
	}
$msgbar = New-Object PSObject
$msgbar | Add-Member ScriptMethod Clear { $InfoBar.Visibility = 'Collapsed' }
$msgbar | Add-Member ScriptMethod SetInformationAlert { param($Text) Show-SelfXMessageBar Info $Text }
$msgbar | Add-Member ScriptMethod SetSuccessAlert { param($Text) Show-SelfXMessageBar Success $Text }
$msgbar | Add-Member ScriptMethod SetWarningAlert { param($Text) Show-SelfXMessageBar Warning $Text }
$msgbar | Add-Member ScriptMethod SetDangerAlert { param($Text, $AskCopilot) Show-SelfXMessageBar Error $Text ([bool]$AskCopilot) }
$InfoBar_Close.Add_Click({ $msgbar.Clear() })
$InfoBar_Copilot.Add_Click({ Show-SelfXCopilotDialog })
$Btn_StatusCopilot.Add_Click({ Show-SelfXCopilotDialog })

#******************************************************************************
# Dialogs in the SelfX style (confirmation, information, help, settings, about)
#******************************************************************************
# Element that had the keyboard focus when a dialog opened (New-SelfXDialog), until the dialog is closed.
$Global:SelfX_DialogOpeners = New-Object 'System.Collections.Generic.Dictionary[System.Windows.Window,object]'
# Creates a dialog window with the shared styles and theme. Content is XAML placed below the title.
Function New-SelfXDialog
	{
		param([string]$Title, [string]$ContentXaml, [int]$Width = 480)
		$DialogXaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        WindowStyle="None" ResizeMode="NoResize" SizeToContent="Height" ShowInTaskbar="False" WindowStartupLocation="CenterOwner"
        Background="{DynamicResource Surface}" FontFamily="Segoe UI Variable Text, Segoe UI" FontSize="{DynamicResource FontBody}"
        Foreground="{DynamicResource TextPrimary}" UseLayoutRounding="True" TextOptions.TextFormattingMode="Display"
        AutomationProperties.IsDialog="True" KeyboardNavigation.TabNavigation="Cycle" KeyboardNavigation.ControlTabNavigation="Cycle">
  <Window.Resources>
__STYLES__
  </Window.Resources>
  <Border Background="{DynamicResource Surface}" BorderBrush="{DynamicResource StrokeStrong}" BorderThickness="1">
    <StackPanel Margin="28,22,28,24">
      <DockPanel Name="DialogHeader" Background="Transparent" Margin="0,0,0,12">
        <TextBlock Name="DialogGlyph" Style="{StaticResource Glyph}" FontSize="20" Margin="0,0,12,0" Foreground="{DynamicResource AccentText}" Visibility="Collapsed"/>
        <TextBlock Name="DialogTitle" FontSize="{DynamicResource FontSubtitle}" FontWeight="SemiBold" TextWrapping="Wrap" AutomationProperties.HeadingLevel="Level1"/>
      </DockPanel>
__CONTENT__
    </StackPanel>
  </Border>
</Window>
'@
		$DialogXaml = $DialogXaml.Replace('__STYLES__', $Global:SelfX_StylesXaml).Replace('__CONTENT__', $ContentXaml)
		$Dialog = [Windows.Markup.XamlReader]::Parse($DialogXaml)
		$Dialog.Resources.MergedDictionaries.Add($Global:SelfX_Theme)
		$Dialog.Width = $Width
		$Dialog.FlowDirection = $Form.FlowDirection
		$Dialog.Language = $Form.Language
		$Dialog.Title = $Title
		$Dialog.FindName('DialogTitle').Text = $Title
		If($Form.IsLoaded) { $Dialog.Owner = $Form } Else { $Dialog.WindowStartupLocation = 'CenterScreen' }
		$Dialog.FindName('DialogHeader').Add_MouseLeftButtonDown({
			# DragMove fails when the mouse button is already up again: the dialog just stays where it is.
			Try { [System.Windows.Window]::GetWindow($this).DragMove() } Catch { Write-SelfXLog "Dialog not moved ($($_.Exception.GetType().Name))." }
		})
		# After the dialog the keyboard focus goes back to the element that opened it (for example the button), when it is still there.
		# Kept per dialog outside of Tag (some dialogs use Tag themselves).
		$Global:SelfX_DialogOpeners[$Dialog] = [System.Windows.Input.Keyboard]::FocusedElement
		$Dialog.Add_Closed({
			$Opener = $Global:SelfX_DialogOpeners[$this]
			[void]$Global:SelfX_DialogOpeners.Remove($this)
			Restore-SelfXFocus $Opener
		})
		return $Dialog
	}

# Shows a message with one or two buttons; returns "Affirmative" or "Negative" (like the former MahApps dialogs).
Function Show-SelfXDialog
	{
		param(
			[string]$Title,
			[string]$Message,
			[string]$AffirmativeText,
			[string]$NegativeText = '',
			[ValidateSet('Info', 'Question', 'Warning')][string]$Kind = 'Info',
			# Kept for the callers: no dialog has a default button any more (Enter on the focused button still works, Escape cancels).
			[switch]$NoDefault
		)
		# The text gets the keyboard focus when the dialog opens: screen readers read it first, and Enter never confirms by accident.
		$Content = @'
      <!-- The focus ring of the text lies 4 pixels outside it; a ScrollViewer cuts at its edge, so the text keeps 4 pixels and the ScrollViewer
           gives them back (same alignment as before). -->
      <ScrollViewer MaxHeight="420" VerticalScrollBarVisibility="Auto" Margin="-4"><TextBlock Name="DialogText" Margin="4" TextWrapping="Wrap" Focusable="True" FocusVisualStyle="{StaticResource SelfXFocus}"/></ScrollViewer>
      <WrapPanel Orientation="Horizontal" HorizontalAlignment="Right" Margin="0,22,0,0">
        <Button Name="DialogYes" Style="{StaticResource PrimaryButton}" MinWidth="110" Margin="0,0,0,8"/>
        <Button Name="DialogNo" Style="{StaticResource BaseButton}" MinWidth="110" Margin="8,0,0,8" IsCancel="True"/>
      </WrapPanel>
'@
		$Dialog = New-SelfXDialog -Title $Title -ContentXaml $Content
		$Glyph = $Dialog.FindName('DialogGlyph')
		$Glyph.Text = [string][char]@{ Info = 0xE946; Question = 0xE9CE; Warning = 0xE7BA }[$Kind]
		If($Kind -eq 'Warning') { $Glyph.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, 'WarnFg') }
		$Glyph.Visibility = 'Visible'
		$Dialog.FindName('DialogText').Text = $Message
		$Yes = $Dialog.FindName('DialogYes')
		$No = $Dialog.FindName('DialogNo')
		$Yes.Content = $AffirmativeText
		$Dialog.Add_ContentRendered({ [void]$this.FindName('DialogText').Focus() })
		$Yes.Add_Click({ $Global:SelfX_DialogResult = 'Affirmative'; [System.Windows.Window]::GetWindow($this).Close() })
		If($NegativeText)
			{
				$No.Content = $NegativeText
				$No.Add_Click({ [System.Windows.Window]::GetWindow($this).Close() })
			}
		Else
			{
				# A single button never runs anything on Escape: only a click confirms.
				$No.Visibility = 'Collapsed'
			}
		$Global:SelfX_DialogResult = 'Negative'
		[void]$Dialog.ShowDialog()
		return $Global:SelfX_DialogResult
	}

# Retry of one Intune app (card "Company apps"): returns the chosen entry of Apps (Id, Name, Problem) or $null.
# One app: a confirmation; several: one button per app. Names are set only as text, never into the XAML.
Function Select-SelfXRetryApp
	{
		param([object[]]$Apps)
		$Apps = @($Apps | Where-Object { "$($_.Id)" -cmatch '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' } | Select-Object -First 20)
		If(-not $Apps.Count) { return $null }
		If($Apps.Count -eq 1)
			{
				$Answer = Show-SelfXDialog -Title (Get-SelfXString 'Health_Apps_Choose_Title') -Message (Get-SelfXString 'Health_Apps_One_Confirm' "$($Apps[0].Name)") `
					-AffirmativeText (Get-SelfXString 'Health_Apps_Button') -NegativeText (Get-SelfXString 'Button_Cancel') -Kind Question
				If($Answer -eq 'Affirmative') { return $Apps[0] }
				return $null
			}
		$Content = @'
      <TextBlock Name="DialogText" TextWrapping="Wrap"/>
      <ScrollViewer MaxHeight="320" VerticalScrollBarVisibility="Auto" Margin="-4,10,-4,0"><StackPanel Name="DialogApps" Margin="4"/></ScrollViewer>
      <StackPanel Orientation="Horizontal" HorizontalAlignment="Right" Margin="0,22,0,0">
        <Button Name="DialogNo" Style="{StaticResource BaseButton}" MinWidth="110" IsCancel="True"/>
      </StackPanel>
'@
		$Dialog = New-SelfXDialog -Title (Get-SelfXString 'Health_Apps_Choose_Title') -ContentXaml $Content
		$Dialog.FindName('DialogText').Text = Get-SelfXString 'Health_Apps_Choose_Text'
		$List = $Dialog.FindName('DialogApps')
		$Global:SelfX_RetryChoice = -1
		For($Number = 0; $Number -lt $Apps.Count; $Number++)
			{
				$Label = New-Object System.Windows.Controls.TextBlock
				$Label.TextWrapping = 'Wrap'
				$Label.Text = Get-SelfXString $(If("$($Apps[$Number].Problem)" -eq 'Stalled') { 'Health_Apps_Stalled_Label' } Else { 'Health_Apps_Failed_Label' }) "$($Apps[$Number].Name)"
				$Choice = New-Object System.Windows.Controls.Button
				$Choice.Style = $Dialog.FindResource('BaseButton')
				$Choice.HorizontalAlignment = 'Stretch'
				$Choice.HorizontalContentAlignment = 'Left'
				$Choice.Margin = '0,0,0,6'
				$Choice.Content = $Label
				$Choice.Tag = $Number
				[System.Windows.Automation.AutomationProperties]::SetName($Choice, $Label.Text)
				$Choice.Add_Click({ $Global:SelfX_RetryChoice = [int]$this.Tag; [System.Windows.Window]::GetWindow($this).Close() })
				[void]$List.Children.Add($Choice)
			}
		$No = $Dialog.FindName('DialogNo')
		$No.Content = Get-SelfXString 'Button_Cancel'
		$No.Add_Click({ [System.Windows.Window]::GetWindow($this).Close() })
		[void]$Dialog.ShowDialog()
		If($Global:SelfX_RetryChoice -ge 0 -and $Global:SelfX_RetryChoice -lt $Apps.Count) { return $Apps[$Global:SelfX_RetryChoice] }
		return $null
	}

#******************************************************************************
# Troubleshooting page: problem chips, search and "Show more solutions"
#******************************************************************************
# Plain explanation of a solution ("What does this solution do?"): What (on a terminal server What_TerminalServer when the language file
# has it) and Why of the text group of the catalogue (<Plain>); without a group the explanation of the catalogue. Display only.
# More: with a text group, the lines of the explanation of the catalogue after the first one (the first is the short text of the row),
# so a longer explanation or a text override of the company stays visible.
Function Get-SelfXActionInfo
	{
		param($Action, [string]$Mode)
		$What = ''
		$Why = ''
		$More = ''
		$Lines = @(("$($Action.Explanation)" -split "\r?\n") | ForEach-Object { $_.Trim() } | Where-Object { $_ })
		$Group = "$($Action.Plain)".Trim()
		If($Group -cmatch '^[A-Za-z0-9_]{1,60}$')
			{
				If($Mode -ceq 'TerminalServer') { $What = "$(Get-SelfXPlainText -Group $Group -Field 'What_TerminalServer')" }
				If(-not $What) { $What = "$(Get-SelfXPlainText -Group $Group -Field 'What')" }
				$Why = "$(Get-SelfXPlainText -Group $Group -Field 'Why')"
			}
		If(-not $What) { return [pscustomobject]@{ What = ($Lines -join "`n"); Why = ''; More = '' } }
		If($Lines.Count -gt 1) { $More = (@($Lines | Select-Object -Skip 1 | Where-Object { $_ -ne $Lines[0] }) -join "`n") }
		return [pscustomobject]@{ What = $What; Why = $Why; More = $More }
	}

# Names for screen readers of the buttons of one solution (B17). Every row has the same buttons, so each name says which solution it is
# about: "Teams does not work properly: start". Only texts of the language file; the name of the solution is the localized catalogue name.
Function Get-SelfXActionAutomationNames
	{
		param([string]$Name)
		return [pscustomobject]@{
			Run = [string](Get-SelfXString 'Action_Run_Named' $Name)
			InfoShow = [string](Get-SelfXString 'Action_Info_Show_Named' $Name)
			InfoHide = [string](Get-SelfXString 'Action_Info_Hide_Named' $Name)
		}
	}

# Names for screen readers of one card of the device status (B21, B17): the item reads "title: state" in words with the detail as help
# text, and the repair and check buttons name their card. The state is a word of the language file, never only a color or a symbol.
Function Get-SelfXCardAutomationNames
	{
		param([string]$Property, [string]$Status, [string]$Detail, [string]$FixText)
		$State = $(Switch -CaseSensitive ($Status) { 'OK' { Get-SelfXInfoText 'Health_OK' } 'Pending' { Get-SelfXInfoText 'Health_Pending' } 'Error' { Get-SelfXInfoText 'Health_Error' } Default { Get-SelfXInfoText 'Health_Unknown' } })
		return [pscustomobject]@{
			ItemName = [string](Get-SelfXString 'Card_Item_Named' $Property $State)
			ItemHelp = [string]$Detail
			FixName = [string](Get-SelfXString 'Card_Fix_Named' $Property $FixText)
			CheckName = [string](Get-SelfXString 'Card_Check_Named' $Property)
		}
	}

# Adds the icon, a one-line explanation, the search words and the plain explanation to the localized catalogue actions.
Function Initialize-SelfXActionDetails
	{
		param([object[]]$Actions, [string]$Mode)
		foreach($Action in @($Actions | Where-Object { $null -ne $_ }))
			{
				$Glyph = $Global:SelfX_CategoryGlyphs[[string]$Action.CategoryId]
				If(-not $Glyph) { $Glyph = 0xE90F }
				$Action | Add-Member -NotePropertyName Glyph -NotePropertyValue ([string][char]$Glyph) -Force
				# Title of the row as shown (B61: Latin bracket groups in right-to-left languages); Name stays the plain text.
				$Action | Add-Member -NotePropertyName Title -NotePropertyValue ([string](Get-SelfXDisplayTitle -Text "$($Action.Name)" -FlowDirection "$($SelfX_UI_Language.FlowDirection)")) -Force
				$Short = (("$($Action.Explanation)" -split "\r?\n") | Where-Object { $_.Trim() } | Select-Object -First 1)
				$Action | Add-Member -NotePropertyName ShortExplanation -NotePropertyValue "$Short".Trim() -Force
				# Search words of the language file (Catalog/Search) as a flat list of texts; an Id that is not a plain name gets none.
				[string[]]$Words = @()
				If("$($Action.Id)" -cmatch '^[A-Za-z0-9_]{1,80}$') { [string[]]$Words = @(Get-SelfXSearchKeywords -Id "$($Action.Id)" | ForEach-Object { $_ }) }
				$Action | Add-Member -NotePropertyName Keywords -NotePropertyValue $Words -Force
				$Info = Get-SelfXActionInfo -Action $Action -Mode $Mode
				$Action | Add-Member -NotePropertyName InfoWhat -NotePropertyValue $Info.What -Force
				$Action | Add-Member -NotePropertyName InfoWhy -NotePropertyValue $Info.Why -Force
				$Action | Add-Member -NotePropertyName InfoMore -NotePropertyValue $Info.More -Force
				# Names of the entries that belong to this solution (Part_Of), and those of them that fit the search (Get-SelfXActionView).
				$Action | Add-Member -NotePropertyName AlsoFor -NotePropertyValue '' -Force
				$Action | Add-Member -NotePropertyName SearchMatch -NotePropertyValue '' -Force
				# Help text of the row for screen readers: the short text, with a search also the entries that fit (Update-SelfXActionList).
				$Action | Add-Member -NotePropertyName RowHelp -NotePropertyValue "$($Action.ShortExplanation)" -Force
				# Names of the start and info button for screen readers (B17).
				$Automation = Get-SelfXActionAutomationNames -Name "$($Action.Name)"
				$Action | Add-Member -NotePropertyName RunName -NotePropertyValue $Automation.Run -Force
				$Action | Add-Member -NotePropertyName InfoShowName -NotePropertyValue $Automation.InfoShow -Force
				$Action | Add-Member -NotePropertyName InfoHideName -NotePropertyValue $Automation.InfoHide -Force
				# True while the explanation is open in the row ("What does this solution do?").
				$Action | Add-Member -NotePropertyName InfoOpen -NotePropertyValue $False -Force
				# True while the action runs (start button shows a rotating icon, see ActionTemplate).
				$Action | Add-Member -NotePropertyName Running -NotePropertyValue $False -Force
			}
	}
Initialize-SelfXActionDetails -Actions @($Global:SelfX_Quick_Actions + $Global:SelfX_Detailed_Actions) -Mode "$($Global:SelfX_Environment.Mode)"

# Words of a search: split at white space, only words with at least one letter or digit, at most 8 of them (the rest is ignored). A word
# of only signs or invisible characters (for example "-", a soft hyphen, a zero width space or a control character) is left out: the
# comparison of the current culture ignores such characters, so the word would fit every text. Empty, only spaces or only such words =
# no words. Callers collect with @().
Function Get-SelfXSearchWords
	{
		param([string]$Search)
		$Words = foreach($Word in @("$Search" -split '\s+'))
			{
				for($Index = 0; $Index -lt $Word.Length; $Index++) { If([char]::IsLetterOrDigit($Word, $Index)) { $Word; break } }
			}
		@($Words) | Select-Object -First 8
	}

# True when every word of the search is part of the name, the short text or a search word of the action; the words may stand in
# different fields, case does not matter. An empty search matches every action. The search text stays in the window: it is never sent,
# started, logged or used as a path.
Function Test-SelfXActionMatch
	{
		param($Action, [string]$Search)
		$Words = @(Get-SelfXSearchWords -Search $Search)
		If(-not $Words.Count) { return $True }
		$Fields = @(@("$($Action.Name)", "$($Action.ShortExplanation)") + @($Action.Keywords | ForEach-Object { "$_" }) | Where-Object { $_ })
		foreach($Word in $Words)
			{
				$Found = $False
				foreach($Field in $Fields) { If($Field.IndexOf($Word, [StringComparison]::CurrentCultureIgnoreCase) -ge 0) { $Found = $True; break } }
				If(-not $Found) { return $False }
			}
		return $True
	}

# Words of the search for any word (Get-SelfXActionView): the words of Get-SelfXSearchWords (at most 8, each with a letter or a digit),
# each once (case does not matter, the comparison of the current culture).
Function Get-SelfXAnyWords
	{
		param([string]$Search)
		$Seen = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::CurrentCultureIgnoreCase)
		foreach($Word in @(Get-SelfXSearchWords -Search $Search)) { If($Seen.Add($Word)) { $Word } }
	}

# For every word, the positions (in $Actions) of the actions that it fits: part of the name, the short text or a search word, the same
# fields and the same comparison as Test-SelfXActionMatch (no pattern is built from the search text). The texts of every action are read
# once. Only reads: it grants and starts nothing. Result: one int array per word, in the order of $Words.
Function Get-SelfXActionWordHits
	{
		param([object[]]$Actions, [string[]]$Words)
		$Fields = New-Object 'System.Collections.Generic.List[string[]]'
		foreach($Action in @($Actions))
			{
				If($null -eq $Action) { $Fields.Add([string[]]@()); continue }
				$Fields.Add([string[]]@(@("$($Action.Name)", "$($Action.ShortExplanation)") + @($Action.Keywords | ForEach-Object { "$_" }) | Where-Object { $_ }))
			}
		$Result = New-Object 'System.Collections.Generic.List[int[]]'
		foreach($Word in @($Words))
			{
				$Hits = New-Object 'System.Collections.Generic.List[int]'
				for($Index = 0; $Index -lt $Fields.Count; $Index++)
					{
						foreach($Field in $Fields[$Index]) { If($Field.IndexOf("$Word", [StringComparison]::CurrentCultureIgnoreCase) -ge 0) { $Hits.Add($Index); break } }
					}
				$Result.Add([int[]]$Hits.ToArray())
			}
		return ,$Result.ToArray()
	}

# For every solution the position of the one whose row shows it: its own position, or that of the entry that its Part_Of names. Only an
# entry with the same script and the same Context that has no Part_Of itself can take it over, so a row never starts anything else than the
# entry it stands for. In every other case (no such entry, no script, an entry of a company without Part_Of) the solution keeps its own row.
Function Get-SelfXActionOwners
	{
		param([object[]]$Actions)
		$Actions = @($Actions)
		$ById = New-Object 'System.Collections.Generic.Dictionary[string,int]' ([StringComparer]::Ordinal)
		for($Index = 0; $Index -lt $Actions.Count; $Index++) { If("$($Actions[$Index].Id)") { [void]$ById.TryAdd("$($Actions[$Index].Id)", $Index) } }
		$Owners = New-Object 'int[]' $Actions.Count
		for($Index = 0; $Index -lt $Actions.Count; $Index++)
			{
				$Owners[$Index] = $Index
				$Action = $Actions[$Index]
				$OwnerAt = 0
				If(-not "$($Action.Part_Of)" -or -not "$($Action.Script)" -or -not $ById.TryGetValue("$($Action.Part_Of)", [ref]$OwnerAt)) { continue }
				$Owner = $Actions[$OwnerAt]
				If("$($Owner.Part_Of)" -or ("$($Owner.Script)" -ne "$($Action.Script)") -or ("$($Owner.Context)" -cne "$($Action.Context)")) { continue }
				$Owners[$Index] = $OwnerAt
			}
		return ,$Owners
	}

# The rows for the hits of a search: $Positions are the solutions that fit, in the order of the hits, $Hits the number of matching words per
# solution (index = position in $Actions). Every row stands once, at the place of its first hit. SearchMatch of a row gets the names of at
# most 3 entries that belong to it and fit best, and the number of the further ones, "(+2)". When the solution itself fits as well as they do
# and more than 3 of them and more than half of all its entries fit, the search is general (for example "teams") and names none. Display only.
Function Get-SelfXOwnerRows
	{
		param([object[]]$Actions, [int[]]$Owners, [int[]]$Positions, [int[]]$Hits)
		$Best = @{}
		foreach($Position in $Positions)
			{
				$OwnerAt = $Owners[$Position]
				If(-not $Best.ContainsKey($OwnerAt) -or ($Hits[$Position] -gt $Best[$OwnerAt])) { $Best[$OwnerAt] = $Hits[$Position] }
			}
		$Seen = New-Object 'System.Collections.Generic.HashSet[int]'
		foreach($Position in $Positions)
			{
				$OwnerAt = $Owners[$Position]
				If(-not $Seen.Add($OwnerAt)) { continue }
				$Row = $Actions[$OwnerAt]
				If($Row.PSObject.Properties['SearchMatch'])
					{
						$Names = @($Positions | Where-Object { ($_ -ne $OwnerAt) -and ($Owners[$_] -eq $OwnerAt) -and ($Hits[$_] -eq $Best[$OwnerAt]) } | ForEach-Object { "$($Actions[$_].Title)" } | Where-Object { $_ })
						$MaxNames = 3
						$Covered = @($Owners | Where-Object { $_ -eq $OwnerAt }).Count - 1
						$General = ($Hits[$OwnerAt] -ge $Best[$OwnerAt]) -and ($Names.Count -gt $MaxNames) -and ($Names.Count -gt ($Covered / 2))
						If(-not $General) { $Row.SearchMatch = (@($Names | Select-Object -First $MaxNames) -join '; ') + $(If($Names.Count -gt $MaxNames) { " (+$($Names.Count - $MaxNames))" } Else { '' }) }
					}
				$Row
			}
	}

# What the list shows. Without a search: the simple solutions (Quick_Solution of the catalogue) and, when "Show more solutions" is open,
# the more specific ones (Detailed_Solution). With a search: every solution of both lists that matches; the button is hidden.
# Search for any word (Partial): when no solution fits all words of a search with more than one word, the list shows the solutions that fit
# at least one word (Get-SelfXAnyWords). A word that fits more than half of the offered solutions says nothing about the problem ("not",
# "is") and is left out, but only from 10 offered solutions on. Order: more matching words first; among equal counts the rarer words first
# (sum of log(solutions / solutions that the word fits), rounded, so equal sums stay equal); then the order of the lists. When no word is
# left or no solution fits, the list is empty and Partial is false. The search with one word and a hit for all words do not change.
# Solutions with the same name and script are shown once (the first one, a simple one before a more specific one); the one that is left
# out gives its search words to the one that is shown, so the search still finds it.
# Solutions with Part_Of have no row of their own (Get-SelfXActionOwners): the row of the simple solution with the same script stands for
# them and names them (AlsoFor). The search compares every entry on its own, so words of two different problems never count together.
Function Get-SelfXActionView
	{
		param([object[]]$Quick, [object[]]$Detailed, [string]$Search, [bool]$Expanded)
		$Kept = @{}
		$Simple = New-Object System.Collections.Generic.List[object]
		$More = New-Object System.Collections.Generic.List[object]
		foreach($Entry in @(@($Quick | ForEach-Object { ,@('Quick', $_) }) + @($Detailed | ForEach-Object { ,@('More', $_) })))
			{
				$Action = $Entry[1]
				If($null -eq $Action) { continue }
				$Key = "$($Action.Name)|$($Action.Script)".ToLowerInvariant()
				If($Kept.ContainsKey($Key))
					{
						$Owner = $Kept[$Key]
						$Union = New-Object 'System.Collections.Generic.List[string]'
						$Seen = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
						foreach($Word in @($Owner.Keywords) + @($Action.Keywords)) { If("$Word" -and $Seen.Add("$Word")) { $Union.Add("$Word") } }
						If($Owner.PSObject.Properties['Keywords']) { $Owner.Keywords = [string[]]$Union.ToArray() }
						continue
					}
				$Kept[$Key] = $Action
				If($Entry[0] -eq 'Quick') { $Simple.Add($Action) } Else { $More.Add($Action) }
			}
		$Candidates = @(@($Simple.ToArray()) + @($More.ToArray()))
		$Owners = Get-SelfXActionOwners -Actions $Candidates
		$Covered = @{}
		for($Index = 0; $Index -lt $Candidates.Count; $Index++)
			{
				If($Candidates[$Index].PSObject.Properties['SearchMatch']) { $Candidates[$Index].SearchMatch = '' }
				If($Owners[$Index] -eq $Index) { continue }
				If(-not $Covered.ContainsKey($Owners[$Index])) { $Covered[$Owners[$Index]] = New-Object System.Collections.Generic.List[string] }
				If("$($Candidates[$Index].Title)") { $Covered[$Owners[$Index]].Add("$($Candidates[$Index].Title)") }
			}
		foreach($OwnerAt in $Covered.Keys) { If($Candidates[$OwnerAt].PSObject.Properties['AlsoFor']) { $Candidates[$OwnerAt].AlsoFor = ($Covered[$OwnerAt] -join "`n") } }
		# The rows of the more specific solutions: without the entries that belong to another row.
		$MoreRows = @(for($Index = $Simple.Count; $Index -lt $Candidates.Count; $Index++) { If($Owners[$Index] -eq $Index) { $Candidates[$Index] } })
		$SimpleRows = @(for($Index = 0; $Index -lt $Simple.Count; $Index++) { If($Owners[$Index] -eq $Index) { $Candidates[$Index] } })
		$WordCount = @(Get-SelfXSearchWords -Search $Search).Count
		If($WordCount)
			{
				$Full = New-Object 'int[]' $Candidates.Count
				$Positions = [int[]]@(for($Index = 0; $Index -lt $Candidates.Count; $Index++) { If(Test-SelfXActionMatch -Action $Candidates[$Index] -Search $Search) { $Full[$Index] = 1; $Index } })
				$Shown = @(Get-SelfXOwnerRows -Actions $Candidates -Owners $Owners -Positions $Positions -Hits $Full)
				$Partial = $False
				# No solution fits all words: any of the words. Only with more than one word (with one word both searches are the same).
				If((-not $Shown.Count) -and ($WordCount -gt 1))
					{
						# A word that fits more than this share of the offered solutions is left out ...
						$CommonWordMaxShare = 0.5
						# ... but only when at least this many solutions are offered.
						$CommonWordMinSolutions = 10
						$Words = [string[]]@(Get-SelfXAnyWords -Search $Search)
						$WordHits = Get-SelfXActionWordHits -Actions $Candidates -Words $Words
						$Total = $Candidates.Count
						$Count = New-Object 'int[]' $Total
						$Rarity = New-Object 'double[]' $Total
						for($WordIndex = 0; $WordIndex -lt $Words.Count; $WordIndex++)
							{
								$Fits = $WordHits[$WordIndex]
								If($Fits.Length -eq 0) { continue }
								If(($Total -ge $CommonWordMinSolutions) -and ($Fits.Length -gt ($Total * $CommonWordMaxShare))) { continue }
								$Weight = [Math]::Log($Total / $Fits.Length)
								foreach($Index in $Fits) { $Count[$Index]++; $Rarity[$Index] += $Weight }
							}
						$Ranked = New-Object System.Collections.Generic.List[object]
						for($Index = 0; $Index -lt $Total; $Index++)
							{
								If($Count[$Index] -gt 0) { $Ranked.Add([pscustomobject]@{ Hits = $Count[$Index]; Rarity = [Math]::Round($Rarity[$Index], 3); Position = $Index }) }
							}
						$Positions = [int[]]@($Ranked | Sort-Object -Property @{ Expression = 'Hits'; Descending = $True }, @{ Expression = 'Rarity'; Descending = $True }, @{ Expression = 'Position'; Descending = $False } | ForEach-Object { $_.Position })
						$Shown = @(Get-SelfXOwnerRows -Actions $Candidates -Owners $Owners -Positions $Positions -Hits $Count)
						$Partial = [bool]$Shown.Count
					}
				return [pscustomobject]@{ Shown = $Shown; MoreCount = $MoreRows.Count; ShowMore = $False; Expanded = $Expanded; Searching = $True; Partial = $Partial }
			}
		If($Expanded) { $Shown = @($SimpleRows + $MoreRows) } Else { $Shown = $SimpleRows }
		return [pscustomobject]@{ Shown = $Shown; MoreCount = $MoreRows.Count; ShowMore = ($MoreRows.Count -gt 0); Expanded = $Expanded; Searching = $False; Partial = $False }
	}

# Search words of the repairs of the device status page (Catalog/Search, Entry Fix_<Id>), as rows without a name: a search that finds
# one of them points to the device status (Get-SelfXSearchHint). Only the fixed Ids of the code.
$Global:SelfX_FixSearchIds = @('Fix_Defender', 'Fix_Compliance', 'Fix_Updates', 'Fix_PendingReboot', 'Fix_Applications', 'Fix_Disk', 'Fix_SearchIndex')
Function Get-SelfXFixSearchRows
	{
		param([string[]]$Ids)
		foreach($Id in @($Ids))
			{
				If("$Id" -cnotmatch '^Fix_[A-Za-z0-9_]{1,76}$') { continue }
				[pscustomobject]@{ Id = $Id; Name = ''; ShortExplanation = ''; Keywords = [string[]]@(Get-SelfXSearchKeywords -Id $Id | ForEach-Object { $_ }) }
			}
	}

# Hint below the list: with a search and no solution "I found nothing ..."; when the list shows solutions that fit only some of the words
# (Partial of Get-SelfXActionView), the text that says so. Both with "Clear the search" and, when help is shown, "Help and support".
# When a repair of the device status fits all words and that page is shown, a pointer to it stands above them. Display only.
Function Get-SelfXSearchHint
	{
		param([string]$Search, [int]$ShownCount, [object[]]$FixRows, [bool]$StatusShown, [bool]$HelpShown, [bool]$Partial = $False)
		If(-not @(Get-SelfXSearchWords -Search $Search).Count) { return [pscustomobject]@{ NoResults = $False; Status = $False; Help = $False; Partial = $False } }
		$Status = $StatusShown -and [bool]@($FixRows | Where-Object { ($null -ne $_) -and (Test-SelfXActionMatch -Action $_ -Search $Search) }).Count
		$None = ($ShownCount -eq 0)
		$Some = ($Partial -and -not $None)
		return [pscustomobject]@{ NoResults = $None; Status = $Status; Help = (($None -or $Some) -and $HelpShown); Partial = $Some }
	}

# Problem chips: a fixed list in the code, the texts come from the language files (Problem_Chip_<Id>). A chip is shown only when its text
# is a valid search word (Get-SelfXPlainKeywordProblem) and finds at least one solution that is shown on this device.
$Global:SelfX_ProblemChipIds = @('Teams', 'Outlook', 'Internet', 'Printer', 'Slow', 'Storage')
Function Get-SelfXProblemChips
	{
		param([string[]]$Texts, [object[]]$Actions)
		$Result = New-Object System.Collections.Generic.List[string]
		$Seen = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
		foreach($Text in @($Texts))
			{
				If($null -ne (Get-SelfXPlainKeywordProblem -Text $Text)) { continue }
				If(-not $Seen.Add($Text)) { continue }
				If(@($Actions | Where-Object { ($null -ne $_) -and (Test-SelfXActionMatch -Action $_ -Search $Text) }).Count) { $Result.Add($Text) }
			}
		return ,$Result.ToArray()
	}

# Puts the text of a chip into the search. This is all a chip does: it starts nothing and opens nothing.
Function Set-SelfXSearchText
	{
		param([string]$Text)
		$FilterTextBox.Text = "$Text"
		$FilterTextBox.CaretIndex = $FilterTextBox.Text.Length
	}

# One button per chip; the name for screen readers is its text.
Function New-SelfXProblemChip
	{
		param([string]$Text)
		$Label = New-Object System.Windows.Controls.TextBlock
		$Label.Text = $Text
		$Label.TextWrapping = 'Wrap'
		$Chip = New-Object System.Windows.Controls.Button
		$Chip.Style = $Form.FindResource('ChipButton')
		$Chip.Content = $Label
		$Chip.Tag = $Text
		[System.Windows.Automation.AutomationProperties]::SetName($Chip, $Text)
		# A chip closes an open confirmation (also when the search has its text already) and fills the search; it starts nothing.
		$Chip.Add_Click({ Close-SelfXConfirm -Reason Lose; Set-SelfXSearchText -Text ([string]$this.Tag) })
		return $Chip
	}

# The chip whose text is the search looks selected: area SelectedBg, bold text and a border in AccentText (never color alone).
Function Update-SelfXChipState
	{
		$Search = "$($FilterTextBox.Text)".Trim()
		foreach($Chip in $ProblemChips.Children)
			{
				$On = [string]::Equals("$($Chip.Tag)", $Search, [StringComparison]::CurrentCultureIgnoreCase)
				If($On)
					{
						$Chip.SetResourceReference([System.Windows.Controls.Control]::BackgroundProperty, 'SelectedBg')
						$Chip.SetResourceReference([System.Windows.Controls.Control]::BorderBrushProperty, 'AccentText')
						$Chip.FontWeight = [System.Windows.FontWeights]::SemiBold
						# Screen readers hear "selected" with the name of the chip.
						[System.Windows.Automation.AutomationProperties]::SetItemStatus($Chip, [string](Get-SelfXString 'Problem_Chip_Selected'))
					}
				Else
					{
						$Chip.ClearValue([System.Windows.Controls.Control]::BackgroundProperty)
						$Chip.ClearValue([System.Windows.Controls.Control]::BorderBrushProperty)
						$Chip.ClearValue([System.Windows.Controls.Control]::FontWeightProperty)
						[System.Windows.Automation.AutomationProperties]::SetItemStatus($Chip, '')
					}
			}
	}

$Global:SelfX_AllActions = @(@($Global:SelfX_Quick_Actions) + @($Global:SelfX_Detailed_Actions))
$Chip_Texts = @($Global:SelfX_ProblemChipIds | ForEach-Object { [string](Get-SelfXString "Problem_Chip_$_") })
$Global:SelfX_ProblemChips = Get-SelfXProblemChips -Texts $Chip_Texts -Actions $Global:SelfX_AllActions
If($Global:SelfX_ProblemChips.Count -lt $Chip_Texts.Count) { Write-SelfXLog "Problem chips: $($Global:SelfX_ProblemChips.Count) of $($Chip_Texts.Count) shown (a chip that finds no solution on this device is left out)." }
foreach($Text in $Global:SelfX_ProblemChips) { [void]$ProblemChips.Children.Add((New-SelfXProblemChip -Text $Text)) }
$ChipsLabel.Visibility = $(If($Global:SelfX_ProblemChips.Count) { 'Visible' } Else { 'Collapsed' })

# "Show more solutions": open at the start only with Default_Solution_Mode Detailed (the former start view of the detailed list).
$Global:SelfX_MoreOpen = ((Get-SelfXText "Default_Solution_Mode" "Simplified") -eq "Detailed")

# Draws the rows of the list of solutions again (PowerShell objects do not notify WPF of a change) or shows other rows (search).
# B41: the automation peer of the list keeps the peers of its rows and gives the old peer to the same row object when the rows are built
# again (Items.Refresh or a new ItemsSource). UI Automation then saw no children of such a row: the confirmation, the phases, the result
# and the start button were gone for screen readers, and a client could press the button of another row. The empty pass in between
# drops the kept peers (ResetChildrenCache reads the empty list), so a row gets a new peer. A peer that a client still holds (a screen
# reader on "Start") comes back from the weak store of WPF with its state reset and shows the new row; Test-UI.ps1 checks both cases.
# Without a UI Automation client there is no peer and nothing to drop.
Function Update-SelfXActionRows
	{
		param([object[]]$Items, [switch]$Keep)
		If($Keep) { $Items = @($ActionsList.ItemsSource) }
		$Rows = [object[]]@($Items | Where-Object { $null -ne $_ })
		$ActionsList.ItemsSource = $null
		Try
			{
				$Peer = [System.Windows.Automation.Peers.UIElementAutomationPeer]::FromElement($ActionsList)
				If($Peer) { $Peer.ResetChildrenCache() }
			}
		Catch { Write-SelfXLog "The rows of the solutions were not handed to screen readers again ($($_.Exception.GetType().Name))." Warning }
		Finally { $ActionsList.ItemsSource = $Rows }
	}

# Text of the solution count: its own text for no hit and for one hit, the number only from two hits. The text for no hit is short and
# gives no advice (the hint of the search does); it has no placeholder.
Function Get-SelfXActionCountText
	{
		param([int]$Count)
		If($Count -le 0) { return [string](Get-SelfXString 'Available_Actions_None') }
		If($Count -eq 1) { return [string](Get-SelfXString 'Available_Actions_One') }
		return [string](Get-SelfXString 'Available_Actions_Count' $Count)
	}

# Shows the solutions that match the search and the state of "Show more solutions".
Function Update-SelfXActionList
	{
		$View = Get-SelfXActionView -Quick $Global:SelfX_Quick_Actions -Detailed $Global:SelfX_Detailed_Actions -Search "$($FilterTextBox.Text)" -Expanded $Global:SelfX_MoreOpen
		foreach($Row in @($View.Shown)) { $Row.RowHelp = $(If($Row.SearchMatch) { "$($Row.ShortExplanation) $(Get-SelfXString 'Also_For_Label') $($Row.SearchMatch)" } Else { "$($Row.ShortExplanation)" }) }
		Update-SelfXActionRows -Items @($View.Shown)
		$ShownCount = @($View.Shown).Count
		$Actions_Count.Text = Get-SelfXActionCountText -Count $ShownCount
		$MoreSolutions.Visibility = $(If($View.ShowMore) { 'Visible' } Else { 'Collapsed' })
		$Btn_MoreSolutions_Text.Text = $(If($View.Expanded) { Get-SelfXString 'More_Solutions_Hide' } Else { Get-SelfXString 'More_Solutions_Show' $View.MoreCount })
		$Btn_MoreSolutions_Glyph.Text = [string][char]$(If($View.Expanded) { 0xE70E } Else { 0xE70D })
		$MoreSolutions_Hint.Visibility = $(If($View.Expanded) { 'Collapsed' } Else { 'Visible' })
		Update-SelfXSearchHintPanel -ShownCount $ShownCount -Partial ([bool]$View.Partial)
		Update-SelfXChipState
	}

# Shows or hides the hint of the search. Visible first, then the text: screen readers announce it (live region). The search text itself
# is never logged and never leaves the window.
$Global:SelfX_FixSearchRows = @(Get-SelfXFixSearchRows -Ids $Global:SelfX_FixSearchIds)
Function Update-SelfXSearchHintPanel
	{
		param([int]$ShownCount, [bool]$Partial = $False)
		$Hint = Get-SelfXSearchHint -Search "$($FilterTextBox.Text)" -ShownCount $ShownCount -FixRows $Global:SelfX_FixSearchRows `
			-StatusShown ($Nav_Status.Visibility -eq 'Visible') -HelpShown ($Btn_Help.Visibility -eq 'Visible') -Partial $Partial
		$SearchHintPanel.Visibility = $(If($Hint.NoResults -or $Hint.Partial -or $Hint.Status) { 'Visible' } Else { 'Collapsed' })
		$NoResultsPanel.Visibility = $(If($Hint.NoResults -or $Hint.Partial) { 'Visible' } Else { 'Collapsed' })
		$Btn_SearchHelp.Visibility = $(If($Hint.Help) { 'Visible' } Else { 'Collapsed' })
		$StatusPointerPanel.Visibility = $(If($Hint.Status) { 'Visible' } Else { 'Collapsed' })
		$NoResultsPanel.Margin = $(If(($Hint.NoResults -or $Hint.Partial) -and $Hint.Status) { [System.Windows.Thickness]::new(0, 12, 0, 0) } Else { [System.Windows.Thickness]::new(0) })
		$NoResults_Text.Text = $(If($Hint.NoResults) { [string](Get-SelfXString 'Search_NoResults_Text') } ElseIf($Hint.Partial) { [string](Get-SelfXString 'Search_Partial_Text') } Else { '' })
		$StatusPointer_Text.Text = $(If($Hint.Status) { [string](Get-SelfXString 'Search_Status_Text') } Else { '' })
	}
$Btn_SearchClear.Add_Click({ $FilterTextBox.Text = ''; [void]$FilterTextBox.Focus() })
$Btn_SearchHelp.Add_Click({ Show-SelfXHelpDialog })
$Btn_SearchStatus.Add_Click({ Show-SelfXPage 'Status' })

$FilterTextBox.Add_TextChanged({
	# Typing in the search (also a chip, which only fills it) closes an open confirmation: nothing is started.
	Close-SelfXConfirm -Reason Lose
	$Has_Text = [bool]$FilterTextBox.Text
	$SearchHint.Visibility = $(If($Has_Text) { 'Collapsed' } Else { 'Visible' })
	$Btn_ClearSearch.Visibility = $(If($Has_Text) { 'Visible' } Else { 'Collapsed' })
	Update-SelfXActionList
})
$Btn_ClearSearch.Add_Click({ $FilterTextBox.Text = ''; $FilterTextBox.Focus() })
$Btn_MoreSolutions.Add_Click({
	Close-SelfXConfirm -Reason Lose
	$Global:SelfX_MoreOpen = -not $Global:SelfX_MoreOpen
	Write-SelfXLog "More solutions $(If($Global:SelfX_MoreOpen) { 'shown' } Else { 'hidden' })."
	Update-SelfXActionList
})
Update-SelfXActionList

# Focus ring while scrolling: the ring lies 4 pixels outside the element, and the ScrollViewer brings only the element into view. The start
# page asks for 6 pixels more above and below, so the ring is never cut at the upper or lower edge (Tab through chips and rows).
Function Get-SelfXFocusViewRect
	{
		param([System.Windows.Rect]$Rect, [double]$Width, [double]$Height, [double]$Margin = 6)
		# A size that is not a positive number (also NaN) counts as 0.
		If($Rect.IsEmpty -or -not ($Rect.Width -gt 0) -or -not ($Rect.Height -gt 0)) { $Rect = [System.Windows.Rect]::new(0, 0, $(If($Width -gt 0) { $Width } Else { 0 }), $(If($Height -gt 0) { $Height } Else { 0 })) }
		return [System.Windows.Rect]::new($Rect.X, $Rect.Y - $Margin, $Rect.Width, $Rect.Height + 2 * $Margin)
	}
$Global:SelfX_BringIntoViewBusy = $False
$Page_Actions_Content.AddHandler([System.Windows.FrameworkElement]::RequestBringIntoViewEvent, [System.Windows.RequestBringIntoViewEventHandler]{
	param($Sender, $BringArgs)
	# The request of this handler itself goes on to the ScrollViewer unchanged.
	If($Global:SelfX_BringIntoViewBusy) { return }
	$Target = $BringArgs.TargetObject -as [System.Windows.FrameworkElement]
	If((-not $Target) -or [object]::ReferenceEquals($Target, $Page_Actions_Content)) { return }
	$BringArgs.Handled = $True
	$Global:SelfX_BringIntoViewBusy = $True
	Try { $Target.BringIntoView((Get-SelfXFocusViewRect -Rect $BringArgs.TargetRect -Width $Target.ActualWidth -Height $Target.ActualHeight)) }
	Catch { Write-SelfXLog "The start page did not scroll the focus ring into view: $($_.Exception.GetType().Name)" 'Warning' }
	Finally { $Global:SelfX_BringIntoViewBusy = $False }
})

# Running state of the actions: the start button of a running action shows a rotating icon (ActionTemplate).
# PowerShell objects do not notify WPF, so the list is drawn again after every change (Update-SelfXActionRows).
$Global:SelfX_UserRuns = New-Object System.Collections.Generic.List[object]
Function Set-SelfXActionRunning
	{
		param($Row, [bool]$Running)
		If(-not $Row) { return }
		$Row.Running = $Running
		Try { Update-SelfXActionRows -Keep }
		Catch { Write-SelfXLog "The list of solutions was not drawn again ($($_.Exception.GetType().Name))." Warning }
		# "Running ..." of the row is read out by screen readers, after WPF has built the row again.
		If($Running -and ($ActionsList -is [System.Windows.Controls.ItemsControl]))
			{
				$Global:SelfX_LiveRow = $Row
				$ActionsList.Dispatcher.BeginInvoke([Action]{
					$Container = $ActionsList.ItemContainerGenerator.ContainerFromItem($Global:SelfX_LiveRow)
					If($Container -is [System.Windows.Controls.ContentPresenter] -and $Container.ContentTemplate) { Send-SelfXLiveRegion ($Container.ContentTemplate.FindName('RunningText', $Container)) }
				}, [System.Windows.Threading.DispatcherPriority]::Loaded) | Out-Null
			}
	}

# User actions run in their own process: watched here until the script has ended, then the result is shown.
$UserRun_Timer = New-Object System.Windows.Threading.DispatcherTimer
$UserRun_Timer.Interval = [TimeSpan]::FromMilliseconds(500)
$UserRun_Timer.Add_Tick({
	foreach($Run in $Global:SelfX_UserRuns.ToArray())
		{
			If(-not $Run.Process.HasExited) { continue }
			$Code = $Run.Process.ExitCode
			# The one script whose output is read: the freed space (digits only, Get-SelfXFreedBytes); nothing else of the output is used.
			$Freed = $null
			If($Run.Capture)
				{
					Try { $Freed = Get-SelfXFreedBytes -Output ($Run.Process.StandardOutput.ReadToEnd()) }
					Catch { Write-SelfXLog "The output of $($Run.Script) was not read ($($_.Exception.GetType().Name))." Warning }
				}
			$Run.Process.Dispose()
			[void]$Global:SelfX_UserRuns.Remove($Run)
			Write-SelfXLog "User action finished: $($Run.Script), exit code $Code." $(If($Code) { 'Warning' } Else { 'Info' })
			If(-not @($Global:SelfX_UserRuns.ToArray() | Where-Object { [object]::ReferenceEquals($_.Row, $Run.Row) }).Count) { Set-SelfXActionRunning $Run.Row $False }
			# The result stands in the row of the action (guided run): exit code 0 = success; 3 = "not needed" when the text group says
			# why (Get-SelfXUserActionStatus); anything else = failure.
			$RunFlow = $Global:SelfX_Flows[$Run.FlowKey]
			$HasNotNeeded = [bool]($RunFlow -and $RunFlow.Plain -and $RunFlow.Plain['NotNeeded'])
			If($RunFlow -and ($null -ne $Freed)) { $RunFlow.FreedBytes = $Freed; Write-SelfXLog "User action $($Run.Script): $Freed byte(s) freed." }
			# F12: after the keyboard action the layout of the display language becomes the active layout of the session, where Windows
			# documents it (SelfX window in front, input settings of the session, default keyboard of the language). Nothing of the output of
			# the script is used: the layout comes from the language list that Windows reports. "Already set" becomes a success when this
			# changed the layout of the session.
			$Session_Layout = ''
			If(($Run.Script -ceq $Global:SelfX_KeyboardLayoutScript) -and ($Code -eq 0 -or $Code -eq 3))
				{
					$Session_Layout = Invoke-SelfXKeyboardSessionLayout -Handle ([IntPtr]$Global:SelfX_Hwnd)
					Write-SelfXLog "Keyboard layout in the session: $Session_Layout."
					If(($Code -eq 3) -and ($Session_Layout -ceq 'Activated')) { $Code = 0 }
				}
			$Mail_Text = ''
			$Mail_Report = ''
			# Session report of a terminal server: after the script ended with 0 the window prepares the e-mail for the file of the own folder.
			If(($Run.PostAction -ceq 'MailSessionReport') -and ($Code -eq 0))
				{
					$Mail = Invoke-SelfXSessionReportMail -Since $Run.Started
					$Mail_Report = "$($Mail.Status)"
					$Mail_Text = Get-SelfXReportMailText -Report $Mail
				}
			Else
				{
					# Session report without a usable folder (its own exit code): the text of B-2; status, ticket and retry stay as for a failure.
					$Exit_Text_Key = Get-SelfXSessionReportExitTextKey -PostAction $Run.PostAction -ExitCode $Code
					If($Exit_Text_Key) { $Mail_Text = [string](Get-SelfXString $Exit_Text_Key) }
				}
			# F12: the settings are changed, but the session did not take the layout (window not in front, an input method per window, a
			# layout that cannot be activated this way): the text says so instead of promising the new keyboard at once.
			If($Run.Script -ceq $Global:SelfX_KeyboardLayoutScript)
				{
					$Keyboard_Text_Key = Get-SelfXKeyboardSessionTextKey -ExitCode $Code -SessionLayout $Session_Layout
					If($Keyboard_Text_Key) { $Mail_Text = [string](Get-SelfXString $Keyboard_Text_Key) }
				}
			Complete-SelfXFlow -Key $Run.FlowKey -Status (Get-SelfXUserActionStatus -ExitCode $Code -PlainNotNeeded $HasNotNeeded) -ExitCode $Code -Text $Mail_Text -Report $Mail_Report
		}
	If(-not $Global:SelfX_UserRuns.Count) { $UserRun_Timer.Stop() }
})

# "What does this solution do?": opens or closes the explanation in the row. WPF builds the row again (PowerShell objects do not notify),
# so the keyboard focus is put back on the button of the same row.
Function Switch-SelfXActionInfo
	{
		param($Row)
		If(-not $Row) { return }
		$Row.InfoOpen = -not $Row.InfoOpen
		Try { Update-SelfXActionRows -Keep }
		Catch { Write-SelfXLog "The list of solutions was not drawn again: $($_.Exception.Message)" 'Warning' }
		$Global:SelfX_FocusRow = $Row
		$ActionsList.Dispatcher.BeginInvoke([Action]{
			Try
				{
					$Container = $ActionsList.ItemContainerGenerator.ContainerFromItem($Global:SelfX_FocusRow)
					If($Container -is [System.Windows.Controls.ContentPresenter] -and $Container.ContentTemplate)
						{
							# The template may not be applied yet right after the refresh.
							[void]$Container.ApplyTemplate()
							$Info_Button = $Container.ContentTemplate.FindName('InfoButton', $Container)
							If($Info_Button) { [void]$Info_Button.Focus() }
						}
				}
			Catch { Write-SelfXLog "The keyboard focus did not go back to the explanation button: $($_.Exception.GetType().Name)" 'Warning' }
		}, [System.Windows.Threading.DispatcherPriority]::Loaded) | Out-Null
	}

#******************************************************************************
# Guided run (SelfXFlow.ps1): confirmation in the row, honest phases, result with the next step
#******************************************************************************
# One flow per row: "A:<Id>" for a solution of the list, "H:<HealthId>|<HealthName>" for a card of the device status. A flow keeps the
# state of SelfXFlow.ps1 and the texts the row shows. Only one confirmation is open at a time; while it is open, every start button is
# locked. The confirmation changes only how the user starts an action: the service still checks every request (catalogue, context,
# OtherSessions) and is the only boundary. Nothing typed by the user reaches the service.
$Global:SelfX_Flows = @{}
$Global:SelfX_ConfirmKey = ''
# What the user tried since the window was opened, with the answers (Add-SelfXAttempt). Only in memory: nothing is written to a file, and it
# leaves the device only as lines of a ticket that the user sends.
$Global:SelfX_Attempts = @()
# State of the service at the last PING (Update-SelfXServiceStatus): actions with the shield are locked while it does not answer.
$Global:SelfX_ServiceUp = $True
# A status check after a repair that never ends (for example a stopped service) gives the result after this time.
$Global:SelfX_FlowCheckLimitSeconds = 300

Function Get-SelfXActionKey
	{
		param($Row)
		If("$($Row.Id)" -cmatch '^[A-Za-z0-9_]{1,80}$') { return "A:$($Row.Id)" }
		return "A:$($Row.Name)|$($Row.Script)"
	}
Function Get-SelfXCardKey
	{
		param($Card)
		return "H:$($Card.HealthId)|$($Card.HealthName)"
	}

# The texts of a text group (Catalog/Plain) that the guided run uses, only from the language files. What_TerminalServer replaces What on a
# terminal server. A group Id that is no plain name gives no texts.
Function Get-SelfXFlowPlain
	{
		param([string]$Group)
		$Plain = @{}
		If($Group -cnotmatch '^[A-Za-z0-9_]{1,60}$') { return $Plain }
		foreach($Field in 'What', 'Keeps', 'Loses', 'Duration', 'Running', 'Success', 'Failure', 'NotNeeded', 'Yes')
			{
				$Value = Get-SelfXPlainText -Group $Group -Field $Field
				If($null -ne $Value) { $Plain[$Field] = [string]$Value }
			}
		If("$($Global:SelfX_Environment.Mode)" -ceq 'TerminalServer')
			{
				$Server_What = Get-SelfXPlainText -Group $Group -Field 'What_TerminalServer'
				If($Server_What) { $Plain['What'] = [string]$Server_What }
			}
		return $Plain
	}

Function New-SelfXFlowRecord
	{
		param([string]$Key, [ValidateSet('Troubleshooting', 'Status')][string]$Page, [string]$Name, [string]$Group,
			[ValidateSet('User', 'System', 'Link', 'Settings', 'Repair', 'TwoPart', 'AppRetry')][string]$Start, $Row = $null, $Card = $null)
		$Old = $Global:SelfX_Flows[$Key]
		[pscustomobject]@{
			Key = $Key; Page = $Page; Name = $Name; Group = $Group; Start = $Start; Row = $Row; Card = $Card
			State = $(If($Old) { $Old.State } Else { New-SelfXFlowState }); Plain = @{}; Confirm = $null; System = $False; Checks = $False; Special = ''
			Started = $null; CheckStarted = $null; RunText = ''; Expected = ''; Result = $null; ResultText = ''; RunIdText = ''; ExitCodeText = ''
			# Run ID of the System run of this result (B46): only the ticket opened from this result takes it, with the name of the action.
			RunId = ''
			# "Did that help?": the answer (Yes, No or ''), the text group and the key of the solution the user started with ('' = this
			# one; only "Show next solution" and "Try again" hand them on) and the row and the text of the next solution.
			Answer = ''; Origin = ''; Chain = ''; NextRow = $null; NextText = ''
			FreeBefore = $null; FreeAfter = $null; FreeTotal = $null; AppId = ''; AppName = ''; FreedBytes = $null
			# "Free up space": its part of the user has run (it deleted files); "I changed nothing" is not true any more then.
			UserPartRan = $False
		}
	}

# Opens the confirmation of a flow in its row. Fallback: the text of the catalogue or of the repair when the group has no What.
Function Open-SelfXFlow
	{
		param($Flow, [string]$Fallback = '', [bool]$System = $False, [string]$Disturb = '', [bool]$Checks = $False, [string]$YesDefault = '', [string]$What = '')
		If(-not $Flow) { return }
		$Current = $Global:SelfX_Flows[$Flow.Key]
		If($Current -and ("$($Current.State.Phase)" -cin @('Running', 'Checking'))) { return }
		If($Global:SelfX_ConfirmKey -and ($Global:SelfX_ConfirmKey -ne $Flow.Key)) { Close-SelfXConfirm -Reason Lose -NoView }
		If($Global:SelfX_FixAllConfirm) { [void](Close-SelfXFixAllConfirm -Reason Lose -NoView) }
		$Plain = Get-SelfXFlowPlain $Flow.Group
		# The confirmation of one app names the app; the rest comes from the group of the repair.
		If($What) { $Plain['What'] = $What }
		If(-not $YesDefault) { $YesDefault = [string](Get-SelfXString 'Flow_Yes_Default') }
		$Flow.Plain = $Plain
		$Flow.System = $System
		$Flow.Checks = $Checks
		$Flow.Confirm = Get-SelfXConfirmModel -Plain $Plain -Fallback $Fallback -System $System -Disturb $Disturb -YesDefault $YesDefault
		$Next = Step-SelfXFlow -State $Flow.State -Trigger Open -Checks $Checks
		If("$($Next.Phase)" -cne 'Confirm') { return }
		$Flow.State = $Next
		$Flow.Result = $null
		$Flow.RunId = ''
		$Global:SelfX_Flows[$Flow.Key] = $Flow
		$Global:SelfX_ConfirmKey = $Flow.Key
		Write-SelfXLog "Confirmation of '$($Flow.Name)' opened."
		Update-SelfXFlowView -Key $Flow.Key -Focus $Next.Focus
	}

# Closes the open confirmation: Cancel (Escape, "Cancel"; the focus goes back to the start button) or Lose (typing in the search, a chip,
# "Show more solutions", another page). Nothing was started.
Function Close-SelfXConfirm
	{
		param([ValidateSet('Cancel', 'Lose')][string]$Reason, [switch]$NoView)
		$Key = $Global:SelfX_ConfirmKey
		If(-not $Key) { return }
		$Global:SelfX_ConfirmKey = ''
		$Flow = $Global:SelfX_Flows[$Key]
		If(-not $Flow) { return }
		$Flow.State = Step-SelfXFlow -State $Flow.State -Trigger $Reason
		Write-SelfXLog "Confirmation of '$($Flow.Name)' closed ($Reason); nothing was started."
		If(-not $NoView) { Update-SelfXFlowView -Key $Key -Focus $Flow.State.Focus }
	}

# "Yes, ...": the user confirmed. Phase 1 is done, the action starts (Start-SelfXFlowRun).
Function Confirm-SelfXFlow
	{
		param([string]$Key)
		$Flow = $Global:SelfX_Flows[$Key]
		If(-not $Flow -or ($Global:SelfX_ConfirmKey -ne $Key)) { return }
		Write-SelfXLog "Action '$($Flow.Name)': confirmed by the user."
		If($Flow.Start -eq 'Link')
			{
				# A link opens a page in the browser of the user: no phases, nothing runs on the device. When the page cannot be opened
				# (invalid setting, start failed), the result stands in the row: nothing was started.
				$Global:SelfX_ConfirmKey = ''
				If(Open-SelfXCatalogLink $Flow.Row)
					{
						$Flow.State = New-SelfXFlowState
						Update-SelfXFlowView -Key $Key -Focus 'Start'
						return
					}
				$Flow.State = Step-SelfXFlow -State $Flow.State -Trigger Confirm
				Complete-SelfXFlow -Key $Key -Status 'NotStarted'
				return
			}
		If($Flow.Start -eq 'Settings')
			{
				# A page of the Settings app opens as the user: no phases, nothing runs on the device and the service is not involved. The
				# result says that the page is open, never that the problem is solved; a failed start stands in the row (nothing was opened).
				$Global:SelfX_ConfirmKey = ''
				$Flow.State = Step-SelfXFlow -State $Flow.State -Trigger Confirm
				Complete-SelfXFlow -Key $Key -Status $(If(Open-SelfXCatalogSettings $Flow.Row) { 'Opened' } Else { 'NotStarted' })
				return
			}
		$Next = Step-SelfXFlow -State $Flow.State -Trigger Confirm
		If("$($Next.Phase)" -cne 'Running') { return }
		$Global:SelfX_ConfirmKey = ''
		$Flow.State = $Next
		$Flow.Started = [datetime]::UtcNow
		$Flow.RunText = $(If($Flow.Plain['Running']) { $Flow.Plain['Running'] } Else { [string](Get-SelfXString 'Action_Running_Text' $Flow.Name) })
		$Flow.Expected = "$($Flow.Confirm.Duration)"
		Update-SelfXFlowView -Key $Key -Focus $Next.Focus -Announce
		$Flow_Timer.Start()
		Start-SelfXFlowRun $Flow
	}

# Starts what the user confirmed. A start that is not possible right now (another System action or repair runs) gives the result
# "Something else is running" at once: nothing was sent and nothing changed.
Function Start-SelfXFlowRun
	{
		param($Flow)
		$Busy = [bool]($Global:SvcAction_Running -or $Global:FreeSpace_Active -or ($Flow.Start -in @('Repair', 'TwoPart', 'AppRetry') -and (Test-SelfXCheckRunning)))
		Switch($Flow.Start)
			{
				'User'
					{
						$Row = $Flow.Row
						$Script_Name = ([string]$Row.Script).Trim()
						# The script of the project (App\Scripts_to_run) or an own script of the company that is listed in SelfX.Config.json
						# with its current SHA256 (Config\Scripts_to_run); anything else is not started.
						$Script_Path = Resolve-SelfXScriptPath -Folder 'Scripts_to_run' -FileName $Script_Name -CodeRoot $Current_Folder
						If(-not $Script_Path)
							{
								Write-SelfXLog "User action '$($Flow.Name)': script $Script_Name not found or not listed; nothing was started." Warning
								Complete-SelfXFlow -Key $Flow.Key -Status 'NotStarted'
								return
							}
						Try
							{
								# User actions run in their own process and log their result themselves (Logs\Users\<SID>). They never run elevated: an elevated
								# window starts them with the unelevated token of the same user (-UserAction, F1, F22, F37, F38, F39).
								$Capture = ($Script_Name -ceq $Global:SelfX_DeviceSlowScript)
								$Post_Action = ([string]$Row.Post_Action).Trim()
								$Run_Started = [datetime]::Now
								If($Capture) { $Process = Start-SelfXHiddenPowerShell -Path $Script_Path -WorkingDirectory $Current_Folder -PassThru -CaptureOutput -UserAction }
								ElseIf($Post_Action -ceq 'MailSessionReport')
									{
										# The session report goes into the folder of the user: the name comes from the language file as Base64 of the UTF-8 text
										# (only A-Z a-z 0-9 + / =), so no character of it reaches the command line; the script checks it again.
										$Folder_Name = Get-SelfXReportFolderName (Get-SelfXString 'Report_Folder_Name')
										$Folder_B64 = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($Folder_Name))
										$Process = Start-SelfXHiddenPowerShell -Path $Script_Path -Arguments "-ReportFolderB64 $Folder_B64" -WorkingDirectory $Current_Folder -PassThru -UserAction
									}
								Else { $Process = Start-SelfXHiddenPowerShell -Path $Script_Path -WorkingDirectory $Current_Folder -PassThru -UserAction }
								Write-SelfXLog "User action started: $Script_Name (process $($Process.Id))"
								$Global:SelfX_UserRuns.Add([pscustomobject]@{ Row = $Row; Process = $Process; Name = "$($Row.Name)"; Script = $Script_Name; FlowKey = $Flow.Key; Capture = $Capture; PostAction = $Post_Action; Started = $Run_Started })
								Set-SelfXActionRunning $Row $True
								$UserRun_Timer.Start()
							}
						Catch
							{
								Write-SelfXLog "User action '$($Flow.Name)' not started ($($_.Exception.GetType().Name))." Warning
								Complete-SelfXFlow -Key $Flow.Key -Status 'NotStarted'
							}
					}
				'System'
					{
						If($Busy) { Complete-SelfXFlow -Key $Flow.Key -Status 'Busy'; return }
						Start-SelfXSystemAction -Script ([string]$Flow.Row.Script).Trim() -ActionName $Flow.Name -PostAction ([string]$Flow.Row.Post_Action).Trim() -Row $Flow.Row -FlowKey $Flow.Key
					}
				'Repair'
					{
						If($Busy) { Complete-SelfXFlow -Key $Flow.Key -Status 'Busy'; return }
						$Card = $Flow.Card
						Start-SelfXSystemAction -Script $Card.Remediation -ActionName $Card.Property -RefreshHealth:($Flow.Special -ne 'Restart') -HealthId "$($Card.HealthId)" -HealthName "$($Card.HealthName)" -FlowKey $Flow.Key
					}
				'AppRetry'
					{
						If($Busy) { Complete-SelfXFlow -Key $Flow.Key -Status 'Busy'; return }
						$Card = $Flow.Card
						Start-SelfXSystemAction -Script $Card.Remediation -ActionName $Card.Property -RefreshHealth -HealthId "$($Card.HealthId)" -HealthName "$($Card.HealthName)" `
							-AppId $Flow.AppId -AppName $Flow.AppName -FlowKey $Flow.Key
					}
				'TwoPart'
					{
						If($Busy) { Complete-SelfXFlow -Key $Flow.Key -Status 'Busy'; return }
						Start-SelfXTwoPartRepair -Card $Flow.Card -FlowKey $Flow.Key
					}
			}
	}

# Text of a result: the text key of Get-SelfXFlowResult with the placeholders of this flow (name, app). Plain:<Field> is the text of the group.
Function Get-SelfXFlowText
	{
		param($Flow, [string]$TextKey)
		Switch -CaseSensitive ($TextKey)
			{
				'Plain:Success'
					{
						$Text = $(If($Flow.Plain['Success']) { [string]$Flow.Plain['Success'] } Else { [string](Get-SelfXString 'Action_Success_Text' $Flow.Name) })
						# "Your device is running slow": the freed space follows (from 1 MB; below that the plain text stands alone).
						$Size = Format-SelfXFreedSize $Flow.FreedBytes
						If($Size) { $Text += ' ' + [string](Get-SelfXString 'Device_Slow_Freed' $Size) }
						return $Text
					}
				'Plain:Failure'   { If($Flow.Plain['Failure']) { return [string]$Flow.Plain['Failure'] }; return [string](Get-SelfXString 'Action_Failed_Text' $Flow.Name) }
				# A page of the Settings app is open: the text of the group says what to do there. Without it the title "Page opened" stands
				# alone; never the text of a success ("done") and never the freed space.
				'Plain:Opened'    { If($Flow.Plain['Success']) { return [string]$Flow.Plain['Success'] }; return '' }
				'Plain:NotNeeded' { If($Flow.Plain['NotNeeded']) { return [string]$Flow.Plain['NotNeeded'] }; return [string](Get-SelfXString 'Service_NotNeeded_Text') }
				'Action_Timeout_Text' { return [string](Get-SelfXString 'Action_Timeout_Text' $Flow.Name) }
				'Health_Apps_One_Started' { return [string](Get-SelfXString 'Health_Apps_One_Started' $Flow.AppName) }
				'Health_Apps_Gone' { return [string](Get-SelfXString 'Health_Apps_Gone' $(If($Flow.AppName) { $Flow.AppName } Else { $Flow.Name })) }
				# "Free up space": free space before and now in the sentence.
				'Health_FreeSpace_Done'    { return [string](Get-SelfXFreeSpaceResultText 'Health_FreeSpace_Done') }
				'Health_FreeSpace_Partial' { return [string](Get-SelfXFreeSpaceResultText 'Health_FreeSpace_Partial') }
				Default { return [string](Get-SelfXString $TextKey) }
			}
	}

# The answer of the service (or the exit code of a user action) for a flow. Text replaces the text of the result where the window knows
# more (the report e-mail with the path or the address). Report: the status of the report e-mail (Get-SelfXFlowResult decides kind and
# next steps from it). The run ID is shown only for a failure or a timeout and only when it has the format of protocol 1.3.0; the text
# of the answer itself is never shown (it is logged by the caller). An answer for a flow that does not wait for one (a second answer,
# a flow that already shows its result) changes nothing.
Function Complete-SelfXFlow
	{
		param([string]$Key, [string]$Status, $ExitCode = $null, [string]$RunId = '', [string]$Text = '', [string]$Report = '')
		$Flow = $Global:SelfX_Flows[$Key]
		If(-not $Flow) { return }
		$Result = Get-SelfXFlowResult -Status $Status -ExitCode $ExitCode -Special $Flow.Special -PlainNotNeeded ([bool]$Flow.Plain['NotNeeded']) `
			-UserPartRan ([bool]$Flow.UserPartRan) -Report $Report
		$Next = Step-SelfXFlow -State $Flow.State -Trigger Answer -Result $Result
		# R1 user switch: the raw answer of the flow for the log of the user (only fixed words, a checked exit code and the duration).
		$Since = $(If($Flow.Started -is [datetime]) { '{0} ms after the confirmation' -f [long]([datetime]::UtcNow - $Flow.Started).TotalMilliseconds } Else { 'no start time' })
		Write-SelfXLog ("Action '{0}': answer {1}, exit code {2}, phase {3} -> {4}, {5}." -f $Flow.Name, $Status, $(If("$ExitCode" -match '^-?\d{1,10}$') { "$ExitCode" } Else { 'none' }), $Flow.State.Phase, $Next.Phase, $Since) Debug
		If("$($Next.Phase)" -ceq "$($Flow.State.Phase)") { return }
		# "Free up space": the free space now, also when the SYSTEM part was not started (the part of the user may have freed space).
		If(($Flow.Special -ceq 'FreeSpace') -and ($null -eq $Flow.FreeAfter) -and $Flow.UserPartRan) { $Flow.FreeAfter = Get-SelfXDriveFreeGB "$($Flow.Card.HealthName)" }
		$Flow.Result = $Result
		$Flow.ResultText = $(If($Text) { $Text } Else { Get-SelfXFlowText -Flow $Flow -TextKey $Result.TextKey })
		$Run_Id = $(If($Result.ShowRunId) { Get-SelfXFlowRunIdText $RunId } Else { '' })
		$Flow.RunIdText = $(If($Run_Id) { [string](Get-SelfXString 'Flow_RunId_Text' $Run_Id) } Else { '' })
		# The number of this run for the ticket opened from this result (B46); an answer without a valid one (a user action) leaves it empty.
		$Flow.RunId = Get-SelfXFlowRunIdText $RunId
		$Flow.ExitCodeText = $(If($Result.ShowExitCode -and ("$ExitCode" -match '^-?\d{1,10}$')) { [string](Get-SelfXString 'Flow_ExitCode_Text' "$ExitCode") } Else { '' })
		$Flow.State = $Next
		# All apps share the key of one card: the retry of one app is an attempt of its own, with the name of the app.
		$Attempt_Key = $(If($Flow.AppId) { "$Key|$($Flow.AppId)" } Else { $Key })
		$Attempt_Name = $(If($Flow.AppId -and $Flow.AppName) { "$($Flow.Name): $($Flow.AppName)" } Else { $Flow.Name })
		$Global:SelfX_Attempts = @(Add-SelfXAttempt -Attempts $Global:SelfX_Attempts -Key $Attempt_Key -Name $Attempt_Name -Group $Flow.Group -Origin $(If($Flow.Chain) { $Flow.Chain } Else { $Attempt_Key }) -Kind $Result.Kind -Special $Flow.Special -RunId $RunId -NoChange ([bool]$Result.NoChange))
		If("$($Next.Phase)" -ceq 'Checking') { $Flow.CheckStarted = [datetime]::UtcNow }
		Write-SelfXLog "Action '$($Flow.Name)': result $($Result.Kind)$(If($Result.NoChange) { ', nothing changed' })$(If($Run_Id) { ", run $Run_Id" })."
		Update-SelfXFlowView -Key $Key -Focus $Next.Focus -Announce
		$Flow_Timer.Start()
	}

# The status check after a repair has ended (Health_Timer), or it took longer than allowed: the flows that wait for it show their result.
Function Complete-SelfXFlowChecks
	{
		param([switch]$TimedOutOnly)
		foreach($Flow in @($Global:SelfX_Flows.Values))
			{
				If("$($Flow.State.Phase)" -cne 'Checking') { continue }
				If($TimedOutOnly -and -not ($Flow.CheckStarted -and (([datetime]::UtcNow - $Flow.CheckStarted).TotalSeconds -ge $Global:SelfX_FlowCheckLimitSeconds))) { continue }
				If($TimedOutOnly) { Write-SelfXLog "Action '$($Flow.Name)': the status check did not end in time; the result is shown without it." Warning }
				$Flow.State = Step-SelfXFlow -State $Flow.State -Trigger Checked
				Update-SelfXFlowView -Key $Flow.Key -Focus $Flow.State.Focus -Announce
			}
	}

# Glyphs of the phases: done (check mark), active (BusyGlyph instead), open (empty circle).
$Global:SelfX_PhaseGlyphs = @{ Done = [string][char]0xE73E; Active = [string][char]0xE916; Open = [string][char]0xEA3A; Hidden = '' }
$Global:SelfX_ResultGlyphs = @{ Success = 0xE73E; Partial = 0xE7BA; Failed = 0xEA39; Timeout = 0xE916; Busy = 0xE7BA; NotPossible = 0xE7BA; NotNeeded = 0xE946; Attention = 0xE7BA; Opened = 0xE8A7 }
# Colors of the symbol of a result (the same as the triggers of ResultGlyph in the row).
$Global:SelfX_ResultColors = @{ Success = 'OkFg'; NotNeeded = 'OkFg'; Failed = 'ErrFg'; Timeout = 'ErrFg'; Partial = 'WarnFg'; Busy = 'WarnFg'; NotPossible = 'WarnFg'; Attention = 'WarnFg'; Opened = 'OkFg' }
$Global:SelfX_ResultTitleKeys = @{ Success = 'Plain_Result_Success_Title'; Partial = 'Flow_Result_Partial'; Failed = 'Plain_Result_Failure_Title'; Timeout = 'Flow_Result_Timeout'
	Busy = 'Flow_Result_Busy'; NotPossible = 'Flow_Result_NotPossible'; NotNeeded = 'Flow_Result_NotNeeded'; Attention = 'Flow_Result_Attention'; Opened = 'Flow_Result_Opened' }

# F10: the note below a running flow. The service runs one System action or check at a time and gives the slot to the callers in the order in
# which they asked. While the System action of the flow (or the check after it) waits for its turn, the note says so in plain words;
# otherwise a System action says that it cannot be stopped.
Function Get-SelfXFlowRunNote
	{
		param($Flow)
		If(-not $Flow) { return '' }
		$Phase = "$($Flow.State.Phase)"
		$Action_Waits = ($Phase -ceq 'Running') -and $Global:SvcAction_Running -and ("$Global:SvcAction_FlowKey" -ceq "$($Flow.Key)") -and (Test-SelfXServiceTurnWaiting -WaitState $Global:SvcAction_WaitState)
		$Check_Waits = ($Phase -ceq 'Checking') -and $Global:Health_Busy -and (Test-SelfXServiceTurnWaiting -WaitState $Global:Health_WaitState)
		If($Action_Waits -or $Check_Waits) { return [string](Get-SelfXString 'Service_Waiting_Text') }
		If($Flow.System) { return [string](Get-SelfXString 'Plain_NoCancel') }
		return ''
	}

# Copies the state of a flow into the properties the row template binds to (PowerShell objects do not notify WPF; the caller draws again).
Function Set-SelfXRowFlowView
	{
		param($Row, $Flow)
		If(-not $Row) { return }
		$State = $(If($Flow) { $Flow.State } Else { New-SelfXFlowState })
		$Phase = "$($State.Phase)"
		$Values = [ordered]@{
			FlowPhase = $Phase; ConfirmWhat = ''; ConfirmKeeps = ''; ConfirmLoses = ''; ConfirmDuration = ''; ConfirmYes = ''; ConfirmWarning = ''; ConfirmSystem = $False
			P1Mark = 'Hidden'; P2Mark = 'Hidden'; P3Mark = 'Hidden'; P4Mark = 'Hidden'; P1Glyph = ''; P2Glyph = ''; P3Glyph = ''; P4Glyph = ''
			RunText = ''; ElapsedText = ''; ExpectedText = ''; RunNote = ''
			ResultKind = ''; ResultTitle = ''; ResultText = ''; ResultSpeech = ''; ResultGlyph = ''; ResultNoChange = $False; ResultRunId = ''; ResultExitCode = ''
			NextTicket = $False; NextCopilot = $False; NextRetry = $False
			HelpedShow = $False; HelpedStage = ''; HelpedText = ''; HelpedTicket = $False
			FreeShow = $False; FreeBeforeRatio = [double]0; FreeAfterRatio = [double]0; FreeBeforeText = ''; FreeAfterText = ''; FreeGainedText = ''; FreeGainedShow = $False
			# Every start button is locked while a confirmation is open.
			StartLocked = [bool]($Global:SelfX_ConfirmKey -or $Global:SelfX_FixAllConfirm)
		}
		If($Flow -and $Flow.Confirm -and ($Phase -ceq 'Confirm'))
			{
				$Model = $Flow.Confirm
				$Values.ConfirmWhat = "$($Model.What)"
				$Values.ConfirmKeeps = "$($Model.Keeps)"
				$Values.ConfirmLoses = $(If($Model.LosesNothing) { [string](Get-SelfXString 'Plain_Loses_Nothing') } Else { "$($Model.Loses)" })
				$Values.ConfirmDuration = "$($Model.Duration)"
				$Values.ConfirmYes = "$($Model.Yes)"
				$Values.ConfirmWarning = "$($Model.Warning)"
				$Values.ConfirmSystem = [bool]$Model.System
			}
		If($Flow -and ($Phase -cin @('Running', 'Checking', 'Result')))
			{
				$Index = 1
				foreach($Step in @(Get-SelfXFlowPhases -State $State))
					{
						$Values["P$($Index)Mark"] = "$($Step.Mark)"
						$Values["P$($Index)Glyph"] = $Global:SelfX_PhaseGlyphs["$($Step.Mark)"]
						$Index++
					}
				$Values.RunText = "$($Flow.RunText)"
				$Values.ElapsedText = Get-SelfXFlowElapsedText $Flow
				$Values.ExpectedText = "$($Flow.Expected)"
				$Values.RunNote = Get-SelfXFlowRunNote $Flow
			}
		If($Flow -and $Flow.Result -and ($Phase -ceq 'Result'))
			{
				$Result = $Flow.Result
				$Values.ResultKind = "$($Result.Kind)"
				$Values.ResultTitle = [string](Get-SelfXString $Global:SelfX_ResultTitleKeys["$($Result.Kind)"])
				$Values.ResultText = "$($Flow.ResultText)"
				# Title and sentence in one name: the focus or the live region of the title reads both, once.
				$Values.ResultSpeech = (@($Values.ResultTitle, $Values.ResultText) | Where-Object { $_ }) -join ' '
				$Values.ResultGlyph = [string][char]$Global:SelfX_ResultGlyphs["$($Result.Kind)"]
				$Values.ResultNoChange = [bool]$Result.NoChange
				$Values.ResultRunId = "$($Flow.RunIdText)"
				$Values.ResultExitCode = "$($Flow.ExitCodeText)"
				# Ticket first (the help window when there is no ticket function); Copilot Chat beside it only where it is offered (client).
				$Values.NextTicket = [bool]$Result.Ticket -and ($Ticket_Available -or ($Btn_Help.Visibility -eq 'Visible'))
				$Values.NextCopilot = [bool]$Result.Copilot -and (Test-SelfXCopilotOffer -Available $Copilot_Available -Entry 'ActionFailed')
				# "Try again" on the device status only when the card can start now; a locked card shows its reason (FixBlockedText).
				$Values.NextRetry = [bool]$Result.Retry -and (($Flow.Page -ne 'Status') -or (Test-SelfXCardCanStart $Row))
				$Stage = Get-SelfXFollowUp -Page $Flow.Page -Kind "$($Result.Kind)" -Special $Flow.Special -Group $Flow.Group -Answer $Flow.Answer -HasNext ([bool]$Flow.NextRow)
				If($Stage -cne 'None')
					{
						$Values.HelpedShow = $True
						$Values.HelpedStage = $Stage
						$Values.HelpedText = [string]$(Switch -CaseSensitive ($Stage)
							{
								'Ask'    { Get-SelfXString 'Copilot_Guide_Helped_Label' }
								'Solved' { Get-SelfXString 'Flow_Helped_Solved' }
								'Next'   { Get-SelfXString 'Flow_Next_Text' $Flow.NextText }
								Default  { Get-SelfXString 'Flow_Next_None' }
							})
						# "No": the ticket stands beside the next solution; without a next solution it is the first step, as after a failure.
						$Help_Offered = $Ticket_Available -or ($Btn_Help.Visibility -eq 'Visible')
						$Values.HelpedTicket = ($Stage -ceq 'Next') -and $Help_Offered
						# A partial result already offers the ticket: beside the next solution it stands only once, a solved problem needs no support.
						If($Stage -cin @('Next', 'Solved')) { $Values.NextTicket = $False }
						If($Stage -ceq 'Solved') { $Values.NextCopilot = $False }
						If($Stage -ceq 'Support')
							{
								$Values.NextTicket = [bool]$Help_Offered
								$Values.NextCopilot = Test-SelfXCopilotOffer -Available $Copilot_Available -Entry 'ActionFailed'
							}
					}
				If($Flow.Special -ceq 'FreeSpace')
					{
						$Free = Get-SelfXFreeSpaceView -Before $Flow.FreeBefore -After $Flow.FreeAfter -Total $Flow.FreeTotal
						If($Free.Show)
							{
								$Values.FreeShow = $True
								$Values.FreeBeforeRatio = [double]$Free.BeforeRatio
								$Values.FreeAfterRatio = [double]$Free.AfterRatio
								$Values.FreeBeforeText = [string](Get-SelfXString 'Flow_FreeSpace_Before' $Free.Before)
								$Values.FreeAfterText = [string](Get-SelfXString 'Flow_FreeSpace_After' $Free.After)
								$Values.FreeGainedText = [string](Get-SelfXString 'Flow_FreeSpace_Gained' $Free.Gained)
								$Values.FreeGainedShow = [bool]$Free.ShowGained
							}
					}
			}
		foreach($Name in $Values.Keys) { $Row | Add-Member -NotePropertyName $Name -NotePropertyValue $Values[$Name] -Force }
		# Actions with the shield while the service does not answer: locked, with the reason as text.
		If($Row.PSObject.Properties['Context'])
			{
				$Down = ([string]$Row.Context).Trim() -eq 'System' -and -not $Global:SelfX_ServiceUp
				$Row | Add-Member -NotePropertyName ServiceDown -NotePropertyValue ([bool]$Down) -Force
				$Row | Add-Member -NotePropertyName ServiceDownText -NotePropertyValue $(If($Down) { [string](Get-SelfXString 'Health_FixBlocked_Line' (Get-SelfXString 'Service_Short_Unavailable')) } Else { '' }) -Force
			}
	}

# A card of the device status whose repair can start now: it has one, it is not blocked (also not by a stopped service) and it does not
# run. A confirmation open elsewhere does not count: "Try again" closes it like any other start.
Function Test-SelfXCardCanStart
	{
		param($Card)
		If(-not $Card) { return $False }
		return ([bool]$Card.HasFix -and -not "$($Card.FixBlocked)" -and -not [bool]$Card.Running)
	}

# Time since "Yes" ("So far 12 seconds." / "So far 3 minutes.").
Function Get-SelfXFlowElapsedText
	{
		param($Flow)
		If(-not $Flow.Started) { return '' }
		$Elapsed = Format-SelfXFlowElapsed -Seconds ([datetime]::UtcNow - $Flow.Started).TotalSeconds
		return [string](Get-SelfXString $Elapsed.Key $Elapsed.Value)
	}

# True for an error of the WPF animation system (for example "cannot animate an immutable object"). Such an error only concerns the
# display; the window can go on.
Function Test-SelfXDisplayError
	{
		param($Exception)
		If(-not ($Exception -is [System.Exception])) { return $False }
		$Base = $Exception.GetBaseException()
		If(-not ($Base -is [System.InvalidOperationException]) -or -not $Base.TargetSite -or -not $Base.TargetSite.DeclaringType) { return $False }
		return ($Base.TargetSite.DeclaringType.Namespace -eq 'System.Windows.Media.Animation')
	}

# Handler of Dispatcher.UnhandledException: a display error is marked handled and logged with its type only (no message, no path).
Function Invoke-SelfXDisplayErrorGuard
	{
		param($ErrorArgs)
		If(-not $ErrorArgs -or -not (Test-SelfXDisplayError $ErrorArgs.Exception)) { return $False }
		$ErrorArgs.Handled = $True
		Write-SelfXLog "Display error handled, the window stays open ($($ErrorArgs.Exception.GetBaseException().GetType().Name))." Warning
		return $True
	}

# The container (row of the list or card of the device status) of a flow, with its template applied; $null when it is not drawn.
Function Get-SelfXFlowContainer
	{
		param([string]$Key)
		$Flow = $Global:SelfX_Flows[$Key]
		If(-not $Flow) { return $null }
		If($Flow.Page -eq 'Status') { $List = $StatusCards; $Item = @($StatusCards.ItemsSource | Where-Object { $_ -and ((Get-SelfXCardKey $_) -eq $Key) } | Select-Object -First 1) }
		Else { $List = $ActionsList; $Item = @($ActionsList.ItemsSource | Where-Object { $_ -and ((Get-SelfXActionKey $_) -eq $Key) } | Select-Object -First 1) }
		If(-not $Item.Count) { return $null }
		$Container = $List.ItemContainerGenerator.ContainerFromItem($Item[0])
		If(-not ($Container -is [System.Windows.Controls.ContentPresenter]) -or -not $Container.ContentTemplate) { return $null }
		[void]$Container.ApplyTemplate()
		return $Container
	}

# True when the row of a flow is on the page that is shown and at least partly in view of its scroll area.
Function Test-SelfXFlowRowVisible
	{
		param($Flow)
		Try
			{
				$Page = $(If($Flow.Page -eq 'Status') { $Page_Status } Else { $Page_Actions })
				$Scroll = $(If($Flow.Page -eq 'Status') { $Page_Status_Scroll } Else { $Page_Actions_Scroll })
				If($Page.Visibility -ne 'Visible') { return $False }
				$Container = Get-SelfXFlowContainer $Flow.Key
				If(-not $Container -or -not $Container.IsVisible) { return $False }
				$Top = $Container.TransformToAncestor($Scroll).Transform([System.Windows.Point]::new(0, 0)).Y
				return (($Top + $Container.ActualHeight) -gt 0) -and ($Top -lt $Scroll.ViewportHeight)
			}
		Catch
			{
				Write-SelfXLog "Place of the row of '$($Flow.Name)' not read ($($_.Exception.GetBaseException().GetType().Name))." Warning
				return $False
			}
	}

# Keyboard focus after a change of a flow: the question of the confirmation, the start button, the running sentence or the result. The
# focus is only taken when it is in that row, nowhere, or the change came from the row itself (confirm, cancel); a result that arrives while
# the user works elsewhere never steals the focus. Screen readers hear it once: by the focus, else by the live region of the row when the
# row is in view, else by the line above the pages ("Running: ..." / "Done: ...", a live region of its own).
# An open confirmation comes into view whole, with the head of its row when it fits (Get-SelfXRevealOffset; B33: only its question was
# brought into view, so it stood on the lower edge and its buttons below). A row of a confirmation or a cancel that is not drawn yet is
# tried again after the next render, at most $Script:SelfXFlowFocusTries times (Get-SelfXFlowFocusStep); then one log line. The repair
# button of a card of the device status that is not there (any more) is skipped without a retry and without a log line.
Function Set-SelfXFlowFocus
	{
		param([string]$Key, [string]$Target, [bool]$Announce, [int]$Attempt = 0)
		$Global:SelfX_FocusFlow = @{ Key = $Key; Target = $Target; Announce = $Announce; Attempt = $Attempt }
		# First try after the layout of the rows drawn again (Update-SelfXActionRows, Loaded); a further try after the next render (ContextIdle).
		$Priority = $(If($Attempt -gt 0) { [System.Windows.Threading.DispatcherPriority]::ContextIdle } Else { [System.Windows.Threading.DispatcherPriority]::Loaded })
		$Form.Dispatcher.BeginInvoke([Action]{
			Try
				{
					$Request = $Global:SelfX_FocusFlow
					$Flow = $Global:SelfX_Flows[$Request.Key]
					If(-not $Flow) { return }
					$Container = Get-SelfXFlowContainer $Request.Key
					$Template = $(If($Container) { $Container.ContentTemplate } Else { $null })
					$Names = @{ ConfirmText = 'ConfirmText'; Start = $(If($Flow.Page -eq 'Status') { 'Fix' } Else { 'RunButton' }); Phases = 'RunText'; Result = 'ResultTitle'; Helped = 'HelpedText' }
					$Element = $(If($Template -and $Names[$Request.Target]) { $Template.FindName($Names[$Request.Target], $Container) } Else { $null })
					$Panel = $(If($Template -and ($Request.Target -eq 'ConfirmText')) { $Template.FindName('ConfirmPanel', $Container) } Else { $null })
					# The user acted in the row (confirmation, cancel): the row must be drawn. Other targets keep the rule above (no focus
					# when the row is not drawn or on another page), without a retry.
					If($Request.Target -in @('ConfirmText', 'Start'))
						{
							$Ready = $Element -and $Element.IsVisible -and (($Request.Target -ne 'ConfirmText') -or ($Panel -and $Panel.IsVisible -and ($Panel.ActualHeight -gt 0)))
							# The repair button of a card need not be there: after a repair the card can be without it or gone from the page.
							$Expected = ($Request.Target -eq 'ConfirmText') -or ($Flow.Page -ne 'Status') -or ($Container -and $Container.Content -and [bool]$Container.Content.HasFix)
							Switch(Get-SelfXFlowFocusStep -Attempt $Request.Attempt -Ready ([bool]$Ready) -Expected ([bool]$Expected))
								{
									'Retry' { Set-SelfXFlowFocus -Key $Request.Key -Target $Request.Target -Announce $Request.Announce -Attempt ($Request.Attempt + 1); return }
									'Fail'
										{
											$Reason = $(If(-not $Container) { 'row not drawn' } ElseIf(-not $Element) { 'element not found' } Else { 'not visible' })
											Write-SelfXLog "Guided run of '$($Flow.Name)': $($Request.Target) not brought into view ($Reason) after $($Request.Attempt + 1) tries." Warning
											return
										}
								}
						}
					# Phases and result of a row that is not in the list right now (search, "Show more solutions" closed): nothing to focus.
					If(-not $Container) { return }
					$Focused = [System.Windows.Input.Keyboard]::FocusedElement
					$Inside = ($null -eq $Focused) -or ($Focused -is [System.Windows.Window]) -or (($Focused -is [System.Windows.DependencyObject]) -and $Container.IsAncestorOf($Focused))
					$Focused_Now = $False
					If($Element -and $Element.IsVisible -and ($Inside -or $Request.Target -in @('ConfirmText', 'Start', 'Helped')))
						{
							$Focused_Now = [bool]$Element.Focus()
							# A window in the background cannot take the keyboard (Windows did not let it come to the front): no failure of the row.
							If(-not $Focused_Now -and $Form.IsActive -and $Element.IsEnabled) { Write-SelfXLog "Guided run of '$($Flow.Name)': keyboard focus not taken by $($Request.Target)." Warning }
							If($Panel) { Show-SelfXConfirmWhole -Flow $Flow -Container $Container -Panel $Panel }
							Else { $Element.BringIntoView() }
						}
					# The element that got the focus is read out with it: no second announcement of the same text. A row that is scrolled out of
					# view (the lists do not virtualize, so its elements stay "visible") is announced by the line above the pages instead.
					If($Request.Announce -and -not $Focused_Now -and (Test-SelfXFlowRowVisible $Global:SelfX_Flows[$Request.Key]))
						{
							foreach($Name in 'ResultTitle', 'RunText')
								{
									$Live = $Template.FindName($Name, $Container)
									If($Live -and $Live.IsVisible) { Send-SelfXLiveRegion $Live; break }
								}
						}
				}
			Catch { Write-SelfXLog "Keyboard focus of the guided run not set ($($_.Exception.GetType().Name))." Warning }
		}, $Priority) | Out-Null
	}

# Scrolls the page of a flow so that its open confirmation is in view whole (Get-SelfXRevealOffset). The layout is brought up to date
# first: the focus may have moved the scroll area already (Focus brings the question into view on its own).
Function Show-SelfXConfirmWhole
	{
		param($Flow, $Container, $Panel)
		$Scroll = $(If($Flow.Page -eq 'Status') { $Page_Status_Scroll } Else { $Page_Actions_Scroll })
		Try
			{
				$Scroll.UpdateLayout()
				$Origin = [System.Windows.Point]::new(0, 0)
				$RowTop = $Container.TransformToAncestor($Scroll).Transform($Origin).Y
				$Top = $Panel.TransformToAncestor($Scroll).Transform($Origin).Y
				$Offset = Get-SelfXRevealOffset -Offset $Scroll.VerticalOffset -Viewport $Scroll.ViewportHeight -RowTop $RowTop -Top $Top -Bottom ($Top + $Panel.ActualHeight)
				If([Math]::Abs($Offset - $Scroll.VerticalOffset) -ge 1) { $Scroll.ScrollToVerticalOffset($Offset) }
			}
		Catch
			{
				Write-SelfXLog "Confirmation of '$($Flow.Name)' not brought into view whole ($($_.Exception.GetBaseException().GetType().Name))." Warning
				$Panel.BringIntoView()
			}
	}

# Keyboard focus inside a list that is drawn again (the list of solutions after a change, the cards after the status of the service was
# read): the key of the row and the name of the focused element, so the focus can be put back on the same element of the new row.
Function Get-SelfXListFocus
	{
		param($List, [ValidateSet('Action', 'Card')][string]$Kind)
		If(-not $List.IsKeyboardFocusWithin) { return $null }
		$Focused = [System.Windows.Input.Keyboard]::FocusedElement
		If(-not ($Focused -is [System.Windows.FrameworkElement]) -or -not $Focused.Name -or -not $Focused.DataContext) { return $null }
		$Key = $(If($Kind -eq 'Card') { Get-SelfXCardKey $Focused.DataContext } Else { Get-SelfXActionKey $Focused.DataContext })
		return @{ List = $List; Kind = $Kind; Key = $Key; Name = $Focused.Name }
	}
Function Restore-SelfXListFocus
	{
		param($Keep)
		If(-not $Keep) { return }
		$Global:SelfX_ListFocus = $Keep
		$Form.Dispatcher.BeginInvoke([Action]{
			Try
				{
					$Keep = $Global:SelfX_ListFocus
					If($Keep.List.IsKeyboardFocusWithin) { return }
					foreach($Item in @($Keep.List.ItemsSource))
						{
							If(-not $Item) { continue }
							$Key = $(If($Keep.Kind -eq 'Card') { Get-SelfXCardKey $Item } Else { Get-SelfXActionKey $Item })
							If($Key -ne $Keep.Key) { continue }
							$Container = $Keep.List.ItemContainerGenerator.ContainerFromItem($Item)
							If(-not ($Container -is [System.Windows.Controls.ContentPresenter]) -or -not $Container.ContentTemplate) { return }
							[void]$Container.ApplyTemplate()
							$Element = $Container.ContentTemplate.FindName($Keep.Name, $Container)
							If($Element -and $Element.IsVisible -and $Element.IsEnabled) { [void]$Element.Focus() }
							return
						}
				}
			Catch { Write-SelfXLog "Keyboard focus not put back in the list ($($_.Exception.GetType().Name))." Warning }
		}, [System.Windows.Threading.DispatcherPriority]::Loaded) | Out-Null
	}

# Draws the rows and cards again with the state of their flows, updates the line above the pages and sets the focus.
Function Update-SelfXFlowView
	{
		param([string]$Key = '', [string]$Focus = '', [switch]$Announce)
		foreach($Action in @($Global:SelfX_AllActions)) { If($Action) { Set-SelfXRowFlowView -Row $Action -Flow $Global:SelfX_Flows[(Get-SelfXActionKey $Action)] } }
		$Keep = Get-SelfXListFocus -List $ActionsList -Kind Action
		Try { Update-SelfXActionRows -Keep }
		Catch { Write-SelfXLog "The list of solutions was not drawn again ($($_.Exception.GetType().Name))." Warning }
		Restore-SelfXListFocus $Keep
		Update-SelfXStatusView
		Update-SelfXRunBar
		If($Key -and ($Focus -or $Announce)) { Set-SelfXFlowFocus -Key $Key -Target $Focus -Announce ([bool]$Announce) }
	}

# Line above every page (Get-SelfXRunBar). A result whose row is in view counts as seen.
Function Update-SelfXRunBar
	{
		$Entries = @(@(foreach($Flow in @($Global:SelfX_Flows.Values))
			{
				$Phase = "$($Flow.State.Phase)"
				If($Phase -cnotin @('Running', 'Checking', 'Result')) { continue }
				If(($Phase -ceq 'Result') -and $Flow.State.Viewed) { continue }
				# The result of a card that the device status does not show any more cannot be shown: it counts as seen.
				If(($Phase -ceq 'Result') -and ($Flow.Page -eq 'Status') -and -not (Test-SelfXCardKeyPresent -Key $Flow.Key -Items $Global:Health_Items))
					{
						$Flow.State = Step-SelfXFlow -State $Flow.State -Trigger Viewed
						continue
					}
				$Visible = Test-SelfXFlowRowVisible $Flow
				If(($Phase -ceq 'Result') -and $Visible) { $Flow.State = Step-SelfXFlow -State $Flow.State -Trigger Viewed; continue }
				[pscustomobject]@{ Key = $Flow.Key; Name = $Flow.Name; Phase = $Phase; Viewed = $False; RowVisible = $Visible; Started = $Flow.Started; Kind = "$($Flow.State.Kind)" }
			}) | Sort-Object Started)
		$Bar = Get-SelfXRunBar -Flows $Entries
		$Global:SelfX_RunBarKey = $Bar.Key
		If(-not $Bar.Visible) { $RunBar.Visibility = 'Collapsed'; return }
		$Running = $Bar.TextKey -eq 'Flow_RunBar_Running'
		$RunBar_Busy.Visibility = $(If($Running) { 'Visible' } Else { 'Collapsed' })
		$RunBar_Done.Visibility = $(If($Running) { 'Collapsed' } Else { 'Visible' })
		If(-not $Running)
			{
				# "Done: ..." with the symbol and the color of the kind of the result (never the check mark after a failure).
				$Kind = $(If($Bar.Kind) { $Bar.Kind } Else { 'NotPossible' })
				$RunBar_Done.Text = [string][char]$Global:SelfX_ResultGlyphs[$Kind]
				$RunBar_Done.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, $Global:SelfX_ResultColors[$Kind])
			}
		# Visible first: the live region announces only a text that is shown.
		$RunBar.Visibility = 'Visible'
		$Text = [string](Get-SelfXString $Bar.TextKey $Bar.Name)
		If($RunBar_Text.Text -cne $Text) { $RunBar_Text.Text = $Text }
	}

# "Show" in the line above the pages: the page of the solution, its row in view (the search is cleared and "Show more solutions" opened
# when the row is not in the list) and the focus on its running sentence or result.
Function Show-SelfXFlowRow
	{
		param([string]$Key)
		$Flow = $Global:SelfX_Flows[$Key]
		If(-not $Flow) { return }
		If($Flow.Page -eq 'Status') { Show-SelfXPage 'Status' }
		Else
			{
				Show-SelfXPage 'Troubleshooting'
				If(-not @($ActionsList.ItemsSource | Where-Object { $_ -and ((Get-SelfXActionKey $_) -eq $Key) }).Count)
					{
						$Global:SelfX_MoreOpen = $True
						$FilterTextBox.Text = ''
						Update-SelfXActionList
					}
			}
		$ActionsList.UpdateLayout()
		$Target = $(If("$($Flow.State.Phase)" -ceq 'Result') { 'Result' } Else { 'Phases' })
		$Global:SelfX_FocusFlow = @{ Key = $Key; Target = $Target }
		$Form.Dispatcher.BeginInvoke([Action]{
			Try
				{
					$Container = Get-SelfXFlowContainer $Global:SelfX_FocusFlow.Key
					If(-not $Container) { return }
					$Name = $(If($Global:SelfX_FocusFlow.Target -eq 'Result') { 'ResultTitle' } Else { 'RunText' })
					$Element = $Container.ContentTemplate.FindName($Name, $Container)
					If($Element -and $Element.IsVisible) { [void]$Element.Focus(); $Element.BringIntoView() } Else { $Container.BringIntoView() }
					Update-SelfXRunBar
				}
			Catch { Write-SelfXLog "Row of the guided run not shown ($($_.Exception.GetType().Name))." Warning }
		}, [System.Windows.Threading.DispatcherPriority]::Loaded) | Out-Null
	}
$RunBar_Show.Add_Click({ If($Global:SelfX_RunBarKey) { Show-SelfXFlowRow $Global:SelfX_RunBarKey } })

# Every second while a flow runs or a result was not seen: the time so far (set in the row without drawing it again, so the focus stays),
# the time limit of the status check and the line above the pages.
$Flow_Timer = New-Object System.Windows.Threading.DispatcherTimer
$Flow_Timer.Interval = [TimeSpan]::FromSeconds(1)
$Flow_Timer.Add_Tick({
	Complete-SelfXFlowChecks -TimedOutOnly
	$Active = $False
	foreach($Flow in @($Global:SelfX_Flows.Values))
		{
			$Phase = "$($Flow.State.Phase)"
			If($Phase -cin @('Running', 'Checking'))
				{
					$Active = $True
					$Text = Get-SelfXFlowElapsedText $Flow
					$Container = Get-SelfXFlowContainer $Flow.Key
					If($Container)
						{
							$Element = $Container.ContentTemplate.FindName('FlowElapsed', $Container)
							If($Element -and ($Element.Text -cne $Text)) { $Element.Text = $Text }
							# F10: the note says when the action or its check waits for its turn at the service (in place, the focus stays).
							$Note = Get-SelfXFlowRunNote $Flow
							$Note_Element = $Container.ContentTemplate.FindName('RunNote', $Container)
							If($Note_Element -and ($Note_Element.Text -cne $Note))
								{
									$Note_Element.Text = $Note
									$Note_Element.Visibility = $(If($Note) { 'Visible' } Else { 'Collapsed' })
								}
						}
				}
			ElseIf(($Phase -ceq 'Result') -and -not $Flow.State.Viewed) { $Active = $True }
		}
	Update-SelfXRunBar
	If(-not $Active) { $Flow_Timer.Stop() }
})

# Link action of the catalogue: opens the https address of the setting in the browser of the user. No script runs. Returns $True when the
# page was opened; the result of a failure stands in the row (Confirm-SelfXFlow).
Function Open-SelfXCatalogLink
	{
		param($Row)
		$Link = Resolve-SelfXCatalogLink -Key ([string]$Row.Link).Trim() -Value (Get-SelfXText ([string]$Row.Link).Trim() '')
		If($Link.State -ne 'Ok') { Write-SelfXLog "Link action '$($Row.Id)' was not opened: setting is $($Link.State)." 'Warning'; return $False }
		Try
			{
				If(-not (Open-SelfXUriUnelevated $Link.Uri)) { Start-Process $Link.Uri -ErrorAction Stop }
				Write-SelfXLog "Link action '$($Row.Id)': opened (host $(([uri]$Link.Uri).Host))."
				return $True
			}
		Catch
			{
				Write-SelfXLog "Link action '$($Row.Id)' not opened ($($_.Exception.GetType().Name))." Warning
				return $False
			}
	}

# Settings action of the catalogue (Context Settings): opens a page of the Settings app as the user. The address is built here from the
# fixed list (Get-SelfXCatalogSettingsUri, checked again before the start); the catalogue only chooses the name of a page. No script runs
# and the service is not involved. Returns $True when the page was opened.
Function Open-SelfXCatalogSettings
	{
		param($Row)
		$Uri = Get-SelfXCatalogSettingsUri ([string]$Row.Settings)
		If(-not $Uri) { Write-SelfXLog "Settings action '$($Row.Id)' was not opened: the page is not on the fixed list of SelfX." 'Warning'; return $False }
		Try
			{
				If(-not (Open-SelfXUriUnelevated $Uri)) { Start-Process -FilePath $Uri -ErrorAction Stop }
				Write-SelfXLog "Settings action '$($Row.Id)': page $([string]$Row.Settings) of the Settings app opened."
				return $True
			}
		Catch
			{
				Write-SelfXLog "Settings action '$($Row.Id)' not opened ($($_.Exception.GetType().Name))." Warning
				return $False
			}
	}

# "Start" of a solution of the list: opens its confirmation in the row (no dialog). The way in (button of the row, "Send logs", the
# status icon) does not matter: the row is brought onto the page first, so the confirmation is always where the user sees it.
Function Run_Remediation($rowObj)
	{
		If(-not $rowObj) { return }
		$Context = ([string]$rowObj.Context).Trim()
		If(($Context -ne 'Link') -and ($Context -ne 'Settings') -and [string]::IsNullOrWhiteSpace([string]$rowObj.Script)) { return }
		# The action runs already (its start button is locked; this also covers a second request from the tray).
		If($rowObj.Running) { return }
		$Key = Get-SelfXActionKey $rowObj
		If(($Page_Actions.Visibility -ne 'Visible') -or -not @($ActionsList.ItemsSource | Where-Object { $_ -and ((Get-SelfXActionKey $_) -eq $Key) }).Count)
			{
				Show-SelfXPage 'Troubleshooting'
				If(-not @($ActionsList.ItemsSource | Where-Object { $_ -and ((Get-SelfXActionKey $_) -eq $Key) }).Count)
					{
						$Global:SelfX_MoreOpen = $True
						$FilterTextBox.Text = ''
						Update-SelfXActionList
					}
			}
		$Start = $(Switch($Context) { 'Link' { 'Link' } 'Settings' { 'Settings' } 'System' { 'System' } Default { 'User' } })
		$Flow = New-SelfXFlowRecord -Key $Key -Page 'Troubleshooting' -Name "$($rowObj.Name)" -Group "$($rowObj.Plain)".Trim() -Start $Start -Row $rowObj
		$Script_Name = ([string]$rowObj.Script).Trim()
		$Flow.Special = $(If(([string]$rowObj.Post_Action).Trim() -in 'MailReport', 'MailSessionReport') { 'MailReport' } ElseIf($Script_Name -eq $Global:SelfX_ScanScript) { 'Scan' } ElseIf($Script_Name -eq $Global:SelfX_PrinterQueueScript) { 'PrinterQueue' } ElseIf($Script_Name -ceq $Global:SelfX_KeyboardLayoutScript) { 'KeyboardLayout' } ElseIf($Script_Name -ceq $Global:SelfX_SignInRepairScript) { 'SignInRepair' } Else { '' })
		# Disruptive action (<Disruptive>True</Disruptive>): a warning line when the own session looks busy. Only the state of the own session is read.
		$Disturb_Text = Get-SelfXDisturbWarning -Enabled $Global:SelfX_DisturbWarning -Disruptive (([string]$rowObj.Disruptive).Trim() -eq 'True') -Text (Get-SelfXString 'Disturb_Warning_Text')
		If($Disturb_Text) { Write-SelfXLog "Action '$($rowObj.Id)': disturbance hint added to the confirmation." }
		# F12: the keyboard action names the display language of Windows in the language of the window (only when both are the same language).
		$Keyboard_What = ''
		$Keyboard_Name = ''
		If($Flow.Special -ceq 'KeyboardLayout')
			{
				$Keyboard_Name = Get-SelfXKeyboardLanguageName -WindowCulture "$($SelfX_UI_Language.Culture)" -WindowName "$($SelfX_UI_Language.Name)" -DisplayCulture ([System.Globalization.CultureInfo]::CurrentUICulture)
				If($Keyboard_Name) { $Keyboard_What = [string](Get-SelfXString 'Keyboard_Layout_What_Named' $Keyboard_Name) }
			}
		Open-SelfXFlow -Flow $Flow -Fallback "$($rowObj.Alerte_MSG)" -System ($Start -eq 'System') -Disturb $Disturb_Text -What $Keyboard_What
		If($Keyboard_Name -and $Flow.Plain) { $Flow.Plain['NotNeeded'] = [string](Get-SelfXString 'Keyboard_Layout_NotNeeded_Named' $Keyboard_Name) }
	}

# "Start" of a repair of the device status (not the Settings pages: they only open a page of the Settings app as the user).
Function Open-SelfXRepairFlow
	{
		param($Card, $App = $null)
		$Key = Get-SelfXCardKey $Card
		# The texts of the group describe the standard script only; another script of the company gets the neutral confirmation.
		$Group = Get-SelfXRepairTextGroup -HealthId "$($Card.HealthId)" -Remediation "$($Card.Remediation)"
		# The print queue (example in Health_Config.xml) has the texts of its action: the confirmation must say that all waiting jobs are lost.
		If("$($Card.Remediation)" -and ("$($Card.Remediation)" -eq $Global:SelfX_PrinterQueueScript)) { $Group = 'Device_PrinterQueue' }
		If(-not $Group -and "$($Card.Remediation)") { Write-SelfXLog "Repair '$($Card.Property)': no text group for this script; the neutral confirmation is shown." }
		$Start = $(If($App) { 'AppRetry' } ElseIf($Card.UserRemediation) { 'TwoPart' } Else { 'Repair' })
		$Flow = New-SelfXFlowRecord -Key $Key -Page 'Status' -Name "$($Card.Property)" -Group $Group -Start $Start -Card $Card
		$Fallback = [string](Get-SelfXString 'Health_Fix_Confirm' $Card.Property)
		$Yes = ''
		$Disturb = ''
		$What = ''
		Switch($Card.Remediation)
			{
				$Global:SelfX_RestartScript
					{
						$Flow.Special = 'Restart'
						$Fallback = [string](Get-SelfXString 'Health_Restart_Confirm')
						$Yes = [string](Get-SelfXString 'Button_Restart_Now')
						$Disturb = Get-SelfXDisturbWarning -Enabled $Global:SelfX_DisturbWarning -Disruptive $True -Text (Get-SelfXString 'Disturb_Warning_Text')
						If($Disturb) { Write-SelfXLog 'Restart: disturbance hint added to the confirmation.' }
					}
				$Global:SelfX_FreeSpaceScript { $Flow.Special = 'FreeSpace'; $Fallback = [string](Get-SelfXString 'Health_FreeSpace_Confirm' "$($Card.HealthName)") }
				$Global:SelfX_SearchIndexScript { $Flow.Special = 'SearchIndex'; $Fallback = [string](Get-SelfXString 'Health_SearchIndex_Confirm'); $Yes = [string](Get-SelfXString 'Health_SearchIndex_Button') }
				$Global:SelfX_PrinterQueueScript { $Flow.Special = 'PrinterQueue' }
				$Global:SelfX_AppsScript { $Flow.Special = $(If($App) { 'AppRetry' } Else { 'Apps' }) }
			}
		If($App)
			{
				$Flow.AppId = "$($App.Id)"
				$Flow.AppName = "$($App.Name)"
				$What = [string](Get-SelfXString 'Health_Apps_One_Confirm' "$($App.Name)")
			}
		Open-SelfXFlow -Flow $Flow -Fallback $Fallback -System $True -Disturb $Disturb -Checks ($Flow.Special -ne 'Restart') -YesDefault $Yes -What $What
	}

# Buttons of the guided run in a row of the list or a card of the device status.
Function Invoke-SelfXFlowButton
	{
		param([string]$Tag, [string]$Key)
		$Flow = $Global:SelfX_Flows[$Key]
		If(-not $Flow) { return $False }
		Switch($Tag)
			{
				'FlowYes'     { Confirm-SelfXFlow -Key $Key }
				'FlowNo'      { If($Global:SelfX_ConfirmKey -eq $Key) { Close-SelfXConfirm -Reason Cancel } }
				'FlowClose'
					{
						$Flow.State = Step-SelfXFlow -State $Flow.State -Trigger Dismiss
						$Flow.RunId = ''
						Update-SelfXFlowView -Key $Key -Focus $Flow.State.Focus
					}
				'FlowRetry'
					{
						# "Try again" opens the confirmation again: every run needs its own "Yes".
						If($Flow.Page -eq 'Status')
							{
								$Card = @($StatusCards.ItemsSource | Where-Object { $_ -and ((Get-SelfXCardKey $_) -eq $Key) } | Select-Object -First 1)
								If($Card.Count -and (Test-SelfXCardCanStart $Card[0]))
									{
										$App = $(If($Flow.AppId) { @($Card[0].Apps | Where-Object { "$($_.Id)" -eq $Flow.AppId } | Select-Object -First 1) } Else { @() })
										Open-SelfXRepairFlow -Card $Card[0] -App $(If($App.Count) { $App[0] } Else { $null })
									}
								Else { Write-SelfXLog "Try again of '$($Flow.Name)': the repair cannot start right now; nothing was opened." Warning }
							}
						Else
							{
								Run_Remediation $Flow.Row
								# The same problem as before: a new "Yes" or "No" belongs to the solution the user started with.
								$Again = $Global:SelfX_Flows[$Key]
								If($Again -and ("$($Again.State.Phase)" -ceq 'Confirm')) { $Again.Origin = $Flow.Origin; $Again.Chain = $Flow.Chain }
							}
					}
				# "Did that help?": the answer is kept in memory and in the log of the user on this device.
				{ $_ -in 'FlowHelpedYes', 'FlowHelpedNo' }
					{
						If(("$($Flow.State.Phase)" -cne 'Result') -or $Flow.Answer) { return $True }
						$Flow.Answer = $(If($Tag -eq 'FlowHelpedYes') { 'Yes' } Else { 'No' })
						$Global:SelfX_Attempts = @(Set-SelfXAttemptAnswer -Attempts $Global:SelfX_Attempts -Key $Key -Answer $Flow.Answer)
						If($Flow.Answer -ceq 'No')
							{
								$Flow.NextRow = Get-SelfXNextSolution -Actions $Global:SelfX_AllActions -Origin $(If($Flow.Origin) { $Flow.Origin } Else { $Flow.Group }) -Current $Flow.Group -Tried $Global:SelfX_Attempts -ServiceUp $Global:SelfX_ServiceUp
								# Names of the list are mostly problems ("Your device is running slow"): the row says what the solution does.
								If($Flow.NextRow)
									{
										$Flow.NextText = "$((Get-SelfXFlowPlain "$($Flow.NextRow.Plain)".Trim())['What'])"
										If(-not $Flow.NextText) { $Flow.NextText = "$($Flow.NextRow.Name)" }
									}
							}
						Write-SelfXLog "Action '$($Flow.Name)': helped: $($Flow.Answer)$(If($Flow.NextRow) { ", next solution '$($Flow.NextRow.Name)'" })."
						Update-SelfXFlowView -Key $Key -Focus 'Helped'
					}
				# The next solution opens its own confirmation: nothing starts without a new "Yes". This result is closed; what was tried stays known.
				'FlowNext'
					{
						$Next_Row = $Flow.NextRow
						If(-not $Next_Row) { return $True }
						$Next_Origin = $(If($Flow.Origin) { $Flow.Origin } Else { $Flow.Group })
						Run_Remediation $Next_Row
						$Next_Flow = $Global:SelfX_Flows[(Get-SelfXActionKey $Next_Row)]
						If(-not $Next_Flow -or ("$($Next_Flow.State.Phase)" -cne 'Confirm')) { Write-SelfXLog "Next solution '$($Next_Row.Name)': its confirmation was not opened." Warning; return $True }
						$Next_Flow.Origin = $Next_Origin
						$Next_Flow.Chain = $(If($Flow.Chain) { $Flow.Chain } Else { $Key })
						$Flow.State = Step-SelfXFlow -State $Flow.State -Trigger Dismiss
						$Flow.RunId = ''
						Update-SelfXFlowView -Key $Next_Flow.Key -Focus 'ConfirmText'
					}
				# B46: the ticket opened from the result of a System run, directly or through "Ask Copilot" of that result, carries its run ID with the name
				# of the line; the number stays with the result (also after a ticket was prepared) and is dropped when the result is closed.
				'FlowTicket'  { If($Ticket_Available) { $Run_Id = "$($Flow.RunId)"; Show-SelfXTicketDialog -RunId $Run_Id -RunActionName $(If($Run_Id) { "$($Flow.Name)" } Else { '' }) } Else { Show-SelfXHelpDialog } }
				'FlowCopilot' { $Run_Id = "$($Flow.RunId)"; Show-SelfXCopilotDialog -RunId $Run_Id -RunActionName $(If($Run_Id) { "$($Flow.Name)" } Else { '' }) }
				Default       { return $False }
			}
		return $True
	}

$ActionsList.AddHandler([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent, [System.Windows.RoutedEventHandler]{
	param($sender, $event)
	$Button = $event.OriginalSource
	If($Button -isnot [System.Windows.Controls.Button]) { return }
	$Row = $Button.DataContext
	Switch("$($Button.Tag)")
		{
			'Run'  { Run_Remediation -rowObj $Row }
			'Info' { Switch-SelfXActionInfo -Row $Row }
			Default { If("$($Button.Tag)" -like 'Flow*' -and $Row) { [void](Invoke-SelfXFlowButton -Tag "$($Button.Tag)" -Key (Get-SelfXActionKey $Row)) } }
		}
})

#******************************************************************************
# Actions with Context "System" are sent to the local SelfX service (runs as SYSTEM)
#******************************************************************************
$Global:SvcAction_Running = $False
$Global:SvcAction_FlowKey = ''
# F10: the shared table of the running System action (time of its last BUSY) and whether the window shows that it waits for its turn.
$Global:SvcAction_WaitState = $null
$Global:SvcAction_WaitShown = $False
# The run ID of a System run (DONE <code> <run id>, TIMEOUT <run id>) is kept with the flow of its result (Flow.RunId, B46) and goes into
# the ticket opened from that result only, so the support finds that run in SelfXService.log. Only a value checked by
# ConvertFrom-SelfXActionResponse and Get-SelfXFlowRunIdText is kept.
# Repairs that SelfX treats specially (Health_Config.xml): the restart needs its own warning and never runs in
# "Fix all problems"; the app repair reports that it continues in the background.
$Global:SelfX_RestartScript = 'SelfX_Device_Restart.ps1'
$Global:SelfX_AppsScript = 'SelfX_Apps_RetryInstall.ps1'
$Global:SelfX_FreeSpaceScript = 'SelfX_Device_FreeSpace.ps1'
# Signature update (Defender): the repair of the rows Defender and Compliance. The button of the row Compliance is named after what it does.
$Global:SelfX_SignatureScript = 'SelfX_Defender_UpdateSignature.ps1'
# "Your device is running slow": the only user script whose output the window reads (one line with the freed bytes, Get-SelfXFreedBytes).
$Global:SelfX_DeviceSlowScript = 'SelfX_Device_DeviceSlow.ps1'
# Rebuild of the Windows search (row SearchIndex): own button, own confirmation, own texts per exit code; never in "Fix all problems".
$Global:SelfX_SearchIndexScript = 'SelfX_Search_ResetIndex.ps1'
# Print queue (action D_Device_PrinterQueue; a company can also use it as a repair): own texts per exit code; deletes the waiting print jobs
# of all users, so it is never in "Fix all problems".
$Global:SelfX_PrinterQueueScript = 'SelfX_Printer_ClearQueue.ps1'
# Keyboard layout of the display language (action D_Device_KeyboardLayout, user context): own texts for 10 and 11; after 0 or 3 the window
# activates the layout in the running session (Invoke-SelfXKeyboardSessionLayout).
$Global:SelfX_KeyboardLayoutScript = 'SelfX_Keyboard_ResetLayout.ps1'
# Repeated sign-in prompts (action D_Account_SignInPrompts, user context): own text for 10 (lock and unlock the PC first).
$Global:SelfX_SignInRepairScript = 'SelfX_Account_RepairSignIn.ps1'
# Text groups of the repairs (Catalog/Plain Fix_<Id>) with the script they describe (Health_Config.xml of the project). Fix_Updates opens
# a page of the Settings app and has no guided run. Fix_IME belongs to the example repair of the Intune service row (commented out in
# the delivered Health_Config.xml): a company that turns it on gets these texts and "Not needed any more" when the service is missing.
$Global:SelfX_RepairTextGroups = @{
	Fix_Defender = 'SelfX_Defender_UpdateSignature.ps1'; Fix_Compliance = 'SelfX_Defender_UpdateSignature.ps1'; Fix_PendingReboot = $Global:SelfX_RestartScript
	Fix_Applications = $Global:SelfX_AppsScript; Fix_Disk = $Global:SelfX_FreeSpaceScript; Fix_SearchIndex = $Global:SelfX_SearchIndexScript
	Fix_IME = 'SelfX_Intune_RestartService.ps1'
}
# Text group of the confirmation of a repair: Fix_<HealthId> only when the card runs the script that the group describes (the name of the
# script without regard to case, like Windows); a company that assigns another script gets '' and with it the neutral Health_Fix_Confirm.
Function Get-SelfXRepairTextGroup
	{
		param([string]$HealthId, [string]$Remediation, [hashtable]$Table = $Global:SelfX_RepairTextGroups)
		If(($HealthId -cnotmatch '^[A-Za-z0-9]{1,40}$') -or -not $Remediation -or -not $Table) { return '' }
		$Group = "Fix_$HealthId"
		foreach($Entry in $Table.GetEnumerator())
			{
				If(("$($Entry.Key)" -ceq $Group) -and "$($Entry.Value)" -and ("$($Entry.Value)" -ieq $Remediation.Trim())) { return $Group }
			}
		return ''
	}

# Message of the rebuild of the Windows search for an exit code other than 0 (SelfX_Search_ResetIndex.ps1): Kind (Information,
# Warning, Danger), the text and whether the way to a ticket is offered. 10, 11, 20 and every unknown code get the general text.
Function Get-SelfXSearchIndexResult
	{
		param($ExitCode, [string]$ActionName)
		$Code = "$ExitCode"
		Switch -CaseSensitive ($Code)
			{
				'12' { Return [pscustomobject]@{ Kind = 'Warning'; Text = (Get-SelfXString 'Health_FixBlocked_OnBattery'); Ticket = $False } }
				'13' { Return [pscustomobject]@{ Kind = 'Warning'; Text = (Get-SelfXString 'Health_SearchIndex_Cooldown'); Ticket = $False } }
				'14' { Return [pscustomobject]@{ Kind = 'Information'; Text = (Get-SelfXString 'Health_SearchIndex_NotNeeded'); Ticket = $False } }
				'15' { Return [pscustomobject]@{ Kind = 'Information'; Text = (Get-SelfXString 'Health_FixBlocked_IndexBusy'); Ticket = $False } }
				'16' { Return [pscustomobject]@{ Kind = 'Warning'; Text = (Get-SelfXString 'Health_FixBlocked_LowDisk'); Ticket = $False } }
				'21' { Return [pscustomobject]@{ Kind = 'Warning'; Text = (Get-SelfXString 'Health_FixBlocked_Unavailable'); Ticket = $False } }
				'22' { Return [pscustomobject]@{ Kind = 'Danger'; Text = (Get-SelfXString 'Health_SearchIndex_RestartFailed'); Ticket = $True } }
				Default { Return [pscustomobject]@{ Kind = 'Danger'; Text = (Get-SelfXString 'Action_Failed_ExitCode_Text' $ActionName $Code); Ticket = $True } }
			}
	}

# Repair that only opens a page of the Settings app (Health_Config.xml, Remediation Settings), for example "Check for updates".
# Runs as the signed-in user, never through the service. Only a page of the fixed list of Get-SelfXSettingsUri is opened, also
# when the status rows say otherwise; the address is built in the code (ms-settings:<page>), never taken from a file.
Function Open-SelfXSettingsPage
	{
		param([string]$Page, [string]$ActionName)
		$Uri = Get-SelfXSettingsUri $Page
		If(-not $Uri)
			{
				Write-SelfXLog "Repair '$ActionName': the page of the Settings app is not on the fixed list; nothing is opened." 'Warning'
				$msgbar.SetDangerAlert((Get-SelfXString 'Health_Settings_Failed'))
				return
			}
		Try
			{
				If(-not (Open-SelfXUriUnelevated $Uri)) { Start-Process -FilePath $Uri -ErrorAction Stop }
				Write-SelfXLog "Repair '$ActionName': page '$Page' of the Settings app opened."
				$msgbar.SetInformationAlert((Get-SelfXString 'Health_Updates_Opened'))
			}
		Catch
			{
				Write-SelfXLog "Repair '$ActionName': page '$Page' of the Settings app could not be opened: $($_.Exception.Message)" 'Warning'
				$msgbar.SetDangerAlert((Get-SelfXString 'Health_Settings_Failed'))
			}
	}

# Repairs with two parts (Health_Config.xml, Remediation UserScript): SelfX starts the part of the user itself (with the rights of
# the user, never through the service) and, when it has ended, the SYSTEM part through the service. Only names that the health
# result carries are used; SelfX resolves the user script like a user action of the catalogue (Resolve-SelfXScriptPath).
$Global:FreeSpace_Active = $False
$Global:FreeSpace_Pending = $False
$Global:FreeSpace_Card = $null
$Global:FreeSpace_Process = $null
$Global:FreeSpace_Before = $null
$Global:FreeSpace_TeamsSkipped = $False
$Global:FreeSpace_FlowKey = ''

# Free space in GB of the drive of the card (for example C:), or of the Windows drive; $null when it cannot be read.
Function Get-SelfXDriveFreeGB
	{
		param([string]$Drive = '')
		Try
			{
				If($Drive -notmatch '^[A-Za-z]:$') { $Drive = [IO.Path]::GetPathRoot([Environment]::SystemDirectory).TrimEnd('\') }
				Return ((New-Object System.IO.DriveInfo ($Drive + '\')).AvailableFreeSpace / 1GB)
			}
		Catch
			{
				Write-SelfXLog "Free space of the drive not read ($($_.Exception.GetType().Name))." Warning
				Return $null
			}
	}
# Size in GB of the same drive (the full bar of "before" and "now"); $null when it cannot be read.
Function Get-SelfXDriveSizeGB
	{
		param([string]$Drive = '')
		Try
			{
				If($Drive -notmatch '^[A-Za-z]:$') { $Drive = [IO.Path]::GetPathRoot([Environment]::SystemDirectory).TrimEnd('\') }
				Return ((New-Object System.IO.DriveInfo ($Drive + '\')).TotalSize / 1GB)
			}
		Catch
			{
				Write-SelfXLog "Size of the drive not read ($($_.Exception.GetType().Name))." Warning
				Return $null
			}
	}

# Result sentence of "Free up space": free space before and now; a hint when the Teams cache was kept.
Function Get-SelfXFreeSpaceResultText
	{
		param([string]$Key)
		$Drive = "$($Global:FreeSpace_Card.HealthName)"
		$After = Get-SelfXDriveFreeGB $Drive
		$Before_Text = $(If($null -ne $Global:FreeSpace_Before) { '{0:N1}' -f $Global:FreeSpace_Before } Else { '?' })
		$After_Text = $(If($null -ne $After) { '{0:N1}' -f $After } Else { '?' })
		$Text = Get-SelfXString $Key $Drive $Before_Text $After_Text
		If($Global:FreeSpace_TeamsSkipped) { $Text += ' ' + (Get-SelfXString 'Health_FreeSpace_TeamsSkipped') }
		Return $Text
	}

$FreeSpace_Timer = New-Object System.Windows.Threading.DispatcherTimer
$FreeSpace_Timer.Interval = [TimeSpan]::FromMilliseconds(500)
$FreeSpace_Timer.Add_Tick({
	If($Global:FreeSpace_Process -and -not $Global:FreeSpace_Process.HasExited) { return }
	$FreeSpace_Timer.Stop()
	$Code = $null
	If($Global:FreeSpace_Process) { $Code = $Global:FreeSpace_Process.ExitCode; $Global:FreeSpace_Process.Dispose(); $Global:FreeSpace_Process = $null }
	$Card = $Global:FreeSpace_Card
	# Exit 2 of the user part of "Free up space": done, but Teams was open and its cache was kept.
	$Global:FreeSpace_TeamsSkipped = ($Code -eq 2) -and ($Card.Remediation -eq $Global:SelfX_FreeSpaceScript)
	Write-SelfXLog "Repair '$($Card.Property)': user part $($Card.UserRemediation) finished, exit code $Code." $(If($Code -in @(0, 2)) { 'Info' } Else { 'Warning' })
	# The part of the user frees what it can; the SYSTEM part runs in any case (they do not depend on each other).
	$Global:FreeSpace_Active = $False
	$Global:FreeSpace_Pending = $True
	$Flow = $(If($Global:FreeSpace_FlowKey) { $Global:SelfX_Flows[$Global:FreeSpace_FlowKey] } Else { $null })
	If($Flow) { $Flow.UserPartRan = $True }
	Start-SelfXSystemAction -Script $Card.Remediation -ActionName $Card.Property -RefreshHealth -HealthId "$($Card.HealthId)" -HealthName "$($Card.HealthName)" -FlowKey $Global:FreeSpace_FlowKey
	If(-not ($Global:SvcAction_Running -and ($Global:SvcAction_Script -eq $Card.Remediation))) { $Global:FreeSpace_Pending = $False }
	Update-SelfXStatusView
})

Function Start-SelfXTwoPartRepair
	{
		param($Card, [string]$FlowKey = '')
		If($Global:SvcAction_Running -or $Global:FreeSpace_Active -or (Test-SelfXCheckRunning)) { Complete-SelfXFlow -Key $FlowKey -Status 'Busy'; return }
		$Script_Path = Resolve-SelfXScriptPath -Folder 'Scripts_to_run' -FileName "$($Card.UserRemediation)" -CodeRoot $Current_Folder
		If(-not $Script_Path)
			{
				Write-SelfXLog "Repair '$($Card.Property)': user part $($Card.UserRemediation) not found or not listed; nothing was started." Warning
				Complete-SelfXFlow -Key $FlowKey -Status 'NotStarted'
				return
			}
		$Global:FreeSpace_Card = $Card
		$Global:FreeSpace_FlowKey = $FlowKey
		$Global:FreeSpace_Before = Get-SelfXDriveFreeGB "$($Card.HealthName)"
		$Global:FreeSpace_TeamsSkipped = $False
		$Global:FreeSpace_Pending = $False
		$Flow = $Global:SelfX_Flows[$FlowKey]
		If($Flow) { $Flow.FreeBefore = $Global:FreeSpace_Before; $Flow.FreeTotal = Get-SelfXDriveSizeGB "$($Card.HealthName)" }
		Try { $Global:FreeSpace_Process = Start-SelfXHiddenPowerShell -Path $Script_Path -WorkingDirectory $Current_Folder -PassThru -UserAction }
		Catch
			{
				Write-SelfXLog "Repair '$($Card.Property)': user part not started ($($_.Exception.GetType().Name))." Warning
				Complete-SelfXFlow -Key $FlowKey -Status 'NotStarted'
				return
			}
		$Global:FreeSpace_Active = $True
		Write-SelfXLog "Repair '$($Card.Property)': user part started: $($Card.UserRemediation) (process $($Global:FreeSpace_Process.Id))."
		Update-SelfXFixAllButton
		Update-SelfXStatusView
		$FreeSpace_Timer.Start()
	}
# The quick scan reports its result in its own words: exit code 0 = no threats, 2 = Defender found threats (details in Windows Security).
$Global:SelfX_ScanScript = 'SelfX_Defender_QuickScan.ps1'
$SvcAction_Timer = New-Object System.Windows.Threading.DispatcherTimer
$SvcAction_Timer.Interval = [TimeSpan]::FromMilliseconds(500)
$SvcAction_Timer.Add_Tick({
	If(-not $Global:SvcAction_Handle.IsCompleted)
		{
			Update-SelfXActionWaitView
			return
		}
	$SvcAction_Timer.Stop()
	$Global:SvcAction_WaitShown = $False
	Try
		{
			$Result = @($Global:SvcAction_PS.EndInvoke($Global:SvcAction_Handle)) | Select-Object -Last 1
		}
	Catch
		{
			$Result = [pscustomobject]@{ Status = 'Error'; ExitCode = $null; Message = $_.Exception.Message; RunId = '' }
		}
	$Global:SvcAction_PS.Dispose()
	If($Global:SvcAction_Runspace) { $Global:SvcAction_Runspace.Dispose(); $Global:SvcAction_Runspace = $null }
	$Global:SvcAction_Running = $False
	$Form.Cursor = $null
	Update-SelfXFixAllButton
	# The action has ended: start / Fix button back to normal.
	Set-SelfXActionRunning $Global:SvcAction_Row $False
	$Global:SvcAction_Row = $null
	Update-SelfXStatusView

	# The run ID was checked by ConvertFrom-SelfXActionResponse (8 characters of the fixed alphabet or empty).
	$Run_Id = "$($Result.RunId)"
	Write-SelfXLog ("Service action '{0}' ({1}): {2}, exit code {3}, run {4}. {5}" -f $Global:SvcAction_Name, $Global:SvcAction_Script, $Result.Status, $Result.ExitCode, $(If($Run_Id) { $Run_Id } Else { '-' }), $Result.Message) $(If($Result.Status -eq 'Success') { 'Info' } Else { 'Warning' })
	If($Result.Status -eq 'Unavailable') { Update-SelfXServiceStatus }
	$Flow_Key = $Global:SvcAction_FlowKey
	$Global:SvcAction_FlowKey = ''
	If($Flow_Key -and $Global:SelfX_Flows[$Flow_Key])
		{
			# Guided run: the result stands in the row of the action or the card (never the text of the answer; Get-SelfXFlowResult).
			$Flow = $Global:SelfX_Flows[$Flow_Key]
			$Text = ''
			$Report = ''
			# "Free up space": the sentence with free space before and now comes from Get-SelfXFlowText (Health_FreeSpace_Done / _Partial).
			If($Flow.Special -eq 'FreeSpace') { $Flow.FreeAfter = Get-SelfXDriveFreeGB "$($Global:FreeSpace_Card.HealthName)" }
			ElseIf(($Flow.Special -eq 'MailReport') -and ($Result.Status -eq 'Success'))
				{
					# Kind and next steps follow the status of the e-mail (Get-SelfXFlowResult); the text names the path or the address.
					$Report = "$($Result.Report.Status)"
					$Text = Get-SelfXReportMailText -Report $Result.Report
				}
			Complete-SelfXFlow -Key $Flow_Key -Status "$($Result.Status)" -ExitCode $Result.ExitCode -RunId $Run_Id -Text $Text -Report $Report
		}
	Else
		{
	$msgbar.Clear()
	Switch($Result.Status)
		{
			'Success'     {
				If($Global:FreeSpace_Pending) { $msgbar.SetSuccessAlert((Get-SelfXFreeSpaceResultText 'Health_FreeSpace_Done')) }
				ElseIf($Global:SvcAction_Script -and ($Global:SvcAction_Script -eq $Global:SelfX_SearchIndexScript)) { $msgbar.SetSuccessAlert((Get-SelfXString 'Health_SearchIndex_Done')) }
				ElseIf($Global:SvcAction_PostAction -eq 'MailReport') { Show-SelfXReportMailResult -Report $Result.Report -RunId $Run_Id }
				ElseIf($Global:SvcAction_Script -and ($Global:SvcAction_Script -eq $Global:SelfX_RestartScript)) { $msgbar.SetWarningAlert((Get-SelfXString 'Health_Restart_Started')) }
				ElseIf($Global:SvcAction_AppId) { $msgbar.SetSuccessAlert((Get-SelfXString 'Health_Apps_One_Started' "$Global:SvcAction_AppName")) }
				ElseIf($Global:SvcAction_Script -and ($Global:SvcAction_Script -eq $Global:SelfX_AppsScript) -and -not $Global:FixAll_Active) { $msgbar.SetSuccessAlert((Get-SelfXString 'Health_Apps_Started')) }
				ElseIf($Global:SvcAction_Script -and ($Global:SvcAction_Script -eq $Global:SelfX_ScanScript)) { $msgbar.SetSuccessAlert((Get-SelfXString 'Defender_Scan_Clean_Text')) }
				Else { $msgbar.SetSuccessAlert((Get-SelfXString 'Action_Success_Text' $Global:SvcAction_Name)) }
			}
			'Failed'      {
				If($Global:FreeSpace_Pending) { $msgbar.SetWarningAlert((Get-SelfXFreeSpaceResultText 'Health_FreeSpace_Partial')) }
				ElseIf($Global:SvcAction_Script -and ($Global:SvcAction_Script -eq $Global:SelfX_SearchIndexScript))
					{
						# The script changed nothing when a requirement was not met (12-16, 21); 20 and 22 offer the way to a ticket.
						$Search_Result = Get-SelfXSearchIndexResult -ExitCode $Result.ExitCode -ActionName $Global:SvcAction_Name
						Switch($Search_Result.Kind)
							{
								'Information' { $msgbar.SetInformationAlert($Search_Result.Text) }
								'Warning'     { $msgbar.SetWarningAlert($Search_Result.Text) }
								Default       { $msgbar.SetDangerAlert($Search_Result.Text, $Search_Result.Ticket) }
							}
					}
				ElseIf($Global:SvcAction_Script -and ($Global:SvcAction_Script -eq $Global:SelfX_ScanScript) -and ($Result.ExitCode -eq 2)) { $msgbar.SetWarningAlert((Get-SelfXString 'Defender_Scan_Threats_Text')) }
				# Retry of one app, exit code 4: the app needs no retry any more (nothing was changed).
				ElseIf($Global:SvcAction_AppId -and ($Result.ExitCode -eq 4)) { $msgbar.SetInformationAlert((Get-SelfXString 'Health_Apps_Gone' "$Global:SvcAction_AppName")) }
				Else { $msgbar.SetDangerAlert((Get-SelfXString 'Action_Failed_ExitCode_Text' $Global:SvcAction_Name $Result.ExitCode) + $(If($Run_Id) { ' ' + (Get-SelfXString 'Flow_RunId_Text' $Run_Id) } Else { '' }), $True) }
			}
			'Busy'        { $msgbar.SetWarningAlert($Service_Busy_Text) }
			'OtherSessions' { $msgbar.SetWarningAlert($Service_OtherSessions_Text) }
			'TerminalServer' { $msgbar.SetWarningAlert((Get-SelfXString 'Service_TerminalServer_Text')) }
			'NotNeeded'   { $msgbar.SetInformationAlert((Get-SelfXString 'Service_NotNeeded_Text')) }
			# APPRETRY: the service does not list the app (any more) as not installed.
			'AppGone'     { $msgbar.SetInformationAlert((Get-SelfXString 'Health_Apps_Gone' "$Global:SvcAction_AppName")) }
			'Timeout'     { $msgbar.SetDangerAlert((Get-SelfXString 'Action_Timeout_Text' $Global:SvcAction_Name) + $(If($Run_Id) { ' ' + (Get-SelfXString 'Flow_RunId_Text' $Run_Id) } Else { '' }), $True) }
			'Unavailable' { $msgbar.SetDangerAlert($Service_Unavailable_Text) }
			# The text of the answer is only logged (above), never shown: it can name internals of the service.
			Default       { $msgbar.SetDangerAlert((Get-SelfXString 'Action_Failed_Text' "$Global:SvcAction_Name") + $(If($Run_Id) { ' ' + (Get-SelfXString 'Flow_RunId_Text' $Run_Id) } Else { '' }), $True) }
		}
		}
	$Global:FreeSpace_Pending = $False
	$Global:SvcAction_AppId = ''
	$Global:SvcAction_AppName = ''
	if ($Global:FixAll_Active) {
		# "Fix all problems": count the result, stop when the service is gone or busy, then run the next repair. F10: every repair waits for its
		# turn at the service (another user's action or a check runs first); BUSY comes only after the longest wait.
		If($Result.Status -eq 'Success') { $Global:FixAll_Success++ } Else { $Global:FixAll_Failed.Add($Global:FixAll_Current) }
		# These repairs have no guided run: their result goes to the attempts here, so a ticket names them with their run ID.
		$Fix_Result = Get-SelfXFlowResult -Status "$($Result.Status)" -ExitCode $Result.ExitCode
		$Global:SelfX_Attempts = @(Add-SelfXAttempt -Attempts $Global:SelfX_Attempts -Key "F:$Global:FixAll_Current" -Name $Global:FixAll_Current -Origin "F:$Global:FixAll_Current" -Kind $Fix_Result.Kind -RunId $Run_Id -NoChange ([bool]$Fix_Result.NoChange))
		If($Result.Status -in @('Unavailable', 'Busy'))
			{
				while($Global:FixAll_Queue.Count) { $Global:FixAll_Failed.Add("$($Global:FixAll_Queue.Dequeue().Property)") }
			}
		$Global:SvcAction_RefreshHealth = $False
		Start-SelfXNextFixAll
		return
	}
	if ($Global:SvcAction_RefreshHealth) {
		$Global:SvcAction_RefreshHealth = $False
		# Windows restarts in a few seconds: no further check.
		If(($Result.Status -eq 'Success') -and $Global:SvcAction_Script -and ($Global:SvcAction_Script -eq $Global:SelfX_RestartScript)) { return }
		# Re-check only the remediated status; Start-SysInfoHealthCheck falls back to a full refresh.
		Start-SysInfoHealthCheck -Id $Global:SvcAction_HealthId -Name $Global:SvcAction_HealthName
	}
})

# F10: the message bar of a System action without a guided run ("Fix all problems"): while the action waits for its turn at the service, the
# bar says so instead of "Action running"; the window stays usable (the request runs in the background runspace). A guided run shows it in
# its row (Get-SelfXFlowRunNote).
Function Update-SelfXActionWaitView
	{
		If($Global:SvcAction_FlowKey) { return }
		$Waiting = [bool](Test-SelfXServiceTurnWaiting -WaitState $Global:SvcAction_WaitState)
		If($Waiting -eq [bool]$Global:SvcAction_WaitShown) { return }
		$Global:SvcAction_WaitShown = $Waiting
		$msgbar.Clear()
		If($Waiting) { $msgbar.SetInformationAlert((Get-SelfXString 'Service_Waiting_Text')) }
		Else { $msgbar.SetInformationAlert((Get-SelfXString 'Action_Running_Text' $Global:SvcAction_Name)) }
	}

# Background runspace of a System action. STA lets the MailReport step use the Outlook COM interface in the background.
Function New-SelfXActionRunspace
	{
		$Runspace = [runspacefactory]::CreateRunspace()
		Try
			{
				$Runspace.ApartmentState = 'STA'
				$Runspace.Open()
			}
		Catch
			{
				# The caller logs the error and ends the flow; the runspace that could not be opened is freed here.
				$Runspace.Dispose()
				throw
			}
		return $Runspace
	}

Function Start-SelfXSystemAction
	{
		param(
		[string]$Script,
		[string]$ActionName,
		[switch]$RefreshHealth,
		[string]$HealthId = '',
		[string]$HealthName = '',
		[string]$PostAction = '',
		$Row = $null,
		# Retry of one Intune app: the ID (GUID) goes to the service as APPRETRY, the name is only shown in the messages.
		[string]$AppId = '',
		[string]$AppName = '',
		# Key of the guided run that waits for the result ('' = "Fix all problems": the result goes to the message bar).
		[string]$FlowKey = ''
		)
		if ($Global:SvcAction_Running)
			{
				If($FlowKey) { Complete-SelfXFlow -Key $FlowKey -Status 'Busy' } Else { $msgbar.SetWarningAlert($Service_Busy_Text) }
				return
			}
		If($AppId -and $AppId -cnotmatch '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$')
			{
				Write-SelfXLog "Retry of one app refused: invalid app ID." 'Warning'
				If($FlowKey) { Complete-SelfXFlow -Key $FlowKey -Status 'NotStarted' }
				return
			}
		$Global:SvcAction_AppId = $AppId
		$Global:SvcAction_AppName = $AppName
		$Global:SvcAction_RefreshHealth = [bool]$RefreshHealth
		$Global:SvcAction_HealthId = $HealthId
		$Global:SvcAction_HealthName = $HealthName
		$Global:SvcAction_PostAction = $PostAction
		$Global:SvcAction_Running = $True
		$Global:SvcAction_Name = $ActionName
		$Global:SvcAction_Script = $Script
		$Global:SvcAction_FlowKey = $FlowKey
		Write-SelfXLog "Service action '$ActionName' requested: $Script"
		# A System action left over from before is gone (SvcAction_Timer disposes it).
		$Global:SvcAction_PS = $null
		Try
			{
				$Global:SvcAction_Runspace = New-SelfXActionRunspace
				# Values go into the background runspace as variables, never as text of the command.
				$Global:SvcAction_Runspace.SessionStateProxy.SetVariable('SelfXRunScript', $Script)
				# F10: the request waits for its turn at the service (asks again while BUSY); the shared table tells the window that it waits.
				$Global:SvcAction_WaitState = [hashtable]::Synchronized(@{})
				$Global:SvcAction_WaitShown = $False
				$Global:SvcAction_Runspace.SessionStateProxy.SetVariable('SelfXWaitState', $Global:SvcAction_WaitState)
				$Run_Command = 'Invoke-SelfXSystemAction -Script $SelfXRunScript -WaitForTurn -WaitState $SelfXWaitState'
				# The ID (checked above) goes into the background runspace as a variable, not as text of the command.
				If($AppId)
					{
						$Global:SvcAction_Runspace.SessionStateProxy.SetVariable('SelfXRetryAppId', $AppId)
						$Run_Command = 'Invoke-SelfXAppRetry -AppId $SelfXRetryAppId -WaitForTurn -WaitState $SelfXWaitState'
						Write-SelfXLog "Retry of one app requested: $AppId"
					}
				If($PostAction -eq 'MailReport')
					{
						# Recipient determined again now, the same address as in the help window and the ticket ($Report_Mail).
						$null = Update-SelfXHelpContact
						# Folder of the user for the copy of the report (Downloads\<name>, checked; fallback LOCALAPPDATA). The result names it.
						$Global:SelfX_ReportFolder = Get-SelfXUserReportFolder
						$Mail_Time = (ConvertTo-SelfXUserTime ([datetime]::UtcNow)).ToString('g')
						# Texts are prepared here in the language of the user; the background runspace only opens the e-mail.
						# Body says that the report is attached (Outlook attaches it); ManualBody is for mailto, where the user attaches it.
						$Global:SvcAction_Runspace.SessionStateProxy.SetVariable('SelfXMail', @{
							# The folders come from the window (Get-SelfXLogDataRoot): the runspace has no SelfXPaths.ps1 and does not know a fallback name.
							ReportFolder = (Get-SelfXReportFolder)
							UsersRoot   = (Join-Path (Get-SelfXLogDataRoot) 'Logs\Users')
							To          = $(If(Test-SelfXTicketAddress ("$Report_Mail".Trim())) { "$Report_Mail".Trim() } Else { '' })
							# The subject starts with the fixed marker [SelfX] (not part of the language text, so no translation can drop it).
							Subject     = '[SelfX] ' + [string](Get-SelfXString 'Report_Mail_Subject' $env:COMPUTERNAME)
							Body        = (Get-SelfXString 'Report_Mail_Body' $env:COMPUTERNAME $Mail_Time) + "`r`n`r`n"
							ManualBody  = (Get-SelfXString 'Report_Mail_Body_Manual' $env:COMPUTERNAME $Mail_Time) + "`r`n`r`n"
							CutNote     = [string](Get-SelfXString 'Mail_Cut_Text')
							Destination = "$($Global:SelfX_ReportFolder.Path)"
							# Days of the own user logs added to the report (SupportReport.ps1 checks 1-60, default 7).
							Days        = Get-SelfXConfigValue 'DeviceLogs_Days' '7'
							# R5b-R: the order of the places of the user logs (the runspace has no SelfXEnvironment.ps1).
							Mode        = "$($Global:SelfX_Environment.Mode)"
						})
						# No folder for the copy (neither Downloads nor the fallback can be used): the mail program is not opened, the result says
						# so (status NoFolder); the report of the service stays as it is.
						$Report_Step = $(If("$($Global:SelfX_ReportFolder.Path)") { '(Send-SelfXSupportReport @SelfXMail)' } Else { "([pscustomobject]@{ Status = 'NoFolder'; Path = `$null; Message = ''; UserLogs = 0 })" })
						If(-not "$($Global:SelfX_ReportFolder.Path)") { Write-SelfXLog "Report e-mail: no folder for the copy of the report ($($Global:SelfX_ReportFolder.Reason)); the mail program is not opened." Warning }
						$Run_Command = $Global:SelfXSupportReport_Script + "`r`n" +
							"`$Result = $Run_Command`r`n" +
							"If(`$Result.Status -eq 'Success') { `$Result | Add-Member -NotePropertyName Report -NotePropertyValue $Report_Step }`r`n" +
							"`$Result"
					}
				$Global:SvcAction_PS = [PowerShell]::Create()
				$Global:SvcAction_PS.Runspace = $Global:SvcAction_Runspace
				[void]$Global:SvcAction_PS.AddScript($Global:SelfXClient_Script + "`r`n" + $Run_Command)
				$Global:SvcAction_Handle = $Global:SvcAction_PS.BeginInvoke()
			}
		Catch
			{
				# Nothing reached the service: free what was made, so the next System action is not refused as "busy".
				Write-SelfXLog "Service action '$ActionName' not started ($($_.Exception.GetType().Name))." Warning
				If($Global:SvcAction_PS) { $Global:SvcAction_PS.Dispose(); $Global:SvcAction_PS = $null }
				If($Global:SvcAction_Runspace) { $Global:SvcAction_Runspace.Dispose(); $Global:SvcAction_Runspace = $null }
				$Global:SvcAction_Running = $False
				$Global:SvcAction_FlowKey = ''
				$Global:SvcAction_AppId = ''
				$Global:SvcAction_AppName = ''
				# "Fix all problems" has its own catch (Start-SelfXNextFixAll).
				If(-not $FlowKey) { throw }
				Complete-SelfXFlow -Key $FlowKey -Status 'NotStarted'
				return
			}
		$Form.Cursor = [System.Windows.Input.Cursors]::AppStarting
		# A guided run shows its phases in the row; only "Fix all problems" uses the message bar.
		If(-not $FlowKey)
			{
				$msgbar.Clear()
				$msgbar.SetInformationAlert((Get-SelfXString 'Action_Running_Text' $ActionName))
			}
		$SvcAction_Timer.Start()
		Update-SelfXFixAllButton
		# Start button of the action (or Fix button of the status card) shows that the action runs.
		$Global:SvcAction_Row = $Row
		Set-SelfXActionRunning $Row $True
		Update-SelfXStatusView
	}

# Folder of the user for the ticket file and the copy of the device logs report (B27, B43): Downloads\<Report_Folder_Name>, checked by
# Resolve-SelfXUserReportFolder (SupportReport.ps1). The log names only whether the fallback is used and why, never a path of the profile.
Function Get-SelfXUserReportFolder
	{
		$Folder = Resolve-SelfXUserReportFolder -Name (Get-SelfXString 'Report_Folder_Name')
		If($Folder.Fallback) { Write-SelfXLog "Report folder: the folder in Downloads cannot be used ($($Folder.Reason)); the folder of SelfX in the profile is used." Warning }
		return $Folder
	}

# Opens the ticket e-mail (Send-SelfXTicket) and returns the text of the result (Text) and the status. The file with the whole text goes into
# the folder of the user (Downloads\<name>, checked); mailto ends a shortened text with a note. Without a usable folder the mail program is
# not opened: the result has a sentence of its own and the log names the reason. A message of an error is shown and logged without paths
# (ConvertTo-SelfXStatusMessage). The log names the result only, never the text of the user or the device information.
Function Invoke-SelfXTicketSend
	{
		param([Parameter(Mandatory = $true)]$Ticket, [int]$Rows = 0)
		$Folder = Get-SelfXUserReportFolder
		If(-not "$($Folder.Path)")
			{
				Write-SelfXLog "Ticket e-mail not prepared: no folder for the ticket file ($($Folder.Reason))." Warning
				return [pscustomobject]@{ Status = 'NoFolder'; Text = [string](Get-SelfXString 'Report_Folder_Failed_Text') }
			}
		$Sent = Send-SelfXTicket -To $Global:SelfX_TicketTarget.To -Cc $Global:SelfX_TicketTarget.Cc -Ticket $Ticket -Destination "$($Folder.Path)" -CutNote (Get-SelfXString 'Mail_Cut_Text')
		$Message = ConvertTo-SelfXStatusMessage "$($Sent.Message)"
		Write-SelfXLog "Ticket e-mail prepared: $($Sent.Status), information rows: $Rows$(If("$($Sent.Status)" -notin 'Outlook', 'Manual' -and $Message) { ". $Message" })"
		$Text = Switch("$($Sent.Status)")
			{
				'Outlook' { [string](Get-SelfXString 'Ticket_Opened_Text') }
				'Manual'  { [string](Get-SelfXString 'Ticket_Manual_Text' (Split-Path -Leaf "$($Sent.Path)") (Get-SelfXReportFolderText $Folder)) }
				Default   { [string](Get-SelfXString 'Ticket_Error_Text' $Message) }
			}
		return [pscustomobject]@{ Status = "$($Sent.Status)"; Text = $Text }
	}

# Where the file is, for the result: "Downloads > <name>" or, for the fallback, a short description (never the whole path).
Function Get-SelfXReportFolderText
	{
		param($Folder)
		If($Folder -and -not $Folder.Fallback -and "$($Folder.Display)") { return "$($Folder.Display)" }
		return [string](Get-SelfXString 'Report_Folder_Fallback_Text')
	}

# Mail step of the session report of a terminal server (Post_Action MailSessionReport): finds the newest own SessionLogs file in the folder of the
# user and opens the e-mail for it (Send-SelfXSessionReport, SupportReport.ps1). Nothing is sent. The log names only the status.
# Ticket path: with the ticket on, the e-mail goes the way of a ticket: the ticket address and its Cc (Update-SelfXHelpContact, the same target
# as the ticket dialog), the subject of a ticket ([<Ticket_Tag> <SessionReport_Ticket_Kind>] <device>, New-SelfXTicket) and the fixed fields of a
# ticket (time, device, assignment, Windows build on a server, SelfX version) in front of the text. No free text and no device information:
# the package itself holds the filtered data of the session. With the ticket off the e-mail goes to Support_Mail with its own subject,
# which starts with [SelfX].
Function Invoke-SelfXSessionReportMail
	{
		param([datetime]$Since)
		$Contact = Update-SelfXHelpContact
		$Global:SelfX_ReportFolder = Get-SelfXUserReportFolder
		If(-not "$($Global:SelfX_ReportFolder.Path)")
			{
				Write-SelfXLog "Session report e-mail not prepared: no folder for the report ($($Global:SelfX_ReportFolder.Reason))." Warning
				return [pscustomobject]@{ Status = 'NoFolder'; Path = $null; Message = ''; UserLogs = 0 }
			}
		$Mail_Time = (ConvertTo-SelfXUserTime ([datetime]::UtcNow)).ToString('g')
		# Without the ticket the subject starts with the fixed marker [SelfX] (not part of the language text, so no translation can drop
		# it); with the ticket on, the subject of a ticket starts with its own marker (Ticket_Subject_Tag, default SelfX).
		$Subject = '[SelfX] ' + [string](Get-SelfXString 'SessionReport_Mail_Subject' $env:COMPUTERNAME)
		$Ticket_Head = ''
		$Cc = ''
		If($Ticket_Available -and $Contact -and $Contact.Target)
			{
				$Target = $Contact.Target
				$Ticket = New-SelfXTicket -Tag $Ticket_Tag -KindText (Get-SelfXString 'SessionReport_Ticket_Kind') -DeviceName $env:COMPUTERNAME -Unit $Target.Unit -RoutingSource $Target.Source -GroupTag $Target.GroupTag -Category $Target.Category -WindowsBuild $(If($Global:SelfX_View.ServerRows) { [string][Environment]::OSVersion.Version.Build } Else { '' }) -SelfXVersion "$Tool_Version" -Texts (Get-SelfXTicketTexts) -Culture "$($SelfX_UI_Language.Culture)"
				$Subject = $Ticket.Subject
				$Ticket_Head = $Ticket.HeadBody + "`r`n`r`n"
				If(Test-SelfXTicketAddress "$($Target.Cc)") { $Cc = "$($Target.Cc)" }
				Write-SelfXLog "Session report e-mail: ticket path ($(If($Target.Source -ceq 'Default') { 'default recipient' } Else { 'assignment of the device: ' + (ConvertTo-SelfXTicketAssignmentText -Unit $Target.Unit -Source $Target.Source) }))."
			}
		Try
			{
				$Result = Send-SelfXSessionReport -Folder "$($Global:SelfX_ReportFolder.Path)" -To $(If(Test-SelfXTicketAddress ("$Report_Mail".Trim())) { "$Report_Mail".Trim() } Else { '' }) -Cc $Cc `
					-Subject $Subject -Body ($Ticket_Head + (Get-SelfXString 'SessionReport_Mail_Body' $env:COMPUTERNAME $Mail_Time) + "`r`n`r`n") `
					-ManualBody ($Ticket_Head + (Get-SelfXString 'SessionReport_Mail_Body_Manual' $env:COMPUTERNAME $Mail_Time) + "`r`n`r`n") -CutNote ([string](Get-SelfXString 'Mail_Cut_Text')) -Since $Since.AddMinutes(-2)
			}
		Catch
			{
				Write-SelfXLog "Session report e-mail not prepared ($($_.Exception.GetType().Name))." Warning
				return [pscustomobject]@{ Status = 'Error'; Path = $null; Message = ''; UserLogs = 0 }
			}
		Write-SelfXLog "Session report e-mail prepared: $($Result.Status)."
		return $Result
	}

# Text of the MailReport step for the guided run (kind and next steps: Get-SelfXFlowResult -Report). For mailto the text names the file
# and the folder (the user attaches the file from the Explorer window that is open); the message of a failure is only logged, the text is
# a sentence of its own without it.
Function Get-SelfXReportMailText
	{
		param($Report)
		$Support_Address = If([string]::IsNullOrWhiteSpace($Report_Mail)) { Get-SelfXString 'Report_Support_Fallback' } Else { $Report_Mail.Trim() }
		Switch -CaseSensitive ("$($Report.Status)")
			{
				'Outlook'            { return [string](Get-SelfXString 'Report_Mail_Opened_Text') }
				'OutlookCommandLine' { return [string](Get-SelfXString 'Report_Mail_Recipient_Text' $Support_Address) }
				'Manual'             { return [string](Get-SelfXString 'Report_Mail_Manual_Text' (Split-Path -Leaf "$($Report.Path)") (Get-SelfXReportFolderText $Global:SelfX_ReportFolder) $Support_Address) }
				'NoFolder'           { return [string](Get-SelfXString 'Report_Folder_Failed_Text') }
				Default
					{
						# Paths in the message (drive and UNC) become <path> (ConvertTo-SelfXStatusMessage, SystemInfo.ps1).
						Write-SelfXLog "Report e-mail not prepared: $(ConvertTo-SelfXStatusMessage "$($Report.Message)")" Warning
						return [string](Get-SelfXString 'Report_Mail_Failed_Text')
					}
			}
	}

# Result of the MailReport step (Send-SelfXSupportReport in SupportReport.ps1) for the user, with the run ID of the collection (B43;
# only a run ID of the fixed format, Get-SelfXFlowRunIdText).
Function Show-SelfXReportMailResult
	{
		param($Report, [string]$RunId = '')
		$Support_Address = If([string]::IsNullOrWhiteSpace($Report_Mail)) { Get-SelfXString 'Report_Support_Fallback' } Else { $Report_Mail.Trim() }
		$Run_Id = Get-SelfXFlowRunIdText $RunId
		$Run_Text = $(If($Run_Id) { ' ' + [string](Get-SelfXString 'Flow_RunId_Text' $Run_Id) } Else { '' })
		Switch("$($Report.Status)")
			{
				'Outlook'            { $msgbar.SetSuccessAlert((Get-SelfXString 'Report_Mail_Opened_Text') + $Run_Text) }
				'OutlookCommandLine' { $msgbar.SetSuccessAlert((Get-SelfXString 'Report_Mail_Recipient_Text' $Support_Address) + $Run_Text) }
				'Manual'             { $msgbar.SetWarningAlert((Get-SelfXString 'Report_Mail_Manual_Text' (Split-Path -Leaf "$($Report.Path)") (Get-SelfXReportFolderText $Global:SelfX_ReportFolder) $Support_Address) + $Run_Text) }
				'NoFolder'           { $msgbar.SetDangerAlert((Get-SelfXString 'Report_Folder_Failed_Text') + $Run_Text) }
				Default              { $msgbar.SetDangerAlert((Get-SelfXString 'Report_Not_Found_Text' (ConvertTo-SelfXStatusMessage "$($Report.Message)")) + $Run_Text) }
			}
	}

# State of the local service in the navigation bar (green = running, red = not available)
Function Update-SelfXServiceStatus
	{
		$Up = [bool](Test-SelfXService)
		$Changed = ($Up -ne $Global:SelfX_ServiceUp)
		$Global:SelfX_ServiceUp = $Up
		# Actions with the shield are locked while the service does not answer (and unlocked when it answers again).
		If($Changed) { Write-SelfXLog "SelfX service $(If($Up) { 'answers again' } Else { 'does not answer' }): actions with the shield are $(If($Up) { 'unlocked' } Else { 'locked' })." $(If($Up) { 'Info' } Else { 'Warning' }); Update-SelfXFlowView }
		If($Up)
			{
				$ServiceDot.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, 'OkFg')
				$ServiceDot.Text = [string][char]0xE73E
				$ServiceLabel.Text = Get-SelfXString 'Service_Short_Running'
				$ServicePill.ToolTip = $Service_Running_Text
			}
		Else
			{
				$ServiceDot.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, 'ErrFg')
				$ServiceDot.Text = [string][char]0xEA39
				$ServiceLabel.Text = Get-SelfXString 'Service_Short_Unavailable'
				$ServicePill.ToolTip = $Service_Unavailable_Text
			}
	}

# "Send logs to support" runs the first catalog action with Post_Action MailReport (same confirmation and flow)
$Global:SysInfo_SendLogs_Action = @($Global:SelfX_Detailed_Actions + $Global:SelfX_Quick_Actions |
	Where-Object { ($_.Post_Action -eq 'MailReport') -and ($_.Context -eq 'System') }) | Select-Object -First 1
# Terminal server: the System action is hidden there, so the session report of the own user takes its place (Environment TerminalServer; only in that mode).
If($Global:SysInfo_SendLogs_Action -eq $null)
	{
		$Global:SysInfo_SendLogs_Action = @($Global:SelfX_Detailed_Actions + $Global:SelfX_Quick_Actions |
			Where-Object { ($_.Post_Action -ceq 'MailSessionReport') -and ($_.Context -eq 'User') -and ($_.Environment -ceq 'TerminalServer') -and ($Global:SelfX_Environment.Mode -ceq 'TerminalServer') }) | Select-Object -First 1
	}
If($Global:SysInfo_SendLogs_Action -eq $null)
	{
		$SysInfo_SendLogs.Visibility = "Collapsed"
		$Btn_SendLogs.Visibility = "Collapsed"
	}
Else
	{
		$SysInfo_SendLogs.Add_Click({ Run_Remediation -rowObj $Global:SysInfo_SendLogs_Action })
		$Btn_SendLogs.Add_Click({ Run_Remediation -rowObj $Global:SysInfo_SendLogs_Action })
		# Terminal server: the tile and the button open the session report of the own user, so both tooltips say so (client: the device report).
		$SendLogs_Tooltip_Key = Get-SelfXSendLogsTooltipKey -Mode $Global:SelfX_Environment.Mode -Action $Global:SysInfo_SendLogs_Action
		$SysInfo_SendLogs.ToolTip = Get-SelfXString $SendLogs_Tooltip_Key
		$Btn_SendLogs.ToolTip = Get-SelfXString $SendLogs_Tooltip_Key
	}

# Help area of the navigation: with the ticket function the big "open a ticket" button replaces "Send logs to support"
# (the ticket e-mail carries the device information; the log report stays on the system information page); Copilot Chat has its own button when it is switched on. Both only open the same dialogs as the help window.
If($Ticket_Available)
	{
		$Btn_Ticket.Visibility = 'Visible'
		$Btn_SendLogs.Visibility = 'Collapsed'
		$Btn_Ticket.Add_Click({ Show-SelfXTicketDialog })
	}
If($Copilot_Available)
	{
		$Btn_Copilot.Visibility = 'Visible'
		$Btn_Copilot.Add_Click({ Show-SelfXCopilotDialog })
	}
If($Wiki.Available)
	{
		$Btn_Wiki.Visibility = 'Visible'
		$Btn_Wiki.Add_Click({ Open-SelfXUri $Wiki.Uri })
	}

#******************************************************************************
# Device status page: cached status of the service, full check, single check, Fix
#******************************************************************************
$Global:Health_Items = @()
$Global:Health_CollectedAt = $null
$Global:Health_State = ''
$Global:Health_Interval = 0
$Global:Health_Busy = $False
$Global:Health_Message = ''
$Global:Health_Unavailable = $False
$Global:Health_PendingCheck = $null
$Global:Health_AutoFull = $False
# B54 review: after a single check the service refuses a new HEALTH of the same user for a short pause (HealthCooldownSeconds = 3 in
# SelfXService.cs: BUSY with R05 and a security event 4002). A full check that follows a single check waits this long plus a reserve.
$Global:SelfX_HealthRetryDelayMs = 4000
$Global:Health_FullPending = $False
# F10: a check (Full, Single) waits for its turn at the service; the shared table tells the window that it waits (status page, guided run).
$Global:Health_WaitState = [hashtable]::Synchronized(@{})
$Global:Health_WaitShown = $False

# Runs Get-SelfXStatusData (SystemInfo.ps1) in a background runspace: Cached, Full or Single.
Function Start-SelfXHealthJob
	{
		param([ValidateSet('Cached', 'Full', 'Single')][string]$Mode, [string]$Id = '', [string]$Name = '')
		# Terminal server without the device status for this user: no request to the service (it would refuse it).
		If(-not $Global:SelfX_View.Health) { return $False }
		If($Global:Health_Busy) { return $False }
		# A full check waits for the pause of the service (Health_Full_Timer): no other request starts meanwhile.
		If($Global:Health_FullPending) { return $False }
		$Global:Health_Busy = $True
		$Global:Health_Job = $Mode
		$Global:Health_PS = [PowerShell]::Create()
		[void]$Global:Health_PS.AddScript($Global:SysInfo_Script).AddStatement().AddCommand('Get-SelfXStatusData').AddParameter('Mode', $Mode).AddParameter('Id', $Id).AddParameter('Name', $Name).AddParameter('Text', $Global:SysInfo_Texts).AddParameter('SwitchedOff', [string[]]$Global:SelfX_HealthSwitchedOff)
		# F10: a check asks again while the service answers BUSY (its turn comes after the action or check that runs); the cached status
		# (STATUS) takes no turn.
		$Global:Health_WaitState = [hashtable]::Synchronized(@{})
		$Global:Health_WaitShown = $False
		If($Mode -ne 'Cached') { [void]$Global:Health_PS.AddParameter('WaitForTurn', $True).AddParameter('WaitState', $Global:Health_WaitState) }
		$Global:Health_Handle = $Global:Health_PS.BeginInvoke()
		$Health_Timer.Start()
		Update-SelfXStatusView
		return $True
	}

# A check runs (all or one status). Reading the cached status every minute takes only a moment and blocks nothing:
# the service answers STATUS without a lock, so a repair can start meanwhile.
# A full check that waits for the pause of the service counts as running (buttons locked, spinner shown).
Function Test-SelfXCheckRunning { return [bool](($Global:Health_Busy -and ($Global:Health_Job -ne 'Cached')) -or $Global:Health_FullPending) }

# Re-checks a single health status (card button and after a remediation). Unknown ids trigger a full check.
Function Start-SysInfoHealthCheck
	{
		param([string]$Id, [string]$Name)
		If($Global:Health_Busy -or $Global:Health_FullPending) { $Global:Health_PendingCheck = @{ Id = $Id; Name = $Name }; return }
		If($Id -notin @('IME','Defender','Compliance','Applications','Disk','BitLocker','PendingReboot','Updates','Service','Custom')) { [void](Start-SelfXHealthJob -Mode Full); return }
		[void](Start-SelfXHealthJob -Mode Single -Id $Id -Name $Name)
	}

# What follows a single check (pure, tested in Test-HealthStatus.ps1): 'Merge' when a row of the check came back (also Unknown when the
# service was not reachable), 'FullLater' when only the placeholder Collection or nothing came back (the check is no longer configured,
# for example switched off in Health_Config.xml since the last full check, or the collection failed).
Function Get-SelfXSingleCheckFollowUp
	{
		param([object[]]$Items)
		If(@(@($Items) | Where-Object { $_ -and "$($_.Status)" -and "$($_.HealthId)" -ne 'Collection' }).Count) { return 'Merge' }
		return 'FullLater'
	}

# Replaces the row(s) of one health check in place; all other rows stay unchanged.
Function Merge-SysInfoHealthItems
	{
		param([object[]]$Items, [string]$Id, [string]$Name, [object[]]$Results)
		$Results = @($Results | Where-Object { $_ -and "$($_.Status)" })
		If(-not $Results.Count) { return $Items }
		$Merged = New-Object System.Collections.Generic.List[object]
		$Inserted = $False
		foreach($Item in $Items)
			{
				If("$($Item.HealthId)" -eq $Id -and "$($Item.HealthName)" -eq $Name)
					{
						If(-not $Inserted) { foreach($Result in $Results) { $Merged.Add($Result) }; $Inserted = $True }
					}
				Else { $Merged.Add($Item) }
			}
		If(-not $Inserted) { foreach($Result in $Results) { $Merged.Add($Result) } }
		return $Merged.ToArray()
	}

# One full check after the pause of the service per user (B54 review). No second automatic try: when the service still answers BUSY
# (for example an action runs), the window shows the failed check as for any other check. F10: the check itself waits for its turn
# (-WaitForTurn, Start-SelfXHealthJob); BUSY comes only after the longest wait.
$Health_Full_Timer = New-Object System.Windows.Threading.DispatcherTimer
$Health_Full_Timer.Interval = [TimeSpan]::FromMilliseconds($Global:SelfX_HealthRetryDelayMs)
$Health_Full_Timer.Add_Tick({
	$Health_Full_Timer.Stop()
	If(-not $Global:Health_FullPending) { return }
	$Global:Health_FullPending = $False
	If(-not (Start-SelfXHealthJob -Mode Full))
		{
			# Not started (no device status for this user): the flows that wait for a check show their result, a queued check runs.
			Update-SelfXStatusView
			If($Global:Health_PendingCheck) { $Next = $Global:Health_PendingCheck; $Global:Health_PendingCheck = $null; Start-SysInfoHealthCheck -Id $Next.Id -Name $Next.Name }
			Else { Complete-SelfXFlowChecks }
		}
})

$Health_Timer = New-Object System.Windows.Threading.DispatcherTimer
$Health_Timer.Interval = [TimeSpan]::FromMilliseconds(300)
$Health_Timer.Add_Tick({
	If(-not $Global:Health_Handle.IsCompleted)
		{
			# F10: the status page is drawn again when the check starts or stops waiting for its turn at the service.
			$Waiting = [bool](Test-SelfXServiceTurnWaiting -WaitState $Global:Health_WaitState)
			If($Waiting -ne [bool]$Global:Health_WaitShown)
				{
					$Global:Health_WaitShown = $Waiting
					Update-SelfXStatusView
				}
			return
		}
	$Health_Timer.Stop()
	$Global:Health_WaitShown = $False
	Try { $Data = @($Global:Health_PS.EndInvoke($Global:Health_Handle)) | Select-Object -Last 1 }
	Catch { $Data = [pscustomobject]@{ Mode = $Global:Health_Job; Ok = $False; Message = (ConvertTo-SelfXStatusMessage $_.Exception.Message); Items = @() } }
	$Global:Health_PS.Dispose()
	$Global:Health_Busy = $False
	$Start_Full = $False
	$Start_FullLater = $False
	# Checks started by the user are logged with their result (not the cached status read every minute).
	If("$($Data.Mode)" -ne 'Cached')
		{
			If(-not $Data.Ok) { Write-SelfXLog "Status check ($($Data.Mode) $($Data.Id)) failed: $($Data.Message)" Warning }
			Else { foreach($Item in @($Data.Items)) { Write-SelfXLog "Status $($Item.Property): $($Item.Status) - $($Item.Detail)" } }
		}
	# The banner no longer shows the error text: a failed read of the cached status (every minute) is logged once per text.
	ElseIf(-not $Data.Ok -and "$($Data.Message)" -ne "$Global:Health_LoggedMessage")
		{
			Write-SelfXLog "Status check (Cached) failed: $($Data.Message)" Warning
			$Global:Health_LoggedMessage = "$($Data.Message)"
		}
	If(-not $Data.Ok)
		{
			$Global:Health_Unavailable = $True
			$Global:Health_Message = "$($Data.Message)"
			# The status could not be read: is the service still there? (locks the actions with the shield before one fails)
			Update-SelfXServiceStatus
		}
	Else
		{
			$Global:Health_Unavailable = $False
			$Global:Health_LoggedMessage = ''
			Switch($Data.Mode)
				{
					'Cached' {
						$Global:Health_State = "$($Data.State)"
						$Global:Health_Interval = [int]$Data.IntervalMinutes
						If(@($Data.Items).Count)
							{
								$Global:Health_Items = @($Data.Items)
								$Global:Health_CollectedAt = $Data.CollectedAt
							}
						ElseIf(-not $Global:Health_AutoFull)
							{
								# No background result yet (for example right after the start of the service): check now once.
								$Global:Health_AutoFull = $True
								$Start_Full = $True
							}
					}
					'Full' {
						$Global:Health_Items = @($Data.Items)
						$Global:Health_CollectedAt = $Data.CollectedAt
					}
					'Single' {
						If((Get-SelfXSingleCheckFollowUp -Items @($Data.Items)) -eq 'Merge')
							{ $Global:Health_Items = @(Merge-SysInfoHealthItems -Items $Global:Health_Items -Id $Data.Id -Name $Data.Name -Results @($Data.Items)) }
						Else
							{
								# Only the placeholder "Collection" came back (HealthStatus.ps1: the check is no longer configured, for example
								# switched off in Health_Config.xml since the last full check, B54, or the collection failed). A full check replaces
								# all rows, so neither the old row of this check nor the placeholder stays in its place. It starts after the pause
								# of the service per user (Health_Full_Timer); started now it would get BUSY.
								Write-SelfXLog "Status check (Single $($Data.Id)) returned no row of this check; a full check follows in $($Global:SelfX_HealthRetryDelayMs) ms."
								$Start_FullLater = $True
								$Global:Health_FullPending = $True
							}
					}
				}
		}
	Update-SelfXStatusView
	# A check started by a repair (or the user) has ended: a guided run waiting for it shows its result. A check that is still queued
	# (Health_PendingCheck) is waited for.
	# A full check that still follows (Start_FullLater) is waited for as well.
	If(("$($Data.Mode)" -ne 'Cached') -and -not $Global:Health_PendingCheck -and -not $Start_FullLater) { Complete-SelfXFlowChecks }
	If($Start_Full) { [void](Start-SelfXHealthJob -Mode Full) }
	ElseIf($Start_FullLater) { $Health_Full_Timer.Start() }
	ElseIf($Global:Health_PendingCheck)
		{
			$Next = $Global:Health_PendingCheck
			$Global:Health_PendingCheck = $null
			Start-SysInfoHealthCheck -Id $Next.Id -Name $Next.Name
		}
})

# Formats a time in the time zone of the user: only the time for today, else date and time (regional format of Windows). WithDate: always
# date and time, for texts whose words fit only a date ("Información del {0}", "fino al {0}").
Function Format-SelfXTime
	{
		param([datetime]$Time, [switch]$WithDate)
		$Time = ConvertTo-SelfXUserTime $Time
		If(-not $WithDate -and ($Time.Date -eq [datetime]::Now.Date)) { return $Time.ToString('t') }
		return $Time.ToString('g')
	}

# "Fix all problems": visible while at least one error or warning has a configured repair.
$Global:Health_FixAll_Cards = @()
# The cards of the device status as drawn last (for "Fix all problems") and the open inline confirmation of it (Model and Keys of the
# repairs it names); $null while none is open.
$Global:Health_StatusCards = @()
$Global:SelfX_FixAllConfirm = $null
$Global:FixAll_Active = $False
$Global:FixAll_Queue = New-Object System.Collections.Queue
Function Update-SelfXFixAllButton
	{
		$Btn_FixAll.Visibility = $(If(@($Global:Health_FixAll_Cards).Count -or $Global:FixAll_Active) { 'Visible' } Else { 'Collapsed' })
		$Btn_FixAll.IsEnabled = -not ((Test-SelfXCheckRunning) -or $Global:SvcAction_Running -or $Global:FixAll_Active -or $Global:FreeSpace_Active -or $Global:SelfX_FixAllConfirm)
	}

# How far the device status can be trusted (pure function; all times UTC).
# Down    = the service does not answer: Unavailable (the last read failed) and not ServiceUp (the last PING failed). Whatever rows
#           are left from earlier are not a state any more. ServiceUp that is not a Boolean $True (unknown, $null) counts as not
#           reachable (fail closed); an omitted ServiceUp counts as reachable.
#           A check that failed while the service answers (BUSY, ERROR, TIMEOUT, a too long answer) is not Down.
# Stale   = the service answers but the data is older than three intervals of the background check (at least 30 minutes; 60 minutes
#           when the background check is paused or has no interval): the state is shown only with its time.
# Current = everything else, also data without a readable time (the rows always come with a time).
Function Get-SelfXStatusFreshness
	{
		param([bool]$Unavailable, [AllowNull()][object]$ServiceUp = $True, [AllowNull()][object]$CollectedAt = $null, [int]$IntervalMinutes = 0, [string]$State = '', [datetime]$Now = [datetime]::UtcNow)
		If($Unavailable -and -not (($ServiceUp -is [bool]) -and $ServiceUp)) { return 'Down' }
		If($CollectedAt -isnot [datetime]) { return 'Current' }
		$Time = $CollectedAt
		If($Time.Kind -eq [System.DateTimeKind]::Local) { $Time = $Time.ToUniversalTime() }
		$Limit = 60
		If($State -ceq 'Active' -and $IntervalMinutes -gt 0) { $Limit = [Math]::Max(3 * $IntervalMinutes, 30) }
		If(($Now - $Time).TotalMinutes -gt $Limit) { return 'Stale' }
		return 'Current'
	}

# Counter at the device status in the navigation (pure function): errors and warnings of the rows. No counter while the service does
# not answer (Freshness Down); Stale is counted but marked, the tooltip then names the time of the data.
Function Get-SelfXStatusBadge
	{
		param([object[]]$Cards, [string]$Freshness = 'Current')
		$Cards = @($Cards | Where-Object { $null -ne $_ })
		If($Freshness -ceq 'Down') { $Cards = @() }
		$Errors = @($Cards | Where-Object { "$($_.Status)" -ceq 'Error' }).Count
		$Warnings = @($Cards | Where-Object { "$($_.Status)" -ceq 'Pending' }).Count
		$Issues = $Errors + $Warnings
		return [pscustomobject]@{ Errors = $Errors; Warnings = $Warnings; Issues = $Issues; Visible = [bool]$Issues; Stale = [bool]($Issues -and $Freshness -ceq 'Stale') }
	}

# Title of the banner on the device status page: old rows (Freshness Down or Stale) never come without their time, the same
# "As of <time>: ..." as the status head. Current data and data without a readable time keep the plain title (pure function).
Function Get-SelfXStatusBannerTitle
	{
		param([string]$Title, [string]$Freshness, [string]$Time = '')
		If((($Freshness -ceq 'Down') -or ($Freshness -ceq 'Stale')) -and $Time) { return [string](Get-SelfXString 'StatusHead_AsOf' $Time $Title) }
		return $Title
	}

# Status head of the start page: one sentence about the device and at most one recommendation ("Have a look now" opens the device
# status). Data only from the status cards of the cache (STATUS, the same as the device status page): no request of its own to the
# service. Without a device status (terminal server, Show_Status_Page False) a neutral sentence without a symbol and without a color.
# Returns the kind, the text, the symbol (0 = none), the resource keys of area and symbol and whether the recommendation is shown.
# ServiceDown (the service does not answer, Get-SelfXStatusFreshness = Down): only "I cannot get the device status right now", whatever
# old rows exist. Unavailable (a check failed, the service answers) behaves as before: with old rows the sentence about them ("... that
# you should look at", never "that I can fix"), without rows "I cannot read the state". AsOf (the time of old data, empty for current
# data) goes in front of the sentence about the rows.
Function Get-SelfXStatusHead
	{
		param([bool]$Shown, [bool]$Unavailable, [object[]]$Cards, [string]$AsOf = '', [bool]$ServiceDown = $False)
		$Cards = @($Cards | Where-Object { $null -ne $_ })
		$WithTime = { param([string]$Sentence) If($AsOf) { return [string](Get-SelfXString 'StatusHead_AsOf' $AsOf $Sentence) }; return $Sentence }
		If(-not $Shown) { return [pscustomobject]@{ Kind = 'Neutral'; Text = [string](Get-SelfXString 'StatusHead_Neutral'); Glyph = 0; Background = 'SurfaceAlt'; Foreground = 'TextPrimary'; Action = $False } }
		If($ServiceDown) { return [pscustomobject]@{ Kind = 'ServiceDown'; Text = [string](Get-SelfXString 'StatusHead_ServiceDown'); Glyph = 0xE9CE; Background = 'NeutralBg'; Foreground = 'NeutralFg'; Action = $False } }
		If(-not $Cards.Count)
			{
				If($Unavailable) { return [pscustomobject]@{ Kind = 'Unavailable'; Text = [string](Get-SelfXString 'StatusHead_Unavailable'); Glyph = 0xE9CE; Background = 'NeutralBg'; Foreground = 'NeutralFg'; Action = $False } }
				return [pscustomobject]@{ Kind = 'Checking'; Text = [string](Get-SelfXString 'StatusHead_Checking'); Glyph = 0xE916; Background = 'InfoBg'; Foreground = 'AccentText'; Action = $False }
			}
		$Issues = @($Cards | Where-Object { "$($_.Status)" -cin @('Error', 'Pending') })
		$Errors = @($Issues | Where-Object { "$($_.Status)" -ceq 'Error' }).Count
		$Number = $(If($Issues.Count -eq 1) { 'One' } Else { 'Many' })
		If($Errors)
			{
				# "... that I can fix" only when every problem has a repair that SelfX can start now (not blocked, not only a page of the
				# Settings app) and the check did not fail; otherwise "... that you should look at".
				$Fixable = @($Issues | Where-Object { $_.HasFix -and -not $_.HasBlock -and -not $_.IsSettings }).Count
				$Key = $(If(($Fixable -eq $Issues.Count) -and -not $Unavailable) { "StatusHead_Fix_$Number" } Else { "StatusHead_Look_$Number" })
				return [pscustomobject]@{ Kind = 'Error'; Text = (& $WithTime ([string](Get-SelfXString $Key $Issues.Count))); Glyph = 0xEA39; Background = 'ErrBg'; Foreground = 'ErrFg'; Action = $True }
			}
		If($Issues.Count) { return [pscustomobject]@{ Kind = 'Warning'; Text = (& $WithTime ([string](Get-SelfXString "StatusHead_Soon_$Number" $Issues.Count))); Glyph = 0xE7BA; Background = 'WarnBg'; Foreground = 'WarnFg'; Action = $True } }
		# No problem: "fine" only when every row is OK. Every row unknown (or another status): the state cannot be read; some rows
		# unknown: "works, I could not check {0} items". Neutral, no recommendation.
		$Unknown = @($Cards | Where-Object { "$($_.Status)" -cne 'OK' }).Count
		If($Unknown -eq $Cards.Count) { return [pscustomobject]@{ Kind = 'Unknown'; Text = (& $WithTime ([string](Get-SelfXString 'StatusHead_Unavailable'))); Glyph = 0xE9CE; Background = 'NeutralBg'; Foreground = 'NeutralFg'; Action = $False } }
		If($Unknown) { return [pscustomobject]@{ Kind = 'Partial'; Text = (& $WithTime ([string](Get-SelfXString $(If($Unknown -eq 1) { 'StatusHead_Partial_One' } Else { 'StatusHead_Partial_Many' }) $Unknown))); Glyph = 0xE9CE; Background = 'NeutralBg'; Foreground = 'NeutralFg'; Action = $False } }
		return [pscustomobject]@{ Kind = 'OK'; Text = (& $WithTime ([string](Get-SelfXString 'StatusHead_OK'))); Glyph = 0xE73E; Background = 'OkBg'; Foreground = 'OkFg'; Action = $False }
	}

Function Update-SelfXStatusHead
	{
		param([object[]]$Cards, [string]$AsOf = '', [bool]$ServiceDown = $False)
		$Head = Get-SelfXStatusHead -Shown ($Nav_Status.Visibility -eq 'Visible') -Unavailable ([bool]$Global:Health_Unavailable) -ServiceDown $ServiceDown -Cards $Cards -AsOf $AsOf
		$StatusHead.SetResourceReference([System.Windows.Controls.Border]::BackgroundProperty, $Head.Background)
		If($Head.Glyph)
			{
				$StatusHead_Glyph.Text = [string][char]$Head.Glyph
				$StatusHead_Glyph.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, $Head.Foreground)
				$StatusHead_Glyph.Visibility = 'Visible'
			}
		Else { $StatusHead_Glyph.Visibility = 'Collapsed' }
		# Only a new sentence is set: the live region announces a change, not every refresh of the cache.
		If($StatusHead_Text.Text -cne $Head.Text) { $StatusHead_Text.Text = $Head.Text }
		$StatusHead_Action.Visibility = $(If($Head.Action) { 'Visible' } Else { 'Collapsed' })
		Update-SelfXStatusHeadLayout
	}
$StatusHead_Action.Add_Click({ Show-SelfXPage 'Status' })

# Place of the recommendation: right of the sentence, or below it when the button would take more than half of the width of the
# status head (large text size, narrow window, a long text in the language). Returns 'Side' or 'Below'.
Function Get-SelfXStatusHeadLayout
	{
		param([double]$Width, [double]$ButtonWidth)
		If(($Width -le 0) -or ($ButtonWidth -le 0)) { return 'Side' }
		If(($ButtonWidth + 12) -gt ($Width / 2)) { return 'Below' }
		return 'Side'
	}
Function Update-SelfXStatusHeadLayout
	{
		$StatusHead_Action.Measure([System.Windows.Size]::new([double]::PositiveInfinity, [double]::PositiveInfinity))
		$Below = (Get-SelfXStatusHeadLayout -Width $StatusHead_Grid.ActualWidth -ButtonWidth $StatusHead_Action.DesiredSize.Width) -eq 'Below'
		[System.Windows.Controls.Grid]::SetRow($StatusHead_Action, $(If($Below) { 1 } Else { 0 }))
		[System.Windows.Controls.Grid]::SetColumn($StatusHead_Action, $(If($Below) { 0 } Else { 1 }))
		$StatusHead_Action.Margin = $(If($Below) { [System.Windows.Thickness]::new(0, 10, 0, 0) } Else { [System.Windows.Thickness]::new(12, 0, 0, 0) })
	}
$StatusHead_Grid.Add_SizeChanged({ Update-SelfXStatusHeadLayout })

# "Fix all problems" in the banner of the device status: right of the text, or below it with the same rule as the status head (large
# text size, narrow window): otherwise the text of the banner keeps only a few pixels and the page has no room left for the cards.
# The place depends only on the width of the banner and the size the button wants, not on the place itself, so it cannot flip.
Function Update-SelfXBannerLayout
	{
		$Btn_FixAll.Measure([System.Windows.Size]::new([double]::PositiveInfinity, [double]::PositiveInfinity))
		$Width = $Status_Banner.ActualWidth - $Status_Banner.Padding.Left - $Status_Banner.Padding.Right
		$Below = (Get-SelfXStatusHeadLayout -Width $Width -ButtonWidth $Btn_FixAll.DesiredSize.Width) -eq 'Below'
		[System.Windows.Controls.DockPanel]::SetDock($Btn_FixAll, $(If($Below) { [System.Windows.Controls.Dock]::Bottom } Else { [System.Windows.Controls.Dock]::Right }))
		$Btn_FixAll.HorizontalAlignment = $(If($Below) { 'Left' } Else { 'Stretch' })
		$Btn_FixAll.Margin = $(If($Below) { [System.Windows.Thickness]::new(0, 12, 0, 0) } Else { [System.Windows.Thickness]::new(12, 0, 0, 0) })
	}
$Status_Banner.Add_SizeChanged({ Update-SelfXBannerLayout })
$Btn_FixAll.Add_SizeChanged({ Update-SelfXBannerLayout })

# True when the device status (Health_Items) has the card of a flow key ("H:<HealthId>|<HealthName>").
Function Test-SelfXCardKeyPresent
	{
		param([string]$Key, [object[]]$Items)
		foreach($Item in @($Items)) { If($Item -and ("H:$($Item.HealthId)|$($Item.HealthName)" -ceq $Key)) { return $True } }
		return $False
	}

# A confirmation of a card that the device status does not show any more (the row went away) is closed: otherwise every start button would
# stay locked without a visible reason. Returns $True when it closed one.
Function Close-SelfXStaleConfirm
	{
		param([object[]]$Items)
		$Key = "$($Global:SelfX_ConfirmKey)"
		If(-not $Key.StartsWith('H:') -or (Test-SelfXCardKeyPresent -Key $Key -Items $Items)) { return $False }
		Write-SelfXLog 'The card of the open confirmation is not shown any more; the confirmation is closed.'
		Close-SelfXConfirm -Reason Lose -NoView
		return $True
	}

Function Update-SelfXStatusView
	{
		$Order = @{ Error = 0; Pending = 1; Unknown = 2; OK = 3 }
		$Stale_Confirm = Close-SelfXStaleConfirm -Items @($Global:Health_Items)
		$Index = 0
		$Cards = @($Global:Health_Items | ForEach-Object {
			# Terminal server: a repair that is not classified Show has no button (and its part of the user is not offered).
			# R4-R: neither has a repair whose script or part of the user the policy blocks (the service would refuse it with R35).
			$Offered = (Test-SelfXRemediationOffered -Mode "$($Global:SelfX_Environment.Mode)" -Script "$($_.Remediation)" -Classification $Global:SelfX_RemediationClassification) -and
				-not (Test-SelfXPolicyRepairBlocked -BlockedScripts $Global:SelfX_PolicyBlockedScripts -Script "$($_.Remediation)" -UserScript "$($_.UserRemediation)")
			$Remediation = $(If($Offered) { "$($_.Remediation)" } Else { '' })
			$UserRemediation = $(If($Offered) { "$($_.UserRemediation)" } Else { '' })
			# Repair that only opens a page of the Settings app: only a page of the fixed list (Get-SelfXSettingsUri), same terminal server rule.
			$Settings_Uri = Get-SelfXSettingsUri "$($_.SettingsPage)"
			$SettingsPage = $(If($Settings_Uri -and (Test-SelfXRemediationOffered -Mode "$($Global:SelfX_Environment.Mode)" -Script $Settings_Uri -Classification $Global:SelfX_RemediationClassification)) { "$($_.SettingsPage)" } Else { '' })
			$Glyph = $Global:SelfX_HealthGlyphs["$($_.HealthId)"]
			If(-not $Glyph) { $Glyph = 0xE9D9 }
			$Fix_Text = Get-SelfXString 'Health_Fix'
			$Fix_Glyph = 0xE90F
			If("$($_.Remediation)" -and ("$($_.Remediation)" -eq $Global:SelfX_RestartScript)) { $Fix_Text = Get-SelfXString 'Health_Restart_Button'; $Fix_Glyph = 0xE777 }
			ElseIf("$($_.Remediation)" -and ("$($_.Remediation)" -eq $Global:SelfX_AppsScript)) { $Fix_Text = Get-SelfXString 'Health_Apps_Button'; $Fix_Glyph = 0xE896 }
			ElseIf("$($_.Remediation)" -and ("$($_.Remediation)" -eq $Global:SelfX_FreeSpaceScript)) { $Fix_Text = Get-SelfXString 'Health_FreeSpace_Button'; $Fix_Glyph = 0xE74D }
			ElseIf("$($_.Remediation)" -and ("$($_.Remediation)" -eq $Global:SelfX_SearchIndexScript)) { $Fix_Text = Get-SelfXString 'Health_SearchIndex_Button'; $Fix_Glyph = 0xE721 }
			# B23: the row of the company rules offers only the signature update (when a cause of its area was reported): "Update virus signatures".
			ElseIf("$($_.Remediation)" -and ("$($_.HealthId)" -ceq 'Compliance') -and ("$($_.Remediation)" -ieq $Global:SelfX_SignatureScript)) { $Fix_Text = Get-SelfXString 'Health_Signatures_Button'; $Fix_Glyph = 0xE896 }
			# Opens a page of the Settings app: symbol "opens outside" (E8A7) and the second line "opens the Settings" (FixHint).
			ElseIf($SettingsPage) { $Fix_Text = Get-SelfXString 'Health_Updates_Button'; $Fix_Glyph = 0xE8A7 }
			# The repair of this card runs right now (Fix button with rotating icon and "Running ..."), also its part of the user.
			$Fix_Running = [bool](($Global:SvcAction_Running -and "$($_.Remediation)" -and ("$($_.Remediation)" -eq $Global:SvcAction_Script)) -or
				($Global:FreeSpace_Active -and "$($_.Remediation)" -and ("$($_.Remediation)" -eq "$($Global:FreeSpace_Card.Remediation)")))
			If($Fix_Running) { $Fix_Text = Get-SelfXString 'Action_Running_Label' }
			# FixBlocked (HealthStatus.ps1): the repair is assigned but not possible at the moment. The button stays visible, is
			# disabled and the reason is shown below the text (fixed list; any other value counts as Unavailable).
			$Blocked = ''
			$Blocked_Text = ''
			If($Remediation -and "$($_.FixBlocked)")
				{
					$Blocked = "$($_.FixBlocked)"
					If($Blocked -cnotin @('IndexBusy', 'OnBattery', 'Cooldown', 'LowDisk', 'Unavailable')) { $Blocked = 'Unavailable' }
					$Blocked_Until = ''
					If($Blocked -ceq 'Cooldown' -and "$($_.FixBlockedUntil)" -cmatch '^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ$')
						{
							$Blocked_Until = Format-SelfXTime -WithDate ([datetime]::ParseExact("$($_.FixBlockedUntil)", "yyyy-MM-dd'T'HH:mm:ss'Z'", [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]'AssumeUniversal,AdjustToUniversal'))
						}
					$Blocked_Text = Get-SelfXString "Health_FixBlocked_$Blocked" $Blocked_Until
					# Shown next to a lock: "Not possible right now: <reason>".
					$Blocked_Text = Get-SelfXString 'Health_FixBlocked_Line' $Blocked_Text
				}
			ElseIf($Remediation -and -not $Global:SelfX_ServiceUp)
				{
					# The repair runs through the service, which does not answer: locked with the reason, like a blocked repair.
					$Blocked = 'Service'
					$Blocked_Text = Get-SelfXString 'Health_FixBlocked_Line' (Get-SelfXString 'Service_Short_Unavailable')
				}
			$Card_Key = "H:$($_.HealthId)|$($_.HealthName)"
			$Card_Detail = Get-SelfXStatusCardDetail $_
			# B23: what to do about the causes that the repair does not fix (row Compliance), under the text of the card; read by screen readers with it.
			$Card_Advice = "$($_.Advice)"
			If($Card_Advice) { $Card_Detail = $Card_Detail + "`n" + $Card_Advice }
			$Card_Automation = Get-SelfXCardAutomationNames -Property "$($_.Property)" -Status "$($_.Status)" -Detail $Card_Detail -FixText $Fix_Text
			$Card_Flow = $Global:SelfX_Flows[$Card_Key]
			$Flow_Busy = [bool]($Card_Flow -and ("$($Card_Flow.State.Phase)" -cin @('Running', 'Checking')))
			[pscustomobject]@{
				Property = $_.Property; Detail = $Card_Detail; Status = "$($_.Status)"
				# Title of the card as shown (B61); Property stays the plain text for names, logs and the repair.
				Title = [string](Get-SelfXDisplayTitle -Text "$($_.Property)" -FlowDirection "$($SelfX_UI_Language.FlowDirection)")
				ItemName = $Card_Automation.ItemName; ItemHelp = $Card_Automation.ItemHelp; FixName = $Card_Automation.FixName; CheckName = $Card_Automation.CheckName
				Remediation = $Remediation; UserRemediation = $UserRemediation; SettingsPage = $SettingsPage; HasFix = [bool]($Remediation -or $SettingsPage); HealthId = "$($_.HealthId)"; HealthName = "$($_.HealthName)"
				# Card "Company apps": failed apps and apps with a stalled download, for the retry of one app.
				Apps = @($(If("$($_.HealthId)" -eq 'Applications' -and $_.PSObject.Properties['Apps']) { @($_.Apps) }))
				FixText = $Fix_Text; FixGlyph = [string][char]$Fix_Glyph; Running = $Fix_Running
				# Locked while it is blocked, while a confirmation is open (here or in another row) and while its own run is not finished.
				FixBlocked = $Blocked; FixBlockedText = $Blocked_Text; HasBlock = [bool]$Blocked; FixEnabled = (-not $Blocked) -and (-not ($Global:SelfX_ConfirmKey -or $Global:SelfX_FixAllConfirm) -or [bool]$SettingsPage) -and -not $Flow_Busy
				# Reason of a locked button for the tooltip and screen readers: blocked, or a question that is open in a row.
				IsSettings = [bool]$SettingsPage; FixHelp = $(If($Blocked) { $Blocked_Text } ElseIf($SettingsPage) { [string](Get-SelfXString 'Health_Settings_Hint') } ElseIf(($Global:SelfX_ConfirmKey -or $Global:SelfX_FixAllConfirm) -and -not $Flow_Busy) { [string](Get-SelfXString 'Flow_Locked_Hint') } Else { '' })
				FixLocked = [bool]((-not $Blocked) -and ($Global:SelfX_ConfirmKey -or $Global:SelfX_FixAllConfirm) -and -not $SettingsPage -and -not $Flow_Busy)
				Glyph = [string][char]$Glyph; Rank = $Order["$($_.Status)"]; Index = $Index++
			}
		} | Sort-Object Rank, Index)
		foreach($Card in $Cards) { Set-SelfXRowFlowView -Row $Card -Flow $Global:SelfX_Flows[(Get-SelfXCardKey $Card)] }
		# The cards are built again (also every minute from the cache): the keyboard focus goes back to the same element of the same card.
		# Always new card objects (B41): WPF would give the old automation peer to the same object, and UI Automation would see no
		# confirmation, no phases and no buttons in the card (see Update-SelfXActionRows). Set here only.
		$Keep = Get-SelfXListFocus -List $StatusCards -Kind Card
		$StatusCards.ItemsSource = $Cards
		Restore-SelfXListFocus $Keep

		$Errors = @($Cards | Where-Object { $_.Status -eq 'Error' }).Count
		$Warnings = @($Cards | Where-Object { $_.Status -eq 'Pending' }).Count
		$Issues = $Errors + $Warnings

		# Counter in the navigation: number of problems and warnings of the rows. While the service does not answer the old rows are not a
		# state: no counter (B52). Data older than a few intervals is counted with its time in the tooltip and for screen readers.
		$Freshness = Get-SelfXStatusFreshness -Unavailable ([bool]$Global:Health_Unavailable) -ServiceUp ([bool]$Global:SelfX_ServiceUp) -CollectedAt $Global:Health_CollectedAt -IntervalMinutes $Global:Health_Interval -State $Global:Health_State
		$AsOf = $(If($Freshness -ceq 'Stale') { Format-SelfXTime $Global:Health_CollectedAt } Else { '' })
		# The banner of the page names the time of old rows as well, also when the service does not answer (the head has its own sentence then).
		$BannerTime = $(If((($Freshness -ceq 'Down') -or ($Freshness -ceq 'Stale')) -and ($Global:Health_CollectedAt -is [datetime])) { Format-SelfXTime $Global:Health_CollectedAt } Else { '' })
		$Badge = Get-SelfXStatusBadge -Cards $Cards -Freshness $Freshness
		# The counter changes the width the navigation needs (Get-SelfXNavNeededWidth): lay it out again when the counter appears, goes away or gets another
		# number of digits (not for each query), so the word next to it does not break.
		$BadgeDigitsBefore = $(If($NavBadge.Visibility -eq 'Visible') { "$($NavBadgeText.Text)".Length } Else { 0 })
		$NavBadge.Visibility = $(If($Badge.Visible) { 'Visible' } Else { 'Collapsed' })
		$NavBadgeText.Text = "$($Badge.Issues)"
		$BadgeDigitsNow = $(If($NavBadge.Visibility -eq 'Visible') { "$($NavBadgeText.Text)".Length } Else { 0 })
		If(($BadgeDigitsNow -ne $BadgeDigitsBefore) -and ($Form.ActualWidth -gt 0) -and (Get-Command Update-SelfXLayout -ErrorAction SilentlyContinue)) { Update-SelfXLayout }
		$NavBadge.SetResourceReference([System.Windows.Controls.Border]::BackgroundProperty, $(If($Badge.Errors) { 'ErrSolid' } Else { 'WarnSolid' }))
		$NavBadgeText.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, $(If($Badge.Errors) { 'ErrSolidFg' } Else { 'WarnSolidFg' }))
		# The badge is a number and a color only: screen readers hear the sentence of the status page with the page name.
		$Badge_Text = $(If($Badge.Visible) { [string](Get-SelfXString 'Status_Issues_Title' $Badge.Issues) } Else { '' })
		If($Badge.Stale) { $Badge_Text = [string](Get-SelfXString 'StatusHead_AsOf' $AsOf $Badge_Text) }
		[System.Windows.Automation.AutomationProperties]::SetHelpText($Nav_Status, $Badge_Text)
		$NavBadge.ToolTip = $(If($Badge.Visible) { $Badge_Text } Else { $null })

		$Status_Spinner.Visibility = $(If(Test-SelfXCheckRunning) { 'Visible' } Else { 'Collapsed' })
		$Btn_CheckAll.IsEnabled = -not (Test-SelfXCheckRunning)
		# Copilot Chat below the message when at least one card shows an error or a warning ("Fix soon").
		$Btn_StatusCopilot.Visibility = $(If(Test-SelfXCopilotOffer -Available $Copilot_Available -Entry 'Status' -Issues $Issues) { 'Visible' } Else { 'Collapsed' })
		# The confirmation of a card that went away was closed: the start buttons of the list are free again.
		If($Stale_Confirm)
			{
				foreach($Action in @($Global:SelfX_AllActions)) { If($Action) { Set-SelfXRowFlowView -Row $Action -Flow $Global:SelfX_Flows[(Get-SelfXActionKey $Action)] } }
				Try { Update-SelfXActionRows -Keep }
				Catch { Write-SelfXLog "The list of solutions was not drawn again ($($_.Exception.GetType().Name))." Warning }
			}

		# One repair per script: several rows (for example two disks) can share the same repair.
		# The restart is never part of "Fix all problems": it would end all other repairs and the session. A repair with a part of
		# the user (UserScript, for example "Free up space") is not either: it has its own confirmation and can take long.
		$Seen = @{}
		# A repair that is blocked at the moment (FixBlocked) and the repair of the Windows search (HealthId SearchIndex: it empties the
		# search index and has its own confirmation) are not part of it either.
		# The list comes from one place (Get-SelfXFixAllConfirm, SelfXFlow.ps1), also for the confirmation.
		$Global:Health_StatusCards = $Cards
		$Global:Health_FixAll_Cards = @((Get-SelfXFixAllConfirm -Cards $Cards -Plain @{} -RestartScript $Global:SelfX_RestartScript -SearchIndexScript $Global:SelfX_SearchIndexScript -PrinterQueueScript $Global:SelfX_PrinterQueueScript).Cards)
		# An open question names the repairs of an older status: when the repairs changed, it is closed (nothing was started) and drawn again.
		If(Close-SelfXStaleFixAllConfirm -Keys @($Global:Health_FixAll_Cards | ForEach-Object { Get-SelfXCardKey $_ }))
			{
				Update-SelfXStatusView
				return
			}
		Update-SelfXFixAllButton

		If($Global:Health_CollectedAt)
			{
				$Sub = Get-SelfXString 'Status_LastChecked_Text' (Format-SelfXTime $Global:Health_CollectedAt)
				If($Global:Health_State -eq 'Active' -and $Global:Health_Interval) { $Sub += '  ·  ' + (Get-SelfXString 'Status_Background_Text' $Global:Health_Interval) }
				If($Global:Health_State -eq 'Battery') { $Sub += '  ·  ' + (Get-SelfXString 'Status_Background_Battery_Text') }
				$Status_Subtitle.Text = $Sub
			}
		Else { $Status_Subtitle.Text = Get-SelfXString 'Status_NotChecked_Text' }
		# F10: a check that waits for its turn at the service says so below the title.
		If($Global:Health_WaitShown) { $Status_Subtitle.Text = [string](Get-SelfXString 'Service_Waiting_Text') }

		$Banner = $null
		# The error text of the check is technical (an exception of .NET or of the client); it goes to the user log, the banner keeps the fixed text.
		If($Global:Health_Unavailable -and -not $Cards.Count) { $Banner = @('ErrBg', 'ErrFg', 0xEA39, $Service_Unavailable_Text, '') }
		ElseIf(-not $Cards.Count) { $Banner = @('InfoBg', 'AccentText', 0xE946, (Get-SelfXString 'Status_Checking_Text'), '') }
		ElseIf($Issues) { $Banner = @($(If($Errors) { 'ErrBg' } Else { 'WarnBg' }), $(If($Errors) { 'ErrFg' } Else { 'WarnFg' }), 0xE7BA, (Get-SelfXStatusBannerTitle -Title (Get-SelfXString 'Status_Issues_Title' $Issues) -Freshness $Freshness -Time $BannerTime), (Get-SelfXString 'Status_Issues_Text')) }
		Else { $Banner = @('OkBg', 'OkFg', 0xE930, (Get-SelfXStatusBannerTitle -Title (Get-SelfXString 'Status_AllOk_Title') -Freshness $Freshness -Time $BannerTime), (Get-SelfXString 'Status_AllOk_Text')) }
		$Status_Banner.SetResourceReference([System.Windows.Controls.Border]::BackgroundProperty, $Banner[0])
		$Status_BannerGlyph.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, $Banner[1])
		$Status_BannerGlyph.Text = [string][char]$Banner[2]
		$Status_BannerTitle.Text = $Banner[3]
		$Status_BannerText.Text = $Banner[4]
		$Status_BannerText.Visibility = $(If($Banner[4]) { 'Visible' } Else { 'Collapsed' })
		Update-SelfXStatusHead -Cards $Cards -AsOf $AsOf -ServiceDown ($Freshness -ceq 'Down')
	}

$StatusCards.AddHandler([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent, [System.Windows.RoutedEventHandler]{
	param($sender, $event)
	$Button = $event.OriginalSource
	If($Button -isnot [System.Windows.Controls.Button]) { return }
	$event.Handled = $True
	$Card = $Button.DataContext
	If(-not $Card) { return }
	# Buttons of the guided run (Yes, Cancel, ticket, Copilot, try again, close).
	If("$($Button.Tag)" -like 'Flow*') { [void](Invoke-SelfXFlowButton -Tag "$($Button.Tag)" -Key (Get-SelfXCardKey $Card)); return }
	If(("$($Button.Tag)" -eq 'Fix') -and $Card.SettingsPage)
		{
			# Only opens a page of the Settings app as the signed-in user; nothing runs through the service.
			Open-SelfXSettingsPage -Page "$($Card.SettingsPage)" -ActionName "$($Card.Property)"
			return
		}
	If("$($Button.Tag)" -eq 'Check')
		{
			If($Global:SvcAction_Running -or $Global:FreeSpace_Active -or (Test-SelfXCheckRunning)) { $msgbar.SetWarningAlert($Service_Busy_Text); return }
			# Only checks this status again; nothing is changed on the device.
			Start-SysInfoHealthCheck -Id "$($Card.HealthId)" -Name "$($Card.HealthName)"
			return
		}
	If("$($Button.Tag)" -ne 'Fix' -or -not $Card.Remediation) { return }
	If($Card.FixBlocked)
		{
			Write-SelfXLog "Fix '$($Card.Property)' is blocked ($($Card.FixBlocked)); nothing is started."
			return
		}
	If(($Card.Remediation -eq $Global:SelfX_AppsScript) -and @($Card.Apps).Count)
		{
			# Company apps: with several apps the user chooses one first (a choice, not the confirmation); only its ID goes to the
			# service, which checks it against its own reading. The confirmation follows in the card.
			$App = $(If(@($Card.Apps).Count -gt 1) { Select-SelfXRetryApp -Apps @($Card.Apps) } Else { @($Card.Apps)[0] })
			# The ID comes from the service: its format is checked before it goes into the log.
			If($App -and ("$($App.Id)" -cnotmatch '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'))
				{
					Write-SelfXLog "Fix '$($Card.Property)' ($($Card.Remediation)): the chosen app has no valid ID; nothing is started." Warning
					return
				}
			Write-SelfXLog "Fix '$($Card.Property)' ($($Card.Remediation)): $(If($App) { "retry of app $($App.Id) chosen" } Else { 'cancelled' })."
			If(-not $App) { return }
			Open-SelfXRepairFlow -Card $Card -App $App
			return
		}
	# Every other repair (also restart, search rebuild, "Free up space" with its part of the user): confirmation in the card.
	Open-SelfXRepairFlow -Card $Card
})
$Btn_CheckAll.Add_Click({ Start-SysInfoHealthCheck -Id '' -Name '' })

# Runs the next repair of "Fix all problems"; after the last one, everything is checked again.
Function Start-SelfXNextFixAll
	{
		If($Global:FixAll_Queue.Count -eq 0)
			{
				$Global:FixAll_Active = $False
				$Done = Get-SelfXString 'Status_FixAll_Done' $Global:FixAll_Success $Global:FixAll_Total
				$msgbar.Clear()
				If($Global:FixAll_Failed.Count)
					{
						$msgbar.SetWarningAlert($Done + ' ' + (Get-SelfXString 'Status_FixAll_Failed' ($Global:FixAll_Failed -join ', ')))
					}
				Else { $msgbar.SetSuccessAlert($Done) }
				Update-SelfXFixAllButton
				Start-SysInfoHealthCheck -Id '' -Name ''
				return
			}
		$Card = $Global:FixAll_Queue.Dequeue()
		$Global:FixAll_Current = "$($Card.Property)"
		$Number = $Global:FixAll_Total - $Global:FixAll_Queue.Count
		Try { Start-SelfXSystemAction -Script $Card.Remediation -ActionName ('{0} ({1}/{2})' -f $Card.Property, $Number, $Global:FixAll_Total) }
		Catch
			{
				# The repair could not be started: count it and all remaining repairs as failed and finish.
				$Global:SvcAction_Running = $False
				$Global:FixAll_Failed.Add($Global:FixAll_Current)
				while($Global:FixAll_Queue.Count) { $Global:FixAll_Failed.Add("$($Global:FixAll_Queue.Dequeue().Property)") }
				Start-SelfXNextFixAll
			}
	}

# "Fix all problems": the question opens under the banner (like the confirmation of every solution), not in a dialog. It names the repairs
# with what each does, the consequences only of repairs that have them, and the repairs that stay out with their reason. Nothing starts
# before "Yes"; Escape and "Cancel" close it. Open, cancel and start are in the user log.
Function Open-SelfXFixAllConfirm
	{
		If($Global:SvcAction_Running -or (Test-SelfXCheckRunning) -or $Global:FixAll_Active -or $Global:FreeSpace_Active)
			{
				$msgbar.SetWarningAlert($Service_Busy_Text)
				return
			}
		If($Global:SelfX_FixAllConfirm) { Set-SelfXFixAllFocus; return }
		$Plain = @{}
		foreach($Card in @($Global:Health_StatusCards))
			{
				$Group = Get-SelfXRepairTextGroup -HealthId "$($Card.HealthId)" -Remediation "$($Card.Remediation)"
				# A repair of the company without a text group: no claim about what it does and no consequence, only that it is the repair of the IT.
				If(-not $Group)
					{
						If($Card.Remediation) { $Plain[(Get-SelfXCardKey $Card)] = @{ What = [string](Get-SelfXString 'Flow_FixAll_What_Company') } }
						continue
					}
				$Texts = Get-SelfXFlowPlain $Group
				$Entry = @{}
				If($Texts['What']) { $Entry['What'] = $Texts['What'] }
				If($Texts.ContainsKey('Loses')) { $Entry['Loses'] = $Texts['Loses'] }
				$Plain[(Get-SelfXCardKey $Card)] = $Entry
			}
		$Model = Get-SelfXFixAllConfirm -Cards @($Global:Health_StatusCards) -Plain $Plain -RestartScript $Global:SelfX_RestartScript -SearchIndexScript $Global:SelfX_SearchIndexScript -PrinterQueueScript $Global:SelfX_PrinterQueueScript
		If(-not $Model.Open) { Write-SelfXLog "Fix all problems: no repair to confirm; nothing was opened."; return }
		If($Global:SelfX_ConfirmKey) { Close-SelfXConfirm -Reason Lose -NoView }
		$Global:SelfX_FixAllConfirm = [pscustomobject]@{ Model = $Model; Keys = (@($Model.Cards | ForEach-Object { Get-SelfXCardKey $_ }) -join ';') }
		$FixAll_Intro.Text = [string](Get-SelfXString $Model.IntroKey $Model.Count)
		$FixAll_Items.ItemsSource = @($Model.Repairs | ForEach-Object { [pscustomobject]@{ Name = $_.Name; What = $_.What } })
		$FixAll_Cons.ItemsSource = @($Model.Consequences | ForEach-Object { [pscustomobject]@{ Name = $_.Name; Text = $_.Text } })
		$FixAll_ConsPanel.Visibility = $(If($Model.HasConsequences) { 'Visible' } Else { 'Collapsed' })
		$FixAll_Blocked.ItemsSource = @($Model.Blocked | ForEach-Object { [pscustomobject]@{ Name = $_.Name; Reason = $_.Reason } })
		$FixAll_BlockedPanel.Visibility = $(If($Model.HasBlocked) { 'Visible' } Else { 'Collapsed' })
		$FixAll_Yes_Text.Text = [string](Get-SelfXString $Model.YesKey $Model.Count)
		$FixAllConfirm.Visibility = 'Visible'
		Write-SelfXLog "Confirmation of 'Fix all problems' opened ($($Model.Count) repair(s), $(@($Model.Blocked).Count) not possible right now)."
		# Every start button is locked while the question is open; the focus goes to the question (Enter never confirms by accident).
		Update-SelfXFlowView
		Set-SelfXFixAllFocus
	}

# Keyboard focus around the question of "Fix all problems", after the layout of the page. Target: Question (the question, whole block
# in view), Button (the button "Fix all problems"; when it is hidden or locked: the page title) or Title (the title of the device
# status: it is always in view, so the focus does not fall into a collapsed element after "Yes"). A target that is not drawn yet is tried
# again after the next render (Get-SelfXFlowFocusStep, as the rows of the guided run); then one log line without names. On another page
# there is nothing to focus (no retry, no line). The queued action reads its request from $Global:SelfX_FixAllFocus (as Set-SelfXFlowFocus).
Function Set-SelfXFixAllFocus
	{
		param([ValidateSet('Question', 'Button', 'Title')][string]$Target = 'Question', [int]$Attempt = 0)
		# The queued action does not see the variables of this function (it runs after it ended): the request is kept in a global one.
		$Global:SelfX_FixAllFocus = @{ Target = $Target; Attempt = $Attempt }
		$Priority = $(If($Attempt -gt 0) { [System.Windows.Threading.DispatcherPriority]::ContextIdle } Else { [System.Windows.Threading.DispatcherPriority]::Loaded })
		$Form.Dispatcher.BeginInvoke([Action]{
			Try
				{
					$Request = $Global:SelfX_FixAllFocus
					If(-not $Request) { return }
					$Want = [string]$Request.Target
					If(($Want -ceq 'Question') -and -not $Global:SelfX_FixAllConfirm) { return }
					If(($Want -ceq 'Button') -and -not ($Btn_FixAll.IsVisible -and $Btn_FixAll.IsEnabled)) { Set-SelfXFixAllFocus -Target Title; return }
					$Element = Switch($Want) { 'Question' { $FixAll_Question } 'Button' { $Btn_FixAll } Default { $Status_Title } }
					$Ready = [bool]($Element.IsVisible -and (($Want -cne 'Question') -or ($FixAllConfirm.ActualHeight -gt 0)))
					Switch(Get-SelfXFlowFocusStep -Attempt $Request.Attempt -Ready $Ready -Expected ([bool]$Page_Status.IsVisible))
						{
							'Retry' { Set-SelfXFixAllFocus -Target $Want -Attempt ($Request.Attempt + 1); return }
							'Fail' { Write-SelfXLog "Fix all problems: the focus was not set ($Want not visible) after $($Request.Attempt + 1) tries." Warning; return }
							'Skip' { return }
						}
					# The whole question comes into view (its top first when it is higher than the view), as the confirmation of a row (B33).
					If($Want -ceq 'Question') { Show-SelfXConfirmWhole -Flow ([pscustomobject]@{ Page = 'Status'; Name = 'Fix all problems' }) -Container $FixAllConfirm -Panel $FixAllConfirm }
					[void]$Element.Focus()
				}
			Catch { Write-SelfXLog "Fix all problems: the focus was not set ($($_.Exception.GetType().Name))." Warning }
		}, $Priority) | Out-Null
	}

# Closes the question without starting anything: Cancel (Escape, "Cancel": the focus goes back to the button "Fix all problems") or Lose
# (another page, another confirmation, the repairs changed). NoView: the caller draws the rows itself; Deferred: the caller is inside
# Update-SelfXStatusView (rows afterwards, focus back to the button when it was in the question). Returns $True when one was open.
Function Close-SelfXFixAllConfirm
	{
		param([ValidateSet('Cancel', 'Lose')][string]$Reason, [switch]$NoView, [switch]$Deferred)
		If(-not $Global:SelfX_FixAllConfirm) { return $False }
		$FocusInside = [bool]$FixAllConfirm.IsKeyboardFocusWithin
		$Global:SelfX_FixAllConfirm = $null
		$FixAllConfirm.Visibility = 'Collapsed'
		$FixAll_Items.ItemsSource = $null
		$FixAll_Cons.ItemsSource = $null
		$FixAll_Blocked.ItemsSource = $null
		Write-SelfXLog "Confirmation of 'Fix all problems' closed ($Reason); nothing was started."
		If($Deferred)
			{
				# Called inside Update-SelfXStatusView, which Update-SelfXFlowView calls itself: the rows are drawn afterwards (queue of the window,
				# Loaded), not inside, so there is no loop. The question is $null by then, so the check is False and nothing closes again.
				$Form.Dispatcher.BeginInvoke([Action]{ Update-SelfXFlowView }, [System.Windows.Threading.DispatcherPriority]::Loaded) | Out-Null
				If($FocusInside) { Set-SelfXFixAllFocus -Target Button }
			}
		ElseIf(-not $NoView)
			{
				Update-SelfXFlowView
				If($Reason -eq 'Cancel') { Set-SelfXFixAllFocus -Target Button }
			}
		return $True
	}

# The repairs of the device status changed while the question was open (a new check): the question named other repairs than the ones
# that would run, so it is closed. Returns $True when it was closed (the caller draws the status again).
Function Close-SelfXStaleFixAllConfirm
	{
		param([string[]]$Keys)
		If(-not $Global:SelfX_FixAllConfirm) { return $False }
		If((@($Keys) -join ';') -ceq $Global:SelfX_FixAllConfirm.Keys) { return $False }
		return (Close-SelfXFixAllConfirm -Reason Lose -Deferred)
	}

# "Yes, ...": the repairs of the question run one after another (Start-SelfXNextFixAll); afterwards everything is checked again.
Function Confirm-SelfXFixAll
	{
		If(-not $Global:SelfX_FixAllConfirm) { return }
		If($Global:SvcAction_Running -or (Test-SelfXCheckRunning) -or $Global:FixAll_Active -or $Global:FreeSpace_Active)
			{
				[void](Close-SelfXFixAllConfirm -Reason Lose)
				$msgbar.SetWarningAlert($Service_Busy_Text)
				return
			}
		$Cards = @($Global:SelfX_FixAllConfirm.Model.Cards)
		$Global:SelfX_FixAllConfirm = $null
		$FixAllConfirm.Visibility = 'Collapsed'
		$FixAll_Items.ItemsSource = $null
		$FixAll_Cons.ItemsSource = $null
		$FixAll_Blocked.ItemsSource = $null
		Write-SelfXLog "Fix all problems: confirmed by the user, $($Cards.Count) repair(s) start one after another."
		$Global:FixAll_Queue.Clear()
		foreach($Card in $Cards) { $Global:FixAll_Queue.Enqueue($Card) }
		$Global:FixAll_Total = $Cards.Count
		$Global:FixAll_Success = 0
		$Global:FixAll_Failed = New-Object System.Collections.Generic.List[string]
		$Global:FixAll_Active = $True
		Update-SelfXFixAllButton
		# The question is gone: the start buttons of the list are free again (the rows are drawn again). The focus goes to the title of the
		# page (always in view; the button is locked during the run and the block is collapsed). Then the first repair starts.
		Update-SelfXFlowView
		Set-SelfXFixAllFocus -Target Title
		Start-SelfXNextFixAll
	}

$Btn_FixAll.Add_Click({ Open-SelfXFixAllConfirm })
$FixAll_Yes.Add_Click({ Confirm-SelfXFixAll })
$FixAll_No.Add_Click({ [void](Close-SelfXFixAllConfirm -Reason Cancel) })

# While the window is open, the cached status of the background checks is read every minute (no check is run).
$Status_Refresh_Timer = New-Object System.Windows.Threading.DispatcherTimer
$Status_Refresh_Timer.Interval = [TimeSpan]::FromSeconds(60)
$Status_Refresh_Timer.Add_Tick({
	If(-not $Global:Health_Busy -and -not $Global:SvcAction_Running) { [void](Start-SelfXHealthJob -Mode Cached) }
	# While the service does not answer, ask once a minute (PING, one second at most) whether it is back.
	If(-not $Global:SelfX_ServiceUp -and -not $Global:SvcAction_Running) { Update-SelfXServiceStatus }
})

#******************************************************************************
# System information page (idea and data points based on https://github.com/JayRHa/windows-system-information, MIT)
#******************************************************************************
$Global:SysInfo_Items = @()
$Global:SysInfo_Collecting = $False
$Global:SysInfo_CachedAt = $null
# The cache can be older than a change of the package or of the policy: rows with server names only when their setting is on now.
$SysInfo_Cache_Check = Invoke-SelfXSafe { Read-SelfXNetworkTestConfig -Path (Get-SelfXConfigPath -Name 'Network_Test_Config.xml' -CodeRoot $Current_Folder) }
$SysInfo_Cache = Read-SelfXSystemInfoCache -Culture $SelfX_UI_Language.Culture -DrivePaths ([bool]($Global:SelfX_View.ServerRows -and $SysInfo_Drive_Paths)) `
	-DriveCheckNames ([bool]($Global:SelfX_View.ServerRows -and $SysInfo_Cache_Check -and $SysInfo_Cache_Check.Enabled -and $SysInfo_Cache_Check.Drives -and $SysInfo_Cache_Check.HostNames))
If($SysInfo_Cache) { $Global:SysInfo_Items = @($SysInfo_Cache.Items); $Global:SysInfo_CachedAt = $SysInfo_Cache.CollectedAt }

# One card per category, in the order of the collector.
# Connection check as a chain (Get-SelfXConnectionChain): the rows of the check are found by their label in the language of the window.
Function Update-SelfXConnectionChain
	{
		$Labels = @{ Result = [string](Get-SelfXInfoText 'Check_Result') }
		foreach($Group in 'Local', 'Internet', 'Microsoft', 'Company', 'Drives') { $Labels[$Group] = [string](Get-SelfXInfoText "Check_$Group") }
		$Chain = Get-SelfXConnectionChain -Items @($Global:SysInfo_Items) -Labels $Labels
		If(-not $Chain) { $Chain_Card.Visibility = 'Collapsed'; return }
		$Look = @{ OK = @(0xE73E, 'OkFg', 'Flow_Chain_State_OK'); Pending = @(0xE7BA, 'WarnFg', 'Flow_Chain_State_Pending'); Error = @(0xEA39, 'ErrFg', 'Flow_Chain_State_Error'); None = @(0xE9CE, 'NeutralFg', 'Flow_Chain_State_None') }
		$Stages = @($Chain.Stages)
		$Chain_Stages.ItemsSource = @(for($Index = 0; $Index -lt $Stages.Count; $Index++)
			{
				$Stage = $Stages[$Index]
				[pscustomobject]@{
					Glyph = [string][char]$Look[$Stage.State][0]; State = $Stage.State; Label = [string](Get-SelfXString "Flow_Chain_$($Stage.Group)")
					StateText = [string](Get-SelfXString $Look[$Stage.State][2]); Explain = [string](Get-SelfXString "Flow_Chain_$($Stage.Group)_Text"); Value = $Stage.Value
					Last = ($Index -eq $Stages.Count - 1)
				}
			})
		$Chain_VerdictGlyph.Text = [string][char]$Look[$Chain.State][0]
		$Chain_VerdictGlyph.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, $Look[$Chain.State][1])
		If($Chain_Verdict.Text -cne $Chain.Verdict) { $Chain_Verdict.Text = $Chain.Verdict }
		$Chain_Card.Visibility = 'Visible'
	}
$Chain_Recheck.Add_Click({ Start-SysInfoCollection })

Function Show-SysInfoItems
	{
		Update-SelfXConnectionChain
		$Groups = [ordered]@{}
		foreach($Item in $Global:SysInfo_Items)
			{
				$Key = "$($Item.Category)"
				If(-not $Groups.Contains($Key)) { $Groups[$Key] = New-Object System.Collections.Generic.List[object] }
				$Groups[$Key].Add($Item)
			}
		$InfoCards.ItemsSource = @(foreach($Key in $Groups.Keys) {
			$Glyph = $Global:SelfX_InfoGlyphs[$Key]
			If(-not $Glyph) { $Glyph = [string][char]0xE946 }
			[pscustomobject]@{ Title = $Key; Glyph = $Glyph; Rows = $Groups[$Key].ToArray() }
		})
	}

Function Set-SysInfoBusy
	{
		param([bool]$Busy)
		$Global:SysInfo_Collecting = $Busy
		$SysInfo_Spinner.Visibility = $(If($Busy) { 'Visible' } Else { 'Collapsed' })
		$SysInfo_Refresh.IsEnabled = -not $Busy
		$Chain_Recheck.IsEnabled = -not $Busy
		If($Busy -and $Global:SysInfo_CachedAt) { $SysInfo_Status.Text = Get-SelfXString 'SystemInfo_Cached_Text' (Format-SelfXTime -WithDate $Global:SysInfo_CachedAt) }
		ElseIf($Busy) { $SysInfo_Status.Text = Get-SelfXString 'SystemInfo_Loading_Text' }
		Else { $SysInfo_Status.Text = Get-SelfXString 'SystemInfo_Hint_Text' }
	}

$SysInfo_Timer = New-Object System.Windows.Threading.DispatcherTimer
$SysInfo_Timer.Interval = [TimeSpan]::FromMilliseconds(300)
$SysInfo_Timer.Add_Tick({
	If(-not $Global:SysInfo_Handle.IsCompleted) { return }
	$SysInfo_Timer.Stop()
	Try { $Results = @($Global:SysInfo_PS.EndInvoke($Global:SysInfo_Handle)) }
	Catch { $Results = @(New-SelfXInfoItem (Get-SelfXInfoText 'Category_Report') (Get-SelfXInfoText 'Error') $_.Exception.Message) }
	# Warnings of the background runspace (for example the cache could not be saved) go into the log of the window.
	foreach($Warning in @($Global:SysInfo_PS.Streams.Warning)) { Write-SelfXLog "$($Warning.Message)" Warning }
	$Global:SysInfo_PS.Dispose()
	If($Results.Count) { $Global:SysInfo_Items = $Results; $Global:SysInfo_CachedAt = $null }
	Show-SysInfoItems
	Set-SysInfoBusy $False
})

# Collects in a background runspace (the window stays responsive) and stores the result in the user cache.
Function Start-SysInfoCollection
	{
		If($Global:SysInfo_Collecting) { return }
		Set-SysInfoBusy $True
		$Global:SysInfo_PS = [PowerShell]::Create()
		[void]$Global:SysInfo_PS.AddScript($Global:SysInfo_Script).AddStatement().AddScript(
			'param($TestHost, $TestPort, $Text, $Culture, $NetworkConfig, $TerminalServer, $ServerRows, $DrivePaths) $Items = @(Get-SelfXSystemInfo -InternetTestHost $TestHost -InternetTestPort $TestPort -Text $Text -NetworkTestConfigPath $NetworkConfig -TerminalServer:$TerminalServer -ServerRows $ServerRows -DrivePaths $DrivePaths); try { Save-SelfXSystemInfoCache -Items $Items -Culture $Culture } catch { Write-Warning (''System information not saved in the cache of the user ('' + $_.Exception.GetType().Name + '').'') }; $Items'
		).AddArgument($SysInfo_Test_Host).AddArgument($SysInfo_Test_Port).AddArgument($Global:SysInfo_Texts).AddArgument($SelfX_UI_Language.Culture).AddArgument((Get-SelfXConfigPath -Name 'Network_Test_Config.xml' -CodeRoot $Current_Folder)).AddArgument([bool]$Global:SelfX_View.TerminalServer).AddArgument([bool]$Global:SelfX_View.ServerRows).AddArgument([bool]$SysInfo_Drive_Paths)
		$Global:SysInfo_Handle = $Global:SysInfo_PS.BeginInvoke()
		$SysInfo_Timer.Start()
	}

# Copy and export contain the information and the device status.
Function Get-SelfXReportItems { return @(@($Global:SysInfo_Items) + @($Global:Health_Items) | Where-Object { $_ }) }

$SysInfo_Refresh.Add_Click({ Start-SysInfoCollection })
$SysInfo_Copy.Add_Click({
	$All = Get-SelfXReportItems
	If($All.Count -gt 0)
		{
			[System.Windows.Clipboard]::SetText((ConvertTo-SelfXSystemInfoText -Items $All))
			$SysInfo_Status.Text = Get-SelfXString 'SystemInfo_Copied_Text' $NavText3.Text
		}
})
$InfoCards.AddHandler([System.Windows.UIElement]::MouseDownEvent, [System.Windows.Input.MouseButtonEventHandler]{
	param($sender, $event)
	If(($event.ClickCount -ne 2) -or ($event.ChangedButton -ne 'Left')) { return }
	$Row = $event.OriginalSource.DataContext
	If($Row -and ($Row.PSObject.Properties.Name -contains 'Value'))
		{
			[System.Windows.Clipboard]::SetText([string]$Row.Value)
			$SysInfo_Status.Text = Get-SelfXString 'SystemInfo_Copied_Text' $Row.Property
		}
}, $True)
$SysInfo_Export.Add_Click({
	$All = Get-SelfXReportItems
	If($All.Count -eq 0) { return }
	$SaveDialog = New-Object Microsoft.Win32.SaveFileDialog
	$SaveDialog.FileName = "SystemInfo_$($env:COMPUTERNAME)_$(Get-Date -Format 'yyyyMMdd_HHmm')"
	$SaveDialog.InitialDirectory = [Environment]::GetFolderPath("Desktop")
	# A broken filter in a translation would throw: use the English one in that case
	$Export_Filter = Get-SelfXString 'SystemInfo_Export_Filter'
	If(([regex]::Matches($Export_Filter, '\|')).Count -ne 7) { $Export_Filter = "Text file (*.txt)|*.txt|HTML file (*.html)|*.html|CSV file (*.csv)|*.csv|JSON file (*.json)|*.json" }
	$SaveDialog.Filter = $Export_Filter
	If($SaveDialog.ShowDialog($Form))
		{
			Try
				{
					Export-SelfXSystemInfo -Items $All -Path $SaveDialog.FileName -Title $NavText3.Text
					$SysInfo_Status.Text = $SaveDialog.FileName
				}
			Catch { $SysInfo_Status.Text = $_.Exception.Message }
		}
})

Function Invoke-SysInfoAction
	{
		param([scriptblock]$Action)
		Try { & $Action } Catch { $SysInfo_Status.Text = $_.Exception.Message }
	}
$SysInfo_SyncApps.Add_Click({ Invoke-SysInfoAction { If(-not (Open-SelfXUriUnelevated "intunemanagementextension://syncapp")) { Start-Process "intunemanagementextension://syncapp" } } })
$SysInfo_SyncCompliance.Add_Click({ Invoke-SysInfoAction { If(-not (Open-SelfXUriUnelevated "intunemanagementextension://synccompliance")) { Start-Process "intunemanagementextension://synccompliance" } } })
$SysInfo_CompanyPortal.Add_Click({ Invoke-SysInfoAction { Start-Process (Join-Path $env:SystemRoot "explorer.exe") -ArgumentList "shell:AppsFolder\Microsoft.CompanyPortal_8wekyb3d8bbwe!App" } })
# The tile keeps its internal name SysInfo_QuickAssist; with Remote Help installed it starts Remote Help only (Start-SelfXRemoteHelp).
$SysInfo_QuickAssist.Add_Click({ Invoke-SysInfoAction { Start-SelfXRemoteHelp } })
# Folder of the MDM report. An elevated window never uses %TEMP%, which every program of the account can change or replace by a link: a new
# folder with a random name in Windows\Temp gets its rights when it is created (SYSTEM, administrators and this user).
Function New-SelfXMdmFolder
	{
		If(-not (Test-SelfXProcessElevated)) { return (Join-Path $env:TEMP "SelfX_MDMDiagnostics") }
		$Folder = Join-Path (Join-Path ([Environment]::GetFolderPath('Windows')) 'Temp') ('SelfX_MDMDiagnostics_' + [guid]::NewGuid().ToString('N'))
		$Security = New-Object System.Security.AccessControl.DirectorySecurity
		$Security.SetSecurityDescriptorSddlForm(('O:BAG:BAD:P(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)(A;OICI;0x1200a9;;;{0})' -f [Security.Principal.WindowsIdentity]::GetCurrent().User.Value))
		$null = [System.IO.FileSystemAclExtensions]::CreateDirectory($Security, $Folder)
		return $Folder
	}
$Global:Mdm_Process = $null
$Mdm_Timer = New-Object System.Windows.Threading.DispatcherTimer
$Mdm_Timer.Interval = [TimeSpan]::FromSeconds(1)
$Mdm_Timer.Add_Tick({
	If($Global:Mdm_Process -and -not $Global:Mdm_Process.HasExited) { return }
	$Mdm_Timer.Stop()
	If($Global:Mdm_Process) { $Global:Mdm_Process.Dispose(); $Global:Mdm_Process = $null }
	Invoke-SysInfoAction { If(Test-Path -LiteralPath $Global:Mdm_Folder -PathType Container) { Start-Process -FilePath (Join-Path $env:SystemRoot "explorer.exe") -ArgumentList "`"$Global:Mdm_Folder`"" } }
})
$SysInfo_MdmDiagnostics.Add_Click({
	Invoke-SysInfoAction {
		If($Global:Mdm_Process) { return }
		# Full paths (no search through the program path or the working directory).
		$Mdm_Tool = Join-Path ([Environment]::SystemDirectory) "MdmDiagnosticsTool.exe"
		If(-not (Test-Path -LiteralPath $Mdm_Tool -PathType Leaf)) { throw "MdmDiagnosticsTool.exe was not found." }
		$Mdm_Folder = New-SelfXMdmFolder
		# No cmd.exe: the tool gets its arguments as a list, without a console window. The timer opens the folder when it has ended.
		$Mdm_Start = New-Object System.Diagnostics.ProcessStartInfo
		$Mdm_Start.FileName = $Mdm_Tool
		$Mdm_Start.ArgumentList.Add('-out')
		$Mdm_Start.ArgumentList.Add($Mdm_Folder)
		$Mdm_Start.UseShellExecute = $False
		$Mdm_Start.CreateNoWindow = $True
		$Mdm_Start.WindowStyle = [System.Diagnostics.ProcessWindowStyle]::Hidden
		$Global:Mdm_Folder = $Mdm_Folder
		$Global:Mdm_Process = [System.Diagnostics.Process]::Start($Mdm_Start)
		$Mdm_Timer.Start()
		$SysInfo_Status.Text = $Mdm_Folder
	}
})
If((Get-SelfXText "Show_SystemInfo_Intune_Actions" "True") -ne 'True') { $SysInfo_Actions.Visibility = 'Collapsed' }

#******************************************************************************
# Help and support dialog (hours, phone, mail, support agent, website / ticket system)
#******************************************************************************
Function Open-SelfXUri
	{
		param([string]$Uri)
		# Only https and a plain mailto address are opened (SupportLinks.ps1).
		$Safe_Uri = Get-SelfXSafeUri $Uri
		If(-not $Safe_Uri) { Write-SelfXLog "A link was not opened: only https and mailto with one address are allowed." 'Warning'; return }
		Try { If(-not (Open-SelfXUriUnelevated $Safe_Uri)) { Start-Process $Safe_Uri } } Catch { $msgbar.SetDangerAlert($_.Exception.Message) }
	}

# Ticket by e-mail: the user describes the issue, the device information is always added (text and file).
# The e-mail is only displayed (classic Outlook through COM, otherwise the default mail app), the user sends it.
Function Show-SelfXTicketDialog
	{
		# FromCopilot: the user comes from the Copilot Chat dialog ("No, create a ticket"). The note "Copilot Chat was tried" is set (can be switched off)
		# and the description of step 1 is offered (check mark, on). The answer of Copilot is never part of the ticket.
		# RunId and RunActionName (B46): the System run of the result the ticket was opened from and the name of its line; every other way in
		# (help window, navigation, Copilot Chat from another place) has none. The number is kept for this dialog only (SelfX_TicketRun) and
		# dropped when the dialog is closed.
		param([switch]$FromCopilot, [string]$Description = '', [string]$RunId = '', [string]$RunActionName = '')
		$Global:SelfX_TicketRun = [pscustomobject]@{ RunId = (Get-SelfXFlowRunIdText $RunId); Name = "$RunActionName" }
		$Dialog = New-SelfXDialog -Title (Get-SelfXString 'Ticket_Window_Title') -Width 560 -ContentXaml @'
      <TextBlock Name="TicketIntro" Style="{StaticResource SubText}" TextWrapping="Wrap" Margin="0,0,0,10"/>
      <TextBlock Name="TicketLabel" FontWeight="SemiBold" Margin="0,0,0,4"/>
      <TextBox Name="TicketText" AutomationProperties.LabeledBy="{Binding ElementName=TicketLabel}" AcceptsReturn="True" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto" Height="140" MaxLength="3000" Padding="6"/>
      <CheckBox Name="TicketUseDescription" Style="{StaticResource Switch}" Margin="0,10,0,0" Visibility="Collapsed" AutomationProperties.Name="{Binding Text, ElementName=TicketUseDescriptionLabel}"><TextBlock Name="TicketUseDescriptionLabel" TextWrapping="Wrap"/></CheckBox>
      <CheckBox Name="TicketCopilotTried" Style="{StaticResource Switch}" Margin="0,8,0,0" Visibility="Collapsed" AutomationProperties.Name="{Binding Text, ElementName=TicketCopilotTriedLabel}"><TextBlock Name="TicketCopilotTriedLabel" TextWrapping="Wrap"/></CheckBox>
      <CheckBox Name="TicketAttempts" Style="{StaticResource Switch}" Margin="0,10,0,0" Visibility="Collapsed" AutomationProperties.Name="{Binding Text, ElementName=TicketAttemptsLabel}" AutomationProperties.HelpText="{Binding Text, ElementName=TicketAttemptsList}"><TextBlock Name="TicketAttemptsLabel" TextWrapping="Wrap"/></CheckBox>
      <ScrollViewer Name="TicketAttemptsPanel" MaxHeight="120" VerticalScrollBarVisibility="Auto" Margin="0,4,0,0" Visibility="Collapsed"><TextBlock Name="TicketAttemptsList" Style="{StaticResource SubText}" TextWrapping="Wrap" Focusable="True" FocusVisualStyle="{StaticResource SelfXFocus}"/></ScrollViewer>
      <TextBlock Name="TicketInfo" Style="{StaticResource SubText}" TextWrapping="Wrap" Margin="0,10,0,0"/>
      <TextBlock Name="TicketTarget" Style="{StaticResource SubText}" TextWrapping="Wrap" Margin="0,6,0,0"/>
      <TextBlock Name="TicketResult" TextWrapping="Wrap" Margin="0,10,0,0" Visibility="Collapsed"/>
      <StackPanel Orientation="Horizontal" HorizontalAlignment="Right" Margin="0,16,0,0">
        <Button Name="TicketClose" MinWidth="100" Margin="0,0,8,0" IsCancel="True"/>
        <Button Name="TicketOpen" Style="{StaticResource PrimaryButton}" MinWidth="130" IsDefault="True"/>
      </StackPanel>
'@
		$Dialog.FindName('TicketIntro').Text = Get-SelfXString 'Ticket_Intro_Text'
		$Dialog.FindName('TicketLabel').Text = Get-SelfXString 'Ticket_Description_Label'
		Set-SelfXFieldHelp $Dialog.FindName('TicketText') 'Ticket_Intro_Text'
		$Dialog.FindName('TicketInfo').Text = Get-SelfXString 'Ticket_Info_Text'
		# What was tried in this window: the user sees every line and can leave them out.
		$Attempt_Titles = @{}
		foreach($Kind in $Global:SelfX_ResultTitleKeys.Keys) { $Attempt_Titles[$Kind] = [string](Get-SelfXString $Global:SelfX_ResultTitleKeys[$Kind]) }
		$Global:SelfX_TicketAttempts = [string[]]@(Get-SelfXAttemptLines -Attempts $Global:SelfX_Attempts -Titles $Attempt_Titles -Question (Get-SelfXString 'Copilot_Guide_Helped_Label') -No (Get-SelfXString 'Flow_Helped_No') -RunIdText "$(Get-SelfXString 'Ticket_Label_RunId') {0}.")
		If($Global:SelfX_TicketAttempts.Count)
			{
				$Dialog.FindName('TicketAttemptsLabel').Text = Get-SelfXString 'Ticket_Attempts_Switch'
				$Dialog.FindName('TicketAttemptsList').Text = $Global:SelfX_TicketAttempts -join "`n"
				$Dialog.FindName('TicketAttemptsPanel').Visibility = 'Visible'
				$Dialog.FindName('TicketAttempts').IsChecked = $True
				$Dialog.FindName('TicketAttempts').Visibility = 'Visible'
			}
		# Keyboard focus in the description when the dialog opens: screen readers read the dialog and the label of the box (B41).
		$Dialog.Add_ContentRendered({ [void]$this.FindName('TicketText').Focus() })
		If($FromCopilot)
			{
				$Dialog.FindName('TicketCopilotTriedLabel').Text = Get-SelfXString 'Copilot_Guide_Ticket_Tried'
				$Dialog.FindName('TicketCopilotTried').IsChecked = $True
				$Dialog.FindName('TicketCopilotTried').Visibility = 'Visible'
				$Offered = "$Description".Trim()
				If($Offered)
					{
						$Ticket_Box = $Dialog.FindName('TicketText')
						$Offered = $Offered.Substring(0, [Math]::Min($Offered.Length, $Ticket_Box.MaxLength))
						$Dialog.Tag = $Offered
						$Ticket_Box.Text = $Offered
						$Dialog.FindName('TicketUseDescriptionLabel').Text = Get-SelfXString 'Copilot_Guide_Ticket_UseDescription'
						$Use = $Dialog.FindName('TicketUseDescription')
						$Use.IsChecked = $True
						$Use.Visibility = 'Visible'
						# The check mark only fills or empties the field when the text there is still the offered one (or empty).
						$Use.Add_Checked({ $Dlg = [System.Windows.Window]::GetWindow($this); $Box = $Dlg.FindName('TicketText'); If(-not "$($Box.Text)".Trim()) { $Box.Text = "$($Dlg.Tag)" } })
						$Use.Add_Unchecked({ $Dlg = [System.Windows.Window]::GetWindow($this); $Box = $Dlg.FindName('TicketText'); If("$($Box.Text)".Trim() -ceq "$($Dlg.Tag)".Trim()) { $Box.Text = '' } })
					}
			}
		# Recipient from Update-SelfXHelpContact (Get-SelfXResponsibleTarget, read only values of the device, determined again now): the same
		# result names the address in the help window and is the recipient of the device logs e-mail; the user cannot change it. On a terminal
		# server the routing is not used: no assignment, group tag, category or address of the device, only the fixed recipient.
		$Target = (Update-SelfXHelpContact).Target
		$Global:SelfX_TicketTarget = $Target
		Write-SelfXLog "Ticket recipient: $(If($Target.Source -ceq 'Default') { 'default recipient' } Else { 'assignment of the device: ' + (ConvertTo-SelfXTicketAssignmentText -Unit $Target.Unit -Source $Target.Source) })"
		$Dialog.FindName('TicketTarget').Text = Get-SelfXString 'Ticket_Recipient_Text' $Target.To
		$Close = $Dialog.FindName('TicketClose')
		$Close.Content = Get-SelfXString 'Close_Button_Text'
		$Close.Add_Click({ [System.Windows.Window]::GetWindow($this).Close() })
		$Open = $Dialog.FindName('TicketOpen')
		$Open.Content = Get-SelfXString 'Ticket_Open_Button'
		$Open.Add_Click({
			$Dlg = [System.Windows.Window]::GetWindow($this)
			$Result = $Dlg.FindName('TicketResult')
			$this.IsEnabled = $False
			$Dlg.Cursor = [System.Windows.Input.Cursors]::Wait
			Try
				{
					$Items = @(Get-SelfXReportItems)
					$Info_Text = If($Items.Count) { ConvertTo-SelfXSystemInfoText -Items $Items -ForTicket } Else { Get-SelfXString 'Ticket_No_Info_Text' }
					$Ticket = New-SelfXTicket -Tag $Ticket_Tag -KindText (Get-SelfXString 'Ticket_Kind_Text') -DeviceName $env:COMPUTERNAME -Unit $Global:SelfX_TicketTarget.Unit -RoutingSource $Global:SelfX_TicketTarget.Source -GroupTag $Global:SelfX_TicketTarget.GroupTag -Category $Global:SelfX_TicketTarget.Category -SubjectAssignment "$($Global:SelfX_TicketTarget.Assignment)" -WindowsBuild $(If($Global:SelfX_View.ServerRows) { [string][Environment]::OSVersion.Version.Build } Else { '' }) -SelfXVersion "$Tool_Version" -RunId $Global:SelfX_TicketRun.RunId -RunActionName $Global:SelfX_TicketRun.Name -Attempts $(If($Dlg.FindName('TicketAttempts').IsChecked) { $Global:SelfX_TicketAttempts } Else { @() }) -Texts (Get-SelfXTicketTexts) -Culture "$($SelfX_UI_Language.Culture)" -UserText $Dlg.FindName('TicketText').Text -DeviceInfoText $Info_Text -CopilotTried:([bool]($Dlg.FindName('TicketCopilotTried').Visibility -eq 'Visible' -and $Dlg.FindName('TicketCopilotTried').IsChecked))
					$Result.Text = (Invoke-SelfXTicketSend -Ticket $Ticket -Rows $Items.Count).Text
					If($Dlg.FindName('TicketCopilotTried').Visibility -eq 'Visible') { Write-SelfXLog "Ticket from Copilot Chat: note set: $([bool]$Dlg.FindName('TicketCopilotTried').IsChecked)" }
				}
			Catch { $Result.Text = Get-SelfXString 'Ticket_Error_Text' (ConvertTo-SelfXStatusMessage $_.Exception.Message) }
			Finally
				{
					$Dlg.Cursor = $null
					$this.IsEnabled = $True
				}
			$Result.Visibility = 'Visible'
		})
		[void]$Dialog.ShowDialog()
		$Global:SelfX_TicketRun = $null
		$Global:SelfX_TicketAttempts = @()
	}

# Copilot Chat hand-over in three steps (1 describe, 2 check, 3 paste into Copilot). The user sees the prompt (descriptions and device facts, names and
# addresses replaced by placeholders), can change it, copies it and opens the configured address. Nothing is sent by SelfX; the user pastes and sends it.
# SelfX does not read the clipboard, does not check whether Copilot can be reached and does not take over the answer of Copilot.
# With -Description the dialog starts at step 2; the description is cleaned like a typed one.
# Element of each step of Copilot Chat that gets the keyboard focus when the step is shown (B41): the first element of the step, never a
# button, so Enter starts nothing. 1 = description, 2 = check of the text, 3 = what to do in Copilot (a text that can take the focus).
Function Get-SelfXCopilotStepFocus
	{
		param([int]$Step)
		Switch($Step)
			{
				1 { 'CopilotText' }
				2 { 'CopilotPreview' }
				3 { 'CopilotDoIntro' }
				Default { '' }
			}
	}
# Puts the keyboard focus on the first element of the step the dialog shows (Tag), after the layout of the step that was just made visible.
# Without it "Next" and "Back" hide the button that has the focus, and a screen reader hears nothing of the new step.
Function Set-SelfXCopilotStepFocus
	{
		param($Dlg)
		$Name = Get-SelfXCopilotStepFocus ([int]$Dlg.Tag)
		If(-not $Name) { return }
		$Dlg.UpdateLayout()
		$Element = $Dlg.FindName($Name)
		If(-not ($Element -and $Element.Focus())) { Write-SelfXLog "Copilot Chat: the keyboard focus did not go to step $($Dlg.Tag)." }
	}
# Help text of a text box for screen readers, read after its label: the introduction that stands above the box (no new text, B41).
Function Set-SelfXFieldHelp
	{
		param($Box, [string]$Key)
		[System.Windows.Automation.AutomationProperties]::SetHelpText($Box, [string](Get-SelfXString $Key))
	}
Function Set-SelfXCopilotStep
	{
		param($Dlg, [int]$Step)
		$Dlg.Tag = $Step
		$Dlg.FindName('CopilotStep').Text = Get-SelfXString 'Copilot_Guide_Step_Text' $Step
		$Dlg.FindName('CopilotPage1').Visibility = $(If($Step -eq 1) { 'Visible' } Else { 'Collapsed' })
		$Dlg.FindName('CopilotPage2').Visibility = $(If($Step -eq 2) { 'Visible' } Else { 'Collapsed' })
		$Dlg.FindName('CopilotPage3').Visibility = $(If($Step -eq 3) { 'Visible' } Else { 'Collapsed' })
		$Dlg.FindName('CopilotBack').Visibility = $(If($Step -eq 2) { 'Visible' } Else { 'Collapsed' })
		$Next = $Dlg.FindName('CopilotNext')
		$Next.Visibility = $(If($Step -lt 3) { 'Visible' } Else { 'Collapsed' })
		$Next.Content = Get-SelfXString $(If($Step -eq 1) { 'Copilot_Guide_Next_Button' } Else { 'Copilot_Open_Button' })
		$Dlg.FindName('CopilotResult').Visibility = 'Collapsed'
	}

# Builds the text for step 2 from the description of step 1 (cleaned by New-SelfXCopilotPrompt). Returns $False and shows the reason when it fails.
Function Update-SelfXCopilotPreview
	{
		param($Dlg)
		$Result = $Dlg.FindName('CopilotResult')
		Try
			{
				$Facts = Get-SelfXCopilotFacts -HealthItems @($Global:Health_Items) -SelfXVersion "$Tool_Version" -Language "$($SelfX_UI_Language.Culture)" -IncludeAppNames $Copilot_AppNames -TerminalServer ([bool]$Global:SelfX_View.TerminalServer) -ServerFacts ([bool]$Global:SelfX_View.ServerRows)
				# The file servers of the network drives (drive list of Windows): a name in the description or a status detail becomes <server n>.
				$Drive_Servers = @(Get-SelfXDriveHostNames @(Get-SelfXNetworkDrives -Paths))
				$Context = @{ ComputerName = $env:COMPUTERNAME; UserName = $env:USERNAME; DomainName = @($env:USERDOMAIN, $env:USERDNSDOMAIN); ServerName = $Drive_Servers }
				$Template = Get-SelfXString $(If($Copilot_Audience -eq 'Admin') { 'Copilot_Prompt_Admin' } Else { 'Copilot_Prompt_User' })
				$Prompt = New-SelfXCopilotPrompt -Facts $Facts -Description $Dlg.FindName('CopilotText').Text -Context $Context -Audience $Copilot_Audience -Language "$($SelfX_UI_Language.Culture)" -IncludeAppNames $Copilot_AppNames -Template $Template
				$Dlg.FindName('CopilotPreview').Text = $Prompt
				# The log names the size only, never the text of the user or the device facts.
				Write-SelfXLog "Copilot prompt prepared: audience $Copilot_Audience, $($Prompt.Length) characters, status rows: $(@($Facts.Status).Count)"
				return $True
			}
		Catch
			{
				$Result.Text = Get-SelfXString 'Copilot_Error_Text' $_.Exception.Message
				$Result.Visibility = 'Visible'
				return $False
			}
	}

# Copies the text of step 2. The text is kept out of the clipboard history (Win+V) and the cloud clipboard (CopilotClipboard.ps1).
# With Copilot_Clear_Clipboard the copy carries a marker so that only this copy is emptied later. Returns the text for the result line, or $null.
Function Copy-SelfXCopilotText
	{
		param($Dlg)
		$Result = $Dlg.FindName('CopilotResult')
		$Text = $Dlg.FindName('CopilotPreview').Text
		If([string]::IsNullOrWhiteSpace($Text)) { return $null }
		Try
			{
				$Marker = If($Copilot_ClearClipboard) { [guid]::NewGuid().ToString('N') } Else { '' }
				$KeptOut = Set-SelfXClipboardPrivate -Text $Text -Marker $Marker
				Write-SelfXLog "Copilot Chat: prompt copied to the clipboard (kept out of the clipboard history: $KeptOut)"
				$Line = ''
				If($Copilot_ClearClipboard)
					{
						If($KeptOut)
							{
								# The timer runs in the window process: it also fires when this dialog has been closed.
								$Script:SelfXCopilotResult = $Result
								Start-SelfXClipboardClearTimer -Marker $Marker -Seconds $Copilot_ClearSeconds -OnDone {
									param($ClearResult)
									If($ClearResult -eq 'Cleared' -and $Script:SelfXCopilotResult -and $Script:SelfXCopilotResult.Dispatcher.CheckAccess() -and $Script:SelfXCopilotResult.IsVisible)
										{ $Script:SelfXCopilotResult.Text = Get-SelfXString 'Copilot_Cleared_Text' }
								}
								$Line = Get-SelfXString 'Copilot_Clear_Text' $Copilot_ClearSeconds
							}
						Else { Write-SelfXLog 'Clipboard: the text was copied without the marker (plain text), it is not emptied automatically.' 'Warning' }
					}
				return $Line
			}
		Catch
			{
				$Result.Text = Get-SelfXString 'Copilot_Error_Text' $_.Exception.Message
				$Result.Visibility = 'Visible'
				return $null
			}
	}

# Opens Copilot Chat. Only the address from the configuration (checked when SelfX started and again here) is opened, never another one.
Function Open-SelfXCopilot
	{
		param($Dlg)
		$Result = $Dlg.FindName('CopilotResult')
		Try
			{
				If(-not (Test-SelfXCopilotUrl $Copilot_Url)) { Throw 'Copilot_Url' }
				If(-not (Open-SelfXUriUnelevated $Copilot_Url)) { Start-Process $Copilot_Url }
				Write-SelfXLog "Copilot Chat opened (host $(Get-SelfXCopilotUrlHost $Copilot_Url))"
				return $True
			}
		Catch
			{
				$Result.Text = Get-SelfXString 'Copilot_Error_Text' $_.Exception.Message
				$Result.Visibility = 'Visible'
				return $False
			}
	}

Function Show-SelfXCopilotDialog
	{
		# RunId and RunActionName (B46): only handed on to the ticket of the follow-up "No, create a ticket"; never shown, never part of the text for Copilot.
		param([string]$Description = '', [string]$RunId = '', [string]$RunActionName = '')
		# Never on a terminal server and only with a valid address: the same condition as every entry point.
		If(-not $Copilot_Available) { return }
		$Script:SelfXCopilotFollowUp = ''
		$Dialog = New-SelfXDialog -Title (Get-SelfXString 'Copilot_Window_Title') -Width 640 -ContentXaml @'
      <TextBlock Name="CopilotStep" FontWeight="SemiBold" Foreground="{DynamicResource AccentText}" Margin="0,0,0,8"/>
      <StackPanel Name="CopilotPage1">
        <TextBlock Name="CopilotIntro" Style="{StaticResource SubText}" TextWrapping="Wrap" Margin="0,0,0,10"/>
        <TextBlock Name="CopilotLabel" FontWeight="SemiBold" Margin="0,0,0,4"/>
        <TextBox Name="CopilotText" AutomationProperties.LabeledBy="{Binding ElementName=CopilotLabel}" AcceptsReturn="True" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto" Height="110" MaxLength="1000" Padding="6"/>
        <TextBlock Name="CopilotWarning" Style="{StaticResource SubText}" TextWrapping="Wrap" Margin="0,6,0,0"/>
      </StackPanel>
      <StackPanel Name="CopilotPage2" Visibility="Collapsed">
        <TextBlock Name="CopilotPreviewLabel" FontWeight="SemiBold" Margin="0,0,0,4"/>
        <TextBox Name="CopilotPreview" AutomationProperties.LabeledBy="{Binding ElementName=CopilotPreviewLabel}" AcceptsReturn="True" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto" Height="200" MaxLength="8000" Padding="6" FontFamily="Consolas"/>
        <TextBlock Name="CopilotReview" TextWrapping="Wrap" Margin="0,10,0,0"/>
        <TextBlock Name="CopilotTarget" Style="{StaticResource SubText}" TextWrapping="Wrap" Margin="0,6,0,0"/>
      </StackPanel>
      <StackPanel Name="CopilotPage3" Visibility="Collapsed">
        <TextBlock Name="CopilotDoIntro" FontWeight="SemiBold" TextWrapping="Wrap" Margin="0,0,0,6" Focusable="True" FocusVisualStyle="{StaticResource SelfXFocus}"/>
        <TextBlock Name="CopilotDo1" TextWrapping="Wrap" Margin="0,2,0,0"/>
        <TextBlock Name="CopilotDo2" TextWrapping="Wrap" Margin="0,2,0,0"/>
        <TextBlock Name="CopilotDo3" TextWrapping="Wrap" Margin="0,2,0,0"/>
        <TextBlock Name="CopilotDo4" TextWrapping="Wrap" Margin="0,2,0,0"/>
        <TextBlock Name="CopilotDo5" TextWrapping="Wrap" Margin="0,2,0,0"/>
        <StackPanel Orientation="Horizontal" Margin="0,12,0,0">
          <Button Name="CopilotCopyAgain" MinWidth="150" Margin="0,0,8,0"/>
          <Button Name="CopilotReopen" MinWidth="150"/>
        </StackPanel>
        <TextBlock Name="CopilotHelpedLabel" FontWeight="SemiBold" Margin="0,16,0,6"/>
        <StackPanel Orientation="Horizontal">
          <Button Name="CopilotYes" MinWidth="150" Margin="0,0,8,0"/>
          <Button Name="CopilotNo" MinWidth="150"/>
        </StackPanel>
        <TextBlock Name="CopilotSupport" TextWrapping="Wrap" Margin="0,10,0,0" Visibility="Collapsed"/>
        <Button Name="CopilotTroubleToggle" HorizontalAlignment="Left" Margin="0,14,0,0"/>
        <StackPanel Name="CopilotTrouble" Margin="0,8,0,0" Visibility="Collapsed">
          <TextBlock Name="CopilotTrouble1" Style="{StaticResource SubText}" TextWrapping="Wrap"/>
          <TextBlock Name="CopilotTrouble2" Style="{StaticResource SubText}" TextWrapping="Wrap" Margin="0,4,0,0"/>
          <TextBlock Name="CopilotTrouble3" Style="{StaticResource SubText}" TextWrapping="Wrap" Margin="0,4,0,0"/>
        </StackPanel>
      </StackPanel>
      <Button Name="CopilotWhatToggle" HorizontalAlignment="Left" Margin="0,12,0,0"/>
      <TextBlock Name="CopilotWhat" Style="{StaticResource SubText}" TextWrapping="Wrap" Margin="0,6,0,0" Visibility="Collapsed"/>
      <TextBlock Name="CopilotResult" TextWrapping="Wrap" Margin="0,10,0,0" Visibility="Collapsed"/>
      <StackPanel Orientation="Horizontal" HorizontalAlignment="Right" Margin="0,16,0,0">
        <Button Name="CopilotClose" MinWidth="100" Margin="0,0,8,0" IsCancel="True"/>
        <Button Name="CopilotBack" MinWidth="100" Margin="0,0,8,0" Visibility="Collapsed"/>
        <Button Name="CopilotNext" Style="{StaticResource PrimaryButton}" MinWidth="170" IsDefault="True"/>
      </StackPanel>
'@
		# All texts only through .Text and .Content, never put into the XAML.
		$Dialog.FindName('CopilotIntro').Text = Get-SelfXString 'Copilot_Intro_Text'
		$Dialog.FindName('CopilotLabel').Text = Get-SelfXString 'Copilot_Description_Label'
		Set-SelfXFieldHelp $Dialog.FindName('CopilotText') 'Copilot_Intro_Text'
		$Dialog.FindName('CopilotWarning').Text = Get-SelfXString 'Copilot_Warning_Text'
		$Dialog.FindName('CopilotPreviewLabel').Text = Get-SelfXString 'Copilot_Preview_Label'
		$Dialog.FindName('CopilotReview').Text = Get-SelfXString 'Copilot_Guide_Review_Text'
		$Dialog.FindName('CopilotTarget').Text = Get-SelfXString 'Copilot_Target_Text' (Get-SelfXCopilotUrlHost $Copilot_Url)
		$Dialog.FindName('CopilotDoIntro').Text = Get-SelfXString 'Copilot_Guide_Do_Intro'
		foreach($Number in 1..5) { $Dialog.FindName("CopilotDo$Number").Text = "$Number. " + (Get-SelfXString "Copilot_Guide_Do_$Number") }
		$Dialog.FindName('CopilotCopyAgain').Content = Get-SelfXString 'Copilot_Guide_CopyAgain_Button'
		$Dialog.FindName('CopilotReopen').Content = Get-SelfXString 'Copilot_Guide_Reopen_Button'
		$Dialog.FindName('CopilotHelpedLabel').Text = Get-SelfXString 'Copilot_Guide_Helped_Label'
		$Dialog.FindName('CopilotYes').Content = Get-SelfXString 'Copilot_Guide_Yes_Button'
		$Dialog.FindName('CopilotNo').Content = Get-SelfXString $(If($Ticket_Available) { 'Copilot_Guide_NoTicket_Button' } Else { 'Copilot_Guide_NoSupport_Button' })
		$Dialog.FindName('CopilotTroubleToggle').Content = Get-SelfXString 'Copilot_Guide_Trouble_Button'
		foreach($Number in 1..3) { $Dialog.FindName("CopilotTrouble$Number").Text = Get-SelfXString "Copilot_Guide_Trouble_$Number" }
		$Dialog.FindName('CopilotWhatToggle').Content = Get-SelfXString 'Copilot_Guide_What_Button'
		$Dialog.FindName('CopilotWhat').Text = Get-SelfXString 'Copilot_Guide_What_Text'
		$Close = $Dialog.FindName('CopilotClose')
		$Close.Content = Get-SelfXString 'Close_Button_Text'
		$Close.Add_Click({ [System.Windows.Window]::GetWindow($this).Close() })
		$Dialog.FindName('CopilotBack').Content = Get-SelfXString 'Copilot_Guide_Back_Button'
		$Dialog.FindName('CopilotBack').Add_Click({
			$Dlg = [System.Windows.Window]::GetWindow($this)
			Set-SelfXCopilotStep $Dlg 1
			Set-SelfXCopilotStepFocus $Dlg
		})
		# Foldable explanations: they only show or hide texts that are already there.
		$Dialog.FindName('CopilotWhatToggle').Add_Click({
			$Dlg = [System.Windows.Window]::GetWindow($this)
			$Box = $Dlg.FindName('CopilotWhat')
			$Box.Visibility = $(If($Box.Visibility -eq 'Visible') { 'Collapsed' } Else { 'Visible' })
		})
		$Dialog.FindName('CopilotTroubleToggle').Add_Click({
			$Dlg = [System.Windows.Window]::GetWindow($this)
			$Box = $Dlg.FindName('CopilotTrouble')
			$Box.Visibility = $(If($Box.Visibility -eq 'Visible') { 'Collapsed' } Else { 'Visible' })
		})
		# Step 1 -> 2: build the text; step 2 -> 3: copy it and open Copilot. A failure stays on the step and shows the reason.
		$Dialog.FindName('CopilotNext').Add_Click({
			$Dlg = [System.Windows.Window]::GetWindow($this)
			If([int]$Dlg.Tag -eq 1)
				{
					# A text that could not be built keeps step 1 and the focus where it is; CopilotResult says why.
					If(Update-SelfXCopilotPreview $Dlg) { Set-SelfXCopilotStep $Dlg 2; Set-SelfXCopilotStepFocus $Dlg }
					return
				}
			$Copied = Copy-SelfXCopilotText $Dlg
			If($null -eq $Copied) { return }
			If(-not (Open-SelfXCopilot $Dlg)) { return }
			Set-SelfXCopilotStep $Dlg 3
			Set-SelfXCopilotStepFocus $Dlg
			If($Copied)
				{
					$Dlg.FindName('CopilotResult').Text = $Copied
					$Dlg.FindName('CopilotResult').Visibility = 'Visible'
				}
		})
		$Dialog.FindName('CopilotCopyAgain').Add_Click({
			$Dlg = [System.Windows.Window]::GetWindow($this)
			$Copied = Copy-SelfXCopilotText $Dlg
			If($null -eq $Copied) { return }
			Write-SelfXLog 'Copilot Chat: text copied again'
			$Dlg.FindName('CopilotResult').Text = (Get-SelfXString 'Copilot_Guide_Copied_Text') + $(If($Copied) { ' ' + $Copied } Else { '' })
			$Dlg.FindName('CopilotResult').Visibility = 'Visible'
		})
		$Dialog.FindName('CopilotReopen').Add_Click({
			$Dlg = [System.Windows.Window]::GetWindow($this)
			If(-not (Open-SelfXCopilot $Dlg)) { return }
			Write-SelfXLog 'Copilot Chat: opened again'
			$Dlg.FindName('CopilotResult').Text = Get-SelfXString 'Copilot_Opened_Text'
			$Dlg.FindName('CopilotResult').Visibility = 'Visible'
		})
		$Dialog.FindName('CopilotYes').Add_Click({
			$Dlg = [System.Windows.Window]::GetWindow($this)
			Write-SelfXLog 'Copilot Chat: helped (yes)'
			$Dlg.Close()
		})
		# "No": the ticket (when it is on) with the description and a note, otherwise the address of the support as in the help window.
		$Dialog.FindName('CopilotNo').Add_Click({
			$Dlg = [System.Windows.Window]::GetWindow($this)
			Write-SelfXLog 'Copilot Chat: helped (no)'
			If($Ticket_Available)
				{
					$Script:SelfXCopilotFollowUp = 'Ticket'
					$Dlg.Close()
					return
				}
			$Contact = Update-SelfXHelpContact
			$Where = "$($Contact.Mail)".Trim()
			If(-not $Where) { $Where = "$($Contact.Phone)".Trim() }
			If(-not $Where)
				{
					# Nothing to show here: the help window lists what is configured.
					$Script:SelfXCopilotFollowUp = 'Help'
					$Dlg.Close()
					return
				}
			$Support = $Dlg.FindName('CopilotSupport')
			$Support.Text = Get-SelfXString 'Copilot_Guide_Support_Text' $Where
			$Support.Visibility = 'Visible'
		})
		$Text_Box = $Dialog.FindName('CopilotText')
		If($Description)
			{
				$Text_Box.Text = $Description.Substring(0, [Math]::Min($Description.Length, $Text_Box.MaxLength))
				If(Update-SelfXCopilotPreview $Dialog) { Set-SelfXCopilotStep $Dialog 2 } Else { Set-SelfXCopilotStep $Dialog 1; $Dialog.FindName('CopilotResult').Visibility = 'Visible' }
			}
		Else { Set-SelfXCopilotStep $Dialog 1 }
		# Keyboard focus in the first element of the step the dialog opens with (description, or the check of the text), not on the window (B41).
		$Dialog.Add_ContentRendered({ Set-SelfXCopilotStepFocus $this })
		[void]$Dialog.ShowDialog()
		# The follow-up opens after this dialog is closed (not inside one of its event handlers). The description is only taken over
		# into the ticket with the check mark there; the answer of Copilot is never taken over.
		$Follow = $Script:SelfXCopilotFollowUp
		$Script:SelfXCopilotFollowUp = ''
		If($Follow -eq 'Ticket') { Show-SelfXTicketDialog -FromCopilot -Description $Text_Box.Text -RunId $RunId -RunActionName $RunActionName }
		ElseIf($Follow -eq 'Help') { Show-SelfXHelpDialog }
	}

Function Show-SelfXHelpDialog
	{
		$Dialog = New-SelfXDialog -Title (Get-SelfXString 'Support_Window_Title') -Width 520 -ContentXaml @'
      <TextBlock Name="HelpIntro" Style="{StaticResource SubText}" Margin="0,0,0,12"/>
      <StackPanel Name="HelpRows"/>
      <StackPanel Name="HelpSelfX" Margin="0,8,0,0" Visibility="Collapsed">
        <TextBlock Name="HelpSelfXLabel" Style="{StaticResource SubText}"/>
        <TextBox Name="HelpSelfXValue" AutomationProperties.LabeledBy="{Binding ElementName=HelpSelfXLabel}" IsReadOnly="True" BorderThickness="0" Background="Transparent" TextWrapping="Wrap" Foreground="{DynamicResource TextSecondary}" Padding="0" Margin="0,2,0,0"/>
      </StackPanel>
      <DockPanel Name="HelpProvider" Margin="0,14,0,0" Visibility="Collapsed">
        <Button Name="HelpProviderLink" DockPanel.Dock="Right" Style="{StaticResource BaseButton}" VerticalAlignment="Center" Margin="10,0,0,0" Visibility="Collapsed"/>
        <TextBlock Name="HelpProviderText" Style="{StaticResource SubText}" TextWrapping="Wrap" VerticalAlignment="Center"/>
      </DockPanel>
      <Button Name="HelpClose" Style="{StaticResource PrimaryButton}" MinWidth="110" HorizontalAlignment="Right" Margin="0,18,0,0" IsCancel="True" IsDefault="True"/>
'@
		$Rows = $Dialog.FindName('HelpRows')
		$Dialog.FindName('HelpIntro').Text = $(If($Ticket_Available) { Get-SelfXString 'Support_Intro_Ticket_Text' } Else { Get-SelfXString 'Support_Intro_Text' })
		$Close = $Dialog.FindName('HelpClose')
		$Close.Content = Get-SelfXString 'Close_Button_Text'
		$Close.Add_Click({ [System.Windows.Window]::GetWindow($this).Close() })

		# Contact from Update-SelfXHelpContact (configuration and HKLM only, determined again now): with the ticket on the address the ticket
		# goes to (assignment of the device on Windows 11, otherwise Ticket_Mail), with the ticket off Support_Mail; on a terminal server the
		# fixed address. The order is fixed by Get-SelfXHelpEntries; values reach the window only as text.
		$Contact = Update-SelfXHelpContact
		$Mail = "$($Contact.Mail)".Trim()
		$Mail_Uri = $null
		If($Mail)
			{
				# The button only exists for one plain address (no list, no mailto parameters)
				$Mail_Uri = Get-SelfXSafeUri "mailto:$Mail"
				If(-not $Mail_Uri) { Write-SelfXLog "The support e-mail is not one plain e-mail address; shown without a button." 'Warning' }
			}
		$Website = Get-SelfXText "Support_Website" ""
		$Website_Uri = $null
		If($Website)
			{
				$Website_Uri = ConvertTo-SelfXSupportWebUri $Website
				If(-not $Website_Uri) { Write-SelfXLog "Support_Website is ignored: only https:// links are allowed." 'Warning' }
			}
		$Entries = @(Get-SelfXHelpEntries -TicketAvailable $Ticket_Available -CopilotAvailable $Copilot_Available -RemoteTool $Global:SelfX_RemoteHelp.Tool -Mail $Mail -MailUri $Mail_Uri -Phone $Contact.Phone -Hours $Contact.Hours -AgentAvailable ($Support_Agent.State -ceq 'Ok') -Website $Website -WebsiteUri $Website_Uri)

		# Remote help alone is no way to reach the support: without any other row the hint "no contact details" stays.
		If(-not @($Entries | Where-Object { $_.Kind -cne 'Remote' }).Count)
			{
				$None = New-Object System.Windows.Controls.TextBlock
				$None.Text = Get-SelfXString 'Support_None_Text'
				$None.TextWrapping = 'Wrap'
				$None.Margin = [System.Windows.Thickness]::new(0, 0, 0, 10)
				[void]$Rows.Children.Add($None)
			}
		$Contacts_Titled = $False
		foreach($Entry in $Entries)
			{
				# The contacts follow as quiet rows; a small heading separates them from the ticket and Copilot Chat above.
				If($Entry.Kind -ceq 'Contact' -and -not $Contacts_Titled)
					{
						$Contacts_Titled = $True
						If(@($Entries | Where-Object { $_.Kind -cin @('Ticket', 'Copilot') }).Count)
							{
								$Heading = New-Object System.Windows.Controls.TextBlock
								$Heading.Text = Get-SelfXString 'Support_Contacts_Title'
								$Heading.Style = $Dialog.FindResource('SubText')
								$Heading.Margin = [System.Windows.Thickness]::new(0, 8, 0, 2)
								[System.Windows.Automation.AutomationProperties]::SetHeadingLevel($Heading, [System.Windows.Automation.AutomationHeadingLevel]::Level2)
								[void]$Rows.Children.Add($Heading)
							}
					}
				$Row = [Windows.Markup.XamlReader]::Parse(@'
<Border xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" CornerRadius="14" Background="{DynamicResource SurfaceAlt}" BorderBrush="{DynamicResource PrimaryBorder}" BorderThickness="0" Padding="16,14" Margin="0,0,0,10">
  <DockPanel>
    <Button Name="Go" DockPanel.Dock="Right" Visibility="Collapsed" VerticalAlignment="Center" Margin="10,0,0,0"/>
    <TextBlock Name="Icon" FontFamily="Segoe Fluent Icons, Segoe MDL2 Assets" FontSize="18" VerticalAlignment="Top" Margin="0,2,12,0" Foreground="{DynamicResource AccentText}"/>
    <StackPanel>
      <TextBlock Name="Label" FontWeight="SemiBold"/>
      <TextBox Name="Value" IsReadOnly="True" BorderThickness="0" Background="Transparent" TextWrapping="Wrap" Foreground="{DynamicResource TextPrimary}" Padding="0" Margin="0,2,0,0"/>
      <TextBox Name="Note" IsReadOnly="True" BorderThickness="0" Background="Transparent" TextWrapping="Wrap" Foreground="{DynamicResource TextSecondary}" FontSize="{DynamicResource FontCaption}" Padding="0" Margin="0,6,0,0" Visibility="Collapsed"/>
    </StackPanel>
  </DockPanel>
</Border>
'@)
				$Row.FindName('Icon').Text = [string][char]$Entry.Glyph
				$Label = "$($Entry.Label)".Trim().TrimEnd(':', [char]0xFF1A).Trim()
				$Row.FindName('Label').Text = $Label
				If(-not $Label) { $Row.FindName('Label').Visibility = 'Collapsed' }
				$Row.FindName('Value').Text = $Entry.Value
				Set-SelfXHelpRowNames -Row $Row -Label $Label
				# The first possibility (ticket) is highlighted: accent border and the primary button; all others have the normal button.
				If($Entry.Primary) { $Row.BorderThickness = [System.Windows.Thickness]::new(2) }
				# Remote help and the contacts are quiet: no card, less space; the ticket and Copilot Chat keep their card.
				If($Entry.Kind -cin @('Remote', 'Contact'))
					{
						$Row.Background = [System.Windows.Media.Brushes]::Transparent
						$Row.Padding = [System.Windows.Thickness]::new(4, 6, 4, 6)
						$Row.Margin = [System.Windows.Thickness]::new(0, 0, 0, 4)
						$Row.FindName('Icon').FontSize = 16
					}
				If($Entry.Note)
					{
						$Note = $Row.FindName('Note')
						$Note.Text = $Entry.Note
						$Note.Visibility = 'Visible'
					}
				If($Entry.Uri)
					{
						$Go = $Row.FindName('Go')
						$Go.Style = $Dialog.FindResource($(If($Entry.Primary) { 'PrimaryButton' } Else { 'BaseButton' }))
						$Go.Content = $Entry.Button
						$Go.Tag = $Entry.Uri
						$Go.Visibility = 'Visible'
						# Name and help text for screen readers on every button of a row: the text of the button and the sentence of the row.
						[System.Windows.Automation.AutomationProperties]::SetName($Go, "$($Entry.Button)")
						[System.Windows.Automation.AutomationProperties]::SetHelpText($Go, "$($Entry.Value)")
						# selfx:remotehelp starts the same tool as the tile through the same function (Start-SelfXRemoteHelp).
						$Go.Add_Click({ Switch(([string]$this.Tag)) {
							'selfx:ticket' { Show-SelfXTicketDialog }
							'selfx:copilot' { Show-SelfXCopilotDialog }
							'selfx:remotehelp' { Invoke-SelfXHelpRemoteHelp -Note $this.Parent.FindName('Note') }
							'selfx:agent' { Invoke-SelfXHelpAgent -Uri $Support_Agent.Uri -Note $this.Parent.FindName('Note') }
							Default { Open-SelfXUri ([string]$this.Tag) } } })
					}
				If($Entry.Kind -ceq 'Remote') { Set-SelfXHelpRemoteRow -Row $Row -ButtonText "$($Entry.Button)" -Name (Get-SelfXRemoteHelpName $Global:SelfX_RemoteHelp.Tool) }
				[void]$Rows.Children.Add($Row)
			}
		# Support_Mail in the background when the own unit has another address ("Problems with SelfX itself").
		If($Contact.SelfXMail)
			{
				$Dialog.FindName('HelpSelfXLabel').Text = Get-SelfXString 'Support_SelfX_Label' $Tool_Name
				$Dialog.FindName('HelpSelfXValue').Text = $Contact.SelfXMail
				$Dialog.FindName('HelpSelfX').Visibility = 'Visible'
			}
		Set-SelfXProviderView -Dialog $Dialog -TextName 'HelpProviderText' -LinkName 'HelpProviderLink' -PanelName 'HelpProvider'
		[void]$Dialog.ShowDialog()
	}

# Names for screen readers of the two read-only boxes of a row of the help window (B25). A read-only TextBox is an edit field for UI Automation
# and was read as "edit" without a name. The value takes the label of its row; a row without a label gets the general name of a contact
# detail; the note says "Note". The boxes stay boxes, so the text can still be selected and copied.
Function Set-SelfXHelpRowNames
	{
		param($Row, [string]$Label)
		$ValueName = $(If("$Label".Trim()) { "$Label".Trim() } Else { [string](Get-SelfXString 'Help_Value_Name') })
		[System.Windows.Automation.AutomationProperties]::SetName($Row.FindName('Value'), $ValueName)
		[System.Windows.Automation.AutomationProperties]::SetName($Row.FindName('Note'), [string](Get-SelfXString 'Help_Note_Name'))
	}

# Layout of the remote help row (the row template stays the same for every row). The name of the tool makes the button wide, so it
# stands below the sentence, indented by the symbol and its gap, with wrapping text: at 200 % text size the sentence keeps the full
# width and the button is not cut off. The sentence is no value to copy and is the help text of the button: no tab stop of its own.
# The row has no label, so the sentence is named by the remote help tool (-Name) instead of the general "Contact detail".
# Texts only through TextBlock.Text.
Function Set-SelfXHelpRemoteRow
	{
		param($Row, [string]$ButtonText, [string]$Name = '')
		$Go = $Row.FindName('Go')
		[System.Windows.Controls.DockPanel]::SetDock($Go, [System.Windows.Controls.Dock]::Bottom)
		$Go.HorizontalAlignment = 'Left'
		$Go.Margin = [System.Windows.Thickness]::new(28, 8, 0, 0)
		$Go_Text = New-Object System.Windows.Controls.TextBlock
		$Go_Text.Text = $ButtonText
		$Go_Text.TextWrapping = 'Wrap'
		$Go.Content = $Go_Text
		$Value = $Row.FindName('Value')
		$Value.Focusable = $False
		$Value.IsTabStop = $False
		If("$Name".Trim()) { [System.Windows.Automation.AutomationProperties]::SetName($Value, "$Name".Trim()) }
	}

# Rows of the help window in a fixed order: 1. ticket (highlighted, the responsible address as a note below), 2. remote help (quiet line,
# only when the tile is visible: -RemoteTool RemoteHelp or QuickAssist from Get-SelfXRemoteHelpOffer, '' = no row), 3. Copilot Chat,
# then the quiet contacts: 4. hours, 5. phone, 6. e-mail (only without the ticket: with it the address is the note of the ticket row),
# 7. support agent (-AgentAvailable: only with a valid ID; the row has a sentence, never the ID), 8. website. Empty values are left out.
# Kind = Ticket, Remote, Copilot or Contact. Uri = checked link (or selfx:ticket / selfx:remotehelp / selfx:copilot / selfx:agent);
# without it the row has no button. No WPF here (Test-UI.ps1).
Function Get-SelfXHelpEntries
	{
		param(
			[bool]$TicketAvailable, [bool]$CopilotAvailable, [string]$RemoteTool,
			[string]$Mail, [string]$MailUri, [string]$Phone, [string]$Hours,
			[bool]$AgentAvailable, [string]$Website, [string]$WebsiteUri
		)
		$New = { param($Kind, $Glyph, $Label, $Value, $Button, $Uri, $Primary, $Note) [pscustomobject]@{ Kind = $Kind; Glyph = $Glyph; Label = $Label; Value = $Value; Button = $Button; Uri = $Uri; Primary = [bool]$Primary; Note = $Note } }
		$List = New-Object System.Collections.Generic.List[object]
		If($TicketAvailable)
			{
				$Note = $(If("$Mail".Trim()) { Get-SelfXString 'Support_Responsible_Text' "$Mail".Trim() } Else { '' })
				$List.Add((& $New 'Ticket' 0xE7C3 (Get-SelfXString 'Ticket_Row_Label') (Get-SelfXString 'Ticket_Row_Text') (Get-SelfXString 'Ticket_Button') 'selfx:ticket' $True $Note))
			}
		# Only the two known tools; the name in the button is the one of the tile.
		$RemoteName = Get-SelfXRemoteHelpName $RemoteTool
		If($RemoteName) { $List.Add((& $New 'Remote' 0xE8A7 '' (Get-SelfXString 'Support_Remote_Text') (Get-SelfXString 'Support_Remote_Button' $RemoteName) 'selfx:remotehelp' $False '')) }
		If($CopilotAvailable) { $List.Add((& $New 'Copilot' 0xE8F2 (Get-SelfXString 'Copilot_Row_Label') (Get-SelfXString 'Copilot_Row_Text') (Get-SelfXString 'Copilot_Button') 'selfx:copilot' $False $(If($TicketAvailable) { Get-SelfXString 'Copilot_Guide_Row_Hint' } Else { '' }))) }
		If("$Hours".Trim()) { $List.Add((& $New 'Contact' 0xE823 (Get-SelfXString 'Support_Hours_Label') "$Hours".Trim() '' '' $False '')) }
		If("$Phone".Trim()) { $List.Add((& $New 'Contact' 0xE717 (Get-SelfXString 'Support_Phone_Label') "$Phone".Trim() '' '' $False '')) }
		If("$Mail".Trim() -and -not $TicketAvailable) { $List.Add((& $New 'Contact' 0xE715 (Get-SelfXString 'Support_Mail_Label') "$Mail".Trim() (Get-SelfXString 'Support_Mail_Button') $MailUri $False '')) }
		If($AgentAvailable) { $List.Add((& $New 'Contact' 0xE8BD (Get-SelfXString 'Support_Agent_Label') (Get-SelfXString 'Support_Agent_Text') (Get-SelfXString 'Support_Agent_Button') 'selfx:agent' $False '')) }
		If("$Website".Trim() -and $WebsiteUri) { $List.Add((& $New 'Contact' 0xE774 (Get-SelfXString 'Support_Website_Label') "$Website".Trim() (Get-SelfXString 'Support_Website_Button') $WebsiteUri $False '')) }
		# Plain output (no leading comma): the caller collects the rows with @().
		return $List.ToArray()
	}

# "Provided by {0}" with the name of the publisher (Provider_Name) and, with a valid https Provider_Url, a button that opens it. Only TextBlock.Text.
Function Set-SelfXProviderView
	{
		param($Dialog, [string]$TextName, [string]$LinkName, [string]$PanelName)
		If(-not $Provider.Available) { return }
		$Dialog.FindName($TextName).Text = Get-SelfXString 'Provider_Text' $Provider.Name
		If($Provider.Uri)
			{
				$Link = $Dialog.FindName($LinkName)
				$Link.Content = Get-SelfXString 'Provider_Button'
				$Link.Tag = $Provider.Uri
				$Link.Visibility = 'Visible'
				$Link.Add_Click({ Open-SelfXUri ([string]$this.Tag) })
			}
		$Dialog.FindName($PanelName).Visibility = 'Visible'
	}

#******************************************************************************
# Settings dialog: language, theme and tray icon of the user
#******************************************************************************
# R5b (T2): on a terminal server the status icon is offered (and started) only with TerminalServer_Tray = On.
$Show_Tray_Setting = ((Get-SelfXText "Show_Tray_Icon" "True") -eq 'True') -and (Test-SelfXTrayAllowedInMode $Global:SelfX_Environment.Mode (Get-SelfXText "TerminalServer_Tray" ""))
# The user can switch the notifications off only when the administrator allows them (Tray_Notifications).
$Show_Notify_Setting = (Get-SelfXText "Tray_Notifications" "True") -eq 'True'
$Global:SelfX_RestartPage = ''

Function Test-SelfXTrayRunning
	{
		Try { $Mutex = [System.Threading.Mutex]::OpenExisting('Local\SelfX.Tray'); $Mutex.Dispose(); return $True } Catch { return $False }
	}

# Switches the tray icon of the user on (starts it) or off (asks the running icon to close).
Function Set-SelfXTrayEnabled
	{
		param([bool]$Enabled)
		Set-SelfXUserSetting 'TrayIcon' ([int]$Enabled)
		If($Enabled)
			{
				$Tray_Script = Join-Path $Current_Folder 'SelfX_Tray.ps1'
				If((Test-Path -LiteralPath $Tray_Script) -and -not (Test-SelfXTrayRunning))
					{
						# Not in the install folder: the long-running icon would lock it against updates and uninstallation. Through SelfX.exe /tray
						# when it is next to the script (B32: the icon belongs to SelfX.exe), otherwise PowerShell directly.
						$Tray_Launcher = Join-Path $Current_Folder 'SelfX.exe'
						Try
							{
								# The icon stays when this window is closed: it never gets the administrator rights of an elevated window (it opens windows
								# with its own rights). It starts with the token of the desktop of the same user, or not at all.
								If(Test-SelfXElevatedOverDesktop)
									{
										If(-not (Test-Path -LiteralPath $Tray_Launcher -PathType Leaf)) { throw 'SelfX.exe was not found.' }
										([SelfX.SelfXUserStart]::StartAsShellUser($Tray_Launcher, '/tray', $env:SystemRoot, $False)).Dispose()
									}
								ElseIf(Test-Path -LiteralPath $Tray_Launcher -PathType Leaf) { Start-Process -FilePath $Tray_Launcher -ArgumentList '/tray' -WorkingDirectory $env:SystemRoot }
								Else { Start-SelfXHiddenPowerShell -Path $Tray_Script }
							}
						Catch { Write-SelfXLog "Status icon not started ($($_.Exception.GetType().Name))." Warning }
					}
			}
		Else
			{
				# Without a running status icon the signal does not exist: nothing to switch off.
				Try { $Signal = [System.Threading.EventWaitHandle]::OpenExisting('Local\SelfX.Tray.Command'); [void]$Signal.Set(); $Signal.Dispose() }
				Catch { Write-SelfXLog "Status icon not signalled ($($_.Exception.GetType().Name)): it does not run." }
			}
	}

# Entries of the language list: "Automatic (<default language>)" first, then all languages by name.
Function Get-SelfXLanguageChoices
	{
		$Default_Setting = Resolve-SelfXLanguageSetting -ConfigLanguage (Get-SelfXText "Tool_Language" "Auto") -UserLanguage '' -LanguageFolder $Global:SelfX_LanguageFolder
		$Default_Culture = Get-SelfXLanguageFileCulture -LanguageFolder $Global:SelfX_LanguageFolder -Language $Default_Setting
		$Languages = @(Get-SelfXLanguageList -LanguageFolder $Global:SelfX_LanguageFolder)
		$Default_Name = $Default_Culture
		foreach($Language in $Languages) { If($Language.Culture -eq $Default_Culture) { $Default_Name = $Language.Name } }
		$Choices = New-Object System.Collections.Generic.List[object]
		$Choices.Add([pscustomobject]@{ Culture = 'Auto'; Text = (Get-SelfXString 'Settings_Language_Auto' $Default_Name) })
		foreach($Language in $Languages) { $Choices.Add([pscustomobject]@{ Culture = $Language.Culture; Text = $Language.Name }) }
		return $Choices
	}

# Saves the language of the user. SelfX shows its texts in one language, so it restarts itself in the new
# language (same page, size and position); the status icon follows. Returns $True when SelfX restarts.
# Something runs whose result the window would lose on a restart: a System action, "Fix all problems", the part of the user of a repair,
# a user action, or a guided run that runs or waits for its status check.
Function Test-SelfXRunActive
	{
		If($Global:SvcAction_Running -or $Global:FixAll_Active -or $Global:FreeSpace_Active) { return $True }
		If($Global:SelfX_UserRuns -and $Global:SelfX_UserRuns.Count) { return $True }
		return [bool]@(@($Global:SelfX_Flows.Values) | Where-Object { $_ -and ("$($_.State.Phase)" -cin @('Running', 'Checking')) }).Count
	}

Function Set-SelfXUserLanguage
	{
		param([string]$Culture)
		Set-SelfXUserSetting 'Language' $Culture
		Write-SelfXLog "Language chosen by the user: $Culture"
		$Setting = Resolve-SelfXLanguageSetting -ConfigLanguage (Get-SelfXText "Tool_Language" "Auto") -UserLanguage $Culture `
			-AllowUserChoice $Show_Language_Setting -LanguageFolder $Global:SelfX_LanguageFolder
		# Without a running status icon the signal does not exist: it uses the new language at its next start.
		Try { $Signal = [System.Threading.EventWaitHandle]::OpenExisting('Local\SelfX.Tray.Command'); [void]$Signal.Set(); $Signal.Dispose() }
		Catch { Write-SelfXLog "Status icon not signalled ($($_.Exception.GetType().Name)): it does not run." }
		If((Get-SelfXLanguageFileCulture -LanguageFolder $Global:SelfX_LanguageFolder -Language $Setting) -eq $SelfX_UI_Language.Culture) { return $False }
		# A running action would lose its result: the new language is used the next time SelfX opens.
		If(Test-SelfXRunActive) { return $False }
		$Global:SelfX_RestartPage = $(If($Nav_Status.IsChecked) { 'Status' } ElseIf($Nav_Info.IsChecked) { 'SystemInfo' } Else { 'Troubleshooting' })
		return $True
	}

# R1: switches detailed logging of this user on (end time 24 hours ahead in UTC, fixed form of SelfXLog.ps1) or off (value removed).
# The value is written as a text (REG_SZ); an old value of another type is removed first. The log of the window reads it at once.
Function Set-SelfXUserVerbose
	{
		param([bool]$Enabled)
		Remove-SelfXUserSetting $Script:SelfXUserVerboseValue
		If($Enabled)
			{
				$Until = [datetime]::UtcNow.AddHours($Script:SelfXUserVerboseMaxHours).ToString($Script:SelfXDebugTimeFormat, [Globalization.CultureInfo]::InvariantCulture)
				Set-SelfXUserSetting $Script:SelfXUserVerboseValue $Until
			}
		If($Script:SelfXLogState -and $Script:SelfXLogState.PSObject.Properties['DebugChecked']) { $Script:SelfXLogState.DebugChecked = [datetime]::MinValue }
		Write-SelfXLog "Detailed logging of the user switched $(If($Enabled) { 'on for 24 hours' } Else { 'off' }) in the settings."
	}

# R1: the hint below the switch: the end time in the local time of the device while it is on, otherwise what the switch does.
Function Update-SelfXVerboseHint
	{
		param($Dialog)
		If(-not $Dialog) { return }
		$Until = Get-SelfXUserVerboseUntil
		$Dialog.FindName('VerboseSwitch').IsChecked = ($null -ne $Until)
		# R4: User_Verbose_Log_Allowed = 0 in the policy: the switch stays off and greyed out, the hint says why.
		If(-not (Test-SelfXUserVerboseAllowed))
			{
				$Dialog.FindName('VerboseSwitch').IsEnabled = $False
				$Dialog.FindName('VerboseHint').Text = Get-SelfXString 'Policy_Managed_Setting'
				return
			}
		$Dialog.FindName('VerboseHint').Text = $(If($Until) { Get-SelfXString 'Settings_Verbose_Until' ($Until.ToLocalTime().ToString('g')) } Else { Get-SelfXString 'Settings_Verbose_Hint' })
	}

Function Show-SelfXSettingsDialog
	{
		$Dialog = New-SelfXDialog -Title (Get-SelfXString 'Settings_Title') -ContentXaml @'
      <Border Name="PolicyNote" Visibility="Collapsed" Margin="0,0,0,16" Padding="12,8" CornerRadius="{StaticResource RadiusControl}" Background="{DynamicResource SurfaceAlt}"
              BorderBrush="{DynamicResource Stroke}" BorderThickness="1" AutomationProperties.Name="{Binding Text, ElementName=PolicyNoteText}">
        <StackPanel Orientation="Horizontal">
          <TextBlock Style="{StaticResource Glyph}" Text="&#xE72E;" FontSize="15" Margin="0,0,8,0" VerticalAlignment="Top" Foreground="{DynamicResource AccentText}"/>
          <TextBlock Name="PolicyNoteText" TextWrapping="Wrap"/>
        </StackPanel>
      </Border>
      <StackPanel Name="LanguagePanel" Margin="0,0,0,16">
        <StackPanel Orientation="Horizontal" Margin="0,0,0,8">
          <TextBlock Style="{StaticResource Glyph}" Text="&#xE774;" FontSize="15" Margin="0,0,8,0" Foreground="{DynamicResource AccentText}"/>
          <TextBlock Name="LanguageLabel" FontWeight="SemiBold"/>
        </StackPanel>
        <ListBox Name="LanguageList" MaxHeight="190" Background="{DynamicResource SurfaceAlt}" BorderBrush="{DynamicResource Stroke}" BorderThickness="1"
                 Padding="2" ScrollViewer.HorizontalScrollBarVisibility="Disabled" DisplayMemberPath="Text">
          <ListBox.ItemContainerStyle>
            <Style TargetType="ListBoxItem">
              <!-- Name for screen readers (B56): the visible text, not the text of the data object ("@{Culture=en; Text=English}"). -->
              <Setter Property="AutomationProperties.Name" Value="{Binding Text}"/>
              <Setter Property="Cursor" Value="Hand"/>
              <Setter Property="FocusVisualStyle" Value="{StaticResource SelfXFocus}"/>
              <!-- 4 pixels around every language: the list cuts the focus ring at its edge. -->
              <Setter Property="Margin" Value="4"/>
              <Setter Property="Template">
                <Setter.Value>
                  <ControlTemplate TargetType="ListBoxItem">
                    <Border Name="Bd" CornerRadius="{StaticResource RadiusControl}" Padding="10,5" Margin="1" Background="Transparent" MinHeight="{DynamicResource HitMin}">
                      <ContentPresenter Name="Cp" VerticalAlignment="Center" TextElement.Foreground="{DynamicResource TextPrimary}"/>
                    </Border>
                    <ControlTemplate.Triggers>
                      <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="Bd" Property="Background" Value="{DynamicResource HoverBg}"/></Trigger>
                      <Trigger Property="IsSelected" Value="True">
                        <Setter TargetName="Bd" Property="Background" Value="{DynamicResource Accent}"/>
                        <Setter TargetName="Cp" Property="TextElement.Foreground" Value="{DynamicResource AccentFg}"/>
                      </Trigger>
                    </ControlTemplate.Triggers>
                  </ControlTemplate>
                </Setter.Value>
              </Setter>
            </Style>
          </ListBox.ItemContainerStyle>
        </ListBox>
        <TextBlock Name="LanguageHint" Style="{StaticResource SubText}" Margin="0,6,0,0"/>
      </StackPanel>
      <StackPanel Name="ThemePanel" Margin="0,0,0,16">
        <TextBlock Name="ThemeLabel" FontWeight="SemiBold" Margin="0,0,0,8"/>
        <StackPanel Orientation="Horizontal">
          <RadioButton Name="ThemeAuto" Style="{StaticResource Pill}" GroupName="Theme"/>
          <RadioButton Name="ThemeDark" Style="{StaticResource Pill}" GroupName="Theme"/>
          <RadioButton Name="ThemeLight" Style="{StaticResource Pill}" GroupName="Theme"/>
        </StackPanel>
      </StackPanel>
      <StackPanel Name="AccentPanel" Margin="0,0,0,16">
        <TextBlock Name="AccentLabel" FontWeight="SemiBold" Margin="0,0,0,8"/>
        <StackPanel Orientation="Horizontal">
          <RadioButton Name="AccentPink" Style="{StaticResource Pill}" GroupName="Accent"/>
          <RadioButton Name="AccentBlue" Style="{StaticResource Pill}" GroupName="Accent"/>
        </StackPanel>
        <TextBlock Name="AccentHint" Style="{StaticResource SubText}" Margin="0,6,0,0"/>
      </StackPanel>
      <StackPanel Name="TrayPanel">
        <CheckBox Name="TraySwitch" Style="{StaticResource Switch}" AutomationProperties.Name="{Binding Text, ElementName=TrayLabel}"><TextBlock Name="TrayLabel" TextWrapping="Wrap" FontWeight="SemiBold"/></CheckBox>
        <TextBlock Name="TrayHint" Style="{StaticResource SubText}" Margin="50,4,0,0"/>
      </StackPanel>
      <StackPanel Name="NotifyPanel" Margin="0,14,0,0">
        <CheckBox Name="NotifySwitch" Style="{StaticResource Switch}" AutomationProperties.Name="{Binding Text, ElementName=NotifyLabel}"><TextBlock Name="NotifyLabel" TextWrapping="Wrap" FontWeight="SemiBold"/></CheckBox>
        <TextBlock Name="NotifyHint" Style="{StaticResource SubText}" Margin="50,4,0,0"/>
      </StackPanel>
      <StackPanel Name="VerbosePanel" Margin="0,14,0,0">
        <CheckBox Name="VerboseSwitch" Style="{StaticResource Switch}" AutomationProperties.Name="{Binding Text, ElementName=VerboseLabel}"><TextBlock Name="VerboseLabel" TextWrapping="Wrap" FontWeight="SemiBold"/></CheckBox>
        <TextBlock Name="VerboseHint" Style="{StaticResource SubText}" Margin="50,4,0,0" AutomationProperties.LiveSetting="Polite"/>
      </StackPanel>
      <DockPanel Margin="0,20,0,0">
        <Button Name="SettingsClose" DockPanel.Dock="Right" Style="{StaticResource PrimaryButton}" MinWidth="110" IsCancel="True" IsDefault="True"/>
        <Button Name="SettingsAbout" Style="{StaticResource BaseButton}" HorizontalAlignment="Left" AutomationProperties.Name="{Binding Text, ElementName=SettingsAboutText}">
          <StackPanel Orientation="Horizontal">
            <TextBlock Style="{StaticResource Glyph}" Text="&#xE946;" FontSize="14"/>
            <TextBlock Name="SettingsAboutText" Margin="8,0,0,0" TextWrapping="Wrap" VerticalAlignment="Center"/>
          </StackPanel>
        </Button>
      </DockPanel>
'@
		$LanguageList = $Dialog.FindName('LanguageList')
		$Dialog.FindName('LanguageLabel').Text = Get-SelfXString 'Settings_Language_Text'
		$Dialog.FindName('LanguageHint').Text = Get-SelfXString 'Settings_Language_Hint'
		If($Show_Language_Setting)
			{
				$Choices = @(Get-SelfXLanguageChoices)
				$LanguageList.ItemsSource = $Choices
				$Current = [string](Get-SelfXUserSetting 'Language' 'Auto')
				$LanguageList.SelectedItem = $Choices[0]
				foreach($Choice in $Choices) { If($Choice.Culture -eq $Current) { $LanguageList.SelectedItem = $Choice } }
				$LanguageList.Add_Loaded({ If($this.SelectedItem) { $this.ScrollIntoView($this.SelectedItem) } })
				$LanguageList.Add_SelectionChanged({
					$Choice = $this.SelectedItem
					If(-not $Choice) { return }
					# A new language restarts SelfX: the information about SelfX is greyed out, it would not open any more.
					If(Set-SelfXUserLanguage $Choice.Culture) { $Settings = [System.Windows.Window]::GetWindow($this); $Settings.FindName('SettingsAbout').IsEnabled = $False; $Settings.Close() }
					ElseIf(Test-SelfXRunActive) { $Hint = [System.Windows.Window]::GetWindow($this).FindName('LanguageHint'); $Hint.Text = Get-SelfXString 'Settings_Language_Later' }
				})
			}
		Else { $Dialog.FindName('LanguagePanel').Visibility = 'Collapsed' }

		$Dialog.FindName('ThemeLabel').Text = Get-SelfXString 'Settings_Theme_Text'
		$Auto = $Dialog.FindName('ThemeAuto')
		$Dark = $Dialog.FindName('ThemeDark')
		$Light = $Dialog.FindName('ThemeLight')
		$Auto.Content = Get-SelfXString 'Settings_Theme_Auto'
		$Auto.ToolTip = Get-SelfXString 'Settings_Theme_Auto_ToolTip'
		$Dark.Content = Get-SelfXString 'Settings_Theme_Dark'
		$Light.Content = Get-SelfXString 'Settings_Theme_Light'
		$Auto.IsChecked = ($Global:SelfX_ThemeChoice -eq 'Auto')
		$Dark.IsChecked = ($Global:SelfX_ThemeChoice -eq 'Dark')
		$Light.IsChecked = ($Global:SelfX_ThemeChoice -eq 'Light')
		$Auto.Add_Checked({ Set-SelfXTheme 'Auto'; Set-SelfXUserSetting 'Theme' 'Auto'; Write-SelfXLog 'Theme of the user: Auto (as Windows).' })
		$Dark.Add_Checked({ Set-SelfXTheme 'Dark'; Set-SelfXUserSetting 'Theme' 'Dark'; Write-SelfXLog 'Theme of the user: Dark.' })
		$Light.Add_Checked({ Set-SelfXTheme 'Light'; Set-SelfXUserSetting 'Theme' 'Light'; Write-SelfXLog 'Theme of the user: Light.' })
		If(-not $Show_Theme_Setting) { $Dialog.FindName('ThemePanel').Visibility = 'Collapsed' }

		# Color Pink or Blue (part of the appearance, shown with Show_Theme_Button). With a company color the window keeps it; the hint
		# says that the choice then colors the status icon only.
		$Dialog.FindName('AccentLabel').Text = Get-SelfXString 'Settings_Accent_Text'
		$AccentPink = $Dialog.FindName('AccentPink')
		$AccentBlue = $Dialog.FindName('AccentBlue')
		$AccentPink.Content = Get-SelfXString 'Settings_Accent_Pink'
		$AccentBlue.Content = Get-SelfXString 'Settings_Accent_Blue'
		$AccentPink.IsChecked = ($Global:SelfX_AccentChoice.Name -eq 'Pink')
		$AccentBlue.IsChecked = ($Global:SelfX_AccentChoice.Name -eq 'Blue')
		$Dialog.FindName('AccentHint').Text = $(If($Global:SelfX_WindowAccent.Source -in 'Brand', 'ToolColor') { Get-SelfXString 'Settings_Accent_Hint_Brand' } Else { Get-SelfXString 'Settings_Accent_Hint' })
		$AccentPink.Add_Checked({ Set-SelfXUserAccent 'Pink' })
		$AccentBlue.Add_Checked({ Set-SelfXUserAccent 'Blue' })
		If(-not $Show_Theme_Setting) { $Dialog.FindName('AccentPanel').Visibility = 'Collapsed' }

		$Switch = $Dialog.FindName('TraySwitch')
		$Dialog.FindName('TrayLabel').Text = Get-SelfXString 'Settings_Tray_Text'
		$Dialog.FindName('TrayHint').Text = Get-SelfXString 'Settings_Tray_Hint'
		$Switch.IsChecked = ([int](Get-SelfXUserSetting 'TrayIcon' 1) -ne 0)
		$Switch.Add_Click({ Set-SelfXTrayEnabled ([bool]$this.IsChecked) })
		If(-not $Show_Tray_Setting) { $Dialog.FindName('TrayPanel').Visibility = 'Collapsed' }

		# Windows notifications of the status icon about new problems (in addition to the colored icon).
		$Notify = $Dialog.FindName('NotifySwitch')
		$Dialog.FindName('NotifyLabel').Text = Get-SelfXString 'Settings_Notify_Text'
		$Dialog.FindName('NotifyHint').Text = Get-SelfXString 'Settings_Notify_Hint'
		$Notify.IsChecked = ([int](Get-SelfXUserSetting 'TrayNotifications' 1) -ne 0)
		$Notify.IsEnabled = [bool]$Switch.IsChecked
		$Notify.Add_Click({
			Set-SelfXUserSetting 'TrayNotifications' ([int][bool]$this.IsChecked)
			Write-SelfXLog "Notifications switched $(If($this.IsChecked) { 'on' } Else { 'off' }) in the settings."
		})
		# Without the icon there are no notifications: the switch is only active while the icon is shown.
		$Switch.Add_Click({ [System.Windows.Window]::GetWindow($this).FindName('NotifySwitch').IsEnabled = [bool]$this.IsChecked })
		If(-not ($Show_Tray_Setting -and $Show_Notify_Setting)) { $Dialog.FindName('NotifyPanel').Visibility = 'Collapsed' }

		# R1: detailed logging for 24 hours. Only the logs of this user (window, status icon, user actions), which the user can read
		# anyway, get the level Debug; the switch never reaches the service, HKLM or Logs\Runs (an administrator switches the debug mode
		# of the service). Also on a terminal server, with the same rules.
		$Verbose = $Dialog.FindName('VerboseSwitch')
		$Dialog.FindName('VerboseLabel').Text = Get-SelfXString 'Settings_Verbose_Text'
		# R4: settings of the policy (HKLM\SOFTWARE\Policies\SelfX): one note at the top of the settings ("Some settings are managed by your
		# organization") for every applied value of the policy and BlockedActions (R4-R: also Health_*, Network_*, Ticket_Org_*, DebugUntilUtc).
		# The note is read out with its text (AutomationProperties.Name of the border).
		If(Test-SelfXPolicyNoteShown $Global:SelfX_Policy)
			{
				$Dialog.FindName('PolicyNoteText').Text = Get-SelfXString 'Policy_Managed_Note'
				$Dialog.FindName('PolicyNote').Visibility = 'Visible'
			}
		$Verbose.IsChecked = ($null -ne (Get-SelfXUserVerboseUntil))
		Update-SelfXVerboseHint -Dialog $Dialog
		$Verbose.Add_Click({
			Set-SelfXUserVerbose ([bool]$this.IsChecked)
			Update-SelfXVerboseHint -Dialog ([System.Windows.Window]::GetWindow($this))
		})

		# Information about SelfX (formerly a button in the title bar): closes the settings and opens the information.
		$Global:SelfX_OpenAbout = $False
		$About = $Dialog.FindName('SettingsAbout')
		$Dialog.FindName('SettingsAboutText').Text = Get-SelfXString 'About_Button_ToolTip'
		[System.Windows.Automation.AutomationProperties]::SetName($About, (Get-SelfXString 'About_Button_ToolTip'))
		$About.Add_Click({ $Global:SelfX_OpenAbout = $True; [System.Windows.Window]::GetWindow($this).Close() })
		If(-not $Global:SelfX_Show_About) { $About.Visibility = 'Collapsed' }

		$Close = $Dialog.FindName('SettingsClose')
		$Close.Content = Get-SelfXString 'Close_Button_Text'
		$Close.Add_Click({ [System.Windows.Window]::GetWindow($this).Close() })
		[void]$Dialog.ShowDialog()
		If($Global:SelfX_OpenAbout -and -not $Global:SelfX_RestartPage) { Show-SelfXAboutDialog }
		# New language selected: close the window; it is started again after ShowDialog of the main window.
		If($Global:SelfX_RestartPage) { $Form.Close() }
	}

#******************************************************************************
# About dialog
#******************************************************************************
Function Show-SelfXAboutDialog
	{
		$Dialog = New-SelfXDialog -Title $Tool_Name -Width 440 -ContentXaml @'
      <Image Name="AboutLogo" MaxHeight="90" MaxWidth="300" Stretch="Uniform" HorizontalAlignment="Left" Margin="0,0,0,14" Visibility="Collapsed"/>
      <TextBlock Name="AboutVersion" TextWrapping="Wrap"/>
      <DockPanel Name="AboutProvider" Margin="0,10,0,0" Visibility="Collapsed">
        <Button Name="AboutProviderLink" DockPanel.Dock="Right" Style="{StaticResource BaseButton}" VerticalAlignment="Center" Margin="10,0,0,0" Visibility="Collapsed"/>
        <TextBlock Name="AboutProviderText" Style="{StaticResource SubText}" TextWrapping="Wrap" VerticalAlignment="Center"/>
      </DockPanel>
      <Button Name="AboutClose" Style="{StaticResource PrimaryButton}" MinWidth="110" HorizontalAlignment="Right" Margin="0,20,0,0" IsCancel="True" IsDefault="True"/>
'@
		$Logo = $Brand_Logo_Image
		If($Logo -eq $null) { $Logo = Get-SelfXImage -FileName (Get-SelfXText "About_Logo" "logo.png") -BaseFolder $Current_Folder }
		If($Logo -ne $null) { $Image = $Dialog.FindName('AboutLogo'); $Image.Source = $Logo; $Image.Visibility = 'Visible' }
		$Catalog_Version = ([string]$List_Issues_XML.Actions.XML_Version).Trim()
		$Dialog.FindName('AboutVersion').Text = Get-SelfXString 'About_Version_Text' $Tool_Name $Tool_Version $Catalog_Version
		Set-SelfXProviderView -Dialog $Dialog -TextName 'AboutProviderText' -LinkName 'AboutProviderLink' -PanelName 'AboutProvider'
		$Close = $Dialog.FindName('AboutClose')
		$Close.Content = Get-SelfXString 'Close_Button_Text'
		$Close.Add_Click({ [System.Windows.Window]::GetWindow($this).Close() })
		[void]$Dialog.ShowDialog()
	}

# Help and settings at the bottom of the navigation: texts, names for screen readers and visibility. The information about SelfX is a
# button in the settings. R4-R: the settings are always shown: the switch of detailed logging (and the note of the policy) is always part
# of them, also when appearance, status icon and information are switched off.
Function Set-SelfXNavButtons
	{
		$NavTextHelp.Text = Get-SelfXString 'Nav_Help_Text'
		$NavTextSettings.Text = Get-SelfXString 'Settings_Title'
		$Btn_Help.ToolTip = Get-SelfXString 'Support_Button_ToolTip'
		$Btn_Settings.ToolTip = Get-SelfXString 'Settings_Button_ToolTip'
		[System.Windows.Automation.AutomationProperties]::SetName($Btn_Help, $NavTextHelp.Text)
		[System.Windows.Automation.AutomationProperties]::SetName($Btn_Settings, $NavTextSettings.Text)
		$Btn_Help.Visibility = $(If((Get-SelfXText "Show_Support_Button" "True") -eq 'True') { 'Visible' } Else { 'Collapsed' })
		$Global:SelfX_Show_About = (Get-SelfXText "Show_About_Button" "True") -eq 'True'
		$Btn_Settings.Visibility = 'Visible'
	}
$Btn_Help.Add_Click({ Show-SelfXHelpDialog })
$Btn_Settings.Add_Click({ Show-SelfXSettingsDialog })
Set-SelfXNavButtons

#******************************************************************************
# Keyboard and screen readers
#******************************************************************************
# Keyboard focus back to the element that opened a dialog, when it is still shown (after Escape or Cancel the user goes on where he was).
Function Restore-SelfXFocus
	{
		param($Element)
		If(-not ($Element -is [System.Windows.UIElement])) { return }
		If(-not $Element.IsVisible -or -not $Element.IsEnabled) { return }
		Try { [void]$Element.Focus() } Catch { Write-SelfXLog "Keyboard focus not restored: $($_.Exception.GetType().Name)" Warning }
	}

# Tells screen readers that the text of a live region changed (AutomationProperties.LiveSetting="Polite"): they read it out when
# they are not busy. Without an automation client (no screen reader) nothing happens.
Function Send-SelfXLiveRegion
	{
		param($Element)
		If(-not ($Element -is [System.Windows.UIElement])) { return }
		If(-not [System.Windows.Automation.Peers.AutomationPeer]::ListenerExists([System.Windows.Automation.Peers.AutomationEvents]::LiveRegionChanged)) { return }
		Try
			{
				$Peer = [System.Windows.Automation.Peers.UIElementAutomationPeer]::CreatePeerForElement($Element)
				If($Peer) { $Peer.RaiseAutomationEvent([System.Windows.Automation.Peers.AutomationEvents]::LiveRegionChanged) }
			}
		Catch { Write-SelfXLog "Live region not announced: $($_.Exception.GetType().Name)" Warning }
	}
# The message bar, the result of the device status, the state of the system information, the status head of the start page, the hint
# of the search, the verdict of the connection check and the line above the pages ("Running: ..." / "Done: ...", also when the row of
# the solution is on another page) are live regions: every new text is announced.
$Global:SelfX_LiveTextChanged = [System.EventHandler]{ param($Sender) If($Sender.IsVisible -and $Sender.Text) { Send-SelfXLiveRegion $Sender } }
foreach($Live in $InfoBar_Text, $Status_BannerTitle, $SysInfo_Status, $StatusHead_Text, $NoResults_Text, $StatusPointer_Text, $Chain_Verdict, $RunBar_Text)
	{
		[System.ComponentModel.DependencyPropertyDescriptor]::FromProperty([System.Windows.Controls.TextBlock]::TextProperty, [System.Windows.Controls.TextBlock]).AddValueChanged($Live, $Global:SelfX_LiveTextChanged)
	}

# Keyboard shortcuts of the main window: Ctrl+F goes to the search (its text selected), Escape cancels an open confirmation, else empties the
# search while it has the focus, otherwise it closes the message bar, F1 opens "Help and support". Returns the action, or '' for a key the
# window does not handle.
Function Get-SelfXKeyAction
	{
		param([string]$Key, [bool]$Control, [bool]$Alt, [bool]$SearchFocused, [bool]$SearchHasText, [bool]$MessageVisible, [bool]$HelpAvailable, [bool]$ConfirmOpen = $False)
		If(($Key -eq 'F') -and $Control -and -not $Alt) { return 'FocusSearch' }
		If(($Key -eq 'F1') -and -not $Control -and -not $Alt) { return $(If($HelpAvailable) { 'Help' } Else { '' }) }
		If(($Key -eq 'Escape') -and -not $Control -and -not $Alt)
			{
				# An open confirmation of the guided run is cancelled first; the focus goes back to its start button.
				If($ConfirmOpen) { return 'CancelConfirm' }
				If($SearchFocused -and $SearchHasText) { return 'ClearSearch' }
				If($MessageVisible) { return 'CloseMessage' }
			}
		return ''
	}
$Form.Add_PreviewKeyDown({
	param($Sender, $KeyArgs)
	$Modifiers = [System.Windows.Input.Keyboard]::Modifiers
	# F10 and Alt are reported as System keys; they are not handled here.
	$Action = Get-SelfXKeyAction -Key "$($KeyArgs.Key)" -Control ([bool]($Modifiers -band [System.Windows.Input.ModifierKeys]::Control)) -Alt ([bool]($Modifiers -band [System.Windows.Input.ModifierKeys]::Alt)) `
		-SearchFocused $FilterTextBox.IsKeyboardFocusWithin -SearchHasText ([bool]$FilterTextBox.Text) -MessageVisible ($InfoBar.Visibility -eq 'Visible') -HelpAvailable ($Btn_Help.Visibility -eq 'Visible') `
		-ConfirmOpen ([bool]($Global:SelfX_ConfirmKey -or $Global:SelfX_FixAllConfirm))
	Switch($Action)
		{
			'FocusSearch'  { If($Page_Actions.Visibility -ne 'Visible') { Show-SelfXPage 'Troubleshooting' }; [void]$FilterTextBox.Focus(); $FilterTextBox.SelectAll(); $SearchBox.BringIntoView() }
			'ClearSearch'  { $FilterTextBox.Text = '' }
			'CancelConfirm' { If($Global:SelfX_FixAllConfirm) { [void](Close-SelfXFixAllConfirm -Reason Cancel) } Else { Close-SelfXConfirm -Reason Cancel } }
			'CloseMessage' { $msgbar.Clear() }
			'Help'         { Show-SelfXHelpDialog }
			Default        { return }
		}
	$KeyArgs.Handled = $True
})

#******************************************************************************
# Navigation, adaptive layout and window
#******************************************************************************
# One rule for the window and the status icon (SelfXEnvironment.ps1): without the page the icon shows no device status either.
If(-not (Test-SelfXStatusPageShown -View $Global:SelfX_View -ShowStatusPage (Get-SelfXText "Show_Status_Page" "True"))) { $Nav_Status.Visibility = 'Collapsed' }
If((Get-SelfXText "Show_SystemInfo_Tab" "True") -ne 'True') { $Nav_Info.Visibility = 'Collapsed' }

Function Show-SelfXPage
	{
		param([string]$Name)
		If(($Name -eq 'Status') -and ($Nav_Status.Visibility -ne 'Visible')) { $Name = 'Troubleshooting' }
		If(($Name -eq 'SystemInfo') -and ($Nav_Info.Visibility -ne 'Visible')) { $Name = 'Troubleshooting' }
		# Another page closes an open confirmation (nothing is started).
		$Shown = $(If($Page_Status.Visibility -eq 'Visible') { 'Status' } ElseIf($Page_Info.Visibility -eq 'Visible') { 'SystemInfo' } Else { 'Troubleshooting' })
		If($Shown -ne $Name) { Close-SelfXConfirm -Reason Lose; [void](Close-SelfXFixAllConfirm -Reason Lose); Write-SelfXLog "Page: $Shown -> $Name." Debug }
		$Page_Actions.Visibility = $(If($Name -eq 'Status' -or $Name -eq 'SystemInfo') { 'Collapsed' } Else { 'Visible' })
		$Page_Status.Visibility = $(If($Name -eq 'Status') { 'Visible' } Else { 'Collapsed' })
		$Page_Info.Visibility = $(If($Name -eq 'SystemInfo') { 'Visible' } Else { 'Collapsed' })
		Switch($Name)
			{
				'Status'     { $Nav_Status.IsChecked = $True }
				'SystemInfo' { $Nav_Info.IsChecked = $True }
				Default      { $Nav_Actions.IsChecked = $True }
			}
		# The line above the pages follows the page: the row of a running solution may be in view now, or not any more.
		$Form.Dispatcher.BeginInvoke([Action]{ Update-SelfXRunBar }, [System.Windows.Threading.DispatcherPriority]::Loaded) | Out-Null
	}
$Nav_Actions.Add_Checked({ Show-SelfXPage 'Troubleshooting' })
$Nav_Status.Add_Checked({ Show-SelfXPage 'Status' })
$Nav_Info.Add_Checked({ Show-SelfXPage 'SystemInfo' })
$Nav_Actions.ToolTip = $NavText1.Text
$Nav_Status.ToolTip = $NavText2.Text
$Nav_Info.ToolTip = $NavText3.Text

# Width of the navigation. Wide: at least 220 at a text size of 100 %, 280 from 200 %, and at least NeededWidth (the longest word of a text
# with its symbol and padding, Get-SelfXNavNeededWidth), so no word breaks inside itself. Narrow (icons only): 60, wider when the symbol box
# grows with the text size and the buttons need it (NarrowNeededWidth, Get-SelfXNavNarrowNeededWidth).
Function Get-SelfXNavWidth
	{
		param([int]$TextScale = 100, [bool]$Narrow, [double]$NeededWidth = 0, [double]$NarrowNeededWidth = 0)
		$Scale = ConvertTo-SelfXTextScale $TextScale
		If($Narrow) { return [double][Math]::Max([Math]::Max(60, 36 + (Get-SelfXScaledSize -Base $Script:SelfXTypeRamp.IconNavBox -TextScale $Scale)), [Math]::Ceiling($NarrowNeededWidth)) }
		return [double][Math]::Max([Math]::Min(280, 220 + ($Scale - 100) * 0.6), [Math]::Ceiling($NeededWidth))
	}

# Width of the longest word of a text in the font of the element (semi bold, the widest state of a navigation item). WPF breaks a word that
# is wider than the line inside the word; hyphenation does not exist, so the column has to be as wide as this word. Japanese and Chinese
# text without spaces is broken by WPF between characters: its unit is the widest character (text element), not the whole text. Thai has no
# spaces either, but WPF breaks it at any character, also inside a syllable: the unit stays the whole word (remaining risk, the navigation
# then shows only the symbols when the word needs more than 40 % of the window).
Function Get-SelfXLongestWordWidth
	{
		param([System.Windows.Controls.TextBlock]$Element, [string]$Text)
		$Widest = [double]0
		If(-not $Element -or [string]::IsNullOrWhiteSpace($Text)) { return $Widest }
		$Typeface = [System.Windows.Media.Typeface]::new($Element.FontFamily, $Element.FontStyle, [System.Windows.FontWeights]::SemiBold, $Element.FontStretch)
		$PixelsPerDip = [System.Windows.Media.VisualTreeHelper]::GetDpi($Element).PixelsPerDip
		foreach($Word in ($Text -split '\s+'))
			{
				If(-not $Word) { continue }
				$Units = @($Word)
				If($Word -match '^[\u3000-\u30FF\u3400-\u4DBF\u4E00-\u9FFF\uF900-\uFAFF\uFF00-\uFFEF]+$')
					{
						$Units = @()
						$Enumerator = [System.Globalization.StringInfo]::GetTextElementEnumerator($Word)
						while($Enumerator.MoveNext()) { $Units += [string]$Enumerator.Current }
					}
				foreach($Unit in $Units)
					{
						$Formatted = [System.Windows.Media.FormattedText]::new($Unit, [System.Globalization.CultureInfo]::InvariantCulture, [System.Windows.FlowDirection]::LeftToRight,
							$Typeface, $Element.FontSize, [System.Windows.Media.Brushes]::Black, $PixelsPerDip)
						$Widest = [Math]::Max($Widest, $Formatted.WidthIncludingTrailingWhitespace)
					}
			}
		return $Widest
	}

# Width the navigation needs so that no word of its items and buttons breaks inside itself: the longest word plus what surrounds the text
# (margin of the grid, padding, symbol box, gap, the badge of the device status). Buttons that are not shown count nothing.
Function Get-SelfXNavNeededWidth
	{
		param([int]$TextScale = 100)
		$Box = Get-SelfXScaledSize -Base $Script:SelfXTypeRamp.IconNavBox -TextScale $TextScale
		$Symbol = Get-SelfXScaledSize -Base $Script:SelfXTypeRamp.IconNav -TextScale $TextScale
		$Small = Get-SelfXScaledSize -Base $Script:SelfXTypeRamp.IconSmall -TextScale $TextScale
		$Badge = [double]0
		If($NavBadge -and ($NavBadge.Visibility -eq 'Visible')) { $Badge = 8 + [Math]::Max(18, (Get-SelfXLongestWordWidth $NavBadgeText $NavBadgeText.Text) + 10) }
		# The margins mirror the XAML: item = Margin="8,6,8,10" of the grid (16) + Margin 12 and 8 of the content in NavItem (20) + symbol box + gap Margin="12,0,0,0"
		# (12); button = the same 16 + Padding left and right (28 for Ticket, Copilot and Wiki, 24 for Send logs, Help and Settings) + border 2 + symbol + gap
		# Margin="10,0,0,0" (10). Test-UI measures the result.
		$Rows = @(
			@($NavText1, $null, (48 + $Box)), @($NavText2, $null, (48 + $Box + $Badge)), @($NavText3, $null, (48 + $Box)),
			@($NavText5, $Btn_Ticket, (16 + 28 + 2 + $Symbol + 10)), @($NavText6, $Btn_Copilot, (16 + 28 + 2 + $Symbol + 10)), @($NavText7, $Btn_Wiki, (16 + 28 + 2 + $Symbol + 10)),
			@($NavText4, $Btn_SendLogs, (16 + 24 + 2 + $Small + 10)),
			@($NavTextHelp, $Btn_Help, (16 + 24 + 2 + $Box + 10)), @($NavTextSettings, $Btn_Settings, (16 + 24 + 2 + $Box + 10)))
		$Needed = [double]0
		foreach($Row in $Rows)
			{
				If(-not $Row[0]) { continue }
				If($Row[1] -and ($Row[1].Visibility -ne 'Visible')) { continue }
				# 4 pixels of reserve for rounding of the layout.
				$Needed = [Math]::Max($Needed, (Get-SelfXLongestWordWidth $Row[0] $Row[0].Text) + $Row[2] + 4)
			}
		return $Needed
	}

# Width the narrow navigation (icons only) needs so that the whole symbol of every shown button is visible: margin of the grid 16, padding,
# border 2 and the symbol (Help and Settings: padding 12 and the symbol box; Ticket, Copilot, Wiki: padding 14; Send logs: padding 12 and the
# small symbol). The items of the navigation need 36 and the box (Get-SelfXNavWidth). Buttons that are not shown count nothing.
Function Get-SelfXNavNarrowNeededWidth
	{
		param([int]$TextScale = 100)
		$Box = Get-SelfXScaledSize -Base $Script:SelfXTypeRamp.IconNavBox -TextScale $TextScale
		$Symbol = Get-SelfXScaledSize -Base $Script:SelfXTypeRamp.IconNav -TextScale $TextScale
		$Small = Get-SelfXScaledSize -Base $Script:SelfXTypeRamp.IconSmall -TextScale $TextScale
		$Rows = @(
			@($Btn_Ticket, (16 + 28 + 2 + $Symbol)), @($Btn_Copilot, (16 + 28 + 2 + $Symbol)), @($Btn_Wiki, (16 + 28 + 2 + $Symbol)),
			@($Btn_SendLogs, (16 + 24 + 2 + $Small)), @($Btn_Help, (16 + 24 + 2 + $Box)), @($Btn_Settings, (16 + 24 + 2 + $Box)))
		$Needed = [double]0
		foreach($Row in $Rows)
			{
				If(-not $Row[0]) { continue }
				If($Row[0].Visibility -ne 'Visible') { continue }
				$Needed = [Math]::Max($Needed, $Row[1])
			}
		return $Needed
	}
# Below 900 pixels, or when the navigation would take more than 40 % of the window, it shows only icons; cards reflow into 1-3 columns of
# the available width.
Function Update-SelfXLayout
	{
		$Needed = Get-SelfXNavNeededWidth -TextScale $Global:SelfX_TextScale
		$Narrow = ($Form.ActualWidth -lt 900) -or ($Needed -gt 0.4 * $Form.ActualWidth)
		$NavColumn.Width = [System.Windows.GridLength]::new((Get-SelfXNavWidth -TextScale $Global:SelfX_TextScale -Narrow $Narrow -NeededWidth $Needed -NarrowNeededWidth (Get-SelfXNavNarrowNeededWidth -TextScale $Global:SelfX_TextScale)))
		foreach($Element in $NavText1, $NavText2, $NavText3, $NavText4, $NavText5, $NavText6, $NavText7, $NavTextHelp, $NavTextSettings, $ServiceText) { $Element.Visibility = $(If($Narrow) { 'Collapsed' } Else { 'Visible' }) }
		If($Brand_Logo_Image -ne $null) { $Brand_Logo.Visibility = $(If($Narrow) { 'Collapsed' } Else { 'Visible' }) }
		# Badge: wide = right of the text. Narrow = below the symbol, centered in the item; the side margins take back the content
		# margin of NavItem (12 left, 8 right), so the badge may use the whole item width and is never cut off (also at 225 % text size).
		[System.Windows.Controls.DockPanel]::SetDock($NavBadge, $(If($Narrow) { [System.Windows.Controls.Dock]::Bottom } Else { [System.Windows.Controls.Dock]::Right }))
		$NavBadge.HorizontalAlignment = $(If($Narrow) { 'Center' } Else { 'Stretch' })
		$NavBadge.Margin = $(If($Narrow) { [System.Windows.Thickness]::new(-12, 4, -8, 0) } Else { [System.Windows.Thickness]::new(8, 0, 0, 0) })
	}
Function Update-SelfXCards
	{
		$Width = $StatusCards.ActualWidth
		If($Width -gt 0)
			{
				$Columns = $(If($Width -ge 900) { 3 } ElseIf($Width -ge 500) { 2 } Else { 1 })
				$Form.Resources['StatusCardWidth'] = [double][Math]::Floor(($Width - 14 * $Columns) / $Columns)
			}
		$Width = $InfoCards.ActualWidth
		If($Width -gt 0)
			{
				$Columns = $(If($Width -ge 720) { 2 } Else { 1 })
				$Form.Resources['InfoCardWidth'] = [double][Math]::Floor(($Width - 14 * $Columns) / $Columns)
			}
	}
$Form.Add_SizeChanged({ Update-SelfXLayout })
$StatusCards.Add_SizeChanged({ Update-SelfXCards })
$InfoCards.Add_SizeChanged({ Update-SelfXCards })

# Minimize, maximize and close are drawn by Windows. Maximized, the window reaches beyond each edge of the screen (frame of Windows):
# Update-SelfXTitleBar gives the root a margin of that overhang and measures the title bar again, after Windows moved the window.
$Form.Add_StateChanged({
	$Form.Dispatcher.BeginInvoke([Action]{ Update-SelfXTitleBar }, [System.Windows.Threading.DispatcherPriority]::Loaded) | Out-Null
})

# Window size and position of the user (only restored when they are on a connected screen)
$Saved_Width = [double](Get-SelfXUserSetting 'WindowWidth' 0)
$Saved_Height = [double](Get-SelfXUserSetting 'WindowHeight' 0)
$Saved_Left = [double](Get-SelfXUserSetting 'WindowLeft' -100000)
$Saved_Top = [double](Get-SelfXUserSetting 'WindowTop' -100000)
If(($Saved_Width -ge $Form.MinWidth) -and ($Saved_Height -ge $Form.MinHeight))
	{
		$Form.Width = $Saved_Width
		$Form.Height = $Saved_Height
		$Screen_Left = [System.Windows.SystemParameters]::VirtualScreenLeft
		$Screen_Top = [System.Windows.SystemParameters]::VirtualScreenTop
		If(($Saved_Left -ge $Screen_Left) -and ($Saved_Top -ge $Screen_Top) -and
			(($Saved_Left + 100) -le ($Screen_Left + [System.Windows.SystemParameters]::VirtualScreenWidth)) -and
			(($Saved_Top + 100) -le ($Screen_Top + [System.Windows.SystemParameters]::VirtualScreenHeight)))
			{
				$Form.WindowStartupLocation = 'Manual'
				$Form.Left = $Saved_Left
				$Form.Top = $Saved_Top
			}
	}
If([int](Get-SelfXUserSetting 'WindowMaximized' 0)) { $Form.WindowState = 'Maximized' }
# Size and position of the window in device independent units for the next start. After a change of the display scaling WPF reports
# RestoreBounds with an old DPI ratio (measured: 1475 x 997 at 150 % for a window of 1106 x 747, B34): then a normal window is saved
# from its real pixels and the current DPI (Get-SelfXWindowBoundsDip), and the size of a maximized window is not saved at all.
Function Get-SelfXClosingBounds
	{
		If(-not $Global:SelfX_DpiChangedWhileOpen) { return $Form.RestoreBounds }
		If($Form.WindowState -ne 'Normal') { return [System.Windows.Rect]::Empty }
		Try
			{
				$Client = Get-SelfXClientSize -Handle $Global:SelfX_Hwnd
				$Origin = $Form.PointToScreen([System.Windows.Point]::new(0, 0))
				$Dpi = [int][Math]::Round([System.Windows.Media.VisualTreeHelper]::GetDpi($Form).PixelsPerInchX)
				If($Client)
					{
						$Dip = Get-SelfXWindowBoundsDip -LeftPx $Origin.X -TopPx $Origin.Y -WidthPx $Client.Width -HeightPx $Client.Height -Dpi $Dpi
						If($Dip) { return [System.Windows.Rect]::new($Dip.Left, $Dip.Top, $Dip.Width, $Dip.Height) }
					}
			}
		Catch { Write-SelfXLog "Window size after a change of the display scaling not read ($($_.Exception.GetType().Name)): the saved size stays." Warning }
		return [System.Windows.Rect]::Empty
	}
$Form.Add_Closing({
	$Bounds = Get-SelfXClosingBounds
	If(-not $Bounds.IsEmpty)
		{
			Set-SelfXUserSetting 'WindowWidth' ([int]$Bounds.Width)
			Set-SelfXUserSetting 'WindowHeight' ([int]$Bounds.Height)
			Set-SelfXUserSetting 'WindowLeft' ([int]$Bounds.Left)
			Set-SelfXUserSetting 'WindowTop' ([int]$Bounds.Top)
		}
	Set-SelfXUserSetting 'WindowMaximized' ([int]($Form.WindowState -eq 'Maximized'))
	Remove-SelfXUserSetting 'WindowProcessId'
	Remove-SelfXUserSetting 'WindowProcessStart'
	$Status_Refresh_Timer.Stop()
	$Health_Full_Timer.Stop()
	$Show_Request_Timer.Stop()
	$Theme_Timer.Stop()
	# B66: a Copilot text that still waits for its timer is emptied now (only with the marker of that copy; never read or logged).
	[void](Clear-SelfXClipboardOnClose)
	Write-SelfXLog 'SelfX closed.'
})

# Request of a second start (value ShowPage of the user, written by Self_X.ps1 of the second start): read once and removed, so it
# never acts again (B33).
Function Receive-SelfXPageRequest
	{
		$Name = [string](Get-SelfXUserSetting 'ShowPage' '')
		If(-not $Name) { return 'Activate' }
		Remove-SelfXUserSetting 'ShowPage'
		return $Name
	}

# Requests of a second start (shortcut or tray icon) and of -Page SendLogs: show the page (Get-SelfXPageRequestAction). "Send logs" opens
# its confirmation in the list of solutions; a second request keeps an open confirmation and shows it again (B33: going over the system
# information first closed it and opened it again).
Function Invoke-SelfXPageRequest
	{
		param([string]$Name)
		$Key = $(If($Global:SysInfo_SendLogs_Action) { Get-SelfXActionKey $Global:SysInfo_SendLogs_Action } Else { '' })
		$Flow = $(If($Key) { $Global:SelfX_Flows[$Key] } Else { $null })
		$Plan = Get-SelfXPageRequestAction -Name $Name -SendLogsKey $Key -ConfirmKey "$Global:SelfX_ConfirmKey" -SendLogsPhase $(If($Flow) { "$($Flow.State.Phase)" } Else { '' })
		Switch($Plan.Action)
			{
				'Page'          { Show-SelfXPage $Plan.Page }
				'OpenSendLogs'  { Run_Remediation -rowObj $Global:SysInfo_SendLogs_Action }
				'RevealConfirm' { Set-SelfXFlowFocus -Key $Key -Target 'ConfirmText' -Announce $False }
				'ShowRow'       { Show-SelfXFlowRow $Key }
			}
		If($Plan.Action -ne 'None') { Write-SelfXLog ("Request of a second start: $($Plan.Action) $($Plan.Page)").TrimEnd() }
	}
$Show_Request_Timer = New-Object System.Windows.Threading.DispatcherTimer
$Show_Request_Timer.Interval = [TimeSpan]::FromMilliseconds(400)
$Show_Request_Timer.Add_Tick({
	If(-not $Global:SelfX_ShowEvent.WaitOne(0)) { return }
	If($Form.WindowState -eq 'Minimized') { $Form.WindowState = 'Normal' }
	[void]$Form.Activate()
	$Form.Topmost = $True
	$Form.Topmost = $False
	Invoke-SelfXPageRequest (Receive-SelfXPageRequest)
})

If((Get-SelfXText "Show_Reboot_Warning" "True") -eq 'True') { $msgbar.SetInformationAlert((Get-SelfXString 'Reboot_Alert')) }

Update-SelfXStatusView
Show-SysInfoItems
Set-SysInfoBusy $False
Update-SelfXServiceStatus
Update-SelfXFlowView
Show-SelfXPage $(If($Page -in @('Status', 'SystemInfo')) { $Page } Else { 'Troubleshooting' })

$Form.Add_ContentRendered({
	# B57, measured on Windows 11 26H2 (build 26300): started hidden (by the status icon or SelfX.exe), WPF shows the window without activating
	# it, also when the process may set the foreground window; it then has no taskbar button and no keyboard focus. It activates itself once
	# here. Without the right to come to the front Windows only flashes its taskbar button (SetForegroundWindow, Microsoft Learn).
	If(-not $Form.IsActive) { Write-SelfXLog "Window brought to the front at the start: $($Form.Activate())." }
	Update-SelfXLayout
	# Status and information are loaded in the background; the cached values are already shown.
	[void](Start-SelfXHealthJob -Mode Cached)
	Start-SysInfoCollection
	$Status_Refresh_Timer.Start()
	$Show_Request_Timer.Start()
	# Right after the installation the tray icon starts only at the next sign-in; opening SelfX starts it now.
	If($Show_Tray_Setting -and ([int](Get-SelfXUserSetting 'TrayIcon' 1) -ne 0) -and -not (Test-SelfXTrayRunning)) { Set-SelfXTrayEnabled $True }
	If($Page -eq 'SendLogs') { Invoke-SelfXPageRequest 'SendLogs' }
})

# An error of WPF while it draws or animates (an animation that cannot start) never closes the window: the action of the user has
# started and its result must stay visible. Only errors of the animation system are handled; every other error ends the window as before.
$Form.Dispatcher.Add_UnhandledException({ param($Sender, $DisplayError) [void](Invoke-SelfXDisplayErrorGuard -ErrorArgs $DisplayError) })

# B66: also when the window ends with an error (an exception leaves ShowDialog), a waiting Copilot text is emptied; after a normal
# closing nothing is waiting any more and the call does nothing.
Try { [void]$Form.ShowDialog() }
Finally { [void](Clear-SelfXClipboardOnClose) }

# Language changed in the settings: start SelfX again in the new language on the same page.
If($Global:SelfX_RestartPage)
	{
		Write-SelfXLog "SelfX starts again in the new language (page $Global:SelfX_RestartPage)."
		Try { $Global:SelfX_GuiMutex.ReleaseMutex() } Catch { Write-SelfXLog "Window lock not released ($($_.Exception.GetType().Name))." Warning }
		Try { Start-SelfXHiddenPowerShell -Path (Join-Path $Current_Folder 'Self_X.ps1') -Arguments "-Page $Global:SelfX_RestartPage" }
		Catch { Write-SelfXLog "SelfX not started again in the new language ($($_.Exception.GetType().Name))." Warning }
	}

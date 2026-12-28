# SelfX Service User Manual

**English** | [Deutsch](de/User-Manual.md)

SelfX Service helps you solve common problems on your computer yourself. Before you call or write to the
support team, you can try it here. Your support team decides which solutions are available.

![Troubleshooting page in the light design](images/selfx-home-light-pink-en.png)

## Contents

1. [Open SelfX](#open-selfx)
2. [The interface](#the-interface)
3. [Solve a problem](#solve-a-problem)
4. [Device status](#device-status)
5. [System information](#system-information)
6. [Contact support and send logs](#contact-support-and-send-logs)
7. [The SelfX icon next to the clock](#the-selfx-icon-next-to-the-clock)
8. [Settings: language and design](#settings-language-and-design)
9. [Important notes](#important-notes)

## Open SelfX

Start **SelfX** from the desktop icon, from the Start menu or from the SelfX icon next to the clock.
You do not need administrator rights for this.

You can resize and maximize the window. SelfX remembers the size. If SelfX is already open, the window
comes to the front.

## The interface

The bar on the left has three areas:

| Area | What you find there |
|---|---|
| **Troubleshooting** | Solutions for common problems |
| **Device status** | Checks of your device, for example disk space or updates. The number shows how many points need your attention. |
| **System information** | Details about your device that the support team often needs |

If the option is on for the device, the bar also shows the **Company wiki** button. It opens your company's wiki in the web browser.

SelfX uses calm colors, large buttons and a hint at the top that shows the steps:
**Select problem – Confirm – Done**. There is a light and a dark design. By default SelfX follows
Windows.

![Troubleshooting page in the dark design with the blue color](images/selfx-home-dark-blue-en.png)

Move the mouse over a button to see what it does. **Nothing happens without your confirmation.**

### Keyboard and accessibility

You can use SelfX without a mouse. **Tab** moves to the next button, **Enter** or **Space** presses it. A dark or light
frame shows where you are.

| Key | What it does |
|---|---|
| **Ctrl+F** | Goes to the search |
| **Esc** | Empties the search. Otherwise it closes the message at the bottom or a window |
| **F1** | Opens *Help and support* |

In a confirmation **Enter** alone does not start anything. Press the button with **Tab** first.

SelfX follows these Windows settings: **Text size** (Settings > Accessibility > Text size), the **contrast themes** and
**Animation effects**. With a larger text size the navigation and its symbols grow with the text, and no word is broken in the middle. Screen readers such as Narrator read the buttons and the results. Every button names its solution (for example *Teams: start*), and list items of the device status are read with their state (for example *BitLocker (C:): Error*).

## Solve a problem

1. Open **Troubleshooting**.
2. Under **What is not working?** type into the search field what happens, for example *Teams* or *teams sound*.
   With several words SelfX shows the solutions that fit all of them. If there are none, it shows the solutions that fit some of the
   words and says so; *Help and support* is offered there too. Very common words such as *not* or *is* do not count, and solutions
   with rarer words come first. Or click one of the **common problems**
   below it, for example *Teams will not start*: it only puts its text into the search and starts nothing.
   If SelfX finds nothing, it says so: try another word, clear the search or open *Help and support*. If the
   problem is solved on the **Device status** page (for example *Disk full*), SelfX shows a button to go there.
   The solution count reads “No matching solution found.” when nothing fits and “1 action available” with one hit; the advice
   (try another word) comes from the hint of the search.
3. Click **What does this solution do?** to read in the row what the solution does and why it helps.
4. Click **Start**. A short confirmation opens in the row: what happens, what stays, what can be lost and how long
   it takes. Nothing happens until you click **Yes, …** (the button names the solution). **Cancel** or Esc closes it.
   Only one confirmation is open at a time; typing in the search or changing the page closes it as well.

At the top of the page one sentence tells you how your device is doing, for example *Your device is fine* or
*I found 2 things that I can fix*. When there is something to do, **Have a look now** opens the device status.
If SelfX cannot reach its service, the sentence says *I cannot get the device status right now* and the number next to
*Device status* disappears; as soon as the service answers again, the real state is shown. A result that is older
than a few check intervals starts with its time, for example *As of 10:15: …*; the banner on the *Device status* page does the same.
On a terminal server this sentence is neutral, because there is no device status.

The list shows the simple solutions first. **Show more solutions** below the list shows more specific
solutions for single problems; **Show fewer solutions** hides them again. The search always finds all of them.
One solution often helps with several problems. It is in the list only once. When you search for one of these problems, for
example *teams camera*, the solution says **Also for:** and names it. **What does this solution do?** shows all of them.

While a solution runs, the row shows its steps: **Confirmed**, **Running** (with the time so far and how long it
usually takes), **I am checking the result** (only when SelfX checks the device status afterwards) and **Result**.
There are no percentages, because SelfX cannot know them. A solution with a shield runs to the end once it has
started and cannot be stopped; SelfX says so before you confirm. You can keep working and also change the page:
a line at the top shows **Running: …** or **Done: …** with **Show**; the symbol beside **Done** shows how it went.
While a question is open in one row, the other start buttons are locked; their tooltip says
*Answer the open question first.*

The result stays in the row: **That worked**, **Partly done**, **That did not work**, **That took too long**,
**Something else is running right now**, **Not possible right now**, **Not needed any more** or **Page opened**. When it did not
work, **Create a ticket** is the first next step (on a client also **Not solved? Ask Copilot**) and
**Try again** opens the confirmation again. After a failure or a time-out the row shows a **run ID**. It is a short code for exactly
this attempt; give it to the support team and they find it at once. A ticket that you open from this result (also through
**Not solved? Ask Copilot**) already carries it, with the name of the solution. If SelfX could not start the solution at all (for example because
another solution runs or another person is signed in), it says **I changed nothing.** **Try again** on the device
status appears only when the repair can start right now; otherwise the card shows why it cannot.

![Result of a solution: That worked, with the steps confirmed, running and result](images/selfx-result-success-en.png)

**Did that help?** After most solutions from the list that worked, SelfX asks whether your problem is gone:

- **Yes:** done.
- **No:** SelfX says what it can try next, if there is one. **Show next solution** opens its question; nothing starts before you
  confirm it. When there is no further solution, **Create a ticket** is the next step.

You do not have to answer. SelfX remembers what you tried only until you close the window. Nobody sees it unless you send a ticket.

![Result of a solution: That did not work, with the error code and the buttons Create ticket and Try again](images/selfx-result-failed-en.png)

**Free up space** on the device status page shows the free space before and now as two bars and how much was
freed. With the connection check switched on, **System information** shows the chain **Local → Internet →
Microsoft → Company** with one sentence per step and the answer to **Can I reach everything?** If your company
switched it on, the last step **Network drives** shows whether the servers of your drives (for example H:) can be
reached. SelfX does not open your files for that.

SelfX writes in short sentences. In German it addresses you as "du".

**Solutions that open a web page (account, sign-in, out-of-office reply):** They only open a web page and change nothing on your device.

- **Forgot or expired password:** opens the page where you can reset your password yourself.
- **Manage sign-in methods:** opens the security info of your account, for example to add a new phone number or authenticator app.
- **Teams, Outlook or OneDrive keep asking you to sign in** (only on a device that is connected to your work account): checks your sign-in in Windows. If it is old, SelfX asks you to lock the PC with Windows+L, wait one minute and unlock it again. If the programs still ask, start the solution again; then SelfX repairs the sign-in package of Windows. Your files, your password and your PIN stay unchanged.
- **Set up your out-of-office reply:** opens the page for the automatic replies of your mailbox, for example before your vacation. You
  sign in with your work account and switch the reply on yourself. SelfX sees neither your sign-in nor your text. In classic Outlook
  this also works with *File* > *Automatic Replies*. You see this solution only when your company set it up.

**Solutions that open a page of the Windows settings:** After you confirm, SelfX opens the right page of the Windows settings and tells
you what to do there. SelfX changes nothing itself. The result says **Page opened**, because only you can see whether it helped.
If the page is missing and Windows shows the start page of the settings instead, your IT has blocked it: open *Help and support*.
Your company decides which of these pages you can use.

- **The microphone does not work:** switch on access to the microphone, also for apps and desktop apps. Check the mute switch on your headset or device.
- **The camera does not work in apps or the browser:** switch on access to the camera, also for apps and desktop apps. Check whether your camera has a cover or a switch. For the camera in Teams there is a solution of its own.
- **A Bluetooth device does not connect:** switch Bluetooth on. If the device still does not connect, remove it and connect it again.
- **The scanner is missing or not found:** choose *Add device* and wait until Windows finds your scanner.
- **A second monitor is not detected:** check the cable and the input of the monitor. Press Windows+P. On the page, open *Multiple displays* and choose *Detect*.
- **Forgot your PIN, or fingerprint or face does not work:** for the PIN, choose *I forgot my PIN*. Windows asks you to sign in and to confirm a second time. SelfX does not see or delete anything.

These solutions are not offered on a terminal server.

**More examples:**

- **An app is not on your device:** SelfX does not pretend. For Teams, Word, Excel, classic Outlook, Chrome, Firefox, OneDrive and the Office license the window shows *Not needed any more* and says that the app is not installed. Nothing was changed.
- **The keyboard types wrong characters** (for example Y and Z are swapped): sets your keyboard back to the language of your Windows. Other keyboards stay installed. Often Windows+Space or Alt+Shift switched the keyboard by accident; Windows+Space also switches back. A program that was already open may take the keyboard only after you switch to its window. If your IT has set the keyboard, SelfX changes nothing and says so. This only fixes the layout: if keys do not work at all, contact the support team.
- **The printer does not print or a print job is stuck:** deletes all waiting print jobs of this device, also those of other users, and restarts the print service. Then print your document again. If it still does not print, check paper, toner and the connection of the printer or contact the support team. If your IT switched the print service off, SelfX changes nothing and says so.
- **Citrix Workspace does not respond or does not show your apps:** restarts the Citrix Workspace app of your user account. Application and desktop sessions that are already open are not ended.
- **A program window is outside the screen:** moves windows of your user account that you can no longer see (for example after a monitor was disconnected) to the main screen. Nothing is closed.
- **Excel opens every file in the same window:** starts a second, independent Excel instance, so that you can compare two workbooks on two screens. Nothing is closed or changed.

**Solutions with a shield** need administrator rights. SelfX runs them through its local service, so you
do not need an administrator account. Only one such solution runs at a time.

**If another person is signed in** on the same device (for example on a shared PC), SelfX does not run
solutions that would disturb that person. These include the restart, updates, the disk check, the
restart of network adapters and deleting the waiting print jobs. SelfX tells you so. Try again later or ask the support team.

**At the bottom left** you see whether the SelfX service is running (green dot). With a red dot, solutions
with a shield are locked with the line *Not possible right now: SelfX service is not running*, and the device
status is not available. Restart your computer or contact the support team.

## Device status

The **Device status** area shows one card for each check. These include company management, Microsoft
Defender, compliance, apps, disk space, BitLocker, the Secure Boot certificates, a pending restart, updates and Windows search. Problems are at the top.

| Color | Meaning |
|---|---|
| Green (**OK**) | Everything is fine. |
| Yellow (**Pending**) | Something should be done soon, for example updates. This is a warning, not an error. |
| Red (**Error**) | There is a problem. The text on the card says what; if SelfX does not know the cause, the card refers to *System information*. |
| Grey (**Unknown**) | SelfX cannot tell. This does **not** mean that everything is fine. |

The text on a card is a short sentence in your language, for example *Drive C: is not encrypted.* or *No restart
needed.* If SelfX cannot read a value, the card says so in a neutral sentence. The technical values are in *System
information*.

SelfX checks the status in the background, usually every 15 minutes. On battery the check pauses. The line
under the title shows when the last check ran.

**What the buttons on the cards do:**

- **Fix** (wrench): repairs the problem automatically. Save your work first, confirm and wait. This can take
  several minutes. Afterwards SelfX checks the status again. The button appears only if your support team
  has prepared a repair. For example for **Updates to install**: SelfX searches, downloads and installs
  updates.
- **Restart now** (for **Pending restart**): restarts the computer so that updates can finish. Save your work
  and close all programs first. After your confirmation the restart starts after about 30 seconds. **Cancel**
  changes nothing. *Fix all problems* **never** restarts the computer.
- **Retry** (for **Company apps**): a company app could not be installed, or its download has not continued
  for a long time. Choose the app; with only one app, SelfX asks once. SelfX starts the installation of this
  app again at once. Installations that are running pause briefly. You can follow the progress in the
  company portal. If the app needs no new attempt any more (it is installed now), SelfX says so and changes
  nothing. If it fails again, send the logs to support.
  For known error codes the card says in one sentence what went wrong and what you can do (for example
  restart the device or free up disk space).
- **Rebuild search** (for **Windows search**, only when the search uses an unusually large amount of memory):
  rebuilds the index of Windows search. Your files and mails stay as they are. Afterwards the search in the
  Start menu, Explorer and Outlook does not find everything for a while, sometimes for a few hours; the card
  shows *Pending* until the search is done. Connect the device to power first. You can start it again only
  after a few days. **Cancel** or Escape changes nothing. *Fix all problems* never does this. If Explorer
  hangs only in OneDrive folders, look at this card first.
- **Arrow** on a card (*Check only this item again*): checks only this status again. At the top: checks everything again.
- **Fix all problems**: asks first, in a question under the banner. It lists the repairs with what each one does, names
  consequences only for a repair that has them, and names repairs that are not possible right now with the reason.
  **Yes, fix … problems** runs the repairs one after another; **Cancel** or Escape changes nothing.
- A **Fix** button that is grey, with a lock and *Not possible right now: …* above it, cannot be used right now, for example because the device runs on battery or the search is still building its index. The note says why and what to do. Such a repair is never part of **Fix all problems**.
- A button with *opens the Settings* below its name (for example **Open Windows Update**) changes nothing itself: it opens a page of the Windows Settings app.

**Examples:**

- **Pending restart (red):** click **Restart now** or restart the computer yourself.
- **Updates to install (yellow):** click **Open Windows Update** and install the updates there. Or open **Settings > Windows Update** yourself.
  If the card says that an update could not be installed several times, restart the computer and try again. If it fails again, contact
  your support. A ticket from SelfX already contains the update and the error code.

## System information

The **System information** area shows details about device, Windows, user, management and network. The
last values appear at once and are updated in the background.

- **Double-click** a row to copy its value.
- The buttons at the top update the details, copy everything or save it as a file.
- Under the details you find **Tools**:
  - Synchronize Intune: re-sync the device management.
  - Check compliance.
  - Open the company portal.
  - **Remote support**: starts **Remote Help** if it is installed on your device. Otherwise it starts
    Quick Assist. A person from support can then see your screen, but only with your consent.
  - Collect the device management logs.
  - Send the device logs to support.

If the Citrix Workspace app is installed, its version appears under **Device**.

![System information page with the connection chain and device data, light appearance, blue accent](images/selfx-system-information-en.png)

The details contain your device name, your user name and network addresses. Share them only with your
support team.

## Contact support and send logs

SelfX offers two ways to reach the support team.

**Show contact details:** Click **?** at the top right. You will find support hours, phone number, e-mail
address and website. Buttons open an e-mail or the website directly.

If your company has a support agent, you also see **Support agent**. Click **Open agent** and describe your problem there. The agent is
an automatic assistant, not a person. It passes your request on to the support. Then the support contacts you.

![Help dialog with sample support contacts](images/selfx-help-en.png)

**Report a problem (ticket by e-mail):** If this function is switched on, the help dialog shows the row
**Report a problem**. Here is how it works:

1. Click **Create ticket** and describe the problem.
2. SelfX adds the details about your device automatically. You cannot deselect them.
3. If you tried solutions since you opened SelfX, the dialog lists them, with their run IDs. The support then does not have to ask for them.
   Switch off **Include what I have tried so far** if you do not want to send them.
4. You see the e-mail before it is sent. The recipient is shown in the dialog.
5. You send the e-mail yourself. **SelfX never sends anything by itself.**

With classic Outlook the file with all details is already attached. With another mail program (for example the new
Outlook) the e-mail has no attachment yet: SelfX opens the folder *Downloads › SelfX Reports* with the file selected.
Drag the file into the e-mail or attach it. If the text was too long for your mail program, a note at the end of the
e-mail says so; the file still has everything. When you create the next ticket or report, SelfX deletes its files in this folder that are older than 14 days.
The file holds your whole ticket, your description too.

**Remote support:** Below the ticket the help dialog shows the line "With your consent, the support can connect to your
screen." with **Open Remote Help** or **Open Quick Assist**. It opens the same tool as the tile under *System information*
and appears only when that tile is there. If it cannot be opened, the help dialog says so in that line. Let someone connect
only when you asked the support for help yourself.

**Ask Copilot Chat:** If this function is switched on, the help dialog shows **Ask Copilot Chat** below the ticket
("Quick help before you create a ticket"). SelfX also offers it after an action that failed ("Not solved? Ask
Copilot") and on the page *Device status* when a card shows an error or a warning. The dialog guides you in
three steps and shows "Step 1 of 3" and so on:

1. **Describe:** Describe the problem in your own words (optional) and click **Next**.
2. **Check:** You see a preview. Read or change the text. Click **Copy and open Copilot**.
3. **Paste into Copilot:** The dialog stays open while you work in the browser. Sign in with your company account
   if you are asked to, click into the input field, press Ctrl+V, click Send and wait for the answer. Only follow
   steps that you understand and do not type commands. **Copy text again** and **Open Copilot again** help when
   something went wrong. **Help with problems** explains the usual cases.

Then SelfX asks **Did that help?** With **Yes, problem solved** the dialog closes. With **No, create a ticket** the
ticket opens, with the note "Copilot Chat was tried" and your description (both can be switched off). Without a
ticket, SelfX shows the address of your support. SelfX sends nothing and does not take over the answer of Copilot.

SelfX replaces e-mail addresses, network addresses, user folders, shares, the device name, your account and the
domain with placeholders. Names that you type yourself stay as they are, so do not write names into the description.
Check the text before sending. Do not write passwords or customer data into it. After copying, the text stays in the clipboard for a short time. If
SelfX is set up that way, it clears the clipboard after a few minutes, and also when you close SelfX before that. So paste the text into
Copilot Chat before you close SelfX.

**Send device logs to support:** Click **Send logs to support** at the bottom left, in the system information
or in the menu of the SelfX icon. The confirmation opens in the list of solutions (*Troubleshooting*); from the icon
SelfX comes to the front first.

1. Confirm. SelfX collects the logs through its service. This takes a few minutes. Nothing on your device
   is changed.
2. Then an e-mail to support opens. With classic Outlook the report (a `.zip` file) is already attached. With another
   mail program the folder *Downloads › SelfX Reports* opens with the report selected: attach it to the e-mail. The
   report also contains the SelfX logs, so that support can see what you have already tried.
3. Describe your problem and send the e-mail. The result in SelfX shows a run ID. If support asks for it, tell them.

**Send the logs of your session (terminal server):** On a terminal server several people work at the same time, so
**Send logs to support** (same places) does not collect the logs of the server. SelfX builds a report from your own
data only: the name of the server, the system information of your session, your own SelfX logs, the SelfX version and
the mode. There is nothing of other users, no other information about the server and no event logs in it.

1. Confirm. This takes a moment. Nothing on the server is changed except the new report in *Downloads › SelfX
   Reports*.
2. Then an e-mail to support opens. With classic Outlook the report (a `.zip` file) is already attached. With another
   mail program the folder opens with the report selected: attach it to the e-mail.
3. Describe your problem and send the e-mail. User names, addresses and recognizable secrets in the report are replaced
   before it is saved; the name of the server stays. The filter works with patterns and does not find everything, for
   example the name of a person in a text ([limits of the filter](Configuration.md#privacy-filter-limits)). SelfX deletes
   its own reports in that folder after 14 days.

The report contains your device name, your user name and logs. Only you and administrators can read it on the
device. Send it only to your support team.

**What is in the report about your own actions:** Besides the logs, the report holds a part *Own actions* and a file
`SelfX-Problembericht.md` (problem report). They show only what you started yourself on this device: time, action,
result and the last lines of its log. Actions of other users and background checks never appear in them. Before
they are written, SelfX replaces user folders, account names, e-mail addresses, network addresses (IPv4, IPv6, MAC), names
in the domain, the server of a network share, SIDs (as *User-1*, *User-2*) and anything that looks like a password or a token.
The device name stays. The filter is not complete. These can stay in the text: the name of a person, a server name without a
domain, the names of other computers when your device has no company domain, addresses of other companies, long numbers in the
form of a GUID and a short password without a name in front of it. Read the report before you send it.

## The SelfX icon next to the clock

The icon next to the clock shows the device status at a glance:

- **green**: everything is fine
- **yellow**: warning
- **red**: problem
- **grey**: no result yet

Move the mouse over it to see a summary. On Windows 11 the icon stays permanently next to the clock. It does
not disappear into the overflow menu (arrow). In the Windows settings (**Personalization > Taskbar > Other
system tray icons**) the icon is called *SelfX Service*.

When a problem is found, Windows shows a notification once. Clicking it opens the device status. If you do not
want notifications, switch them off under **Settings** or in the menu of the icon. The colored icon still
shows the status.

After an update of SelfX Service the icon shows one short notification: *SelfX Service was updated. Open it again if
you need it.* An update closes an open SelfX window and does not open it again, so a result that was on the screen is
gone. You see this notice once per update, about half a minute after the icon appears. You do not see it the first time
SelfX runs for you. If SelfX was on the device before, it can also appear after a new installation. You see none when
notifications are switched off.

**Click the icon** to open the device status. **Right-click the icon:** open SelfX, check the status now, send logs or
hide the icon. To show it again, use **Settings** in SelfX.

**With the keyboard:** press the Windows logo key + B and move to the icon with the arrow keys. Enter or Space opens
the device status, Shift+F10 opens the menu.

![Menu of the status icon next to the clock](images/selfx-tray-icon-en.png)

## Settings: language and design

Click **Settings** at the bottom of the navigation in SelfX (*About SelfX Service* is there too):

- **Language:** choose your language. Each language is shown under its own name, for example *Deutsch* or
  *English*. SelfX restarts afterwards and remembers your choice. The icon next to the clock also uses the new
  language. **Automatic** uses the language of Windows. If that is not available, SelfX shows German. Texts that
  do not exist in your language appear in English. Some companies fix the language. Then this choice is missing.
- **Design:** *Automatic* follows Windows, *Dark* and *Light* set it permanently.
- **Color:** *Pink* or *Blue*. The color applies to the window and to the icon next to the clock. If your company
  sets its own colors, the window keeps them and your choice applies only to the icon. Until you choose, SelfX uses the color your IT department set (*Pink* by default).
- **Show or hide** the icon next to the clock.
- **Switch notifications about problems** on or off.
- **Detailed logging (24 hours):** your IT support may ask you to switch this on. SelfX then writes more details into
  your own log files. Nothing else changes, and it switches off by itself after 24 hours. While it is on, the date
  and time of the end are shown below it.

Under **i** you find the version of SelfX.

![Settings dialog with language, appearance, color and status icon](images/selfx-settings-en.png)

## Accessibility

SelfX works with the keyboard and with a screen reader. The goal is WCAG 2.1 and 2.2, level AA.

- **Contrast and text size:** The window follows the Windows contrast setting. Text size works up to 200 %.
- **Keyboard:** Tab moves in order through the package wizard. In the search, Ctrl+F puts the cursor in the search field
  and Esc clears it. In a confirmation, Esc cancels. F1 opens the help in the package wizard.
- **Screen reader:** The main parts have names. Checked with Narrator.
- **Colour:** The status icon also uses its shape, so a status is not only shown by colour.

The Windows setting *Animation effects* is respected: while it is off, the status shows a still symbol instead of a
turning one. Not yet tested on a device: moving the window between monitors with different scaling. The full list of what was checked is in the [README](../README.md#accessibility).

## Important notes

- **Save your work** before you start a solution. Some solutions restart or close programs. A restart affects all
  open programs.
- **Disk check (chkdsk):** the check is scheduled for the next restart. It can take a long time. Restart the
  computer afterwards.
- **Network restart:** while the network adapters restart, the connection is briefly interrupted.
- **Print queue:** all waiting print jobs of the device are deleted. Your documents stay; print them again.
- **Free up disk space:** deletes temporary files and empties the recycle bin of your user.
- **Your device is running slow:** deletes your temporary files and empties the recycle bin of your user. The result
  tells you how much space the deleted temporary files took. The recycle bin is not counted. Below 1 MB the result
  shows no size.
- **Correct the time:** synchronizes the clock of your device with the time source.
- **Privacy:** SelfX sends nothing by itself. Logs, reports and texts go only to your support team, and only when
  you confirm it. Logs do not contain passwords. They are deleted automatically after 90 days.
- Contact your support team if a solution fails or the problem remains.

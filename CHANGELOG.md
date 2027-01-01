# Changelog

All notable changes to MacStatusBar&Dock. Install or update from the Sileo repo: https://besiktasliseba.github.io/repo/

## 1.9.5.3.5

### Fixes
- On iPadOS 18, the search in Settings finds the tweak's pages even when iPadOS itself finds nothing, in English and in Chinese.
- Five Chinese lines corrected by tuq28. Thank you!

## 1.9.5.3.4

### Fixes
- Dock at the left or right: a full-screen app goes back into its icon when you go Home, and so does the App Library. Found by HYWmdev.

## 1.9.5.3.3

### New
- **Settings in Simplified Chinese (简体中文).** On an iPad set to Simplified Chinese, the tweak's pages in Settings are now in Chinese: their names, switches, choices, explanations and most alerts (some reasons inside an alert are still in English). On iPadOS 18, the search in Settings does not always find these pages in Chinese yet. Every other language is as before.
- The menu bar, the Dock, Finder and all menu commands are still in English. Where a page in Settings names one of these commands, it uses the Chinese name: “窗口”>“显示最近窗口” is **Window > Show Recent Windows**.
- This is a first version of the wording. About half of it was drafted by a machine and has not been read by anybody who uses an iPad in Chinese. Translated by tuq28 and HYWmdev; corrections are welcome in the file `texts/zh-Hans.tsv`.

## 1.9.5.3.2

### Fixes
- Windows: a window you minimize now ends exactly on its icon in the Dock and comes back out of it. Before, it ended larger than the icon and stuck out of the Dock. Thanks to @HYWmdev, who found it and made the first repair (#32).
- Dock at the bottom, with **Next to Finder** on: the other icons stay where they are when the App Library opens and closes. Before, they slid aside. Also found by @HYWmdev.
- **Pin Window** with Aerial: when you go back to a pinned window with a tap, the menu bar and the keyboard follow it. Before, they stayed with the other window.
- Command-Q quits apps again after you delete your own shortcut on Command-Q.

## 1.9.5.3.1

### Fixes
- Charge Limit on iPadOS 18: with a limit set, the iPad could charge to 100% after iPadOS had restarted its settings service while the cable was out, for example when a tweak was installed. It stops at your limit again.
- Security: only the tweak's own part with full rights can use the Charge Limit's lock file.
- iPadOS 18: tapping from one of the tweak's pages in Settings to another no longer shows General for a moment.
- iPadOS 15 with Aerial 5: in a window, the keyboard bar no longer flashes above the Dock each time the app changes its title, as terminals such as NewTerm do.
- iPadOS 15, with **Control Center Style** set to Mac: Control Center no longer moves up a little each time it closes with its Wi-Fi, Bluetooth or Sound page open.
- Finder: the date, size and kind of a selected file in a list are white on the blue and easier to read.
- iPadOS 18: the Settings Search group is gone from Settings > General. Its two switches did nothing there, because Settings on iPadOS 18 has its own search field.

### Improvements
- Settings now answers four questions where they come up: how to make the status bar transparent, what Destra is, where the Mac Control Center is, and why Launchpad can be missing from the Dock.
- **Double-Tap a Title Bar to** in Settings > Windows & Multitasking says Not Set until you make a choice, and its page says what a double tap does until then.

## 1.9.5.3

### New
- **Archives in Finder**: a double click on a zip, rar, 7z, tar or another archive unpacks it beside itself, as on a Mac. Quick Look shows what is in it without unpacking it. Compress in an item's menu makes a zip, and Compress As a zip with a password or a tar.gz.
- **Progress in Finder**: long copies, moves, Empty Trash and archives show one window with how much is done, the time left and a stop button.
- **Finder asks before it replaces**: when a name is taken, choose Replace, Keep Both or Stop, for one item or for all. What is replaced goes to the Trash.
- **More of a Mac's Finder**: Redo, Move Item Here, New Folder with Selection, Rename for several items at once, Make Alias, Show Original, a click on a selected name to rename it, and typing to select a file.
- **Options and Reply in Mac banners**: Options opens a small menu with the notification's own actions, and Reply lets you answer right in the banner. A right click offers Mute for 1 Hour, Mute for Today and Notification Settings.
- **Notifications for web apps**: a website in a web app can send notifications with the web app's icon and show a number on it, while the web app is open. Off until you turn on Notifications and Badges on the web app's page in Settings > Web Apps.

### Improvements
- Command-M with Stage Manager minimizes a window into the Dock, with the same effect as the yellow light.
- Open Finder and TextEdit windows and Activity Monitor follow a change between Light and Dark at once.
- Open With and Share ask before the original of an alias is handed to an app.
- A respring stops a running copy or archive cleanly, and text typed in a TextEdit window is saved also when the window is closed right after.

### Fixes
- Finder keeps to the folder you chose, also when a question comes up during a move, a copy, a paste or a rename.
- Save Downloads To keeps to the folder you chose.
- Keyboard shortcuts go by the letter a key types: with a French keyboard, Command-A selects all and no longer quits the app.
- A download or a file copied to Downloads with a long name in Chinese, Russian or accented letters no longer restarts the Home Screen.
- External display: menus, Command-Q, the window keys and Finder's menus act on the display you are using.
- External display with Zetsu: with two apps side by side, quitting one leaves the other one there.
- Stage Manager on an external display: an app that keeps the iPad's shape there has its red, yellow and green lights once, on its window.
- Command-Q in Split View quits the app with the keyboard, not the other one.
- What is typed in a password field or in a banner's reply stays there and no longer reaches a window behind it.
- Guided Access: windows, shortcuts and questions of the tweak stay away during a session.

## 1.9.5.2

### New
- **Genie Effect**: a window you minimize with its yellow light or from the menu flows into its Dock icon, and back out of it when you open it again, as on a Mac. It's there for everyone, also on an external display. With Reduce Motion on, windows fade.
- **Drag Windows to Screen Edges to Tile**: drag a window by its title bar to the left or right edge for half of the desktop, to a corner for a quarter, or into the menu bar to fill it. Drag it out again and it gets its old size back. It's off until you turn it on in Settings > Windows & Multitasking.
- The Display menu shows each display's name and size, so two of the same brand can be told apart.

### Improvements
- MacStatusBar&Dock uses less than half of the processor time it used before while nobody touches the iPad.
- The menu bar's own icons and iPadOS's icons no longer stand on each other, also in Split View.
- With Magnify Icons and an external display, only the Dock under the pointer is large.
- With Zetsu, an app that fills an external display has its red and yellow lights in the menu bar there.
- The switch Show Time Until Full is gone. The battery menu always shows the time while the iPad charges.

### Fixes
- Security: at the Lock Screen, a hardware keyboard no longer reaches the desktop, Finder or TextEdit behind it.
- An app opens each time when you tap it right after you quit it or used Force Quit, also through a link and on an external display.
- Stage Manager with an external display: Move to iPad in a window's menu no longer crashes SpringBoard.
- External display on iPadOS 16: moving an app there and quitting it, several times, no longer crashes SpringBoard.
- External display: the Edit menu of its menu bar acts on the TextEdit window in use there, not on the app on the iPad.
- External display: the mouse wheel scrolls a Finder window there, also when an app's window covers half of it.
- External display: a file dragged out of Downloads into the Trash on the iPad goes to the iPad's Trash, and nothing on the display reacts.
- Aerial: while you drag a window's corner, the app inside no longer shows twice.
- Stage Manager: a window that fills the desktop stays a window when the iPad is turned upright and back.
- Stage Manager with Fit to Window: after you close one of two windows, a double tap on the other one's title bar brings its old size back.
- Mac Switcher: a desktop between two empty ones comes with a swipe from both sides, and the small picture of the desktop you just left is clean.
- Recent Windows Strip on iPadOS 15: a window you put there again shows its card again.
- Finder: a copy into Downloads that you stop removes only what it copied itself.
- TextEdit: closing a window with the red light keeps what you typed.

## 1.9.5.1

### Fixes
- Security: the part of MacStatusBar&Dock that runs with full rights is stricter about where it keeps its files and where it takes requests from. This update is recommended for everyone.

## 1.9.5

### New
- **Displays** is a page of its own in Settings, right under Web Apps. It's there while a TV or monitor is connected, by cable or AirPlay. A picture shows your iPad and the display: tap one to see its settings. Everything about displays moved there from Settings > Desktop.
- **Rotation**: turn the picture on your external display by 90°, 180° or 270°, for example for a monitor that stands upright. Tap the display in Settings > Displays, then choose Rotation. If you don't tap Keep, it turns back after 15 seconds. It needs iPadOS 16 to 18 and a display that doesn't mirror the iPad. Tested on iPadOS 16.

### Improvements
- Web apps now run on Reynard 0.26.0. The new engine sets itself up once, after this update or when you first open a web app: copied from Reynard 0.26.0 if you have it, otherwise downloaded (about 111 MB). A web app opened before it's ready shows the progress. Your sign-ins stay.
- A web app you hide gives back memory after about a minute. Your page, the text you typed and your sign-ins stay. Not with the Aerial window engine, which keeps hidden apps awake.
- Long AI chats in a web app need less memory.

### Fixes
- Dock: tapping an app right after you quit it opens it again, and the apps beside it stay open.
- Split View: Command-Q now quits only the app you're using.
- Split View: the Wi-Fi icon stays in the menu bar when the two apps change places.
- Dock: an app you deleted no longer leaves a blank icon.
- External display: a window you open from the display's Dock now grows out of its icon.
- Spotlight: Tweak Settings Pages, Actions and Windows no longer turn off when Spotlight only crashed while closing. If they're off, turn them on once in Settings > Status Bar.
- Web Apps: if a web app couldn't be updated, a tap on it now says why and tries again.
- An update no longer starts switched off because of crashes in the version before it.

## 1.9.4

### New
- **Desktop Icons and Finder Windows**: Put desktop icons, sticky notes, drives, and Finder, TextEdit or Activity Monitor windows on your external display. Find it in Settings > Desktop > Displays > (the display), with the Stage Manager engine and Finder on (iPadOS 16 to 18). Icons and notes also need Show Desktop Icons on the iPad, and it all starts off. You need a mouse or trackpad, and a keyboard to type there.
- Install an app file (.ipa) from the App Store by double-clicking it in Finder, then choosing Install. The iPad needs the same Apple ID.
- Move the pointer between your iPad and external display without waiting at the edge. You need iPadOS 15, a mouse or trackpad, and Extend to External Display.
- Say where your external display stands: Above, Below, Left or Right. On iPadOS 15, choose it in Settings > Desktop > Displays > Arrangement. It starts at Above.
- Before you share an App Store app from Finder, a note tells you what the other iPad needs. It also tells you that the file has your name in it.

### Improvements
- On iPadOS 18, MacStatusBar&Dock's rows in Settings now stand next to the Apple rows they belong to. SSH, Home Bar, Pointer and Keyboard come after the card with Wi-Fi and Bluetooth. Status Bar, Desktop, Windows & Multitasking, Dock, Lock Screen, Optimize Performance and Web Apps follow the General and Accessibility card.
- On iPadOS 18, you find Multitasking & Gestures in MacStatusBar&Dock's Windows & Multitasking page, as on iPadOS 15 to 17. Trackpad & Mouse, Pointer Control and Hardware Keyboard are likewise in its Pointer and Keyboard pages. Links and Settings' search still find Apple's pages.

### Fixes
- Stage Manager: deleting an app now also closes its open window. It used to leave an empty window, or crash the Home Screen into Safe Mode.
- On iPadOS 15 with Aerial, opening an app again right after you quit it no longer crashes the Home Screen into Safe Mode, or leaves the right side of the screen black in full screen.
- Stage Manager on iPadOS 16 and later: one finger between two windows no longer starts Split View's resize and ends on the Home Screen.
- Stage Manager: an app you open from the Dock grows out of its icon again, and a minimized one goes back into it. With a theme tweak, or after you turned the iPad, it slid in from the side.
- Dock: a tap or click at the edge of an icon now opens that icon. It could open the one next to it, most of all in a small Dock.
- Dock: with magnification on, a window you minimize with the pointer on the Dock lands on its icon. It used to stop above it and jump.
- External display: clicking or scrolling there no longer reaches a Finder window at the same place on the iPad.
- External display: Esc now closes a menu there.
- The hidden menu bar now stays while you hold the button on a title bar.
- Charge Limit no longer thinks the cable came out in the first second after plugging in.
- Settings no longer closes by itself when apps are installed or deleted while one of its pages is open.
- Crash Reporter: an old crash no longer shows its card hours later, together with the next one.

## 1.9.3.1

### Fixes
- On iPadOS 16 and 17, your unsent text stays when you leave an app while typing, such as a chat app. Apps with a bar of buttons above the keyboard used to close after about ten seconds.

## 1.9.3

### New
- **Save Downloads To:** choose Downloads, Desktop or Ask for Each Download, which shows a Mac-like save window where you can rename the file and pick a folder. It works in Safari, Reynard and web apps made with Web Apps. Find it in Settings > Dock > Downloads > Save Downloads To, where it starts as Downloads.
- Tap a window's traffic lights with a finger and they stay big, so the next tap hits the one you want. A tap elsewhere, or 5 seconds without a touch, makes them small again. A mouse, trackpad or Apple Pencil still acts at once. To turn it off, go to Settings > Windows & Multitasking > Tap to Enlarge.
- Open links from any app in Reynard, which still gets updates on iPads that no longer get iPadOS updates. Turn on Open Links in Reynard in Settings > Web Apps. On iPadOS 18, then choose Reynard in the Default Apps list, which a row under the switch opens. You need Reynard 0.22.1 or newer, installed with TrollStore.
- Your TV can now have a real desktop, with icons, sticky notes and a View menu. Finder, TextEdit, Activity Monitor and Quick Look windows open there too, and you can drag files between the desktop and Finder. It works on iPadOS 15 with Aerial and Extend to External Display. It is experimental and off until you turn it on.

### Improvements
- With Home Bar on, there is now a home bar under the Dock on the Home Screen and beside windows. Click it to go Home. The switch is in Settings > Mac Settings > Home Bar, off until turned on, and iPads with a Home button have no bar.
- The Dock moves up a little to make room for that bar if Gap to Screen Edge is under 11.5 points.
- On iPadOS 18, icon themes such as SnowBoard's now change Finder, Launchpad, Downloads, the Trash and Activity Monitor without a respring. Icons in About This iPad, Force Quit and on the desktop take the theme's shape too.
- The text window shows a dark dot in its red light while something is not saved. It saves by itself a second after you stop typing.
- App icons in Finder's lists now take much less memory.
- Automatically hide and show the menu bar no longer does any work while no mouse or trackpad is connected.

### Fixes
- On iPadOS 15, an HDR TV or monitor with Extend to External Display now uses its ordinary picture mode, so the desktop no longer looks pale. HDR films in full screen on it now play as ordinary pictures. A display without an ordinary mode at the same size and refresh rate stays as before.
- After you close a Slide Over window, the menu bar shows its clock and icons in the right place at once.
- With windowing off, the clock, date and Search stay in the menu bar after swapping Split View halves, and beside Slide Over. Menu titles no longer cover iPadOS's three dots or the status icons.
- Minimize All Windows now minimizes only the windows on the display whose menu bar you chose it from.
- A mouse click on iPadOS's home bar under a full-screen app now counts for Home Minimizes Windows.
- With a TV connected, Esc now closes the Mac Switcher after you drag a desktop's last window to another desktop.
- On iPadOS 17 and 18, a picture chosen in SnowBoard's double-tap menu for Finder, Launchpad, Downloads or the Trash shows on the Dock right away.
- On iPadOS 18, links to the tweak's Settings pages now open the right page, even from deep inside Settings.
- On iPadOS 18, a display's page in Settings now closes when you unplug that display.
- The note after a crash now names the page where you find Report a Problem.

### Known issues
- On the TV's desktop, PPSSPP often shows a black picture.
- Apps that can't be in a window, such as some games, open full screen on the iPad instead of the TV.
- Over AirPlay, the TV's desktop may only start after a respring.
- A file you drag from Finder onto a web page on the TV is not taken.
- An app that also has a window on the iPad can keep running while its window on the TV is in the Dock or on another of the TV's desktops.
- After a respring, a desktop of the TV you have not opened yet shows app icons instead of window pictures in the Mac Switcher.
- When a window moves to the TV, the iPad's other windows keep their size until you arrange them again.
- Web apps on an external display: at the largest text size (1280 points) pages are drawn too large and cut off at the right, and clicks can miss. Use 1920 or 2560 points for now.
- In a web app, the first letter you type after opening it can get lost. That needs an update of the web engine, which comes later.

## 1.9.2

### New
- **Full-screen extended display on iPadOS 15:** connect a TV or monitor and it's now a second screen, filled edge to edge, with a Mac desktop of its own: menu bar, Dock, Mac Switcher and app windows. Use apps there in windows or full screen while you use other apps on the iPad. It's the first known tweak that does this on iPadOS 15.
- To use it, choose the Aerial window engine and turn on Extend to External Display in Settings > Desktop, under Displays. It's experimental and off by default. You need a mouse or trackpad, and a hardware keyboard to type there. Thanks to Duy Tran (khanhduytran0), whose work inspired this.
- Windows on that desktop snap, tile and resize like the ones on the iPad, and come back after a respring or when you connect the display again.
- The TV can have several desktops. Its Mac Switcher shows them at the top: add one with +, click one to go there, or drag a window onto it. Right-click an app in the TV's Dock for its windows, Move to iPad and Quit.
- If you used the MacDesktop beta, this version replaces it and keeps your settings.

### Improvements
- On iPadOS 18, Status Bar, Desktop, Windows & Multitasking, Dock and the tweak's other rows are now in Settings' own list, as on iPadOS 15 to 17, instead of a group in Settings > General. Settings' search finds them too.
- Keyboard Button in Status Bar now works on iPadOS 16 to 18 too, and is on by default: with a hardware keyboard, the keyboard and dictation buttons move from the bottom of the screen into the status bar, next to its icons. In Split View and in a Slide Over window they stay at the bottom. Its switch is in Settings > Status Bar.
- The download is smaller, 9.2 MB instead of 10.9 MB, and each new web app takes about 3 MB less space.

### Fixes
- With Stage Manager, an app you open from the Home Screen or the Dock no longer brings back the app it last shared the screen with when that app had quit by itself in the meantime.
- On iPadOS 17, Settings no longer quits when you connect a hardware keyboard while Settings is beside another app with the on-screen keyboard open.
- On iPadOS 18, a USB drive's page in iPad Storage now closes when you unplug the drive.
- On iPadOS 16, turning the iPad while you rename a web app no longer leaves the Rename box behind the on-screen keyboard.
- On iPadOS 18, with Group Notifications by App, the first tap on another app's icon now shows its notifications. Before, some needed a second tap.
- With ClassicFolders 3 installed, pressing the HOME button on a game controller could crash the iPad into Safe Mode. This version prevents that.

### Known issues
- On the TV's desktop, PPSSPP often shows a black picture.
- Apps that can't be in a window, such as some games, open full screen on the iPad instead of the TV.
- The TV's desktop has no desktop icons and no View menu yet.
- Over AirPlay, the TV's desktop may only start after a respring.
- A file you drag from Finder onto a web page on the TV is not taken.
- An app that also has a window on the iPad can keep running while its window on the TV is in the Dock or on another of the TV's desktops.
- After a respring, a desktop of the TV you have not opened yet shows app icons instead of window pictures in the Mac Switcher.
- When a window moves to the TV, the iPad's other windows keep their size until you arrange them again.
- Web apps on an external display: at the largest text size (1280 points) pages are drawn too large and cut off at the right, and clicks can miss. Use 1920 or 2560 points for now.
- In a web app, the first letter you type after opening it can get lost. That needs an update of the web engine, which comes later.

## 1.9.1.1

### Improvements
- Settings > General > iPad Storage shows a connected USB drive or SD card on its own row, so you can see what fills it: tap it for its space by kind and by top folder, and on iPadOS 16 to 18 eject it there.
- On iPadOS 15, Keyboard Button in Status Bar in Settings > Status Bar is now on by default and no longer marked Experimental: with a hardware keyboard, the keyboard and dictation buttons move from the bottom of the screen into the status bar. On iPadOS 16 to 18, where it has no effect, its switch is no longer shown.
- With Fit to Window on, apps with their own size in App Window Sizes are now tiled like other windows; only apps set to Fill still open over the tiles.
- Settings > Web Apps names the web engine's size more simply: what it downloads before your first web app, and the space it takes once it's on the iPad.

### Fixes
- With Magnify Icons on, the Dock now holds still while the pointer moves quickly along it, instead of shaking from side to side.
- On iPadOS 15, the keyboard button in the status bar now opens its menu when you tap it, no longer overlaps the icons next to it, and no longer hides an app's wide suggestion bar at the bottom of the screen.
- With Stage Manager on iPadOS 16, an app no longer quits when you start typing in its window while another tweak adds a bar above the keyboard.
- With Stage Manager, an app you open from the Dock or the Home Screen right after going Home now opens alone, instead of coming back together with the app it last shared the screen with.
- Typing in another app beside a web app, or tapping into a web app's text field, no longer counts as typing in that web app, so a chat page there no longer shows you as typing when you aren't.
- In landscape with the on-screen keyboard, renaming a web app now shows the whole Rename box above the keyboard, instead of a box cut off at the top of the screen whose buttons didn't respond.

## 1.9.1

### Improvements
- Web apps use less memory and start up lighter, and a page that keeps changing while you read, such as a live text feed, uses less battery. Scrolling and video stay as smooth as before.
- When the web engine still has to be set up, Add Web App and a web app that can't open yet now say why.

### Fixes
- Safari and Notes no longer quit now and then right after you open them on iPadOS 18.
- Charge Limit keeps holding when the iPad charges through a Magic Keyboard whose power drops out for a moment, instead of letting the battery run down.
- On iPadOS 15 to 17, the Calculator button shows in Control Center right after you install, without a second respring.
- With Stage Manager on iPadOS 18, the Add to Dock sheet from Safari's File menu no longer closes by itself.
- With SnowBoard installed, a new web app's icon shows in the Dock and on the Home Screen right away, without a respring.
- A video in a web app keeps playing when you leave full screen with its close button.
- Scrolling up with a trackpad in a web app no longer reloads the page on chat and mail websites.
- In web apps, Return sends your message on chat websites when a keyboard is attached, and Shift-Return starts a new line, as in Safari.
- A new web app shows in Settings > General > iPad Storage right away, and the Web Engine row's text is no longer cut short in portrait.
- A web app last used with a newer web engine no longer opens on an older one, which erased its sign-ins and website data. If you go back to an older version of MacStatusBar&Dock after a web engine update, the app asks you to update instead, and your sign-ins are kept.
- A web app opened while the web engine is still being set up no longer opens and closes at once: its “can't open yet” message shows right away.
- With Aerial, Zetsu or MilkyWay4, after typing in one window and clicking another app's window or Dock icon, the keyboard goes to that window instead of the Home Screen behind it, so the arrow keys and Return no longer move around or open Home Screen icons.
- With Aerial, a window at the edge of the screen no longer jumps a little each time you switch to it.
- The battery menu's time until full no longer keeps disappearing while the iPad is plugged in but not gaining charge, for example on a weak adapter under load: it shows a steady “Not Charging” line instead, and the time comes back once the battery charges again.

## 1.9.0.2

### Fixes
- Settings no longer quits right after you open it on iPadOS 17 when sections or alert banners change while the sidebar loads.

## 1.9.0.1

### Improvements
- Rename a web app on its page in Settings > Web Apps or with Rename in its icon's menu, and delete it from the Home Screen with Remove App, like any app.
- Settings > General > iPad Storage lists each web app with its own size, and the shared Web Engine once.
- Web apps now run on Reynard 0.25.1 (Gecko 162). After this update the new engine is set up once by itself: copied from Reynard 0.25.1 if you have it, otherwise downloaded (about 111 MB). A web app opened before it's ready shows the progress.
- The menu bar has a View menu with any app in front, with Fix View to First Page at the end of the app's own View menu, or on its own where the app has none, such as Settings.
- Settings > Status Bar now holds only the status bar's settings. Finder is in Desktop; Diagnostics, Report a Problem and Activity Monitor are in Optimize Performance; Esc Ends Typing and Mix Audio are in Windows & Multitasking; the app menu switches are with the Home Screen settings; and the Apple app switches are on their apps' own pages in Settings.
- Mac Switcher with Stage Manager on iPadOS 17 and 18: no iPadOS card at the left edge while you hold the swipe, and no squares stay behind after it closes.

### Fixes
- Unplugging the iPad while Charge Limit brings the charge down no longer keeps it awake on battery.
- With Stage Manager on iPadOS 16, the Home Bar switch now says that iPadOS shows the home bar only for a window in full screen.
- Deleting a web app while it's open now closes it right away, and Settings no longer says the helper didn't answer.
- Web apps check the engine download, website icons and their own files more strictly.

## 1.9.0

### New
- Web Apps in Settings, right below Optimize Performance: turn a website into an app with its own icon on the Home Screen and in the Dock, its own window and its own sign-ins. Add one there, or with File > Add to Dock in Safari or Reynard.
- Web apps run on Gecko, the engine of the Reynard browser, on iPadOS 15 to 18. It's set up with your first web app: copied from Reynard if you have version 0.22.1, otherwise downloaded once (about 114 MB).
- Each open web app uses about 250 to 500 MB of memory, more on video sites, because each one runs its own copy of the web engine. Web apps you aren't using are closed after a while to free it, unless Keep Running is on, and they open again where you left off.
- Drop into Nested Folders in Settings > Desktop (on by default): hold a dragged item over a folder on the desktop or the Downloads stack in the Dock to open a menu of the folders inside, then drop it into any of them.
- A Calculator button for Control Center on iPadOS 15 to 17 opens the tweak's Calculator. It's added by itself where Control Center has room; otherwise add it in Settings > Control Center.

### Improvements
- Mac Switcher: picking a window now closes it smoothly instead of freezing for a moment, and on iPadOS 16 to 18 it starts opening sooner.

### Fixes
- Charge Limit now holds the charge on iPads where iPadOS's own charging pause doesn't stop charging, such as the iPad Pro 11" (M2) on iPadOS 16, also right after an update.

## 1.8.9.15

### Fixes
- Settings no longer quits right after you open it on some iPads with iPadOS 17.

## 1.8.9.14

### Fixes
- Drag a Corner into a Window in Settings > Windows & Multitasking: the app now stays centered while you drag it, and it turns into the window without a black flash.
- Stage Manager engine on iPads that run Stage Manager without TrollPad: Settings, Photo Booth and the iTunes Store now open as normal windows that you can move, resize and fill. They used to open at one fixed size and place, partly under the Dock.
- Stage Manager engine: the Dock no longer slides down and back up when an app opens or closes.
- Dock: an app you close with the red button now loses its dot right away, and on iPadOS 15 and 16 the dot sits clearly below the icon.

### Compatibility
- The iPad Pro 11" (M2, 2022) on iPadOS 16.6 is now tested by the developer with the iPad's own Stage Manager. The compatibility table also has new user reports.

## 1.8.9.13

### Improvements
- Run on Power Adapter in Settings > Battery > Battery Health: plugged in below 50%, the iPad now charges to 50% before it keeps the charge, so more battery is left if the power goes out. It used to stop at 20%.

### Fixes
- Battery Percentage in Icon in Settings > Status Bar now shows the charging bolt next to the number while the iPad charges, also in Low Power Mode. It used to hide the bolt.
- Charge Limit and Run on Power Adapter: short power drops, such as from a USB hub, no longer end Charge to Full Now or lower the level Run on Power Adapter keeps.

## 1.8.9.12

### New
- Drag a Corner into a Window in Settings > Windows & Multitasking (off by default): with Aerial, Zetsu or MilkyWay4, drag a full-screen app's bottom corner inward to turn it into a window. While on, swipes that start in those corners do this instead of Screenshot, Quick Note or going Home.

## 1.8.9.11

### Fixes
- Charge Limit in Settings > Battery > Battery Health now keeps holding your limit. After the iPad sat idle for a while, iPadOS could stop the part that holds it, and the iPad then charged past the limit.
- Finder: the iPad and drive icons in the sidebar now line up with the other icons, and their names start where the other names start.
- Recent Windows Strip (iPadOS 15): the Home Screen icons now move aside only while the strip holds a window, and slide back when the last one leaves. They used to stay pushed aside the whole time the strip was on, even when it was empty.
- RAM & CPU: Available memory now counts cached files, as Activity Monitor on a Mac does, so memory that iPadOS can free at once no longer shows as used. Activity Monitor, the memory item in the menu bar and Optimize Performance show the same number.

## 1.8.9.10

### Improvements
- With MilkyWay4 and Zetsu, the green button's zoom to full screen now keeps the app's picture at one scale instead of stretching it, and the app takes over once it is ready instead of after a fixed wait. The way back is not squeezed either.
- Finder, Activity Monitor and the other built-in windows now minimize and come back with the same motion as app windows.
- Calculator: Basic, Scientific, Programmer and RPN Mode are now in the menu bar's View menu, as on a Mac. They used to be in the Actions menu.

### Fixes
- With Stage Manager, a window you moved or resized now keeps its place after a respring, such as the one after a package install. It used to jump back to where it was before the move.

### Under the Hood
- The Stage Manager code was split from one very large file into five smaller parts. It works exactly as before.

## 1.8.9.9

### New
- Calculator: on iPadOS 15 to 17, a Mac-style Calculator app on your Home Screen, with Basic, Scientific and Programmer modes, Paper Tape, RPN and keyboard input. iPadOS 18 keeps Apple's own Calculator.

### Improvements
- Settings > General > iPad Storage now always lists the jailbreak, tweaks, package downloads and other large items on their own rows, instead of counting them as System Data or iPadOS. The Show What's in System Data switch is gone.
- About This iPad can now be moved like a Mac window. It stays on the desktop it was opened on and closes with its red button, Esc or Command-W.
- When an app quits unexpectedly, the notice is now a Mac-style card, and your apps keep working while it is up. It used to keep your apps from responding until you tapped one of its buttons.

### Fixes
- Open menus, About This iPad and other panels now switch between Light and Dark at once. They used to keep the old look until reopened.
- An open menu in the menu bar now closes when another app comes to the front.
- Windows left open while iPad was locked now follow a switch between Light and Dark made in the meantime.

### Under the Hood
- The window code was split from one very large file into five smaller parts. It works exactly as before.

## 1.8.9.8

### New
- Show What's in System Data: with this new switch on (Settings > Status Bar, off by default), Settings > General > iPad Storage lists the jailbreak, tweaks, package downloads and other large items on their own rows instead of counting them as System Data.

### Improvements
- After a respring, your windows come back at once, where and as they were, instead of flying in one after another and changing shape.
- After a respring, your Desktop Picture is there right away instead of iPadOS's own wallpaper showing first.
- Moving from one open menu to the next is smoother.

### Fixes
- Switching between Light and Dark in Control Center now applies at once. It used to need a respring on some setups.
- In Split View without a window engine, the SSH and VPN icons no longer show in the wrong place in the menu bar.
- With Group Notifications by App on, a notification no longer shows twice in Notification Center after a respring, which could happen rarely.
- With Charge Limit on, a USB-C hub or dock that cannot keep up with iPad no longer makes the charging sound again and again or the battery icon flicker: iPad stays on its battery while the power keeps dropping out, then charges as usual.

### Under the Hood
- The menu bar's code was split from one very large file into nine smaller parts, the largest under a quarter of the old size. It works exactly as before.

## 1.8.9.7

### New
- Advanced Diagnostics: a new row at the bottom of Optimize Performance opens three checks you run when you want: Tweak Resource Breakdown, Run Performance Check and, on iPadOS 16 to 18, System Address-Space Health. Nothing runs until you open it.
- Group Notifications by App now works on iPadOS 18 too (Settings > Lock Screen, off by default).

### Improvements
- Menus feel like a Mac: menu bar menus open instantly, moving the pointer along the bar while a menu is open opens the next one (SSH, VPN, Wi-Fi, AirPods, battery), and the item you pick blinks before the menu closes.
- Moves end at your finger's speed: windows snapping into place (MilkyWay4, Aerial, Zetsu), Notification Center rows and banners, and the Mac Switcher's trackpad swipe now carry on at the speed you let go. Dock magnification and the Mac Switcher's thumbnail drag update at up to 120 Hz.
- Dock magnification wave: with Magnify Icons on, icons grow along a smooth curve and their neighbours make room, as on a Mac.
- Traffic lights: the close, minimize and zoom symbols fade in and out under the pointer, and the enlarged buttons follow your finger without lag.
- Lock Screen notification groups open and close with a soft animation (with Group Notifications by App on).
- On iPadOS 17, Apple's Multitasking & Gestures settings now sit inside Windows & Multitasking instead of Settings' main list. Search and links still find them.
- Lower use at rest: the Audio title checks what is playing every 15 seconds while nothing changes (any change still shows at once), and Quick Look previews decode at the window's size instead of the full image.

### Fixes
- Without a window engine, menu bar titles no longer sit under iPadOS's multitasking dots.

## 1.8.9.6

### New
- Show Time Until Full, on by default under Battery Menu in Settings > Status Bar, shows how long until the battery is full under the percentage in the battery menu while the iPad charges, as on a Mac. Contributed by Poyrik and based on Jikan by waruhachi.
- Group Notifications by App, a new Mac Lock Screen option on iPadOS 15 to 17 in Settings > Lock Screen (off by default), shows your notifications as app icons with a count: tap one to see that app's notifications, or hold it or click it with two fingers to clear them.
- Stack Style under Downloads in Settings > Dock chooses between Tweak (List and Search) and Mac (Fan and Grid), which shows the Downloads stack as a Mac fan or grid and piles your newest downloads on its Dock icon.

### Improvements
- Pinned windows now stay on screen when going Home minimizes your other windows.
- Magnify Icons in Settings > Dock is now off for new installs, and an update keeps your current setting.
- The Lock Screen page in Settings has a new icon.
- Home Minimizes Windows in Settings now shows off while a trackpad or mouse is connected and Adapt to Trackpad & Mouse keeps your windows in place.
- Crash reports now show the app's name in their window title.

### Fixes
- With Fix View to First Page on, a mouse wheel or trackpad scroll no longer moves the first page or opens the App Library, and a finger's swipe down still opens it.
- With Zetsu, SpringBoard no longer crashes when you close the multitasking shelf, swipe an app away in the App Switcher or quit an app from the menu bar.
- In Stage Manager with several desktops, reopening an app that was full screen, from Spotlight, a link or the Dock, no longer leaves the menu bar without its traffic lights.
- With Aerial 5, a window no longer stays black after it returns from full screen with the green button.
- With Aerial, dragging near the bottom edge of a window now scrolls instead of resizing the window.
- With Charge Limit on, an iPad plugged into a USB port that doesn't charge it, such as a Mac's, can sleep again instead of staying awake and using its battery.
- Safari downloads now always show as finished in the Downloads stack, and a cancelled download no longer leaves an empty file.
- On iPadOS 17 and 18, per-app volume and audio mixing in the Audio menu now cover video and audio in Safari and web views too.
- Prewarm Apps stays off after the tweak is reinstalled without a respring.
- Force Quit and Activity Monitor now show and quit an app that keeps running after iPadOS loses track of it.

### Under the Hood
- The core of the tweak used to be one file of over 51,000 lines. It is now split into 15 separate modules, with the main file down to about 1,700 lines. Nothing changes in how anything works, and each part was checked to behave exactly as before. It makes fixes and new features faster and safer to build, and lets a problem in one area be fixed without touching the rest.

## 1.8.9.5.1

### Fixes
- The Home Screen no longer crashes when you swipe between pages while a tweak animates the pages in 3D.

## 1.8.9.5

### New
- Disk Icon Style in Settings > Desktop gives the disk icons on the desktop and in Finder a Modern or Classic Mac look, and USB drives and SD cards now look like they do on a Mac.
- Show Resize Handles in Settings > Windows & Multitasking > Resize Handles shows the handles on every window, only on the front window or never, and windows still resize from their corners.

### Improvements
- Lock Screen settings now have their own page in Settings, which also holds Hide Status Bar on Lock Screen and Skip Lock Screen After Respring.
- An app's menus in the menu bar now use the room up to the status icons, and Go and Window follow right after the last one.
- Scroll Menus That Don't Fit and its arrow are removed: when an app's menus don't all fit in the menu bar, only the ones that fit are shown, as on a Mac.

### Fixes
- Fix View to First Page now keeps the first page still when you swipe, instead of letting it move and bounce back.
- Quit and Relaunch for the top memory apps in Optimize Performance now work when you tap them.
- On iPadOS 16, pinned Finder and Trash windows now stay upright when you turn the iPad.
- On iPadOS 17 and 18, Blurred Wallpaper on the Mac Lock Screen now shows every time you wake the iPad.

## 1.8.9.4

### New
- Pin Window in an app's menu in the menu bar (or the Finder menu for Finder and built-in Mac windows) keeps a window above other windows while you work in the windows behind it, across every window engine. Nothing is pinned until you pick it, and a pin button on the window's title bar unpins it.
- Fix View to First Page in the desktop's new View menu and Settings > Desktop (off by default) keeps the Home Screen on its first page so sideways swipes stay on the desktop, while downward Spotlight search and the App Library icon in the Dock keep working. On the Home Screen, the menu bar now keeps a View menu for your desktop icons, icon size, names and sticky notes.

### Improvements
- A Dock on the left or right (Settings > Dock > Position on Screen) now uses the full height below the menu bar so it fits more apps at a larger icon size, expanding when the menu bar auto-hides while the bottom Dock keeps its floating look.
- Menu bar items, the Dock, desktop icons and window borders now line up with each display's pixel grid for a sharper look on both the iPad and external displays.

### Fixes
- On iPadOS 15 with Aerial, opening Photos, Music or another app as a window over a full-screen app no longer crashes the app on launch.

## 1.8.9.3

### New
- The Dock's Downloads stack now shows download progress on its icon and in the stack, where an x cancels downloads from Safari and Finder copies into Downloads.

### Improvements
- The Window menu now only shows what you can use when no windows are open.
- Background helpers and widgets now get only the small part of the tweak they need, or none of it, so they use less memory.
- Moving the pointer now takes less background work, and Tab Key Toggles Mute, Top-Left Key as Escape and the brightness keys stay idle until you turn them on.

### Fixes
- Crash Reporter no longer lists an app's own files as tweaks.

## 1.8.9.2

### New
- Optimize Performance in Settings (right under Accessibility, and from Settings > Windows & Multitasking) adds a live Memory Monitor with memory pressure, top memory apps with Relaunch, a 24-hour list of apps iPadOS closed for low memory, an optional menu bar memory readout, low-memory alerts and reversible performance switches.
- Crash Reporter in Settings > Status Bar (on by default): when an app crashes, fails to open or closes in front of you for low memory, a Mac-style problem report offers Reopen, Show Details and a Copy button that strips personal paths and identifiers. Recent Crash Reports in Settings > Status Bar and Optimize Performance opens past reports.
- Desktop drive icons in Settings > Desktop: show an iPad icon that opens On My iPad in Finder and icons for connected USB drives and SD cards on the desktop, with Eject in their menu and by dragging them to the Trash (both on by default).
- Shake Pointer to Locate in Settings > Pointer (on by default): wiggle your finger on the trackpad or shake the mouse to briefly enlarge the pointer so it's easy to find, as on a Mac.
- About This iPad Style in Settings > Status Bar: choose between Modern (macOS Ventura's vertical card) and Classic (macOS Monterey's five-tab window with Overview, Displays, Storage, Memory and Support).
- Mac Lock Screen: Show Message When Locked (off by default) displays a short note of up to two lines, such as contact details if lost, at the bottom of the Lock Screen.

### Improvements
- Mac Lock Screen's Blurred Wallpaper option now works on iPadOS 17 and 18 too, for photo wallpapers (Wallpaper stays the default on 17 and 18).
- Dragging a window by its title bar now starts smoothly without a small jump when the window begins to move.

### Fixes
- Cut, Copy, Paste, Undo, Redo and Select All in the menu bar's Edit menu now work when tapping with a finger or clicking with a mouse or trackpad, without a hardware keyboard attached.
- Selecting text in Finder's rename field or in a TextEdit window now shows iPadOS's Cut, Copy and Paste menu in front of the window instead of behind it.
- With Tab Key Toggles Mute on in Settings > Keyboard, pressing Tab while typing in a text field, terminal or virtual machine app now types a tab instead of muting the iPad.
- On iPadOS 16, ejecting a USB drive or SD card from Finder, its desktop icon or the Dock's Trash now finishes cleanly when iPadOS's main storage service doesn't complete the eject.
- Quitting an app from its menu, Command-Q, Force Quit or its red close button now removes its card from the App Switcher and window lists, while minimizing keeps it.
- With Charge Limit or Run on Power Adapter on, the background charge helper now ignores unchanged battery updates at rest instead of waking every few seconds.

## 1.8.9.1.1

### Fixes
- Fixed iPads that stopped charging after an update, even with Charge Limit off.

## 1.8.9.1

### Fixes
- A Dock on the left or right now stays in view while you type instead of disappearing until typing ends, and typing with a hardware or floating keyboard no longer hides the Dock.
- Double-tapping a window's title bar again after Fill or Zoom now gives the window its size from before even after Dock changes, menu bar slides or a small drag that snaps back. It used to stop responding until you picked another layout.
- Window > Bring All to Front now brings smaller windows hidden behind a larger window in front of it, instead of leaving them covered.
- With the Stage Manager engine, and while the auto-hiding menu bar slides down, the first tap on a window's red, yellow or green button now works every time instead of sometimes doing nothing.
- With the Stage Manager engine on iPadOS 18, resizing a window from its top edge is now smooth all the way to the menu bar instead of jumping mid-drag.
- On iPadOS 18, iPadOS's grey pointer shape no longer shows behind the Mac resize pointers at window edges and corners.
- Recent Windows Strip no longer runs its window check in the background while turned off.

## 1.8.9

### New
- Mac Lock Screen: your Lock Screen looks like a Mac's, with a Mac clock, your picture and name above the unlock hint, Mac-style cards and, on iPadOS 15 and 16, a blurred wallpaper. Each part is optional. It's off by default: turn it on in Settings > Status Bar > Mac Lock Screen.
- Mac pointer: macOS's resize pointers at window edges and corners, on Stage Manager windows on iPadOS 18 (instead of iPadOS's grey circle with arrows) and at the resize corners of Aerial, Zetsu and MilkyWay4 windows. It's on by default on iPadOS 18; on iPadOS 15 to 17, turn on Mac Resize Pointers in Settings > Pointer.

### Fixes
- With the Stage Manager engine, a window of an app with its own size in App Window Sizes can now be moved partly off the screen's edges on iPads where it used to spring back inside (#20).
- With the Stage Manager engine, a tap on a Dock icon over a window no longer also brings that window to the front (#20).
- With the Stage Manager engine, a window dragged past the left or right edge of the screen from just below its title bar now stays there, as one dragged by its title bar does. It used to jump back inside.
- Hide Status Bar on Lock Screen in Settings > Status Bar now hides the Lock Screen's status bar on iPadOS 16 and 18 too. It used to stay there.

## 1.8.8.4

### Improvements
- Recent Windows Strip: minimized windows now fly into it and wait there, as with Stage Manager on a Mac. Tap or click one to swap it with the window in front, or drag windows in and out of it. The Home Screen keeps room for it, so it no longer covers icons. It's off by default: to use it on iPadOS 15 with Aerial, Zetsu or MilkyWay4, turn it on in Settings > Windows & Multitasking > Recent Windows Strip.
- Mac Switcher: swiping a window up to quit it now flies it away smoothly and keeps the Mac Switcher open, instead of jumping to the Home Screen (iPadOS 16 to 18 with the Stage Manager engine, and full-screen apps with Aerial).
- With Aerial 5 on iPadOS 15 and 18, apps you open into a window now take less memory and graphics work to draw (up to about 45 MB less), with the same look.

### Fixes
- With the Stage Manager engine and Automatically Hide and Show the Status Bar on, windows now reach the top of the screen, and their title bars slide down with the menu bar when it appears and back up when it hides, as with the other engines.
- Holding a click on one of your desktop files or folders, or on the empty desktop, now opens its menu instead of starting Home Screen editing.
- With Aerial, a window you locked with Aerial's Lock no longer snaps to a screen edge when you let go of it near one.

## 1.8.8.3

### New
- With the Stage Manager engine and Aerial, windows can now be moved partly off the left, right and bottom edges of the screen, as with Zetsu, so you can keep them out of the way. With Stage Manager this works on an external display too (#19).

### Fixes
- In some games, turning the game's volume down in the menu bar's Audio menu made it much louder and distorted. It now gets quieter as it should (#18).
- With the Stage Manager engine, a window you drag by its title bar now stays exactly under your finger or pointer, as with Aerial and Zetsu.
- With the Stage Manager engine, a minimized window now comes back exactly where it was, also one left partly off the screen or behind the Dock.
- The app's menus that scroll in the menu bar no longer move when you scroll over the Go menu.
- Opening the App Switcher now closes any open menu, a sticky note's menu too.
- Opening the App Switcher while typing in a sticky note, its name or a desktop icon's name now finishes the typing, as the Mac Switcher does.
- The Downloads stack's search now types right away when a Finder window is open.
- Sticky notes on a Home Screen page full of icons now move to the free space instead of hiding under the icons.
- On iPadOS 15, the Cut, Copy and Paste menu now comes back over the text you're editing on the desktop after you turn the iPad.
- With an external display connected, the window buttons in the display's menu bar no longer take the keyboard away from the app you're using on the iPad.

## 1.8.8.2.1

### Changes
- The Recent Windows Strip is now off by default, so your desktop stays as you know it. To use it on iPadOS 15 with Aerial, Zetsu or MilkyWay4, turn it on in Settings > Windows & Multitasking > Recent Windows Strip.

## 1.8.8.2

### New
- When an app's menus don't all fit in the menu bar, as in portrait, swipe or scroll them sideways, or tap the arrow at their end, to reach the rest instead of losing the last ones. Settings > Status Bar > Scroll Menus That Don't Fit (on by default).
- Recent Windows Strip: your recent windows wait at the side of the desktop as small pictures, as with Stage Manager on a Mac. Tap or click one to bring it forward. On iPadOS 15 with Aerial, Zetsu or MilkyWay4: Settings > Windows & Multitasking > Recent Windows Strip (on by default).
- Sticky notes on any Home Screen page. Drag a note to the side of the screen and hold it there to take it to the page on that side, or choose Move to Page in its menu. Notes on a hidden page hide with it.
- Each sticky note shows its name in its top bar (its first line, until you name it). Double-click or double-tap the bar, or choose Rename in its menu, to change it. A note moved to the Trash keeps its name.

### Improvements
- Sticky notes are easier to move. Drag the new top bar to move a note at once, even while typing in it. A short hold anywhere else lifts it with a finger, and a mouse or trackpad drag never starts typing.

### Fixes
- On iPadOS 15 and 16, where iPadOS shows no icon for connected AirPods, the menu bar now shows a headphones icon that opens the AirPods menu.
- Choosing a menu bar item that lies over a Finder window no longer brings that Finder window to the front.
- With Enable Windowing off and Stage Manager on, the menu bar now names the window in front, not the first app of its stage.
- With Enable Windowing off and Stage Manager on, Force Quit of one app no longer quits the other apps in its stage.
- With an external display connected, tapping or clicking a window on the iPad or on the display now makes that app the active one, also after you use the display's menu bar, as on a Mac.
- Closing an external display's last app from its menu bar no longer leaves the display without its menu bar and Dock, and its menu bar no longer keeps showing an app that was closed.
- On an external display with Automatically Hide and Show the Menu Bar, the menu bar now stays while the pointer is on it over a full-screen app.
- The Mac pointer no longer stays off, showing iPadOS's round pointer, when another tweak only touches the pointer. Settings > Pointer now says when the Mac pointer isn't shown, why, and what to do.
- Resizing a sticky note next to app icons, widgets or the page dots no longer moves or shifts the note when you let go. It now stops at them.
- A sticky note or a desktop rename being typed is no longer drawn sideways after you turn the iPad.
- After Rename from the Downloads stack, the Dock no longer covers the bottom row of the on-screen keyboard.

## 1.8.8.1.1

### Fixes
- The AirPods menu now works with real AirPods on iPadOS 17 and 18: click or tap the AirPods icon in the menu bar.
- With an external display connected, each screen's menu bar now shows its own app, menus and traffic lights, instead of the same app showing on both.
- On smaller iPads in portrait, the menu bar's menus no longer run into the icons and clock on the right. When space is short, the date hides first.
- Opening the Mac Switcher now closes any open menu and the Downloads stack, instead of leaving them on top of it and open after it.
- Typing in a sticky note now ends, with your text kept, when an app goes full screen or you open Spotlight from the keyboard.
- In landscape on iPadOS 16, the Cut, Copy and Paste menu in sticky notes, desktop renames, Finder and TextEdit now appears next to the text instead of behind the menu bar.
- In Finder, Show in Enclosing Folder from the Downloads stack now selects the item in a new window too, and a selected item stays highlighted when you resize the window or its thumbnail appears.

## 1.8.8.1

### New
- Sticky notes on the desktop: hold the desktop and choose New Sticky Note, tap a note to type in it, drag its bottom corners to resize it, and hold it to change its color or move it to the Trash (Settings > Desktop > Show Sticky Notes).
- AirPods menu (iPadOS 15 and 16 for now): click or tap the AirPods icon in the menu bar to see the battery of each AirPod and the case, change Noise Control or disconnect, as on a Mac (on by default: Settings > Status Bar > AirPods Menu).
- Dock Background in Settings > Dock gives the Default or Frosted Dock your color at any opacity, from see-through to solid.
- Home Minimizes Windows adapts: with a trackpad or mouse connected, going Home leaves your windows where they are, as on a Mac, and by hand it still minimizes them (Settings > Windows & Multitasking > Adapt to Trackpad & Mouse).
- Open With in Finder and on the desktop: a file's menu lists the apps that open it, as on a Mac, so an .ipa opens straight in TrollStore.
- Dock Downloads stack: your newest download is now always at the bottom, and every item has a menu (hold it, or click it with two fingers) with Open, Open With, Quick Look, Share, Rename, Get Info and Move to Trash.

### Improvements
- When your iPad is plugged in but not charging, the battery menu now says why, and its Battery Settings opens Battery Health.
- Clean and Respring in Finder now shows how much space was freed once your iPad is back.

### Fixes
- An app's own menus in the menu bar now show up within about 2 seconds after you switch to it with Command-Tab or the Dock, and a tap on a title as they appear opens it the first time.
- In Finder, a right click (a two-finger click or tap on the trackpad, or a mouse's right button) now opens the menu of a file, a folder, the empty space or a drive, as a long press does.
- An app opened from the share sheet or by AirDrop now opens as a window when apps open as windows, as from its Dock icon, with every window engine.
- Fixed Sileo's and Zebra's queue in a window: the queue bar could disappear, and tapping Queue then only dimmed the window.

## 1.8.8

### New
- App Window Sizes, right under Window Size in Settings > Windows & Multitasking, lets you give an app a window size of its own, so it opens the way that suits it: Small, Medium, Large, Fill or iPhone, a tall window where most apps show their iPhone layout. You can still resize the window.
- Magnify Traffic Lights in Settings > Windows & Multitasking now works with a trackpad or mouse too: the window button under the pointer grows a little, less than under a finger, so you can see which one you're about to click. A click stays a plain click.

### Improvements
- A new window now opens a step down and to the right of the others when there's room, with every window engine, so the windows behind it keep their title bars and buttons in view.

### Fixes
- An app's own menus in the menu bar now appear right after the app opens, instead of up to a minute later.
- A window you make full screen with the green button now comes back at the place and size it had, with every window engine.
- With the Stage Manager engine and Fit to Window, the other windows now keep their tiles while a tiled window is full screen, as with the other engines, and that window goes back into its tile without asking where it goes.
- With Fit to Window, a minimized window now keeps its tile when a new window joins the tiles, and going Home while a tiled window is full screen no longer loses the tiles: the windows go back into their tiles when you open them again, with every window engine.

## 1.8.7.9

### Fixes
- A tap or click on iPadOS's own icons in the menu bar, such as the AirPods icon, no longer opens Control Center while the menu bar shows its Control Center icon. That icon and the swipe down from the top right still open it.
- With Aerial 5, the window behind no longer flashes at its edges when a Finder window opens or closes, when you minimize or close a window, or when you use the Mac Switcher.
- After a respring, the icons on the right of the menu bar no longer shift sideways for an instant when you unlock.

## 1.8.7.8

### Fixes
- Fixed a rare SpringBoard crash with another tweak that turns on Do Not Disturb when an app opens (#14).
- After a respring, iPadOS's own Wi-Fi icon no longer appears for a moment next to the menu bar's when you unlock, and with Airplane Mode on, the airplane icon no longer slides over the Wi-Fi icon (#14).

## 1.8.7.7

### Fixes
- Automatic Crash Recovery no longer turns MacStatusBar&Dock off after SpringBoard crashes that show only iPadOS's own code while other tweaks run in SpringBoard (#14). If SpringBoard keeps crashing, it still steps in to stop the loop.
- Report a Problem now says what caused SpringBoard's recent crashes, including those Automatic Crash Recovery didn't act on, as far as it can tell. Automatic Crash Recovery's notice shows the cause too.
- When SpringBoard crashes in one of MacStatusBar&Dock's features, Automatic Crash Recovery now more often turns off only that feature instead of the whole tweak.
- Fixed some apps' badges (like an update count) going missing from the Dock or the Home Screen after a respring.

## 1.8.7.6

### Fixes
- After a respring, SpringBoard no longer freezes on some iPads with Finder on and Show Trash in Dock off.
- With a light Status Bar Background color, SpringBoard no longer crashes now and then when you pull down Notification Center, open Control Center or the App Switcher, or switch to a full-screen app.
- With the Stage Manager engine, SpringBoard no longer crashes in the rare case that iPadOS fails to set up an app's window.
- The battery menu, the number inside the battery icon and what VoiceOver says for the battery no longer get stuck on an old level or power source until a respring.
- After a respring, the menu bar no longer shows two Wi-Fi icons for a while, and on iPadOS 15 and 16, iPadOS's own status bar no longer appears instead of the menu bar when you unlock after waiting on the Lock Screen.
- On iPadOS 15 and 16, starting to pull down Notification Center and letting go no longer leaves the right side of the menu bar broken until the next minute.
- The Status Bar Background color no longer gets lighter each time you leave full screen or close Control Center, and with Background set to Off, none of it stays behind.
- With the Stage Manager engine on iPadOS 17 and 18, the menu bar's text over a full-screen app that shares its desktop with other windows is now readable.

## 1.8.7.5

### Improvements
- A light Status Bar Background color now turns the menu bar's text and icons dark, so a white bar stays readable, also with the Mac Control Center open.
- The Mac Switcher now shows your Desktop Picture as its background and in the desktop thumbnails, as the Home Screen does.
- A window you move partly behind the Dock now stays there when the iPad turns, and goes back there when you double-tap its title bar to undo Fill or Zoom, with every window engine.
- The crash protection now turns off less: a larger Menu Bar Size that makes SpringBoard crash is set back to Small, and when it stops one part, the whole tweak no longer turns off right after. Settings keeps offering Turn Back On for every part it turned off.
- Tint Resize Handles, Dark Mode and an app's own tint now recolor the resize handles of open windows at once, with every window engine.

### Fixes
- Run on Power Adapter and Charge Limit no longer stop working until switched off and on again.
- On iPadOS 15, an app dragged from the Dock onto the Trash now leaves the Dock, and the icons stop jiggling right after the drop. The app shows up on the Home Screen only once, also after Remove from Dock.
- With the Stage Manager engine, the red light on an app's last open window now quits the app, as Force Quit does, so its Dock dot goes at once, also when the app has a minimized window.
- With the Stage Manager engine, the resize handles no longer disappear when another window comes to the front, and a Resize Handles change shows on open windows at once.
- With the Stage Manager engine, an app quit from the App Switcher no longer shows its old picture when opened again, and minimized windows use less memory.
- With the Stage Manager engine, minimizing a window right after restoring it no longer shows an empty window or leaves its picture on screen.
- With the Stage Manager engine and Home Minimizes Windows on, one Home press now also closes an open folder, as with the other engines.
- With Zetsu and MilkyWay4, making a tiled window full screen no longer makes the other window jump to fill the screen and back.
- With MilkyWay4, windows on other Mac Switcher desktops no longer count as open on the one you see, and Launch As Window no longer opens a second window of an app that has one.
- In Activity Monitor, sorting by CPU Time now really sorts by CPU time.
- A damaged Choicy setting can no longer stop the tweak's background helper (SSH, engines, Sleep Guard) from running.
- Updating from the old separate packages no longer leaves a part switched off while Settings shows it on. If an earlier update left one that way, this update fixes it.
- Cleaning with iCleaner Pro from Finder now always shows its result, also when other packages are installed meanwhile.
- Removing the tweak now also removes all of its diagnostic files and the Finder iCleaner panel's last answer.

## 1.8.7.4

### Improvements
- Battery Percentage in Icon now works with one switch: there is no need to turn off Battery Percentage in Settings > Battery first.
- Folders in Finder now look like macOS folders, the same as on the desktop.
- After a respring onto the Lock Screen, the menu bar there is no longer redrawn on every frame for the first 12 seconds.
- With no hardware keyboard attached, the iPad does less background work while windows are open.
- Scrolling with a trackpad or mouse while a Finder window is open now takes the iPad less work.
- The Dock does less work when you open or switch apps.

### Fixes
- The battery number inside the battery icon is now readable at every charge level.
- Apps that iPadOS closed in the background to free memory keep their App Switcher card again, as on a stock iPad.
- With Finder switched off, Activity Monitor and Display Settings no longer keep the keyboard from your apps, and their window shortcuts work.
- With the Stage Manager engine and Open Apps as Windows off, a minimized window opened from the Dock at the Home Screen comes back as its window instead of full screen.
- An app brought to the front no longer pops up its on-screen keyboard by itself after a hardware keyboard was disconnected.
- Turning Charge Limit or Run on Power Adapter off, or changing the limit, now works right away after installing other packages, instead of only after a restart.

## 1.8.7.3

### Fixes
- Turning off the Mac Switcher while a desktop was sliding in no longer crashes SpringBoard.
- The crash protection now also catches SpringBoard freezing again shortly after every start, instead of leaving the iPad stuck until a reboot.
- With the Stage Manager engine, Swipe Up to Quit now quits the whole app, not only the window you flicked, when the app has more than one window.
- An app you quit from the App Switcher no longer opens again when you go back to the desktop its window was on.
- With Magnify Icons off, Remove from Dock is back in a Dock app's menu.
- With the Stage Manager engine, a window dragged down by its title bar and let go above the Dock no longer slips under the Dock later.
- With Keep Covered Windows in Front on, Minimize in the App menu now minimizes the app the menu bar shows, not the small window kept in front of it.
- With TextEdit, Activity Monitor or Display Settings in front, the menu bar no longer shows Finder's File, View and Go items, which acted on a Finder window in the background.
- Holding the tweak at its current version (ignoring its updates) no longer lets other window engines load next to the chosen one, and switching it or its parts off works again.
- With MilkyWay4, Swap Half and Quarter in the Window menu is no longer always greyed out.
- With Aerial 3.0, scrolling inside a window tiled by Fit to Window no longer takes it out of the tiles.

## 1.8.7.2

### Fixes
- Moving an app icon in the Dock no longer freezes the iPad until SpringBoard restarts.
- Swipe Up to Quit in the Mac Switcher now works in landscape: a window flicked up quits its app wherever you let go, unless it is on a desktop or +, and so does a two-finger swipe up on a trackpad.
- With Menu Bar Size at Medium or Large, the lock icon on the Lock Screen now sits below the menu bar instead of under it.

## 1.8.7.1

### Fixes
- With Aerial 5.1, a messaging app that used to open full screen first now opens from the Dock straight into its window, quickly and with its Dock icon bouncing, and the Home Screen no longer moves while it opens.

## 1.8.7

### New
- Display Settings for an external display: its Menu Bar Size, auto-hiding menu bar, Dock (size, magnification, auto-hide and Trash), Window Size and New Windows Open at Fill can each differ from the iPad's, as on a Mac. Open it from the menu bar's new Display menu or in Settings > Desktop > Displays.
- A display starts with your iPad's settings and follows them until you change one for it, and Use iPad Settings puts them all back. Each display you connect keeps its own.
- With the Stage Manager engine, an external display now has desktops of its own in the Mac Switcher, as on a Mac. Open it there from that display's Apple menu or with Control-Up, and Control-Left and Control-Right switch its desktops.

### Improvements
- On an external display, the auto-hiding menu bar now hides and comes back with the pointer on that display, apart from the iPad's menu bar.
- Settings > Keyboard now starts with your own shortcuts: KeyPilot's row while it's installed, then Custom Shortcuts and Window Tiling Shortcuts. The Mac key switches follow them.
- Window Tiling Shortcuts and Custom Shortcuts are now on for new installs. An update keeps your setting.
- Custom Shortcuts can now record keys that a built-in shortcut uses, such as Window Tiling's: yours takes their place, and Settings says which one. The footers in Settings > Keyboard say which keys are shared.

### Fixes
- With the Stage Manager engine, pushing the pointer to an external display's bottom edge while a window is open on the iPad no longer crashes SpringBoard into Safe Mode.
- On an external display, windows keep their title bar and red, yellow and green buttons when the iPad goes to its Home Screen. They used to lose them.
- A screenshot taken by swiping in from a bottom corner no longer shows a huge Apple logo on the screen, as a user reported.
- Menus taller than the screen, such as the Window menu on a small external display, now fit and scroll. Their last rows used to be out of reach.
- With an external display connected, the iPad's auto-hidden menu bar comes back again when the pointer reaches its top edge.
- With an external display connected, the Mac Switcher on the iPad shows your wallpaper behind it again instead of a blur.
- Pushing the pointer down from an external display onto the iPad no longer opens the Mac Switcher there.
- With an app in front on an external display, switching the iPad to an empty desktop in the Mac Switcher now stays there. It used to take another desktop for the current one a moment later.

## 1.8.6

### New
- Charge Limit in Settings > Battery > Battery Health (Battery Health & Charging on iPadOS 16 to 18), off until you pick a limit: while the iPad stays plugged in, charging stops at 80, 85, 90 or 95% and starts again 5% lower, so the battery wears less. Plugged in above the limit, the iPad uses its battery down to it first.
- Run on Power Adapter, on the same page and off until you turn it on: while the iPad is plugged in, the power adapter runs it and the battery keeps the charge it had, as on a Mac. The battery rests and goes through hardly any charge cycles.
- While either one holds the charge, 0 mA was measured going into or out of the battery on all four test iPads, iPadOS 15 to 18.
- Current limits: under heavy load the battery can still help the adapter in short bursts, and with some fast USB-C adapters an iPad plugged in above the limit stays there until you unplug it, instead of coming down. Where an iPad can't pause charging with an adapter, Settings and the battery menu say so and it charges as usual.
- Swipe Up to Quit in the Mac Switcher, on by default: flick a window up to quit its app, as in the App Switcher, or swipe it up with two fingers on a trackpad. Dragging a window to a desktop still moves it. The switch is in Settings > Windows & Multitasking.
- Magnify Traffic Lights in Settings > Windows & Multitasking, on by default: touch a window's red, yellow and green buttons with a finger and they grow, with their symbols, so the one you want is easy to hit. Slide to another, lift to use it, or lift away to cancel. A click with a trackpad or mouse stays a plain click. A drag that starts on the buttons now opens them instead of moving the window, so start the drag elsewhere on the title bar.
- Snap Windows to Edges in Settings > Windows & Multitasking, on by default: turn it off and a window you move stays where you let go. With the Stage Manager engine on iPadOS 17 and 18, iPadOS itself still lines up a side you resize.

### Improvements
- Show Apps' Own Menus is now on by default, and the update turns it on for everyone, so Safari, Chrome, Reynard and other apps show their own menus in the menu bar. You can turn it off in Settings > Status Bar.
- While charging is held, the battery menu says Charging On Hold, and on iPadOS 16 and 17 the menu bar's battery shows a plug instead of the charging bolt, as on a Mac.
- Settings > Windows & Multitasking is regrouped: the Mac Switcher's switches, with Recent Apps with Left-Edge Swipe, come right after Windows, the switches for how windows behave are together under Window Behavior, and Prewarm Apps and Keep Tailspin Off are under Advanced. Your settings stay as they were.
- Show Trash in Dock in Settings > Dock is now on for new installs. An update keeps your Dock as it was.
- On an external display with Stage Manager, an app you open there now joins that display's desktop as a window, at your Window Size and next to the windows already there. It used to open alone.
- Windows on an external display now snap to its edges, its menu bar, its Dock and its other windows, as on the iPad.
- On iPadOS 18, Desktop Picture now shows on an external display too, as on a Mac.
- An external display's Dock now has the Trash, as a Mac's desktop always does, also while Show Trash in Dock is off for the iPad.

### Fixes
- Custom Shortcuts now work with any app in front, not only on the Home Screen, also the ones that use only Option.
- In the Mac Switcher, a window let go on a desktop's name now moves to that desktop. It used to go back to its place.
- On an external display, closing the last window now leaves that display's desktop empty. The window used to stay open, or an older one came back.
- Escape now closes the App Library on an external display too.
- The Downloads stack in an external display's Dock now stays open with that Dock, instead of closing with the iPad's.

## 1.8.5

### New
- Desktop Picture in Settings > Desktop puts a picture behind the first Home Screen page, where the desktop is: one from Photos, one you add in the Files app, such as your Mac's wallpapers, or one of iPadOS's own. The Lock Screen and your other pages keep your wallpaper.
- Show Apps' Own Menus in Settings > Status Bar, off until you turn it on: the menu bar also shows the app's own menus, such as Safari's File, View, History, Bookmarks and Tabs, as on a Mac. Tap a command to run it, no keyboard needed.
- Custom Shortcuts in Settings > Keyboard, off until you turn it on: record a key combination to open an app or a link, arrange the front window or go Home. It's based on KeyPilot by wanghuangjie, and while KeyPilot is installed you can import its shortcuts.
- With the official iCleaner Pro installed, Finder's sidebar has an iCleaner row: it runs a clean, or a clean and respring, from a Mac-style panel and shows how much space was freed.

### Improvements
- Recent Apps with Left-Edge Swipe in Settings > Windows & Multitasking now works on iPadOS 16 to 18 with Stage Manager, not only on iPadOS 16.

## 1.8.4.4

### Improvements
- On an external display, everything on the menu bar now follows Menu Bar Size in Settings > Status Bar, not only the Apple logo, and windows there start below it.

### Fixes
- With Recent Apps with Left-Edge Swipe, a tap on the desktop or the Dock, or opening the Mac Switcher, now puts the strip of recent apps away. It used to stay out.

## 1.8.4.3

### New
- When a full-screen app or game hides the menu bar, push the pointer to the top edge or swipe down from the very top to show it, with the app's red, yellow and green buttons. The red one leaves the app, and the bar hides again by itself.
- Recent Apps with Left-Edge Swipe, a switch in Settings > Windows & Multitasking, off until you turn it on, with Stage Manager on iPadOS 16: a swipe from the left edge brings back the strip of recent apps; tap one to open it. With the Dock on the left, the left edge stays the Dock's.

### Improvements
- On iPadOS 16 to 18, Respring in the Apple menu now restarts SpringBoard once instead of twice, so the iPad is ready sooner.

### Fixes
- On the desktop, the arrow keys now keep working after Quick Look closes, and a click into a window gives that window the keys, even where a desktop icon is behind it.
- In Finder, moving between Quick Look previews now includes files added to the folder while Quick Look is open, and skips files removed from it.
- If neither Choicy nor the official iCleaner Pro is installed, the install now says which iCleaner Pro to get.

## 1.8.4.2

### New
- Finder now shows folder sizes in its list and in Get Info, worked out in the background, so you can keep working while they come in.
- Quick Look in Finder now previews Office files and CSV too, and you can move between previews with the arrow keys or a swipe.
- Finder sorts by Name, Date Modified, Size or Kind: click a column header to sort by it, and click it again to reverse the order. You can also sort from the View menu.
- On the desktop, with an item selected, the arrow keys move the selection and Space opens Quick Look, as in Finder.
- Battery Percentage in Icon in Settings > Status Bar, off until you turn it on: the battery level shows as a number inside the menu bar's battery icon.
- Clock timers in the menu bar, and dragging the time bar in the card of what's playing, now work on iPadOS 15.6.1 and 16.7.7 too, as on 17.5.1 and 18.5.

### Fixes
- An app you drag from Finder to the desktop now gets its real icon as soon as it's copied, instead of staying white.
- MacStatusBar&Dock now needs Choicy or the official iCleaner Pro.

## 1.8.4.1

### New
- Keep Covered Windows in Front in Settings > Windows & Multitasking, off until you turn it on: when a window comes forward, a smaller window it would cover completely stays in front of it, so you don't lose it behind the bigger one. It works with Aerial, Zetsu and MilkyWay4, and its row isn't shown with Stage Manager.

### Improvements
- With Double-Tap a Title Bar to set to Zoom in Settings > Windows & Multitasking, a double tap now makes the window as large as it fits while keeping its shape, centred. Fill still fills the desktop edge to edge, and a second double tap gives the window its size from before.
- Icon Size in Settings > Dock now says that the Dock stops growing once it fills the screen.

### Fixes
- A window hidden behind a bigger one now comes back with its Dock icon, Command-Tab or the Mac Switcher. Window > Bring All to Front brings the front app's windows above the others, and the Window menu lists them so you can pick one.
- With Stage Manager, turning the iPad keeps the window you're using in front, and right after a respring that changed the Dock's auto-hide, a turn keeps your windows in their layouts.
- Show App Library in Dock applies at once on iPadOS 16 and later. On iPadOS 15 it takes effect after a respring, and Settings > Dock now says so.
- The Dock's magnification now stays under a resting pointer, also when the Dock changes under it, and still eases out when you tap the screen.

## 1.8.4

### New
- Live Activities in Menu Bar in Settings > Status Bar, on by default: what's playing and your calls show as small pills next to the status icons, as on a Mac, and a tap on one opens a card to control it.
- On iPadOS 17.5.1 and 18.5, Clock timers show there too, and you can drag the time bar in the card of what's playing to skip ahead or back.
- One that has ended stays greyed out for a few minutes, then goes. Activities, under the switch, turns each kind off.
- Animate Opening Applications in Settings > Dock, on by default: an app's icon bounces in the Dock while the app opens, as on a Mac. Nothing bounces while Reduce Motion is on.
- Dock Style in Settings > Dock: Default, Glass Shelf (the glass Dock of Mac OS X 10.5 to 10.9, with its reflections) or Frosted (the flat Dock of 10.10 to 10.15).
- Automatically Hide and Show the Dock (Settings > Dock). The Dock hides until you swipe up from the bottom or move the pointer to its edge, with every window engine. It's off until you turn it on, and it replaces Stage Manager's own Dock option.

### Fixes
- Globe-Control keys that Window Tiling Shortcuts can't act on at that moment now go on to iPadOS, so iPadOS 15's own Split View keys work.
- With Stage Manager and windows of several apps, Globe-Control-C and Globe-Control-R now act on the front window, and the Shift arrangements take in the other apps' windows behind it.
- With a keyboard layout such as Turkish F, Window Tiling Shortcuts now use the key that types F, C or R, wherever it sits.
- Finder and TextEdit windows zoom at once again on a title-bar double tap, and after Zoom, Globe-Control-R gives them their size from before.
- After you move or resize a window by hand, Globe-Control-R no longer takes it back to an older size.
- In Edit Home Screen, Launchpad grows with the other Dock icons under the pointer again, and a Trash that fills up while you edit shows that it's full.
- With Launchpad Icon off in Settings > Dock, the App Library icon keeps its own look in Edit Home Screen.
- With Stage Manager, tapping an app in the App Switcher right after a swipe up no longer crashes SpringBoard.
- With Aerial, arranging windows from a full-screen app no longer minimizes the windows behind it, and a window minimized before a respring comes back where it was.
- With Stage Manager, moving the Dock to the left or right no longer brings the window behind to the front.
- On a TV with Stage Manager, the green button goes to full screen at the first press.

## 1.8.3.1

### Fixes
- Double-Tap a Title Bar to now shows in Settings > Windows & Multitasking with Stage Manager as the window engine, and with no window engine, where it sets Finder and TextEdit windows.
- New Windows Open at Fill no longer shows in Settings > Windows & Multitasking while no window engine runs, since it does nothing then.
- With an accessibility feature such as Full Keyboard Access on, the green button of Finder and TextEdit windows no longer sits below the other two.
- Globe-Control-R (Return to Previous Size) now brings a window back fully on screen after you turn the iPad.
- With the Dock on the left or right, Finder, Downloads and the Trash now stand upright in Edit Home Screen, and keep their size when the pointer is over the Dock.
- The Dock's switch in Settings > Dock is now called Mac-Style Dock.

## 1.8.3

### New
- Window Tiling Shortcuts in Settings > Keyboard, off until you turn it on: macOS 15's Globe-Control keys tile the front window, such as Globe-Control-Left for the left half or Globe-Control-F to fill the screen.
- The shortcuts use the Globe key. On a keyboard without one, set another key to Globe in Modifier Keys on the same page.
- New Windows Open at Fill in Settings > Windows & Multitasking: new windows fill the desktop, and Fit to Window doesn't tile them. Off until you turn it on.
- Double-Tap a Title Bar to in Settings > Windows & Multitasking: pick Fill, Zoom or Minimize, as on a Mac, and a double tap on a window's title bar does it with every engine. It starts at Do Nothing.
- Other tweaks can now tile windows and go Home through MacStatusBar&Dock. KeyPilot by wanghuangjie is the first: it adds your own shortcuts for apps, window layouts and URLs, and Settings > Keyboard has a row to get or open it.
- In Edit Home Screen, the Dock's Finder, Launchpad, Downloads and Trash jiggle with your other icons and no longer open when tapped. On iPadOS 15 to 17, SnowBoard's double-tap menu works on them too.

### Fixes
- With Aerial 5, Fit to Window's question now lines up with your windows, as with the other engines.
- With the Dock on the left or right, Handoff and recent app icons no longer show up sideways.
- With Stage Manager and Fit to Window, a window you place with the Window menu now stays there when you turn the iPad, and joins the tiles again when the next window opens, as with the other engines.
- The Globe + Option/Control volume keys now change the volume once for every tap. Some taps used to do nothing.
- A full-screen app no longer shows a thin dark line above the menu bar.

### Thanks
- Thanks to wanghuangjie ([KeyPilot](https://github.com/wanghuangjie/KeyPilot)) for the window API design and its first version.

## 1.8.2.2

### Fixes
- With the Dock on the left or right, long-press menus on Dock icons read from top to bottom and point at their icon, and wide previews such as widgets stay on screen.
- With the Dock on the right, the Mac Control Center no longer covers it.
- With the Dock on the left or right, windows follow it when its size changes, for example when recent apps come and go.
- With Stage Manager and the Dock on the left or right, minimizing the last window on a desktop now goes into its Dock icon.
- With Zetsu and the Dock on the left or right, a minimized window comes back where it was.
- With the Dock on the left or right, Fit to Window's question sits centred over its choices.
- Typing in the Downloads stack's search with a hardware keyboard on iPadOS 18 no longer moves the panel off the screen.

## 1.8.2.1

### Fixes
- With Control Center Style set to Mac, changing a module's size from the module itself, such as Uptime's Module Size, no longer crashes SpringBoard.
- After a respring, a window filling another desktop still fills it when you move the Dock with Position on Screen.
- With Stage Manager, a window in half of the screen keeps its half when you move the Dock straight from one side to the other with Position on Screen.

## 1.8.2

### New
- Position on Screen in Settings > Dock puts the Dock on the left or right in landscape, leaving your windows more height. In portrait it stays at the bottom.
- Windows on every engine, Home Screen icons, the clock's Today drop-down and Mac-style banners keep clear of a side Dock. Over a full-screen app, move the pointer to that edge to bring the Dock out.

### Fixes
- With a trackpad, a two-finger scroll down over the Home Screen beside a window no longer opens the App Library.

## 1.8.1.2

### Fixes
- With Aerial 5.1, a window on another desktop is visible again after a respring or a window engine change. It used to stay invisible.

## 1.8.1.1

### Fixes
- Changing the window engine from Stage Manager and back no longer empties the current desktop or leaves its window off the screen.
- On iPadOS 18, letting go of a Notification Center pull over a full-screen app no longer leaves you without the menu bar.
- On iPadOS 17, the same pull no longer collapses the right side of the menu bar.
- On iPadOS 18, with seconds showing in the clock, the same pull no longer cuts off the time at the screen's edge.
- On iPadOS 18, the menu bar no longer shows two Wi-Fi icons after the green button takes a window full screen.

## 1.8.1

### New
- Mac Control Center on iPadOS 18: Connectivity, Display, Sound and Now Playing are now Mac tiles above your other controls, and Wi-Fi, Bluetooth, Display and Sound open their own pages. Add a Control offers them too.

### Improvements
- About This iPad looks like macOS's About This Mac.
- With the Stage Manager engine, a tap on a full-screen window keeps a smaller window in front of it, and a tap or slide on the menu bar no longer moves windows. A slide in a window behind no longer brings it forward.
- Fit to Window asks where a third window goes before the app opens, with every engine, and a Spotlight pick no longer closes the question.
- With the Mac Switcher off, windows keep their title bar in the App Switcher and come back smoothly.
- With Zetsu, a new window now steps aside from the one under it, as with the other engines.
- On iPadOS 18, Esc closes the Mac Control Center, a long pull no longer moves its tiles, and it shows which app is using the camera or microphone.
- Haptic Touch menus: Aerial 5's Open in Aerial and Remove Stage State rows are hidden while Aerial is your window engine, and MilkyWay4's Launch As Window is hidden in the App Library.

### Fixes
- Show Page Dots off stays off: the dots no longer come back after closing a folder or entering edit mode.
- With the Mac Control Center and Apple's camera, microphone or location indicator showing, a tap on the menu bar's Control Center icon closes Control Center instead of opening the privacy list.
- A notification tap on the Lock Screen opens the app in its window instead of full screen.
- After a respring, the first full-screen app opened from the Lock Screen shows the Mac menu bar instead of the stock one.

## 1.8.0.1

### Fixes
- With Control Center Style set to Mac, SpringBoard could crash and drop into Safe Mode at a slow start, most likely right after an install. It no longer does.

## 1.8.0

### New
- Mac Control Center: Airplane Mode, Wi-Fi, Bluetooth, Display, Sound and Now Playing as on a Mac, above your other controls. Choose Mac in Settings > Status Bar > Control Center Style (on iPadOS 18 it holds Apple's own controls).
- Control Center Style also offers iPadOS and BigSurCenter, and only the chosen one loads. You keep your current one until you pick another.
- Banner Style in Settings > Status Bar replaces Mac-Style Banners: Mac, iPadOS or Destra banners, and only the chosen style loads.
- Window Size in Settings > Windows & Multitasking: new windows open Small, Default or Large, with every window engine.

### Improvements
- New windows open at the same size and step aside the same way with every engine, and the Window menu's Small and Large match Window Size.
- Fit to Window works the same with every engine: windows keep their places when one closes or another joins, and a minimized window keeps its tile.
- With Aerial, an app the green button takes out of full screen opens beside your windows, not on top of one, as with Zetsu and MilkyWay4.
- With Aerial, Zetsu and MilkyWay4, apps opened from other launchers open in their window, as from the Dock, not full screen.
- The menu bar's Control Center icon lights up while Control Center is open, and a second tap closes it.
- Mac Switcher: a swipe up opens it the same way iPadOS opens the App Switcher.
- Downgrading, or an untested iPadOS version where MacStatusBar&Dock stays off, gives back the tweaks it keeps from loading.

### Fixes
- On iPadOS 16, the first tap on the menu bar after a respring works. It used to do nothing.

## 1.7.9.2

### Fixes
- Stage Manager engine: a drag on a window no longer resizes a smaller window behind it.
- Stage Manager engine: apps opened from other launchers, links or Spotlight bring their window to the front, as the Dock does.

## 1.7.9.1

### Fixes
- Stage Manager engine: opening an app from the Dock, the App Library or the Home Screen now brings its window to the front, also when another window covers it completely.

## 1.7.9

### New
- Battery menu: tap the battery in the menu bar for Low Power Mode, Sleep Guard and Battery Settings. A new Control Center icon next to the clock opens Control Center. To go back, turn off Battery Menu in Settings > Status Bar.
- Home Minimizes Windows (on by default): swipe up from the bottom or press the Home button to minimize your windows and see the Home Screen. Opening an app brings its window back. It's in Settings > Windows & Multitasking.
- Folders in the Finder menu: choose Show in Finder Menu in a Home Screen folder's Haptic Touch menu to list it in the menu bar's Finder menu.
- App Icon Corner Radius in Settings > Desktop: choose how round the desktop's app icons are, from square to circle.
- Keep Tailspin Off in Settings > Windows & Multitasking (on by default on iPads with 2 GB of memory): stops an iPadOS diagnostics trace that uses tens of MB of memory.

### Improvements
- Battery Health and Sleep Guard now work even with another battery health tweak installed.
- Sleep Guard's description in Settings now explains how it saves battery.
- Settings search always finds the tweak's own settings.

### Fixes
- With Reduce Motion on, a steady swipe up goes Home instead of opening the Mac Switcher.
- With a keyboard, opening a menu bar menu no longer makes the app behind it look inactive.
- Settings on iPadOS 17 no longer crashes when you go back to it while it's loading.
- With Aerial, locking the iPad no longer brings back windows you minimized, and windows on other desktops stay there.
- On iPadOS 17 and 18, two-finger scrolling with a trackpad in the menu bar's Today panel scrolls up and down. It used to scroll sideways.
- The menu bar stays in place and works while a Home Screen folder is open. It used to slide behind the folder and ignore the first tap.

## 1.7.8.2

### Fixes
- Battery Health on iPadOS 15 and 16 shows your battery's Maximum Capacity, without a wrong warning that the battery couldn't be verified.

## 1.7.8.1

### Fixes
- Dock: the dot under an app shows only for apps you have open. An app iPadOS starts in the background by itself, such as Calendar after an iCloud calendar sync, got a dot though you never opened it, and now has none until you open it. Apps with a window on another desktop or minimized keep their dot.

## 1.7.8

### New
- Battery Health on iPad: Settings > Battery has the Battery Health page on every iPad, as on an iPhone (Battery Health & Charging on iPadOS 17 and 18), with the battery's Maximum Capacity and a Cycle Count row. Rows for iPhone-only features, such as Peak Performance Capability, are left out. If another battery health tweak is installed, the page is left to it.
- Sleep Guard, in a new Battery Use group on the Battery Health page, on by default: when the screen is off and the only thing keeping the iPad awake is a hold left behind by a process that's gone, such as a SpringBoard from before a respring, it clears that hold so the iPad can sleep. It never acts with the screen on or while something else keeps the iPad awake, such as audio, a download or a backup, and at most once in 30 minutes and 6 times a day. iPads stuck awake this way lost about 10 to 28% of their battery a day. While a hold is stuck and not cleared, an iPad Can't Sleep row shows since when.
- Activity Monitor is in Command-Tab while its window is open, also when it's minimized or on another desktop, with its icon and in the order you last used it. Picking it brings its window forward, and Command-Q closes the window. This doesn't depend on the Show in App Library switch.
- Swiping past the last Home Screen page no longer opens the App Library. The pages end at the last one, as they do at the first, and this update turns it off on every iPad. To get it back, turn on Swipe Past Last Page Opens App Library: on iPadOS 15 and 16 it's in Apple's Home Screen settings, next to the App Library's rows, and on iPadOS 17 and 18 in the Home Screen group of Settings > Dock. The Dock's Launchpad icon and the App Library's other ways in work as before.

### Improvements
- Less memory: the tweak's parts for apps now load only into apps, their extensions and SpringBoard, no longer into background system services. That saves about 1 MB in each of those services, up to tens of MB in all, depending on the iPad. Services that are already running let go of them when they next start, at the latest when the iPad restarts.
- Apps use a little less memory too, about 0.2 MB each: the Home Bar part now loads only into SpringBoard, and the audio mixing part adds some of its hooks only when an app first plays sound of its own.
- iPadOS 18: the tweak no longer lays out its menu bar inside Control Center's hidden status bar, so SpringBoard does about 10 ms less work each time Control Center opens or closes.
- With the screen off, the tweak's own timers stop: Activity Monitor's refresh (also while its window is minimized), the RAM & CPU tile in Control Center, a Dock check and the screen orientation readings. A 4-second timer in every app now runs only while that app is active. On iPads without Choicy, the tweak's helper no longer looks for Choicy's settings every 5 seconds, day and night.
- iPadOS 16 to 18: SpringBoard takes a hold that keeps the iPad awake as it starts, and now gives it back a minute later and before a respring from the tweak. A SpringBoard that went away still holding it, for example in an install's respring, could keep the iPad awake for days.
- Desktop with a trackpad or mouse: a click held still opens the desktop's menu after 0.75 seconds, as iPadOS's own menus do, so a click that pauses before a drag has more time. It was 0.45 seconds. A finger's hold stays as it was, and a two-finger click still opens the menu at once.
- Add to Folder is now called Add App to Folder, in an app icon's Haptic Touch menu and in its switch in Settings > Status Bar, Add App to Folder in App Menus.

### Fixes
- Mac Switcher with a finger: a swipe up that slows down before you lift goes Home. It could open the Mac Switcher. The Mac Switcher now opens after a short hold, with the finger still for a moment. A trackpad or mouse works as before. With Reduce Motion on, a hold opens the Mac Switcher as soon as iPadOS reads the pause, as before.
- Desktop: touching it keeps Finder's and Activity Monitor's windows active and in front, as on a Mac. A desktop icon can now be dropped on a Finder window that was over an app's window. The touch sent Finder's windows behind the app windows first.
- Desktop: a finger held for a moment and then moved down does one thing, the swipe down or the selection rectangle. Held a little shorter than the rectangle needs, it could open the App Library and draw the rectangle under it.
- Desktop: a finger held still but trembling a little opens the desktop's menu after 1 second. It could open nothing.
- The menu bar shows its Audio menu only while sound really plays. An app playing silently, such as a muted video preview, could show it with nothing to hear.
- With Aerial on iPadOS 15, after the green button the full-screen app shows at once, without a faint picture of the old window over it for a moment.
- Removing the tweak now really empties its list of the apps you quit, which iOS doesn't prewarm. iPadOS kept a copy of it, so a reinstall started with the old list.

## 1.7.7

### New
- Activity Monitor shows in the Dock while its window is open, also when it's minimized, as an open app with a dot. It's first among the recent apps, or after the Dock's apps when the Dock shows no recent apps, and it leaves when the window closes. Keep in Dock in its menu keeps it there.
- Finder: Share on an app, in Applications or any .app in Finder or on the desktop, hands it over as an .ipa named after the app and its version, for example to save it in Files. A drag into an app does the same. For an App Store app, a note says first that the copy only opens on iPads signed in with the same Apple ID. Nothing is decrypted. Apps over 2 GB can't be handed over this way.
- iPadOS 15 to 17: RAM & CPU is added to Control Center by itself, once, if it fits at the end without moving anything or making Control Center scroll. This happens the first time Control Center opens and closes after you install or update. If you take it out, it isn't added again, and with Memory Magic's tile in Control Center nothing is added. With BigSurCenter it shows after the next respring. On iPadOS 18, add it with Add a Control as before.

### Improvements
- Prewarm Apps in Settings > Windows & Multitasking is shown only where the tweak can control prewarming on that iPad. It could show where it did nothing.
- Prewarm Apps is off by default on iPads with 2 GB of memory, such as the iPad Air 2 and the 9.7-inch iPad Pro. If you never changed it, this update turns it off there. A setting you made yourself stays.
- Settings > Desktop has a new icon. Its footers now say that desktop icons are the files and folders in On My iPad > Desktop, separate from your app icons, and that Icon Size changes only the desktop icons.

### Fixes
- With Aerial on iPadOS 15, Activity Monitor opened from the App Library comes up as its normal window, in front. Since 1.7.5 it showed a black window, and it opened inactive.
- With Aerial on iPadOS 15 in landscape, apps' scroll bars sit at the window's right edge. In Fill Screen and the half layouts they sat further in, for example in the middle of a Bottom Half window.
- With Aerial on iPadOS 15, the green button zooms a window smoothly to full screen. It showed a blurred, frozen window for about a second first. Going back to the window no longer waits either.
- Desktop icons you drag follow your finger or pointer again. Since 1.7.2 the drag often showed nothing until the drop, almost always with a trackpad. The icons land where you let go, and icons dropped into a folder or the Trash leave the desktop at once.
- Desktop with a trackpad: a click that pauses before you drag on the empty desktop starts the selection rectangle. It could open the desktop's menu instead. A click held still opens the menu after the same hold time as a finger, and a two-finger click opens it at once.
- RAM & CPU and Activity Monitor: Available is now the memory apps can get without anything being compressed or closed (free, inactive and speculative memory), counted directly, and Used is the rest. Before, Available was what was left after the used memory, so an error in iPadOS's own counts could make it look lower, by about 1.2 GB on one iPad.
- iPadOS 17 and 18: the Home Screen no longer stutters for a moment about 20 and 90 seconds after a respring, or when the Wi-Fi menu closes.
- iPadOS 15 and 16: taps in the App Library reach it where a window of the tweak's own, such as Finder or Activity Monitor, is open behind it. They did nothing there.
- Desktop: a finger held for a moment and then moved down draws the selection rectangle only. It could also open the App Library, or show the desktop's menu for a moment.
- A Dock icon's menu takes taps where it covers a window, for example Activity Monitor's menu over its own window, and a tap beside the menu closes it.

## 1.7.6

### New
- An SSH control for Control Center, when OpenSSH is installed: a tap turns SSH on or off, and the SSH switch in Settings and the menu bar's SSH icon follow. A press and hold shows whether SSH is on, the iPad's address and the ssh command, and the reason when a switch didn't work. Add it in Settings > Control Center on iPadOS 15 to 17, or with Add a Control on iPadOS 18, where it's under Settings. With BigSurCenter on iPadOS 15 and 16 it works there too.

### Improvements
- iPadOS 18: in Add a Control, RAM & CPU is listed under Activity Monitor, with its icon, instead of under SpringBoard.

### Fixes
- Finder: an app dragged from Applications to the desktop, into a folder or onto the Downloads stack arrives as the app, with its icon, and opens it. It's named as the app's own folder, for example MobileTimer.app for Clock. Before, you got a folder with the app inside. It's a copy that opens the installed app, so after the app updates it still opens the current version, and moving it to the Trash leaves the app installed.

## 1.7.5

### New
- Settings has a Desktop page, right under Status Bar: Show Desktop Icons and Hide Desktop Icon Names move there from the Status Bar page, keeping your settings, and Icon Size is new.
- Icon Size for the desktop icons, from 40 to 96 points, in Settings > Desktop. The icons change as you drag the slider, their names and spacing follow, and every icon keeps its place. Until you change it, they keep your Home Screen's icon size. Home Screen app icons don't change.
- iPadOS 15 to 17: icon themes, such as SnowBoard's, change Finder, Launchpad, Downloads, the Trash (empty and full) and Activity Monitor like any app icon, with the theme's order and masks, and they follow a theme change right away. Without a picture in the theme they keep their own, shaped like your other icons. The identifiers for theme makers are in the README.
- Menus that open from the Dock and the Downloads stack sit over their icon with the Mac's arrow pointing at it, also when the screen's edge pushes a menu aside. The Dock's menus get it with Haptic Touch Menus set to Mac, the default.
- Prewarm Apps in Settings > Windows & Multitasking: iPadOS starts some apps in the background before you open them, so they open a little faster. Turn it off to keep that memory free on an iPad with little RAM. It stays on unless you turn it off.

### Improvements
- A shorter Settings sidebar on iPadOS 15 to 17: Notifications & Sounds and Focus & Screen Time each open a page with Apple's two pages on it. Links and search results that lead to Apple's pages still open them.
- The empty Ethernet row leaves the Settings sidebar while a trackpad or mouse and a keyboard are both connected. It comes back as soon as an adapter is connected or one of them is disconnected.
- Aerial, Zetsu and MilkyWay4: a window that opens again at its last place stays there, as a Mac app's window does. Only a window that would sit right on another is still moved aside.

### Fixes
- Stage Manager engine: a window brought from another desktop keeps its size. It could come back at an older size.
- Stage Manager engine on iPadOS 17 and 18: a window you resize next to another snaps to it from 10 points away again, as with the other engines. With 1.7.4's 6-point gap it snapped only within 6.
- Aerial: a window dragged by its title bar moves exactly as far as your finger. It went 6 points further sideways.
- Switching from Zetsu to Aerial brings every window back at its size and in its layout. The first one came back 8 points taller.
- A pull down from the top edge opens only Notification Center or Control Center. Started just under the menu bar, or while the menu bar was hidden, it also opened the App Library behind them, which stayed until you pressed Home.
- Stage Manager engine: opening an app from a menu, Spotlight or a link while the App Library is showing closes the App Library, as an icon tap does. The app stayed hidden behind it until you pressed Home.
- After turning the iPad and back, a window not in a layout stays a free window. If its place in the other orientation was a quarter's, it came back as that quarter.
- Stage Manager engine with the menu bar hiding itself: windows in a half or a quarter take the same layout when you turn the iPad. While the bar was hidden they were taken for free windows.
- iPadOS 17 with Include Tweak Settings on: a Settings search that lists one of the tweak's settings pages no longer crashes Settings.

## 1.7.4.1

### Fixes
- With SnowBoard, or another theme engine that reloads the icons, opening the App Library after applying a theme no longer crashes SpringBoard, and Activity Monitor is back in the App Library's Utilities tile. Both broke in 1.7.3; search still found Activity Monitor.

## 1.7.4

### Improvements
- When you turn the iPad, a window in a layout (Fill Screen, a half or a quarter) takes the same layout in the new orientation, and any other window goes back to where it last was in that orientation. This works the same with every window engine and on every desktop. Before, Aerial, Zetsu and MilkyWay4 scaled the windows, so a half could come back off its half.
- After waking the iPad, windows are back sooner: Aerial's about a second sooner, Zetsu's after about 1 second instead of almost 3, and the apps in MilkyWay4's windows wake up about 2 seconds sooner.
- iPadOS 16 to 18 with Aerial or Zetsu and a hardware keyboard: typing goes to the window in front, as on iPadOS 15. A window behind can no longer keep the keys, and gets them back when you click it.
- Stage Manager engine: switching Fit to Window off spreads the windows back out at a normal size, as with Aerial, Zetsu and MilkyWay4. They stayed tiled.
- Stage Manager engine on iPadOS 17 and 18: a window you resize next to another keeps the same 6-point gap as with every other engine, instead of Stage Manager's own 10.
- iPadOS 15 with Aerial: while the keyboard is up, two of the tweak's own steps no longer undo each other five times a second.

### Fixes
- iPadOS 18: Respring and Safe Mode in the Apple menu work again (they did nothing there).
- Zetsu: an app opened again right after its window was closed gets its window, also when it was still opening. It showed none until it was opened once more.
- Stage Manager engine with Go to the App's Desktop on: opening an app whose window is minimized on another desktop takes you to that desktop, as with the other engines. The window came to the desktop you were on.
- Stage Manager engine on iPadOS 16: a window dragged by its title bar lands where you let it go, and snaps. Stage Manager's own window drag took over after a moment, and the window sprang back near where it started.
- Stage Manager engine: after turning the iPad and back, a tall window gets its full height back on iPadOS 17, and a window on another desktop fits the new orientation instead of keeping the old one's size.
- A window you made full screen with the green button goes back to its place after a respring too, with every window engine. It came back at the app's default place.
- After switching the window engine, windows come back at the same size and place. Coming from Aerial, Zetsu's windows were up to 12 points larger and overlapped.
- With Automatically Hide and Show the Status Bar on, a window at the very top of the screen can be dragged by its title bar and snaps where you let go. Notification Center's pull took the drag over after a moment and the window stopped.
- Starting to pull down Notification Center and letting it go back leaves the menu bar as it is. It switched to its Lock Screen look and faded its items back in.
- After a respring, the first pull down from the top edge opens Notification Center or Control Center. On some iPads the first touch after a respring was held back, so that pull did nothing.
- With a hardware keyboard, Esc closes Spotlight.
- With a hardware keyboard, Command-A in a search field of the Home Screen, such as the App Library's, selects its text instead of every icon on the desktop.
- TextEdit opens a text at its top, as on a Mac. A long text opened scrolled to its end.
- Keyboard Button in Status Bar (Experimental), iPadOS 15 with Aerial: for an app in a window, the button sits in the menu bar instead of the middle of the screen.

## 1.7.3

### New
- Menu Bar Size in Settings > Status Bar: Small (the size it had until now), Medium or Large. Medium and Large make the menu bar taller, with larger text, icons and menus that are easier to tap with a finger. Apps and windows start right under it, and windows placed under the old size move to fit under the new one. Window title bars keep their size. It takes effect after a respring.
- Window snapping with every window engine: a window you move or resize lines up with the screen edges, the menu bar, the Dock and other windows when you let go of it near them.
- Activity Monitor can be added to the Dock: choose Add to Dock in its icon's menu in the App Library. There it works like an app: a tap opens its window or brings it forward, and a dot shows while the window is open. Remove from Dock in its menu takes it out again. It's never saved with your Home Screen layout, so nothing is left behind when the tweak is off or removed.
- Finder: each drive in the sidebar has an Eject button, as on a Mac, and File > Eject (Command-E) ejects the selected drive or the one the window shows. A long press or a right click on a drive's row opens its menu with Open, Open in New Window, Get Info and Eject. iPadOS 15 can't eject drives this way, so there only the menu is added, without Eject.

### Improvements
- Removing the tweak or switching MacStatusBar off sets an Auto-Lock of 2 hours to 1 hour. iPadOS on its own takes anything over an hour for Never, so the iPad stopped locking by itself. Switching MacStatusBar on again brings back the 2 hours.

### Fixes
- Zetsu: a window closed while its app was still opening no longer crashes SpringBoard a few seconds later. This could happen after switching to Zetsu with windows open, and end in Safe Mode.
- iPadOS 18: dropping a drive on the Dock's Trash ejects it. iPadOS 18 didn't let the tweak start its eject helper, so you got an error instead.
- iPadOS 18: Finder shows a drive under its own name instead of a long ID.
- Aerial, Zetsu and MilkyWay4: with a window in front, the iPad waits the whole Auto-Lock time, as with an app in front. iPadOS took those windows for the Home Screen, where it halves the time on some iPads, so 2 hours could lock after 1 hour.
- Quick Look: PDF pages no longer flicker, and no part of a page stays blurred. Depending on where the window was, part of the page kept switching between sharp and blurred, or stayed blurred.
- App Library search: when you type fast, Activity Monitor is listed exactly while its name matches what you typed. It could be missing, or stay listed after the text stopped matching.
- With a hardware keyboard, Command-W closes Activity Monitor's window and Command-M minimizes it, as in Finder. Before, Command-W left it open.
- iPadOS 15 and 16: after unlocking, the menu bar's titles, date and icons no longer show a few points too low for a moment.
- iPadOS 16 in landscape, with Automatically Hide and Show the Status Bar on: while the menu bar is hidden, a pull from the top edge opens Notification Center or Control Center, and the left edge of the screen takes touches. The strip that catches that pull was on the left edge, where it took every touch.

## 1.7.2

### New
- Activity Monitor is an app in the App Library, in the Utilities category and in the App Library's search, and a tap opens its window. Show in App Library in Settings > Status Bar turns it off.
- Add to Folder in an app icon's Haptic Touch menu: pick one of your Home Screen folders, or New Folder, and the app moves into it. It's there for apps on the Home Screen, in folders and in the App Library, not in the Dock, and full folders are greyed out. Add to Folder in App Menus in Settings > Status Bar turns it off. While the AddToFolder tweak is installed, that tweak's item is used instead.
- Finder: the Trash window has an Empty button at the top right, as on a Mac. It asks first, and it's greyed out while the Trash is empty.
- Emptying the Trash plays a sound, from Finder's Empty button, the File menu or the Dock's Trash. It follows the ringer volume and stays silent while the iPad is muted.
- Desktop: Hide Name in an icon's menu hides its name, and Show Name brings it back. The icon keeps its place, the name stays hidden after a rename or a respring, and VoiceOver still reads it. Hide Desktop Icon Names in Settings > Status Bar hides every name.

### Improvements
- Finder: On My iPad shows the same folders as the Files app, with a folder for each app that shares its files there, under the name Files gives it and with the app's icon. An app's folder shows up once the app has put a file in it. App folders can't be renamed or moved to the Trash, but what's in them can be changed.
- The Window menu's layouts and Fit to Window's tiles reach the edges of the screen with every window engine: the sides, right under the menu bar and down to the Dock. Tiles are 6 points apart instead of 10. Before, they kept a gap at the sides, and a wider one with the Stage Manager engine on iPadOS 17 and 18.
- A long press or a right click on a desktop icon, or on the empty desktop, opens the Mac menu over your windows, and the windows stay where they are. With iPadOS's menu every window faded out while it was open, and choosing Quick Look or Open made them leave and come back. For a preview, use Quick Look. The empty desktop's menu has Edit Home Screen, since a long press there no longer starts it.
- Activity Monitor no longer stutters every 2 seconds when it updates its list.
- Installing an update no longer restarts the system service that prewarms apps when the tweak's part in it is unchanged, as in most updates. After a restart, that service kept the CPU busy for many minutes.
- The pointer settings show Hide in Virtual Mac only on iPads that can run virtual machines: M1 and M2 iPads up to iPadOS 16.3.1.

### Fixes
- Scrolling with a trackpad or mouse in Finder, Quick Look, TextEdit and Activity Monitor is smooth, with momentum and the bounce at the ends, as with a finger.
- Auto-Lock set to 2 hours now locks the iPad after 2 hours. iPadOS took any time over an hour for Never, so the iPad never locked on its own. 2 hours is listed only while the tweak can keep it.
- With a hardware keyboard and an app's window open, the keys go to the desktop while one of its icons is selected, so Space opens Quick Look. The app got the keys instead, and Space could pause its music.
- Stage Manager engine: turning the Mac Switcher off and on again no longer adds the apps open behind the one on screen to Desktop 1 as windows. After a respring, Desktop 1 opened them all together.
- iPads with a Home button: windows placed before 1.7.1 move up under the menu bar once, so no strip of wallpaper is left above them. 1.7.1 placed only new windows there.
- Aerial, Zetsu and MilkyWay4: windows start right under the menu bar instead of one point into it. With Aerial, a window could cover the bottom of the menu bar's letters.
- The Today View that drops down from the clock shows its widgets as a plain list. Widgets that didn't fit in the panel were piled over the ones above them at its bottom.
- A pull down that starts on the menu bar's SSH, VPN, mute or Wi-Fi icon opens Control Center instead of Notification Center.
- iPadOS 15 and 16: after unlocking, iPadOS's own clock is no longer drawn over the menu bar's icons for a moment.
- iPadOS 18: after unlocking, the menu bar is no longer empty for a moment before its items appear.
- Hide Status Bar on Lock Screen also hides the Lock Screen's short Control Center line at the top right, which was left there on its own.

## 1.7.1

### Improvements
- Stage Manager engine: iPadOS's App Switcher shows each app's window as its own card on iPadOS 16 to 18, as with Aerial, Zetsu and MilkyWay4. A tap brings that window forward on the desktop you are on, and a swipe up quits only that app.
- Mac Switcher: opening an app whose window is on another desktop brings that window to the desktop you are on, whether you open it from the Dock, Command-Tab, the Go menu, Spotlight, a link, a notification or the App Switcher. Turn on Go to the App's Desktop in Settings > Windows & Multitasking to go to its desktop instead.
- After unlocking, the status bar's items are there right away and fade in together.
- iPadOS 15 with a hardware keyboard: typing goes to the window in front. A window behind can no longer keep the keys, and gets them back when you click it.

### Fixes
- With a trackpad or mouse, clicking the clock in the status bar opens the Today View again instead of Notification Center.
- The status bar's items all take the same colour again when an app asks for a light or dark status bar.
- Esc Ends Typing in Windows works again in text fields that apps draw themselves. Apps that read the keys themselves, such as terminals, virtual machines and remote desktops, still get Esc.
- Apps you quit are no longer started in the background right after installing an update.
- iPadOS 18: the RAM & CPU control comes back to its place in Control Center after safe mode, the jailbreak's Safe Mode, or switching the tweak off and on.
- iPadOS 18: the alert banners at the top of Settings (iCloud, software update) are hidden, as on iPadOS 15 to 17.
- iPadOS 18: with the Home Screen's page dots hidden, Control Center's page icons on the right edge show again.
- iPads with a Home button: windows sit right under the status bar, without a gap.

## 1.7.0

### New
- Dock: a Trash at its end, after the Downloads stack, as on a Mac. Turn it on in Settings > Dock > Show Trash in Dock. It looks full when Finder's Trash has items in it, a tap opens the Trash in Finder, and a long press or a right click offers Open and Empty Trash, which asks first.
- Drop files on the Trash from the desktop, a Finder window or the Downloads stack to move them to the Trash. Undo and Put Back work as in Finder.
- Drag an app off the Dock onto the Trash to take it out of the Dock. The app stays installed and its icon goes to the Home Screen.
- iPadOS 16 and later: drag a USB drive or SD card from Finder's sidebar and the Trash turns into Eject. Drop the drive on it to eject it.
- Activity Monitor: a Mac-style window with the running processes and their CPU, memory and disk use, updated every 2 seconds. Sort by any column, search, show All, My or System Processes, inspect a process and quit apps. System processes are listed without figures, and the Energy and Network tabs have no figures per process.
- Open Activity Monitor from the Go menu, from the RAM & CPU panel in Control Center, or from Spotlight with its Actions turned on in Settings > Status Bar.
- With Aerial, Zetsu or MilkyWay4 on iPadOS 15 to 18, every app with a window has its card in iPadOS's App Switcher, as with Stage Manager, with a current picture of the window. Before, an app opened straight into a window or brought back after a respring had no card, and some cards were black. A tap on a card brings its window forward, and a swipe up quits the app and closes its window.

### Improvements
- Windows have a smallest size with every window engine: the app at least 320 points wide, as in Stage Manager, and 300 points tall. A corner drag stops there, and windows keep that size in the Window menu's layouts, in Fit to Window, when the iPad turns and when they come back after a respring, where the screen has room. Before, a corner drag could make a window too small for the app, down to 150 x 150 points with the Stage Manager engine through TrollPad.
- Spotlight's Actions: typing an action's name, for example "activity" for Activity Monitor, brings the Actions to the top of the results, right after Apple's Top Hit when there is one. An action found by another word, such as "cpu", stays after Apple's results.
- RAM & CPU shows gigabytes with one decimal at every size: 11.6 GB where it said 12 GB. Activity Monitor writes them the same way.
- A file dragged from a Finder window stays visible above the Dock while it is over the Downloads stack or the Trash.
- Control Center with Memory Magic (iPadOS 15 to 17): its tile shows the tweak's RAM and CPU numbers but did nothing when tapped. A tap there now offers to put the tweak's own RAM & CPU control in its place, with the details a tap away. With BigSurCenter, SpringBoard restarts to show it. Memory Magic stays installed, and Not Now keeps the tile and doesn't ask again.

### Fixes
- Stage Manager engine on iPadOS 16 and 17: Spotlight opened over your windows keeps its on-screen keyboard, so you can type without a hardware keyboard. The keyboard went away right after Spotlight opened, and a tap in the search field didn't bring it back.
- Stage Manager engine: Spotlight stays open when you turn the iPad. It closed a moment after the turn.
- Stage Manager engine: Fit to Window tiles the windows again after every turn, also when the iPad is turned and quickly back. The windows could stay overlapping.
- With a hardware keyboard, Esc closes the Dock's Downloads panel also while an app's window is active, and with text in the panel's search field the first Esc clears it.
- Finder and TextEdit stay active in front of the other windows when you force quit the app behind them. They dropped behind the app windows.
- MilkyWay4: a window brought back after a respring and then made bigger shows the whole app. The app could stay cut at its old size, with grey beside and below it.
- Keyboard Button in Status Bar (iPadOS 15): with a hardware keyboard, the on-screen keyboard you show in Spotlight stays up. It was shrunk into the menu bar along with the button a moment after it appeared.
- Mac pointer: Pointer Animations stay off when Reduce Motion is turned off again. iPadOS 15 to 17 turn them back on with it. If you turn Pointer Animations on yourself, they stay on.
- Stage Manager engine on iPadOS 16: a corner drag keeps the opposite corner where it is, as with the other engines. The window grew and shrank around its middle.
- Stage Manager engine on iPadOS 17 and 18: a corner dragged in past the smallest size and back out stays under your finger.
- iPadOS 18: Open Activity Monitor in the RAM & CPU panel closes Control Center, and open menus close when Control Center comes up.
- Switching the window engine, or any respring, no longer removes your cards from iPadOS's App Switcher with Aerial, Zetsu or MilkyWay4.
- On palera1n, apps you quit are no longer started again in the background before you open them.
- Activity Monitor's Memory and Network column headings are no longer cut off.

## 1.6.1

### Fixes
- Aerial: resizing a window works the way Stage Manager does. While you drag a corner, the window shows the app as it was, scaled to the window, and the app gets its new size once when you let go. In 1.6.0 the app was given a new size many times a second during the drag, so apps kept reloading their layout, heavy apps could freeze, and a page could end up off centre.

## 1.6.0

### New
- iPadOS 18 is supported without turning on Enable Anyway. It was tested on iPadOS 18.5 with the Stage Manager engine, Aerial 5.1 and Zetsu 1.6.6. A new install on an iPad with Stage Manager starts with the Stage Manager engine there too, as on iPadOS 16.1 to 17. If you had turned on Enable Anyway, the update turns it off, so a later iPadOS version that hasn't been tested asks for it again.
- iPadOS 18: the Mac Switcher, the desktop icons and the Wi-Fi menu are offered, and a Stage Manager desktop holds up to 7 windows instead of 4.
- Windows & Multitasking: a new page in Settings, between Status Bar and Dock, with the window settings that were on the Status Bar page (Windowing, Window Engine, Windows, Traffic Lights, Hide Multitasking Dots and Mac Switcher). On iPadOS 15 and 16 it also has Apple's Picture in Picture and Gestures settings, which leave General. On iPadOS 17 and 18 its Multitasking & Gestures row opens Apple's page.
- RAM & CPU in Control Center: a 2 x 1 control with available memory, used memory and the CPU load. Tap it for details. On iPadOS 18, add it with Add a Control (search for RAM). On iPadOS 15 to 17, add it in Settings > Control Center. With BigSurCenter it fits a square tile.
- iPadOS 18: Status Bar, Windows & Multitasking and Dock are in a MacStatusBar&Dock group at the top of Settings > General, with the SSH, Home Bar, Pointer and Keyboard rows where they apply. Apple's Hardware Keyboard and Trackpad pages start with the tweak's keyboard and pointer switches.

### Improvements
- Sharper Settings icons for Status Bar and Dock, and new ones for Windows & Multitasking and RAM & CPU.
- With Open Apps as Windows on, Take Me There, Choose Engine, Edit Go Menu and the notices' Open Settings open Settings as a window on every iPadOS version. With it off, Settings opens full screen as before.

### Fixes
- iPadOS 17 and 18: Hide Multitasking Dots works again. With it off, the dots now stay visible instead of fading a moment after each touch.
- With Home Bar off, the home bar stays hidden on the Lock Screen too.
- Renaming an item on the desktop shows the keyboard above your windows and the Dock. It could open behind Stage Manager windows, and with a hardware keyboard its bar was under the Dock.
- With a hardware keyboard, Show Keyboard and Show Emoji in the keyboard bar no longer end typing in Finder's search field or in a name on the desktop. On iPadOS 18 the Dock now moves under that keyboard.
- With a hardware keyboard and a Zetsu window over the Dock, the keyboard bar of Finder's fields and of a desktop name stays above the Dock.
- Typing in Finder or TextEdit with the on-screen or floating keyboard keeps that window active, and a tap on another window now makes it let go.
- Apps and Settings pages that the tweak opens for you come in front of an active Finder window. With MilkyWay4 on iPadOS 15, an active Finder window comes in front of the app windows.
- Minimize All Windows also minimizes Finder and TextEdit windows, and Finder's Window menu has it too. With the Dock's Downloads panel open, Esc closes the panel.
- Mac Switcher: adding a desktop no longer moves your Finder window to it. With Aerial, Zetsu or MilkyWay4, an app you made full screen while the Mac Switcher was off no longer comes back as a window when you turn it on again.
- Zetsu and MilkyWay4: a window coming back from full screen returns to where it was, and with Fit to Window it takes its tile again.
- Aerial 5.1: a window shows the live app while you resize it, not Aerial's placeholder, and nothing jumps when you let go. The whole corner grip resizes the window, the grip mark included.
- Switching the window engine to Stage Manager with an app open in a window no longer leaves that app's Dock icon hidden until the next respring.
- Settings: Take Me There, Choose Engine, Edit Go Menu and the notices' Open Settings land on the right page or list when Settings is already showing one of the tweak's lists, and when Settings starts on one of the tweak's pages, that page's row is in view in the sidebar.
- iPadOS 17: the Keyboard page again says when the volume keys need the Globe key set to Globe, with its link to Modifier Keys.
- iPadOS 18: Finder's search and rename, TextEdit and the Wi-Fi password field take typing from a hardware keyboard while an app is in front, and the Today View lists your notifications.

## 1.5.2

### New
- Mac Switcher: turning it off in Settings no longer throws your desktops away. While it is off you work on one desktop as before. Turn it on again and your desktops come back with their windows. Apps you quit or windows you closed meanwhile stay closed, and new windows go to Desktop 1.
- Settings > Status Bar > Window Engine now lists Apple's Stage Manager in its own Native group, above a Third-Party group with Aerial, Zetsu and MilkyWay4. On iPadOS 15, where Stage Manager doesn't exist, only the Third-Party group appears.

### Improvements
- Stage Manager engine: a swipe along the bottom edge to the previous or next app now switches to that app's own stage, as on a Mac and with Aerial and Zetsu. The app comes back as it was (full screen or with its windows) and no longer joins the windows you swiped away from.
- Stage Manager engine: with a mouse or trackpad, a window now resizes from the top edge of its title bar, like a Mac window, and the top corners work from the bar's corners. The traffic lights are never a resize spot.
- Stage Manager engine: Fit to Window never makes a window narrower than Stage Manager allows. On a small screen a tiled window keeps its smallest width and slightly overlaps its neighbour.
- With Aerial, Zetsu or MilkyWay4 and the Mac Switcher off, tapping an app's card in iPadOS's App Switcher brings that app's window forward, as Cmd-Tab does. Apps without a window open as before.
- Mac Switcher: picking a full-screen app while windows are over it brings that app in front of the windows, as a tap on its Dock icon does. With Aerial, picking a window while a full-screen app is in front brings the window over that app, as with Zetsu and MilkyWay4.

### Fixes
- Opening an app from the App Library now closes the App Library and shows the app, with every window engine. Before, the App Library could stay open with the new window hidden behind it.
- Stage Manager engine: an app you close with the red button or Force Quit no longer stays in the App Switcher as an empty black card.
- Stage Manager engine: the pointer no longer shows a resize arrow, or resizes a window behind, where another window covers it.
- Stage Manager engine: when the tweak takes you to the Home Screen (switching to an empty desktop, or closing or minimizing a desktop's last window) during a swipe on the bottom edge, it now waits until the swipe has finished instead of interrupting it.
- Stage Manager engine: after switching apps with a swipe along the bottom edge, the menu bar shows the app that is on screen, not the one you swiped away from.
- Stage Manager engine: the swipe along the bottom edge now also works from a desktop of windows, wherever your finger starts on the edge, and minimized windows stay in the Dock.
- Stage Manager on iPadOS 17: a window's title bar now sits flush on the window. The thin line that could show between the bar and the window is gone.
- Zetsu on iPadOS 16: a swipe along the bottom edge to an app that has a window no longer turns the screen to portrait. With every window engine, an app that has a window is not a swipe target: open it from the Dock or its window instead.
- A second respring right after another no longer leaves Aerial without its window handling until the next respring.
- With the Mac pointer selected and another pointer tweak installed, Pointer Animations no longer turn off each time the iPad restarts.

### Experimental (iPadOS 18)
- Stage Manager: the same fixes. Closed apps leave the App Switcher, the title bar sits flush on the window, windows resize from the top of the title bar, and a window behind no longer resizes through the one in front.

### Thanks
- Thanks to @Rainrain2007 for the detailed Stage Manager gesture report (#7) and PR #8.

## 1.5.1

### Improvements
- Stage Manager: MacStatusBar&Dock now asks before it turns Stage Manager on ("MacStatusBar&Dock would like to turn on Stage Manager to show apps as Mac windows."). If you choose Not Now, decline Apple's introduction or turn Stage Manager off yourself, it stays off, and Settings > Status Bar shows Turn On Stage Manager. If Stage Manager is already on, you are not asked.
- With Aerial, Zetsu or MilkyWay4, Stage Manager still stays off while the engine runs, and comes back on as you had it when you turn off windowing. Picking the engine now says so, and an engine you never picked asks first.
- The Mac pointer turns off Pointer Animations (Accessibility > Pointer Control) while it is on, so the pointer no longer snaps or morphs under the arrow and moves smoothly at the menu bar. Your own setting comes back when you choose the iPadOS pointer, turn MacStatusBar off or remove it, and if you turn Pointer Animations back on, they stay on. If you already use the Mac pointer, they are turned off once with this update.
- Update Available in the Apple menu also sees an update listed on Havoc.

### Fixes
- Fixed a crash a future Zetsu version could cause when it opens its alerts.
- Cancelling a swipe back from the App Library no longer leaves your windows on top of it.
- A force quit that Guided Access stops no longer counts as quitting the app.
- With another tweak drawing the pointer, buttons and icons keep iPadOS's pointer effects.
- The protection that keeps a quit app closed is sturdier: quick restarts of the system's scheduler no longer turn it off, and it is safe when two launches are asked for at once.
- iPadOS 18 (experimental): the Settings rows in General are set up more safely.

### Report a Problem
- The texts now say it plainly: the report is part of the GitHub link, so GitHub receives it when the page opens; it is only posted if you submit it.

## 1.5.0

### New
- The Stage Manager engine is no longer experimental. On a new install, an iPad that can run Stage Manager (iPadOS 16.1 to 17, with Stage Manager or TrollPad) starts with it as its window engine. If you update, your window engine stays the one you had.
- iPadOS 17 is supported without turning on Enable Anyway. It was tested on iPadOS 17.5.1 with the Stage Manager engine, Aerial 5.1 and Zetsu 1.6.6.
- Aerial 5.1 works with the tweak on iPadOS 15, 16 and 17: title bars, traffic lights, Fit to Window and the Mac Switcher.
- The yellow button shrinks a window into its app's icon in the Dock, with every window engine, as on a Mac. Opening the app again grows the window back out of the icon. With Reduce Motion on, the window fades instead.
- Notifications in the Today View clear like on a Mac: a notification follows your finger, a Clear button appears behind it, and with a trackpad or mouse a close button shows when the pointer is over it. Clear in the header clears them all.
- With a hardware keyboard, Esc closes the menu bar's menus and dialogs.

### Improvements
- The App Library and your windows now move together: when the App Library closes, it drops back into the Launchpad icon while your windows come back, in one movement.
- The Mac pointer stays an arrow over buttons and controls, without iPadOS's round highlight, and it isn't pulled toward buttons any more. Home Screen and Dock icons no longer lift under it, so the arrow stays on top of them. Over text it still turns into the text cursor.
- The Mac pointer moves more smoothly: it no longer does work with every move of the pointer.
- Quitting an app with the red button or with Force Quit now ends it the way the App Switcher does, so iOS doesn't start it again in the background afterwards.
- An app you quit is not started ahead of time ("prewarmed") by iOS again until you open it yourself, so it stays closed instead of coming back in the background.
- "~ Key as Escape" is now "Top-Left Key as Escape" (your setting stays as it was). On keyboards with the international (ISO) layout, like Apple's Magic Keyboard in many countries, it now turns the right key into Escape: the one at the top left, next to 1.
- About This iPad shows an iPad with a Home button on iPads that have one.
- Settings > Window Engine: "Stage Manager" no longer says "(Experimental)", and Aerial is listed as "Aerial (v3.0, v5.0 or v5.1)".
- The search field at the top of the Settings sidebar no longer autocorrects what you type, and Esc always clears it.
- With a trackpad or mouse connected, the Pointer and Keyboard rows in Settings follow the device as it connects and disconnects.

### Fixes
- With an app in front, Globe + Option or Globe + Control changed the volume by two steps. Now each press is one step.
- Shift + Option or Shift + Control changed the keyboard backlight twice for each press. Now once.
- The Edit menu's Cut, Copy, Paste, Select All and Find work with any attached keyboard.
- iPadOS 17, Stage Manager engine: minimizing a window that is behind another one no longer brings it to the front first.
- iPadOS 17, Stage Manager engine: a window that a full desktop leaves out stays minimized after a respring instead of coming back as the desktop.
- iPadOS 17, Stage Manager engine with Fit to Window: windows that come back after a respring in another orientation are tiled for it.
- iPadOS 17: the Today View's column is no longer cut off at the panel's edge.
- iPadOS 17: apps opened from the Dock open as windows on your desktop, the green button makes a window full screen with the menu bar on top, and turning Stage Manager off in Control Center waits for a safe moment.
- iPadOS 17: the menu bar is there right after a respring and on the Lock Screen, swiping up and holding opens the Mac Switcher with your wallpaper, the Spotlight extras show up, the Downloads stack's search keeps the keyboard, and the Dock's running dots sit below the icons.
- iPadOS 17: Hide Status Bar on Lock Screen, TabMute's ringer and the Respring button of the "MacStatusBar Is Off" alert work.
- iPadOS 17: tapping an app's icon in the Dock while a Finder window is active brings the app in front of Finder.
- iPadOS 17, Aerial: the keyboard of an app in a window shows across the bottom of the screen again.
- Zetsu: the tweak now guards against a SpringBoard crash in Zetsu that could happen when switching apps.
- Zetsu: tapping a window that is behind another brings it to the front, and the menu bar follows it. Tapping the desktop puts the keyboard of a window away.
- Fit to Window with Mac Switcher desktops: a window you opened alone on a desktop keeps its size when you come back to that desktop.

### Known limits
- The keys that work inside apps (Shift + = / - for the screen brightness, Tab as Mute) do nothing while a package manager, Filza, iCleaner, TrollStore or the jailbreak app is in front: the tweak leaves those apps alone, so they always open even if something goes wrong.

### Experimental (iPadOS 18)
- iPadOS 18 stays experimental: the tweak keeps itself off there until you turn on Enable Anyway, and full support is planned for 1.6.0. It was tried on iPadOS 18.5 with the Stage Manager engine, on an iPad with Stage Manager of its own.
- iPadOS 18: the SSH, Home Bar, Pointer and Keyboard rows are in a MacStatusBar&Dock group at the top of Settings > General.
- iPadOS 18: Esc closes the menu bar's menus, and the Edit menu's keys work.
- iPadOS 18: turning Stage Manager off in Control Center waits for a safe moment, as on iPadOS 17.
- iPadOS 18: the Dock's Handoff suggestion stays in the row of recent apps.

## 1.4.5

### Fixes
- Stage Manager engine: swiping up from the bottom edge to go Home, or along it to the previous app, no longer makes SpringBoard crash (a black screen and a respring, sometimes Safe Mode) when a desktop has a full-screen app among its windows. Your windows still stay over the Home Screen, and an app you switch to still joins your desktop, now right after the gesture ends.
- Dock: tapping an app's icon now always brings that app to the front, with every window engine. An app open full screen behind your windows comes in front of them, a window behind a full-screen app comes forward, a minimized window comes back as a window, a window on another desktop brings that desktop, and a tap made while a desktop slides in is no longer lost. Tapping the icon of the app that is already full screen in front leaves it as it is, with every engine (with Aerial and Open Apps as Windows it used to turn into a window).

## 1.4.4

### Fixes
- Stage Manager engine: the Dock now hides over apps that only run full screen, such as many games, as it does over other full-screen apps, and the usual swipe up from the bottom edge still shows it. Before, it stayed in front of them.

## 1.4.3

### New
- Spotlight: four new switches in Settings > Status Bar > Spotlight, all off until you turn them on. Apple's own results always come first, and MacStatusBar&Dock's follow in sections of their own. Actions and Windows don't show on the Lock Screen or in the Today view.
- Spotlight > Tweak Settings: your tweaks' settings show up in Spotlight, in a Tweak Settings section. Picking one opens Settings at that row.
- Spotlight > Actions: Show Desktop, your desktops, Downloads, New Finder Window, Lock Screen and Force Quit, when what you type matches one of them.
- Spotlight > Windows: your open windows, Finder windows too, when what you type matches. Picking one brings it to the front, also from another desktop.
- Spotlight > Desktop and Downloads: files in On My iPad > Desktop and Downloads show up in Spotlight. On iPadOS 15 they show up right away. On iPadOS 16 they show up once iPadOS indexes them, which can take a while. Files has to be allowed in Settings > Siri & Search; while it isn't, nothing is added.
- Settings: turn on Settings > Status Bar > Include Tweak Settings (off at first), and the search field in the Settings sidebar also finds your tweaks' settings, including the ones Shuffle keeps in its Tweaks list.

### Improvements
- Menu bar: the mute icon is now as tall as the Wi-Fi icon next to it.
- About This iPad names the jailbreak you use (palera1n, for example, instead of always Dopamine), and the Shut Down question says what to run again after turning the iPad back on.

### Fixes
- Stage Manager engine: Force Quit in the Apple menu names the app in front. Before, it could name the app of another window, such as Settings while Clock was in front.
- Windows: a Spotlight result for an app that already has a window now opens that result in the window. Before, with Aerial, Zetsu and MilkyWay4, only the window came to the front.

### Experimental (iPadOS 17)
- iPadOS 17: the Spotlight switches and Include Tweak Settings are offered there too. They haven't been tested on an iPadOS 17 device yet.

## 1.4.2

### New
- Settings: a search field at the top of the Settings sidebar, as on a Mac. It uses Apple's own Settings search, so you get the usual results, and it works from a keyboard too (Command-F, the arrow keys, Return and Esc). You can turn it off in Settings > Status Bar > Search Field in Settings.

### Improvements
- MilkyWay4: a new window of an app opens where that app's window last was, and the green button on a full-screen app brings its window back there, as with Aerial and Zetsu.

### Fixes
- Dock: app icons no longer end up past the ends of the Dock when the apps in the Dock change (seen on iPadOS 15 with many apps in the Dock).
- Dock: after you turn the iPad from portrait to landscape, the Dock keeps your Icon Size instead of staying at the larger portrait size.
- Dock: the Finder icon is now the same size as the app icons next to it, with the same rounded corners. An icon theme can give it its own picture (SnowBoard: com.apple.finder or com.besiktasliseba.finder in the theme's IconBundles).
- Dock: Gap to Screen Edge now always applies. Before, it was skipped with Magnify Icons off, and with Icon Size at 100% and Downloads off. If your Dock was set up like that, it moves closer to the bottom edge after this update, to your Gap to Screen Edge setting (6 pt unless you changed it).
- Menu bar: the menu titles always come back after you unlock. Before, they could stay hidden after an unlock, with only the Apple menu left on the Home Screen (reported with Touch ID on iPadOS 15).
- MilkyWay4: Fill and the other Window menu layouts always resize the app to its new window. Before, the app could keep its old size until you picked the layout a second time.
- Windows: after you force quit an app, its next window opens where a new window normally opens (the middle of the screen when no other windows are open), with every window engine. Before, Zetsu and MilkyWay4 opened it where the old window was.
- Mac Switcher: while a full-screen app is in front, the menu bar is now part of the desktops sliding in and out, instead of appearing only when the slide ends.
- Mac Switcher: a desktop that a window was dropped on now slides in with its Home Screen, Dock and menu bar, and so does a desktop on the Stage Manager engine when no picture of the Home Screen is kept.
- Settings: a Settings window that was made narrow and then wide again no longer shows the iPadOS title bar above the sidebar.
- A window engine whose updates you set to be ignored in Sileo is now recognized as installed when the window engine is picked.

### Experimental (iPadOS 17)
- iPadOS 17: the search field in the Settings sidebar is offered there too. It hasn't been tested on an iPadOS 17 device yet.

## 1.4.1

### Improvements
- Fill and tiled windows keep a small margin from the screen's side edges, the same on every engine.
- Stage Manager engine with the Mac Switcher: a side swipe or Control-Left/Right made while a desktop slides in now changes where the slide goes, and a swipe can take a running slide with your fingers, as with the other engines.

### Fixes
- Mac Switcher: the end of a desktop switch no longer flashes darker for a moment.
- Mac Switcher: after adding a desktop with +, the first trip back no longer shows the Mac Switcher over the Home Screen for a moment.
- Mac Switcher: when you drag a window to another desktop and then switch desktops, the desktop you leave no longer shows a picture of the Mac Switcher itself.
- Reinstalling MacStatusBar&Dock, switching between it and a beta, or updating it together with a window engine keeps the window engine you picked from the first start, so Stage Manager windows are no longer lost and no second respring is needed.
- Stage Manager engine: an app opened on a full desktop no longer shows the other windows flying to the left edge for a moment.
- Stage Manager engine with Reduce Motion: several quick swipes or Control-arrows during a desktop switch now move one desktop each, as with the other engines.
- iPadOS 15: the on-screen keyboard of an app in a window is upright at the bottom in both landscape directions, also after turning the iPad around and for apps that stay in one landscape direction (Aerial 5.0, Zetsu and MilkyWay4).
- With a hardware keyboard attached, the full on-screen keyboard you bring up is no longer covered by the Dock.
- Aerial 5.0: windows put in a layout right after a respring (Fill, the halves, Fit to Window) no longer reach under the Dock.

## 1.4

### New
- Mac Switcher: desktops and Mission Control like on a Mac, in place of the App Switcher. Switch it on in Settings > Status Bar > Mac Switcher. Swipe up and hold, double press the Home button or press Control-Up on a keyboard to see your desktops and the windows of the one you are on.
- Desktops: tap + in the Mac Switcher to add one (up to 8), and drag a window onto a desktop to move it there. Swipe sideways with four fingers or along the bottom edge (three fingers on a trackpad) and the desktops slide with your fingers, as Spaces do on a Mac. Control-Left and Control-Right switch desktops from a keyboard. To remove a desktop, hold it and tap its remove button; its windows move to the desktop next to it.
- Desktops work with every window engine (Aerial, Zetsu, MilkyWay4 and the Stage Manager engine; tested with Zetsu 1.6.6), Fit to Window keeps its own arrangement on each desktop, and your desktops are still there after a respring.
- Stage Manager engine with the Mac Switcher: an app opened on a full desktop (7 windows) opens on a new desktop, and a short note says so. With 8 desktops already, that desktop's oldest window is minimized instead.
- The other ways to open the App Switcher (Globe-Up on a keyboard, and the App Switcher actions of AssistiveTouch and Back Tap) open the Mac Switcher too. Show App Switcher in the Apple menu opens the iPadOS App Switcher once when you need it.

### Experimental (iPadOS 17)
- iPadOS 17 (with Enable Anyway): the desktop, the Wi-Fi menu and the Mac Switcher (off until you switch it on) are now offered there too. None of this has been tested on an iPadOS 17 device yet, so reports are very welcome.

## 1.3.9

### Improvements
- Stage Manager engine: two windows of the same app now work like any other windows. A new window of an app, for example a second Freeform window, opens on your desktop next to the others, and each window's traffic lights, Minimize and full screen act on that window only.
- Stage Manager engine: with Reduce Motion off, the Home gesture no longer shrinks your windows while you swipe. They go into the App Switcher only when it opens.

### Fixes
- Stage Manager engine: going Home with a swipe up from the App Switcher now keeps your windows too.
- Stage Manager engine: Force Quit now closes every window of the app.
- iPadOS 15: Force Quit in an app's menu in the App Library now quits the app instead of opening it.

## 1.3.8

### Improvements
- Stage Manager engine: your windows now stay on screen when you go Home, with the Home button, the Home gesture, Command-H or from the App Switcher, like with the other engines. A full-screen app goes to the background and the other windows stay. Opening an app only adds its own window.
- Stage Manager engine: after a respring your windows come back by themselves, like with the other engines.
- Stage Manager engine: pressing Home while you are on the Home Screen behind your windows works as it does on the Home Screen, for example going back to the first page. The Home Screen behind your windows also stays sharp during the Home gesture.

### Fixes
- Stage Manager engine: Minimize in the app menu now minimizes the window in front instead of putting every window aside.

## 1.3.7

### Improvements
- VoiceOver now reads the menu bar and its menus, the traffic lights, desktop icons and Finder items.

### Fixes
- Guided Access: while a session runs, the menus, the Today View, Finder windows, the desktop, the Downloads stack and the traffic lights stay out of the way, and the windows of other apps are hidden until it ends.
- Auto-Lock: the 30 minute, 1 hour and 2 hour options are no longer offered in Low Power Mode, since iPadOS would not keep them.

## 1.3.6

### Improvements
- Stage Manager engine: a desktop now holds up to 7 windows instead of 4. With Fit to Window, four windows stay tiled and the ones after them open as regular windows over the tiles, as with the other engines.
- Desktop icons now show up together with the app icons after a respring. Before, they came a few seconds later, along with the windows.

### Fixes
- Stage Manager engine: closing a window of an app that has several windows, like Safari, now closes only that window. Before, when it was the only window on screen, the app's other windows closed too, together with the windows next to them.
- Stage Manager engine: minimizing a window no longer hides another window along with it. On a desktop of four windows, minimizing the last one opened could also hide the one opened before it.
- Stage Manager engine: switching to another window engine and back without a respring no longer leaves the Home Screen hidden behind the windows until a window is tapped.
- Force Quit in an app icon's menu, on the Home Screen or in the Dock, now lets the menu finish closing before the app's window closes.

### Compatibility
- iPadOS 16.0: a user confirmed the basics of the Stage Manager engine (apps open as windows, resizing and the traffic lights work) and that the menu bar works with Apple's own Stage Manager since 1.3.3. Settings keeps calling it "Untested" on 16.0 until a longer test is done. Thanks for the report.

## 1.3.5

### Improvements
- Stage Manager engine: windows now float over your Home Screen, like with the other engines. App icons, widgets and desktop icons stay visible and usable behind the windows.
- Stage Manager engine: all windows stay on one desktop. A window opened from the App Switcher, such as a minimized one, joins the open windows instead of hiding them, and a swipe in from the left edge no longer brings up Stage Manager's list of window groups.

### Fixes
- Stage Manager engine: Force Quit in an app icon's menu now closes only that app's window. Before, every other window on the desktop went with it.
- Stage Manager engine: an app you force quit while the windows were put aside (after going to the Home Screen) no longer comes back with the other windows (iPadOS 16.4 and later).
- Stage Manager engine: a new window no longer opens exactly on top of another window.
- Stage Manager engine with Fit to Window: after you turn the iPad, the tiles now end right above the Dock. Before, they could stop far above it until a respring.
- Stage Manager engine: a layout picked in the Window menu now goes to the app in front, even when another window is under the menu. Before, that window could move instead.
- Stage Manager engine: tapping Window in the menu bar now opens the menu when a window's top edge sits right under it. Before, the tap could do nothing.

## 1.3.4

### New
- Stage Manager engine on iPadOS 16.0 and 16.1: it is offered there too now. These versions keep a window's size and position in another form, and 16.0 also lays out windows its own way, so the engine now uses each version's own way. It hasn't run on a 16.0 or 16.1 iPad yet. On 16.0 it shows as "Stage Manager (Untested)" in Settings > Status Bar > Window Engine. If you try it there, please send a report with Report a Problem in Settings.

### Fixes
- Stage Manager engine: with several windows open, picking another window engine and not respringing right away could crash SpringBoard, and so could switching MacStatusBar&Dock off or removing it. Stage Manager now switches off once no app is in front, for example on the Home Screen.

## 1.3.3

### New
- Right-to-left languages: with Arabic, Hebrew, Persian or Urdu as the iPad's language, the menu bar is mirrored the way a Mac's is in those languages. The Apple menu and the app's menus sit at the right end, the clock and the status icons at the left, and each menu opens from the right edge of its title. Notification banners come in at the top left. The Dock follows iPadOS's mirrored Dock, with Finder at the right end and Downloads at the left, and the desktop stays on the first Home Screen page, filling from the top left. Before, the status bar could come out garbled, or disappear for about 30 seconds whenever an app opened or closed.
- Stage Manager engine on iPadOS 16.2 and 16.3: it is offered there too now (not tested on a device yet). iPadOS 16.1 still isn't supported.
- Switches in Settings > Status Bar for three things that were always on: Control Center > Hide Grabber, and under Apple Apps, Updates Tab in App Store and Hide Large Titles. They stay on after the update. Turn one off to get Apple's own look back: the line at the top of Control Center, the Arcade tab, large titles.

### Improvements
- Desktop: folders have a Mac folder icon, the same on every iPad, instead of a copy of the Files app's icon.
- Settings > Window Engine says why Stage Manager can't be picked on your iPad, and Report a Problem includes the Stage Manager check.
- Smoother on older iPads: the menu bar's checks and its layout do less work while apps open and close, and the Apple menu no longer reads the whole package list each time it opens.
- Smart Invert leaves the Dock's Finder and Launchpad icons, the Downloads stack, desktop and Finder icons and thumbnails, and app icons in menus as they are.
- Reduce Motion also covers dragging in Finder, swiping a banner away and the Wi-Fi password shake.
- Switching between 12-hour and 24-hour time shows in the menu bar right away.

### Fixes
- Dock with Show App Library in Dock turned off: the Finder icon is the same size as your apps, the Downloads stack shows at the end, and there is no empty space or extra divider.
- Stage Manager engine with Fit to Window: going to the Home Screen keeps the tile arrangement, and a swipe up from the bottom edge on the Home Screen no longer brings the windows back over it.
- Home Bar: with the Home Bar switched on, it no longer fades away in apps.
- Esc Ends Typing in Windows: terminal, virtual machine and remote desktop apps get their Esc key back.
- Force Quit Apps and the Audio menu no longer list apps you hide with AppHider.
- Globe + Option/Control for Volume: holding Command shows the app's keyboard shortcuts again.
- Tab Key Toggles Mute: Tab works as usual while Full Keyboard Access is on.
- Settings never replaces a Choicy setup it can't read.
- Window Engine: after another package restarted iOS's settings service, the helper could set Choicy up for the engine you had picked before. It now always goes by your current choice.

## 1.3.2

### Fixes
- Stage Manager engine: a window coming back from full screen now always lands below the menu bar, with its title bar and traffic lights on the screen, in every orientation. The same goes for windows brought back after you turn the iPad, minimized ones included.
- Stage Manager engine: with Open Apps as Windows off, an app opened when no windows are open now opens full screen like every other app, instead of at an old window size that could reach past the bottom of the screen.
- Stage Manager engine: Fit to Window tiles and Window menu layouts line up exactly under the menu bar.
- Desktop: the Dock reliably comes back in front after a desktop menu closes.
- Haptic Touch menus (iPadOS 15): the arrow of a submenu, such as Share, no longer covers the first letter of its name.
- Automatic Crash Recovery: a crash in the Stage Manager window engine now turns off only Windowing, and the Mac menu bar stays on.

## 1.3.1

### Fixes
- Desktop: dragging an icon right after holding it no longer opens its menu (on iPadOS 15 the menu could pick an item, such as Move to Trash, when you let go).
- Automatic Crash Recovery: after a crash that loops (a stack overflow), the feature that really caused it is the one switched off, not an unrelated one.

## 1.3

### New
- **Desktop**: a Mac desktop on the first Home Screen page. Files and folders in On My iPad > Desktop show up there as icons that you can place anywhere on the page; they stay out from under your apps and widgets. Folders use your Files app icon. Select several with a selection box (drag with the pointer, or hold and drag with a finger), drag them into Finder, into a folder, onto the Dock's Downloads stack or into an app, and long press or right click for Open, Quick Look, Get Info, Rename, Duplicate, Share and Move to Trash. On the empty desktop: New Folder, New Text File, Clean Up and Show in Finder. Finder has Desktop at the top of its sidebar and in the Go menu (Shift-Command-D). Settings > Status Bar > Show Desktop Icons turns it off.
- **Wi-Fi menu**: tap the Wi-Fi icon in the menu bar for a Mac Wi-Fi menu: turn Wi-Fi on or off, see your network and the ones nearby with their signal, and join one. New networks ask for the password right there, and open networks join with one tap. On by default where your iPad supports it; Settings > Status Bar > Wi-Fi Menu.
- **Text files**: plain text files open in a small TextEdit window where you can edit them. Changes save by themselves. New Text File is in Finder's File menu and on the desktop.
- **Downloads in drag and drop**: drop files from Finder or the desktop onto the Dock's Downloads stack to put them in Downloads, and drag items out of the stack into Finder, onto the desktop or into apps.

### Notes
- Networks that need a username and certificate (802.1X, for example at work or school) still open Settings.
- The desktop, the Wi-Fi menu and the text window are off on iPadOS 17 and later for now.

## 1.2.6

### Fixes
- Menu bar (iPadOS 16.0): the first menu opened after a respring in landscape no longer opens laid out as if the iPad were in portrait.

### Compatibility
- iPadOS 17.0 is reported working since 1.2.4 (iPad Pro 12.9", Zetsu 1.6.6, with Enable Anyway). Thanks to the testers who sent reports.

## 1.2.5

### New
- Dock: Launchpad now sits next to Finder at the start of the Dock, like on a Mac, and Downloads moves to the end. On by default; Settings > Dock > Next to Finder puts it back at the end.

### Fixes
- Dock: the dots under running apps sit right below the icon again, inside the Dock, at every Icon Size. With a smaller Dock they had slipped below its background.
- Dock (Stage Manager engine): windows that come back after a respring show their dot right away, before iPadOS has restarted the app.

## 1.2.4

### Experimental (iPadOS 17)
- iPadOS 17 (with Enable Anyway): the Mac menu bar now uses iPadOS 17's new status bar, which SpringBoard draws differently from iPadOS 15 and 16. Until now only Apple's own status bar showed there. Not tested on an iPadOS 17 device yet: if the menu bar still doesn't appear, Report a Problem now includes exactly what it found, which helps a lot.

## 1.2.3

### New
- Finder: USB drives and SD cards show up under Locations as soon as you connect them, and leave when you unplug them. You can copy, move, rename and organize files on them like anywhere else in your own places. Moving something to the Trash on a drive keeps it on that drive (instant, and Put Back works), like on a Mac, and the Trash shows those items together with the iPad's.
- Finder: the window's status line shows how much space is free.

### Improvements
- Menu bar: iOS's loading spinner no longer appears next to Control Center, so the icons beside it stay still.
- Menu bar: the icon for an app's background activity (a FaceTime call, screen sharing) keeps its look but drops the large colored capsule around it.

### Known limitations
- Copying a file larger than 4 GB onto a drive formatted as FAT32 isn't possible (a limit of that format); Finder says so before copying.
- Drives were tested on iPadOS 15. On iPadOS 16 they use the same system support, but haven't been tested with a real drive yet.

## 1.2.2

### Improvements
- Report a Problem on untested iPadOS versions (iPadOS 17 and later with Enable Anyway on): the report now includes a short record of how far the menu bar got while setting itself up, and the whole list of system methods the tweak couldn't find, so problems like a menu bar that doesn't appear can be tracked down.

## 1.2.1

### Fixes
- Finder: scrolling with a mouse wheel over a Finder window now scrolls its list (on iPadOS 16 it did nothing).
- Finder: after a message box over Finder closes, typing goes back to Search if you were typing there.
- Finder: dragging a large selection is smoother.
- Stage Manager engine: when SofaScore in full screen has to reopen in its iPad layout, it now comes back full screen instead of as a window.

## 1.2

### New
- **Finder**: a Mac Finder window of its own, on every window engine. A sidebar with your places (On My iPad, Documents, App Documents, Applications, Home, iPad, Jailbreak, Trash), list and icon views with thumbnails, Search, Quick Look, Get Info, and the Finder, File, Edit, View, Go and Window menus in the menu bar while it's in front. Open it from Finder in the Dock or from the Go menu.
- Finder in the Dock: the first Dock item, like on a Mac, with a dot while a window is open. Settings > Dock > Show Finder in Dock hides it.
- Drag and drop: hold a file or folder for a moment and move it. Drop it on a folder, the sidebar or another Finder window to move it (hold Option to copy), or on an app window to hand the app a copy. Folders open when you rest a dragged item on them. Folders dropped on an app arrive as a zip.
- Share menu in Finder: send a file to Notes, Mail, Messages, Files or an app window that's open.
- Select several items: Command-click, Shift-click, Command-A, a selection rectangle with the pointer, or the Select button on touch.
- Undo (Command-Z) for moves, renames, new folders, duplicates and the Trash, and Put Back from the Trash.
- Rename in place (Return, like on a Mac), Go to Folder (Shift-Command-G), folders that update by themselves, and Mac keyboard shortcuts.
- Settings > Status Bar > Finder turns Finder off completely.

### Safety
- Finder only changes files in your own places: On My iPad and its Documents, app Documents folders and Finder's own Trash. Everything else, including system folders, other app data and the jailbreak's files, can be opened and copied from, but not moved, renamed, deleted or written to. This can't be switched off, so Finder can't be used to break the iPad by accident.
- Empty Trash and Delete Immediately ask first and only ever act inside Finder's Trash.
- Apps receive their own copy of a dropped file, never your original. Copies are removed a minute later.

### Fixes
- Stage Manager engine: SofaScore opened as a window no longer closes itself right after launch.

### Known limitations
- External drives (USB drives, SD cards) don't show in Finder yet. Use the Files app for them.
- iCloud Drive can't be opened from Finder, because iPadOS doesn't allow it there. Use the Files app.
- Drag and drop goes from Finder to apps, not from apps into Finder yet.

## 1.1.9

### Fixes
- Esc ends typing in windows works on iPadOS 16 again. iPadOS 16 gives every app a system Esc shortcut of its own, and the tweak took that as the app using Esc, so Esc no longer put the text cursor away. Esc shortcuts that belong to the app still come first, like cancelling a search in Notes.
- Globe volume keys (Globe + Option / Control) now work on iPadOS 15 too. They only worked on iPadOS 16.

## 1.1.8

### New
- Dock: the Downloads stack has a search field under "Downloads From…". Type to filter your downloads by name as you go (letter case and accents don't matter). Return opens the first result, and Esc clears the field or closes the stack.
- Apple menu: "Update Available (version)…" appears under About This iPad when a newer MacStatusBar&Dock is waiting in Sileo or Zebra, and opens its page there. It only reads the package list your package manager already downloaded; the tweak itself never goes online.

### Fixes
- App menu > Share… works in apps whose Share button sits in a toolbar, like Notes: it now opens the app's own share options (Notes offers the note as a PDF, for example). If an app has no Share button, a share sheet for what's on screen opens instead of nothing.

## 1.1.7

### Improvements
- Stage Manager engine, Fit to Window: when a third app is added to two tiled windows, you now pick where it goes before it opens. Before, it could open behind the two windows while the question was up.
- Stage Manager engine: windows keep their layout when you turn the iPad. A window in a half or quarter goes to the same place in the new orientation, and any other window is kept inside the screen, so its title bar can't end up out of reach.
- Stage Manager engine: an iPadOS 17 version, experimental and not tested on a device yet. On iPadOS 17 the tweak stays off until you turn on Enable Anyway, and the engine is only offered where its startup check passes. Report a Problem includes what it found, so reports from iPadOS 17 help a lot.

### Fixes
- Stage Manager engine: with MacStatusBar&Dock's resize handles, the bottom-left corner resizes the window with a finger too, not only the bottom-right one.

## 1.1.6

### New
- Dock: "Remove from Dock" in the Haptic Touch menu of apps kept in the Dock, like on a Mac. The app moves to the first free spot on the Home Screen, so you can edit the Dock while windows cover the Home Screen.

### Improvements
- Windows follow the Dock. When you add or remove Dock apps, or change the Dock's size or its gap to the screen edge, windows move to the new Dock line right away. A window filling the desktop or sitting in a half or quarter keeps its layout, without a respring.
- Stage Manager engine (experimental): it now needs iPadOS 16.1 or later. On iPadOS 16.0 Apple has Stage Manager switched off, and turned on by hand it differs too much for the engine (#2).
- Stage Manager engine: it's only offered once its startup check has passed on your iPadOS version. The check now also runs when you use the stock status bar, and Report a Problem includes its result.

### Fixes
- Stage Manager engine: a newly opened app no longer comes up with its title bar and traffic lights under the menu bar when the Dock is showing.

## 1.1.5

### Fixes
- Dock: Gap to Screen Edge now works on iPadOS 16, and the Dock moves as soon as you change it, without a respring.
- Audio menu: per-app volume now works for Twitch and other apps built on the same video player, like Kick (#3). Their sound goes through a different part of iOS than most apps, which the volume slider didn't reach before.

## 1.1.4

### Improvements
- Stage Manager engine (experimental): safer on iPadOS versions it hasn't been tested on. At startup it checks everything it needs from iPadOS; if anything is missing or different, it stays off, the default engine runs instead, and Settings > Status Bar > Window Engine shows it as "Not Supported Yet" with the reason, instead of SpringBoard crashing.
- Stage Manager engine: app launches are only changed when every step checks out; otherwise iPadOS's own launch runs untouched.
- Stage Manager engine: Stage Manager is no longer switched on during startup, and follows Apple's own first-time path.
- The Window Engine picker marks Stage Manager as "Experimental".

### Fixes
- Stage Manager engine, Fit to Window: a window coming back from full screen takes its tile again instead of being asked about as a new third window.

## 1.1.3

### Changes
- Aerial 5.0 is the recommended window engine on every iPad again. New installs no longer start with the Stage Manager engine; it stays available in Settings > Status Bar > Window Engine. It's tested on iPadOS 16.7.7 and may not work yet on earlier iPadOS 16 versions.

### Improvements
- Stage Manager engine: Fit to Window asks where a third window goes (left, right or No Fit), like the other engines, and keeps the arrangement you choose, also when the iPad is turned.

## 1.1.2

### Fixes
- Stage Manager engine: touching a window behind another one brings it to the front when you lift your finger. This was missing from 1.1.0 and 1.1.1, so a scroll or tap in a background window left the other window active.
- Stage Manager engine: pressing the red or yellow button on a window behind another one no longer brings it straight back.
- Stage Manager engine: typing on the on-screen keyboard over another window no longer brings that window to the front.
- Stage Manager engine: with a hardware keyboard, a floating or a split keyboard, the Dock no longer hides as if the full keyboard were up.
- Stage Manager engine: Fit to Window tiles the windows again when the iPad is turned.
- Stage Manager engine: Bring All to Front and Send All to Back move every window at once.
- Stage Manager engine: a window leaving full screen comes back in front.
- Stage Manager engine: swiping up to the Home Screen or using the App Switcher over a window no longer brings that window back.

## 1.1.1

### Fixes
- Stage Manager engine: full-screen apps (Safari and others) were drawn shorter than the screen, with their top cut off.
- Stage Manager engine: typing in a window could make the keyboard close again and again.
- Stage Manager engine: with Open Apps as Windows on, an app opened from the Home Screen onto an empty desktop opens as a window again, instead of coming back full screen.
- Stage Manager engine with an external display: the Window menu's swap rows and layouts work on the active window's own screen, and new windows on the display are placed within the display's desktop.
- Mac pointer: Use Pointer Control Style follows the pointer Color when it's set to None.

## 1.1.0

### New
- **Stage Manager window engine (iPadOS 16).** Pick Stage Manager in Settings > Status Bar > Window Engine, and iPadOS's own Stage Manager runs your windows with a Mac look: title bars with traffic lights, native full screen, the Window menu and resize handles. It works on iPads with Stage Manager, and on older iPads with TrollPad. It's the recommended engine where it's available, and new installs on those iPads start with it.
  - Windows open on the desktop together, from the Home Screen, the Dock, Spotlight, notifications, links and MacStatusBar&Dock's menus. A fifth window minimizes only the oldest one.
  - Full screen stays on the desktop: other windows can come in front of or behind a full-screen app, as with the other engines. The green button toggles back to the window.
  - Window menu: layouts, Fit to Window, Swap rows, Minimize All, Bring All to Front / Send All to Back, and Move to Other Display.
  - Resize Handles: choose MacStatusBar&Dock's or Stage Manager's, and tint either one.
  - A window in the background comes forward when you lift your finger, so scrolling in it doesn't turn into a tap.
- **External display with the Stage Manager engine (iPadOS 16).** The external display gets its own Mac desktop, with a menu bar, Dock and wallpaper. See "External display" below for what it can and can't do yet.
- **Traffic lights everywhere:** grey on inactive windows, with symbols on hover or press, for every window engine.
- **Use Pointer Control Style** (Settings > Pointer): the Mac pointer can take the Color, Border Width and Increase Contrast from the Pointer Control settings on the same page. It's off by default, so the pointer starts as the classic black-and-white arrow.
- One-time notice after updating on iPadOS 16: Stage Manager is now a window engine, with a button that opens the Window Engine picker. iPads without Stage Manager get a note that TrollPad turns it on.

### Improvements
- Resize handles start untinted. Turn on Tint Resize Handles in Settings > Status Bar to give them each app's color; if you had already switched it on yourself, it stays on.
- The traffic lights look up the active app once per change instead of on every frame.

### Fixes
- With an external display, the Mac pointer no longer stays behind on the iPad's menu bar after the pointer moves to the other screen, and it points the right way after the iPad is turned.

### External display (iPadOS 16, Stage Manager engine)
Works:
- Its own desktop: menu bar (Apple menu, app menus, status items), Dock, wallpaper.
- Windows with title bars and traffic lights; the front window on the display drives its menu bar.
- Window > Move to Other Display, in both directions.
- Window menu layouts use that display's own size, above its Dock.
- Full screen on the display (its Dock hides), independent of the iPad.
- Apps opened from the display's Dock open there.

Doesn't work yet:
- Opening an app from the display's Dock brings that app's whole group of windows to the display (Stage Manager's own rule).
- After a respring, windows on the display come back only when they're opened again.
- A window moved to the other screen keeps its size relative to the screen it came from.
- The Window menu doesn't check-mark the current layout for windows on the display.
- Up to 4 windows per desktop (Stage Manager).
- Tested with a wired display (Lightning to HDMI); AirPlay is untested.

### In the works
![An early iPadOS 15 second desktop on a TV](./images/ios15-tv-desktop-teaser.jpg)

- A second desktop on external displays for iPadOS 15. An early version already runs its own menu bar, Dock and apps on the TV, separate from the iPad. It isn't in this update: it still has to handle the pointer on the TV.

## 1.0.10

### New
- VPN menu in the status bar: while a VPN is connected, iOS's own VPN badge shows as its own item next to the status icons, like the VPN menu on a Mac. Its menu shows the VPN's name, Disconnect (auto-connect is turned off too, so it stays off), a button that opens the VPN's app and VPN & Device Management.
- Respring warning with Aerial 5.0: Aerial 5.0 goes online while SpringBoard starts, and with a VPN on (or just turned off) that can hang on a black screen. Resprings now warn first (the Apple menu, Settings, Control Center toggles and package managers that use iOS's standard respring), with VPN Settings, Respring Anyway and Cancel.
- Haptic Touch Menus: choose Mac or Stock in Settings > Status Bar > App Menus. Mac menus have slimmer rows and adapt to a trackpad or mouse.

### Improvements
- Dock and Home Screen Haptic Touch menus open without a pause right after a respring.
- Long notifications show as much of the message as fits the full banner width, instead of a narrow column.
- Mac-style banners step aside while Destra is switched on (both at once squeezed every banner); Settings says which tweak shows them.
- Automatic Crash Recovery tells a stuck SpringBoard (restarted by the system) from a crash, and no longer turns MacStatusBar&Dock off when another tweak was the one stuck. Report a Problem explains what happened instead of "the crash report could not be read".

### Fixes
- The VPN menu's Open button opened nothing, and VPN & Device Management was missing or opened General.
- The VPN icon could briefly overlap the Airplane Mode icon right after a VPN connected.

## 1.0.9

### Fixes
- The date and time could overlap in the status bar after an app was opened from a link (for example a Reddit link in Safari): iOS left a second time label visible next to the clock.

## 1.0.8

### Improvements
- Window sizes stay steady with Aerial 5.0: tiled windows are the same height, and new windows no longer make a small second move after they appear.
- Windows minimized before a respring no longer flash up while they're brought back.
- Tinted resize handles now do their work only for apps that are in a window (less background work).

### Fixes
- Fill Screen (and the other Window menu layouts) chosen for an app in full screen came out about 4% smaller than the screen with Aerial 5.0.
- Fill Screen could leave a gap above the Dock after turning the iPad.
- Reddit's Home feed could skew after its window was resized.

## 1.0.7

### New
- Tinted resize handles: a window's resize handles take a soft version of its app's button color or icon color (Notes yellow, Settings blue, WhatsApp and Spotify green, themed icons included). Switch: Settings > Status Bar > Windows > Tint Resize Handles.
- Esc ends typing in windows: Esc puts away the text cursor in a windowed app, like clicking the desktop on a Mac. Terminal apps keep their Esc, and apps that use Esc themselves are left alone. Switch: Settings > Status Bar > Keyboard.
- No Fit: the "Where should it go?" question for a third window has a No Fit button in the middle (tapping outside the sides does the same). The app opens untiled in the middle, and Fit to Window leaves it alone until it's closed.

### Improvements
- The third window's side question now comes before the app launches, so the app opens straight into its place instead of being squeezed in afterwards.
- Only the window you're using keeps a blinking text cursor, also with a hardware keyboard: clicking another window, the desktop or the Dock ends typing in the others.

### Fixes
- Messages: tapping Send did nothing in a small window (the Return key still worked).
- iPadOS 16: the first tap on a Dock icon after a while could be lost, or pull down Notification Center.
- Fill Screen chosen for an app in full screen was undone by Fit to Window.
- Reddit's Home feed could open skewed in a window.

## 1.0.6

### Fixes
- In rare cases iOS kept sending a windowed app the same update over and over (about 130 times a second) until the next respring. Video stuttered, touches lagged and the battery drained about twice as fast. Seen with YouTube on an older iPad; such repeats are now stopped.
- With Fit to Window, a side picked for a third window could be undone, leaving the window in the middle of the screen; a new window moved aside so it doesn't cover another could also be put back on top of it.
- A window left slightly scaled down by an animation came out smaller than asked by Fill Screen, Fit to Window and tiling.
- SpringBoard's memory could slowly grow with every Control Center open when a tweak that adds Control Center gestures was installed.
- MilkyWay4 windows: dragging the drawn resize corner now resizes the window (it used to reach the app underneath).

### Experimental (iPadOS 17/18)
- iPadOS 18 (experimental): four more parts follow iPadOS 18's renamed internals: the App Switcher, the ringer switch, and the Dock's suggested apps.
- iPadOS 17 and 18 (experimental): the Settings entries no longer risk hiding another tweak's entry with a similar name, and the version checks are lighter.

## 1.0.5

### New
- Your notifications in the Today panel (tap the clock). They appear in their own box above the widgets, newest first, with the newest 5 shown and "Show N more" for the rest. Tap one to open it, swipe left to clear it, or use Clear for all. The box hides itself when there are none, and works with Lock Screen tweaks that group notifications. Switch: Settings > Status Bar > Notifications in Today View.

### Improvements
- Report a Problem's explanation in Settings now says what it's for and what the report contains.

### Fixes
- SpringBoard could freeze while scrolling far down the Today panel.

### Experimental (iPadOS 17/18)
- iPadOS 17 and 18 (experimental): Report a Problem now includes a short diagnostics section (which parts of the tweak don't match this iOS, and the Dock's layout), names and numbers only, so issues that don't crash can be fixed too.

## 1.0.4

### Experimental (iPadOS 17/18)
- Experimental fixes for iPadOS 17 and 18 (not tested on those versions yet): the Mac status bar no longer crashes at every respring on iPadOS 18 (it asked iOS for its lock screen manager too early), the multitasking dots can be tapped again, and the Dock has no stray line or extra width at its right end. iPadOS 15 and 16 are unchanged.

## 1.0.3

### Experimental (iPadOS 17/18)
- Experimental fixes for iPadOS 17 and 18 (not tested on those versions yet): the Dock background no longer extends past its edge on the right, the running-app dots sit below the icons instead of on them, and two likely causes of crashes with Split View & Slide Over or Stage Manager are removed. iPadOS 15 and 16 are unchanged.

## 1.0.2

### Fixes
- Tapping the Dock icon of an app that is already open full screen now turns it into a window (with Open Apps as Windows on), like its green button. Before, the window vanished again and the app stayed full screen (on some iPads also turned to portrait).

## 1.0.1

### Fixes
- With Aerial 5.0, an app opened from its Dock icon could come up tiny and distorted (with its traffic lights) and stay that way until full screen and back. Windows already affected repair themselves.
- With Fit to Window on, a second window opened from its Dock icon lost its tile.
- On the Lock Screen (and with it pulled down), only the Apple menu shows: no traffic lights or app menus left from the app that was open.

### Experimental (iPadOS 17/18)
- iPadOS 17 and newer (experimental): the Status Bar and Dock pages always show up in Settings now, so Enable Anyway can be reached. They are also listed with your other tweaks.

## 1.0.0

First public release: a macOS-style desktop for iPad (Mac menu bar with app menus, Mac-looking windows with Fit to Window tiling, a magnifying Dock, per-app audio mixing, Mac-style banners, a Mac pointer and more). iPadOS 15 and 16, rootless.

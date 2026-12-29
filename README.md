<p align="center"><img src="./images/icon.png" width="128" alt="MacStatusBar&amp;Dock icon"></p>

<h1 align="center">MacStatusBar&amp;Dock</h1>

<p align="center">A Mac desktop on your jailbroken iPad.</p>

<p align="center"><a href="#install">Install</a> · <a href="#features">Features</a> · <a href="https://besiktasliseba.github.io/repo/">Sileo repo</a> · <a href="CHANGELOG.md">Changelog</a> · <a href="#report-a-bug">Report a bug</a></p>

<p align="center"><img src="https://img.shields.io/endpoint?url=https%3A%2F%2Fbesiktasliseba.github.io%2Frepo%2Fbadges%2Fhavoc-downloads.json" alt="Havoc downloads"> <img src="https://img.shields.io/badge/iPadOS-15%20to%2018-blue" alt="iPadOS 15 to 18"> <img src="https://img.shields.io/badge/jailbreak-rootless-blue" alt="Rootless"> <img src="https://img.shields.io/badge/license-GPL--3.0-blue" alt="License GPL-3.0"></p>

A MacBook-style desktop for your jailbroken iPad. You get a Mac menu bar with real app menus, Mac windows on the window engine you choose, Mission Control with desktops, a Finder and a Dock. It works with your fingers or with a trackpad or mouse, in every orientation. Connect a TV or monitor, and it becomes a second screen with a Mac desktop of its own.

| | |
|---|---|
| Device | iPad only. On an iPhone it does nothing, even on one made to look like an iPad. Builds with the iPad check removed are not supported. |
| iPadOS | 15 to 18. On newer versions it stays off until you turn on Enable Anyway. |
| Jailbreak | Rootless. The test iPads use Dopamine and palera1n. |
| Needs | A hooking platform (ElleKit, libhooker or Substrate), Choicy or the official iCleaner Pro, and AltList. Sileo installs what's missing. |
| Window engine | Optional: Aerial, Zetsu, MilkyWay4 or Apple's Stage Manager. See [Window engines](#window-engines). |
| License | Free and open source (GPL-3.0-only). |

[Screenshots](#screenshots) · [Install](#install) · [Features](#features) · [Window engines](#window-engines) · [Compatibility](#compatibility) · [Troubleshooting](#troubleshooting) · [Security on older iPadOS](#security-on-older-ipados) · [Privacy](#privacy) · [Report a bug](#report-a-bug) · [Settings reference](./docs/settings.md) · [Changelog](./CHANGELOG.md)

## Screenshots

<table>
<tr><td width="50%"><img src="./images/screenshot-01-desktop.jpg" alt="A Mac-style desktop with a menu bar, three windows, desktop icons and a magnified Dock"><br>Menu bar, windows and Dock</td><td width="50%"><img src="./images/screenshot-02-genie-effect.jpg" alt="A window flowing into its Dock icon with the Genie Effect"><br>Genie Effect</td></tr>
<tr><td width="50%"><img src="./images/screenshot-07-tv-desktop.jpg" alt="A desktop with menu bar, Dock and windows on a TV, beside the iPad's own screen"><br>A desktop of its own on a TV or monitor</td><td width="50%"><img src="./images/screenshot-04-finder.jpg" alt="A Finder window with a right-click menu, desktop icons and sticky notes"><br>Finder, desktop files and sticky notes</td></tr>
<tr><td width="50%"><img src="./images/screenshot-03-tiling.jpg" alt="Calendar and Clock tiled to the left and right half of the screen"><br>Drag a window to an edge to tile it</td><td width="50%"><img src="./images/screenshot-05-mac-switcher.jpg" alt="Mac Switcher with three desktops and three windows"><br>Mac Switcher with several desktops</td></tr>
<tr><td width="50%"><img src="./images/screenshot-06-web-app.jpg" alt="Wikipedia as a web app in its own window beside Clock and Calculator"><br>Web apps in their own windows</td><td width="50%"><img src="./images/screenshot-08-battery-and-control-center.jpg" alt="The battery menu and the Mac-style Control Center"><br>Battery menu and Control Center</td></tr>
</table>

## Install

1. In Sileo or Zebra, add this repo. On the iPad you can also open the address in Safari and tap Add to Sileo.

   ```
   https://besiktasliseba.github.io/repo/
   ```

   It's also on [Havoc](https://havoc.app/package/macstatusbardoc), with the same package.

2. Install **MacStatusBar&Dock** and respring when Sileo asks.
3. For windows, add a window engine, or use Apple's Stage Manager on iPadOS 16 to 18. Settings > Windows & Multitasking > Window Engine lists them, with a GET button for each one you don't have yet.

After the respring:

- Apps still open full screen. Tap the green light in the menu bar to put an app in a window, or turn on **Window > Open Apps as Windows** to open every app in one. With the Stage Manager engine, apps open as windows from the start.
- The switches are in Settings > Status Bar, Desktop, Windows & Multitasking and Dock, right below General (on iPadOS 18, after the card with General and Accessibility). Lock Screen, Optimize Performance and Web Apps have rows of their own, and so has Displays while an external display is connected. A few switches sit on Apple's own pages: Hide Large Titles in Display & Brightness, Settings Search in General (iPadOS 15 to 17) and, on iPadOS 15 and 16, App Menus with the Home Screen settings and Updates Tab in App Store. On iPadOS 17 and 18, App Menus is in Settings > Dock and Updates Tab in General. The [Settings reference](./docs/settings.md) explains each one.
- Desktops and Mission Control stay off until you turn on Settings > Windows & Multitasking > Mac Switcher.

Updates come through Sileo, and the Apple menu shows Update Available when your package list has a newer version. The checksum and source commit of every published package are in [RELEASES.md](https://github.com/BesiktasliSeba/repo/blob/main/RELEASES.md).

## Features

| On a Mac | In MacStatusBar&Dock |
|---|---|
| A charge limit, with the Mac running on its power adapter | Charge Limit and Run on Power Adapter in Settings > Battery |
| Menu bar with the Apple menu and app menus | The same, plus Wi-Fi, battery, audio and VPN menus |
| Control Center | A Mac Control Center you can choose in Settings |
| A second display with its own desktop | Full-screen extended display on a TV or monitor: with Aerial on iPadOS 15 (Experimental), and with Stage Manager on iPadOS 16 to 18 |
| Windows with traffic lights | Mac windows on Aerial, Zetsu, MilkyWay4 or Apple's Stage Manager |
| The Genie Effect | A window you minimize with its yellow light or from the menu flows into its Dock icon and back out of it |
| Mission Control and Spaces | The Mac Switcher, with up to 8 desktops that slide with your fingers |
| Finder and the desktop | A Finder window that also opens and makes archives, and your files on the first Home Screen page |
| Dock | A Dock with Finder, Launchpad, recent apps, a Downloads stack and a Trash, and icons that grow under the pointer when you turn on Magnify Icons |
| Activity Monitor | An Activity Monitor window with your processes' CPU, memory and disk use, also in the App Library and the Dock |
| Calculator | A Calculator app with Basic, Scientific and Programmer modes, Paper Tape and RPN, on iPadOS 15 to 17 |
| Web apps, with Add to Dock in Safari | Web Apps: a website as its own app, with its own icon, window and sign-ins |
| Search in System Settings | A search field at the top of the Settings sidebar, on iPadOS 15 to 17 |

The Mac look is on right after install, and most features have their own switch. Some extras start off, such as Magnify Icons in the Dock, Drag Windows to Screen Edges to Tile, Extended Display, Charge Limit, the Mac Switcher, the auto-hiding menu bar, seconds in the clock, tinted resize handles, the keyboard extras and the Lock Screen options. The [Settings reference](./docs/settings.md) shows how each switch starts.

### Full-screen extended display (iPadOS 15, Experimental)

- Connect a TV or monitor and use it as a second screen, filled edge to edge. It has a Mac desktop of its own, with a menu bar for the app you use there. You also get a Dock with your apps, Launchpad, and app windows with red, yellow and green buttons. Use apps there in windows or full screen while you use other apps on the iPad.
- Windows there snap, tile and resize like the ones on the iPad. They come back after a respring or when you connect the display again.
- You can have several desktops on the display, shown at the top of its Mac Switcher. Add one with +, click one to go there, or drag a window onto it. Right-click an app in the display's Dock for its windows, Move to iPad and Quit.
- To move the pointer to the display, push it over the iPad's edge where the display stands, without waiting. Choose that side in Settings > Displays: drag the display in the picture to where it stands. The pointer comes back the same way. If it does not go over there, hold it against the iPad's top edge for a moment. When you unplug the display, its windows open on the iPad.
- Set how much fits on the display with Resolution in Settings > Displays.
- To turn it on, choose the Aerial window engine in Settings > Windows & Multitasking. Then connect the display, tap it in Settings > Displays and set Use As to Extended Display. You need a mouse or trackpad, and a hardware keyboard to type there. It's off until you turn it on.
- It's the first known tweak that does this on iPadOS 15.

### Charge Limit and Run on Power Adapter

- Charge Limit in Settings > Battery > Battery Health (Battery Health & Charging on iPadOS 16 to 18) stops charging at 80, 85, 90 or 95% while the iPad stays plugged in, and starts again 5% lower. Plugged in above the limit, the iPad uses its battery down to the limit first, and about once a month it charges to 100% to keep its battery reading accurate.
- Run on Power Adapter, on the same page: while the iPad is plugged in, the power adapter runs it and the battery keeps the charge it had, as on a Mac. Below 50%, it charges to 50% first. Both are off until you turn them on.
- While either one holds the charge, the battery rests: almost no charge cycles and less wear. 0 mA was measured going into or out of the battery during the hold on all four test iPads, iPadOS 15 to 18.
- The battery menu shows where charging stands, such as Charging On Hold at 80%, and has Charge to Full Now for the days you need a full battery. On iPadOS 16 and 17, while charging is held, the menu bar's battery shows a plug instead of the charging bolt.
- Current limits: under heavy load the battery can still help the adapter in short bursts. With some fast USB-C adapters, an iPad plugged in above the limit stays there until you unplug it, instead of coming down. If an iPad can't pause charging with an adapter, Settings and the battery menu say so and it charges as usual.

### Menu bar

- The Apple menu has About This iPad, App Store, Force Quit, Respring, Safe Mode, Lock Screen, Sleep and Shut Down. The app in front gets App, Edit, Go and Window menus. About This iPad opens over your windows and can be moved around its desktop, as on a Mac.
- Menus open at once, as on a Mac. With a menu open, moving the pointer along the menu bar opens the next one, the SSH, VPN, Wi-Fi, AirPods and battery menus too, and the item you pick blinks before the menu closes.
- Tap the clock to drop down your Today View widgets, with your notifications above them.
- The Wi-Fi icon opens a Wi-Fi menu, so you can join a network without Control Center. The Audio menu gives each app its own volume, and apps can play at the same time. While a VPN is connected, it gets its own menu with Disconnect.
- The battery opens a battery menu, as on a Mac, with Low Power Mode, Charge Limit, Sleep Guard and Battery Settings, and a Control Center icon next to the clock opens Control Center. While the iPad charges, the top of the menu shows how long until the battery is full, as on a Mac. Battery Menu in Settings > Status Bar turns both off. With Control Center Style Mac, the Control Center icon stays.
- When the iPad is plugged in but not charging, the battery menu says why, such as a hold by iPadOS, a power adapter too weak for what the iPad is using, a battery too warm or too cold, or a full battery. Its Battery Settings row opens Battery Health.
- Click or tap the AirPods icon in the menu bar for an AirPods menu, as on a Mac: the battery of each AirPod and the case, Noise Control and Disconnect. On iPadOS 15 and 16, where iPadOS shows no icon for connected AirPods, the menu bar shows a headphones icon of its own that opens the menu. AirPods Menu in Settings > Status Bar turns it off.
- Right-to-left languages get a mirrored menu bar, as on a Mac. Status Bar Style switches back to the stock iPadOS bar.
- Menu Bar Size in Settings > Status Bar: Medium and Large make the menu bar taller, with larger text, icons and menus that are easier to tap with a finger.
- Live Activities in Menu Bar in Settings > Status Bar shows what's playing and your calls as small pills next to the status icons, as on a Mac. A tap on one opens a card to control it. On iPadOS 15.6.1, 16.7.7, 17.5.1 and 18.5, Clock timers show there too.
- Battery Percentage in Icon in Settings > Status Bar shows the battery level as a number inside the battery icon.
- With a hardware keyboard, the keyboard and dictation buttons sit in the menu bar, next to its icons, instead of at the bottom of the screen. The setting is Keyboard Button in Status Bar in Settings > Status Bar (on by default). In Split View and Slide Over, the buttons stay at the bottom.
- Over a full-screen app or game that hides the menu bar, push the pointer to the top edge or swipe down from the very top to show it, with the app's red, yellow and green buttons. The red one leaves the app, and the bar hides again by itself.
- Show Apps' Own Menus in Settings > Status Bar: with an app in front, the menu bar also shows the app's own menus, such as Safari's File, View, History, Bookmarks and Tabs, as on a Mac. A command you tap runs in the app, as its keyboard shortcut would. When they don't all fit, as in portrait, only the ones that fit are shown.
- While a display is connected, the menu bar has a Display menu with the display's name, size and resolution. On iPadOS 15, you can turn on Extend to External Display there or go back to Mirror iPad. You can also pick the resolution and text size, and move a window to the display or back. On iPadOS 16 to 18, the menu shows whether the display mirrors the iPad or is a desktop of its own. It also opens Display Settings.

### Control Center

- Control Center Style in Settings > Status Bar picks which Control Center opens: Mac, iPadOS or BigSurCenter. Only the chosen one loads, and until you pick one you keep the Control Center you had.
- Mac is a Control Center like the Mac's: Airplane Mode, Wi-Fi, Bluetooth, Display, Sound and Now Playing at the top, and your other controls below. Wi-Fi and Bluetooth open a page of networks or devices, and Sound's page has a volume for each app.
- On iPadOS 18, + and the power button sit at its top, and Display's page has Dark Mode, Night Shift and True Tone. In edit mode you can resize or remove the tiles like Apple's, and Add a Control lists them under Mac Control Center. Mac has its own list of controls, made once from yours, so what you change there stays there and iPadOS's own list isn't changed.
- The menu bar's Control Center icon lights up while Control Center is open, and a second tap closes it. The Control Center size slider sets how large the Mac Control Center (iPadOS 15 to 17) or BigSurCenter opens.
- On iPadOS 15 to 17, a Calculator button for Control Center opens the tweak's Calculator. It's added by itself once where Control Center has room; otherwise add it in Settings > Control Center. Remove it there and it stays removed.

### Windows

- Title bars, traffic lights, rounded corners and resize handles, on the engine you already use.
- Show Resize Handles in Settings > Windows & Multitasking > Resize Handles shows the resize handles on every window, only on the front window or never, and windows still resize from their corners.
- Magnify Traffic Lights in Settings > Windows & Multitasking: touch a window's red, yellow and green buttons with a finger and they grow, with their symbols, so the one you want is easy to hit. Slide to another, lift to use it, or lift away to cancel, and a finger drag that starts on the buttons opens them instead of moving the window. With a trackpad or mouse, the button under the pointer grows a little, and a click stays a plain click.
- Swiping up from the bottom or pressing the Home button minimizes your windows so the Home Screen shows, and opening an app brings its window back. With a trackpad or mouse connected, going Home leaves your windows where they are, as on a Mac, unless you turn off Adapt to Trackpad & Mouse. Home Minimizes Windows in Settings > Windows & Multitasking turns it off.
- A window you minimize with its yellow light or from the menu flows into its Dock icon and back out of it, as on a Mac (the Genie Effect), also on an external display. With Reduce Motion on, windows fade instead.
- The Window menu has layouts (halves, quarters, Fill Screen, Center) and Fit to Window, which tiles your windows side by side and keeps each one in its place when another closes or joins. Layouts and tiles reach the screen's edges, from right under the menu bar down to the Dock. With no app or window in front, the menu shows only the items you can use.
- Drag Windows to Screen Edges to Tile in Settings > Windows & Multitasking (off until you turn it on): drag a window by its title bar to the left or right edge for half of the desktop, to a corner for a quarter, or into the menu bar to fill it. Drag it out again and it gets its old size back. Drag Windows to Menu Bar to Fill Screen, right below it, turns off only the menu bar part.
- A window you move or resize lines up with the screen edges, the menu bar, the Dock and other windows when you let go of it near them. Snap Windows to Edges in Settings > Windows & Multitasking turns it off.
- Windows can be moved partly off the left, right and bottom edges of the screen to keep them out of the way, with every window engine and on an external display with Stage Manager.
- Pin Window in an app's menu in the menu bar (or the Finder menu for Finder and built-in Mac windows) keeps a window above other windows on that display and desktop while you work in the windows behind it, with a pin button on its title bar to unpin it. A pinned window stays on screen when going Home minimizes your other windows. Pin Window isn't on an iPadOS 15 external display yet.
- When you turn the iPad, a window in a layout (Fill Screen, a half or a quarter) takes the same layout in the new orientation, and any other window goes back to where it last was in that orientation.
- Windows have a smallest size with every engine, as with Stage Manager: the app at least 320 x 300 points.
- Window Size in Settings > Windows & Multitasking sets the size new windows open at: Small, Default or Large. New windows open and step aside from each other the same way with every engine.
- App Window Sizes in Settings > Windows & Multitasking, right under Window Size, gives an app a window size of its own: Small, Medium, Large, Fill or iPhone, a tall window the shape of an iPhone where most apps show their iPhone layout. That size wins over Window Size and New Windows Open at Fill, also on an external display, and you can still resize the window. With Fit to Window, they are tiled like other windows, except apps set to Fill, which open over the tiles, and with Open Apps as Windows off, an app opens full screen and takes its size when you make it a window.
- New Windows Open at Fill in Settings > Windows & Multitasking makes new windows fill the desktop, and Fit to Window leaves them out. A window that opens where it last was keeps its place.
- Double-Tap a Title Bar to in Settings > Windows & Multitasking picks what a double tap on a window's title bar does, as on a Mac: Fill, Zoom, Minimize or Do Nothing. After Fill or Zoom, a second double tap gives the window its size from before.
- Keep Covered Windows in Front in Settings > Windows & Multitasking: when a window comes forward, a smaller window it would cover completely stays in front of it. It works with Aerial, Zetsu and MilkyWay4, and its row isn't shown with Stage Manager.
- Recent Apps with Left-Edge Swipe in Settings > Windows & Multitasking: with Stage Manager on iPadOS 16 to 18, a swipe from the left edge brings back the strip of recent apps; tap one to open it. With the Dock on the left, the left edge stays the Dock's.
- Recent Windows Strip in Settings > Windows & Multitasking: with Aerial, Zetsu or MilkyWay4 on iPadOS 15, minimized windows wait at the side of the desktop as small pictures, as with Stage Manager on a Mac. Tap or click one to swap it with the window in front, or drag it out to where you want it. Drag a window to the strip to put it there. The Home Screen keeps room for it while it holds a window. It's off by default.
- Drag a Corner into a Window in Settings > Windows & Multitasking: with Aerial, Zetsu or MilkyWay4, drag a full-screen app's bottom corner inward to turn it into a window, and its row isn't shown with Stage Manager. While on, swipes that start in those corners do this instead of Screenshot, Quick Note or going Home. It's off by default.
- Window Tiling Shortcuts in Settings > Keyboard turns on macOS 15's Globe-Control keys for the front window: an arrow key for half the screen, F to fill it, C to center it and R to put it back, and Shift or Option-Shift with an arrow to arrange two or three windows. On a keyboard without a Globe key, set another key to Globe in Modifier Keys.
- Custom Shortcuts in Settings > Keyboard: record a key combination to open an app or a link, arrange the front window or go Home. It's based on [KeyPilot](https://github.com/wanghuangjie/KeyPilot) by wanghuangjie. While KeyPilot itself is installed, its shortcuts work, Custom Shortcuts waits, and you can import KeyPilot's shortcuts.
- Window Tiling Shortcuts and Custom Shortcuts are on for new installs, and an update keeps your setting. A shortcut you record can take keys a built-in one uses, and Settings > Keyboard says which keys are shared.
- With Aerial, Zetsu or MilkyWay4 on iPadOS 15 to 18, every app with a window has its card in iPadOS's App Switcher, as with Stage Manager. A tap on the card brings the window forward.
- Only the window you're using keeps a text cursor, and Esc ends typing.
- With the Stage Manager engine on iPadOS 16 to 18, windows float over your Home Screen and stay where you put them, and an external display gets its own Mac desktop (tried on iPadOS 16 and 18).
- On an external display with Stage Manager, apps you open there join its desktop as windows at your Window Size, windows snap to its edges, its menu bar and its Dock, and closing the last window leaves its desktop empty. Its Dock has the Trash, Escape closes its App Library, and on iPadOS 18 it shows your Desktop Picture.
- On iPadOS 16 to 18, Settings > Displays, there while a display is connected, gives an external display its own menu bar (size and auto-hide), Dock (size, magnification, auto-hide and Trash), Window Size, New Windows Fill the Display, and Desktop Icons and Finder Windows (off until you switch it on). Rotation there (tried on iPadOS 16) turns the display's picture by 90°, 180° or 270°. Display Settings in the menu bar's Display menu has the same settings, without Rotation. A display follows your iPad's settings until you change one for it, and Use iPad Settings puts them back.

### Mac Switcher (Mission Control and Spaces)

Off until you turn it on in Settings > Windows & Multitasking > Mac Switcher. It takes the place of the App Switcher.

- Open it with a swipe up and pause, the same way iPadOS opens the App Switcher, a double press of the Home button, or Control-Up. Your desktops are at the top, and the windows of the current one below.
- Tap + to add a desktop (up to 8). Switch with a four-finger swipe, a swipe along the bottom edge, three fingers on a trackpad, or Control-Left and Control-Right.
- Drag a window onto another desktop to move it there. To remove a desktop, hold it and tap its remove button; its windows move to the desktop next to it.
- Flick a window up to quit its app, as in the App Switcher, or swipe it up with two fingers on a trackpad. Swipe Up to Quit in Settings > Windows & Multitasking turns it off.
- With the Stage Manager engine, and on iPadOS 15 with Extended Display, an external display has desktops of its own, as on a Mac. Open the Mac Switcher there from that display's Apple menu or with Control-Up, and Control-Left and Control-Right switch its desktops.
- It works with every window engine, and your desktops are still there after a respring. Show App Switcher in the Apple menu opens the iPadOS App Switcher once.

### Finder and the desktop

- A Finder window with a sidebar, list and icon views, Quick Look, Search, Undo and Put Back. Open it from the Dock or the Go menu.
- A double click on an archive (zip, rar, 7z, tar, tar.gz, tar.bz2, tar.xz, cpio, cab, lha and others) unpacks it beside itself, as on a Mac, and asks for the password when it needs one. Quick Look shows what is in it, and a file can be dragged out of there. A disc image (iso) or a comic book (cbz, cbr) opens as before; Expand in Quick Look unpacks it. Compress in an item's menu makes a zip, and Compress As a zip with a password or a tar.gz.
- Long copies, moves, Empty Trash and archives show their progress in one window, with the time left and a stop button.
- When a name is taken, Finder asks: Replace, Keep Both or Stop, for one item or for all. What is replaced goes to the Trash, and Undo brings it back.
- Undo and Redo, Move Item Here after a copy, New Folder with Selection, Rename for several items at once, Make Alias and Show Original. Type to select a file, and with a mouse or trackpad click a selected name to rename it.
- Finder shows folder sizes in its list and in Get Info, worked out in the background.
- Click a column header in Finder's list to sort by Name, Date Modified, Size or Kind, and click it again to reverse the order. You can also sort from the View menu.
- Quick Look also previews Office files and CSV, and you can move between previews with the arrow keys or a swipe.
- Show in Finder Menu in a Home Screen folder's Haptic Touch menu lists the folder in the menu bar's Finder menu, where a tap opens it.
- On My iPad shows the same folders as the Files app, with a folder for each app that shares its files there.
- The Trash has an Empty button at the top right, and emptying the Trash plays a sound unless the iPad is muted.
- Drag files between Finder windows, the desktop and the Downloads stack, or into an app, which gets a copy.
- Drop into Nested Folders in Settings > Desktop (on by default): hold a dragged item over a folder on the desktop or the Downloads stack in the Dock to open a menu of the folders inside, then drop it into any of them.
- Share on an app, in Applications or any .app in Finder or on the desktop, hands it over as an .ipa named after the app and its version. For an App Store app, a note says first that the copy only opens on iPads signed in with the same Apple ID. Nothing is decrypted.
- Open With in a file's menu, in Finder and on the desktop, lists the apps that open the file, as on a Mac. The app gets a copy and opens as a window when apps open as windows, so an .ipa opens straight in TrollStore. For an alias, Finder names its original and asks first.
- A double click on an .ipa in Finder asks first and then installs it. An app from the App Store installs on an iPad with the same Apple ID. Any other app goes to TrollStore.
- Files and folders from On My iPad > Desktop sit on the first Home Screen page, never over your apps. A long press or a right click opens their menus over your windows, and Hide Name hides an icon's name. In Settings > Desktop, Hide Desktop Icon Names hides them all and Icon Size sets their size. App Icon Corner Radius there sets how round the desktop's app icons are, from square to circle.
- On the desktop, with an item selected, the arrow keys move the selection and Space opens Quick Look, as in Finder.
- Desktop Picture in Settings > Desktop puts a picture behind the first Home Screen page, where the desktop is: one from Photos, one from On My iPad > MacStatusBar&Dock > Wallpapers (add your Mac's wallpapers there with the Files app, AirDrop or Add from Files), or one of iPadOS's own still wallpapers. The Lock Screen and the other pages keep your wallpaper.
- Sticky notes on the desktop: hold the desktop and choose New Sticky Note. Tap a note to type in it, drag its top bar to move it, drag its bottom corners to resize it, and hold it to change its color, rename it or move it to the Trash, where Put Back brings it back. Its top bar shows its name, its first line until you rename it. Show Sticky Notes in Settings > Desktop turns them off.
- Sticky notes on any Home Screen page: drag a note to the side of the screen and hold it there to take it to the page on that side, or choose Move to Page in its menu. Notes on a hidden page hide with it.
- In Settings > Desktop, iPad and External Disks (both on by default) show an iPad icon that opens On My iPad and icons for connected USB drives and SD cards on the desktop, with Eject in a drive's menu and by dragging it to the Trash. Disk Icon Style there picks a Modern or Classic Mac look for the disk icons, on the desktop and in Finder.
- On the Home Screen, a View menu in the menu bar controls desktop icons, icon size, names and sticky notes, and Fix View to First Page there (off by default; in Settings > Desktop while there's no such menu) keeps the Home Screen on its first page while keeping downward Spotlight search and the App Library icon in the Dock. With an app in front, Fix View to First Page is at the end of the app's own View menu, or in a View menu of its own where the app has none, such as Settings.
- Text files open in a small TextEdit window and save by themselves.
- USB drives and SD cards show up under Locations. exFAT and FAT32 work (FAT32 can't hold files over 4 GB). APFS and Mac OS Extended should work but haven't been tested, and iPadOS doesn't read NTFS. An SSD may need a powered hub.
- On iPadOS 16 to 18, each drive has an Eject button in Finder's sidebar, as on a Mac, and File > Eject and the drive's menu eject it too.
- Finder only changes files in your own places: On My iPad, the apps' Documents folders, drives and its Trash. Everything else can be opened and copied, but not changed.
- With the official iCleaner Pro installed, Finder's sidebar has an iCleaner row: it runs iCleaner's clean, or a clean and respring, from a Mac-style panel and shows how much space was freed. It cleans what you chose in iCleaner's own settings.

### Dock

- Magnification, dots under open apps, recent apps, and Finder and Launchpad at its start, like on a Mac. With Magnify Icons on in Settings > Dock, the icons grow in a smooth wave and their neighbours make room.
- Position on Screen in Settings > Dock puts the Dock on the left or right in landscape, and in portrait it stays at the bottom. Windows, Home Screen icons, the clock's Today drop-down and Mac-style banners keep clear of a side Dock, and over a full-screen app the pointer brings it out at that edge. A side Dock spans the full height below the menu bar so it fits more apps, and expands when the menu bar auto-hides.
- Dock Style in Settings > Dock: Default, Glass Shelf (the glass Dock of Mac OS X 10.5 to 10.9, with its reflections) or Frosted (the flat Dock of 10.10 to 10.15).
- Dock Background in Settings > Dock: any color and opacity for the Default or Frosted Dock, from see-through to solid. The dots and dividers turn dark or light to stay readable.
- Automatically Hide and Show the Dock in Settings > Dock hides it until you swipe up from the bottom or move the pointer to its edge, with every window engine. It replaces Stage Manager's own Dock option.
- An app's icon bounces in the Dock while the app opens, as on a Mac, except while Reduce Motion is on. Animate Opening Applications in Settings > Dock turns it off.
- A Downloads stack with search, which you can drag files into and out of. Your newest download is at the bottom, and a hold or a two-finger click on an item opens its menu: Open, Open With, Quick Look, Show in Enclosing Folder, Get Info, Rename, Share and Move to Trash.
- While something downloads, its progress shows on the stack's icon and in the stack, where an x cancels downloads from Safari and Finder copies into Downloads.
- Stack Style in Settings > Dock keeps this list with search or picks a Mac fan or grid, which piles the newest downloads on the stack's Dock icon.
- A Trash at its end, on for new installs (Show Trash in Dock in Settings > Dock). Drop files on it to move them to the Trash, a Dock app to take it out of the Dock, or a drive to eject it (iPadOS 16 to 18).
- Haptic Touch menus get Force Quit, App Size and Add App to Folder on app icons, and a folder's menu lists its apps. Add App to Folder moves the app into a Home Screen folder or a new one, as a drag would, also from the App Library.
- Menus that open from the Dock and the Downloads stack sit over their icon with the Mac's arrow pointing at it.
- On iPadOS 15 to 18, icon themes such as SnowBoard's change Finder, Launchpad, Downloads, the Trash and Activity Monitor like any app icon. The identifiers are under [For theme makers](#for-theme-makers).
- In Edit Home Screen, Finder, Launchpad, Downloads and the Trash jiggle with the other Dock icons and don't open when tapped. On iPadOS 15 to 18, SnowBoard's double-tap menu works on them too.

### Web Apps

- Web Apps in Settings (right below Optimize Performance) turns a website into an app, as Add to Dock does in Safari on a Mac. The web app has its own icon on the Home Screen and in the Dock, opens in its own window, shows its own name in the menu bar and keeps its sign-ins and cookies apart from your browser. Add one there with Add Web App, or with File > Add to Dock in Safari or Reynard.
- Web apps work on iPadOS 15 to 18 and run on Gecko, the engine of the Reynard browser. The engine is set up once, with your first web app: copied from Reynard if version 0.26.0 is installed, otherwise downloaded from Reynard's releases on GitHub (about 111 MB). It takes about 294 MB, and deleting the last web app deletes it. After an update of the tweak that brings a newer engine, the new one is set up the same way by itself, once, and a web app opened before it's ready shows the progress.
- A web app shows the website's own icon, or a picture you pick with Change Icon. On many websites it answers the cookie banner with "reject" for you. It never accepts for you, so a "pay or accept" wall still shows.
- Notifications and Badges on a web app's page (off until you turn it on) lets its website send notifications with the web app's icon and show a number on it. iPadOS asks once for each web app. It works while the web app is open: a hidden or closed one sends nothing until you open it again.
- Each web app's page in Settings has Keep Running in Background and Block Trackers (Standard, Strict or Off). A web app you haven't used for a while is closed to free memory and opens again where you left it. Links to other websites open in Reynard if it's installed, otherwise in your default browser.
- Rename a web app on its page in Settings or with Rename in its icon's menu on the Home Screen, and delete it there with Remove App, like any app. Settings > General > iPad Storage lists each web app with its own size, and the shared Web Engine once.

### Activity Monitor and RAM & CPU

- An Activity Monitor window lists the running processes with their CPU, memory and disk use. Sort by any column, search, pick All, My or System Processes, inspect a process or quit an app. System processes show no figures, and the Energy and Network tabs have no figures per process.
- Activity Monitor is also an app in the App Library, in Utilities and in its search. Add to Dock in its menu puts it in the Dock, where it works like an app. While its window is open, also minimized, it shows in the Dock as an open app, with a dot, and leaves when the window closes. Keep in Dock in its menu keeps it there. While its window is open, it's also in Command-Tab with your apps, in the order you last used it. It's never saved with your Home Screen layout. Show in App Library in Settings > Optimize Performance turns it off.
- RAM & CPU in Control Center shows the available and used memory and the CPU load, and a tap opens the details, with a button for Activity Monitor. On iPadOS 15 to 17 it's added to Control Center by itself once, where it fits without moving anything, and not again after you take it out. Activity Monitor also opens from the Go menu and from Spotlight's actions.
- With Memory Magic on iPadOS 15 to 17, a tap on its tile offers to put RAM & CPU in its place.
- Optimize Performance in Settings (right under Accessibility, and from Settings > Windows & Multitasking) adds a live Memory Monitor with memory pressure, your top memory apps with Relaunch, a 24-hour list of apps iPadOS closed for low memory, an optional menu bar memory item, low-memory banners and reversible performance switches. At the bottom of that page, Advanced Diagnostics has a Tweak Resource Breakdown, a Performance Check and, on iPadOS 16 to 18, System Address-Space Health. Nothing runs until you open it.

### Battery

- Settings > Battery > Battery Health (Battery Health & Charging on iPadOS 16 to 18) opens on every iPad, as on an iPhone, with the battery's Maximum Capacity and Cycle Count, Charge Limit and Run on Power Adapter, also while another battery health tweak is installed.
- Sleep Guard, in the page's Battery Use group and on unless you turn it off, lets the iPad sleep when a hold left behind by a process that's gone is the only thing keeping it awake with the screen off.
- While the screen is off, the tweak's own timers stop, such as Activity Monitor's refresh and the RAM & CPU tile's.

### Settings

- The Status Bar, Desktop, Windows & Multitasking and Dock pages sit right below General and look like Apple's own pages. On iPadOS 18 they are after the card with General and Accessibility.
- On iPadOS 15 to 17 the sidebar is shorter: Notifications & Sounds and Focus & Screen Time each open Apple's two pages. On iPadOS 17 and 18, Apple's Multitasking & Gestures settings sit inside Windows & Multitasking.
- Ethernet is listed in the sidebar with or without an adapter, except while a trackpad or mouse and a keyboard are both connected and no adapter is.
- On iPadOS 15 to 17, a search field at the top of the Settings sidebar finds Apple's settings, like the search in System Settings on a Mac, and always finds MacStatusBar&Dock's own settings. Show Tweak Settings in Search, in Settings > General, adds your other tweaks' settings. On iPadOS 18, Settings' own search finds the tweak's pages by name.
- Settings > General > iPad Storage lists the jailbreak, its tweaks, package downloads and other large items on their own rows instead of counting them as System Data or iPadOS. Each web app has its own row with its size, and the shared Web Engine one row. A connected USB drive or SD card gets its own row too, with a bar of what fills it: tap it for its space by kind and by top folder, and on iPadOS 16 to 18 to eject it.

### Also included

- A Mac pointer, with an I-beam over text and macOS's resize pointers at window edges and corners (on by default on iPadOS 18; on 15 to 17, turn on Mac Resize Pointers in Settings > Pointer), plus Shake Pointer to Locate in Settings > Pointer
- Mac Lock Screen on the Lock Screen page in Settings, off by default: a Mac clock, your picture and name above the unlock hint, an optional lock message, Mac-style cards, notifications grouped by app, Wi-Fi and battery at the top right and a blurred wallpaper. Each part is optional.
- Mac-style notification banners, or iPadOS's or Destra's with Banner Style, and a mute icon. Options in a Mac banner opens the notification's own actions, Reply lets you answer there, and a right click offers Mute for 1 Hour, Mute for Today and Notification Settings
- A Go menu with the apps you choose, and an auto-hiding menu bar
- A Mac-style Calculator app on iPadOS 15 to 17, on your Home Screen: Basic, Scientific and Programmer modes, Paper Tape, RPN and keyboard input. iPadOS 18 keeps Apple's own.
- Home Screen options: page dots, app names, the Home Bar, and whether a swipe past the last page opens the App Library
- Keyboard extras for keyboards without a function row
- Spotlight extras you can turn on: tweak settings, actions, your windows, and your Desktop and Downloads files
- Longer Auto-Lock times, up to 2 hours, which the tweak makes iPadOS keep (on its own, iPadOS takes anything over an hour for Never)
- An SSH switch, in Settings and in Control Center, and Ethernet settings
- VoiceOver labels for the menu bar, the traffic lights and Finder, and Reduce Motion support

### Built to be safe

- If SpringBoard crashes twice in a row because of this tweak, or freezes again shortly after every start, Automatic Crash Recovery turns off what crashed (a larger Menu Bar Size goes back to Small), tells you in Settings and offers Report a Problem. A crash in another tweak doesn't count.
- Crash Reporter in Settings > Optimize Performance (on by default) shows a Mac-style problem report when an app crashes, fails to open or closes in front of you for low memory, with Reopen, details and a Copy button that strips personal paths and identifiers.
- On an iPadOS version it hasn't been tested on, it stays off until you choose Enable Anyway.
- Package managers, the jailbreak apps and Filza get none of its app parts (Sileo and Zebra get only a small fix that keeps their queue working in a window), so they keep working and you can always remove it.
- It goes online only for Web Apps: to download the web engine (with your first web app, and once more after an update that brings a newer engine), and for the websites your web apps open. See [Privacy](#privacy).

## Window engines

The menu bar and the Dock work on their own. App windows come from a window engine, and MacStatusBar&Dock gives them the Mac look. Pick one in Settings > Windows & Multitasking > Window Engine. Only that one loads (MacStatusBar&Dock sets up Choicy or iCleaner Pro for you), and a switch takes a respring.

| Engine | iPadOS | Notes |
|---|---|---|
| Stage Manager, by Apple | 16, 17, 18 | Needs Stage Manager on the iPad (TrollPad adds it to older iPads). A new install on iPadOS 16.1 to 18 starts with it where it runs. Up to 7 windows per desktop. Gives an external display a desktop of its own (tried on 16 and 18). Tested on 16.6, 16.7.7, 17.5.1 and 18.5. |
| Aerial 5.1, 5.0 or 3.0, by uz.ra | 15, 16 (17 and 18: 5.1) | On iPadOS 15, gives an external display a desktop of its own (Experimental). Aerial 5.0 and 5.1 have to be activated in their own settings before they open windows. |
| Zetsu 1.6.6 or 1.6.2, by Dcsyhi | 15, 16 (17 and 18: 1.6.6) | A good alternative. Desktops were tested with 1.6.6. |
| MilkyWay4 0.1.1, by akusio | 15 | Adds the Resize Apps to Fit Windows switch. |

Other versions of these engines run on their own, without the Mac look, and Settings marks them "untested version".

Which one? On an iPad with Stage Manager (or TrollPad) on iPadOS 16.1 to 18, a new install starts with Stage Manager, Apple's own windowing. Anywhere else, start with Aerial. Updating keeps the engine you picked, so if you already use Aerial or Zetsu, nothing changes.

## Compatibility

| iPad | iPadOS | Jailbreak | Engines tested | Status |
|---|---|---|---|---|
| iPad Pro 11" (M1, 2021) | 15.6.1 | Dopamine | Aerial 5.0 and 5.1, Zetsu, MilkyWay4 | Tested by the developer, also with a TV (Aerial) |
| iPad Pro 9.7" | 16.7.7 | palera1n, Dopamine | Aerial 5.0 and 5.1, Zetsu, Stage Manager (with TrollPad) | Tested by the developer |
| iPad Pro 12.9" (2nd generation) | 17.5.1 | Dopamine | Stage Manager (with TrollPad), Aerial 5.1, Zetsu 1.6.6 | Tested by the developer |
| iPad Pro 12.9" (4th generation) | 18.5 | Dopamine | Stage Manager (the iPad's own), Aerial 5.1, Zetsu 1.6.6 | Tested by the developer, also with a TV (Stage Manager) |
| iPad Pro 11" (M2, 2022) | 16.6 | Dopamine | Stage Manager (the iPad's own) | Tested by the developer, also with a TV (Stage Manager) |
| iPad Pro 10.5" | 16.6.1 | rootless | not reported | Reported working by a user |
| iPad Pro 10.5" | 17.7.11 | Dopamine | Stage Manager (enabled through MobileGestalt) | Reported running by a user |
| iPad (5th generation) | 16.7.16 | rootless | not reported | Reported working by a user |
| iPad mini 4 | 15.8.8 | rootless | not reported | Reported running by a user |
| iPad Air 2 | 15.8.8 | Dopamine | not reported | Reported running by a user |
| iPad (6th generation) | 15.7 | rootless | not reported | Reported running by a user |
| iPad (6th generation) | 17.7.11 | palera1n | Stage Manager | Reported running by a user |
| iPad (6th generation) | 17.7.10 | Dopamine | Stage Manager (with TrollPad) | Reported working by a user |
| iPad (7th generation) | 18.2.1 | rootless | not reported | Reported running by a user |
| iPad Pro (M2, 2022) | 16.0 to 16.6 | Dopamine | Stage Manager, Zetsu, Aerial | Reported by users |
| iPad Pro 12.9" (M1, 2021) | 17.0 | rootless | Zetsu 1.6.6 | Reported working by a user |
| iPad Pro 12.9" (M1, 2021) | 16.1.1 | Dopamine | Stage Manager, Zetsu | Reported by a user |
| iPad Air (5th generation) | 16.3.1 | rootless | Stage Manager | Reported by a user |
| Other iPads | 15 to 18 | rootless | | Likely to work, not tested |
| Other iPads | Newer than 18 | | | Off until you turn on Enable Anyway, at your own risk |

- iPadOS 17: tested on 17.5.1 with the Stage Manager engine (Stage Manager through TrollPad), Aerial 5.1 and Zetsu, together with the desktop, Finder, the Wi-Fi menu, the Mac Switcher and the Spotlight extras. The Home Screen options are on the Dock page in Settings there. iPads with Stage Manager of their own on 17 and external displays on 17 haven't been tried yet; reports are welcome.
- iPadOS 18: tested on 18.5 with the Stage Manager engine (an iPad with Stage Manager of its own), Aerial 5.1 and Zetsu, together with the desktop, Finder, the Wi-Fi menu, the Mac Switcher and RAM & CPU. The tweak's rows stand next to the Apple rows they belong to: SSH, Home Bar, Pointer and Keyboard after the card with Wi-Fi and Bluetooth, the others after the General and Accessibility card. The Home Screen options are on the Dock page, as on iPadOS 17. The tweak's search field in the Settings sidebar is for iPadOS 15 to 17. An external display was tried on 18.5 with the Stage Manager engine.

Tried it on another setup? A [compatibility report](https://github.com/BesiktasliSeba/MacStatusBarAndDock/issues/new?template=compatibility.yml) (works or doesn't) helps fill in this table.

## Known limitations

- The tweak's own menus and Settings pages are in English only.
- To use Apple's Stage Manager, pick Stage Manager as the engine. It stays off while another window engine runs, because two window systems would fight over the same apps.
- With the Stage Manager engine, a desktop holds up to 7 windows.
- Some apps, like many games, only run full screen. Except with the Stage Manager engine on iPadOS 18, the Camera app works only full screen (iPadOS pauses it in a window), and Photos opened from the Camera stays full screen.
- An external display gets its own desktop with Aerial on iPadOS 15 and with Stage Manager on iPadOS 16 to 18. On iPadOS 16 to 18 with Aerial or Zetsu, windows stay on the iPad, and an app you open on the display opens there, where iPadOS places it. With Zetsu, the display can have desktop icons and Finder windows too.
- External display on iPadOS 16 to 18: if the pointer does not reach the Dock or the display's edge, or the display shows only one app, close that app. Then open Settings > Display & Brightness > Arrangement, turn Mirror Display on and tap Set, then turn it off and tap Set again. iPadOS does this when an app with its own picture for a display was open while the display still mirrored the iPad.
- The extended display on iPadOS 15 is experimental. Apps that can't be in a window, such as some games, can open on the iPad instead.
- AirPlay and USB-C keep a TV's own display settings and desktops. Over Apple's Lightning Digital AV Adapter, they last until you plug it in again.
- Use the Files app for iCloud Drive, which isn't in Finder yet. You can drag files from Finder into apps, but not back yet.
- Control Center's Now Playing shows one app at a time. On iPadOS 15, Safari's sound can stop another app that plays alone, as on a stock iPad.
- On iPadOS 18, the Control Center size slider doesn't resize the Mac Control Center yet.

## Troubleshooting

| Problem | What to do |
|---|---|
| Apps open full screen | Turn on Window > Open Apps as Windows, or tap the green light. Aerial 5.0 and 5.1 have to be activated in their own settings first. If Window Engine says None, no tested engine is installed. |
| No desktops or Mission Control | Turn on Settings > Windows & Multitasking > Mac Switcher. |
| Stage Manager is greyed out | The footer under Settings > Windows & Multitasking > Window Engine says why: no Stage Manager on this iPad (TrollPad adds it), an iPadOS version that isn't supported yet, or a respring needed to check. |
| A feature turned itself off | Automatic Crash Recovery turned it off after crashes. Settings > Status Bar says what and why. Tap Turn Back On to try again, or use Report a Problem in Settings > Optimize Performance. |
| The round pointer shows, not the Mac pointer | Settings > Pointer says why under Pointer Style, and what to do. Where it helps, Restart Pointer there restarts iPadOS's pointer with no respring. |
| SpringBoard keeps crashing | Your jailbreak's Safe Mode starts by itself after quick crashes. Exit Safe Mode, and at the next start crash recovery turns off what crashed. The Apple menu also has Safe Mode. |
| Black screen after a respring, with Aerial 5.0 or 5.1 | Aerial 5.0 and 5.1 go online while SpringBoard starts, and with a VPN on (or just turned off) it can hang. Restart the iPad and jailbreak again. Next time, don't respring while a VPN is on or was just turned off; MacStatusBar&Dock warns before resprings that go through iOS. |
| The Status Bar and Dock pages are gone | Both MacStatusBar and Mac-Style Dock were turned off. Turn the tweak's two entries back on in Choicy (or iCleaner Pro), then respring. |
| Several window engines, Control Centers or banner tweaks installed | That's fine. Only the one picked in Window Engine, Control Center Style or Banner Style loads. Leave their entries in Choicy alone: MacStatusBar&Dock manages them. |

To uninstall, remove MacStatusBar&Dock in Sileo. It gives the window engines their own settings back, undoes its Choicy or iCleaner Pro changes, and sets an Auto-Lock of 2 hours to 1 hour, the longest iPadOS keeps on its own. Finder's Trash isn't visible in the Files app and stays behind, so empty it in Finder first. Removing the package keeps your sticky notes, and purging it deletes them. Removing it deletes your web apps with their website data, and the web engine.

Going back to an older version: your web apps stay in 1.9.1 to 1.9.4, but the ones you opened in 1.9.5 open again only after you update again, with their sign-ins. Don't open them in 1.9.0, because its older engine can delete what websites stored in them. A version before 1.9.0 deletes your web apps.

## Security on older iPadOS

An iPad that stays on an older iPadOS no longer gets all of Apple's security fixes. Safari web pages are the likeliest way in, because Safari and the browsers from the App Store use the web engine that came with that iPadOS. This is how MacStatusBar&Dock helps:

- **Web apps run on Firefox's engine.** Each one uses Gecko, the engine of the Reynard browser, instead of Safari's. The tweak's updates bring newer engines: 1.9.5.1 has Firefox 162.0.2.
- **Links can open there too.** With Open Links in Reynard in Settings > Web Apps, links that apps open in your browser go to Reynard instead of Safari. It needs Reynard, installed with TrollStore.
- **The engine is checked when it is set up.** Its size, SHA-256 and every file have to match the lists in the package.
- **Nothing is sent anywhere.** No analytics, no automatic crash reports, and it goes online only for Web Apps. The source is public, and so is the checksum of every package.

Web apps and Reynard are not App Store apps and do not run in the App Store's sandbox. What protects them is the current engine.

Two things you can do on any older iPad: keep Reynard up to date, and set AirDrop to Receiving Off while you don't use it. A hole that Apple fixed on 21 December 2026 (iPadOS 27.3.1, 26.7.5, 18.7.13 and 17.7.12) lets somebody who is in your contacts pass as you over AirDrop, and [Contacts Only does not stop it](https://calif.io/research/airdrop). An iPad kept on an earlier version does not have that fix.

MacStatusBar&Dock doesn't repair iPadOS itself, and no tweak replaces Apple's updates.

## Privacy

MacStatusBar&Dock doesn't send analytics or crash reports, and doesn't update itself. It goes online only for Web Apps: with your first web app it downloads the Reynard browser's engine from Reynard's releases on GitHub (or copies it from Reynard 0.26.0 if that is installed), and each web app opens the website you gave it, like a browser. After an update of the tweak that brings a newer engine, it downloads (or copies) the new engine once by itself. Nothing goes online until you add a web app. Report a Problem opens a new GitHub issue in your browser with the report filled in. The report is part of the link, so GitHub receives it when the page opens, and it only becomes an issue if you submit it. About This iPad shows your serial number on screen only. Details, and how to check this in the source: [SECURITY.md](./SECURITY.md).

Window engines are separate tweaks with their own behaviour. For example, Aerial 5.0 and 5.1 go online when SpringBoard starts.

## Report a bug

The easiest way is on the iPad: Settings > Optimize Performance > Report a Problem (on iPadOS 18, Optimize Performance is after the card with General and Accessibility). It opens a new GitHub issue with your iPad model, iPadOS version, window engine, tweak version and the Mac pointer's state filled in, plus a short crash summary when crash recovery acted in the last 7 days, and what caused SpringBoard's crashes in the last 24 hours. You see the whole text first and can change any of it.

You can also [open an issue](https://github.com/BesiktasliSeba/MacStatusBarAndDock/issues/new/choose) from a computer. The form asks for the same details, the steps, and a screenshot or screen recording if you have one.

Please report security problems privately, as described in [SECURITY.md](./SECURITY.md).

## Memory and older iPads

New versions are also tested on an iPad Pro 9.7" with 2 GB of memory. Picture caches have size limits and are emptied when memory runs low, and the Mac Switcher lets go of its desktop pictures then too.

The tweak's parts for apps load only into apps, their extensions and SpringBoard, not into background system services, which saves about 1 MB in each of those services.

On iPads with 2 or 3 GB of memory:

- Work with 2 or 3 windows at a time. Every window is a running app, and iPadOS closes apps in the background when memory runs short, so they reload when you go back.
- Turn off what you don't use, such as Siri Suggestions (Settings > Siri & Search) and Handoff (Settings > General > AirPlay & Handoff).
- Turn off Prewarm Apps in Settings > Windows & Multitasking, so iPadOS doesn't start apps in the background before you open them. It starts off on iPads with 2 GB of memory.
- Keep Tailspin Off in Settings > Windows & Multitasking stops iPadOS from turning on tailspin, a diagnostics trace that holds tens of MB of memory. It's on by default on iPads with 2 GB of memory.

## For theme makers

On iPadOS 15 to 18, SnowBoard and other engines that theme app icons can change the Dock's own items like any app icon. Name the pictures in the theme's IconBundles folder after these identifiers, for example `IconBundles/com.besiktasliseba.macstatusbar.trash-large.png`. Without a picture in the theme, an item keeps its own, shaped like your other icons.

| Item | Identifier |
|---|---|
| Finder | `com.besiktasliseba.finder` (`com.apple.finder` works too) |
| Launchpad | `com.besiktasliseba.macstatusbar.launchpad` (the classic round style looks for `com.besiktasliseba.macstatusbar.launchpad.classic` first) |
| Downloads | `com.besiktasliseba.macstatusbar.downloads` |
| Trash, empty | `com.besiktasliseba.macstatusbar.trash` |
| Trash, full | `com.besiktasliseba.macstatusbar.trash.full` |
| Activity Monitor | `com.besiktasliseba.macstatusbar.activitymonitor` |

## Contributing

Bug reports and pull requests are welcome. Please read [CONTRIBUTING.md](./CONTRIBUTING.md) before your first pull request: contributions are accepted under a short contributor agreement. How the parts fit together, and how to build and test: [docs/development.md](./docs/development.md).

## License

Copyright (C) 2026 besiktasliseba

SPDX-License-Identifier: GPL-3.0-only

MacStatusBar&Dock is free software under the GNU General Public License, version 3 only. See [LICENSE](./LICENSE) for the full text.

## Credits

MacStatusBar&Dock gives a Mac look to windows from these engines. Thanks to their developers:

- **Aerial** by uz.ra
- **MilkyWay4** by akusio
- **Zetsu** by Dcsyhi

[VirtualMac](https://github.com/nfzerox/VirtualMacOniPad) by nfzerox, which runs macOS itself on an iPad, inspired this tweak.

And thanks to these tweaks for setting the bar:

- **Arrow, Finally.** by Andy Ching, for the Mac pointer
- **Lynx 2** by MTAC
- **Single Mute** by 82Flex, for the mute icon

This tweak does not include or modify any of their files.

Thanks to Duy Tran (khanhduytran0) for [TrollPad](https://github.com/khanhduytran0/TrollPad), which brings Stage Manager and other iPad features to iPads that don't have them, so the Stage Manager engine runs there too.

Thanks to wanghuangjie ([KeyPilot](https://github.com/wanghuangjie/KeyPilot)) for the window API design and its first version.

Custom Shortcuts is based on [KeyPilot](https://github.com/wanghuangjie/KeyPilot) by wanghuangjie, used under the MIT License. Its license is in Settings > Status Bar > Acknowledgements.

Finder opens and makes archives with [libarchive](https://github.com/libarchive/libarchive), used under the BSD license. Its license comes with the tweak.

Memory Monitor in Optimize Performance was inspired by [MacMemoryMonitor](https://github.com/ryan-helou/MacMemoryMonitor) by ryan-helou (MIT License). No source code from MacMemoryMonitor is included.

Thanks to [tuq28](https://github.com/tuq28) and [HYWmdev](https://github.com/HYWmdev) for translating into Simplified Chinese ([texts/](./texts/)). The languages come into the tweak in a later version.

Thanks to Poyrik for the time until full in the battery menu ([pull request #25](https://github.com/BesiktasliSeba/MacStatusBarAndDock/pull/25)).

The battery menu estimates the time until full with code derived from [Jikan](https://github.com/waruhachi/Jikan) by waruhachi, used under the GNU General Public License version 3 (GPL-3.0). Both are credited in Settings > Status Bar > Acknowledgements.

Thanks to Minh Ton ([minh-ton](https://github.com/minh-ton)) for [Reynard](https://github.com/minh-ton/reynard-browser), which brings Firefox's Gecko engine to older iPadOS. Web Apps are possible because of it.

Each web app is made from [MacStatusBarAndDock-WebApps](https://github.com/BesiktasliSeba/MacStatusBarAndDock-WebApps), a fork of Reynard made for this tweak, used under the GNU General Public License version 3 (GPL-3.0). Web Apps answer cookie banners with the rules of Mozilla's [cookie-banner-rules-list](https://github.com/mozilla/cookie-banner-rules-list), used under the Mozilla Public License 2.0. Reynard and the cookie rules are credited in Settings > Status Bar > Acknowledgements.

Thanks to Duy Tran (khanhduytran0), whose work inspired the Mac desktop on an external display on iPadOS 15.

Thanks to yyyywaiwai for the [preferenceloader](https://github.com/yyyywaiwai/preferenceloader) fork (LGPL-3.0), which showed how iPadOS 18's Settings list can take tweak rows. It is credited in Settings > Status Bar > Acknowledgements.

Thanks also to nicho1asdev for [BigSurCenter](https://havoc.app/package/bigsurcenter) and to Jax Roth for [Destra](https://jaxroth.com), which inspired the Mac Control Center and the Mac-style notification banners.

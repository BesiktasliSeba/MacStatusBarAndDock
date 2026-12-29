# Settings reference

Every switch MacStatusBar&Dock adds, where to find it, what it does, and how it starts on a new install. An update keeps the values you had. "Respring" means the change takes effect after a respring, and Settings offers one.

On an iPadOS version that hasn't been tested, the top of the Status Bar and Dock pages shows **Enable Anyway** (off), which lets the tweak run at your own risk. After Automatic Crash Recovery has acted, the same place says what it turned off or set back, with **Turn Back On** and **Report a Problem**.

On iPadOS 18, the tweak's rows stand next to the Apple rows they belong to: SSH, Home Bar, Pointer and Keyboard after the card with Wi-Fi and Bluetooth, the others after the card with General and Accessibility. Should Settings' list ever not take them, they are in a MacStatusBar&Dock group at the top of Settings > General instead.

## Settings > Status Bar

| Setting | What it does | New install |
|---|---|---|
| MacStatusBar | Turns off everything except the Dock (respring). | On |
| Status Bar Style | Mac: the Mac menu bar with app menus, audio mixing and Mac windows. Stock: the iPadOS status bar, and your window engine runs on its own (respring). | Mac |
| Show Seconds | Seconds in the menu bar clock. | Off |
| Clock Opens Today View | Tapping the clock drops down your Today View widgets. | On |
| Notifications in Today View | Your notifications in a box above the widgets. | On |
| Show Spotlight Search | A magnifying glass next to the clock that opens Spotlight. | On |
| Tweak Settings Pages | Your tweaks' settings pages and their settings in Spotlight, MacStatusBar&Dock's too, in a section after Apple's results. | Off |
| Actions | Show Desktop, your desktops, Downloads, New Finder Window, Activity Monitor, Lock Screen and Force Quit in Spotlight, when what you type matches. Typing an action's name brings the Actions to the top of the results, right after Apple's Top Hit when there is one. | Off |
| Windows | Your open windows in Spotlight, when what you type matches. | Off |
| Desktop and Downloads | Files in On My iPad > Desktop and Downloads in Spotlight: right away on iPadOS 15, once iPadOS indexes them on 16. Needs Files allowed in Settings > Siri & Search. | Off |
| Menu Bar Size | Small is the standard size. Medium and Large make the menu bar taller, with larger text, icons and menus that are easier to tap with a finger. Window title bars keep their size (respring). | Small |
| About This iPad Style | Modern: the vertical card from macOS Ventura and later. Classic: the horizontal five-tab window (Overview, Displays, Storage, Memory and Support) from macOS Monterey and earlier. | Modern |
| Automatically Hide and Show the Status Bar | Hides the menu bar until the pointer reaches the top edge. | Off |
| Show Apps' Own Menus | With an app in front, the menu bar also shows the app's own menus, like File, View and History, as on a Mac. A command you choose runs in the app, as its keyboard shortcut would. When they don't all fit, only the menus that fit beside the tweak's own are shown. | On (the update to 1.8.6 turns it on once, also where it was off) |
| Banner Style | Mac: notification banners come in at the top right, like on a Mac, with the notification's own actions in Options and a reply typed right in the banner. iPadOS: Apple's own banners. Destra: Destra's banners, while Destra is installed (a switch to or from it takes a respring). Only the chosen style loads. | Mac, or iPadOS if you had turned off Mac-Style Banners |
| Go Menu > Apps | Choose and order the apps in the Go menu. | |
| Background | Automatic: a color behind the menu bar, unless ColorBar15 already colors it. Also Always On or Off. | Automatic |
| Color and opacity | The background color. A light color turns the menu bar's text and icons dark, as on a Mac, unless its opacity is too low to make the bar light. A dark color is used while the text is light, and a light background goes behind dark text. | 70% |
| Control Center Style | Which Control Center opens. Mac: a Control Center like the Mac's, with Airplane Mode, Wi-Fi and Bluetooth (with pages for networks and devices), Display and Sound sliders (Sound's page has a volume for each app) and Now Playing above your other controls. On iPadOS 18, + and the power button sit at its top, Display's page has Dark Mode, Night Shift and True Tone, and Mac has its own list of controls, made once from yours, so iPadOS's own list isn't changed. Mac needs Status Bar Style Mac, and with it the menu bar's Control Center icon shows also while Battery Menu is off. iPadOS: Apple's own. BigSurCenter: while it's installed, with a GET button on iPadOS 15 and 16 while it isn't. Only the chosen one loads, and a switch to or from BigSurCenter takes a respring. | BigSurCenter if it's installed, else iPadOS |
| Hide Grabber (with Control Center Style iPadOS) | Hides the short line at the top right of Control Center. | On |
| Control Center size (with Mac or BigSurCenter) | How large Control Center opens. With Mac on iPadOS 18 it doesn't resize it yet. Not shown with Status Bar Style Stock. | 100% with Mac, 82% with BigSurCenter |
| Keyboard Button in Status Bar | With a hardware keyboard, the floating keyboard and dictation buttons at the bottom of the screen move into the menu bar, next to its icons, and a tap opens their menu there. On iPadOS 16 to 18, they stay at the bottom in Split View and in a Slide Over window. | On |
| Show Mute Icon | A mute icon in the menu bar while the iPad is muted. | On |
| Wi-Fi Menu | The Wi-Fi icon opens a Wi-Fi menu. | On |
| Battery Menu | The battery in the menu bar opens a battery menu, as on a Mac, with its level and power source, a Low Power Mode switch, Charge Limit and what it's doing (such as Charging On Hold at 80%), Sleep Guard and Battery Settings, which opens Battery Health. While the iPad charges, the top of the menu shows about how long until it's full, or until your Charge Limit, such as "1 hour 20 minutes until 100%". It learns how long each percent takes on your iPad, so it gets more accurate after a few charges (contributed by Poyrik, based on [Jikan](https://github.com/waruhachi/Jikan) by waruhachi, GPL-3.0). When the iPad is plugged in but not charging, the menu says why, such as a hold by iPadOS, a power adapter too weak for what the iPad is using, a battery too warm or too cold, or a full battery. A Control Center icon next to the clock opens Control Center, and the swipe down from the top right still does. Off: a click on the battery opens Control Center, and there's no icon. With Control Center Style Mac, the icon stays, and a click on the battery opens nothing. The icon lights up while Control Center is open, and a second tap closes it. | On, also after an update |
| Battery Percentage in Icon | The battery level as a number inside the menu bar's battery icon. It replaces the number beside the icon, whatever Battery Percentage in Settings > Battery is set to. Not shown with Status Bar Style Stock. | Off |
| AirPods Menu | A click or tap on the AirPods icon in the menu bar opens an AirPods menu, as on a Mac: the battery of each AirPod and the case, Noise Control while they play your audio, Disconnect and Bluetooth Settings. iPadOS keeps showing its own icon. On iPadOS 15 and 16, where iPadOS shows no icon for connected AirPods, the menu bar shows a headphones icon of its own that opens the menu. Not shown with Status Bar Style Stock. | On, also after an update |
| Live Activities in Menu Bar | What's playing and your calls show as small pills next to the status icons, like on a Mac, and on iPadOS 15.6.1, 16.7.7, 17.5.1 and 18.5 Clock timers too. A tap on one opens a card to control it, and the card's title opens the app. One that has ended stays greyed out for a few minutes, then goes. Not shown with Status Bar Style Stock. | On, also after an update |
| Activities | Turns Now Playing and Calls off one by one, and Timers on iPadOS 15.6.1, 16.7.7, 17.5.1 and 18.5, where timers show. | All on |
| Acknowledgements | The work this tweak builds on or was inspired by, with each license: KeyPilot by wanghuangjie (Custom Shortcuts), MacMemoryMonitor by ryan-helou (Memory Monitor), Jikan by waruhachi (the time until full in the battery menu), Poyrik, who contributed that time, PreferenceLoader for iOS 27 by yyyywaiwai (the rows in the Settings sidebar on iPadOS 18), Reynard by Minh Ton (Web Apps, with the source of the fork each web app is made from) and Mozilla's cookie-banner-rules-list (Web Apps' cookie banners). | |

## Settings > Lock Screen

Its own row in the Settings sidebar, right above Home Screen (on iPadOS 18, after the card with General and Accessibility). With Mac Lock Screen on, the Lock Screen looks like a Mac's. Each part can go back to iPadOS's own, and your notifications stay where iPadOS puts them unless you turn on Group Notifications by App. If another tweak already changes a part of the Lock Screen, such as its clock, Mac Lock Screen leaves that part to the other tweak.

| Setting | What it does | New install |
|---|---|---|
| Mac Lock Screen | Turns the Mac Lock Screen on. While it's off, the other rows are greyed out, except Hide Status Bar on Lock Screen and Skip Lock Screen After Respring under Options. | Off |
| Clock Style | Mac: the date above a large time, like on a Mac. iPadOS: iPadOS's own clock, on iPadOS 17 and 18 the one you set for your Lock Screen. None: no clock. | Mac |
| Background | Wallpaper: your Lock Screen wallpaper as iPadOS shows it. Blurred Wallpaper: your wallpaper blurred, as on a Mac (on iPadOS 17 and 18, for photo wallpapers; hides the depth effect while shown). Desktop Picture, while one is set in Settings > Desktop: that picture, blurred. | Blurred Wallpaper on iPadOS 15 and 16, Wallpaper on 17 and 18 |
| Mac-Style Cards | Notifications on the Lock Screen get the Mac's card look, in iPadOS's own places. | On |
| Group Notifications by App | Your notifications show as a row of app icons, each with its count, on the Lock Screen and in Notification Center. Tap an icon to see that app's notifications and tap it again to hide them. A hold or a two-finger click on an icon offers to clear that app's notifications or all of them. | Off |
| Wi-Fi and Battery | Wi-Fi and battery icons at the top right, as on a Mac, in place of the Lock Screen's own status icons. | On |
| Picture and Name | Your picture and name at the bottom, like a Mac's login, with iPadOS's unlock hint under them when the Lock Screen shows one. They show to anyone who wakes the iPad. | On |
| Picture | Your initials in a circle, or a photo you pick with Choose from Photos. Picking Initials again deletes the copy of the photo. | Initials |
| Name | The name under the picture. Left empty, it comes from the iPad's name. | The iPad's name |
| Show Message When Locked | Shows up to two lines of text at the bottom of the Lock Screen to anyone who wakes the iPad. System prompts always take priority. | Off |
| Message | The text shown when Show Message When Locked is on. | Empty |
| Hide Status Bar on Lock Screen | No status bar on the Lock Screen, and no Control Center line at its top right. | Off |
| Skip Lock Screen After Respring | Goes straight to the Home Screen after a respring. Works only without a passcode. | Off |

## Settings > Desktop

The desktop's settings and Finder's, on their own page between Status Bar and Windows & Multitasking. The desktop is Finder's: while Finder is off, the desktop icons' rows are greyed out.

| Setting | What it does | New install |
|---|---|---|
| Finder | Off removes Finder completely, with its Dock icon and the desktop. | On |
| Keep Folders on Top | In Finder windows sorted by name, folders come before files, as on a Mac. | Off |
| Desktop Picture | A picture behind the first page of the Home Screen, where the desktop is. The other pages keep your iPadOS wallpaper, and so does the Lock Screen. On iPadOS 18, and on iPadOS 15 with Extended Display, an external display shows it too. Pick None, a picture from Photos, one from Mac Wallpapers (the pictures in On My iPad > MacStatusBar&Dock > Wallpapers; add your Mac's wallpapers there with the Files app, AirDrop or Add from Files) or one of iPadOS's own still wallpapers. Your iPadOS wallpaper itself isn't changed. | None |
| Fix View to First Page | Keeps the Home Screen on its first page so sideways swipes stay on the desktop, while Today View, Edit Home Screen, downward Spotlight search, the Dock and the App Library icon in the Dock keep working. It's at the top of the desktop's View menu in the menu bar on the Home Screen (with Clean Up, Icon Size and switches for desktop icons, icon names and sticky notes while Finder is on). This page shows it only while there's no such menu: with Finder off. Not shown with Status Bar Style Stock. | Off |
| Show Desktop Icons | Files and folders from On My iPad > Desktop on the first Home Screen page. They are separate from your app icons, which stay as they are. | On |
| Hide Desktop Icon Names | Hides the names under every desktop icon. VoiceOver still reads them. An icon's own menu has Hide Name for just that icon. Greyed out while Show Desktop Icons is off. | Off |
| Show Sticky Notes | Sticky notes on your Home Screen pages, under your icons and windows. Hold the desktop and choose New Sticky Note to add one, tap a note to type in it, drag its top bar to move it, drag its bottom corners to resize it, and hold it for its color, Rename, Move to Page or Move to Trash. Its top bar shows its name, its first line until you rename it, and a double tap or double click on the bar renames it. Drag a note to the side of the screen and hold it there to take it to the page on that side. A hidden page's notes hide with it, and a deleted page's go to the first page. Up to 30 notes. Off hides them and deletes none. Greyed out while Show Desktop Icons is off. | On |
| Drop into Nested Folders | Hold a dragged item over a folder on the desktop or the Downloads stack in the Dock to open a menu of the folders inside, then drop it into any of them. | On |
| iPad | Shows an iPad drive icon on the desktop that opens On My iPad in Finder. Greyed out while Show Desktop Icons is off. | On |
| Disk Icon Style | Modern (macOS Tahoe) or Classic (macOS Sequoia and earlier): the look of the iPad's disk icon and of connected drives, on the desktop and in Finder. In both, USB drives and SD cards look like a Mac's external disks and removable media. | Modern (macOS Tahoe) |
| External Disks | Shows connected USB drives and SD cards on the desktop, with Eject in their menu and by dragging them to the Trash (iPadOS 16 to 18). Greyed out while Show Desktop Icons is off. | On |
| Icon Size | The size of the desktop icons, from 40 to 96 points. The icons change as you drag the slider, their names and spacing follow, and every icon keeps its place. Home Screen app icons stay as they are. | The Home Screen's icon size |
| App Icon Corner Radius | How round the corners of the app icons on the desktop are, from square to a circle. The icons change as you drag the slider. Folders, files and Home Screen icons keep their look. Until you move it, desktop app icons have the same shape as your Home Screen icons, icon theme included. | The Home Screen icons' shape |
| Match Home Screen Icons | Gives desktop app icons your Home Screen icons' shape again, and they follow it from then on. | |

## Settings > Displays

The settings of a TV or monitor connected to the iPad by HDMI, USB-C or AirPlay. The row stands in Settings' list right under Web Apps while a display is connected. A picture at the top shows your iPad (Built-in Display) and the display (Extended Display, or Mirroring the iPad). Tap one to see its settings.

| Setting | What it does | New install |
|---|---|---|
| Display & Brightness, or Arrangement and Mirroring | Opens iPadOS's own page. With the iPad tapped: its brightness, appearance and text size. With a display tapped, on iPadOS 16 to 18: where the display stands, and mirroring. | |
| Remembered Displays | Each display you've connected, up to 8, with its size and resolution. The settings stay with each display and come back when you connect it. Tap one that isn't connected to see when it was last connected. Forget This Display there deletes its settings, and Same Display as, shown when two entries look like the same display, makes them one. | |
| Name | A name of your own for the display, in Settings and in the menu bar's Display menu. Leave it empty for the display's own name. | The display's own name |
| Display Settings | iPadOS 16 to 18. Lets each external display have settings of its own (below). Off: every display uses your iPad's settings. | On |
| More Space | iPadOS 16 to 18, below Display Settings while a display offers more than one size. Off: Resolution isn't offered for any display. | On |

On iPadOS 15, tap the display for these. They were tested with the Aerial window engine, and are greyed out with an engine that doesn't support them.

| Setting | What it does | New install |
|---|---|---|
| Use As | Experimental. With no display connected, this row is called When a Display Is Connected. Extended Display: a connected TV or monitor becomes a second screen with a Mac desktop of its own: menu bar, Dock, Mac Switcher and app windows. That desktop also has desktop icons, sticky notes and a View menu. Finder, TextEdit, Activity Monitor and Quick Look windows open there too. You can drag files between that desktop and Finder windows. When you unplug the display, its windows open on the iPad. You need a mouse or trackpad for it, and a hardware keyboard to type there. On a display that can show HDR, the desktop uses the display's ordinary picture mode, so colours look right. The size and refresh rate stay the same. HDR films in full screen play there as ordinary pictures. Mirror the iPad: the display shows the iPad's screen. | Mirror the iPad |
| The display's place in the picture | With Extended Display: drag the display to the side of the iPad where it stands. The pointer goes to the display over that edge of the iPad, without waiting, and comes back the same way. If it doesn't go over there, hold it against the iPad's top edge for a moment. That works whichever side is chosen. | Above the iPad |
| Resolution | With Extended Display: how much fits on the display. More Space fits more, with smaller text. Shown for a display with more than one size. At 1280 points, web apps are drawn too large for now. | 2560 points wide on a 4K TV, 1920 on a 1080p one |
| Advanced | With Extended Display: Sharpest (Full Resolution) uses every pixel of the display. 1080p (Smoother Video) can make video smoother. The iPad asks if you want to keep the new resolution. | Sharpest (Full Resolution) |
| Full-Screen Apps Fill the Display | With Extended Display: apps that can't be windows, such as games, fill the whole display. Some of them open on the iPad for now. | On |

On iPadOS 16 to 18, tap the display for its settings while it's a desktop of its own. Each starts as your iPad's setting and follows it until you change it for that display. Swipe a changed row to the left for Use the iPad's Setting, and Use iPad Settings puts every row back. Each row shows only where it applies. Display Settings in the menu bar's Display menu has the same settings, without Rotation.

| Setting | What it does | New display |
|---|---|---|
| Resolution | The sizes iPadOS offers for this display, where there is more than one. More Space fits more on the screen, with smaller text. | iPadOS's choice |
| Rotation | Turns the display's picture by 90°, 180° or 270°, for example for a monitor that stands upright. The iPad asks Keep this rotation? and turns it back after 15 seconds without an answer. Each display keeps its own. Tried on iPadOS 16. | Standard |
| Menu Bar: Size | Small, Medium or Large for that display's menu bar. A change applies the next time the display connects. | The iPad's |
| Menu Bar: Automatically Hide and Show | That display's menu bar hides until the pointer reaches its top edge. | The iPad's |
| Dock: Size, Magnification and Magnification Size | The size of that display's Dock icons and how they magnify. | The iPad's |
| Dock: Automatically Hide and Show | That display's Dock hides until the pointer reaches its edge. With the Stage Manager engine. | The iPad's |
| Dock: Show Trash | The Trash at the end of that display's Dock. While Finder is on. | On, also when it's off on the iPad |
| Window Size and New Windows Fill the Display | How new windows open on that display. With the Stage Manager engine. | The iPad's |
| Desktop Icons and Finder Windows | Shows desktop icons, sticky notes, drives, and Finder, TextEdit and Activity Monitor windows on this display. Works with the Stage Manager and Zetsu engines, while Finder is on. The icons and notes also need Show Desktop Icons on the iPad. You need a mouse or trackpad there, and a keyboard to type. | Off |

## Settings > Windows & Multitasking

The window settings, on their own page between Desktop and Dock. After Enable Windowing and Window Engine they come in groups: Windows, the Mac Switcher, Window Behavior, Traffic Lights, Multitasking and Advanced. On iPadOS 15 and 16 the page also shows Apple's Picture in Picture and Gestures settings, which leave General while they are here. On iPadOS 17 and 18, Multitasking & Gestures at the end of the page opens Apple's own page, which leaves Settings' main list while it is here.

| Setting | What it does | New install |
|---|---|---|
| Enable Windowing | Off: no window engine loads and every app opens full screen (respring). | On |
| Window Engine | Which engine runs your windows. Only that one loads (respring). Apple's Stage Manager is listed under Native (not on iPadOS 15), Aerial, Zetsu and MilkyWay4 under Third-Party. With Stage Manager, MacStatusBar&Dock asks before it turns Stage Manager on, and if you say Not Now (or turn it off later), Turn On Stage Manager appears here. With another engine, Stage Manager stays off while it runs and comes back on as you had it when you turn off windowing. | Stage Manager where it runs (iPadOS 16.1 to 18), else Aerial |
| Window Size | The size a new window opens at, with every engine: Small, Default or Large. A window that opens where it last was keeps its size. The Window menu's Small and Large are the same sizes. | Default |
| App Window Sizes | Opens the page of apps that open at a size of their own instead of Window Size's (below). The row shows how many apps have one. Hidden while no window engine runs. | No apps |
| Double-Tap a Title Bar to | What a double tap on a window's title bar does, as on a Mac, with every engine. Fill: the window fills the desktop. Zoom: the window becomes as large as it fits while keeping its shape, centred. After Fill or Zoom, a second double tap gives it its size from before. Minimize: the window goes into its app's icon in the Dock. With no window engine, it sets Finder and TextEdit windows. | Not Set (until you pick one, Finder and TextEdit windows zoom and app windows do nothing) |
| Windows Behind Full-Screen Apps | A full-screen app comes in front of your windows, and Window > Bring All to Front brings them back. Off: windows stay in front. With Aerial, Zetsu and MilkyWay4: hidden with the Stage Manager engine and while no window engine runs. | On |
| Resize Handles | Opens the Resize Handles page (below): Handle Style, Show Resize Handles and Tint Resize Handles. Hidden while no window engine runs. | |
| Mac Switcher | Desktops and Mission Control in place of the App Switcher. Turning it off keeps your desktops for when you turn it on again. | Off |
| Go to the App's Desktop | With the Mac Switcher on, opening an app whose window is on another desktop takes you to that desktop. Off: the window comes to the desktop you're on. | Off |
| Swipe Up to Quit | With the Mac Switcher on, flicking a window up quits its app, as in the App Switcher, and so does swiping it up with two fingers on a trackpad. Dragging a window onto a desktop still moves it there, and a hold before you move or a slow drag doesn't quit. The tweak's own windows, such as Finder's, aren't quit this way. Greyed out while the Mac Switcher is off. | On |
| Recent Apps with Left-Edge Swipe | Swiping in from the left edge shows Stage Manager's recent apps, and a tap on one opens it. With the Dock at Left, that swipe stays the Dock's. Stage Manager engine on iPadOS 16 to 18: hidden with Aerial, Zetsu and MilkyWay4 and while no window engine runs. | Off |
| Recent Windows Strip | Minimized windows wait at the side of the desktop as small pictures, as with Stage Manager on a Mac. Tap or click one to swap it with the window in front, or drag it out to where you want it; drag a window to the strip to put it there. The Home Screen keeps room for it while it holds a window. When a window covers the strip, it steps aside: move the pointer to the edge or choose Window > Show Recent Windows to bring it back. With the Dock at Left, it sits at the right. Aerial, Zetsu and MilkyWay4 on iPadOS 15: hidden with the Stage Manager engine, on iPadOS 16 to 18 and while no window engine runs. | Off |
| New Windows Open at Fill | New windows fill the desktop, with every engine, and Fit to Window doesn't tile them. A window that opens where it last was keeps its place. Hidden while no window engine runs. | Off |
| Snap Windows to Edges | A window you move or resize lines up with the screen's edges, the menu bar, the Dock and the windows next to it when you let go of it near them, with every window engine and on an external display. Off: a window you move stays where you let go, but a Dock on the left or right still keeps windows out of its place, and with the Stage Manager engine on iPadOS 17 and 18, iPadOS itself still lines up a side you resize. Hidden while no window engine runs. | On |
| Drag Windows to Screen Edges to Tile | Drag a window by its title bar to the left or right edge for half of the desktop, or to a corner for a quarter, with every window engine and on an external display. Drag it out again and it gets its old size back. An app that has only one size with Stage Manager is not tiled. Hidden while no window engine runs. | Off |
| Drag Windows to Menu Bar to Fill Screen | Drag a window by its title bar into the menu bar to fill the desktop. Works only with Drag Windows to Screen Edges to Tile on. Hidden while no window engine runs. | On |
| Keep Covered Windows in Front | When a window comes forward, a smaller window it would cover completely stays in front of it, so it isn't lost behind the bigger one. Aerial, Zetsu and MilkyWay4 only: hidden with the Stage Manager engine and while no window engine runs. | Off |
| Drag a Corner into a Window | Drag a full-screen app's bottom corner inward to turn it into a window. While on, swipes that start in those corners do this instead of Screenshot, Quick Note or going Home. Aerial, Zetsu and MilkyWay4 only: hidden with the Stage Manager engine and while no window engine runs. | Off |
| Home Minimizes Windows | Swiping up from the bottom or pressing the Home button minimizes the windows of the desktop you're on, so the Home Screen shows. Opening an app brings its window back. Keyboard shortcuts for Home, such as Command-H, leave the windows as they are. Off: the windows stay when you go Home. While a trackpad or mouse is connected and Adapt to Trackpad & Mouse keeps the windows in place, the switch shows off and greyed out, and your own choice is kept. | On, also after an update |
| Adapt to Trackpad & Mouse | While a trackpad or mouse is connected, such as the Magic Keyboard for iPad, going Home leaves the windows where they are, as on a Mac. Without one, Home minimizes them. A keyboard alone doesn't count. | On, also after an update |
| Resize Apps to Fit Windows (MilkyWay4 only) | Apps lay themselves out for the window. Off: the full-screen layout, scaled down. | On |
| Esc Ends Typing in Windows | Esc puts away the text cursor in a window, like clicking the desktop. Terminal apps keep their Esc. Not shown with Status Bar Style Stock. | On |
| Turn Off Traffic Lights | Hides the window buttons in the menu bar for full-screen apps. | Off |
| Magnify Traffic Lights | Touching a window's red, yellow and green buttons with a finger grows them into a small pill with their symbols, the one under your finger the biggest. Slide to another, lift to use it, or lift away to cancel. A drag that starts on the buttons opens them instead of moving the window. What a quick tap does depends on Tap to Enlarge. With every window engine, on Finder and TextEdit windows and on the menu bar's buttons for a full-screen app. With a trackpad or mouse, the button under the pointer grows a little, less than under a finger, the symbols show as on a Mac, and a click is a plain click. The button stays grown while the pointer rests on it, until the pointer fades. | On |
| Tap to Enlarge | Tapping a window's red, yellow and green buttons with a finger makes them big, and they stay big. The next tap on a big button uses it. A tap anywhere else, or 5 seconds without a touch, makes them small again. When this is off, a tap uses the button at once. A mouse, trackpad or Apple Pencil always uses the button at once. It works only while Magnify Traffic Lights is on. | On |
| Hide Multitasking Dots | Hides the three dots at the top of apps while windowing runs. | On |
| Mix Audio Between Apps | Apps can play at the same time, each with its own volume in the Audio menu. Calls, alarms and Siri still interrupt as always. Not shown with Status Bar Style Stock. | On |
| Prewarm Apps | iPadOS starts some apps in the background before you open them, so they open faster. Off: no app is started before you open it, which keeps that memory free on an iPad with little RAM. Shown only where the tweak can control prewarming on that iPad. | On, Off on iPads with 2 GB of memory |
| Keep Tailspin Off | iPadOS turns on tailspin, a performance trace for Apple's diagnostics, for a few days at a time. It holds tens of MB of memory and samples the whole system many times a second. On: iPadOS doesn't turn it on. Shown only where the tweak can control it on that iPad. | Off, On on iPads with 2 GB of memory |
| More in Optimize Performance | Opens Optimize Performance (below), also in the Settings sidebar right under Accessibility. | |

### App Window Sizes

The page under Window Size in Settings > Windows & Multitasking. An app you add here opens its windows at a size of its own, with every window engine, on the iPad and on an external display, fitted to each. Its size wins over Window Size and New Windows Open at Fill. It applies when a window opens, so you can still resize the window, and a window that opens where it last was keeps its place and size. A change applies to the app's next window at once, and a window already open stays as it is.

| Setting | What it does | New install |
|---|---|---|
| An app's row | One for each app with a size of its own, with its icon and its size. An app that's no longer installed shows Not Installed, and its page can still remove it. | |
| Add App | The apps on your Home Screen, with a search field. Pick one and its page opens. Nothing is saved until you pick a size there. Up to 200 apps. | |
| Opens At, on an app's page | Small, Medium, Large, Fill or iPhone. Small and Large are Window Size's, and Medium is the size between them, in the middle of the desktop. Fill: the window fills the desktop. iPhone: a tall window the shape of an iPhone, where most apps show their iPhone layout, made smaller to fit if the screen is too small. | Nothing picked |
| Remove App, on an app's page | Takes the app off the list, so its windows open at Window Size again. | |

With Fit to Window on, these apps are tiled like other windows, except apps set to Fill: those open over the tiles without asking where they go, and the tiles stay as they are. If you set an app to Fill while its window is full screen, the window comes back at that size over the tiles, and the other windows fill its tile. With Open Apps as Windows off, the app still opens full screen and takes its size when you make it a window.

### Resize Handles

The page under Windows Behind Full-Screen Apps in Settings > Windows & Multitasking. Every change applies at once.

| Setting | What it does | New install |
|---|---|---|
| Handle Style (Stage Manager engine only) | Mac handles, or Stage Manager's own. | Mac |
| Show Resize Handles | Always: the handles show on every window. Front Window Only: only on the window in front on that desktop. Never: on no window. Windows can still be resized from their corners by finger or pointer when the handles are hidden. | Always |
| Tint Resize Handles | Resize handles take a soft version of each app's color. | Off |

## Settings > Dock

| Setting | What it does | New install |
|---|---|---|
| Mac-Style Dock | Turns off the Dock features (respring). | On |
| Position on Screen | Where the Dock sits: Bottom, Left or Right. Left and Right apply in landscape, and in portrait the Dock stays at the bottom. At a side, the Dock uses the full height below the menu bar (expanding when the menu bar auto-hides), windows on every engine, Home Screen icons, the clock's Today drop-down and Mac-style banners keep clear of it, and over a full-screen app the pointer at that edge brings it out. A change applies at once. | Bottom |
| Dock Style | Default: the Dock as before. Glass Shelf: the glass Dock of Mac OS X 10.5 to 10.9, with the icons' reflections and glowing lights under open apps, and a dark panel at the sides as it was then. Frosted: the flat Dock of 10.10 to 10.15. | Default |
| Dock Background: Background and Color | Automatic: the Dock as before. Color: your color and opacity on the Dock, from see-through to solid, over its glass or in place of Frosted's tint. It starts as your Status Bar Background color. The dots under open apps and the dividers turn dark or light to stay readable. Glass Shelf keeps its own glass. | Automatic |
| Magnify Icons | Icons grow under the pointer, with a trackpad or mouse. They grow in a smooth wave and their neighbours make room. The slider sets how much, from 1x to 2.5x. | Off for new installs (an update keeps yours), 1.22x |
| Icon Size | The size of the Dock icons, from 0.5x to 1.2x. The Dock stops growing once it fills the screen. | 0.85x |
| Larger Dock in Portrait | A bigger Dock in portrait. | On |
| Gap to Screen Edge | Space between the Dock and the screen's edge, from 0 to 24 pt. | 6 pt |
| Automatically Hide and Show the Dock | The Dock hides until you swipe up from the bottom of the screen or move the pointer to the edge where it sits, like on a Mac, with every window engine. Windows can use the room it leaves, and it shows while you edit the Home Screen. With the Stage Manager engine it takes the place of Stage Manager's own Dock option, which follows it. | Off, also after an update |
| Animate Opening Applications | An app's icon bounces in the Dock while the app opens, like on a Mac. An app that's already open comes forward without a bounce. Nothing bounces while Reduce Motion is on. | On, also after an update |
| Number of Recent Apps | Up to 10 recent apps after your own (respring). A suggested or Handoff app can appear too. None also turns off Apple's Show Suggested and Recent Apps in Dock. | 3 |
| Show Indicators for Open Apps | A dot under apps that are open, also while their windows are on another desktop or minimized. An app iPadOS starts in the background by itself gets no dot until you open it. | On |
| Show App Library in Dock | Apple's own switch, moved here while the Dock features are on. A change applies at once, except on iPadOS 15, where it takes effect after a respring. | Apple's setting |
| Launchpad Icon | A Launchpad icon that opens the App Library. | On |
| Style | The Launchpad icon: Classic (Rocket) or Grid. | Classic |
| Next to Finder | Launchpad sits next to Finder at the start of the Dock. Off: at the end. | On |
| Escape Closes App Library | Esc closes the App Library, also on an external display. | On |
| Show Finder in Dock | Finder as the first Dock icon. Not shown while Finder is off. | On |
| Show Downloads in Dock | The Downloads stack at the end of the Dock, your newest download at the bottom. While Finder is on, a hold or a two-finger click on an item opens its menu: Open, Open With, Quick Look, Show in Enclosing Folder, Get Info, Rename, Share and Move to Trash. While something downloads, its progress shows on the stack's icon and in the stack, where an x cancels downloads from Safari and Finder copies into Downloads. | On |
| Stack Style | Tweak (List and Search): a list of your downloads with search, a button for each place they come from, and download progress. Mac (Fan and Grid): the Downloads stack of a Mac, a fan or a grid of your downloads, with the newest ones piled on its Dock icon. Both show the same items with the same menus. | Tweak (List and Search) |
| Save Downloads To | Chooses where downloads are saved from Safari, Reynard and web apps made with Web Apps. The choices are Downloads, Desktop or Ask for Each Download. Ask for Each Download shows a save window like a Mac's for every download. There you can change the name and pick a folder. If the file can't be saved in the chosen place, it stays in Downloads and a message says so. | Downloads |
| Downloads From: Safari and Other Apps | Which apps' downloads the stack shows: Safari, plus other apps you pick. With Safari on, the stack also lists the files in On My iPad > Downloads. | Safari |
| Show Trash in Dock | A Trash at the end of the Dock, after Downloads, while Finder is on. It looks full when Finder's Trash has items, a tap opens it in Finder, and a long press or a right click offers Open and Empty Trash, which asks first. Drop files on it to move them to the Trash, a Dock app to take it out of the Dock, or a drive from Finder's sidebar to eject it (iPadOS 16 to 18). An external display's Dock shows the Trash also while this is off, unless you switch it off in that display's settings. | On (an update keeps what you had) |

## Settings > Home Screen & Multitasking

On iPadOS 15 this page is called Home Screen (Home Screen & Dock while the Dock features are off). MacStatusBar&Dock adds two groups to it, Home Screen and App Menus (on iPadOS 17 and 18 both are on the Dock page, where App Menus stays while the Dock features are off). App Menus is there while MacStatusBar is on:

| Setting | What it does | New install |
|---|---|---|
| Swipe Up Does Not Open App Library | Stops a swipe up on the Home Screen from opening the App Library. | On |
| Swipe Down Opens App Library | A swipe down on the Home Screen opens the App Library while the menu bar shows its Spotlight button, and Spotlight otherwise. | On |
| Swipe Past Last Page Opens App Library | Swiping past the last Home Screen page opens the App Library, as in iPadOS. Off: the pages end at the last one, and the Dock's Launchpad icon still opens the App Library. | Off, also after an update |
| Show Page Dots | The page dots below the Home Screen icons (respring). | On |
| Show App Names | Names under Home Screen icons. Folders keep theirs either way (respring). | On |
| Haptic Touch Menus | Mac: slimmer long-press menus that turn compact with a trackpad or mouse. Stock: Apple's menus. | Mac |
| Force Quit in App Menus | Force Quit in app icon menus. | On |
| App Size in App Menus | The app's size at the top of its icon menu. | On |
| Folder Apps in Folder Menus | A folder's long-press menu lists its apps. | On |
| Add App to Folder in App Menus | Add App to Folder in the menus of apps on the Home Screen, in folders and in the App Library: the app moves into the Home Screen folder you pick, or into a new one made where the app was. A full folder is greyed out. Not on the Dock's icons. While the AddToFolder tweak is installed, its item is used instead. | On |

## Rows in the Settings sidebar

These show up only when they apply. While the Pointer and Keyboard rows are there, Apple's own copies of those settings move into them, so each setting has one place. On iPadOS 18, SSH, Home Bar, Pointer and Keyboard are after the card with Wi-Fi and Bluetooth, the others after the card with General and Accessibility.

| Row | What it does | New install |
|---|---|---|
| Optimize Performance | Live memory pressure, top memory apps, recent low-memory reloads, the Crash Reporter, Report a Problem, optional menu bar memory readout, reversible performance switches and Advanced Diagnostics (below). Sits right under Accessibility. | |
| Web Apps | Your web apps, Add Web App and the web engine (below). Sits right under Optimize Performance. | |
| SSH (when OpenSSH is installed) | Starts or stops OpenSSH. Your choice survives restarts, and installing the tweak never changes it. The SSH control in Control Center does the same. | As it was |
| Home Bar (iPads with a home bar) | Shows the home indicator line at the bottom edge. The swipe works either way. With it on, there is also a home bar under the Dock on the Home Screen and beside windows. Clicking it goes Home. If Gap to Screen Edge is set low, the Dock moves up a little to make room. | Off (hidden) |
| Pointer (with a trackpad or mouse) | The pointer page below, followed by Apple's Pointer Control and Trackpad & Mouse settings. | |
| Keyboard (with a hardware keyboard) | The keyboard page below, followed by Apple's Hardware Keyboard settings. | |

On iPadOS 15 to 17, Notifications and Sounds share one row, Notifications & Sounds, and Focus and Screen Time another, Focus & Screen Time. Each opens a page with Apple's two pages on it. Links and search results that lead to one of Apple's four pages open it there.

### Optimize Performance

Sits in the Settings sidebar right under Accessibility (on iPadOS 18, after the card with General and Accessibility), and opens from Settings > Windows & Multitasking too. Opening the page changes nothing on its own.

| Setting | What it does | New install |
|---|---|---|
| Memory Pressure and Open Activity Monitor | Live available and used memory with the current pressure level, and a shortcut to Activity Monitor. The page updates itself every 2 seconds while it is open. | |
| Activity Monitor > Show in App Library | Activity Monitor as an app in the App Library, in its Utilities category and its search. A tap opens the Activity Monitor window, and Add to Dock in its menu puts it in the Dock. Off also takes it out of the Dock, and on puts it back. Not shown with Status Bar Style Stock or while MacStatusBar is off. | On |
| Top Memory Apps | The running apps using the most memory (including their WebKit and extension processes), up to date while the page is open, with Relaunch to close and reopen an app cleanly. | |
| Why Did an App Reload? and Clear Reload History | Lists apps iPadOS closed for low memory in the last 24 hours, leaving out normal idle exits and apps you quit yourself. | |
| Crash Reporter | Shows a Mac-style problem report when an app crashes, fails to open or closes in the foreground for low memory, with Reopen, stack details and a Copy button that removes personal paths and device identifiers. Not shown with Status Bar Style Stock or while MacStatusBar is off, and neither are the two rows below. | On |
| Recent Crash Reports | Opens recent app crash reports on the iPad. | |
| Include Background Daemon Crashes | Also shows problem reports when a background system service crashes. | Off |
| Report a Problem | Opens a filled-in GitHub issue in your browser. The report is part of the link, so GitHub receives it when the page opens. It is only posted if you submit it. | |
| Show Memory Monitor in Menu Bar and Menu Bar Style | Optional menu bar memory item: Dot + Available RAM, Pressure Dot Only or Dot + Used RAM. | Off (Dot + Available RAM) |
| Low-Memory Banner | Shows a banner when available memory runs critically low. | Off |
| Auto-Quit Background Apps on Critical Pressure and Allowed Apps | Closes only background apps you picked in Allowed Apps when memory pressure reaches Critical. Visible apps and apps playing or recording audio or in a call are kept open. | Off |
| Performance & Memory Savings (Reduce Transparency, Reduce Motion, Prewarm Apps, Keep Tailspin Off, and links to Background App Refresh and Siri & Search) | One-place switches and shortcuts for memory and graphics load. Restore System Settings Changed Here puts back only the system settings you changed on this page. | Your current settings |
| Advanced Diagnostics | At the bottom of the page. Tweak Resource Breakdown shows SpringBoard's memory, CPU and wakeups, and the memory each part of the tweak takes for its own code and data, measured while the page is open. Run Performance Check measures single-core and multi-core speed, memory copy speed and how late scheduled work starts, next to your last result. On iPadOS 16 to 18, System Address-Space Health shows Good, Restart Soon or Restart Now: some jailbreaks slowly use up the system's address spaces until apps stop opening, and a restart resets it. Nothing runs until you open the page or tap a check. | |

### Web Apps

Sits in the Settings sidebar right under Optimize Performance (on iPadOS 18, after the card with General and Accessibility). A web app opens one website in its own window, with its own icon on the Home Screen and in the Dock. Its website data stays apart from your web browser's. Its icon's menu on the Home Screen has Rename, and Remove App deletes it like any app. Settings > General > iPad Storage lists each web app with its own size, and the Web Engine once.

| Setting | What it does | New install |
|---|---|---|
| Add Web App | Makes a web app from a name and a website's address. Safari's and Reynard's File > Add to Dock make one from the page you're on and put it in the Dock. | |
| A web app's page | Its name (tap Name to rename it), address and where its engine came from, with Open, Change Icon, Use the Website's Icon and Delete Web App, which deletes it with its website data. An open web app shows its new name once it has closed. | |
| Keep Running in Background | Keeps the web app open when you haven't used it for a while, for example for new messages. Without it, the web app is closed to free memory and opens again where you left it. A change counts from the next time the web app opens. | Off |
| Notifications and Badges | Lets the web app's website send notifications with the web app's icon and show a number on it, while the web app is open. iPadOS asks for each web app once. Off: the website reads that notifications are refused. A change counts from the next time the web app opens. | Off |
| Block Trackers | Stops known trackers on the web app's pages. Strict blocks more but can break parts of some websites. | Standard |
| Web Engine and Download Again | Reynard's Gecko engine, set up with the first web app: copied from Reynard when version 0.26.0 is installed, otherwise downloaded (about 111 MB). It takes about 294 MB. After an update of the tweak that brings a newer engine, the new one is set up the same way by itself, once, and this row shows its progress. Deleting the last web app deletes it. | |
| Open Links in Reynard | Links tapped in any app open in the browser Reynard instead of Safari. Needs Reynard 0.22.1 or newer, installed with TrollStore. On iPadOS 18, also choose Reynard under Default Browser App, the row below the switch, and choose Safari there before turning the switch off. With the switch off again, links go back to Safari. | Off |

### Pointer

| Setting | What it does | New install |
|---|---|---|
| Pointer Style | Mac: the Mac arrow and I-beam, with Pointer Animations in Accessibility turned off while it is on (your own setting comes back with the iPadOS pointer, and if you turn them back on, they stay on). iPadOS: Apple's round pointer. The Mac pointer follows Apple's Pointer Size. When the Mac pointer isn't shown, a note under this row says why and what to do. | Mac |
| Restart Pointer | Shown with that note when the Mac pointer isn't running in iPadOS's pointer, or couldn't start there: restarts iPadOS's pointer, with no respring, so the Mac pointer can load. | |
| Mac Resize Pointers | Shown with Pointer Style Mac: macOS's resize pointers at the resize corners of Aerial, Zetsu and MilkyWay4 windows, and on iPadOS 18 at the edges and corners of Stage Manager windows, instead of iPadOS's grey circle with arrows. A change applies at once. | iPadOS 18: On. 15 to 17: Off |
| Hide in Virtual Mac | Hides the Mac pointer in the VirtualMac app, which draws its own. Shown only on iPads that can run virtual machines (M1 and M2 iPads up to iPadOS 16.3.1). | On |
| Use Pointer Control Style | The Mac pointer takes Color, Border Width and Increase Contrast from Pointer Control. Off: the classic black and white pointer. | Off |
| Shake Pointer to Locate | Quickly move your finger back and forth on the trackpad, or shake the mouse, to briefly enlarge the pointer so you can find it. | On |
| Block Pointer Pull-Down | Stops the pointer at the top edge from pulling down the Lock Screen. | On |

### Keyboard

From the top of the page: your own shortcuts, Window Tiling Shortcuts, then the keys for keyboards without a function row, and after them Apple's Hardware Keyboard settings. A shortcut of yours wins over a built-in one with the same keys, which is then off for those keys, and the footers say which keys are shared.

| Setting | What it does | New install |
|---|---|---|
| KeyPilot (only while it's installed) | Opens KeyPilot, the separate tweak by wanghuangjie. While it's installed, its shortcuts work and Custom Shortcuts waits. Import KeyPilot's Shortcuts, on the Custom Shortcuts page, copies them there (shell commands aren't imported). | |
| Custom Shortcuts | Your own keyboard shortcuts. Record a key combination with Command, Option, Control or Globe, then pick what it does: open an app, open a URL, arrange the front window (one of the Window menu's layouts) or go Home. Keys another of your shortcuts has are refused. If a built-in shortcut has them, such as Window Tiling's or the Mac Switcher's Control-arrows, Settings says so and yours takes their place. Esc can't be a shortcut. Based on KeyPilot by wanghuangjie. | On (an update keeps what you had) |
| Window Tiling Shortcuts | macOS 15's keys for tiling the front window, with Globe and Control held: an arrow key for that half of the screen, F to fill it, C to center the window at its own size, R to give it back the size it had before. Add Shift to arrange it with the window behind it, or Option and Shift for three windows. They work with every window engine and on Finder and TextEdit windows. On a keyboard without a Globe key, set another key to Globe in Modifier Keys. While this is on, the Globe volume keys and the backlight keys act when you let go of them. | On (an update keeps what you had) |

For keyboards without a function row, like the original Magic Keyboard for iPad. They apply at once.

| Setting | What it does | New install |
|---|---|---|
| Top-Left Key as Escape | The key at the top left, next to 1, becomes Escape, whatever your layout types there. | Off |
| Tab Key Toggles Mute | A plain Tab mutes and unmutes the iPad when you aren't typing. Text fields, terminals, virtual machine apps and Full Keyboard Access keep Tab. | Off |
| Globe + Option/Control for Volume | Volume keys. Needs the Globe key set to Globe in Modifier Keys. | Off |
| Shift + =/- for Screen Brightness | Screen brightness keys. | Off |
| Shift + Option/Control for Backlight | Keyboard backlight keys, on keyboards with a backlight. | Off |

## Control Center

| Control | What it does | New install |
|---|---|---|
| Mac Connectivity, Mac Display, Mac Sound, Mac Now Playing (iPadOS 18, with Control Center Style Mac) | The Mac Control Center's tiles, at the top of its first page. While Mac is the style, Add a Control lists them under Mac Control Center. Edit mode resizes them: Mac Connectivity 2 x 2 or 4 x 2, Mac Display and Mac Sound 4 x 1 or 2 x 1, Mac Now Playing 4 x 1 or 2 x 2. | Added to Mac's own list of controls |
| RAM & CPU | Available memory, used memory and the CPU load, in a 2 x 1 control. A tap opens the details (memory, CPU and uptime) with Open Activity Monitor. On iPadOS 18, add it with Add a Control, where it's under Activity Monitor (or search for RAM). On iPadOS 15 to 17, add it in Settings > Control Center. With BigSurCenter it fits a square tile. With Memory Magic on iPadOS 15 to 17, a tap on its tile, which shows the same numbers, offers to put RAM & CPU in its place. On iPadOS 15 to 17 it's added by itself once, the first time Control Center opens and closes after an install or update, if it fits at the end without moving anything. Once you take it out, it isn't added again. | Added by itself where it fits (iPadOS 15 to 17), else not added |
| Calculator (iPadOS 15 to 17) | Opens the tweak's Calculator, in a window when apps open as windows. On the Lock Screen it asks you to unlock first, like Apple's app buttons. Add it in Settings > Control Center. | Added once where Control Center has room |
| SSH (when OpenSSH is installed) | Turns SSH on and off, as the SSH row in the Settings sidebar does; the two always agree, and so does the menu bar's SSH icon. A press and hold shows whether SSH is on, the iPad's address and the ssh command, and the reason when a switch didn't work. On iPadOS 18, add it with Add a Control, where it's under Settings. On iPadOS 15 to 17, add it in Settings > Control Center. With BigSurCenter on iPadOS 15 and 16 it works there too, and shows up after a respring. | Not added |

## Settings > Battery > Battery Health

On iPad, MacStatusBar&Dock opens Apple's Battery Health page (Battery Health & Charging on iPadOS 16 to 18), with the battery's Maximum Capacity and a Cycle Count row. Rows for iPhone-only features, such as Peak Performance Capability, are left out. It's the tweak's own page, with the groups below, also while another battery health tweak is installed. The battery menu's Battery Settings, Charge Limit and Sleep Guard rows open it.

| Setting | What it does | New install |
|---|---|---|
| Charge Limit | In the Charging group. While the iPad stays plugged in, charging stops at the level you pick, to reduce battery wear, and starts again 5% lower: Off, 80%, 85%, 90% or 95%. Plugged in above the limit, the iPad uses its battery down to it first, and about once a month it charges to 100% to keep its battery reading accurate. The group's footer says what it's doing now. With some fast USB-C adapters, an iPad plugged in above the limit stays there until it's unplugged, and if the iPad can't pause charging with an adapter, the footer says so and it charges as usual until it's unplugged. The battery menu shows the limit too. | Off |
| Run on Power Adapter | While the iPad is plugged in, it runs on the power adapter and its battery keeps the charge it had, never above Charge Limit. Below 50%, the iPad charges to 50% first. Under heavy load the battery can still help the adapter in short bursts. | Off |
| Charge to Full Now | Shown while Charge Limit or Run on Power Adapter keeps the iPad from charging to full: the iPad charges to 100% until it's unplugged. The battery menu has it too. | |
| Sleep Guard | In the Battery Use group. With the screen off, when the only thing keeping the iPad awake is a hold left behind by a process that's gone, such as a SpringBoard from before a respring, it clears that hold so the iPad can sleep. Never with the screen on or while something else keeps the iPad awake, and at most once in 30 minutes and 6 times a day. While a hold is stuck and not cleared, an iPad Can't Sleep row shows since when. | On |

## Elsewhere in Settings

- Settings > General > Settings Search (iPadOS 15 to 17): Search Field in Settings (on) puts a search field at the top of the Settings sidebar, with Apple's own results. Show Tweak Settings in Search (off) makes the search also find other tweaks' settings. On iPadOS 15 to 17, MacStatusBar&Dock's own settings are found either way, as long as their page shows them. On iPadOS 18, Settings' own search finds the tweak's pages by name.
- Settings > App Store (iPadOS 15 and 16) or Settings > General (iPadOS 17 and 18): Updates Tab in App Store (on) shows the Updates tab in place of Arcade.
- Settings > Display & Brightness: Hide Large Titles (on) gives Apple's own apps compact titles, like Mac apps. It applies the next time an app opens.
- These three groups and App Menus are there while MacStatusBar is on.
- Display & Brightness > Auto-Lock offers 30 minutes, 1 hour and 2 hours too, except in Low Power Mode. iPadOS takes any time over an hour for Never, so the tweak keeps 2 hours in SpringBoard's idle timer, and 2 hours is listed only while it can. Removing the tweak or switching MacStatusBar off sets 2 hours to 1 hour, and switching MacStatusBar on again brings the 2 hours back. With an Aerial, Zetsu or MilkyWay4 window in front, the iPad gets the whole Auto-Lock time, as with an app in front.
- Ethernet is listed in the sidebar with or without an adapter, except while a trackpad or mouse and a keyboard are both connected and no adapter is. Then the Pointer and Keyboard rows are there, and Ethernet comes back as soon as an adapter is connected or one of the two is disconnected.

## In the menu bar's Window menu

These two live in the Window menu instead of Settings, so you can change them while you work.

| Item | What it does | New install |
|---|---|---|
| Open Apps as Windows | Apps open as windows from anywhere: the Home Screen, the Dock, Spotlight, links, notifications and other tweaks' launchers. With Aerial it is Aerial's own Control Center toggle. | Off (Stage Manager engine: On) |
| Fit to Window | Tiles your windows side by side, from edge to edge with 6 points between them. When a third app opens, you pick its side, or No Fit. Windows keep their places when one closes or another joins, a minimized window keeps its tile, and a fifth window opens over the tiles, as an app set to Fill in App Window Sizes does. Switched off, it spreads the windows back out at a normal size. | Off |

The Window menu also has Minimize All Windows, Bring All to Front or Send All to Back, the layouts (Fill Screen, Center, halves, quarters, Small, Large), Swap Top and Bottom, Swap Left and Right and Swap Half and Quarter for windows side by side, and, with a display connected, Move to Other Display (Stage Manager engine) or Move to Display and Move to iPad (iPadOS 15 with Extended Display). With the Recent Windows Strip on, Move to Strip puts the front window there, and while the strip has stepped aside, Show Recent Windows brings it out. At its end it lists the front app's windows, and a pick brings that window to the front. With no app or window in front, the menu shows only the items you can use. Fill Screen, the halves and the quarters reach the screen's edges, from right under the menu bar down to the Dock.

## Always on

These have no switch:

- A window you minimize with its yellow light or from the menu flows into its Dock icon and back out of it, as on a Mac (the Genie Effect), also on an external display. With Reduce Motion on, windows fade instead. When several windows go at once, or when the iPad can't keep the effect smooth, a simpler one takes its place.
- The red badge on the Settings icon is hidden.
- The Settings app has no large title and no alert banners over its sidebar, and Accessibility starts its own section.
- Command-Tab brings an app's window to the front when it has one, and a quick Command-Tab from a window goes back to the app you used before. Activity Monitor is in Command-Tab too while its window is open.
- Windows have a smallest size with every window engine, as with Stage Manager: the app at least 320 x 300 points, as far as the screen allows.
- New windows open at the same place and size with every window engine, and a new window that would cover another steps aside from it.
- When you turn the iPad, a window in a layout (Fill Screen, a half or a quarter) takes the same layout in the new orientation, and any other window goes back to where it last was in that orientation, with every window engine.
- Windows can be moved partly off the left, right and bottom edges of the screen to keep them out of the way, with every window engine and on an external display with Stage Manager.
- Pin Window in an app's menu in the menu bar (or the Finder menu for Finder and built-in Mac windows) keeps a window above other windows on that display and desktop while you work in the windows behind it, with a pin button on its title bar to unpin it. A pinned window stays on screen when going Home minimizes your other windows. Pin Window isn't on an iPadOS 15 external display yet.
- With Aerial, Zetsu or MilkyWay4 on iPadOS 15 to 18, every app with a window has its card in iPadOS's App Switcher, with a picture of the window. A tap on the card brings the window forward.
- On iPads with a Home button, windows saved before 1.7.1 move up under the menu bar once.
- In portrait, a Home Screen page whose icon layout only fits landscape (for example one tuned with Atria, which keeps one layout for both orientations) keeps its landscape positions, so no icon ends up off the screen. Pages that fit in portrait are left as they are, and so is editing the Home Screen.
- Over a full-screen app or game that hides the menu bar, push the pointer to the top edge or swipe down from the very top to show it, with the app's red, yellow and green buttons. The red one leaves the app, and the bar hides again by itself.
- With the official iCleaner Pro installed, Finder's sidebar has an iCleaner row: it runs iCleaner's clean, or a clean and respring, from a Mac-style panel and shows how much space was freed. It cleans what you chose in iCleaner's own settings.
- In Finder: archives open and are made, a window shows the progress of long work, and a taken name is asked about (Replace, Keep Both or Stop).
- While Charge Limit or Run on Power Adapter holds the charge, the battery menu says what it's doing, such as Charging On Hold at 80%, and on iPadOS 16 and 17 the menu bar's battery shows a plug instead of the charging bolt, as on a Mac.
- On an external display with Stage Manager, apps you open there join its desktop as windows at your Window Size, windows snap to its edges, its menu bar and its Dock, and closing the last window leaves its desktop empty. Its Dock has the Trash, Escape closes its App Library, and on iPadOS 18 it shows your Desktop Picture.
- While a display is connected, the menu bar has a Display menu with the display's name, size and resolution. On iPadOS 15, turn on Extend to External Display there or go back to Mirror iPad, pick the resolution and text size, and move a window to the display or back. On iPadOS 16 to 18, it shows whether the display mirrors the iPad or is a desktop of its own, and opens Display Settings.

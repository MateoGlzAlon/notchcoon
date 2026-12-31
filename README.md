<p align="center"><img src="Assets/logo.svg" width="128" alt="Notchcoon logo: a raccoon under a notch"></p>

# Notchcoon

Notchcoon turns the notch of your MacBook into something useful. Move the pointer over it and a panel opens with your music, the weather, your next meetings, your to-dos, a timer, your files at hand, the last things you copied, and how busy your Mac is. It can also keep the Mac awake.

![Demo: the notch opens and shows the clipboard, a timer, the Mac metrics, the to-dos and keep awake](Assets/demo.gif)

![Open panel with weather, music, date and time, the next meeting, the clipboard, and Coonie the raccoon in the top bar](Assets/open.png)

While music plays, the closed notch shows the song and the artist:

![Closed notch with the song that is playing](Assets/closed.png)

One minute before a meeting with a video call link starts, the notch grows into a big notice with an orange outline, a ringing bell, its title and a **Join** button. It makes a sound then, and again when the meeting starts. The panel does not open until the notice goes away: when you join, when you click the **✕**, or 5 minutes after the start.

Without a link, the closed notch only shows a small bell, the title and the time, in place of the song. It makes no sound, the panel opens as always, and it goes away 1 minute after the start.

<sub>Cover in the pictures: [The Slip](https://en.wikipedia.org/wiki/The_Slip_(album)) by Nine Inch Nails, [CC BY-NC-SA 3.0 US](https://creativecommons.org/licenses/by-nc-sa/3.0/us/).</sub>

## Requirements

- A MacBook with a notch
- macOS 26 or later
- Spotify or Apple's Music app, for the music
- Swift 6.2 or later to build it. The Xcode Command Line Tools are enough: `xcode-select --install`

## Install

1. Download and build it:

   ```bash
   git clone https://github.com/MateoGlzAlon/notchcoon.git
   cd notchcoon
   ./build.sh
   ```

2. Add it to your Applications folder:

   ```bash
   ditto Notchcoon.app /Applications/Notchcoon.app
   ```

3. Open it:

   ```bash
   open /Applications/Notchcoon.app
   ```

Notchcoon has no Dock icon and no window: it lives in the notch.

The first time you open it, it sets itself to open at login. You can turn that off in **Settings > General**. Open it from Applications that first time, so macOS remembers that copy.

To update it, run `make update`. It closes Notchcoon, so the clipboard history is lost.

## How to use it

| To | Do this |
|---|---|
| Open the panel | Move the pointer over the notch |
| Close it | Move the pointer away for a moment |
| Open or close it without the mouse | Press ⌃⌥N, or open Notchcoon again, for example from Spotlight |
| See what an icon does | Leave the pointer on it for a moment |
| Play, pause or change song | Use the buttons next to the cover |
| Move through the song | Drag the bar under its title |
| Go to the music app | Click the cover |
| See today's meetings and join them | Click the time |
| Join a meeting that is about to start | Click **Join** in the notice, or the **✕** to dismiss it. Meetings without a video call link only get a small notice. Each notice, and the sound of the big one, has its own switch in **Settings > General** |
| Start a timer | Click the hourglass, then a length. **Custom** takes hours, minutes and seconds (type `500` for `00:05:00`), and **Until an exact time** takes the time it ends (`17:45` or `1745`). When it ends, a sound plays and the panel opens |
| Stop the Mac from sleeping | Click the sun, then **15 min**, **30 min**, **45 min** or **1 hour**. **Custom** takes hours, minutes and seconds (type `30000` for `03:00:00`), and **Until an exact time** takes the time it ends (`18:30` or `1830`) |
| See how busy the Mac is | Click the bars: CPU, GPU, memory, disk, network and battery. Click one for its chart and more details, like the apps that use the most CPU or memory |
| Write down what you have to do | Click the checklist, then **+** |
| Keep files at hand | Drag them onto the notch |
| See the full forecast | Click the weather |
| Change the settings | Click the gear |
| Quit | Click the power button, then **Quit?** |

### Clipboard

1. Click the clipboard icon, at the top left of the panel.
2. The first time, click **Turn on clipboard**.
3. Copy text or images as usual: they appear in the list.
4. Click an item to paste it into the app you are using. It also moves to the top of the list.
5. Click the **✕** of an item to delete it.
6. Click the pin to keep an item: it stays first and is never dropped, until you quit Notchcoon.
7. Click the arrow of a copied link to open it.
8. Click the magnifier to search. Press Escape to end the search.

### Files

Drag files onto the notch and they stay in the **Files** card. Drag them out later into any app, one by one or all at once. Notchcoon only remembers where they are: it never moves, changes or deletes them, and the list is gone when you quit.

### To-dos

1. Click the checklist icon, at the top right of the panel, and then **+**.
2. Type what to do. The description and the date are optional. **Custom** takes any date and time.
3. Press Return to save, or Escape to cancel.

Click a to-do to edit it, its circle to mark it as done, and the **✕** to delete it. **Undo** brings it back while the list is open, and **Clear done** deletes all the done ones. What is due sooner comes first. The list is saved on your Mac and stays when you quit.

### Coonie

Coonie is a small raccoon with a red tie. He lives in the top bar of the open panel: he walks behind the camera, drinks coffee, fixes his tie, and sometimes falls asleep. Clicks go through him, so he never gets in the way. Turn him off in **Settings > General**.

### Settings

- **General:** open at login (on by default), the keys that open the panel, and what Notchcoon shows, by topic:
  - **Music:** also the song in the closed notch.
  - **Date and meetings:** also the big notice for video calls, its sound, and the small notice for other events. Without the date and time there is no list of meetings, but the notices still appear.
  - **Weather:** also the city, and the website that opens when you click it.
  - **Tools:** the timer, keep awake, the file shelf, the to-dos, the Mac metrics and Coonie.
  - **Clipboard:** also how many copied items to keep.
- **Connections:** the calendars and the music apps that Notchcoon uses.
- **Style:** eight presets, glass or solid background, colors (also taken from the album cover), fonts, size and shape.

Changes are only a preview until you click **Save**. Closing the window discards them. Clicking outside closes it only when everything is saved. In **Connections** it always stays open, so you can go to System Settings and come back.

### Calendars and music

Open **Settings > Connections**.

- **Apple Calendar:** click **Connect** and allow the access.
- **Google, Outlook and others:** click **Add account…**, add the account in System Settings and turn on its calendars. They show up in Notchcoon too, which never sees your password.
- **Which calendars count:** turn off the ones you do not want to see.
- **Spotify and Apple Music:** click **Connect** and allow the control. Turn off the one you do not use. Other services, such as YouTube Music, do not let other apps control them.

### Weather websites

Yr is the default. You can change it in **Settings > General**.

| Website | Unit |
|---|---|
| Yr | °C |
| meteoblue | °C |
| Windy | °C |
| Ventusky | °C |
| The Weather Channel | °F |

These are the units seen from Spain. Some websites follow your region.

## Permissions

macOS asks for each one when it is needed. All are in **System Settings > Privacy & Security**.

| Permission | What for | Without it |
|---|---|---|
| Automation (Spotify, Music) | Show and control the music | No music |
| Calendar | Today's meetings | No meetings |
| Location | Weather where you are | Choose a city in the settings |
| Paste from other apps | Keep what you copy | No clipboard history |
| Accessibility | Paste an item when you click it | The item is only copied: paste it with ⌘V |

## Privacy

- The clipboard history is kept in memory only. It is never written to disk, and it is gone when you quit.
- Passwords copied from a password manager show as asterisks, and the search does not find them. They leave the list after 5 minutes, unless you pin them. One that you paste from the list also leaves the clipboard of the Mac after 90 seconds. Apps that do not mark what you copy as a password show it as normal text.
- Your meetings are read on your Mac and never sent anywhere. **Join** only appears for links of known video call services.
- The weather comes from [Open-Meteo](https://open-meteo.com/), which gets your position rounded to about 1 km. Clicking the weather opens the website you chose with that same position.
- When you search for a city in the settings, what you type is sent to Open-Meteo. With a city chosen, your own location is not used.
- Apple's map service turns your position into the name of the city.
- With Spotify, the album cover is downloaded from the address that Spotify gives.

## Known limits

- It only appears on the built-in screen, not on external displays. With the lid closed there is no panel: to quit Notchcoon, open the lid or use Activity Monitor.
- Music works with Spotify and Apple's Music app only.
- Keep awake does not stop the Mac from sleeping when you close the lid.
- The Files card takes files, not images dragged from a website.
- Pasting on click expects a keyboard layout with V in the QWERTY position.

## Development

| Command | What it does |
|---|---|
| `make run` | Build it and open the new version, closing the old one |
| `make renew` | Build it, copy it to Applications and open it, closing the old one |
| `make update` | Download the latest version and install it |
| `make build` | Build and sign `Notchcoon.app` |
| `make certificate` | Create your own signing certificate and install Notchcoon with it |
| `make stop` | Quit Notchcoon |
| `make test` | Run the tests |
| `make clean` | Delete everything that was built |

`make build` builds the app and signs it for this Mac only. Sharing it with other people needs an Apple Developer ID.

By default, another program on your Mac could sign itself as Notchcoon and use its permissions. To prevent that, run `make certificate` once:

- macOS asks for your password each time Notchcoon is built. Click **Allow**, not **Always Allow**: that would let any program sign as Notchcoon again.
- Notchcoon loses its permissions once, and macOS asks for them again.

## License

[MIT](LICENSE), except for the album cover in the pictures, which has [its own license](https://creativecommons.org/licenses/by-nc-sa/3.0/us/).

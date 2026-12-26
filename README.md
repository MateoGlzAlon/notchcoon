<img src="Assets/logo.svg" width="128" alt="Notchcoon logo: a raccoon under a notch">

# Notchcoon

Notchcoon turns the notch of your MacBook into something useful. Move the pointer over it and a panel opens with your Spotify music, the weather, the date and time, and the last things you copied.

![Open panel with music, weather, date and time, and clipboard](Assets/open.png)

While music plays, the closed notch shows the song and the artist:

![Closed notch with the song that is playing](Assets/closed.png)

## Requirements

- A MacBook with a notch
- macOS 26 or later
- The Spotify desktop app, for the music
- Swift 6.2 or later to build it. The Xcode Command Line Tools are enough: `xcode-select --install`

## Install

1. Download and build it:

   ```bash
   git clone https://github.com/MateoGlzAlon/notchy.git
   cd notchy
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
| Close it | Move the pointer away |
| Open or close it without the mouse | Open Notchcoon again, for example from Spotlight |
| Play, pause or change song | Use the buttons next to the cover |
| Go to Spotify | Click the cover |
| See the full forecast | Click the weather |
| Change the settings | Click the gear |
| Quit | Click the power button |

### Clipboard

1. Click the clipboard icon, at the top left of the panel.
2. The first time, click **Turn on clipboard**.
3. Copy text or images as usual: they appear in the list.
4. Click an item to paste it into the app you are using. It also moves to the top of the list.
5. Click the **✕** of an item to delete it.

### Settings

- **General:** open at login (on by default), choose what the panel shows, the city of the weather, which website opens when you click it, and how many copied items to keep.
- **Style:** eight presets, glass or solid background, colors (also taken from the album cover), fonts, size and shape.

Changes are only a preview until you click **Save**. Closing the window, or clicking outside it, discards them.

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
| Automation (Spotify) | Show and control the music | No music |
| Location | Weather where you are | Choose a city in the settings |
| Paste from other apps | Keep what you copy | No clipboard history |
| Accessibility | Paste an item when you click it | The item is only copied: paste it with ⌘V |

## Privacy

- The clipboard history is kept in memory only. It is never written to disk, and it is gone when you quit.
- Items that password managers mark as secret are not kept.
- The weather comes from [Open-Meteo](https://open-meteo.com/), which gets your position rounded to about 1 km. Clicking the weather opens the website you chose with that same position.
- When you search for a city in the settings, what you type is sent to Open-Meteo. With a city chosen, your own location is not used.
- Apple's map service turns your position into the name of the city.

## Known limits

- It only appears on the built-in screen, not on external displays. With the lid closed there is no panel: to quit Notchcoon, open the lid or use Activity Monitor.
- It only works with Spotify.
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

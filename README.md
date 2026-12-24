# Naggy

**English** · [Türkçe](README.tr.md)

An iPhone alarm app for people who need more than one alarm. Pick a start, an end and an interval, and Naggy sets every alarm in between: 7:20 to 7:55, every 2 minutes, is 18 alarms in one go.

<p>
  <img src="docs/list.png" width="240" alt="List of alarm series">
  <img src="docs/editor.png" width="240" alt="Editing a series">
  <img src="docs/sounds.png" width="240" alt="Choosing a sound">
</p>

## Features

- **Real alarms.** Built on Apple's AlarmKit, so they ring in silent mode, during a Focus and when the app is closed.
- **"I'm Up" button.** One tap silences the rest of today's series. Repeating series ring again on their next day.
- **Keep ringing until "I'm Up".** Optional: a stopped alarm comes back after 30 seconds.
- **Repeat** on any weekdays, or ring just once. Series can cross midnight.
- **Sounds.** The system default, six built-in tones, silent, or your own MP3, M4A or WAV file.
- **12 languages:** English, Turkish, German, Spanish, French, Italian, Portuguese (Brazil), Russian, Japanese, Korean, Simplified Chinese and Arabic.

## Good to know

- Requires iOS 26.1 or later.
- Don't lock Naggy with Face ID or hide it: iOS does not ring alarms from locked or hidden apps.
- Imported sounds play their first 29 seconds. DRM-protected music, such as Spotify or Apple Music tracks, can't be used.
- iOS doesn't let apps add alarms to the Clock app or disable the volume and side buttons.

## Privacy

Naggy collects no data. It has no accounts, analytics, ads or network access. Your series and imported sounds stay on your iPhone.

## Building

You need Xcode 26.1 or later.

1. Clone the repository and open `MultiAlarms.xcodeproj`.
2. To run on an iPhone, create `Local.xcconfig` next to `Signing.xcconfig` with your team ID:

   ```
   DEVELOPMENT_TEAM = XXXXXXXXXX
   ```

3. If Xcode can't register the bundle identifier, change `PRODUCT_BUNDLE_IDENTIFIER` in `project.yml` to your own.

The Xcode project is generated from `project.yml`. After changing that file, or adding or removing source files, run [`xcodegen generate`](https://github.com/yonaskolb/XcodeGen).

Test alarms on a real iPhone. Simulator builds are signed without a team, so iOS refuses to run the alarm buttons' actions, and custom sounds can crash the simulator's home screen.

### Layout

| Path | Contents |
|---|---|
| `App/AlarmSeries.swift` | The series model, and which system alarms it needs at a given moment |
| `App/AlarmStore.swift` | Saves series and keeps AlarmKit in sync with them |
| `App/AlarmIntents.swift` | What the buttons on a ringing alarm do |
| `App/SoundLibrary.swift` | Built-in and imported sounds |
| `App/Localizable.xcstrings` | Translations |
| `Tools/make-sounds.py` | Generates the built-in tones |

## Contributing

Issues and pull requests are welcome. Translation fixes are especially useful: edit `App/Localizable.xcstrings` in Xcode.

## License

[MIT](LICENSE)

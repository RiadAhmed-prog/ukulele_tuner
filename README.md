# Uke Tuner

A ukulele tuner for iPhone and iPad. It works offline, has no ads or accounts, and never records or sends sound.

Every push builds the app on a GitHub Mac (see the Actions tab). The `UkeTuner-ipa` download is unsigned, so it has to be signed with your own Apple ID as it is installed.

On a Mac: `brew install xcodegen && xcodegen generate`, then open `UkeTuner.xcodeproj`.

- `App/Music.swift`: notes, tunings and the string-safety rules
- `App/PitchDetector.swift`: finds the pitch in microphone sound
- `App/Sound.swift`: microphone and reference notes
- `App/TunerModel.swift`: everything the screens show
- `App/Views`: the screens

## Web version

`docs/` holds the same tuner as a web page. It opens from a Home Screen icon and works offline. Sound is handled on the phone and never sent.
The source is in `web/`: `npm install && npm test && npm run build`.

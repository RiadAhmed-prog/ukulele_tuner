# Uke Tuner

A ukulele tuner for iPhone and iPad. It works offline, has no ads or accounts, and never records or sends sound.

Every push builds the app on a GitHub Mac (see the Actions tab). The `UkeTuner-ipa` download is unsigned, so it has to be signed with your own Apple ID as it is installed.

On a Mac: `brew install xcodegen && xcodegen generate`, then open `UkeTuner.xcodeproj`.

- `App/Music.swift`: notes, tunings and the string-safety rules
- `App/PitchDetector.swift`: finds the pitch in microphone sound
- `App/Sound.swift`: microphone and reference notes
- `App/TunerModel.swift`: everything the screens show
- `App/Views`: the screens

# BigBrain

A personal Android app (Flutter): photos or a PDF of a course → a written course produced by the Claude API (Markdown + LaTeX) and revision cards → review with spaced repetition. Everything stays on the phone: one user, no server.

*The app's user interface is in French.*

## Useful commands

```sh
flutter pub get                    # install dependencies
flutter run                        # run on a phone (debug, with sample data)
flutter run --profile              # judge the app's real speed
flutter test                       # tests
flutter analyze                    # static analysis
dart run build_runner build        # regenerate the Drift .g.dart files
```

## Updating the app without losing its data

The courses and the review history are only on the phone, and uninstalling the app deletes them. `flutter install` always uninstalls the app first, and `flutter run` does so when the installation fails (full storage, different signing key...). To update an app that holds real data:

```sh
flutter build apk --profile
adb install -r build/app/outputs/flutter-apk/app-profile.apk   # if it fails, nothing is deleted
```

Coding agents: read [AGENTS.md](AGENTS.md) first.

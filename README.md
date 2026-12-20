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

Coding agents: read [AGENTS.md](AGENTS.md) first.

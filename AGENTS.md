# Instructions for coding agents (Claude, Gemini, Codex…)

## 1. Read the private docs first
The project documentation (plan, progress, decisions, glossary) and the full working rules live in the **private** repository `2cloudmountain/BigBrain-doc`. Before changing anything, read its `AGENTS.md`, then `docs/AVANCEMENT.md` and the current step in `docs/PLAN.md`.

- **On a local machine**: it is cloned next to this repository, in `../BigBrain-doc`. If it is missing: `git clone https://github.com/2cloudmountain/BigBrain-doc.git ../BigBrain-doc`.
- **In a cloud session** (claude.ai/code): request read access with the `add_repo` tool (owner `2cloudmountain`, repo `BigBrain-doc`; load it through tool search first if it is deferred), then clone it next to this repository. To write to it (update `docs/AVANCEMENT.md`), request `push` access.
- **If you cannot access it**: do not change anything and ask the owner.

A work step often touches both repositories: code here, progress notes in `BigBrain-doc`. Commit in each; the docs commit names the code commit.

## 2. Safety rules (apply even without the docs)
1. **No API key** in code, logs, tests or commits. In the app, the Claude API key lives only in `flutter_secure_storage`; scripts in `tool/` read the `ANTHROPIC_API_KEY` environment variable.
2. **No real Claude API call** unless the owner asks for it. In development and tests, use `FakeAiService`.
3. Every database schema change goes through a Drift migration. Never edit the generated `.g.dart` files by hand. Dates are stored in UTC.
4. The agent writes all the code of a step, including the parts the plan marks for the owner (no `TODO(human)`, no comprehension questions). At the end of each step, explain to the owner, in French and simply, what was done so they understand it.
5. Explain before running `build_runner`, adding a migration or a dependency.
6. No personal data in this public repository (names, e-mail addresses, paths of real machines, devices, the owner's habits or personal notes): it belongs in `BigBrain-doc`.

## 3. Quick reference
- **UI: `DESIGN.md` is the design system of this branch. Read it in full before creating or changing any screen, and follow it.** If a component is missing there, add it to that file.
- Flutter (Android only), MVVM as in the official Flutter architecture guide: `lib/ui/<feature>/` (View + ChangeNotifier ViewModel), `lib/domain/models/`, `lib/data/repositories/`, `lib/data/services/`, `lib/routing/router.dart`. `provider` for injection, `go_router` for navigation.
- AI: neutral `AiService` interface in `lib/data/services/ai/`, with `ClaudeApiService` (Messages API called with the `http` package, no SDK) and `FakeAiService` for development and tests; the rest of the app goes through `AiRepository`. API key in `flutter_secure_storage`, prompts in `assets/prompts/`, scripts in `tool/`.
- Code, file names, identifiers, comments and commit messages in English (`Step X.Y: <title>`). Texts shown in the app and AI-generated content are in French.
- `flutter test` and `flutter analyze` with no errors before every commit.

# data/services

Services talk to the outside world. They contain no business logic.
- `database/`: the Drift database.
- `ai/`: the `AiService` interface, with `ClaudeApiService` (real API) and `FakeAiService`
  (examples, for development and tests), and the encrypted storage of the API key.
- `files/`: the photos and PDF sent to the AI, copied into the private folder of the app.
- `background/`: the `GenerationBackground` interface and its Android side, which keep a
  generation running when the app leaves the screen and show the notifications.

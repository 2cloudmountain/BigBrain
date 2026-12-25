# data/services

Services talk to the outside world. They contain no business logic.
- `database/`: the Drift database.
- `ai/`: the `AiService` interface, with `ClaudeApiService` (real API) and `FakeAiService`
  (examples, for development and tests), and the encrypted storage of the API key.

Planned: files (photos, PDF).

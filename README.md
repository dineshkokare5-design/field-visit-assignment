# Field Visit Assignment

Offline-first Flutter app for field agents to log shop visits. Visits are written to local storage immediately, survive app restarts, and show a clear synced/pending state. The fake sync is local and deterministic, so the core flow works without signal.

## Run

```bash
flutter pub get
flutter run
```

Run tests with `flutter test`.

## Built with Codex

I asked Codex to turn the brief into a focused two-screen Flutter app, implement local persistence and a retryable sync stub, and add a widget test. I kept the scope deliberately small and replaced the starter counter app with the visit workflow.

## With more time

I would add an injectable sync service with real connectivity detection and an optional shop-front photo attachment, then cover persistence and retry behavior with unit tests.

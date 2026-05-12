# MonadPad

MonadPad is a minimalist macOS notebook for Haskell, built with SwiftUI and a managed GHCi session.

## Run

```sh
swift run MonadPad
```

The app expects `ghci` to be available on `PATH`.

## Verify

```sh
swift build
swift run MonadPadSmoke
```

The smoke runner checks notebook JSON round-tripping, Haskell source export, and a simple GHCi evaluation.

## Current Features

- Markdown and Haskell cells
- Markdown preview
- Run cell and run all
- Restartable GHCi session
- Cell reordering
- Copy all Haskell cells as plain source
- JSON-based notebook document format

# Story Project

Story Project is a macOS-first, local-first writing app for novelists. The current phase is a personal alpha focused on drafting, scene organization, revision notes, and `.docx` export without SaaS, sync, or AI features.

## Current feature set

- Custom `.storyproject` document package format
- Single-project novel workflow with chapters and scenes
- Scene reassignment between chapters for structural revisions
- Rich text drafting backed by `NSTextView`
- Scene revision statuses and private scene comments
- Toolbar and keyboard-command scene navigation for long manuscripts
- Outline filtering for faster chapter and scene lookup in longer drafts
- Autosave through SwiftUI document architecture
- `.docx` export via macOS `textutil`

## Repository layout

- `Sources/StoryCore`: domain models, persistence, document type, and export service
- `Sources/StoryProjectApp`: macOS SwiftUI/AppKit application shell
- `Tests/StoryCoreTests`: round-trip persistence, mutation, and export tests

## Requirements

- macOS 14 or newer
- Swift 6 toolchain
- Full Xcode is recommended for running the GUI app interactively

The current machine only has Command Line Tools installed. `swift build` and `swift test` should work, but a full Xcode install is needed for the normal macOS app workflow.

## Development

Build the package:

```bash
swift build
```

Run the test suite:

```bash
swift test
```

Open the package in Xcode for app development:

```bash
open Package.swift
```

## Document format

A `.storyproject` file is a package directory containing:

- `manifest.json`: project title, chapters, scenes, and ordering metadata
- `comments.json`: scene-level private revision comments
- `Scenes/<scene-id>.rtf`: one rich-text file per scene

## Known scope limits

- No account system, sync, backup service, collaboration, or social features
- No AI tooling
- No board view, worldbuilding database, or import pipeline beyond copy/paste
- Comments are scene-level notes, not text-range annotations

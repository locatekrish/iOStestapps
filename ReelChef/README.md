# ReelChef

Turn Instagram cooking reels into structured, searchable recipes. Share a reel
from Instagram (or paste its URL) and ReelChef extracts the ingredients and
steps using on-device video, audio, and text analysis, then files the recipe
into a searchable library that syncs across your devices via iCloud.

## What's in v1

- **Share Extension** — Share any reel from Instagram → ReelChef picks it up,
  pulls the caption + (best-effort) video URL, and queues it for extraction.
- **Paste flow** — Import tab also accepts a pasted reel URL.
- **On-device recipe extraction** — No external API calls:
  - Caption heuristics (Ingredients/Steps sections, quantity-unit-name lines)
  - Apple Speech framework transcribes the reel's narration
  - Vision framework OCRs on-screen text overlays (common in cooking reels)
  - Sampled video frames stored as a step-by-step visual reference
- **Recipe library** — SwiftData with CloudKit sync (private database).
- **List + search + filter + sort** — Filter by cuisine, meal type, difficulty,
  total time, dietary tags. Sort by recent, alphabetical, time, favorites.
- **Recipe detail** — Ingredients (scalable by servings), step-by-step
  instructions, source link back to the original reel.
- **Favorites**, **Meal plan** (weekly calendar), **Shopping list**
  (auto-built from selected recipes, with check-off).
- **Dark mode** throughout (uses semantic colors).

## Project layout

```
ReelChef/
├── project.yml                      # XcodeGen spec
├── ReelChef/                        # Main app target
│   ├── ReelChefApp.swift
│   ├── Info.plist
│   ├── ReelChef.entitlements
│   ├── Assets.xcassets/
│   ├── Models/                      # SwiftData @Model types
│   ├── Persistence/                 # Shared ModelContainer + CloudKit
│   ├── Services/                    # Reel fetching + on-device extraction
│   └── Views/                       # SwiftUI screens
└── ShareExtension/                  # Share Extension target
    ├── ShareViewController.swift
    ├── Info.plist
    ├── ShareExtension.entitlements
    └── MainInterface.storyboard
```

## Setup

You need **Xcode 15+** (for SwiftData) and **XcodeGen** to generate the
`.xcodeproj`.

```sh
# one-time
brew install xcodegen

# from the ReelChef/ directory
xcodegen generate
open ReelChef.xcodeproj
```

Then in Xcode:

1. Select the `ReelChef` target → Signing & Capabilities → set your **Team**.
   Do the same for the `ShareExtension` target.
2. Replace the placeholder bundle identifiers (`com.example.reelchef*`) with
   ones you own. Update `project.yml` and rerun `xcodegen generate` to make
   the changes sticky.
3. iCloud capability is already declared (`iCloud.com.example.reelchef`) —
   replace the container ID with one you create in
   [CloudKit Dashboard](https://icloud.developer.apple.com/).
4. App Group `group.com.example.reelchef` is shared between the app and the
   Share Extension — replace and recreate in Developer portal as needed.
5. Build & run on a real device for Share Extension testing (the Simulator
   can run the extension but Instagram isn't installed there).

## How the ingestion pipeline works

```
Instagram share / pasted URL
        │
        ▼
InstagramReelFetcher
   ├── Reads URL + caption text from the share payload
   └── Best-effort: GETs the public reel page and parses OpenGraph meta
       tags (og:video, og:description, og:image) for the video URL,
       cleaner caption, and thumbnail.
        │
        ▼
RecipeExtractionService (async orchestrator)
   ├── RecipeTextParser   — caption text → candidate ingredients + steps
   ├── AudioTranscriber   — SFSpeechRecognizer on the reel's audio track
   ├── OnScreenTextRecognizer — VNRecognizeTextRequest on sampled frames
   └── VideoFrameSampler  — AVAssetImageGenerator → step thumbnails
        │
        ▼
   Merged + de-duplicated Recipe stored in SwiftData (CloudKit-synced)
```

### Known limitations and where to extend

- **Instagram is unfriendly to scrapers.** Public OpenGraph parsing works
  for most public reels today but Meta can break it any time. If you want
  bulletproof ingestion, swap in an authenticated API or a paid third-party
  fetcher inside `InstagramReelFetcher`.
- **No LLM.** Recipe quality is bounded by heuristics. The cleanest upgrade
  path is to send the merged caption + transcript + OCR text to a hosted
  model and parse a structured JSON response. `RecipeTextParser` has a
  single entry point so you can swap implementations.
- **Speech recognition needs permission.** First import that uses audio
  will prompt for Speech and Microphone permission (Microphone is required
  by `SFSpeechRecognizer` even for file-based recognition on-device).
- **Frame OCR is sampled, not exhaustive.** We sample one frame every
  ~1.5s. Lower the interval in `VideoFrameSampler` if you want more
  coverage at the cost of import time.

## Manual Xcode setup (if you can't install XcodeGen)

Create a new "App" project named `ReelChef` (SwiftUI, Swift, iOS 17+),
add a Share Extension target, then drag the contents of `ReelChef/` and
`ShareExtension/` into the matching targets. Configure App Groups,
iCloud (CloudKit), and the Speech / Microphone usage descriptions per
the values in `Info.plist` and the `.entitlements` files in this repo.

## License

Personal project — choose a license before publishing.

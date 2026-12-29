# Widget editorial proof

Run from the root of the Attunetion checkout on macOS, with a scratch output directory outside the repo:

```sh
scratch=$(mktemp -d)
xcrun swiftc -module-cache-path "$scratch/cache" Attunetion/Utilities/WidgetEditorialDesign.swift Attunetion/Services/IntentionPeriod.swift Tools/WidgetEditorialProof/main.swift -o "$scratch/proof"
"$scratch/proof" "$scratch/rendered"
```

The two reference boards are host `ImageRenderer` outputs of the actual shared production views. The text is synthetic, the progress is the real fraction of the fixture's day, and host labels are illustrative. These are not installed iOS screenshots or proof of WidgetKit timeline behavior. A subsequent iOS native QA must cover system margins, original text sizes, app preview/selected option persistence, full/tinted/clear rendering, VoiceOver, Reduce Motion and actual timer/entry transitions. The widget only reads bounded, already-cached App Group image thumbnails with matching HTTPS identities and credit; no widget network requests. Very small/accessibility layouts fall back to code artwork to preserve text/credit readability. No external artwork or font assets added.

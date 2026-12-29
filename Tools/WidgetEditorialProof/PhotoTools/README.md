# Offline photo backgrounds

Ten photo-style backgrounds added on top of the exact small-fit source. Six use already published, metadata-stripped photographs from Nathan Fennel's authorized first-party Stockmedia intake. Four are original generated images commissioned for Attunetion; they are separately identified in the appearance picker. No third-party download, private family photograph, logos, people or live image request is used. See the two exact provenance manifests. The only copied shipping files are the optimized JPEG derivatives under `WidgetEditorialPhotos`.

The local preparation tool transforms an approved source into a reduced sRGB JPEG and performs a full decoded-pixel luminance check for pure black/white ink. The original photograph is not overwritten, and no type or personal EXIF/GPS/IPTC information is kept; only encoder-standard dimensions/color fields may remain. It selects a continuous photographic scrim curve for the requested light, dark or night style, keeping every possible cropped pixel within the accepted contrast envelope. The host preview renders the actual shared source and exact assets.

```
scratch=$(mktemp -d)
xcrun swiftc -O -module-cache-path "$scratch/cache" Tools/WidgetEditorialProof/PhotoTools/main.swift -o "$scratch/prepare-photo"
"$scratch/prepare-photo" dark /path/to/authorized-original-or-public-derivative.jpg "$scratch/output.jpg"
xcrun swiftc -module-cache-path "$scratch/cache" Attunetion/Utilities/WidgetEditorialDesign.swift Attunetion/Services/IntentionPeriod.swift Tools/WidgetEditorialProof/PhotoPreview/main.swift -o "$scratch/photo-preview"
"$scratch/photo-preview" "$PWD/WidgetEditorialPhotos" "$scratch/rendered"
```

Shipping app, widget and Watch resource phases each include the same folder reference. The widget uses the fixed photo ID and local bundle only, downsampling to actual geometry and display scale. The full-color photo is intentionally suppressed when WidgetKit uses system ink in clear/tinted contexts. Native QA must verify ten JPEGs are actually present with exact bytes in the built app, widget extension and Watch bundle, plus picker persistence, native WidgetKit rendering and actual device behavior. The two rendered boards are not native screenshots.

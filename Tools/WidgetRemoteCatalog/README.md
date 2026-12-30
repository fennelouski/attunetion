# Remote widget backgrounds v1 / v2

The static catalog belongs to Attunetion's existing public S3/CloudFront site,
not the AI suggestion API. No database, Lambda, new distribution, signed URL,
account, API key, or user content is required. Build 22 does **not** contain the
new client; it remains submitted unchanged.

## Producer

Create reviewed generated image files and a JSON array with `id`, `name`,
`category`, `filename` and optional `localizedNames`. IDs begin
`remote-photo-`; IDs and content are immutable within the v1 series.
Use square 768px original photos, no visible text/logos or personal material.
Run from the repository root using existing Python/Pillow:

```sh
python3 Tools/WidgetRemoteCatalog/prepare.py /path/to/approved-images /path/to/metadata.json /new/staged-output --revision 1
```

The output contains stripped baseline JPEGs with SHA-256 filenames and a
versioned catalog. Reject duplicate image content, malformed metadata, invalid
dimensions and >200 KB objects. Review color/layout and provenance before
publishing; the manifest is not a rights clearance. New revisions may only
append new IDs or update metadata; existing ID→hash bindings remain unchanged.
The existing v1 schema remains bounded at 80 entries/96,000 bytes. Keep its
published original 40 entries intact. The v2 index supports up to 720 entries
and 512 KiB, with the same immutable image object prefix and ID/hash rules.
Its revision is monotonic within schema 2; v1→v2 is an explicit schema upgrade.
Optional top-level `localizedCategories` maps category IDs to language/name
maps; per-photo `localizedNames` remains supported. All strings are bounded.

Create a v2 seed without any new photographs: pass an empty `[]` metadata file,
existing verified v1 manifest and exact SHA-256. The output has all prior photo
records unchanged, `schemaVersion:2`, revision 1, and no new JPEGs. For each
incremental batch, use the exact previous v2 manifest pin and increasing
revision; the producer emits only new unique immutable image objects plus the
complete new metadata catalog. Example:

```sh
python3 Tools/WidgetRemoteCatalog/prepare.py /approved-new-images /metadata.json /new-staging-dir \
  --schema-version 2 --revision 2 --prior-manifest /verified-v2-revision1/catalog.json \
  --prior-sha256 <64-hex-verified-manifest-digest>
```

The `--localized-categories` optional JSON maps known categories to localized
names. Never replace prior image IDs/hashes or remove older records. The
operator verifies the entire prior manifest pin from public readback before
building any successor. Synthetic fixture tests are not publication assets.

## Deployment transaction (not executed)

Existing source evidence: `daily-intentions-backend/aws/MARKETING_DEPLOYMENT.json`
records distribution E3670PFDVNL4Q, host attunetion.nathanfennel.com, stack
attunetion-public-site, us-east-1; the **website** repository owns this site.
Verify the actual current CloudFront default behavior, origin, private versioned
S3 bucket and website deployment delete/sync behavior using read-only authorized
access first. Do not deploy the old app-owned template or API. Ensure subsequent
website releases preserve the catalog prefix. Use the actual owned website
release integration or narrowly scoped static publish to:

* `widget-backgrounds/v1/<sha256>.jpg` with `Content-Type: image/jpeg`,
  `Cache-Control: public, max-age=31536000, immutable`.
* `widget-backgrounds/v1/catalog.json` with `Content-Type: application/json`,
  `Cache-Control: public, max-age=300` (existing 40 records, unchanged).
* `widget-backgrounds/v2/catalog.json` with the same JSON MIME/cache policy
  but schemaVersion 2 and monotonically increasing v2 revision. Its image
  URLs still point to `v1/<sha256>.jpg`; no duplicate image objects.

Publish immutable objects first, refusing any existing mismatched content;
verify every exact public URL via HTTPS status, MIME, byte length and SHA-256,
then publish manifest last. Record previous manifest version (if any) and
private bucket version IDs. Do not delete existing immutable objects. Rollback
only manifest to its previous committed content if necessary; existing
clients retain their last valid local manifest and older photos. Keep static
public assets anonymous and bucket private behind OAC. No API billing,
dynamic compute or per-user request logs beyond existing CloudFront behavior.
Maximum 720 cached files × 200 KB = 144 MB, **only if every image has actually
been visited**; no eager image download or full startup hash scan. Preserve
selected and prior content-addressed widget images without eviction surprise.
The 640-photo catalog needs a single small bounded metadata index (synthetic
640-row proof 130.7 KB), not hundreds of per-photo catalog requests. Gallery
search/categories filter locally; rows verify disk on appearance/selection and
only download missing verified bytes, with at most three active downloads.
Foreground gallery opening checks a valid v2 cache daily; a fresh legacy v1 cache never delays the initial v2 probe after upgrade. Manual refresh and
corrupt-cache recovery are explicit. Prefer v2, fallback to v1 only on a real
HTTP 404 and only before v2 has ever been seen. A malformed response, 403, 5xx,
offline or corrupt v2 never silently downgrades; primary/backup v2 plus a local
seen marker preserve continuity. Network remains foreground-only without user
identifiers or widget timeline requests. V2 must be staged before shipping if
missing path yields 403 (actual current static host behavior).

## Offline and test

App Group writes are atomic, constrained to exact catalog directory and verified
hash filename. Invalid/corrupt photos render a dark readable fallback; existing
10 photos and 8 illustrations remain independent and usable. Widget rasterizes
JPEG to bounded 768px sRGB and caps every RGB channel at 112/255; opaque white
ink remains readable in all crops. Clear/tinted system mode uses no image.
An uncached cloud-synced remote selection falls back until gallery opens and
downloads it; no hidden widget networking. This is intentionally local cache,
not CloudKit transfer of photo bytes.

Compile/run `main.swift` (all 40 assets, original hashes, actual raster
pixel contrast, offline and malformed cases) and `NetworkProof.swift`
(mock transport only, real service, no network/credentials).

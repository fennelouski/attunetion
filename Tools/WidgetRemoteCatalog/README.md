# Remote widget backgrounds v1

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
Limit is 80 entries. A later schema may rotate old entries and manage cache
eviction with an explicit migration.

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
  `Cache-Control: public, max-age=300`.

Publish immutable objects first, refusing any existing mismatched content;
verify every exact public URL via HTTPS status, MIME, byte length and SHA-256,
then publish manifest last. Record previous manifest version (if any) and
private bucket version IDs. Do not delete existing immutable objects. Rollback
only manifest to its previous committed content if necessary; existing
clients retain their last valid local manifest and older photos. Keep static
public assets anonymous and bucket private behind OAC. No API billing,
dynamic compute or per-user request logs beyond existing CloudFront behavior.
Maximum initial asset storage: 8 MB (40×200 KB); actual generated staging
receipt determines exact bytes. In-app manifest refresh is no more than daily
on gallery open (manual refresh permitted); visible rows request images once.
Network is foreground-only, no widget timeline/network request or user identifier.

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

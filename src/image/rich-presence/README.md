# GitHub-hosted Rich Presence artwork

The extension sends public HTTPS image URLs to Discord's `large_image` and
`small_image` fields. Uploading each PNG to the Developer Portal is no longer
required. The Discord application ID is still used for the IPC connection.

## Folder layout

```text
rich-presence/
  catalog.json                   # Editable language IDs, extensions and editors
  manifest.json                  # Generated catalog for older clients
  manifest-v2.json               # Generated catalog with all artwork styles
  default/                       # Filled text artwork
  logos/                         # Language logos: javascript.png, ...
  outline/                       # Styled/outlined font: javascript.png, ...
  mono/                          # Neon Mono artwork: javascript.png, ...
  card/                          # Tech Card artwork: javascript.png, ...
  pixel/                         # Pixel Arcade artwork: javascript.png, ...
  paper/                         # Paper Fold artwork: javascript.png, ...
  editors/
    vscode/
      icon.png
      default/                   # Filled text with embedded VS Code logo
      outline/                   # Outlined text with embedded VS Code logo
      mono/                      # Neon Mono with embedded VS Code logo
      card/                      # Tech Card with embedded VS Code logo
      pixel/                     # Pixel Arcade with embedded VS Code logo
      paper/                     # Paper Fold with embedded VS Code logo
    cursor/
      icon.png
      default/
      outline/
      mono/
      card/
      pixel/
      paper/
    taxcode/
      icon.png
      default/
      outline/
      mono/
      card/
      pixel/
      paper/
```

The `outline` directory is the alternate font style. A native Discord small
badge uses `editors/<editor>/icon.png`; Discord controls its circular shape.
Embedded modes use the editor-specific images and omit that separate badge.
TaxCode is detected from its app name or `taxcode` URI scheme. Plugin-enabled
TaxCode editions use the same extension and all 14 artwork modes. The local
UI extension host keeps Discord IPC on the desktop in remote workspaces too.

| Setting | Image path example |
|---|---|
| editor | editors/cursor/icon.png |
| languageText | default/javascript.png |
| languageLogo | logos/javascript.png |
| languageOutline | outline/javascript.png |
| languageTextEditor | editors/cursor/default/javascript.png |
| languageOutlineEditor | editors/cursor/outline/javascript.png |
| languageMono | mono/javascript.png |
| languageMonoEditor | editors/cursor/mono/javascript.png |
| languageCard | card/javascript.png |
| languageCardEditor | editors/cursor/card/javascript.png |
| languagePixel | pixel/javascript.png |
| languagePixelEditor | editors/cursor/pixel/javascript.png |
| languagePaper | paper/javascript.png |
| languagePaperEditor | editors/cursor/paper/javascript.png |

Logical keys such as `javascript-outline-cursor` remain in the catalog, but
resolve to URLs instead of Developer Portal asset names. Languages without a
logo use their filled text image. If an embedded variant is missing, its plain
language image is used, with the small editor badge if enabled. Unknown
languages use the generic code artwork.

Pixel Arcade and Paper Fold live in their own top-level folders. Versions that
support these styles load `manifest-v2.json`. Older versions refresh from
`manifest.json` with the artwork they support.

The dedicated `mono` and `card` directories are the canonical locations.
Files named `*-mono.png` and `*-card.png` under the old `default` directories
are compatibility mirrors excluded from the generated manifest. They preserve
the URLs shipped in v1.1.6 for clients that still have that manifest cached.

## Hosting and refresh

The source is the public Taxperia/Discord-Rich-Presence GitHub repository,
branch master, under src/image/rich-presence. The base URL lives in
src/asset-catalog.ts. Image URLs include a content-hash query parameter to
change the cache key when artwork changes; paths stay stable across releases.
This is cache busting, not an immutable archive of old artwork.

At startup the extension uses the last valid manifest saved in global state,
or the manifest bundled into the extension. It checks GitHub in the background
when that cache is older than six hours, and checks again every six hours while
enabled. Fetches have a five-second deadline and a 1 MB limit. Unsupported or
invalid manifests and failed requests leave the existing catalog in place.

Only the catalog is cached locally. Discord still needs access to the public
image URLs; a cached catalog does not make remote images available offline.
The extension requests only the shared manifest, without sending filenames,
workspace names or language selections to GitHub.

**Deployment order:** publish the artwork folders and both manifests to `master`
before distributing an extension build that uses these new paths. Until then,
the new URLs will return 404. Keep existing published paths when adding new
artwork so older cached manifests continue to work.

## Adding languages and artwork

1. Add PNGs to the relevant folders. Filled, outlined, Neon Mono, Tech Card,
   Pixel Arcade, and Paper Fold base images are generated for built-in
   languages. Logos and embedded editor variants are optional for manually
   added languages.
2. Add the language ID to `catalog.json`, including its display name,
   `assetKey`, `outlineAssetKey` and optional `logoAssetKey`. Add file extension
   mappings without the leading dot. Unambiguous extensions take priority;
   ambiguous `.m`, `.fs` and `.pl` files prefer the editor's language ID.
3. Run `npm run assets:manifest` to regenerate paths and SHA-256 hashes.
4. Run `npm run assets:check` and `npm test`, then publish both the images and
   manifest to the public repository.

For example, default/zig.png, outline/zig.png and optional logos/zig.png
map to zig, zig-outline and zig-logo. An editor variant at
editors/taxcode/outline/zig.png maps to zig-outline-taxcode.

New languages and image variants following the supported manifest schema become available
after a manifest refresh without rebuilding the extension. New rendering modes
or changes to the manifest schema still require extension code changes.

## Generating artwork

Run `npm run assets` to regenerate the built-in set and update the manifest.
The Neon Mono design uses bold Consolas
with a colored glow and grid. Tech Card uses the supplied transparent frame
verbatim for the CODE card and tints that same frame to each language color.
Pixel Arcade uses a five-by-seven pixel alphabet, and Paper Fold pairs a cream
sheet with an accent background. To add a language to the generator, define its
text, color, and optional logo glyph in `scripts/generate-rich-presence-assets.ps1`.

The original transparent Tech Card frame is stored at
`scripts/assets/style-references/transparent-blue-tech-frame.png`.

Logo glyphs use the MIT-licensed Devicon font. Its license and generator files
are under scripts/vendor/devicon. Embedded Cursor and VS Code artwork comes
from scripts/assets/editor-logos. TaxCode uses the existing project artwork
at `src/image/rich-presence/editors/taxcode/iconwhite.png`. This source is kept
unchanged and excluded from the generated manifest. Its embedded badge is
sized to match the visible Cursor and VS Code glyphs (about 80px high on the
512px canvas).

The product README compares catalog images in its artwork galleries and uses a
Discord capture to show how an activity appears on a profile.

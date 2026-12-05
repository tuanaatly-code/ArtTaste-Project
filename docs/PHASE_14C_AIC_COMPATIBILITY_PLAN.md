# Phase 14C — AIC Image Compatibility Plan

**Date:** 5 December 2026  
**Status:** Proposal only — no Flutter source changes

---

## 1. Current Implementation

`app/lib/features/catalog/presentation/artwork_image.dart`:

```dart
const artworkImageUserAgent = 'ArtTaste/1.0 (art discovery app)';
const artworkImageHeaders = <String, String>{
  'User-Agent': artworkImageUserAgent,
};

CachedNetworkImage(
  imageUrl: url,
  httpHeaders: artworkImageHeaders,
  ...
  errorWidget: (context, url, error) => const _ImageFallback(),
)
```

Dependency versions:

```text
cached_network_image: 4.0.7
flutter_cache_manager: 3.5.0
http: 1.6.0
```

`CachedNetworkImage` already supports `httpHeaders`; no new dependency is required.

---

## 2. AIC Requirement

AIC documentation:

- Images use `https://www.artic.edu/iiif/2/{image_id}/full/843,/0/default.jpg`.
- Public-domain images only are recommended.
- Requests should include `AIC-User-Agent` identifying the project/contact.

Observed:

```text
No header:                               403
App User-Agent only:                     403
AIC-User-Agent only:                     403
App User-Agent + AIC-User-Agent:         200 image/jpeg
```

All seven Phase 14C AIC candidates were verified with both headers and returned `200 image/jpeg`.

---

## 3. Minimal Proposed Change

Add a second non-secret identifier and select headers by URL host/path.

```dart
const artworkImageUserAgent = 'ArtTaste/1.0 (art discovery app)';
const artworkAicUserAgent = 'ArtTaste/1.0 (art discovery app)';

const artworkImageHeaders = <String, String>{
  'User-Agent': artworkImageUserAgent,
};

Map<String, String> artworkHeadersFor(String url) {
  final uri = Uri.tryParse(url);
  if (uri != null &&
      uri.host == 'www.artic.edu' &&
      uri.path.startsWith('/iiif/2/')) {
    return const {
      'User-Agent': artworkImageUserAgent,
      'AIC-User-Agent': artworkAicUserAgent,
    };
  }
  return artworkImageHeaders;
}
```

Then pass `httpHeaders: artworkHeadersFor(url)` to `CachedNetworkImage`.

### Why this is minimal

- Preserves the existing `User-Agent`.
- Adds `AIC-User-Agent` only for `www.artic.edu/iiif/2/...`.
- Sends no AIC header to CMA, Met, R2, or other hosts.
- Keeps `CachedNetworkImage` and all existing fallback behavior.
- Adds no proxy, R2 rehosting, paid service, or new package.

### Contact identity

AIC asks for project/contact identity. The exact contact value should be approved by the project owner; do not embed an email address in client source without consent. A non-secret project label is sufficient for this proposal.

---

## 4. Caching and Fallback

- `CachedNetworkImage` derives its cache key from the image URL by default.
- AIC image URLs are unique per artwork; adding headers does not change the cache key.
- Existing CMA/Met images continue to use the current `User-Agent` and cache behavior.
- Existing `placeholder` and `errorWidget` remain unchanged.
- If AIC returns 403/404, the same fallback UI appears.
- No cache clearing or destructive behavior is proposed.

Potential edge cases:

- A URL that redirects to AIC from another host would not receive the AIC header; no such redirect pattern is used by the AIC IIIF URLs.
- AIC URLs outside `/iiif/2/` are not image records and should not receive the header.
- Headers are non-secret identifiers; no credential-bearing header is proposed.

---

## 5. Test Plan

Prepared tests:

- `data/tests/test_phase14c_staging.py` contains the host-selection specification tests.
- AIC URL receives both headers.
- Non-AIC CMA/Met/example URLs receive only the existing User-Agent.
- A lookalike host (`www.artic.edu.evil.example`) does not receive the AIC header.
- The current source contract remains unchanged until implementation.
- Staging and coverage tests validate the seven AIC records and IDs.

Runtime widget/image tests would be added with the actual source change; they cannot be run against the current unmodified widget.

---

## 6. Rights and Metadata

- AIC records used in Phase 14C are marked `is_public_domain: true`.
- AIC API data is CC0; images are public-domain images.
- Staging records use `license: "Public Domain"` and the official AIC image-licensing URL.
- Credit lines and source record URLs are retained.
- No image is proxied, rehosted, or modified.

AIC’s image-licensing page was unavailable to this agent (HTTP 403 Cloudflare), so the API’s public-domain status and AIC API documentation are the evidence used. The actual image licensing page should be reviewed by the project owner before import.

---

## 7. Decision

**Recommended:** approve the host-scoped header change, then implement and test it before importing Phase 14C AIC records.

Without that change, AIC images display the fallback and the seven Phase 14C records should not be imported.

No source code was modified.

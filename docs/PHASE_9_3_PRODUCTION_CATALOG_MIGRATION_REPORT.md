# Phase 9.3 — Production Catalog Migration Report

**Date:** 5 December 2026  
**Scope:** Phase 4 only — production migration script, tests, and dry run  
**Status:** **DRY RUN PASSED — NO PRODUCTION WRITES**

---

## 1. Executive Summary

A separate production-only migration script and test suite were created. The script is fixed to production project `arttaste-5f8bc`, database `(default)`, and only the `artists` and `artworks` collections.

The default mode is a local dry run. No Firebase Admin initialization, production connection, or write occurred during the dry run.

Production preflight immediately before the dry run:

```text
artworks: 0 documents
artists:  0 documents
```

The migration plan contains exactly **149 records**:

```text
Artists:   29
Artworks:  120
Total:     149
```

No existing production document conflicts were found. No production write was performed.

---

## 2. Files Inspected

- `data/curated/artworks.json`
- `data/curated/artists.json`
- `data/scripts/seed_firestore.py`
- `data/scripts/import_catalog.py`
- `data/scripts/met_schema.py`
- `data/scripts/README.md`
- `data/tests/test_seed_firestore.py`
- `data/tests/test_data_contract.py`
- `firebase/firestore.rules`
- `firebase/firestore.indexes.json`
- `firebase/firebase.json`
- `firebase/emulator-data/`
- Flutter `Artwork`/`Artist` models and parsers
- FastAPI recommendation models
- Existing production migration/readiness reports

The existing Emulator import scripts were not modified.

---

## 3. Files Created

### `data/scripts/migrate_catalog_to_production.py`

A separate production migration module. It does not modify or weaken the existing Emulator importers.

### `data/tests/test_production_migration.py`

Thirteen tests covering production safeguards, validation, conflicts, batching, and scope.

---

## 4. Script Design and Safeguards

### Fixed target

```python
PROJECT_ID = "arttaste-5f8bc"
DATABASE_ID = "(default)"
ALLOWED_COLLECTIONS = ("artists", "artworks")
```

- No arbitrary project ID argument
- No arbitrary collection argument
- No database argument
- Fixed canonical source paths

### Environment guards

The script refuses to run when any Emulator environment variable is set:

- `FIRESTORE_EMULATOR_HOST`
- `FIREBASE_AUTH_EMULATOR_HOST`
- `FIREBASE_EMULATOR_HOST`

It also rejects a conflicting `ARTTASTE_FIREBASE_PROJECT_ID`.

### Dry-run by default

- Running without flags performs a local dry run.
- No Firebase Admin app is initialized.
- No Firestore connection is opened.
- Writes require the explicit `--apply` flag.

### Create-only semantics

- Target documents are checked before any write.
- Existing documents cause a hard stop with the conflicting IDs.
- Writes use Firestore batch `create()` rather than `set()`.
- A race conflict cannot overwrite an existing document.
- Batch size is bounded at 400.
- No retry is attempted after a failed batch.

### Document construction

- Preserves all factual source fields.
- Preserves document IDs equal to `artistId`/`artworkId`.
- Adds `schemaVersion: 1`.
- Adds `createdAt` and `updatedAt` using Firestore server timestamps.
- Only writes to the two allowlisted collections.

### Credential behavior

- Apply mode uses the existing Application Default Credential mechanism.
- No credential, token, private key, or service-account JSON is printed or stored by the script.
- No production apply was run.

---

## 5. Source Validation

Recalculated from the curated files:

```text
Artists:                    29
Artworks:                  120
Total:                     149
Unique artist IDs:          29
Unique artwork IDs:        120
Duplicate artist IDs:        0
Duplicate artwork IDs:       0
Dataset validation errors:   0
Met schema errors:           0
Unresolved artist refs:      0
```

Required artwork fields and types were present for every record; required artist fields were present for every artist.

Source records do not contain import-only `schemaVersion`/timestamps; the migration adds them.

---

## 6. Production Preflight

Read-only checks against explicit project `arttaste-5f8bc`:

```text
Database:  projects/arttaste-5f8bc/databases/(default)
Type:      FIRESTORE_NATIVE
Location:  eur3

artworks:  0 documents
artists:   0 documents
```

No existing document IDs were present. No conflicts.

A post-dry-run read-only recheck also returned:

```text
artworks: 0 documents
artists:  0 documents
```

---

## 7. Dry-Run Results

Command:

```powershell
data/.venv/Scripts/python.exe data/scripts/migrate_catalog_to_production.py
```

Output:

```text
Production migration plan (DRY RUN)
  Target project: arttaste-5f8bc
  Target database: (default)
  Target collections: artists, artworks
  Artists: 29
  Artworks: 120
  Total records: 149
  Planned create operations: 149
  Created documents: 0
  Writes: 0
DRY RUN: no Firebase initialization and no writes performed.
```

Dry-run result: **PASS**.

- 149 records accounted for
- All artist references resolve
- No duplicate IDs
- No existing production conflicts
- No Firebase Admin initialization
- No production writes

---

## 8. Test Results

New tests:

```text
Ran 13 tests — OK
```

Coverage includes:

- Fixed project/database identity
- Emulator environment rejection
- Default dry-run behavior
- Explicit `--apply` requirement
- Collection allowlist
- Create-only semantics
- Existing-document conflict handling
- Document ID preservation
- Schema and timestamp fields
- Batch chunking
- Batch failure reporting
- Unresolved artist references
- Rejection of arbitrary project/collection arguments

Full data test suite:

```text
Ran 148 tests — OK
```

The 135 existing data/Emulator tests remain passing; 13 migration tests were added.

`py_compile` passed for the new script and tests.

---

## 9. Explicit Safety Confirmation

**No production writes occurred.**

- `--apply` was not run.
- No production documents were created, updated, or deleted.
- No users, interactions, sponsored content, rules, or indexes were modified.
- No Firebase project settings, Render resources, R2 resources, billing, application code, or local Emulator data were changed.
- No credentials or tokens were exposed.

---

## 10. Next Step

The migration is ready for an explicitly approved production apply.

Before approval, the following remain required:

1. Confirm the production target is still empty immediately before apply.
2. Confirm the authorized production Admin credential mechanism is available.
3. Review and approve the exact 149 create operations.
4. Run `--apply` only after that approval.

Until then, the production catalog remains empty and the migration has not been executed.

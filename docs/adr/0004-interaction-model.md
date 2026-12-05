# ADR 0004 — Interaction event model and idempotency

## Status

Accepted.

## Context

Users can like, dislike, save, and skip artworks. Mobile users may tap repeatedly, lose connectivity, or retry requests. Duplicate interaction events would distort preference scores and Saved lists.

## Decision

Use a top-level `interactions` collection with deterministic document IDs:

```text
{uid}_{artworkId}_{action}
```

- `like` and `dislike` are mutually exclusive reactions, managed in a transaction.
- `save` is independent of the reaction.
- Disliking an artwork removes its save.
- `skip` is recorded only on explicit dismissal.
- `timestamp` is a server timestamp.
- Security rules validate `userId`, `artworkId`, `action`, and the deterministic `interactionId`.

## Consequences

### Positive

- Repeated writes are idempotent.
- Saved items require no separate collection.
- Interaction history remains queryable.
- Rules can reject malformed or cross-user writes.

### Negative

- Document IDs contain user and artwork identifiers, so they are longer.
- Changing an action requires deleting the old document and creating a new one.
- A client must include `userId` in queries for rules to allow them.

## Alternatives considered

- **One document per artwork with a current action:** Simpler in some ways, but loses history and makes save-plus-like modeling awkward.
- **Random document IDs:** Allows duplicates and makes deduplication the client's responsibility.
- **Subcollection under the user:** Natural ownership, but the specification defines a top-level `interactions` collection.

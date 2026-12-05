# ADR 0003 — Weighted content-based recommendation engine

## Status

Accepted.

## Context

The initial catalog is 120 validated artworks with structured metadata. The specification requires a transparent, explainable, testable recommendation system and explicitly discourages unnecessary ML or LLM dependencies.

## Decision

Use a weighted content-based scorer:

```text
score =
  (0.30 × movementMatch
   + 0.25 × typeMatch
   + 0.20 × themeMatch
   + 0.15 × colorMatch
   + 0.10 × periodMatch)
  / sum(weights for dimensions with data)
```

- Weights are configuration values.
- Explicit onboarding selections start at affinity 1.0.
- Interactions update affinity with bounded, configurable adjustments.
- Missing metadata omits the dimension and renormalizes the denominator.
- Exclusions are applied before scoring.
- Diversity rules limit repeated artists and fill discovery/exploration buckets.
- The API returns reasons so the result can be explained.

## Consequences

### Positive

- Easy to understand, test, and demonstrate.
- No model training or external AI dependency.
- Works with a small catalog.
- Ranking changes are traceable to preferences and interactions.

### Negative

- Cannot learn subtle visual similarity.
- Quality depends on metadata consistency.
- Needs careful calibration to avoid overfitting to a few interactions.

## Alternatives considered

- **Collaborative filtering:** Needs many users and interaction data; not available at launch.
- **Embedding/vector search:** Adds infrastructure and opaque similarity; unnecessary for 120 structured records.
- **LLM ranking:** Non-deterministic, costly, hard to test, and forbidden by the specification's simplicity goal.

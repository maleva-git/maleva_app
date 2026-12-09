## Why

Owner 2026-11-17: Ask Maleva becomes an assistant that answers open questions step by step. Backend:
`maleva-backend/openspec/changes/ask-maleva-assistant` — the same shared endpoint the web page uses
(`POST /api/ask-maleva/assistant`), no mobile-only API (CLAUDE.md rule 1).

## What Changes

- The Ask Maleva screen sends questions to `POST /api/ask-maleva/assistant` with `Accept: text/event-stream`, read with
  the app's shared dio client (`JavaApiClient`) with `ResponseType.stream` (decided at build 2026-11-17 instead of the
  `http` package, so the token, the refresh on 401 and the base URL are the same as every other call).
- Live steps in the answer card, then the answer and table; Stop; "How I worked it out" (folded).
- Fallback: if the stream does not start (other than 401/403), no event arrives within 10 s, or it ends without an answer, ask again with `Accept: application/json` (dio, as today).
- Models read the Java fields as they are (`steps`, `mode`, the existing `Answer` fields).
- Fast-path answers and switch-off behaviour unchanged. Read aloud reads only the answer, not the steps.
- No new package (plain line parsing of `data:` lines).

## Impact

`lib/features/ask_maleva/` (api, models, page). Tests: parser, fallback, Stop. Device test by the owner.

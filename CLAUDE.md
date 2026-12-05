# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

The HTTP API behind easyCMDB (the UI is the separate `easycmdb-web` repo). It is a single plain-TypeScript AWS Lambda (no framework, no DI container) behind API Gateway, talking to Postgres via `pg`. The legacy alias `argus` survives in the Postgres schema name, role-claim prefixes and audit columns. Don't rename it.

## Commands

`npm run lint` fixes files in place (CI runs ESLint without fixing).

## Architecture

Hexagonal layout; `npm run lint:arch` enforces the layer rules.

- `lint:arch` also fails on orphan modules (files nothing imports, except `handler.ts` and tests) and on circular deps. A new file has to be imported somewhere.
- `src/handler.ts` is the composition root and the only place that constructs `Pg*Repository` adapters and `*CrudService`s. It caches the wired deps and the pg pool at module scope for container reuse (`getOrCreatePool` keeps the pool on `globalThis`). It must never cache per-request state.
- `src/config.ts` is the only place that reads `process.env` (it validates with Zod). Everything else receives config values from its caller.

Audit logging (`observability/audit-mutation.ts`) records changed field names only, never values.

Errors: domain and application code throws `DomainError` subclasses from `src/domain/errors.ts`, which carry `statusCode` and `code`. The router maps `ZodError` to 400 and `DomainError` to its own status. Anything else becomes a generic 500 in the handler. Never throw HTTP-shaped errors from the domain, and never pass `aws-lambda` types into application or domain code.

OpenAPI: the document is built in code (`src/interfaces/http/openapi/`) and served at `GET /api/openapi.json`. The root `openapi.json` is a committed snapshot, and a test fails if it drifts. Run `npm run openapi` after changing routes or schemas.

## Schema changes (dual-write)

The Lambda never runs DDL. Every schema change does all of the following:

1. Add `db/migrations/YYYYMMDDHHMMSS_description.sql`. It must be additive and idempotent (`IF NOT EXISTS`, `ADD COLUMN IF NOT EXISTS`). Never edit a migration that may already have been applied.
2. Fold the end-state DDL into `db/bootstrap.sql` (and the landscape `initial-config.sql` files, which live outside this repo). These snapshots don't ALTER.
3. Stamp the version in the snapshot's `argus.schema_migrations` inserts (`npm run migrate:stamps`), then verify with `npm run migrate:check-bootstrap -- db/bootstrap.sql`.

Deploy order is expand first: apply the SQL, then deploy code that uses it. Drops, renames and `NOT NULL` without a default go in a later migration. `argus_lambda` is a DML-only role. Promote through sb → dev → tst → prod.

## Code conventions (from .cursor/rules)

- ESM with `"module": "NodeNext"`: relative imports must end in `.js` (`./config.js`), and type-only imports use `import type`.
- No `any`. Prefer `type` over `interface`, except for the repository ports in `src/domain/repositories.ts`, which are interfaces. Prefer const assertions over enums. Give functions explicit return types.
- File names are kebab-case with a role suffix (`*-crud.service.ts`, `*.pg-repository.ts`). An entity's input types (`Create*Input`, `Update*Input`) live with the entity in `src/domain/<entity>.ts`. Don't add a `domain/types/` folder.
- Application services don't depend on other application services. The `HostingProviderCrudService` injected into `LandscapeEnvironmentCrudService` is an existing exception, not a pattern to copy.
- Tests (these conventions are for new tests; existing tests follow them only partly, so don't rewrite old tests to match unless asked):
    - Location: a `__tests__/` folder next to the code, named `<source-file>.test.ts`. Vitest only discovers `src/**/__tests__/**/*.test.ts`.
    - Names: the system under test is `target`, mocks end in `Mock`, and spies end in `Spy`.
    - Structure: `// Arrange` / `// Act` / `// Assert` comments, with given/when/then descriptions.
    - Assertions: prefer `toHaveBeenNthCalledWith`.
- For non-trivial or ambiguous changes, confirm the plan before editing. Ask before expanding scope, and always ask before touching prod, IAM/Cognito, networking or secrets.

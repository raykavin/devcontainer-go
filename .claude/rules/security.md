---
paths:
  - "internal/adapter/inbound/http/**"
  - "internal/infra/oidc/**"
  - "internal/infra/httpserver/**"
  - "internal/config/**"
  - "internal/userctx/**"
  - "configs/**"
---

# Security rules

No real secret value may appear in any file, log, example or response of
this repository, only the mechanism that provides it.

## Authentication

- Always `gobox/oidcauth` (token verification, introspection, Authorization
  Code + PKCE flow, sessions) against the configured OIDC provider. Never
  implement JWT verification or introspection from scratch.
- Exception only with an explicit decision: a standalone product without
  federated SSO may use local JWT + RBAC.

## Authorization

- Declarative per route (`RequireRole`/`RequireAnyRole`, permission
  `"resource:action"`); M2M uses OAuth scopes plus `azp`. Never inside a use
  case, and don't push authorization decisions into the data layer through
  `context.Context` beyond what auditing needs.

## CORS, CSRF, cookies

- CORS only through `gobox/httpserver/middlewares` with the explicit origin
  allowlist from `cors.allowed_origins`; never `*` with credentials.
- Any route that accepts a session cookie needs the CSRF middleware. A route
  reading the session cookie without CSRF is a security gap: report it and
  treat the fix as a change that requires approval.
- Auth cookies are HttpOnly; `cookie_secure: false` only for plain-HTTP local
  development.

## Secrets and configuration

- Real values only in gitignored files (`configs/*.yml`,
  `.devcontainer/.env.local`) or deploy-time environment variables;
  `configs/*.example.yml` holds placeholders such as `"changeme"`.
- Never commit a real value, not even temporarily or on a feature branch.
- If you see something that looks like a real credential, don't reproduce
  it anywhere; report only its location.

## Webhooks

- Static tokens: compare SHA-256 digests with `subtle.ConstantTimeCompare`
  (never `==`) and redact the token from access logs and URLs before logging.
- M2M OIDC webhooks: require a known scope and `azp`, not just a valid token.

## Sensitive data and abuse

- gobox does not mask PII automatically: redact national IDs, emails, phone
  numbers and banking data before logging at any level.
- Rate limiting (`middlewares.RateLimitByIP`) is not wired by default;
  recommend it for public login and webhook endpoints.

## Checklist for a new endpoint

1. Authentication middleware on the right route group.
2. Operation-specific permission or scope.
3. CORS via gobox middleware; CSRF if the route uses a session cookie.
4. Input validated through binding tags, without leaking validator messages.
5. No sensitive data logged unredacted.
6. Webhooks: constant-time comparison and token redaction.

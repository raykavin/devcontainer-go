# HTTP API patterns

Reference for `.claude/rules/api.md`. Read the section you need.

## Response envelope

`gobox/httpserver/respond` defines the canonical format; import it, never
copy it:

```go
type Response struct {
    Success bool       `json:"success"`
    Message string     `json:"message,omitempty"`
    Data    any        `json:"data,omitempty"`
    Errors  []APIError `json:"errors,omitempty"`
}
```

Write responses with its helpers (`respond.OK`, `respond.Created`,
`respond.NotFound`, ...).

## Domain error → HTTP status

Map explicitly in the handler; the default branch is the only one that
returns 500:

```go
switch {
case errors.Is(err, errs.ErrNotFound):
    // 404
case errors.Is(err, invoice.ErrAlreadyValidated):
    // 409
default:
    // 500, log with port.Logger
}
```

If a Swagger annotation disagrees with the code, fix one side (usually the
code, when the documented contract is what consumers expect) and report the
inconsistency.

## Search with pagination

Filter, sort and page travel in the body of `POST /resource/search`:

```go
filters := pagination.NewFilterBuilder().
    WhereIf(req.Status != "", "status", pagination.Eq, req.Status).
    Build()
sorts := pagination.NewSortBuilder().OrderBy("created_at", pagination.Desc).Build()
query := pagination.NewQuery(req.Page, filters, sorts)

var total int64
err := db.WithContext(ctx).Model(&entity.Invoice{}).
    Scopes(pagination.Scope(query, &total)).
    Find(&items).Error
result := pagination.NewResult(items, int(total), query.Page)
```

`pagination.Scope` only works with `*gorm.DB`. Projects on plain pgx compute
`LIMIT`/`OFFSET` from `Page.Offset()`/`PerPage` and keep the same field names.
Escape user input used in `LIKE` filters with `pagination.EscapeLike`.

## Bind errors

`ShouldBindJSON` returns `validator.ValidationErrors`. Convert each
`FieldError` into an entry of the envelope's `errors` (field + readable
message). Never return the raw text `Key: '...' Error:Field validation...`.

## Authorization

- Human users: role/permission per route, named `"resource:action"`
  (`"invoice:validate"`, `"company:read"`), enforced with
  `middlewares.RequireRole`/`RequireAnyRole`. Keep permission names in one
  file (e.g. `internal/domain/valueobject/permissions.go`).
- M2M clients: verify OAuth scopes (`oidcauth` `HasScope`/`HasAllScopes`)
  and the authorized party (`IsAuthorizedParty`) in a route middleware.

## Webhooks

Pick by what the sender supports:

- **M2M OIDC** (preferred): client-credentials Bearer token; require a known
  scope and `azp`.
- **Static token** (sender has no OIDC): token in the query string, compared
  as SHA-256 digests with `subtle.ConstantTimeCompare`, and redacted from the
  access log and any logged URL before writing.

## Idempotent ingestion

For uploads, imports and asynchronous callbacks: SHA-256 of the content +
composite unique index `(parent_id, file_hash)` + find-or-create in the use
case. Document the accepted race window (two concurrent uploads of the same
file). Use `clause.OnConflict{DoNothing: true}` when the caller doesn't need
the existing record back.

## Swagger

Annotate handlers with `@Summary`, `@Tags`, `@Param`, `@Success`, `@Failure`
and `@Router`; the general API info lives in `cmd/api/main.go`. Regenerate
with `make swagger` (swag, output in `internal/adapter/inbound/http/docs`)
and check that every `@Failure` matches a branch of the error mapping.

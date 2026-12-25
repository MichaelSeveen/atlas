# HTTP edge house rules

The edge lives in `cmd/api/internal/server`. It authenticates, decodes, opens the transaction, calls one use case, and encodes. It holds no business rule and no SQL.

## 1. Rules

- **H-1 The contract comes first, in the same pull request.** Order of work for a new operation: edit `docs/atlas-prd/03-contracts/openapi.yaml` → regenerate the TypeScript types → write the failing conformance test → write the handler. `openapi.yaml` describes implemented operations only; planned operations live in `openapi.planned.yaml` and move across when they are built.
- **H-2 Every route is one line in `routes.go`.** The file is the index of the API. Each line also lists the query parameters its operation declares. `TestRoutesMatchContract` fails if a route has no operation in the contract, an operation has no route, or the two disagree about a route's query parameters.
- **H-3 A handler does five things in this order:** read path values → decode the body (`noBody` when a state-changing operation takes none) → build the command → call the use case (through `a.command` or `a.change` if it changes state) → respond. Nothing else.
- **H-4 Handlers return errors.** Only `errors.go` turns an error into a status, a code and a log line. A handler never calls `http.Error` and never writes a problem document itself.
- **H-5 Credentials are read by wrappers, not handlers.** `a.session`, `a.credential` and `a.sessionOrCredential` produce an `identity.Actor` and pass it to the handler as an argument. No use case ever receives a cookie, a header or an `*http.Request`. One handler reads the cookie itself: `logout` (§3), because signing out must succeed, and clear the cookie, when the session is already gone. There is no wrapper per kind of principal: an operation for workforce staff is behind `a.session`, and the rule of its permission admits workforce principals only. The actor's **purpose** is `self_service` unless the operation's contract lets the request state another. Where the body has a `purpose` member, `command()` refuses a value that is not a purpose at all (422) and the handler copies it into `actor.Purpose`. Where the operation declares the `X-Atlas-Purpose` header, the handler reads it with `statedPurpose` (§8). Whether the stated purpose is one the permission accepts is the authorizer's answer, never the handler's.
- **H-6 Every state-changing operation runs as one transaction through `a.command`, under its `Idempotency-Key`.** The operations the contract gives no key, because repeating them is harmless (logout, ending one session, selecting the active organization), run through `a.change`: the same transaction and the same audited refusal, with nothing stored. A handler never opens a transaction itself, with one exception: a read that must record what it disclosed (the member list, when it shows email hints) calls its use case inside `pg.InTx`, so that the audit entry and the read stand or fall together.
- **H-7 Order of refusals.** A client sees the first that applies, and the order is the order the code runs in: no route 404, wrong method 405 → a query parameter the operation does not declare, or a body on a `GET` or `DELETE`, 400 → a session cookie and an `Authorization` header together 400 → rate limit 429 on the routes that have one (H-12) → no or bad credentials 401 (a credential sent twice counts as none) → CSRF 403 → a path identifier, query parameter, `X-Atlas-Purpose` or `If-Match` that cannot be read 400 → a body of the wrong media type or with a `Content-Encoding` 415, too large 413, or not one strict JSON object 400 → a body that breaks a documented rule 422, naming the member → missing or malformed `Idempotency-Key` 400 → the use case's own answer (not found or concealed 404, not allowed 403, stale version 412, conflict 409, business rule 422). Nothing before the use case's answer is stored for replay, because repeating the request gives the same answer.
- **H-8 Not found and not allowed look the same.** A resource the actor may not know about is answered 404 with the same body, the same headers and the same work done as a resource that does not exist. A use case gets this by returning `Authorizer.Missing` when it finds no row, never an error of its own.
- **H-9 Limits:** request body 16 KiB, headers 16 KiB, request deadline 10 s, list page ≤ 100. A route that needs more says so in `routes.go`.
- **H-10 JSON is strict in, canonical out.** Decoding rejects unknown fields, duplicate names, non-object bodies and trailing data. Money is `{"amount_minor": "1000000", "currency": "NGN"}` with a string amount. Times are RFC 3339 UTC. Identifiers are the prefixed form.
- **H-11 Lists return `{"data": […], "page": {"next_cursor": "…", "has_more": true}}`,** as the contract's `PageInfo` says; `next_cursor` is `null` on the last page. Pages are keyset pages over a unique, indexed key, newest first. There is no offset and no total. See §8.
- **H-12 Rate limits run before authentication work** on anonymous and credential routes, keyed by client network and, once known, by principal. The client address comes from the configured trusted-proxy rule, never from a raw header.
- **H-13 Error codes are `UPPER_SNAKE`, stable, and listed twice only:** the `failures` table in `errors.go` and the `code` enum of the `Problem` schema in the contract. `TestEveryErrorCodeIsInContract` fails when the two differ. Reuse an existing code before adding one, and look in `docs/atlas-prd/03-contracts/ERROR_CATALOG.md` before inventing one: a code the catalogue has for the meaning is used with the catalogue's status and retryability, and a code it lacks is added to it in the same pull request. No test reads the catalogue; review does.
- **H-14 An operation documents every status it can answer.** The test harness fails on a status the contract does not list for the operation, so the contract change that adds or converts an operation lists all of these that apply, each by `$ref` to the shared response component: `400` `RequestMalformed` and `503` `ServiceUnavailable` on every operation; `401` `AuthenticationRequired` and `403` `Forbidden` behind a credential wrapper (`StepUpRequired` in place of `Forbidden` where the permission can need a step-up); `404` `NotFoundOrConcealed` where the path or the body names a resource; `413` `RequestTooLarge`, `415` `UnsupportedMediaType` and `422` `ValidationFailed` where there is a body; `409` `Conflict` on every operation that runs through `a.command`; `412` `PreconditionFailed` where `If-Match` is taken; `423` `Locked` where a frozen wallet can stop the command; `429` `RateLimited` where H-12 applies. Adding a response to an operation is not a breaking change.
- **H-15 The contract only grows.** A change may add an operation, an optional request member, a response member, a status, and a value to an enumeration that a response carries. The API's own rule makes the last one safe: a client accepts a value it does not know (PRD API standards §8; `frontend.md` F-8). Everything else is a breaking change, and `task contracts` refuses it: `oasdiff breaking` compares the contract with `origin/main`, and whatever it calls an error stops the build. A response member that becomes optional, changes type or turns into a `oneOf` is such an error, so a schema gets its final shape the first time it appears. A code is never removed and never given a second meaning (PRD error catalogue, "Versioning"). `tools/oasdiff/levels.txt` lowers three checks, because the tool counts as an error what this rule allows: `response-property-enum-value-added` (every new error code), and `response-optional-property-added` and `response-required-property-added` (a new member of a response whose schema is closed with `additionalProperties: false`, as every schema here is). A client of this API ignores a response member it does not know, as it accepts an enumeration value it does not know. Do not add a line to that file. When a work package's own text asks for a change the tool refuses, stop and say so.

## 2. Routes and middleware

```go
// file: (illustrative) cmd/api/internal/server/routes.go
package server

// Handler returns the API. Middleware runs outermost first:
// scoped → logged → recovered → secured → cors → route → strict → credentials → handler.
// Only scoped may replace the *http.Request: logged reads r.Pattern after the
// mux has set it, which works only while everyone downstream passes the same request on.
func (a *API) Handler() http.Handler {
	rt := newRouter(a)

	rt.handle("GET", "/health/live", a.live)
	rt.handle("GET", "/health/ready", a.ready)
	rt.handle("GET", "/version", a.version)

	rt.handle("POST", "/v1/logout", a.logout) // reads its own cookie (H-5)
	rt.handle("GET", "/v1/me", a.sessionOrCredential(a.me))

	rt.handle("GET", "/v1/wallets", a.session(a.listWallets))
	rt.handle("GET", "/v1/wallets/{wallet_id}", a.session(a.getWallet))
	rt.handle("GET", "/v1/transfers", a.session(a.listTransfers), "page_size", "cursor", "client_reference")
	rt.handle("POST", "/v1/transfers", a.session(a.createTransfer))
	rt.handle("GET", "/v1/operations/transfers/{transfer_id}", a.session(a.inspectTransfer))

	return a.scoped(a.logged(a.recovered(secured(a.cors(rt.finish(), rt.accepts)))))
}
```

```go
// file: (illustrative) cmd/api/internal/server/router.go
package server

// handler is an http.HandlerFunc that returns its failure instead of writing it.
type handler func(w http.ResponseWriter, r *http.Request) error

// router registers method-and-path patterns on a ServeMux. Every pattern
// names its method: the mux panics at start-up when it is given a pattern
// without one beside a pattern with one and neither is the more specific.
// A request no pattern takes reaches unmatched, which answers with a problem
// document instead of the mux's plain-text reply.
type router struct {
	api     *API
	mux     *http.ServeMux
	methods []string // every method some route takes, in the order first seen
}

func newRouter(a *API) *router {
	return &router{api: a, mux: http.NewServeMux()}
}

// handle registers one operation. query lists the query parameters its
// contract declares; strict (§8) refuses any other.
func (rt *router) handle(method, path string, h handler, query ...string) {
	rt.mux.Handle(method+" "+path, rt.api.endpoint(strict(method, query, h)))
	if !slices.Contains(rt.methods, method) {
		rt.methods = append(rt.methods, method)
	}
}

// finish returns the handler for everything that was registered.
func (rt *router) finish() http.Handler {
	rt.mux.Handle("/", rt.api.endpoint(rt.unmatched))
	return rt.mux
}

// accepts reports whether a route takes method on the path of r. It asks the
// mux, so it cannot disagree with the routing.
func (rt *router) accepts(method string, r *http.Request) bool {
	_, pattern := rt.mux.Handler(&http.Request{Method: method, URL: r.URL, Host: r.Host})
	return strings.HasPrefix(pattern, method+" ")
}

// unmatched answers a request that no route takes: 405 with the methods its
// path does take, or 404 when it takes none.
func (rt *router) unmatched(w http.ResponseWriter, r *http.Request) error {
	var allow []string
	for _, method := range rt.methods {
		if !rt.accepts(method, r) {
			continue
		}
		allow = append(allow, method)
		if method == http.MethodGet {
			allow = append(allow, http.MethodHead) // the mux serves HEAD from a GET pattern
		}
	}
	if len(allow) == 0 {
		return errRouteNotFound
	}
	w.Header().Set("Allow", strings.Join(allow, ", "))
	return errMethodNotAllowed
}

// endpoint is the only place a failed request becomes a response.
func (a *API) endpoint(h handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if err := h(w, r); err != nil {
			a.fail(w, r, err)
		}
	})
}
```

Things `http.ServeMux` does that the old hand-written router did not, all accepted and pinned by tests: a `GET` pattern also serves `HEAD`; a path with `//` or `..` is redirected to its clean form; `{name}` never matches an empty segment or a slash; a path with a trailing slash is not a route and is answered 404.

Never register a pattern without a method. Beside `DELETE /v1/sessions/{session_id}`, a method-less `/v1/sessions/revoke-all` matches more methods on a more specific path, and the mux panics when asked to hold both. That is why the answer for a wrong method is worked out by `unmatched` at request time, not registered path by path.

```go
// file: (illustrative) cmd/api/internal/server/middleware.go
package server

const requestDeadline = 10 * time.Second

// scoped gives the request an ID, a deadline and a log scope.
func (a *API) scoped(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		scope := logx.Scope{RequestID: newRequestID(), CorrelationID: correlationID(r)}
		ctx, cancel := context.WithTimeout(logx.WithScope(r.Context(), scope), requestDeadline)
		defer cancel()
		w.Header().Set("X-Request-Id", scope.RequestID)
		w.Header().Set("X-Correlation-Id", scope.CorrelationID)
		next.ServeHTTP(w, r.WithContext(ctx))
	})
}

// logged writes exactly one line per request, whatever happens below it.
func (a *API) logged(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		start := a.now()
		sw := &statusWriter{ResponseWriter: w, status: http.StatusOK}
		defer func() {
			route := r.Pattern
			if route == "" || route == "/" { // answered before the mux, or by its catch-all
				route = "unmatched"
			}
			a.log.InfoContext(r.Context(), "request",
				"method", r.Method, "route", route, "status", sw.status,
				"bytes", sw.bytes, "duration_ms", a.now().Sub(start).Milliseconds())
			a.requests.Record(r.Context(), route, sw.status, a.now().Sub(start))
		}()
		next.ServeHTTP(sw, r)
	})
}

// recovered turns a panic into a logged 500. It is the only recover in the process.
func (a *API) recovered(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		defer func() {
			v := recover()
			if v == nil {
				return
			}
			if v == http.ErrAbortHandler {
				panic(v)
			}
			a.log.ErrorContext(r.Context(), "panic", "value", fmt.Sprint(v), "stack", string(debug.Stack()))
			a.fail(w, r, errPanicked)
		}()
		next.ServeHTTP(w, r)
	})
}

type statusWriter struct {
	http.ResponseWriter
	status int
	bytes  int
}

func (w *statusWriter) WriteHeader(status int) {
	w.status = status
	w.ResponseWriter.WriteHeader(status)
}

func (w *statusWriter) Write(p []byte) (int, error) {
	n, err := w.ResponseWriter.Write(p)
	w.bytes += n
	return n, err
}

// Unwrap lets http.ResponseController reach the underlying writer.
func (w *statusWriter) Unwrap() http.ResponseWriter { return w.ResponseWriter }
```

`newRequestID` always makes a new identifier. A client cannot choose it, so no two requests share one in the logs or in the audit trail. `correlationID` returns the client's `X-Correlation-Id` when the request carries exactly one well-formed `cor_…` identifier, and a new one otherwise: it lets a client tie its own records to Atlas's, and it is never an input to a decision.

## 3. Credentials

```go
// file: (illustrative) cmd/api/internal/server/credentials.go
package server

// actorHandler is a handler that needs to know who is calling.
type actorHandler func(w http.ResponseWriter, r *http.Request, actor identity.Actor) error

// session requires a browser session, and the CSRF token on anything that is
// not a read.
func (a *API) session(h actorHandler) handler {
	return func(w http.ResponseWriter, r *http.Request) error {
		cookie, err := sessionCookie(r) // rejects duplicates
		if err != nil {
			return err // 401, whatever else the request carries
		}
		if r.Header.Get("Authorization") != "" {
			return errMixedCredentials
		}
		actor, err := a.sessions.Authenticate(r.Context(), a.pool, cookie)
		if err != nil {
			// The cookie stays, also when its session has ended. A removal names
			// the cookie and not its value, and by the time this answer arrives
			// the browser may hold the cookie of the session that replaced it.
			return err
		}
		if r.Method != http.MethodGet && r.Method != http.MethodHead {
			if err := a.sessions.VerifyCSRF(actor, r.Header.Get("X-Atlas-CSRF-Token")); err != nil {
				return err
			}
		}
		return a.call(w, r, actor, h)
	}
}

// call runs h as actor. Every wrapper ends with it. A read that authorization
// refuses never passes through attempt (§5), so its refusal is audited here;
// a refused command comes back from attempt as a written response, not an error.
func (a *API) call(w http.ResponseWriter, r *http.Request, actor identity.Actor, h actorHandler) error {
	err := h(w, r, actor)
	denied, ok := errors.AsType[*identity.DeniedError](err)
	if !ok {
		return err
	}
	ctx := r.Context()
	entry := audit.Entry{
		Actor: actor.Audit(), Action: r.Pattern, Outcome: audit.Denied, Reason: denied.Reason,
		Target: denied.Target, Decision: denied.Decision.Bytes(), At: a.now(),
	}
	recordErr := pg.InTx(ctx, a.pool, func(tx pgx.Tx) error { return audit.Record(ctx, tx, entry) })
	if recordErr != nil {
		a.log.ErrorContext(ctx, "denied read was not audited", "error", pg.Redact(recordErr))
	}
	return err
}
```

`credential` reads `Authorization: AtlasKey <id>.<secret>` and refuses a request that also carries the session cookie. `credential` and `sessionOrCredential` check the client network's rate-limit bucket before they look the key up, and the credential's and the tenant's buckets after (H-12). A session cookie cannot be guessed, so `session` has no limit of its own.

No wrapper checks the kind of principal. That is the authorizer's second step: a customer who calls an operation for workforce staff is refused there, and the refusal is audited like any other.

`Authenticate` is one read. It never opens a write transaction. A separate conditional `UPDATE`, at most once a minute for one session, moves the session's last-seen time and its idle limit forward; the idle limit is therefore measured to within a minute.

An actor leaves authentication with `Purpose: identity.PurposeSelfService`; a handler changes it only as H-5 says. The session's CSRF token travels in the `X-Atlas-CSRF-Token` response header: `GET /v1/me` gives the current one (`a.sessions.CSRFToken(actor)`), and every response that sets a new session cookie gives the new one with it (`a.renewed`, below). The web client keeps it in memory and sends it back on every request that is not a read.

A use case that replaces the session (organization switch, invitation acceptance, completing a step-up) returns an `identity.Rotated`. Its cookie must reach the browser only if the transaction commits, and must never be stored for replay, so the handler puts the two headers in `result.once` (§5):

```go
// file: (illustrative) cmd/api/internal/server/credentials.go, continued

// renewed returns the headers that hand a rotated session to the browser.
func (a *API) renewed(rot identity.Rotated) map[string]string {
	cookie := http.Cookie{
		Name: identity.SessionCookieName, Value: rot.Cookie.Reveal(), Path: "/",
		Expires: rot.Expires.UTC(), HttpOnly: true, Secure: true, SameSite: http.SameSiteLaxMode,
	}
	return map[string]string{
		"Set-Cookie":         cookie.String(),
		"X-Atlas-CSRF-Token": a.sessions.CSRFToken(rot.Actor),
	}
}

// expiredCookie returns the Set-Cookie value that removes the session cookie.
func expiredCookie() string {
	cookie := http.Cookie{
		Name: identity.SessionCookieName, Path: "/", Expires: time.Unix(1, 0).UTC(), MaxAge: -1,
		HttpOnly: true, Secure: true, SameSite: http.SameSiteLaxMode,
	}
	return cookie.String()
}
```

The browser is told to drop the cookie by the request that ended the session it came with, and by a logout. A handler does it, with `once: map[string]string{"Set-Cookie": expiredCookie()}`, when the session its request has just ended is `actor.SessionID`: ending one session by its identifier, ending all sessions with the current one included, and logout. Nothing else does.

`session` does not, when it refuses an expired or a revoked session. A removal names the cookie and not its value. A request that was sent just before a step-up or a switch of organization completed is refused for the old session after the browser already holds the new session's cookie, and a removal in that answer would sign the person out a moment after they stepped up. A dead cookie costs one refused lookup for each request, until the next sign-in replaces it or its own expiry removes it.

Neither the sign-in callback nor a logout that arrives without the cookie clears it: a navigation, or a form on another site, must not be able to sign a browser out.

Logout is the one handler that reads the cookie itself, because it must also succeed when there is no session left to end:

```go
// file: (illustrative) cmd/api/internal/server/credentials.go, continued

// logout ends the caller's session.
func (a *API) logout(w http.ResponseWriter, r *http.Request) error {
	if err := noBody(r); err != nil {
		return err
	}
	if len(r.CookiesNamed(identity.SessionCookieName)) == 0 {
		// Nothing to end and nothing to remove. A form on another site arrives
		// here without the cookie, and must not make the browser drop it.
		w.Header().Set("Cache-Control", "no-store")
		w.WriteHeader(http.StatusNoContent)
		return nil
	}
	token := r.Header.Get("X-Atlas-CSRF-Token")
	if token == "" {
		// The app always sends the header and a form cannot, so this is not
		// the app's request, whatever the cookie names.
		return identity.ErrCSRF
	}
	cookie, err := sessionCookie(r)
	if err != nil {
		return signedOut(w) // sent, but it cannot be read
	}
	actor, err := a.sessions.Authenticate(r.Context(), a.pool, cookie)
	if errors.Is(err, identity.ErrUnauthenticated) || errors.Is(err, identity.ErrSessionExpired) ||
		errors.Is(err, identity.ErrSessionRevoked) {
		return signedOut(w)
	}
	if err != nil {
		return err
	}
	if err := a.sessions.VerifyCSRF(actor, token); err != nil {
		return err
	}
	return a.change(w, r, actor, func(ctx context.Context, tx pgx.Tx) (result, error) {
		if err := a.sessions.Logout(ctx, tx, actor); err != nil {
			return result{}, err
		}
		return result{status: http.StatusNoContent, once: map[string]string{"Set-Cookie": expiredCookie()}}, nil
	})
}

// signedOut answers a logout whose cookie names no session that can be ended,
// and tells the browser to drop that cookie.
func signedOut(w http.ResponseWriter) error {
	w.Header().Set("Set-Cookie", expiredCookie())
	w.Header().Set("Cache-Control", "no-store")
	w.WriteHeader(http.StatusNoContent)
	return nil
}
```

## 4. A read

```go
// file: (illustrative) cmd/api/internal/server/wallets.go
package server

type walletResponse struct {
	ID        wallet.ID `json:"id"`
	Currency  string    `json:"currency"`
	Status    string    `json:"status"`
	Version   int64     `json:"version"`
	CreatedAt time.Time `json:"created_at"`
}

func toWalletResponse(w wallet.Wallet) walletResponse {
	return walletResponse{ID: w.ID, Currency: w.Currency.Code(), Status: string(w.Status), Version: w.Version, CreatedAt: w.CreatedAt}
}

func (a *API) getWallet(w http.ResponseWriter, r *http.Request, actor identity.Actor) error {
	var walletID wallet.ID
	if err := pathID(r, "wallet_id", &walletID); err != nil {
		return err
	}
	found, err := a.wallets.Get(r.Context(), a.pool, actor, walletID)
	if err != nil {
		return err
	}
	return respond(w, http.StatusOK, toWalletResponse(found))
}
```

## 5. A command {#commands}

```go
// file: (illustrative) cmd/api/internal/server/transfers.go
package server

// recipientBody is how a request says where the money goes: by the token of
// a recipient the sender has been shown (recipients.go), never by a wallet.
type recipientBody struct {
	Type           string                  `json:"type"`
	RecipientToken transfer.RecipientToken `json:"recipient_token"`
}

type createTransferRequest struct {
	SourceWalletID  wallet.ID     `json:"source_wallet_id"`
	Destination     recipientBody `json:"destination"`
	Amount          money.Amount  `json:"amount"`
	ClientReference string        `json:"client_reference"`
	Description     string        `json:"description,omitzero"`
}

// command checks what the JSON decoder cannot: presence and ranges. Types
// with their own text or JSON form (identifiers, money) were already
// validated while decoding. Rules that need stored state belong to the use case.
func (q createTransferRequest) command() (transfer.Create, error) {
	switch {
	case q.SourceWalletID.IsZero():
		return transfer.Create{}, invalidField("source_wallet_id")
	case q.Destination.Type != "atlas_wallet":
		return transfer.Create{}, invalidField("destination/type")
	case q.Destination.RecipientToken.IsZero():
		return transfer.Create{}, invalidField("destination/recipient_token")
	case !q.Amount.IsPositive():
		return transfer.Create{}, invalidField("amount")
	case !label(q.ClientReference, 1, 100):
		return transfer.Create{}, invalidField("client_reference")
	case utf8.RuneCountInString(q.Description) > 280:
		return transfer.Create{}, invalidField("description")
	}
	return transfer.Create{
		Source: q.SourceWalletID, Recipient: q.Destination.RecipientToken, Amount: q.Amount,
		Reference: q.ClientReference, Description: q.Description,
	}, nil
}

func (a *API) createTransfer(w http.ResponseWriter, r *http.Request, actor identity.Actor) error {
	req, raw, err := decode[createTransferRequest](w, r)
	if err != nil {
		return err
	}
	cmd, err := req.command()
	if err != nil {
		return err
	}
	return a.command(w, r, actor, raw, func(ctx context.Context, tx pgx.Tx) (result, error) {
		created, err := a.transfers.Create(ctx, tx, actor, cmd)
		if err != nil {
			return result{}, err
		}
		return result{
			status: http.StatusCreated,
			header: map[string]string{"Location": "/v1/transfers/" + created.ID.String()},
			body:   toTransferResponse(created),
		}, nil
	})
}
```

```go
// file: (illustrative) cmd/api/internal/server/command.go
package server

// result is what a command produces when it succeeds.
type result struct {
	status int
	header map[string]string // headers that must replay, such as Location
	once   map[string]string // headers for this caller only, never stored: a new session's cookie
	body   any               // the JSON response; nil when the response has no body
	replay any               // stored for repeats in place of body; set it when body carries a one-time secret
	refuse error             // the change stands, yet the caller is refused with the problem for this error
	ttl    time.Duration     // how long a repeat gets this response; zero means idempotency.Retention
}

// outcome is a finished attempt: what this caller receives, what a repeat
// receives, and for how long (zero means idempotency.Retention).
type outcome struct {
	live, keep idempotency.Response
	ttl        time.Duration
}

// command runs fn as one transaction under the request's Idempotency-Key.
// A repeated request receives the first response and fn does not run again.
func (a *API) command(w http.ResponseWriter, r *http.Request, actor identity.Actor, raw []byte,
	fn func(ctx context.Context, tx pgx.Tx) (result, error),
) error {
	value := r.Header.Get("Idempotency-Key")
	if !validIdempotencyKey(value) {
		return errIdempotencyKeyInvalid
	}
	key := idempotency.Key{
		Principal: actor.Subject(),
		Tenant:    actor.TenantID.Bytes(),
		Operation: r.Pattern,
		Value:     value,
		Hash:      requestHash(r, raw),
	}

	ctx := r.Context()
	var (
		send     idempotency.Response
		replayed bool
	)
	err := pg.InTx(ctx, a.pool, func(tx pgx.Tx) error {
		stored, found, err := idempotency.Begin(ctx, tx, key, a.now())
		if err != nil {
			return err
		}
		if found {
			send, replayed = stored, true
			return nil
		}
		done, err := a.attempt(ctx, tx, r, actor, fn)
		if err != nil {
			return err
		}
		send, replayed = done.live, false
		return idempotency.Complete(ctx, tx, key, done.keep, a.now(), cmp.Or(done.ttl, idempotency.Retention))
	})
	if err != nil {
		return err
	}
	w.Header().Set("Idempotency-Replayed", strconv.FormatBool(replayed))
	write(w, send)
	return nil
}

// requestHash covers what decides the effect of a command: its path, its
// If-Match precondition and its body. The first two are written with their
// lengths, so that no two requests get one hash by moving bytes between parts.
func requestHash(r *http.Request, raw []byte) [sha256.Size]byte {
	h := sha256.New()
	for _, part := range []string{r.URL.Path, r.Header.Get("If-Match")} {
		h.Write([]byte(strconv.Itoa(len(part)) + ":" + part))
	}
	h.Write(raw)
	return [sha256.Size]byte(h.Sum(nil))
}

// change is command for the operations the contract gives no Idempotency-Key
// because repeating them is harmless: logout, ending one session, selecting
// the active organization. One transaction, the same audited refusal, nothing
// stored.
func (a *API) change(w http.ResponseWriter, r *http.Request, actor identity.Actor,
	fn func(ctx context.Context, tx pgx.Tx) (result, error),
) error {
	ctx := r.Context()
	var send idempotency.Response
	err := pg.InTx(ctx, a.pool, func(tx pgx.Tx) error {
		done, err := a.attempt(ctx, tx, r, actor, fn)
		send = done.live
		return err
	})
	if err != nil {
		return err
	}
	write(w, send)
	return nil
}

// attempt runs fn inside a savepoint. Success and refusal are both final
// outcomes and are stored. Only a failure of the system itself leaves nothing
// behind, so that the client may simply repeat the request.
func (a *API) attempt(ctx context.Context, tx pgx.Tx, r *http.Request, actor identity.Actor,
	fn func(context.Context, pgx.Tx) (result, error),
) (outcome, error) {
	savepoint, err := tx.Begin(ctx)
	if err != nil {
		return outcome{}, fmt.Errorf("open savepoint: %w", err)
	}
	res, fnErr := fn(ctx, savepoint)
	if fnErr == nil {
		if err := savepoint.Commit(ctx); err != nil {
			return outcome{}, fmt.Errorf("release savepoint: %w", err)
		}
		return encodeOutcome(r, res)
	}

	f := classify(fnErr)
	if f.status >= http.StatusInternalServerError {
		return outcome{}, fnErr // unchanged, so pg.InTx can see a deadlock and retry
	}
	if err := savepoint.Rollback(ctx); err != nil {
		return outcome{}, fmt.Errorf("roll back savepoint: %w", err)
	}
	// The change is undone; the refusal itself is recorded.
	refused := audit.Entry{
		Actor:   actor.Audit(),
		Action:  r.Pattern,
		Outcome: audit.Refused,
		Reason:  f.code,
		At:      a.now(),
	}
	if denied, ok := errors.AsType[*identity.DeniedError](fnErr); ok {
		refused.Outcome, refused.Reason = audit.Denied, denied.Reason
		refused.Target, refused.Decision = denied.Target, denied.Decision.Bytes()
	} else if stopped, ok := errors.AsType[*identity.RefusedError](fnErr); ok {
		refused.Target, refused.Decision = stopped.Target, stopped.Decision.Bytes()
	}
	if err := audit.Record(ctx, tx, refused); err != nil {
		return outcome{}, err
	}
	refusal := problem(r, f, fnErr)
	return outcome{live: refusal, keep: refusal}, nil
}

// encodeOutcome turns a result into the two responses of a finished attempt.
func encodeOutcome(r *http.Request, res result) (outcome, error) {
	if res.refuse != nil {
		refusal := problem(r, classify(res.refuse), res.refuse)
		return outcome{live: refusal, keep: refusal}, nil
	}
	body, err := encodeBody(res.body)
	if err != nil {
		return outcome{}, err
	}
	kept := body
	if res.replay != nil {
		if kept, err = encodeBody(res.replay); err != nil {
			return outcome{}, err
		}
	}
	live := make(map[string]string, len(res.header)+len(res.once))
	maps.Copy(live, res.header)
	maps.Copy(live, res.once)
	return outcome{
		live: idempotency.Response{Status: res.status, Header: live, Body: body},
		keep: idempotency.Response{Status: res.status, Header: res.header, Body: kept},
		ttl:  res.ttl,
	}, nil
}

// encodeBody returns the JSON of v, or nothing for a response without a body.
func encodeBody(v any) ([]byte, error) {
	if v == nil {
		return nil, nil
	}
	raw, err := json.Marshal(v)
	if err != nil {
		return nil, fmt.Errorf("encode response: %w", err)
	}
	return raw, nil
}
```

Consequences worth knowing:

- A transient condition (deadline, lock timeout, unknown commit) must classify as 5xx, or it would be stored as the permanent answer for that key.
- A refusal is audited by `attempt`, after the savepoint is rolled back. A use case therefore never writes its own "denied" audit row; it returns the error. A refusal by authorization is recorded as `denied` with the authorizer's reason, decision and target; any other refusal as `refused` with the problem code. A use case returns such a refusal through the decision that allowed the action, `allowed.Refuse(ErrNotActive)` (`go.md` G-18), and the entry then names that decision and its target too.
- `ttl` is for a response that stops being true early. The answer to a step-up challenge holds a provider address that works for five minutes, so its handler sets `ttl` to the challenge's lifetime; a repeat after that runs the command again.
- `once` headers exist only in the response to the request that did the work. A repeat of a command that rotated the session gets the stored body without a cookie; by then the old cookie no longer authenticates, so in practice the browser reaches the repeat only after signing in again.
- Every response that `a.command` writes, the first and each repeat, carries `Idempotency-Replayed`, `true` or `false`. A request answered before its attempt was stored carries none: one the edge refused (401, a CSRF 403, a missing key) and one that failed with a 5xx.
- `refuse` is for the rare use case that must keep a change while refusing: executing an approval whose target has changed retires the approval, and that must survive. Such a use case returns no error, so its savepoint commits; it writes the audit entry itself (`Decision.AuditRefusal`), and its handler sets `refuse` to the sentinel that names the refusal. Prefer a refusal that changes nothing.
- The hash covers the path and the `If-Match` value as well as the body. One key cannot be replayed against a different resource, nor against the same one with another precondition: both are `IDEMPOTENCY_KEY_REUSED_WITH_DIFFERENT_REQUEST`.

## 6. Decoding, responding, errors

```go
// file: (illustrative) cmd/api/internal/server/codec.go
package server

const maxBody = 16 << 10

// decode reads the body as one JSON object into a T and also returns the raw
// bytes, which the idempotency hash covers.
func decode[T any](w http.ResponseWriter, r *http.Request) (T, []byte, error) {
	var zero T
	mediaType, _, err := mime.ParseMediaType(r.Header.Get("Content-Type"))
	if err != nil || mediaType != "application/json" || encoded(r) {
		return zero, nil, errUnsupportedMediaType
	}
	raw, err := io.ReadAll(http.MaxBytesReader(w, r.Body, maxBody))
	if err != nil {
		if _, tooLarge := errors.AsType[*http.MaxBytesError](err); tooLarge {
			return zero, nil, errBodyTooLarge
		}
		return zero, nil, errMalformedBody
	}
	if !bytes.HasPrefix(bytes.TrimLeft(raw, " \t\r\n"), []byte("{")) {
		return zero, nil, errMalformedBody
	}
	var v T
	if err := json.Unmarshal(raw, &v, json.RejectUnknownMembers(true)); err != nil { // encoding/json/v2
		return zero, nil, fmt.Errorf("%w: %w", errMalformedBody, err)
	}
	return v, raw, nil
}

// encoded reports whether the body is compressed or otherwise transformed.
func encoded(r *http.Request) bool {
	enc := strings.TrimSpace(r.Header.Get("Content-Encoding"))
	return enc != "" && !strings.EqualFold(enc, "identity")
}

// respond encodes before it writes, so an encoding failure is still a clean 500.
func respond(w http.ResponseWriter, status int, body any) error {
	raw, err := json.Marshal(body)
	if err != nil {
		return fmt.Errorf("encode response: %w", err)
	}
	w.Header().Set("Content-Type", "application/json")
	w.Header().Set("Cache-Control", "no-store")
	w.WriteHeader(status)
	_, _ = w.Write(raw)
	return nil
}
```

`encoding/json/v2` already rejects duplicate names, invalid UTF-8 and trailing data, and matches field names case-sensitively. Do not add checks for those.

```go
// file: (illustrative) cmd/api/internal/server/errors.go
package server

type failure struct {
	status    int
	code      string
	title     string
	retryable bool
}

// failures is the complete list of refusals the API can give. An error that is
// not in it is a bug and is answered with 500.
var failures = []struct {
	err error
	failure
}{
	{errMalformedBody, failure{400, "REQUEST_MALFORMED", "Malformed request", false}},
	{errInvalidParameter, failure{400, "REQUEST_MALFORMED", "Malformed request", false}},
	{errInvalidBody, failure{422, "VALIDATION_FAILED", "Validation failed", false}},
	{errRouteNotFound, failure{404, "ROUTE_NOT_FOUND", "Not found", false}},
	{errMethodNotAllowed, failure{405, "METHOD_NOT_ALLOWED", "Method not allowed", false}},
	{identity.ErrUnauthenticated, failure{401, "AUTHENTICATION_REQUIRED", "Authentication required", false}},
	{transfer.ErrLimitExceeded, failure{422, "TRANSACTION_LIMIT_EXCEEDED", "Limit exceeded", false}},
	{transfer.ErrSourceNotActive, failure{423, "WALLET_FROZEN", "Wallet frozen", false}},
	{ledger.ErrInsufficientFunds, failure{422, "INSUFFICIENT_AVAILABLE_BALANCE", "Insufficient available balance", false}},
	{idempotency.ErrKeyReused, failure{409, "IDEMPOTENCY_KEY_REUSED_WITH_DIFFERENT_REQUEST", "Idempotency key reused", false}},
	{idempotency.ErrInProgress, failure{409, "IDEMPOTENCY_REQUEST_IN_PROGRESS", "Request in progress", true}},
	// … one line per sentinel, grouped by module
}

var (
	unavailable    = failure{503, "SERVICE_UNAVAILABLE", "Service unavailable", true}
	internal       = failure{500, "INTERNAL_ERROR", "Internal error", true}
	concealed      = failure{404, "NOT_FOUND_OR_CONCEALED", "Not found", false}
	notAuthorized  = failure{403, "ACTION_NOT_AUTHORIZED", "Action not authorized", false}
	stepUpRequired = failure{403, "STEP_UP_REQUIRED", "Additional verification required", false}
)

func classify(err error) failure {
	if denied, ok := errors.AsType[*identity.DeniedError](err); ok {
		switch {
		case denied.Concealed:
			return concealed
		case denied.Reason == identity.ReasonStepUpRequired:
			return stepUpRequired
		}
		return notAuthorized
	}
	for _, f := range failures {
		if errors.Is(err, f.err) {
			return f.failure
		}
	}
	if errors.Is(err, context.DeadlineExceeded) || errors.Is(err, pg.ErrCommitUnknown) ||
		pg.IsLockTimeout(err) || pg.IsRetryable(err) {
		return unavailable
	}
	return internal
}

// fail writes the problem document for err and, for failures that are ours,
// the one log line that explains it.
func (a *API) fail(w http.ResponseWriter, r *http.Request, err error) {
	if errors.Is(r.Context().Err(), context.Canceled) {
		return // the client has gone
	}
	f := classify(err)
	if f.status >= http.StatusInternalServerError {
		state, constraint := pg.SQLState(err)
		a.log.ErrorContext(r.Context(), "request failed",
			"code", f.code, "error", pg.Redact(err), "sqlstate", state, "constraint", constraint)
	}
	write(w, problem(r, f, err))
}

// write sends a response that command, change or fail built, or that a repeat
// found stored.
func write(w http.ResponseWriter, resp idempotency.Response) {
	h := w.Header()
	for name, value := range resp.Header {
		h.Set(name, value)
	}
	h.Set("Cache-Control", "no-store")
	if len(resp.Body) > 0 {
		kind := "application/json"
		if resp.Status >= http.StatusBadRequest {
			kind = "application/problem+json"
		}
		h.Set("Content-Type", kind)
	}
	w.WriteHeader(resp.Status)
	_, _ = w.Write(resp.Body)
}

// problemDocument is the application/problem+json body.
type problemDocument struct {
	Type          string         `json:"type"`
	Title         string         `json:"title"`
	Status        int            `json:"status"`
	Code          string         `json:"code"`
	RequestID     string         `json:"request_id"`
	CorrelationID string         `json:"correlation_id,omitzero"`
	Retryable     bool           `json:"retryable"`
	Errors        []problemField `json:"errors,omitzero"`
}

type problemField struct {
	Pointer   string `json:"pointer,omitzero"`
	Parameter string `json:"parameter,omitzero"`
	Reason    string `json:"reason"`
}

// problem builds the response for a refusal. It says where a request was
// wrong, never why: the contract says what each member accepts.
func problem(r *http.Request, f failure, err error) idempotency.Response {
	scope, _ := logx.ScopeFrom(r.Context())
	doc := problemDocument{
		Type:  "https://atlas.example/problems/" + strings.ReplaceAll(strings.ToLower(f.code), "_", "-"),
		Title: f.title, Status: f.status, Code: f.code,
		RequestID: scope.RequestID, CorrelationID: scope.CorrelationID, Retryable: f.retryable,
	}
	if field, ok := errors.AsType[*fieldError](err); ok {
		doc.Errors = []problemField{{Pointer: field.pointer, Parameter: field.parameter, Reason: "invalid"}}
	}
	var header map[string]string
	if denied, ok := errors.AsType[*identity.DeniedError](err); ok {
		header = map[string]string{"X-Authorization-Decision-Id": denied.Decision.String()}
	}
	body, _ := json.Marshal(doc) // strings, numbers and booleans: it cannot fail
	return idempotency.Response{Status: f.status, Header: header, Body: body}
}
```

A refusal by authorization is not in the `failures` table: `classify` reads it from the `*identity.DeniedError` itself, so that a concealed refusal and a missing resource are the same 404. `type` is always derived from the code; six legacy handlers used a different last segment (`precondition-failed`, `idempotency-conflict` and others), and each takes the derived form when its operation is converted. Clients key on `code`, which the contract enumerates. `pg.Redact` (`go.md` §8) returns the wrap text of `err` with the PostgreSQL server message removed.

`idempotency.ErrInProgress` is raised by `Begin`, before `attempt`, so it is never stored even though its status is 409.

`INTERNAL_ERROR` is retryable, as the error catalogue says: a command that failed this way stored nothing, so the same key may be sent again.

## 7. What a handler test must show

Handler tests run the real `API.Handler()` against a real database (see [testing.md](testing.md)). For each operation:

1. the success response validates against the contract;
2. each documented error validates against the contract and carries the documented code;
3. the wrong principal, the wrong tenant and insufficient assurance each get the documented refusal;
4. same key and same body twice → one effect, identical bytes back;
5. same key and a different body → `IDEMPOTENCY_KEY_REUSED_WITH_DIFFERENT_REQUEST`, no effect;
6. the access-log line for the request exists and carries the route pattern, not the path.

## 8. Parameters, field errors and pages

```go
// file: (illustrative) cmd/api/internal/server/request.go
package server

var (
	errInvalidBody      = errors.New("request body breaks a documented rule") // 422 VALIDATION_FAILED
	errInvalidParameter = errors.New("path or query parameter is malformed")  // 400 REQUEST_MALFORMED
)

// fieldError names the member or parameter a request got wrong. problem
// copies it into the "errors" member of the problem document.
type fieldError struct {
	kind      error  // errInvalidBody or errInvalidParameter
	pointer   string // JSON pointer into the body, e.g. "/destination/wallet_id"
	parameter string // name of a path or query parameter
}

func (e *fieldError) Error() string { return e.kind.Error() + ": " + e.pointer + e.parameter }
func (e *fieldError) Unwrap() error { return e.kind }

// invalidField reports a body member that is missing or out of range. path is
// the member's path inside the body, segments joined by "/".
func invalidField(path string) error {
	return &fieldError{kind: errInvalidBody, pointer: "/" + path}
}

// invalidParameter reports a path or query parameter that cannot be read.
func invalidParameter(name string) error {
	return &fieldError{kind: errInvalidParameter, parameter: name}
}

// pathID reads the identifier in a path segment into dst, which is a pointer
// to an id.ID of the kind the route expects.
func pathID(r *http.Request, name string, dst encoding.TextUnmarshaler) error {
	if err := dst.UnmarshalText([]byte(r.PathValue(name))); err != nil {
		return invalidParameter(name)
	}
	return nil
}

// label reports whether s is lo to hi characters long and holds no control
// or text-reordering character. Every free-text member a person typed is
// checked with it before it is stored.
func label(s string, lo, hi int) bool {
	if n := utf8.RuneCountInString(s); n < lo || n > hi {
		return false
	}
	return !strings.ContainsFunc(s, func(r rune) bool {
		return unicode.IsControl(r) || unicode.Is(unicode.Bidi_Control, r)
	})
}

// strict refuses what an operation does not declare: a query parameter that
// is not in its list or is sent twice, and a body on a GET or DELETE.
func strict(method string, query []string, h handler) handler {
	return func(w http.ResponseWriter, r *http.Request) error {
		params, err := url.ParseQuery(r.URL.RawQuery)
		if err != nil {
			return errInvalidParameter
		}
		for name, values := range params {
			if len(values) != 1 || !slices.Contains(query, name) {
				return errInvalidParameter
			}
		}
		if method == http.MethodGet || method == http.MethodDelete {
			if err := noBody(r); err != nil {
				return err
			}
		}
		return h(w, r)
	}
}

// noBody is the decode step of an operation that takes no body.
func noBody(r *http.Request) error {
	if r.ContentLength != 0 {
		return errMalformedBody
	}
	return nil
}
```

`strict` answers without naming the parameter: the name came from the client, and nothing a client chose is echoed back. One more helper joins `request.go` with the first operation that declares the header (R4-4):

```go
// file: (illustrative) cmd/api/internal/server/request.go, continued

// statedPurpose reads X-Atlas-Purpose on an operation whose contract declares
// it. It refuses only what is not a purpose at all; whether the purpose is
// acceptable for the permission is the authorizer's answer.
func statedPurpose(r *http.Request) (string, error) {
	values := r.Header.Values("X-Atlas-Purpose")
	switch {
	case len(values) == 0:
		return identity.PurposeSelfService, nil
	case len(values) == 1 && identity.KnownPurpose(values[0]):
		return values[0], nil
	}
	return "", invalidParameter("X-Atlas-Purpose")
}
```

```go
// file: (illustrative) cmd/api/internal/server/page.go
package server

const (
	defaultPageSize = 25
	maxPageSize     = 100
)

// pageRequest is where a list page starts and how long it is.
type pageRequest struct {
	after string // key of the last item the client has seen; "" for the first page
	size  int
}

// pageInfo is the "page" member of every list response. Its zero value says
// that nothing follows.
type pageInfo struct {
	NextCursor *string `json:"next_cursor"`
	HasMore    bool    `json:"has_more"`
}

// readPage reads page_size and cursor. A parameter that is present and empty
// is refused, not treated as absent.
func readPage(r *http.Request) (pageRequest, error) {
	q := r.URL.Query()
	p := pageRequest{size: defaultPageSize}
	if q.Has("page_size") {
		n, err := strconv.Atoi(q.Get("page_size"))
		if err != nil || n < 1 || n > maxPageSize {
			return pageRequest{}, invalidParameter("page_size")
		}
		p.size = n
	}
	if q.Has("cursor") {
		key, err := base64.RawURLEncoding.DecodeString(q.Get("cursor"))
		if err != nil || len(key) == 0 {
			return pageRequest{}, invalidParameter("cursor")
		}
		p.after = string(key)
	}
	return p, nil
}

// nextPage says that more follows the item whose key is given.
func nextPage(key string) pageInfo {
	cursor := base64.RawURLEncoding.EncodeToString([]byte(key))
	return pageInfo{NextCursor: &cursor, HasMore: true}
}
```

A list handler, whole:

```go
// file: (illustrative) cmd/api/internal/server/transfers.go, continued
package server

type transferPage struct {
	Data []transferResponse `json:"data"`
	Page pageInfo           `json:"page"`
}

func (a *API) listTransfers(w http.ResponseWriter, r *http.Request, actor identity.Actor) error {
	page, err := readPage(r)
	if err != nil {
		return err
	}
	query := r.URL.Query()
	q := transfer.List{Limit: page.size + 1, Reference: query.Get("client_reference")}
	if query.Has("client_reference") && !label(q.Reference, 1, 100) {
		return invalidParameter("client_reference")
	}
	if page.after != "" {
		if err := q.Before.UnmarshalText([]byte(page.after)); err != nil {
			return invalidParameter("cursor")
		}
	}
	found, err := a.transfers.List(r.Context(), a.pool, actor, q)
	if err != nil {
		return err
	}
	body := transferPage{}
	if len(found) > page.size { // the extra row only says that more exist
		found = found[:page.size]
		body.Page = nextPage(found[page.size-1].ID.String())
	}
	body.Data = make([]transferResponse, len(found))
	for i, t := range found {
		body.Data[i] = toTransferResponse(t)
	}
	return respond(w, http.StatusOK, body)
}
```

How a list is built:

- **The use case knows nothing about pages.** Its query struct carries the key to start before (the zero value means from the newest) and a limit; it returns a slice. `List(ctx, db, actor, q List) ([]Transfer, error)`.
- **The handler asks for one row more than the page.** If it gets it, more exist: it drops the extra row and gives the key of the last row it keeps to `nextPage`. Otherwise `page` stays at its zero value, which encodes as `{"next_cursor": null, "has_more": false}`. An empty list is `"data": []`.
- **The key is unique and indexed,** and the query is `WHERE … AND key < $n ORDER BY key DESC LIMIT $m`, so a page costs the same however deep it is. An identifier is its text form; a sequence number is written as twenty digits with leading zeros, so every cursor is at least sixteen characters, as the contract requires.
- **A cursor is a position, not a permission.** It is not signed: it can only move the caller within rows the query already restricts to them. It is base64url so that clients do not learn to read it. A cursor that decodes but does not parse as the key is `invalidParameter("cursor")`.
- **A filter is a documented query parameter,** read in the handler, checked like a body member, and passed in the query struct. A parameter the operation does not declare never reaches the handler: `strict` refuses it (H-7). A declared one that cannot be read, or that is present and empty, is 400 naming the parameter.
- **A list that cannot grow past one page** (an organization's wallets) takes no `page_size` or `cursor` and still answers with `page` at its zero value, so every list has one shape.

# Frontend house rules

Target: React 19, TypeScript 7 strict, Bun as package manager, bundler, test runner and server. Base style: `.agents/skills/clean-typescript/SKILL.md` and `.agents/skills/vercel-react-best-practices/SKILL.md`. Where this file is more specific, this file wins.

The browser is an untrusted client. It renders what the API returns and asks the API to do things. It enforces nothing: every permission check in the UI is presentation, and the server decides.

## 1. Rules

- **F-1 Function components and hooks, and no `class` anywhere** (`DECISIONS.md` 7.1). `src/structure.test.ts` fails if a file under `src/` declares one. The two things a class is usually reached for are done without it. An error from the API is a plain `Error` that `apiError` gives its members and `isApiError` recognises (§3): never `instanceof`. A failure while rendering is caught at the root (`src/app/root.tsx`), because React offers an error boundary only as a class. So no part of the screen can fail alone: a component draws its own error state for what it can foresee (F-9), and what it cannot foresee takes the page down to the failure page.
- **F-2 No secrets or tokens in the browser.** Authentication is the `__Host-` session cookie, which JavaScript cannot read. Nothing sensitive goes into `localStorage`, `sessionStorage`, the URL or a log.
- **F-3 Types come from the contract.** `src/generated/openapi.ts` is produced by `task contracts` and never edited. Hand-written types that restate a schema are deleted in favour of `components["schemas"]["Wallet"]`.
- **F-4 One API client** (`src/api/client.ts`). Components never call `fetch`. The client sends credentials, the CSRF token on unsafe methods and the `Idempotency-Key` it is given, and turns any non-2xx response into an `ApiError` carrying the problem document's `code`, `status`, `request_id`, `retryable` and field errors, and `recorded`: whether the API stored this answer under the request's idempotency key (the response carried `Idempotency-Replayed`). A request that gets no answer, gets none within 30 seconds, or gets one whose body cannot be read, is an `ApiError` too: status 0, code `RESPONSE_LOST`, retryable. `retryable` therefore means one thing everywhere: send the same request again, with the same idempotency key. Every operation whose contract takes an `Idempotency-Key` is given one.
- **F-5 Server state lives in TanStack Query.** No `useEffect` that fetches. A query key is built by one function per resource (`walletKeys.detail(id)`), and all of them are in `src/api/keys.ts`. A mutation generates its idempotency key once, when the user submits, and reuses it on retry. Who is signed in is one query, read and acted on in `src/app/principal.ts`: nothing else calls `GET /v1/me`, and nothing but the root's failure handler (`src/app/root.tsx`) empties the whole cache, because `queryClient.clear()` would take that query from under the shell that has it mounted.
- **F-6 Client state is local.** `useState` beside the component that owns it; the URL for anything a reload should keep. No global store. Two exceptions are named, both in memory only. `src/app/principal.ts` remembers whom the API last named as signed in, because that must outlive the cache a security boundary empties. `src/features/transfers/standing.ts` (P3-5) keeps the transfers a page has sent and not yet shown the end of, because they must outlive the form that sent them.
- **F-7 Money is never a `number`.** Amounts are the API's decimal strings of minor units. `src/money.ts` (§3) turns one into a `Minor`, a branded `bigint`, so the compiler refuses to mix it with a `number`; `formatMoney(amount, currency)` shows it and `parseAmount(text, currency)` reads what a person typed. Under `src/features` and `src/routes` the linter refuses `Number`, `parseFloat` and `parseInt`.
- **F-8 Branch on `code`, never on message text or status alone.** Unknown codes fall through to a generic message that shows the `request_id`. The same holds for every enumeration a response carries, because the API may add a value to one (`http.md` H-15): a status, a role or an action type the screen does not know is shown as the API sent it, and a `switch` over one has a `default`.
- **F-9 Every async surface has four states** — loading, empty, error, ready — and each is rendered deliberately. While a mutation is pending its button says so, carries `aria-disabled="true"`, and its handler returns without sending. It does not get the `disabled` attribute: a button that is disabled while it holds the focus loses it, and a dialog that the answer opens then has nothing to give the focus back to. `disabled` is for a control that this screen never offers. The server's idempotency is what prevents a double effect.
- **F-10 Semantics before styling.** Buttons are `<button>`, navigation is `<a>`, dialogs are the native `<dialog>` opened with `showModal()`, every input has a `<label>`. A control that cannot be reached and operated by keyboard is a bug.
- **F-11 One route, one folder; one feature, one folder.** `src/routes/<route>/page.tsx` is the page a path shows. `src/features/<feature>/` holds one feature's components, its `queries.ts` and its tests, and is used by every page that shows the feature. `src/ui/` holds presentational pieces that know nothing about the API, and gains one only when a second feature needs it. File names are lower-case with hyphens (`wallet-list.tsx` exports `WalletList`); a test sits beside its file (`wallet-list.test.tsx`). A component file past about 200 lines is split.
- **F-12 Lint and format with Biome,** types with `tsc --noEmit`, both in `task check`. No ESLint, no Prettier.
- **F-13 Dependencies are few and named.** Allowed today: `react`, `react-dom`, `@tanstack/react-query`. Adding one needs a line in the work package saying what it replaces.

## 2. Layout

```
apps/web/
  public/               index.html (the build's entry), styles.css
  src/
    main.tsx            entry: reads the configuration, makes the query client, mounts the app (app/root.tsx)
    server.ts           the static server: serves dist/ and /runtime-config.json
    app/                root (mount, and what a render failure does), failure page, shell, route table, principal (who is signed in), security boundary
    api/                client.ts, error.ts, operations.ts, keys.ts, query.ts
    generated/          openapi.ts (generated)
    routes/<route>/     page.tsx
    features/<feature>/ components, queries.ts, tests
    ui/                 shared presentational components
    money.ts
    structure.test.ts   F-1
  test/                 dom.ts and setup.ts (the DOM for tests), fixtures/
  e2e/                  browser journeys and run.ts, which starts the stack for them
```

## 3. The client

```ts
// src/api/error.ts

/** One member or parameter the server refused, as the problem document names it. */
export type FieldError = { pointer?: string; parameter?: string; reason: string };

/**
 * A request the API refused, or one whose answer never came. It is a plain
 * Error with these members, not a class of its own (F-1): recognise one with
 * isApiError, never with instanceof.
 */
export type ApiError = Error & {
  readonly name: "ApiError";
  readonly status: number;
  readonly code: string;
  readonly requestId: string;
  readonly retryable: boolean;
  readonly fields: readonly FieldError[];
  /** The API stored this answer under the request's Idempotency-Key: a repeat of the request gets it again. */
  readonly recorded: boolean;
};

/** Makes the error for one refused or unanswered request. Its message is the code. */
export function apiError(
  status: number,
  code: string,
  requestId: string,
  retryable: boolean,
  fields: readonly FieldError[] = [],
  recorded = false,
): ApiError {
  const members = { name: "ApiError" as const, status, code, requestId, retryable, fields, recorded };
  return Object.assign(new Error(code), members);
}

/** Reports whether value is an error that apiError made. */
export function isApiError(value: unknown): value is ApiError {
  return value instanceof Error && value.name === "ApiError";
}
```

`instanceof Error` is the one `instanceof` in this file and it asks about the platform's own type. Nothing else gives an error the name `ApiError`, which is how the platform itself tells its errors apart (`AbortError`, `TimeoutError`).

```ts
// src/api/client.ts
import { apiError, type FieldError } from "./error";

type Options = {
  signal?: AbortSignal;
  idempotencyKey?: string;
  ifMatch?: string;
  purpose?: string;
  body?: unknown;
  /** Sent in place of the session's present CSRF token: see sessionToken. */
  csrfToken?: string;
};

let apiOrigin = "";
// How long a request may go unanswered, in milliseconds.
let patience = 30_000;
// The CSRF token lives in this variable and nowhere else: not in storage, not in the URL.
let csrfToken = "";

/**
 * Tells the client where the API is. main.tsx calls it once, before the first
 * request. The limit is three times what the API allows itself for a request,
 * so the API's own answer normally comes first; a test passes a shorter one.
 */
export function configure(origin: string, limit = 30_000): void {
  apiOrigin = origin.replace(/\/$/, "");
  patience = limit;
}

/** Forgets the session's CSRF token: on sign-out, and when another tab reports one. */
export function forgetSession(): void {
  csrfToken = "";
}

/**
 * The CSRF token of the session as it is now. A form that may have to repeat
 * a payment keeps the token it first sent with and sends every repeat with
 * that one (Options.csrfToken), so the API refuses the repeat in every
 * session but the one that sent the payment.
 */
export function sessionToken(): string {
  return csrfToken;
}

/** Where the browser goes to sign in. It is a link to follow, not a request the client makes. */
export function loginURL(population: "customer" | "merchant" | "workforce", returnTo: string): string {
  const query = new URLSearchParams({ population, return_to: returnTo });
  return `${apiOrigin}/v1/auth/login?${query.toString()}`;
}

export async function api<T>(method: string, path: string, options: Options = {}): Promise<T> {
  const read = method === "GET" || method === "HEAD";
  const token = options.csrfToken ?? csrfToken;
  if (!read && token === "") throw apiError(0, "CSRF_TOKEN_UNAVAILABLE", "", false);

  const headers = new Headers({ Accept: "application/json" });
  if (options.body !== undefined) headers.set("Content-Type", "application/json");
  if (!read) headers.set("X-Atlas-CSRF-Token", token);
  if (options.idempotencyKey) headers.set("Idempotency-Key", options.idempotencyKey);
  if (options.ifMatch) headers.set("If-Match", options.ifMatch);
  if (options.purpose) headers.set("X-Atlas-Purpose", options.purpose);

  // A request still unanswered at the limit is given up. It may have been
  // carried out all the same, so it ends below as a lost response.
  const limit = AbortSignal.timeout(patience);
  let response: Response;
  let body: unknown;
  try {
    response = await fetch(apiOrigin + path, {
      method,
      headers,
      credentials: "include",
      cache: "no-store",
      signal: options.signal ? AbortSignal.any([options.signal, limit]) : limit,
      body: options.body === undefined ? null : JSON.stringify(options.body),
    });
    const token = response.headers.get("X-Atlas-CSRF-Token");
    if (token) csrfToken = token;
    if (response.status === 401) csrfToken = "";
    // fetch resolves when the headers arrive. The body is read here, inside
    // the same guard, because a connection can still drop while it arrives.
    body = await content(response);
  } catch (cause) {
    if (options.signal?.aborted) throw cause;
    // Nothing came back, or what came back could not be read. Either way the
    // request may have been carried out. Repeating it with the same
    // Idempotency-Key is safe, which is why this is retryable.
    throw apiError(0, "RESPONSE_LOST", "", true);
  }

  if (response.ok) return body as T;
  const problem = (typeof body === "object" && body !== null ? body : {}) as Record<string, unknown>;
  const code = typeof problem.code === "string" ? problem.code : undefined;
  throw apiError(
    response.status,
    code ?? "UNKNOWN",
    typeof problem.request_id === "string" ? problem.request_id : "",
    // A failure that is not in the API's own form (a proxy's 502) says nothing
    // about the request, so a server failure of that kind is retryable too.
    code === undefined ? response.status >= 500 : problem.retryable === true,
    fieldErrors(problem.errors),
    // Only an answer the API stored under the request's key carries this header.
    response.headers.has("Idempotency-Replayed"),
  );
}

// content reads what a response carries: JSON for a success, a problem
// document for a refusal, nothing for a 204 or for a refusal in another form.
// It throws when the body is cut off, does not parse, or is a success that is
// not JSON: in each case the caller cannot tell what happened.
async function content(response: Response): Promise<unknown> {
  if (response.status === 204) return undefined;
  const type = response.headers.get("Content-Type") ?? "";
  if (response.ok && !type.includes("application/json")) throw new TypeError("a success that is not JSON");
  if (!response.ok && !type.includes("application/problem+json")) return undefined;
  return await response.json();
}

// fieldErrors keeps the entries of a problem document's "errors" that have the
// documented shape and drops anything else.
function fieldErrors(value: unknown): FieldError[] {
  if (!Array.isArray(value)) return [];
  return value.flatMap((entry) => {
    if (typeof entry !== "object" || entry === null) return [];
    const { pointer, parameter, reason } = entry as Record<string, unknown>;
    if (typeof reason !== "string") return [];
    return [
      {
        reason,
        ...(typeof pointer === "string" ? { pointer } : {}),
        ...(typeof parameter === "string" ? { parameter } : {}),
      },
    ];
  });
}
```

The single `as T` is the boundary: the server's responses are validated against the same contract in its own test suite, so the client trusts the shape and checks only the envelope.

A form that sends a command keeps its idempotency key for as long as it does not know what the command did, and offers the same request again. A `retryable` error is exactly that case. A form that moves money goes further, because there a second key is a second payment. Three things follow.

- **The key is not the form's to lose.** It is kept outside the component, with the body, with the CSRF token of the session that sent it, and with the answer once there is one, a refusal included. It goes only when the transfer has an end the person has seen. A component is rendered again whenever the session changes under it: a key in `useState` would be gone without a word, and so would a refusal that lived only in the mutation's `error`.
- **Only two answers are such an end:** a success, and a refusal in the API's own form that either answers the first request or carries `recorded`. A lost answer, a 5xx, an answer that is not a problem document (code `UNKNOWN`) and a repeat that was refused before it ran (a malformed request, a CSRF refusal) say nothing about the first request.
- **Every repeat carries the token the first request carried** (`Options.csrfToken`), never the session's present one. A key counts only for the person and organization that used it, and the page cannot know which session a later request will run in. The API can: it runs the repeat only in the session that sent the payment, under the key it was sent with, and refuses it everywhere else before the command runs. A repeat refused with `CSRF_VALIDATION_FAILED` can therefore never succeed, and the form stops offering it.
- **An unknown outcome is never dropped in silence.** While one stands, the browser asks before the page is left, **Sign out** asks first, and when the session ends by itself the signed-out page says that a payment was not confirmed.

The only other way to a new key is the person asking for one, after being told that the first request may have gone through and after the API has been asked again, at that moment, what it has under the payment's reference. P3-5's transfer form is the worked example and its `standing.ts` is the pattern; a second form that moves money shares that module instead of copying it. Throwing the key away after a lost response is how one click becomes two transfers.

Wrap `api` in one typed function per operation, using `paths` for request and response types; components import those functions, not `api`.

The CSRF token arrives in the `X-Atlas-CSRF-Token` header of `GET /v1/me` and of every response that starts a new session, so the app reads `/v1/me` before it shows anything that can send a command. `main.tsx` calls `configure` with the `apiOrigin` it read from `/runtime-config.json`.

```ts
// src/money.ts

/** An amount in minor units (kobo, cents). Never a number. */
export type Minor = bigint & { readonly __minor: true };

// How many minor units make one major unit, as a power of ten. A currency
// that is not here cannot be shown or entered.
const exponents: Readonly<Record<string, number>> = { NGN: 2, USD: 2 };

function exponentOf(currency: string): number {
  const exponent = exponents[currency];
  if (exponent === undefined) throw new Error(`unknown currency ${currency}`);
  return exponent;
}

/** Reads the API's amount string. It throws on anything else, because the API sent it. */
export function parseMinor(text: string): Minor {
  if (!/^-?(0|[1-9][0-9]*)$/.test(text)) throw new Error("not an amount in minor units");
  return BigInt(text) as Minor;
}

/** Shows an amount for people: "NGN 1,500.50", "-USD 0.05". */
export function formatMoney(amount: Minor, currency: string): string {
  const exponent = exponentOf(currency);
  const digits = (amount < 0n ? -amount : amount).toString().padStart(exponent + 1, "0");
  const whole = digits.slice(0, digits.length - exponent).replace(/\B(?=(\d{3})+(?!\d))/g, ",");
  const fraction = exponent === 0 ? "" : `.${digits.slice(-exponent)}`;
  return `${amount < 0n ? "-" : ""}${currency} ${whole}${fraction}`;
}

/**
 * Reads what a person typed ("1500", "1,500.50") as minor units, or returns
 * null. It accepts no sign, no exponent form and no more decimals than the
 * currency has.
 */
export function parseAmount(text: string, currency: string): Minor | null {
  const exponent = exponentOf(currency);
  const match = /^(0|[1-9][0-9]{0,2}(?:,[0-9]{3})+|[1-9][0-9]*)(?:\.([0-9]+))?$/.exec(text.trim());
  if (!match) return null;
  const [, whole = "", fraction = ""] = match;
  if (fraction.length > exponent) return null;
  return BigInt(whole.replaceAll(",", "") + fraction.padEnd(exponent, "0")) as Minor;
}
```

An amount is shown with its currency code, never a symbol: `$` names several currencies and the code names one. `money.ts` is created by the first screen that shows an amount (P2-2: `Minor`, `parseMinor`, `formatMoney`) and gains `parseAmount` with the first form that takes one (P3-5).

```ts
// src/api/keys.ts

// The key of the one query every page has: who is signed in.
export const principalKeys = {
  me: ["me"] as const,
};

// Every key of a resource begins with the resource's `all`, so one
// invalidation of walletKeys.all reaches everything read about wallets.
export const walletKeys = {
  all: ["wallets"] as const,
  detail: (id: string) => ["wallets", id] as const,
  history: (id: string) => ["wallets", id, "history"] as const,
};
```

A package adds the builders it is the first to use: R5-3 writes `principalKeys`, P2-2 writes `all` and `detail` of `walletKeys`, P3-5 adds `history`. A feature's `queries.ts` imports its keys from this file and declares none of its own, so no key has two homes.

```ts
// src/features/wallets/queries.ts
export function useWallet(id: string) {
  return useQuery({
    queryKey: walletKeys.detail(id),
    queryFn: ({ signal }) => getWallet(id, { signal }),
  });
}
```

The hook of an ordinary command, and the hook of the command that moves money:

```ts
// src/features/organizations/queries.ts
type Invitation = components["schemas"]["CreateOrganizationInvitationRequest"];

export function useInviteMember(organization: string) {
  const queryClient = useQueryClient();
  return useMutation({
    // The key is made once, when the person submits, and travels with the
    // variables, so sending the same variables again repeats the same request.
    mutationFn: (input: { key: string; body: Invitation }) =>
      createOrganizationInvitation(organization, input.body, { idempotencyKey: input.key }),
    // Returned, so the button stays pending until the list shows the invitation.
    onSuccess: () => queryClient.invalidateQueries({ queryKey: memberKeys.all }),
  });
}
```

```ts
// src/features/transfers/queries.ts
export function useSendTransfer() {
  const queryClient = useQueryClient();
  return useMutation({
    // send (standing.ts, P3-5) records where the transfer stands itself, so
    // the answer is kept even if the form has left the page when it comes.
    mutationFn: send,
    // After an error too: a lost answer may hide a transfer that was made.
    // Not returned: a returned promise would keep the mutation pending, and
    // the form's button inert, until every wallet read had ended.
    onSettled: () => {
      void queryClient.invalidateQueries({ queryKey: walletKeys.all });
    },
  });
}
```

## 4. Tests

| Kind | Tool | What it shows |
|---|---|---|
| Unit | `bun test` | `money.ts`, key builders, the client's error mapping, `server.ts` started on a free port against `test/fixtures/dist` |
| Component | `bun test` with Testing Library and happy-dom | a page renders its four states and submits what the user entered; the network is replaced at `fetch` with responses shaped by the generated types. happy-dom has no top layer, so what a browser does for a modal dialog (focus, Escape, the inert page behind) is asserted end to end, not here |
| End to end | browser against the real stack | a person signs in through the real identity provider and completes a journey; nothing is stubbed |

An end-to-end test never intercepts `/v1/**`. If a journey cannot be reached without stubbing the API, the journey is not built yet.

Query tests assert what the user sees (`getByRole`, `getByLabelText`), not component internals.

Three modules keep state in memory, and one run shares every module between its test files. A test file that touches one puts it back in `afterEach`: `forgetSession()` for `client.ts`, the function `connect` returned for `principal.ts`, and `forgetPerson("")` for `standing.ts`. A test file that renders with a query client makes its own (`newQueryClient()`), so no test reads what another cached.

## 5. What not to build

- a client-side permission system that hides what the server would allow or shows what it would refuse;
- optimistic updates for money (show pending, then the server's answer);
- a design system before a third screen needs the same component;
- charts, themes, animations, offline support.

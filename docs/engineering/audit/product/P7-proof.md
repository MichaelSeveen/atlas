# P7 · Proof

Nothing here is a feature. P7 drives the system P1 to P6 built, over the network and at size, breaks it in ten named ways, checks what is left, and writes down what came out beside the command that produced it. A sentence in the README that no test and no command supports is deleted, or it fails the build.

**Needs** P1 to P6 merged ([P4](P4-payouts.md), [P5](P5-settlement.md), [P6](P6-operations.md)), and [P3-6](P3-transfers.md), whose measurement P7-1 repeats at full size over the network. P7-2, P7-3, P7-4 and P7-5 need P7-1. P7-6 needs all of them.

Six slices, one pull request each:

| Slice | Delivers | Operations |
|---|---|---|
| **P7-1** Load | a load generator with a constant arrival rate, a dataset made through the ledger, sessions for it, the server's own numbers | none |
| **P7-2** Hot rows | what the accounts every payout touches cost, and what one busy wallet costs; shards if the rule says so | none |
| **P7-3** Verification at size | `verify` at 1 and 10 million postings, and at 100 million where the disk allows it; if the rule says so, the scheduled verification covers the whole ledger in pieces | none |
| **P7-4** Failure drills | ten drills, each one command: kill, restore, cut off, exhaust | none |
| **P7-5** Signed verification report | LED-034: a signed report of a verification every day, kept in a chain in the database; a command that names the first break; a copy anyone can check | none |
| **P7-6** The write-up | the public claims with their evidence, what is not claimed, the demo script, the test that keeps the README true | none |

No operation, schema, error code or event of the contract changes in this package, with one possible exception named in P7-1 (a bet).

---

## 1. Requirements

"Measured" means that the slice gives the command and the place the number goes. This document holds no result. Where the PRD names a target, the target is quoted as something to measure against.

| Requirement | Met by | Proven by |
|---|---|---|
| REL-001 critical journeys and invariants | the workloads of P7-1 are the journeys; the invariants are what `dbctl verify` and the drill's reconciliation check | P7-1, P7-4 |
| REL-002 SLO targets and error-budget policy | the PRD's targets are printed beside the measured values in `PERFORMANCE.md`. There is no error budget: a budget needs users and time | P7-6 |
| REL-003 every asynchronous state has a watchdog, a retry, a dead letter and an operator's path | outbox retry and quarantine (R2-8), the inquiry loop ([P4-6](P4-payouts.md)), the case for an aged unknown payout (P6-8) | P7-4 drill 2; for the case, `TestAnAgedPayoutOpensOneCase` (P6-8), because no drill waits long enough to open one |
| REL-004 dependency outages and crashes | drills 1, 2, 4, 5, 6, 8 | P7-4 |
| REL-005 no accepted financial command is silently lost | every transfer a client was told about is looked up after the outage | P7-4 drills 4, 5, 6, 8, 9 |
| REL-006 duplicate processing has no duplicate effect | the same key sent twice after a crash; a message delivered again after a crash | P7-4 drills 1, 2, 3 |
| DR-001 automated encrypted backups and PITR logs | base backup and archived log exist (R2-2). Not encrypted and not scheduled: not claimed (`DECISIONS.md` 10.4) | `task db:drill` |
| DR-002 object storage versioning, immutability, inventory | not claimed: objects are not in the backup (P5-0) | — |
| DR-003 rebuild from source | `task up` from a clean clone, timed once | P7-4, "Rebuild" |
| DR-004 isolated restore to a chosen time | drill 3; the weekly `db:drill` | P7-4 drill 3 |
| DR-005 reconcile journals, balances, holds, idempotency, inbox and outbox, objects, manifests, reports | `reconcile`, the end of every drill, which ends in `dbctl verify`, `dbctl audit verify --all`, `dbctl reports verify` (from P7-5 on) and `dbctl statements verify`. There is no inbox: a consumer is keyed by its effect | P7-4 |
| DR-006 measured RPO and RTO | drill 3 prints each stage | P7-4 drill 3 |
| DR-007 failed-migration exercise | drill 7 | P7-4 drill 7 |
| PERF-001 workload model | §P7-1, "Workloads" | P7-1 |
| PERF-002 benchmark command acceptance, posting, reads, lists, webhooks, import, matching, reports | the workloads `transfers-*`, `payouts`, `reads`, `mixed`, `import`, `statement`; posting alone is P1-1's benchmark. Webhooks do not exist | P7-1 |
| PERF-003 percentiles, throughput, errors, CPU, memory, locks, pool, queue lag, invariants | the report block; `task perf:*` ends with `dbctl verify` | P7-1 |
| PERF-004 cold and warm cache; small and representative dataset | "Running it", points 3 and 5 | P7-1 |
| PERF-005 a benchmark bypasses nothing | every request carries a session, a CSRF token and a key; the dataset is posted by the ledger | P7-1 tests 7, 9 |
| PERF-006 publish hardware, limits and configuration | the head of every report block; `-machine` is required | P7-1 test 5 |
| SEV-001 map ASVS; SEV-002 OWASP API risks | `docs/engineering/SECURITY-COVERAGE.md` | P7-6 |
| SEV-003 authentication, session, CSRF, CORS, CSP, cache, step-up | the same table, by test name; no manual test is claimed | P7-6 |
| SEV-004 threat-led review of money-moving and privileged flows | the table's rows name the flow. No independent review is claimed (`DECISIONS.md` 1.4) | P7-6 |
| SEV-005 SAST, dependencies, secrets, containers, SBOM, provenance | the workflows of [TESTING-AND-CI](../TESTING-AND-CI.md) §8 and §9 | P7-6 |
| SEV-006 fuzz parsers, amounts, signatures, callbacks, CSV | `task fuzz`, weekly. There is no callback | P7-6 |
| SEV-007 authorization matrix | `TestRolePermissionMatrix` (R4-3), by test and not by hand | P7-6 |
| SEV-008 findings are tracked | a finding is an issue in the repository; the page says where | P7-6 |
| POR-001 claims with evidence | README, "What is proven" | P7-6 test 58 |
| POR-002 hosted demo that resets | not built | — |
| POR-003 demo identities have least privilege | the personas of `db/seeds/dev.sql` hold one role each | P7-6 |
| POR-004 documents match the revision | the claim test; `STATUS.md` | P7-6 test 58 |
| POR-005 OpenAPI and AsyncAPI validate | `task contracts` | P7-6 |
| POR-006 tests list command, environment, duration, evidence | `PERFORMANCE.md`, `DEMO.md` | P7-6 |
| POR-007 benchmark hardware, dataset, workload, commit, invariants | the report block | P7-1 |
| POR-008 sanitized security evidence | `SECURITY-COVERAGE.md` names tests, not findings | P7-6 |
| POR-009 limitations are explicit | README, "What is not claimed" | P7-6 |
| LED-034 checksummed or signed verification report, stored immutably | P7-5 signs a report a day and chains them in an append-only table, in the next report and in the audit manifest. That is evidence of tampering and not immutable storage (§2) | P7-5 tests 46 to 57 |

**Not in P7, and why**

| Item | Why |
|---|---|
| Hosted demo (POR-002) | it needs a host, a reset job and an identity provider on the internet. The demo is local |
| Broker outage (PRD skipped test 5) | there is no broker. The outbox is a table, and drill 6 takes the table away |
| Feature flag in mid-transaction (16) | there is no flag system (D-09) |
| Webhook and callback load | neither exists (`DECISIONS.md` 9.5) |
| A soak of 12 to 24 hours | `task perf:soak DURATION=12h` runs one. The default is one hour, and the long run is the owner's to schedule |
| The PRD's 25 million posting dataset | a stretch run: the same command with larger numbers |
| Alert rules | an alert needs a receiver that is tested (`DECISIONS.md` 10.9) |
| Two primaries (ADV-DR-005) | one PostgreSQL server, no failover |
| Penetration test | none is done and none is claimed |

PRD "tests most agents will skip" of PHASE-12:

| Test | Covered by |
|---|---|
| 1 load, then full recomputation | every `task perf:*` ends with `dbctl verify` |
| 2 goroutine leak while the provider times out | `TestTimeoutsLeaveNoGoroutineBehind` (P4-6); `loadgen` fails a run that ends with more goroutines than it began with |
| 3 pool exhaustion by reports | drill 8 |
| 4 slow headers, slow body, slow reader | drill 9 for the first two. A slow reader is not shown: the API's answers fit in the socket's buffer, so its write timeout has nothing to end |
| 5 broker unavailable | no broker |
| 6 Redis lost | drill 4 |
| 7 identity provider down, and a command that needs a step-up | drill 5 |
| 8 clock skew | drill 10, for the worker against the API. The simulator keeps a clock of its own, which `POST /clock` moves |
| 9 restore with rotated keys | drill 3 |
| 10 a malicious historical payload restored | not covered: a restored message is handled by the same strict decoder as a new one, which `TestAnAnswerIsReadWithinItsBounds` (P4-6) and `FuzzParse` (P5-2) cover |
| 11 fuzz seeds kept | Go writes a failing input into `testdata/fuzz`, and it is committed with the fix |
| 12 query plans at size | the `EXPLAIN` tests at 10,000 rows: `TestListUsesItsIndexes` (P3-2), `TestHistoryUsesTheSequenceIndex` (P3-3), `TestListPagesPayoutsNewestFirst` (P4-4), `TestSettlementQueriesUseTheirIndexes` (P5-4); the top ten statements of every load run |
| 13 deadlocks and retry storms | `TestOppositeTransfersDoNotDeadlockConcurrently` (P1-1); drill 6 repeats every refused request |
| 14 cancellation against an unknown outcome | `TestCancelAndSubmitRaceConcurrentlyWithOneWinner` (P4-6) |
| 15 refusals are not failures | the report's columns: a refused request is not counted as failed |
| 16 feature flag | no flag system |
| 17 a scanner's failure blocks a release | the release workflow (`TESTING-AND-CI.md` §8) |
| 18 the deployed digest is the attested one | the release workflow; nothing is deployed |

Of the adversarial catalogue, ADV-DR-001 and ADV-DR-004 are drill 3; ADV-DR-002 (journals whose object is missing) is found by `dbctl statements verify` in `reconcile`; ADV-DR-003 has no consumer checkpoint to duplicate.

---

## 2. Decisions this package relies on

**No number before its command** (`DECISIONS.md` 1.5). Every table for results is created empty. A number enters it only as printed by a command in this package, from a clean commit.

**Evidence is a test or a command** (`DECISIONS.md` 2.1, D-01). A drill exits with 1 when something is wrong and says what. It prints what it saw and never the word `PASS`.

**Nothing is tuned before it is measured** (`DECISIONS.md` 3.2, D-09; 3.10, D-31). P7-2, P7-3 and drill 8 each have a rule that was written before the measurement, and both branches to the line. The branch not taken is not built, and its text stays here.

**P7 is not run in CI.** A shared runner measures its neighbours. The exceptions are the weekly restore and the copy of a signed report, which measure nothing.

**An outcome is ended by evidence** (`DECISIONS.md` 5.10, 9.4). A drill never edits a row to finish. A payout for which no evidence exists stays open, and drill 2 requires that it does.

**A restore never targets the database in use** (`DECISIONS.md` 10.4). The drills restore into a third server, `postgres-drill`.

**Constant arrival rate.** A generator that sends the next request when the last one is answered slows down with the server. When the server stops for a second, such a generator sends one slow request where real clients would have sent a hundred, and its percentiles hide the stop. This is called coordinated omission. `loadgen` computes the moment every request is due before the run begins, sends it then whether or not earlier ones were answered, and counts latency from the moment it was due. If it cannot keep up itself, it says so: requests it had to drop and its own lateness are part of the report.

**Chosen by the plan: failpoints are an environment variable.** `ATLAS_FAILPOINT` names one place at which a process ends itself with code 137. It is read once, is refused outside `local` and `test`, and a name that is not on the process's list is an error at start. There is no build tag: what a drill runs is the program that is shipped.

**Chosen by the plan: sessions for load are minted by `dbctl`.** Sign-in is a browser flow through Keycloak, and 512 of them would measure Keycloak. `dbctl loadtest-sessions` calls `Sessions.rotate`, the one function that inserts a session, and is refused outside `local` and `test`. From there on a request is authenticated like any other. Sign-in is measured apart, at a low rate, through the real flow (`task perf:sign-in`).

**Chosen by the plan: the diagnostics listener.** The API and the worker serve profiles and their own numbers on a loopback address of their own, only in `local` and `test`, and only when the address is set.

**Chosen by the plan: dataset sizes.** Local default 10,000 wallets and 1,000,000 postings; reference 200,000 wallets and 5,000,000 postings, the PRD's minimum. One wallet in a hundred sends twenty transfers in a hundred.

**Chosen by the plan: the mix.** `mixed` is 70 % balance and history reads, 15 % internal transfers, 5 % payouts and 10 % lists. The PRD's shares for merchants' payments and webhooks have nothing to go to, and went to the reads.

**Chosen by the plan: decision thresholds.** Shards: 50 payouts a second, 50 ms at the 99th percentile. Verification in pieces: the 5 s the worker's role allows a statement, at 10 million postings. A separate pool for reads: any 503, or a 99th percentile that doubles. The first is the design's, the second is P3-4's, the third is drill 8's.

**A ledger that outgrows the worker's statement limit is verified in pieces** (`DECISIONS.md` 5.12, D-44). The limit itself is never lifted for a routine run, as [P3-4](P3-transfers.md) says. As soon as a full run does not end inside the role's 5 s, the worker verifies the whole ledger piece by piece, each piece inside the limit, and begins again when it is through. No person starts anything. `dbctl verify` remains for a full run on demand, as the worker's role, with a statement timeout of its own that is stated on the command line.

**Chosen by the plan: how a piece is cut, and no second check beside the pass.** P7-3 says why a piece is counted in postings and not in accounts, and why the worker does not also verify what changed lately.

**Chosen by the plan: a hundred million postings are measured only where they fit.** The size is run when the disk has three times its estimate free, 141 GB. Otherwise `PERFORMANCE.md` records "not run: disk", with the free space found, and claims nothing about that size.

**After a restore no payout is created until two people have looked** (`DECISIONS.md` 9.10, D-43). P4-6 has the pause, P5-4 the evidence, P6-10 the approval that ends it. Drills 3 and 7 go through all of it. `PERFORMANCE.md` and the README say what remains in these words, with no softer version beside them: "Creating payouts is refused after a restore until two people have compared the lost interval with the provider's evidence. A client that sends a lost payout again after that is paid twice."

**LED-034 is met by a chain in the database** (`DECISIONS.md` 5.13, D-45). The PRD asks for a report that is "stored immutably". What is built is a signed report whose digest is in an append-only table, in the next report and in the day's audit manifest. Changing or removing one shows. Nothing prevents it: this is evidence of tampering and not protection from it, and every page that mentions it says so. The copy that a workflow makes, attested and kept by GitHub for 90 days, is a convenience for people outside and not the record.

**Chosen by the plan: one report a day, written by the worker.** A report for every run would be ninety-six a day that nobody reads. The day is what the audit manifest seals.

**The house rule changes first, alone** (`DECISIONS.md` 3.19, D-46; 2.7). The test of the README's claims reads repository files for a purpose `testing.md` §6 does not list. The owner has approved the fourth purpose. The change is a pull request of its own and the first step of P7-6.

**Chosen by the plan: what the report is signed with.** The report is signed with the key and key names of the audit manifests (P6-7), under a context string of its own, so neither signature can be passed off as the other.

**Chosen by the plan: `SECURITY-COVERAGE.md`.** The PRD asks for the mapping and names no place for it.

---
## P7-1 · Load

**Goal** One command puts a stated load on a running Atlas, through its front door, and prints throughput, latency, refusals, failures and what the processes and the database were doing, in a form that can be repeated.

**Needs** P1 to P6.

**Read first** `DECISIONS.md` 1.5, 3.2, 10.3; `testing.md` T-3, T-7; `http.md` §3 and §5; R2-4 (`env`), R2-5 (telemetry), R3-6 (`run`), R4-1 (`rotate`), R5-4; P4-2 to P4-6; P5-1, P5-2; [P3-6](P3-transfers.md); `deploy/local/compose.yaml`.

**Contract first** Nothing.

**Create**

| File | Content |
|---|---|
| `cmd/internal/load/histogram.go`, `schedule.go`, `client.go`, `revision.go`, `load_test.go` | what `loadgen` and `drill` share |
| `cmd/loadgen/main.go`, `config.go`, `workload.go`, `results.go`, `watch.go`, `once.go`, `loadgen_test.go` | the generator |
| `internal/identity/loadtest.go` | synthetic customers and their sessions |
| `cmd/dbctl/loadseed.go`, `loadpeople.go`, `load_test.go` | the commands `loadtest-seed`, `loadtest-sessions`, `loadtest-file` |
| `internal/platform/diag/diag.go`, `diag_test.go` | the diagnostics listener |
| `db/perf/prepare.sql` | what the reporting role may see of the server, on the local database only |
| `apps/web/e2e/sign-in-timing.ts` | the time of a real sign-in |
| `docs/engineering/PERFORMANCE.md` | commands, targets, empty tables |

`cmd/internal/load` is under `cmd` because it reads the clock, which the linter forbids elsewhere (G-8).

**The scheduler and the histogram**

```go
// file: cmd/internal/load/histogram.go

// Package load is what the load generator and the failure drills share: a
// constant arrival rate, a latency histogram and a signed-in HTTP client.
package load

import (
	"fmt"
	"math/bits"
	"sync"
	"time"
)

// Every doubling of the latency is cut into 1<<stepBits buckets, so a reported
// value is less than 1/128 above the true one. Latencies are held in
// microseconds up to 1<<maxBits, about 71 minutes; anything longer counts as
// that.
const (
	stepBits = 7
	maxBits  = 32
	buckets  = (maxBits - stepBits + 1) << stepBits
)

// Histogram counts latencies in fixed log-linear buckets. The zero value is
// ready to use, and any number of goroutines may record into it.
type Histogram struct {
	mu     sync.Mutex
	counts [buckets]int64
	total  int64
	max    time.Duration
}

// Record adds one latency.
func (h *Histogram) Record(d time.Duration) {
	d = max(d, 0)
	h.mu.Lock()
	defer h.mu.Unlock()
	h.counts[bucketOf(d)]++
	h.total++
	h.max = max(h.max, d)
}

// Count returns how many latencies were recorded.
func (h *Histogram) Count() int64 {
	h.mu.Lock()
	defer h.mu.Unlock()
	return h.total
}

// Max returns the largest latency, exactly as recorded.
func (h *Histogram) Max() time.Duration {
	h.mu.Lock()
	defer h.mu.Unlock()
	return h.max
}

// Quantile returns the latency that num/den of the recorded values do not
// exceed: Quantile(99, 100) is p99 and Quantile(999, 1000) is p99.9. It is
// zero when nothing was recorded, and never above Max.
func (h *Histogram) Quantile(num, den int64) time.Duration {
	h.mu.Lock()
	defer h.mu.Unlock()
	if h.total == 0 {
		return 0
	}
	rank := max((h.total*num+den-1)/den, 1)
	var seen int64
	for b, n := range h.counts {
		seen += n
		if seen >= rank {
			return min(upperBound(b), h.max)
		}
	}
	return h.max
}

// String is the row every report prints.
func (h *Histogram) String() string {
	return fmt.Sprintf("count=%d p50=%s p95=%s p99=%s p99.9=%s max=%s",
		h.Count(), h.Quantile(50, 100), h.Quantile(95, 100), h.Quantile(99, 100),
		h.Quantile(999, 1000), h.Max().Round(time.Microsecond))
}

// bucketOf returns the bucket of d. Below 1<<(stepBits+1) microseconds a
// bucket is one microsecond wide; above, its width doubles with the value.
func bucketOf(d time.Duration) int {
	us := min(uint64(d.Microseconds()), 1<<maxBits-1) //nolint:gosec // Record passes no negative duration
	if us < 1<<stepBits {
		return int(us) //nolint:gosec // below 128
	}
	shift := bits.Len64(us) - stepBits - 1
	return shift<<stepBits + int(us>>shift) //nolint:gosec // us>>shift is below 256
}

// upperBound returns the largest latency that falls into bucket b.
func upperBound(b int) time.Duration {
	if b < 1<<(stepBits+1) {
		return time.Duration(b) * time.Microsecond
	}
	shift := b>>stepBits - 1
	step := int64(b - shift<<stepBits)
	return time.Duration((step+1)<<shift-1) * time.Microsecond
}
```

```go
// file: cmd/internal/load/schedule.go

package load

import (
	"context"
	"errors"
	"sync"
	"sync/atomic"
	"time"
)

// Plan is one run at a constant arrival rate.
type Plan struct {
	Rate        int           // arrivals a second
	Warmup      time.Duration // arrivals before this are sent and not reported
	Duration    time.Duration // how long arrivals are reported for, after the warm-up
	MaxInFlight int           // arrivals waiting for an answer at once; one more is dropped and counted
}

// Arrival is one piece of work and the moment it was due.
type Arrival struct {
	Number   int64
	Due      time.Time
	Measured bool // false during the warm-up
}

// Outcome says how the arrivals of a run were sent. It says nothing about the
// answers: the work function records those.
type Outcome struct {
	Offered int64     // measured arrivals the plan called for
	Dropped int64     // of those, never sent: MaxInFlight others were waiting
	Lag     Histogram // how late the generator itself was in sending the rest
	Elapsed time.Duration
}

// Run calls work once for every arrival of the plan, each in a goroutine of
// its own, at the time the plan gives it and whether or not earlier arrivals
// have been answered. It returns when every call has.
func (p Plan) Run(ctx context.Context, work func(context.Context, Arrival)) (*Outcome, error) {
	if p.Rate <= 0 || p.Duration <= 0 || p.Warmup < 0 || p.MaxInFlight <= 0 {
		return nil, errors.New("load: rate, duration and in-flight limit must be positive")
	}
	var (
		out      Outcome
		inFlight atomic.Int64
		wg       sync.WaitGroup
		last     = p.arrivals(p.Warmup + p.Duration)
		start    = time.Now()
		timer    = time.NewTimer(0)
	)
	defer timer.Stop()
	for i := range last {
		at := p.due(i)
		a := Arrival{Number: i, Due: start.Add(at), Measured: at >= p.Warmup}
		if wait := time.Until(a.Due); wait > 0 {
			timer.Reset(wait)
			select {
			case <-ctx.Done():
				wg.Wait()
				return nil, ctx.Err()
			case <-timer.C:
			}
		}
		if a.Measured {
			out.Offered++
		}
		if inFlight.Load() >= int64(p.MaxInFlight) {
			if a.Measured {
				out.Dropped++
			}
			continue
		}
		if a.Measured {
			out.Lag.Record(time.Since(a.Due))
		}
		inFlight.Add(1)
		wg.Go(func() {
			defer inFlight.Add(-1)
			work(ctx, a)
		})
	}
	wg.Wait()
	out.Elapsed = time.Since(start) - p.Warmup
	return &out, nil
}

// due returns when arrival i is due, counted from the start. It is computed
// from i and not from the arrival before, so no rounding error adds up.
func (p Plan) due(i int64) time.Duration {
	return time.Duration(i * int64(time.Second) / int64(p.Rate))
}

// arrivals returns how many arrivals are due before d.
func (p Plan) arrivals(d time.Duration) int64 {
	return (int64(d)*int64(p.Rate) + int64(time.Second) - 1) / int64(time.Second)
}
```

```go
// file: cmd/internal/load/client.go

package load

import (
	"bytes"
	"context"
	"crypto/rand"
	"encoding/json/v2"
	"errors"
	"fmt"
	"io"
	"net/http"
	"os"
	"strings"
	"time"
)

// maxAnswer bounds what is read of one response.
const maxAnswer = 1 << 20

// People is the file dbctl loadtest-sessions writes: synthetic customers with
// a live session each, and four sessions of the workforce, each with the one
// step-up its use needs. Its cookies are credentials. Never print a value of it.
type People struct {
	Customers []Person `json:"customers"`
	Finance   string   `json:"finance"`   // the finance operator, who registers a settlement file
	Requester string   `json:"requester"` // operations, who asks that payouts go on (P6)
	Approver  string   `json:"approver"`  // a risk analyst, who decides that
	Executor  string   `json:"executor"`  // the requester again, who carries it out
}

// Person is one synthetic customer.
type Person struct {
	Cookie      string `json:"cookie"`
	Wallet      string `json:"wallet_id"`      // the customer's NGN wallet
	Beneficiary string `json:"beneficiary_id"` // a bank account that can be paid now
}

// ReadPeople reads the file at path.
func ReadPeople(path string) (People, error) {
	raw, err := os.ReadFile(path) //nolint:gosec // the path is the operator's own argument
	if err != nil {
		return People{}, fmt.Errorf("read sessions: %w", err)
	}
	var p People
	if err := json.Unmarshal(raw, &p, json.RejectUnknownMembers(true)); err != nil {
		return People{}, errors.New("read sessions: the file is not what dbctl loadtest-sessions writes")
	}
	if len(p.Customers) == 0 {
		return People{}, errors.New("read sessions: the file holds no customer")
	}
	return p, nil
}

// Client sends requests to one API.
type Client struct {
	base string
	http *http.Client
}

// NewClient returns a client that keeps up to conns connections open.
func NewClient(base string, conns int) *Client {
	return &Client{
		base: strings.TrimSuffix(base, "/"),
		http: &http.Client{
			Timeout: 20 * time.Second, // above the API's own limits, so that the API gives up first
			Transport: &http.Transport{
				MaxIdleConns:        conns,
				MaxIdleConnsPerHost: conns,
				IdleConnTimeout:     30 * time.Second,
			},
			CheckRedirect: func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse },
		},
	}
}

// Close ends the idle connections, so that the server's goroutines for them end.
func (c *Client) Close() { c.http.CloseIdleConnections() }

// Session is one signed-in browser, as the API sees it.
type Session struct {
	client *Client
	cookie string
	csrf   string
}

// SignIn asks the API who the cookie belongs to and keeps the CSRF token of
// the answer, as the web app does.
func (c *Client) SignIn(ctx context.Context, cookie string) (*Session, error) {
	s := &Session{client: c, cookie: cookie}
	a := s.Do(ctx, http.MethodGet, "/v1/me", nil)
	if a.Status != http.StatusOK {
		return nil, fmt.Errorf("GET /v1/me: %s", a)
	}
	s.csrf = a.Header.Get("X-Atlas-CSRF-Token")
	if s.csrf == "" {
		return nil, errors.New("GET /v1/me: the answer carries no CSRF token")
	}
	return s, nil
}

// Answer is what came back for one request.
type Answer struct {
	Status int // 0 when no answer arrived
	Header http.Header
	Body   []byte
	Code   string // the problem's code, for a 4xx or a 5xx
	Err    error  // why no answer arrived
}

func (a Answer) String() string {
	if a.Err != nil {
		return "no answer"
	}
	return fmt.Sprintf("status %d %s", a.Status, a.Code)
}

// NewKey returns a fresh idempotency key.
func NewKey() string { return rand.Text() }

// Do sends one request. A nil body sends none; any other is sent as JSON.
// headers are name and value in turn.
func (s *Session) Do(ctx context.Context, method, path string, body any, headers ...string) Answer {
	var payload io.Reader = http.NoBody
	if body != nil {
		raw, err := json.Marshal(body)
		if err != nil {
			return Answer{Err: err}
		}
		payload = bytes.NewReader(raw)
	}
	req, err := http.NewRequestWithContext(ctx, method, s.client.base+path, payload)
	if err != nil {
		return Answer{Err: err}
	}
	// Set by hand: a cookie jar would not send a Secure cookie over http.
	req.Header.Set("Cookie", "__Host-atlas_session="+s.cookie)
	if s.csrf != "" && method != http.MethodGet {
		req.Header.Set("X-Atlas-CSRF-Token", s.csrf)
	}
	if body != nil {
		req.Header.Set("Content-Type", "application/json")
	}
	for i := 0; i+1 < len(headers); i += 2 {
		req.Header.Set(headers[i], headers[i+1])
	}
	resp, err := s.client.http.Do(req)
	if err != nil {
		return Answer{Err: err}
	}
	defer resp.Body.Close()
	raw, err := io.ReadAll(io.LimitReader(resp.Body, maxAnswer))
	if err != nil {
		return Answer{Err: err}
	}
	a := Answer{Status: resp.StatusCode, Header: resp.Header, Body: raw}
	if a.Status >= 400 {
		var problem struct {
			Code string `json:"code"`
		}
		if json.Unmarshal(raw, &problem) == nil {
			a.Code = problem.Code
		}
	}
	return a
}

// Class sorts answers by who has to act on them.
type Class string

const (
	Succeeded   Class = "succeeded"
	Refused     Class = "refused"     // a rule or a balance said no: 409, 422, 423
	Limited     Class = "limited"     // 429
	Unavailable Class = "unavailable" // 503: repeat it with the same key
	Failed      Class = "failed"      // any other 5xx, or no answer
	Broken      Class = "broken"      // any other 4xx: the generator sent something wrong
)

// Classes lists every class in the order reports print them.
var Classes = []Class{Succeeded, Refused, Limited, Unavailable, Failed, Broken}

// Class returns the class of a.
func (a Answer) Class() Class {
	switch {
	case a.Err != nil:
		return Failed
	case a.Status < 400:
		return Succeeded
	case a.Status == http.StatusConflict, a.Status == http.StatusUnprocessableEntity, a.Status == http.StatusLocked:
		return Refused
	case a.Status == http.StatusTooManyRequests:
		return Limited
	case a.Status == http.StatusServiceUnavailable:
		return Unavailable
	case a.Status >= 500:
		return Failed
	default:
		return Broken
	}
}
```

```go
// file: cmd/internal/load/revision.go

package load

import "runtime/debug"

// Revision returns the commit the running program was built from. A build
// from a changed tree says so: its numbers are not to be recorded.
func Revision() string {
	info, ok := debug.ReadBuildInfo()
	if !ok {
		return "unknown"
	}
	commit, changed := "unknown", ""
	for _, s := range info.Settings {
		switch {
		case s.Key == "vcs.revision":
			commit = s.Value
		case s.Key == "vcs.modified" && s.Value == "true":
			changed = " with uncommitted changes"
		}
	}
	return commit + changed
}
```

**The generator**

```go
// file: cmd/loadgen/main.go

// Command loadgen drives a running Atlas over HTTP at a constant arrival rate
// and prints what it measured as a block for docs/engineering/PERFORMANCE.md.
// It signs nobody in and bypasses nothing: every request carries a session, a
// CSRF token and, when it changes something, an idempotency key.
package main

import (
	"context"
	"errors"
	"fmt"
	"io"
	"os"
	"os/signal"
	"runtime"
	"sync"
	"time"

	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/MichaelSeveen/atlas/cmd/internal/load"
	"github.com/MichaelSeveen/atlas/internal/platform/diag"
)

const (
	// quiet is how long the stack gets to empty its queues and close idle
	// connections before its goroutines are counted again.
	quiet = 2 * time.Minute
	// goroutineSlack is how many more goroutines than before a process may
	// have then: a health check or a scrape may be under way.
	goroutineSlack = 8
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt)
	defer stop()
	if err := run(ctx, os.Args[1:], os.Stdout); err != nil {
		fmt.Fprintln(os.Stderr, "loadgen:", err)
		os.Exit(1)
	}
}

func run(ctx context.Context, args []string, w io.Writer) error {
	cfg, err := parse(args, os.LookupEnv)
	if err != nil {
		return err
	}
	db, err := pgxpool.New(ctx, cfg.ReportingDB)
	if err != nil {
		return errors.New("open the reporting database: the address is malformed")
	}
	defer db.Close()

	g := &generator{cfg: cfg, client: load.NewClient(cfg.API, cfg.InFlight), results: &results{}}
	if cfg.Workload == "import" || cfg.Workload == "statement" {
		return g.once(ctx, w, db)
	}
	if err := g.prepare(ctx); err != nil {
		return err
	}
	before, err := g.processes(ctx)
	if err != nil {
		return err
	}
	if err := resetStatements(ctx, db); err != nil {
		return err
	}
	started := time.Now()

	// The watcher and the renewal live as long as the load. If either fails,
	// the run is worth nothing and stops.
	loadCtx, cancel := context.WithCancelCause(ctx)
	defer cancel(nil)
	watch := &watcher{db: db}
	var background sync.WaitGroup
	for _, f := range []func(context.Context) error{watch.run, g.renew} {
		background.Go(func() {
			if err := f(loadCtx); err != nil {
				cancel(err)
			}
		})
	}
	work := g.workload()
	plan := load.Plan{Rate: cfg.Rate, Warmup: cfg.Warmup, Duration: cfg.Duration, MaxInFlight: cfg.InFlight}
	out, err := plan.Run(loadCtx, func(ctx context.Context, a load.Arrival) { work(ctx, a, *g.senders.Load()) })
	if err != nil {
		return errors.Join(err, context.Cause(loadCtx))
	}
	cancel(nil)
	background.Wait()
	g.client.Close()

	after, settleErr := g.settle(ctx, db, before, started)
	if err := g.report(ctx, w, db, watch, out, before, after, started); err != nil {
		return err
	}
	if n := g.results.broken(); n > 0 {
		settleErr = errors.Join(settleErr, fmt.Errorf("%d requests were answered as malformed or unauthorized: the run measured the wrong thing", n))
	}
	return settleErr
}

// processes reads the numbers of the API and the worker.
func (g *generator) processes(ctx context.Context) (map[string]diag.Numbers, error) {
	out := map[string]diag.Numbers{}
	for name, addr := range g.cfg.Diagnostics {
		n, err := numbers(ctx, addr)
		if err != nil {
			return nil, fmt.Errorf("%s: %w", name, err)
		}
		out[name] = n
	}
	return out, nil
}

// settle waits until the queue is empty, every payout of the run has ended and
// both processes are back to the goroutines they had, or says what is left
// after quiet.
func (g *generator) settle(ctx context.Context, db *pgxpool.Pool, before map[string]diag.Numbers, started time.Time) (map[string]diag.Numbers, error) {
	deadline := time.Now().Add(quiet)
	for {
		after, err := g.processes(ctx)
		if err != nil {
			return nil, err
		}
		payouts, err := payoutsSince(ctx, db, started)
		if err != nil {
			return nil, err
		}
		var queued, givenUp int64
		if err := db.QueryRow(ctx, queueLeft, started).Scan(&queued, &givenUp); err != nil {
			return nil, fmt.Errorf("read the queue: %w", err)
		}
		if givenUp > 0 {
			return after, fmt.Errorf("the worker gave up on %d messages of the run", givenUp)
		}
		var left error
		if queued > 0 {
			left = fmt.Errorf("%d messages are still queued", queued)
		}
		if payouts.ended < payouts.made {
			left = errors.Join(left, fmt.Errorf("%d of %d payouts have not ended", payouts.made-payouts.ended, payouts.made))
		}
		for name, n := range after {
			if n.Goroutines > before[name].Goroutines+goroutineSlack {
				left = errors.Join(left, fmt.Errorf("the %s holds %d goroutines and held %d before the load", name, n.Goroutines, before[name].Goroutines))
			}
		}
		if left == nil || time.Now().After(deadline) {
			return after, left
		}
		select {
		case <-ctx.Done():
			return nil, ctx.Err()
		case <-time.After(5 * time.Second):
		}
	}
}

func (g *generator) report(ctx context.Context, w io.Writer, db *pgxpool.Pool, watch *watcher, out *load.Outcome,
	before, after map[string]diag.Numbers, started time.Time,
) error {
	if err := g.heading(ctx, w, db, started); err != nil {
		return err
	}
	fmt.Fprintf(w, "- Load: %d arrivals/s offered for %s after %s of warm-up, %d senders, seed %d. Arrivals offered %d, dropped %d.\n",
		g.cfg.Rate, g.cfg.Duration, g.cfg.Warmup, g.cfg.Senders, g.cfg.Seed, out.Offered, out.Dropped)
	fmt.Fprintf(w, "- Generator's own lateness: p99 %s, max %s.\n\n", millis(out.Lag.Quantile(99, 100)), millis(out.Lag.Max()))
	g.results.print(w, out.Elapsed)

	fmt.Fprintf(w, "\n| Process | Goroutines before/after | Live heap before/after (KiB) | Processor time (ms) | Pool | Waited for a connection | Waited in all (ms) | Gave up |\n|---|---|---|---|---|---|---|---|\n")
	for _, name := range []string{"api", "worker"} {
		b, a := before[name], after[name]
		fmt.Fprintf(w, "| %s | %d / %d | %d / %d | %d | %d | %d | %d | %d |\n", name, b.Goroutines, a.Goroutines,
			b.HeapBytes>>10, a.HeapBytes>>10, a.CPUMillis-b.CPUMillis, a.Pool.Max,
			a.Pool.Waited-b.Pool.Waited, a.Pool.WaitMillis-b.Pool.WaitMillis, a.Pool.Cancelled-b.Pool.Cancelled)
	}
	n := max(watch.samples, 1)
	fmt.Fprintf(w, "\n- Database, sampled %d times: sessions at work, mean %s, most %d; sessions waiting for a lock, mean %s, most %d; longest wait seen %d ms.\n",
		watch.samples, ratio(watch.active, n), watch.maxActive, ratio(watch.waiting, n), watch.maxWaiting, watch.longestWaitMilliseconds)

	payouts, err := payoutsSince(ctx, db, started)
	if err != nil {
		return err
	}
	if payouts.made > 0 {
		fmt.Fprintf(w, "- Payouts: %d created, %d ended, %d inquiries; created to completed p50 %d ms, p99 %d ms.\n",
			payouts.made, payouts.ended, payouts.inquiries, payouts.p50, payouts.p99)
	}
	switch messages, bound := waited(before["worker"], after["worker"], "atlas.outbox.wait"); {
	case messages > 0 && bound > 0:
		fmt.Fprintf(w, "- Outbox: %d deliveries began; at least 99 of 100 waited %d ms or less.\n", messages, bound)
	case messages > 0:
		fmt.Fprintf(w, "- Outbox: %d deliveries began; more than one in 100 waited longer than the histogram's last boundary.\n", messages)
	}
	return printStatements(ctx, w, db)
}

// heading prints what a number means nothing without.
func (g *generator) heading(ctx context.Context, w io.Writer, db *pgxpool.Pool, started time.Time) error {
	var wallets, postings, size int64
	if err := db.QueryRow(ctx, datasetSize).Scan(&wallets, &postings, &size); err != nil {
		return fmt.Errorf("measure the dataset: %w", err)
	}
	fmt.Fprintf(w, "### %s · %s\n\n", g.cfg.Workload, started.UTC().Format(time.RFC3339))
	fmt.Fprintf(w, "- Command: `loadgen %s`\n- Commit: %s\n- Machine: %s. Generator on the same machine: %s/%s, %d logical processors.\n",
		commandLine(g.cfg), load.Revision(), g.cfg.Machine, runtime.GOOS, runtime.GOARCH, runtime.NumCPU())
	fmt.Fprintf(w, "- Dataset at the end: %d wallets, %d postings, %d MiB.\n\n| Setting | Value |\n|---|---|\n", wallets, postings, size>>20)
	if err := printRows(ctx, w, db, serverSettings, 2); err != nil {
		return err
	}
	fmt.Fprintln(w)
	return nil
}

func commandLine(c config) string {
	switch c.Workload {
	case "import":
		return "-workload import"
	case "statement":
		return fmt.Sprintf("-workload statement -days %d", c.Days)
	}
	return fmt.Sprintf("-workload %s -rate %d -warmup %s -duration %s -in-flight %d -senders %d -seed %d",
		c.Workload, c.Rate, c.Warmup, c.Duration, c.InFlight, c.Senders, c.Seed)
}

// ratio formats a/b with one decimal, in whole-number arithmetic.
func ratio(a, b int64) string { return fmt.Sprintf("%d.%d", a/b, a*10/b%10) }
```

```go
// file: cmd/loadgen/config.go

package main

import (
	"errors"
	"flag"
	"fmt"
	"io"
	"slices"
	"strings"
	"time"
)

// config is one run, from the command line, and where the stack is, from the
// environment that deploy/local/dev.env describes.
type config struct {
	Workload  string
	Rate      int
	Warmup    time.Duration
	Duration  time.Duration
	InFlight  int
	Senders   int
	Seed      uint64
	Machine   string
	Object    string // workload import only
	ObjectSHA string // workload import only
	Days      int    // workload statement only

	API         string
	People      string
	ReportingDB string
	Diagnostics map[string]string // process name to its loopback address
}

func parse(args []string, lookup func(string) (string, bool)) (config, error) {
	var c config
	f := flag.NewFlagSet("loadgen", flag.ContinueOnError)
	f.SetOutput(io.Discard)
	f.StringVar(&c.Workload, "workload", "", "one of "+strings.Join(workloadNames(), ", "))
	f.IntVar(&c.Rate, "rate", 50, "arrivals a second")
	f.DurationVar(&c.Warmup, "warmup", 30*time.Second, "sent and not reported")
	f.DurationVar(&c.Duration, "duration", 2*time.Minute, "how long arrivals are reported for")
	f.IntVar(&c.InFlight, "in-flight", 2000, "answers waited for at once before an arrival is dropped")
	f.IntVar(&c.Senders, "senders", 256, "how many of the signed-in customers send")
	f.Uint64Var(&c.Seed, "seed", 1, "chooses the wallets and the mix")
	f.StringVar(&c.Machine, "machine", "", "processor, cores, memory, disk, operating system and container runtime")
	f.StringVar(&c.Object, "object", "", "import: the object id dbctl loadtest-file printed")
	f.StringVar(&c.ObjectSHA, "object-sha256", "", "import: its SHA-256")
	f.IntVar(&c.Days, "days", 90, "statement: how many whole days it covers, ending yesterday")
	f.StringVar(&c.People, "people", "tmp/loadtest-people.json", "the file dbctl loadtest-sessions wrote")
	if err := f.Parse(args); err != nil {
		return config{}, err
	}
	var problems []error
	if !slices.Contains(workloadNames(), c.Workload) {
		problems = append(problems, fmt.Errorf("-workload must be one of %s", strings.Join(workloadNames(), ", ")))
	}
	if strings.TrimSpace(c.Machine) == "" {
		problems = append(problems, errors.New("-machine is required: a number without its machine means nothing"))
	}
	if c.Senders < 1 {
		problems = append(problems, errors.New("-senders must be positive"))
	}
	if c.Rate < 1 || c.Duration <= 0 || c.Warmup < 0 || c.InFlight < 1 {
		problems = append(problems, errors.New("-rate, -duration and -in-flight must be positive, and -warmup not negative"))
	}
	if c.Days < 1 || c.Days > 366 {
		problems = append(problems, errors.New("-days must be from 1 to 366"))
	}
	if c.Workload == "import" && (c.Object == "" || c.ObjectSHA == "") {
		problems = append(problems, errors.New("the import workload needs -object and -object-sha256"))
	}
	require := func(name string) string {
		v, ok := lookup(name)
		if !ok || v == "" {
			problems = append(problems, fmt.Errorf("%s is not set", name))
		}
		return v
	}
	c.API = "http://" + require("ATLAS_HTTP_ADDR")
	c.ReportingDB = require("ATLAS_REPORTING_DATABASE_URL")
	c.Diagnostics = map[string]string{
		"api":    require("ATLAS_API_DIAGNOSTICS_ADDR"),
		"worker": require("ATLAS_WORKER_DIAGNOSTICS_ADDR"),
	}
	return c, errors.Join(problems...)
}
```

```go
// file: cmd/loadgen/workload.go

package main

import (
	"context"
	"encoding/json/v2"
	"errors"
	"fmt"
	"net/http"
	"os"
	"os/exec"
	"strconv"
	"sync"
	"sync/atomic"
	"time"

	"github.com/MichaelSeveen/atlas/cmd/internal/load"
)

const (
	// transferMinor is one kobo, so no amount limit is reached however long a
	// run is (P3-1: 2,000,000,000 minor units a day for each wallet).
	transferMinor = "1"
	// payoutMinor is NGN 100.00. Its last two digits are what chooses the
	// simulator's scenario, and 00 is the row of P4-5's table that accepts.
	payoutMinor = "10000"
	// renewEvery is under the five minutes a step-up is good for and the ten a
	// recipient token is.
	renewEvery = 4 * time.Minute
	// hotSpread is how many recipients the one hot sender pays in turn.
	hotSpread = 64
)

// sender is one signed-in customer with everything a request of theirs needs.
type sender struct {
	*load.Session
	wallet, beneficiary string
	tokens              []string // recipient tokens for transfers out of wallet
}

type amount struct {
	Minor    string `json:"amount_minor"`
	Currency string `json:"currency"`
}

type destination struct {
	Type   string `json:"type"`
	Wallet string `json:"wallet_id,omitempty"`
	Token  string `json:"recipient_token,omitempty"`
}

// workload sends the requests of one arrival. Every request is observed under
// its operation's name.
type workload func(ctx context.Context, a load.Arrival, s []*sender)

func workloadNames() []string {
	return []string{"transfers-disjoint", "transfers-hot-recipient", "transfers-hot-sender", "reads", "payouts", "mixed", "import", "statement"}
}

// generator holds what the workloads share.
type generator struct {
	cfg     config
	client  *load.Client
	results *results
	senders atomic.Pointer[[]*sender]
}

func (g *generator) workload() workload {
	switch g.cfg.Workload {
	case "transfers-disjoint", "transfers-hot-recipient":
		return func(ctx context.Context, a load.Arrival, s []*sender) { g.transfer(ctx, a, s[a.Number%int64(len(s))]) }
	case "transfers-hot-sender":
		return func(ctx context.Context, a load.Arrival, s []*sender) { g.transfer(ctx, a, s[0]) }
	case "reads":
		return func(ctx context.Context, a load.Arrival, s []*sender) { g.read(ctx, a, g.any(a, s)) }
	case "payouts":
		return func(ctx context.Context, a load.Arrival, s []*sender) { g.payout(ctx, a, s[a.Number%int64(len(s))]) }
	default: // mixed
		return func(ctx context.Context, a load.Arrival, s []*sender) {
			switch n, who := pick(g.cfg.Seed+1, a.Number, 100), g.any(a, s); {
			case n < 70:
				g.read(ctx, a, who)
			case n < 85:
				g.transfer(ctx, a, who)
			case n < 90:
				g.payout(ctx, a, who)
			default:
				g.otherRead(ctx, a, who)
			}
		}
	}
}

func (g *generator) any(a load.Arrival, s []*sender) *sender {
	return s[pick(g.cfg.Seed, a.Number, len(s))]
}

func (g *generator) transfer(ctx context.Context, a load.Arrival, s *sender) {
	body := struct {
		Source    string      `json:"source_wallet_id"`
		To        destination `json:"destination"`
		Amount    amount      `json:"amount"`
		Reference string      `json:"client_reference"`
	}{
		s.wallet, destination{Type: "atlas_wallet", Token: s.tokens[a.Number%int64(len(s.tokens))]},
		amount{transferMinor, "NGN"}, "load-" + strconv.FormatInt(a.Number, 10),
	}
	g.results.observe("createTransfer", a, a.Due,
		s.Do(ctx, http.MethodPost, "/v1/transfers", body, "Idempotency-Key", load.NewKey()))
}

// payout asks for a quote and spends it. The second request cannot be due
// before the first is answered, so its latency counts from that answer.
func (g *generator) payout(ctx context.Context, a load.Arrival, s *sender) {
	quoted := s.Do(ctx, http.MethodPost, "/v1/external-transfers/quotes", struct {
		Source      string `json:"source_wallet_id"`
		Beneficiary string `json:"beneficiary_id"`
		Amount      amount `json:"send_amount"`
	}{s.wallet, s.beneficiary, amount{payoutMinor, "NGN"}}, "Idempotency-Key", load.NewKey())
	g.results.observe("createExternalTransferQuote", a, a.Due, quoted)
	var quote struct {
		ID string `json:"id"`
	}
	if quoted.Class() != load.Succeeded || json.Unmarshal(quoted.Body, &quote) != nil {
		return
	}
	start := time.Now()
	g.results.observe("createExternalTransfer", a, start,
		s.Do(ctx, http.MethodPost, "/v1/external-transfers", struct {
			Source      string `json:"source_wallet_id"`
			Beneficiary string `json:"beneficiary_id"`
			Quote       string `json:"quote_id"`
			Reference   string `json:"client_reference"`
		}{s.wallet, s.beneficiary, quote.ID, "load-" + strconv.FormatInt(a.Number, 10)}, "Idempotency-Key", load.NewKey()))
}

func (g *generator) read(ctx context.Context, a load.Arrival, s *sender) {
	if a.Number%2 == 0 {
		g.results.observe("getWalletBalance", a, a.Due, s.Do(ctx, http.MethodGet, "/v1/wallets/"+s.wallet+"/balance", nil))
		return
	}
	g.results.observe("listWalletTransactions", a, a.Due, s.Do(ctx, http.MethodGet, "/v1/wallets/"+s.wallet+"/transactions", nil))
}

func (g *generator) otherRead(ctx context.Context, a load.Arrival, s *sender) {
	reads := []struct{ name, path string }{
		{"listWallets", "/v1/wallets"},
		{"listTransfers", "/v1/transfers"},
		{"listExternalTransfers", "/v1/external-transfers"},
	}
	r := reads[a.Number%int64(len(reads))]
	g.results.observe(r.name, a, a.Due, s.Do(ctx, http.MethodGet, r.path, nil))
}

// prepare signs the customers in and resolves their recipients. None of its
// requests is observed.
func (g *generator) prepare(ctx context.Context) error {
	people, err := load.ReadPeople(g.cfg.People)
	if err != nil {
		return err
	}
	crowd := people.Customers
	if len(crowd) < 2*g.cfg.Senders {
		return fmt.Errorf("%d customers are signed in and %d senders need twice as many", len(crowd), g.cfg.Senders)
	}
	from, to := crowd[:g.cfg.Senders], crowd[g.cfg.Senders:]
	if g.cfg.Workload == "transfers-hot-sender" {
		from = from[:1]
	}
	out := make([]*sender, len(from))
	errs := make([]error, len(from))
	var wg sync.WaitGroup
	gate := make(chan struct{}, 8) // preparation is not the load
	for i, p := range from {
		wg.Go(func() {
			gate <- struct{}{}
			defer func() { <-gate }()
			out[i], errs[i] = g.ready(ctx, p, g.recipients(i, to))
		})
	}
	wg.Wait()
	if err := errors.Join(errs...); err != nil {
		return err
	}
	g.senders.Store(&out)
	return nil
}

// recipients returns whom sender i pays.
func (g *generator) recipients(i int, to []load.Person) []load.Person {
	switch g.cfg.Workload {
	case "transfers-hot-recipient":
		return to[:1]
	case "transfers-hot-sender":
		return to[:min(hotSpread, len(to))]
	default:
		return to[i : i+1]
	}
}

func (g *generator) ready(ctx context.Context, p load.Person, to []load.Person) (*sender, error) {
	session, err := g.client.SignIn(ctx, p.Cookie)
	if err != nil {
		return nil, err
	}
	s := &sender{Session: session, wallet: p.Wallet, beneficiary: p.Beneficiary}
	for _, r := range to {
		a := s.Do(ctx, http.MethodPost, "/v1/recipient-resolutions", struct {
			Source string      `json:"source_wallet_id"`
			To     destination `json:"destination"`
		}{p.Wallet, destination{Type: "atlas_wallet", Wallet: r.Wallet}}, "Idempotency-Key", load.NewKey())
		var resolved struct {
			Token string `json:"recipient_token"`
		}
		if a.Class() != load.Succeeded || json.Unmarshal(a.Body, &resolved) != nil {
			return nil, fmt.Errorf("resolve recipient: %s", a)
		}
		s.tokens = append(s.tokens, resolved.Token)
	}
	return s, nil
}

// renew mints new sessions and prepares again until ctx ends, so that a run may
// be longer than a step-up or a recipient token lasts.
func (g *generator) renew(ctx context.Context) error {
	tick := time.NewTicker(renewEvery)
	defer tick.Stop()
	for {
		select {
		case <-ctx.Done():
			return nil
		case <-tick.C:
		}
		if err := mint(ctx, 2*g.cfg.Senders, g.cfg.People); err != nil {
			return err
		}
		if err := g.prepare(ctx); err != nil && ctx.Err() == nil {
			return err
		}
	}
}

// mint runs dbctl loadtest-sessions, which owns the only way to make a session
// without a browser.
func mint(ctx context.Context, customers int, path string) error {
	cmd := exec.CommandContext(ctx, "bin/dbctl", "loadtest-sessions", //nolint:gosec // a fixed program of this repository
		"-customers", strconv.Itoa(customers), "-out", path)
	cmd.Stderr = os.Stderr
	if err := cmd.Run(); err != nil && ctx.Err() == nil {
		return fmt.Errorf("mint sessions: %w", err)
	}
	return nil
}

// pick returns a number below n that depends on seed and i alone, so that two
// runs with one seed send the same requests (splitmix64).
func pick(seed uint64, i int64, n int) int {
	x := seed*0x9e3779b97f4a7c15 + uint64(i) + 0x9e3779b97f4a7c15 //nolint:gosec // wraps on purpose
	x = (x ^ x>>30) * 0xbf58476d1ce4e5b9
	x = (x ^ x>>27) * 0x94d049bb133111eb
	return int((x ^ x>>31) % uint64(n)) //nolint:gosec // below n
}
```

```go
// file: cmd/loadgen/results.go

package main

import (
	"fmt"
	"io"
	"maps"
	"slices"
	"strings"
	"sync"
	"time"

	"github.com/MichaelSeveen/atlas/cmd/internal/load"
)

// operation is what one API operation did during a run.
type operation struct {
	latency load.Histogram // of answers that succeeded or were refused
	classes map[load.Class]int64
	codes   map[string]int64 // the problem codes of the answers that did not succeed
}

// results collects the answers of a run.
type results struct {
	mu  sync.Mutex
	ops map[string]*operation
}

// observe records one answer. since is when the request was due.
func (r *results) observe(name string, a load.Arrival, since time.Time, answer load.Answer) {
	took := time.Since(since)
	if !a.Measured {
		return
	}
	r.mu.Lock()
	defer r.mu.Unlock()
	if r.ops == nil {
		r.ops = map[string]*operation{}
	}
	op := r.ops[name]
	if op == nil {
		op = &operation{classes: map[load.Class]int64{}, codes: map[string]int64{}}
		r.ops[name] = op
	}
	class := answer.Class()
	op.classes[class]++
	if class == load.Succeeded || class == load.Refused {
		op.latency.Record(took)
		if class == load.Succeeded {
			return
		}
	}
	code := answer.Code
	if code == "" {
		code = answer.String()
	}
	op.codes[code]++
}

// broken returns how many answers say that the generator itself was wrong.
func (r *results) broken() int64 {
	r.mu.Lock()
	defer r.mu.Unlock()
	var n int64
	for _, op := range r.ops {
		n += op.classes[load.Broken]
	}
	return n
}

// print writes one table row for each operation. A refusal is an answer the
// API was right to give, so it has a column of its own and is not a failure.
func (r *results) print(w io.Writer, elapsed time.Duration) {
	r.mu.Lock()
	defer r.mu.Unlock()
	fmt.Fprintln(w, "| Operation | Answered/s | p50 | p95 | p99 | p99.9 | max | Succeeded | Refused | 429 | 503 | Failed | Codes |")
	fmt.Fprintln(w, "|---|---|---|---|---|---|---|---|---|---|---|---|---|")
	for _, name := range slices.Sorted(maps.Keys(r.ops)) {
		op := r.ops[name]
		var codes []string
		for _, c := range slices.Sorted(maps.Keys(op.codes)) {
			codes = append(codes, fmt.Sprintf("%s %d", c, op.codes[c]))
		}
		l := &op.latency
		fmt.Fprintf(w, "| `%s` | %s | %s | %s | %s | %s | %s | %d | %d | %d | %d | %d | %s |\n",
			name, perSecond(l.Count(), elapsed),
			millis(l.Quantile(50, 100)), millis(l.Quantile(95, 100)), millis(l.Quantile(99, 100)),
			millis(l.Quantile(999, 1000)), millis(l.Max()),
			op.classes[load.Succeeded], op.classes[load.Refused], op.classes[load.Limited],
			op.classes[load.Unavailable], op.classes[load.Failed]+op.classes[load.Broken], strings.Join(codes, ", "))
	}
}

// perSecond formats n events over d with one decimal, in whole-number arithmetic.
func perSecond(n int64, d time.Duration) string {
	ms := max(d.Milliseconds(), 1)
	tenths := n * 10_000 / ms
	return fmt.Sprintf("%d.%d", tenths/10, tenths%10)
}

// millis formats d in milliseconds with one decimal.
func millis(d time.Duration) string {
	tenths := d.Microseconds() / 100
	return fmt.Sprintf("%d.%d ms", tenths/10, tenths%10)
}
```

```go
// file: cmd/loadgen/watch.go

package main

import (
	"context"
	"encoding/json/v2"
	"errors"
	"fmt"
	"io"
	"net/http"
	"time"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/MichaelSeveen/atlas/internal/platform/diag"
)

// The reporting role reads these. db/perf/prepare.sql gives it what they need.
const (
	sampleActivity = `
		SELECT count(*) FILTER (WHERE a.state = 'active'),
		       count(*) FILTER (WHERE a.wait_event_type = 'Lock'),
		       coalesce(max(extract(epoch FROM clock_timestamp() - l.waitstart) * 1000), 0)::bigint
		FROM pg_stat_activity a
		LEFT JOIN pg_locks l ON l.pid = a.pid AND NOT l.granted
		WHERE a.usename IN ('atlas_api', 'atlas_worker')`

	datasetSize = `
		SELECT (SELECT count(*) FROM atlas_wallet.wallets),
		       (SELECT coalesce(sum(posting_seq), 0)::bigint FROM atlas_ledger.balances),
		       pg_database_size(current_database())`

	serverSettings = `
		SELECT name, current_setting(name)
		FROM pg_settings
		WHERE name IN ('server_version', 'shared_buffers', 'effective_cache_size', 'work_mem', 'max_connections',
		               'fsync', 'synchronous_commit', 'max_wal_size', 'checkpoint_timeout')
		ORDER BY name`

	topStatements = `
		SELECT calls, (total_exec_time)::bigint, (mean_exec_time * 1000)::bigint, (max_exec_time)::bigint, rows,
		       left(regexp_replace(query, '\s+', ' ', 'g'), 110)
		FROM public.pg_stat_statements
		WHERE dbid = (SELECT oid FROM pg_database WHERE datname = current_database())
		ORDER BY total_exec_time DESC
		LIMIT 10`

	queueLeft = `
		SELECT count(*) FILTER (WHERE processed_at IS NULL AND quarantined_at IS NULL),
		       count(*) FILTER (WHERE quarantined_at IS NOT NULL)
		FROM atlas_platform.outbox
		WHERE created_at >= $1`

	payoutProgress = `
		SELECT count(*),
		       count(*) FILTER (WHERE status IN ('completed', 'failed')),
		       coalesce(percentile_disc(0.50) WITHIN GROUP (ORDER BY extract(epoch FROM completed_at - created_at) * 1000)
		           FILTER (WHERE completed_at IS NOT NULL), 0)::bigint,
		       coalesce(percentile_disc(0.99) WITHIN GROUP (ORDER BY extract(epoch FROM completed_at - created_at) * 1000)
		           FILTER (WHERE completed_at IS NOT NULL), 0)::bigint,
		       coalesce(sum(inquiries), 0)::bigint
		FROM atlas_payout.payouts
		WHERE created_at >= $1`
)

// payouts is how far the payouts of a run have come.
type payouts struct {
	made, ended int64
	p50, p99    int64 // milliseconds from created to completed
	inquiries   int64 // how often the provider was asked about them
}

func payoutsSince(ctx context.Context, db *pgxpool.Pool, started time.Time) (payouts, error) {
	var p payouts
	if err := db.QueryRow(ctx, payoutProgress, started).Scan(&p.made, &p.ended, &p.p50, &p.p99, &p.inquiries); err != nil {
		return payouts{}, fmt.Errorf("read the payouts of the run: %w", err)
	}
	return p, nil
}

// watcher samples the database once a second while a run lasts.
type watcher struct {
	db                                             *pgxpool.Pool
	samples, active, waiting                       int64
	maxActive, maxWaiting, longestWaitMilliseconds int64
}

func (w *watcher) run(ctx context.Context) error {
	tick := time.NewTicker(time.Second)
	defer tick.Stop()
	for {
		select {
		case <-ctx.Done():
			return nil
		case <-tick.C:
		}
		var active, waiting, longest int64
		if err := w.db.QueryRow(ctx, sampleActivity).Scan(&active, &waiting, &longest); err != nil {
			if ctx.Err() != nil {
				return nil
			}
			return fmt.Errorf("sample the database: %w", err)
		}
		w.samples++
		w.active += active
		w.waiting += waiting
		w.maxActive = max(w.maxActive, active)
		w.maxWaiting = max(w.maxWaiting, waiting)
		w.longestWaitMilliseconds = max(w.longestWaitMilliseconds, longest)
	}
}

// numbers asks one process for its own numbers, after a collection.
func numbers(ctx context.Context, addr string) (diag.Numbers, error) {
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, "http://"+addr+"/debug/atlas?gc=1", http.NoBody)
	if err != nil {
		return diag.Numbers{}, err
	}
	resp, err := http.DefaultClient.Do(req)
	if err != nil {
		return diag.Numbers{}, fmt.Errorf("no process answers on %s: %w", addr, err)
	}
	defer resp.Body.Close()
	var n diag.Numbers
	if err := json.UnmarshalRead(io.LimitReader(resp.Body, 4<<20), &n); err != nil {
		return diag.Numbers{}, errors.New("the diagnostics answer is not JSON")
	}
	return n, nil
}

// waited returns how many values one histogram gained between two readings,
// whatever their attributes, and the smallest of its boundaries that at least
// 99 of 100 of them did not exceed: 0 when more than that were above them all.
func waited(before, after diag.Numbers, name string) (total uint64, bound int64) {
	sum := func(n diag.Numbers) (bounds []int64, counts []uint64) {
		for _, h := range n.Histograms {
			if h.Name != name {
				continue
			}
			if counts == nil {
				bounds, counts = h.Bounds, make([]uint64, len(h.Counts))
			}
			for i, c := range h.Counts {
				counts[i] += c
			}
		}
		return bounds, counts
	}
	_, old := sum(before)
	bounds, gained := sum(after)
	for i := range min(len(old), len(gained)) {
		gained[i] -= old[i]
	}
	for _, c := range gained {
		total += c
	}
	var seen uint64
	for i, b := range bounds {
		if seen += gained[i]; seen*100 >= total*99 {
			return total, b
		}
	}
	return total, 0
}

// resetStatements forgets every statement the server has counted so far.
func resetStatements(ctx context.Context, db *pgxpool.Pool) error {
	if _, err := db.Exec(ctx, "SELECT public.pg_stat_statements_reset()"); err != nil {
		return fmt.Errorf("reset the statement statistics (task perf:data prepares the database for this): %w", err)
	}
	return nil
}

// printStatements prints the statements the database spent most time on since
// resetStatements.
func printStatements(ctx context.Context, w io.Writer, db *pgxpool.Pool) error {
	fmt.Fprint(w, "\n| Calls | Total ms | Mean µs | Max ms | Rows | Statement |\n|---|---|---|---|---|---|\n")
	return printRows(ctx, w, db, topStatements, 6)
}

func printRows(ctx context.Context, w io.Writer, db *pgxpool.Pool, query string, columns int) error {
	rows, err := db.Query(ctx, query, pgx.QueryResultFormats{pgx.TextFormatCode})
	if err != nil {
		return err
	}
	defer rows.Close()
	for rows.Next() {
		fmt.Fprint(w, "|")
		for _, v := range rows.RawValues()[:columns] {
			fmt.Fprintf(w, " %s |", v)
		}
		fmt.Fprintln(w)
	}
	return rows.Err()
}
```

```go
// file: cmd/loadgen/once.go

package main

import (
	"context"
	"encoding/json/v2"
	"fmt"
	"io"
	"net/http"
	"time"

	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/MichaelSeveen/atlas/cmd/internal/load"
)

// once times one long job from the request that starts it: the import of a
// settlement file, or a statement.
func (g *generator) once(ctx context.Context, w io.Writer, db *pgxpool.Pool) error {
	people, err := load.ReadPeople(g.cfg.People)
	if err != nil {
		return err
	}
	before, err := g.processes(ctx)
	if err != nil {
		return err
	}
	started := time.Now()
	if err := g.heading(ctx, w, db, started); err != nil {
		return err
	}
	if err := resetStatements(ctx, db); err != nil {
		return err
	}
	if g.cfg.Workload == "import" {
		err = g.importFile(ctx, w, people.Finance, started)
	} else {
		err = g.statement(ctx, w, people.Customers[0], started)
	}
	if err != nil {
		return err
	}
	after, err := g.processes(ctx)
	if err != nil {
		return err
	}
	fmt.Fprintf(w, "- Worker: processor time %d ms, live heap %d KiB before and %d KiB after.\n",
		after["worker"].CPUMillis-before["worker"].CPUMillis, before["worker"].HeapBytes>>10, after["worker"].HeapBytes>>10)
	return printStatements(ctx, w, db)
}

// importFile registers a settlement file. The finance operator's session has
// the step-up settlement.files.import that P5-2 asks for: loadtest-sessions
// minted it with that, less than five minutes ago.
func (g *generator) importFile(ctx context.Context, w io.Writer, cookie string, started time.Time) error {
	s, err := g.client.SignIn(ctx, cookie)
	if err != nil {
		return err
	}
	a := s.Do(ctx, http.MethodPost, "/v1/settlement-files", struct {
		Provider string `json:"provider"`
		Object   string `json:"object_id"`
		SHA256   string `json:"content_sha256"`
		Schema   string `json:"schema_version"`
	}{"simulator", g.cfg.Object, g.cfg.ObjectSHA, "1"},
		"Idempotency-Key", load.NewKey(), "X-Atlas-Purpose", "settlement_review")
	return g.await(ctx, w, s, "import", a, "/v1/settlement-files/", "imported", "rejected", started,
		"X-Atlas-Purpose", "settlement_review")
}

func (g *generator) statement(ctx context.Context, w io.Writer, who load.Person, started time.Time) error {
	s, err := g.client.SignIn(ctx, who.Cookie)
	if err != nil {
		return err
	}
	last := started.UTC().AddDate(0, 0, -1) // both days are included in the period
	a := s.Do(ctx, http.MethodPost, "/v1/statements", struct {
		Wallet  string   `json:"wallet_id"`
		Start   string   `json:"period_start"`
		End     string   `json:"period_end"`
		Zone    string   `json:"timezone"`
		Formats []string `json:"formats"`
	}{
		who.Wallet, last.AddDate(0, 0, 1-g.cfg.Days).Format(time.DateOnly), last.Format(time.DateOnly), "UTC",
		[]string{"csv", "json", "pdf"},
	},
		"Idempotency-Key", load.NewKey())
	return g.await(ctx, w, s, "statement", a, "/v1/statements/", "ready", "failed", started)
}

// await polls what a 202 created until its status is done or failed.
func (g *generator) await(ctx context.Context, w io.Writer, s *load.Session, what string, created load.Answer,
	path, done, failed string, started time.Time, headers ...string,
) error {
	var resource struct {
		ID     string `json:"id"`
		Status string `json:"status"`
	}
	if created.Class() != load.Succeeded || json.Unmarshal(created.Body, &resource) != nil {
		return fmt.Errorf("start the %s: %s", what, created)
	}
	for resource.Status != done {
		if resource.Status == failed {
			return fmt.Errorf("the %s ended as %s", what, failed)
		}
		select {
		case <-ctx.Done():
			return ctx.Err()
		case <-time.After(250 * time.Millisecond):
		}
		a := s.Do(ctx, http.MethodGet, path+resource.ID, nil, headers...)
		if a.Class() == load.Unavailable {
			continue
		}
		if a.Class() != load.Succeeded || json.Unmarshal(a.Body, &resource) != nil {
			return fmt.Errorf("read the %s: %s", what, a)
		}
	}
	fmt.Fprintf(w, "- %s: %s from the request to `%s`, read every 250 ms.\n", what, millis(time.Since(started)), done)
	return nil
}
```

Go's HTTP client may repeat a request by itself when a kept connection turns out to be closed, because the request carries `Idempotency-Key`. The repeat has the same key and its time is part of the latency, so it changes nothing that is measured.

**Workloads**

| Name | What one arrival is | What it shows |
|---|---|---|
| `transfers-disjoint` | a transfer; every sender and every recipient is a wallet of its own | what a transfer costs |
| `transfers-hot-recipient` | a transfer into one wallet | one balance row, from the credit side |
| `transfers-hot-sender` | a transfer out of one wallet, to 64 others in turn | one balance row, from the debit side |
| `reads` | a balance or a page of history, half each | the read path |
| `payouts` | a quote and the payout that spends it; the simulator accepts | three transactions, the outbox and two platform accounts |
| `mixed` | §2, "the mix" | a day |
| `import` | one settlement file, from registration to `imported` | P5-2's bet |
| `statement` | one statement in all three formats, of 90 days or `-days`, ending yesterday | P6-6's bet: what adding up an account's whole history costs |

- A payout is NGN 100.00. P4-5's scenario table decides by the last two digits of the amount in minor units when `ATLAS_SIMULATOR_SEED` is 0, as it is in `dev.env`, and 00 is `accept`.
- Transfers move one minor unit, and a payout 10,000. A wallet's total for everything that leaves it in 24 hours is 2,000,000,000, and 1,000,000,000 of that may be payouts (P3-1, P4-4). A wallet would need 100,000 payouts in a day to be refused, so no run reaches either. The dataset's own transfers are journals without a row in `atlas_transfer`, which `atlas_wallet.outgoing` does not count.
- No workload saves a beneficiary. The dataset does: each of its 2,000 is one notice to one customer (P4-8), which waits in the outbox until a worker runs. See "Running it", point 2.
- `listTransfers` answers short pages: the dataset's transfer journals have no row in `atlas_transfer`. The report's reader must know that, so `PERFORMANCE.md` says it.
- In `transfers-hot-sender` one session sends everything. **A bet:** one session cannot slow the others, and session routes keep no rate limit (`http.md` H-12). The measurement is `mixed` alone and then `mixed` beside `transfers-hot-sender` in a second terminal, at the highest rate the latter sustains. If the 99th percentile of `getWalletBalance` in `mixed` more than doubles, take the change P3's risk list names: the limiter of R3-4 keyed by principal in front of `a.command`, 20 commands a second with a fallback of 20, and `createTransfer` and `createExternalTransfer` gain `429` in the contract first.

**Synthetic customers and sessions**

```go
// file: internal/identity/loadtest.go

package identity

import (
	"context"
	"errors"
	"fmt"
	"time"

	"github.com/jackc/pgx/v5"

	"github.com/MichaelSeveen/atlas/internal/platform/logx"
)

// The functions in this file make synthetic customers and sessions for load
// tests and drills. cmd/dbctl calls them and refuses to outside the local and
// test environments; nothing the API or the worker runs may call them.

// LoadTestCustomer is one synthetic customer and the organization that is
// theirs alone.
type LoadTestCustomer struct {
	Principal PrincipalID
	Tenant    TenantID
}

const insertLoadTestCustomers = `
	WITH people AS MATERIALIZED (
		SELECT n, uuidv7() AS principal_id, uuidv7() AS tenant_id, uuidv7() AS membership_id
		FROM generate_series($1::integer, $2::integer) AS n
	), principals AS (
		INSERT INTO atlas_identity.principals
			(principal_id, principal_type, display_name, status, authorization_version, version, created_at, updated_at)
		SELECT principal_id, 'customer', 'Load Customer ' || lpad(n::text, 7, '0'), 'active', 1, 1, $3, $3 FROM people
	), organizations AS (
		INSERT INTO atlas_identity.organizations
			(tenant_id, organization_type, display_name, normalized_name, confusable_skeleton, status,
			 authorization_version, version, created_at, updated_at)
		SELECT tenant_id, 'customer', 'Load Customer ' || lpad(n::text, 7, '0'), 'load customer ' || lpad(n::text, 7, '0'),
		       'load customer ' || lpad(n::text, 7, '0'), 'active', 1, 1, $3, $3 FROM people
	), memberships AS (
		INSERT INTO atlas_identity.memberships
			(membership_id, tenant_id, principal_id, role_id, population, status,
			 authorization_version, version, created_at, updated_at)
		SELECT membership_id, tenant_id, principal_id, 'customer_self', 'customer', 'active', 1, 1, $3, $3 FROM people
	)
	SELECT principal_id, tenant_id FROM people ORDER BY n`

// InsertLoadTestCustomers makes customers number from to number to. It runs as
// the migration role: no application role may create a principal.
func InsertLoadTestCustomers(ctx context.Context, tx pgx.Tx, from, to int, at time.Time) ([]LoadTestCustomer, error) {
	rows, err := tx.Query(ctx, insertLoadTestCustomers, from, to, at)
	if err != nil {
		return nil, fmt.Errorf("insert load test customers: %w", err)
	}
	out, err := pgx.CollectRows(rows, pgx.RowToStructByPos[LoadTestCustomer])
	if err != nil {
		return nil, fmt.Errorf("insert load test customers: %w", err)
	}
	return out, nil
}

// MintForLoadTest starts a session for a principal, as a completed sign-in
// does: through rotate, with the limits, the eviction and the audit entry that
// come with it. It takes who the session is for and what it proves from actor.
// A step-up in actor is written to the columns a completed step-up is written
// to, with this moment as the time of the authentication, and is good for the
// same five minutes. It stands in for the identity provider and for nothing
// else.
func (s *Sessions) MintForLoadTest(ctx context.Context, tx pgx.Tx, actor Actor) (logx.Secret, error) {
	if actor.PrincipalID == (PrincipalID{}) {
		return logx.Secret{}, errors.New("mint session: no principal")
	}
	started, err := s.rotate(ctx, tx, SessionID{}, newSession{
		principal: actor.PrincipalID, kind: actor.Kind, tenant: actor.TenantID,
		assurance: actor.Assurance, authTime: s.now(), stepUp: actor.StepUp,
	})
	if err != nil {
		return logx.Secret{}, fmt.Errorf("mint session: %w", err)
	}
	return started.Cookie, nil
}
```

`newSession` stands for the type of `rotate`'s last argument. R4-1 describes that argument in words (whose session it is, `auth_time`, the step-up it completes) and does not name its type or fields: use the names in the code. `rotate` writes the step-up to `step_up_action` and `step_up_verified_at`, which is where `Authenticate` reads it (R3-3), so a session minted here differs from a real one in how it came to be and in nothing a use case can see. The display names, `normalized_name` and `confusable_skeleton` are unique because the number is.

```go
// file: cmd/dbctl/loadseed.go

package main

import (
	"context"
	"errors"
	"flag"
	"fmt"
	"io"
	"net/url"
	"sync"
	"time"
	"uuid"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
	"go.opentelemetry.io/otel/metric/noop"

	"github.com/MichaelSeveen/atlas/internal/identity"
	"github.com/MichaelSeveen/atlas/internal/ledger"
	"github.com/MichaelSeveen/atlas/internal/platform/money"
	"github.com/MichaelSeveen/atlas/internal/platform/pg"
	"github.com/MichaelSeveen/atlas/internal/wallet"
)

const (
	seedHistory   = 90 * 24 * time.Hour // the postings are spread over the days before now
	seedOpening   = 1_000_000_000       // minor units each wallet is funded with
	openedAtOnce  = 100                 // wallets opened in one transaction
	hotWallets    = 100                 // one wallet in this many is hot
	hotShare      = 20                  // and the hot ones send this percentage of the transfers
	seedCustomers = 10_000              // customers inserted by one statement
)

// loadSeed is what dbctl loadtest-seed was asked for.
type loadSeed struct {
	wallets, postings, writers int
	seed                       uint64
}

func parseLoadSeed(args []string) (loadSeed, error) {
	var c loadSeed
	f := flag.NewFlagSet("loadtest-seed", flag.ContinueOnError)
	f.SetOutput(io.Discard)
	f.IntVar(&c.wallets, "wallets", 10_000, "NGN wallets, each with a customer of its own")
	f.IntVar(&c.postings, "postings", 1_000_000, "ledger postings, two for each journal")
	f.IntVar(&c.writers, "writers", 8, "connections that post side by side")
	f.Uint64Var(&c.seed, "seed", 1, "chooses the wallets of each transfer")
	if err := f.Parse(args); err != nil {
		return loadSeed{}, err
	}
	switch {
	case c.writers < 1 || c.writers > 16:
		return loadSeed{}, errors.New("-writers must be from 1 to 16")
	case c.wallets < 2*c.writers || c.wallets > 1_000_000:
		return loadSeed{}, errors.New("-wallets must be at least two for each writer and at most 1000000")
	case c.postings < 2*c.wallets || c.postings%2 != 0:
		return loadSeed{}, errors.New("-postings must be even and at least two for each wallet: every wallet is funded by a journal")
	}
	return c, nil
}

// seeder makes a dataset through the functions the product uses. Each journal
// is posted by the ledger, in a transaction of its own, so every row obeys what
// the ledger enforces. The journals of the type transfer have no row in
// atlas_transfer: they are ledger history, not transfers anybody can list.
type seeder struct {
	loadSeed
	owner   *pgx.Conn     // the migration role: it alone may create a principal
	worker  *pgxpool.Pool // the worker role: it alone may post a deposit
	ledger  *ledger.Ledger
	begin   time.Time // the time of the first journal
	ngn     money.Currency
	out     io.Writer
	started time.Time
}

func (s *seeder) run(ctx context.Context) error {
	var exists bool
	err := s.owner.QueryRow(ctx,
		`SELECT EXISTS (SELECT FROM atlas_identity.organizations WHERE normalized_name = 'load customer 0000001')`).Scan(&exists)
	if err != nil {
		return fmt.Errorf("look for an earlier dataset: %w", err)
	}
	if exists {
		return errors.New("this database already holds a load test dataset: start from an empty one (task down)")
	}
	customers, err := s.customers(ctx)
	if err != nil {
		return err
	}
	s.report("customers", len(customers))

	accounts := make([]ledger.AccountID, s.wallets)
	if err := s.split(func(from, to, _ int) error { return s.open(ctx, customers[from:to], accounts[from:to]) }); err != nil {
		return err
	}
	s.report("wallets opened", len(accounts))
	if err := s.split(func(from, to, _ int) error { return s.fund(ctx, accounts[from:to]) }); err != nil {
		return err
	}
	s.report("wallets funded", len(accounts))
	transfers := s.postings/2 - s.wallets
	err = s.split(func(from, to, writer int) error {
		share := transfers / s.writers
		if writer < transfers%s.writers {
			share++
		}
		return s.transfer(ctx, accounts[from:to], share, s.seed+uint64(writer)) //nolint:gosec // below 16
	})
	if err != nil {
		return err
	}
	s.report("transfer journals posted", transfers)
	// The planner needs statistics of the rows it now has.
	if _, err := s.owner.Exec(ctx, `ANALYZE`); err != nil {
		return fmt.Errorf("analyze: %w", err)
	}
	return nil
}

func (s *seeder) report(what string, n int) {
	fmt.Fprintf(s.out, "%s: %d after %s\n", what, n, time.Since(s.started).Round(time.Second))
}

// split runs f once for each writer, side by side, over ranges of wallets that
// do not overlap: no two writers ever wait for the same wallet.
func (s *seeder) split(f func(from, to, writer int) error) error {
	errs := make([]error, s.writers)
	var wg sync.WaitGroup
	for w := range s.writers {
		wg.Go(func() { errs[w] = f(s.wallets*w/s.writers, s.wallets*(w+1)/s.writers, w) })
	}
	wg.Wait()
	return errors.Join(errs...)
}

func (s *seeder) customers(ctx context.Context) ([]identity.LoadTestCustomer, error) {
	all := make([]identity.LoadTestCustomer, 0, s.wallets)
	for from := 1; from <= s.wallets; from += seedCustomers {
		err := pgx.BeginFunc(ctx, s.owner, func(tx pgx.Tx) error {
			some, err := identity.InsertLoadTestCustomers(ctx, tx, from, min(from+seedCustomers-1, s.wallets), s.begin)
			all = append(all, some...)
			return err
		})
		if err != nil {
			return nil, err
		}
	}
	return all, nil
}

func (s *seeder) open(ctx context.Context, customers []identity.LoadTestCustomer, accounts []ledger.AccountID) error {
	begin := func() time.Time { return s.begin }
	authz, err := identity.NewAuthorizer(begin, noop.Meter{})
	if err != nil {
		return err
	}
	wallets := wallet.New(begin, authz)
	for at := 0; at < len(customers); at += openedAtOnce {
		err := pg.InTx(ctx, s.worker, func(tx pgx.Tx) error {
			for i := at; i < min(at+openedAtOnce, len(customers)); i++ {
				w, err := wallets.Open(ctx, tx, identity.System(),
					wallet.OpenWallet{Owner: customers[i].Tenant, OwnerType: wallet.OwnerCustomer, Currency: s.ngn})
				if err != nil {
					return err
				}
				accounts[i] = w.Account
			}
			return nil
		})
		if err != nil {
			return err
		}
	}
	return nil
}

func (s *seeder) fund(ctx context.Context, accounts []ledger.AccountID) error {
	opening, err := money.NewPositive(seedOpening, s.ngn)
	if err != nil {
		return err
	}
	for _, a := range accounts {
		d := ledger.Deposit{Reference: uuid.NewV7(), Account: a, Amount: opening, Effective: s.begin, At: s.begin}
		err := pg.InTx(ctx, s.worker, func(tx pgx.Tx) error { _, err := s.ledger.PostDeposit(ctx, tx, d); return err })
		if err != nil {
			return err
		}
	}
	return nil
}

// transfer posts n transfers between the accounts, the first one in hotWallets
// of which send hotShare percent. No amount is large enough to empty a wallet.
func (s *seeder) transfer(ctx context.Context, accounts []ledger.AccountID, n int, seed uint64) error {
	hot := max(len(accounts)/hotWallets, 1)
	for i := range n {
		from := pick(seed, i, 0, len(accounts))
		if pick(seed, i, 1, 100) < hotShare {
			from = pick(seed, i, 2, hot)
		}
		to := (from + 1 + pick(seed, i, 3, len(accounts)-1)) % len(accounts)
		amount, err := money.NewPositive(int64(1+pick(seed, i, 4, 100)), s.ngn)
		if err != nil {
			return err
		}
		t := ledger.Transfer{
			Reference: uuid.NewV7(), From: accounts[from], To: accounts[to], Amount: amount,
			At: s.begin.Add(seedHistory / time.Duration(n) * time.Duration(i)).Truncate(time.Microsecond),
		}
		err = pg.InTx(ctx, s.worker, func(tx pgx.Tx) error { _, err := s.ledger.PostTransfer(ctx, tx, t); return err })
		if err != nil {
			return err
		}
	}
	return nil
}

// pick returns a number below n that depends on its arguments alone
// (splitmix64), so one seed always makes one dataset.
func pick(seed uint64, i, draw, n int) int {
	x := seed<<32 + uint64(i)*8 + uint64(draw) + 1 //nolint:gosec // wraps on purpose
	x *= 0x9e3779b97f4a7c15
	x = (x ^ x>>30) * 0xbf58476d1ce4e5b9
	x = (x ^ x>>27) * 0x94d049bb133111eb
	return int((x ^ x>>31) % uint64(n)) //nolint:gosec // below n
}

// withoutFlush returns a database URL whose sessions do not wait for the disk
// at commit. A crash of the server would lose the last journals whole, never
// half of one, and the seeder would be run again.
func withoutFlush(raw string) (string, error) {
	u, err := url.Parse(raw)
	if err != nil {
		return "", errors.New("the worker's database setting is not a URL") // its value may hold a password
	}
	q := u.Query()
	q.Set("synchronous_commit", "off")
	u.RawQuery = q.Encode()
	return u.String(), nil
}

func seedLoad(ctx context.Context, c loadSeed, ownerURL, workerURL string, now time.Time, out io.Writer) error {
	owner, err := pgx.Connect(ctx, ownerURL)
	if err != nil {
		return errors.New("connect as the migration role: " + pg.Redact(err))
	}
	defer owner.Close(ctx)
	workerURL, err = withoutFlush(workerURL)
	if err != nil {
		return err
	}
	worker, err := pg.Open(ctx, pg.Config{URL: workerURL, Application: "atlas-loadtest-seed", MaxConns: int32(c.writers)}) //nolint:gosec // at most 16
	if err != nil {
		return err
	}
	defer worker.Close()
	books, err := ledger.Open(ctx, worker, noop.Meter{})
	if err != nil {
		return err
	}
	ngn, err := money.ParseCurrency("NGN")
	if err != nil {
		return err
	}
	s := &seeder{
		loadSeed: c, owner: owner, worker: worker, ledger: books,
		begin: now.Add(-seedHistory), ngn: ngn, out: out, started: time.Now(),
	}
	return s.run(ctx)
}
```

```go
// file: cmd/dbctl/loadpeople.go

package main

import (
	"bytes"
	"context"
	"crypto/sha256"
	"encoding/csv"
	"encoding/hex"
	"encoding/json/v2"
	"errors"
	"fmt"
	"io"
	"os"
	"path/filepath"
	"strconv"
	"time"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/MichaelSeveen/atlas/cmd/internal/load"
	"github.com/MichaelSeveen/atlas/internal/identity"
	"github.com/MichaelSeveen/atlas/internal/payout"
	"github.com/MichaelSeveen/atlas/internal/platform/logx"
	"github.com/MichaelSeveen/atlas/internal/platform/objects"
	"github.com/MichaelSeveen/atlas/internal/platform/pg"
	"github.com/MichaelSeveen/atlas/internal/settlement"
	"github.com/MichaelSeveen/atlas/internal/wallet"
)

// payable is how many of the synthetic customers get a beneficiary and a
// funding instruction. It bounds how many can sign in at once.
const payable = 2_000

// customer is one synthetic customer with what a load test needs of theirs.
type customer struct {
	Principal identity.PrincipalID
	Tenant    identity.TenantID
	Wallet    wallet.ID
}

// The first customers by number. It reads three modules' tables and runs as
// the migration role, which owns them: a tool may, a module may not.
const loadCustomers = `
	SELECT m.principal_id, o.tenant_id, w.wallet_id
	FROM atlas_identity.organizations o
	JOIN atlas_identity.memberships m ON m.tenant_id = o.tenant_id
	JOIN atlas_wallet.wallets w ON w.owner_id = o.tenant_id AND w.currency = 'NGN'
	WHERE o.normalized_name BETWEEN 'load customer 0000001' AND 'load customer ' || lpad($1::integer::text, 7, '0')
	ORDER BY o.normalized_name`

func firstCustomers(ctx context.Context, owner *pgx.Conn, n int) ([]customer, error) {
	rows, err := owner.Query(ctx, loadCustomers, n)
	if err != nil {
		return nil, fmt.Errorf("read load test customers: %w", err)
	}
	all, err := pgx.CollectRows(rows, pgx.RowToStructByPos[customer])
	if err != nil {
		return nil, fmt.Errorf("read load test customers: %w", err)
	}
	if len(all) < n {
		return nil, fmt.Errorf("the database holds %d load test customers and %d are needed: run dbctl loadtest-seed first", len(all), n)
	}
	return all, nil
}

// actor returns c as a request of theirs would arrive, with the step-up s
// completed at at, or with none when s is empty.
func (c customer) actor(s identity.StepUp, at time.Time) identity.Actor {
	a := identity.Actor{
		PrincipalID: c.Principal, TenantID: c.Tenant, Kind: identity.KindCustomer,
		Assurance: identity.AssuranceBaseline, Purpose: identity.PurposeSelfService,
	}
	if s != "" {
		a.Assurance, a.StepUp, a.StepUpAt = identity.AssuranceSteppedUp, s, at
	}
	return a
}

// seedPayable gives the first customers a bank account to pay and a reference
// to be paid by, through the use cases the API calls. payouts and settlements
// must have been built with a clock that says created, 48 hours before now, so
// that the 24 hours a new beneficiary waits (D-27) are over.
func seedPayable(ctx context.Context, api *pgxpool.Pool, payouts *payout.Service, settlements *settlement.Service,
	customers []customer, created time.Time,
) error {
	for i, c := range customers {
		// Synthetic: the simulator's first institution and a ten-digit number.
		account := payout.CreateBeneficiary{
			Name: "Load Beneficiary", Institution: "SIM001", Account: logx.NewSecret(fmt.Sprintf("%010d", i+1)),
		}
		err := pg.InTx(ctx, api, func(tx pgx.Tx) error {
			if _, err := payouts.CreateBeneficiary(ctx, tx, c.actor(identity.StepUpBeneficiaryCreate, created), account); err != nil {
				return err
			}
			_, _, err := settlements.CreateInstruction(ctx, tx, c.actor("", time.Time{}), c.Wallet)
			return err
		})
		if err != nil {
			return fmt.Errorf("prepare customer %d: %w", i+1, err)
		}
	}
	return nil
}

// mintSessions signs customers in and writes their sessions to path. Every
// customer's session carries a step-up for a payout, unless stepUp is false.
// The workforce's always carry theirs: a session holds one step-up at a time, so
// the member of operations who asks for an approval and executes it has two.
func mintSessions(ctx context.Context, owner *pgx.Conn, api *pgxpool.Pool, sessions *identity.Sessions,
	n int, stepUp bool, path string, now time.Time,
) error {
	customers, err := firstCustomers(ctx, owner, n)
	if err != nil {
		return err
	}
	var people load.People
	for _, c := range customers {
		var beneficiary payout.BeneficiaryID
		err := owner.QueryRow(ctx, `
			SELECT beneficiary_id FROM atlas_payout.beneficiaries
			WHERE owner_id = $1 AND deactivated_at IS NULL
			ORDER BY beneficiary_id LIMIT 1`, c.Tenant).Scan(&beneficiary)
		if err != nil {
			return fmt.Errorf("find a beneficiary: %w", err)
		}
		actor := c.actor("", time.Time{})
		if stepUp {
			actor = c.actor(identity.StepUpPayoutCreate, now)
		}
		cookie, err := mintOne(ctx, api, sessions, actor)
		if err != nil {
			return err
		}
		people.Customers = append(people.Customers, load.Person{
			Cookie: cookie, Wallet: c.Wallet.String(), Beneficiary: beneficiary.String(),
		})
	}
	for _, staff := range []struct {
		role   string
		stepUp identity.StepUp
		cookie *string
	}{
		{"finance_operator", identity.StepUpSettlementFilesImport, &people.Finance},
		{"operations", identity.StepUpRequestResume, &people.Requester},
		{"risk_analyst", identity.StepUpDecideApproval, &people.Approver},
		{"operations", identity.StepUpExecuteApproval, &people.Executor},
	} {
		var member identity.PrincipalID
		err := owner.QueryRow(ctx, `
			SELECT principal_id FROM atlas_identity.principal_roles
			WHERE role_id = $1 AND status = 'active'
			ORDER BY principal_id LIMIT 1`, staff.role).Scan(&member)
		if err != nil {
			return fmt.Errorf("find a member of the workforce with the role %s: %w", staff.role, err)
		}
		// Level 2 is what a workforce sign-in asks for (D-10).
		*staff.cookie, err = mintOne(ctx, api, sessions, identity.Actor{
			PrincipalID: member, Kind: identity.KindWorkforce, Assurance: identity.AssuranceSteppedUp,
			StepUp: staff.stepUp, StepUpAt: now,
		})
		if err != nil {
			return err
		}
	}
	return writePeople(path, people)
}

func mintOne(ctx context.Context, api *pgxpool.Pool, sessions *identity.Sessions, actor identity.Actor) (string, error) {
	var cookie string
	err := pg.InTx(ctx, api, func(tx pgx.Tx) error {
		secret, err := sessions.MintForLoadTest(ctx, tx, actor)
		cookie = secret.Reveal()
		return err
	})
	return cookie, err
}

// writePeople replaces the file at path in one step, so that a reader never
// sees half of it. The file holds live session cookies: only its owner may
// read it. Windows ignores the mode; there the directory's own rights protect
// it, and the sessions end after minutes of not being used.
func writePeople(path string, people load.People) error {
	raw, err := json.Marshal(people)
	if err != nil {
		return errors.New("encode sessions")
	}
	if err := os.MkdirAll(filepath.Dir(path), 0o700); err != nil {
		return err
	}
	next := path + ".new"
	if err := os.WriteFile(next, raw, 0o600); err != nil {
		return err
	}
	return os.Rename(next, path)
}

// loadFile is a settlement file made for a load test.
type loadFile struct {
	Object string `json:"object_id"`
	SHA256 string `json:"content_sha256"`
	Bytes  int    `json:"bytes"`
}

// buildLoadFile writes a settlement file (P5-2) of n deposit lines of one minor
// unit each, over the funding references in turn. id makes its line
// identifiers unlike those of every other file.
func buildLoadFile(id string, references []string, n int, now time.Time) ([]byte, error) {
	var buf bytes.Buffer
	w := csv.NewWriter(&buf)
	end := now.UTC().Truncate(time.Second)
	at := end.Add(-time.Hour).Format(time.RFC3339) // when each deposit happened: inside the period
	_ = w.Write([]string{"H", settlement.Provider, "NGN", end.Add(-24 * time.Hour).Format(time.RFC3339), end.Format(time.RFC3339), id})
	for i := range n {
		_ = w.Write([]string{"L", id + "-" + strconv.Itoa(i+1), "deposit", references[i%len(references)], "1", "0", at})
	}
	total := strconv.Itoa(n)
	_ = w.Write([]string{"T", total, total, "0", "0"})
	w.Flush() // Write keeps its first error, and Error returns it
	if err := w.Error(); err != nil {
		return nil, fmt.Errorf("write settlement file: %w", err)
	}
	if n > 1_000_000 || buf.Len() > 64<<20 {
		return nil, errors.New("the file would be over the 1,000,000 lines or the 64 MiB an import accepts")
	}
	return buf.Bytes(), nil
}

func putLoadFile(ctx context.Context, owner *pgx.Conn, store *objects.Store, object objects.ID, id string, n int, now time.Time) (loadFile, error) {
	rows, err := owner.Query(ctx, `
		SELECT reference FROM atlas_settlement.funding_instructions ORDER BY reference LIMIT $1`, payable)
	if err != nil {
		return loadFile{}, fmt.Errorf("read funding references: %w", err)
	}
	references, err := pgx.CollectRows(rows, pgx.RowTo[string])
	if err != nil {
		return loadFile{}, fmt.Errorf("read funding references: %w", err)
	}
	if len(references) == 0 {
		return loadFile{}, errors.New("no funding reference exists: run dbctl loadtest-seed first")
	}
	body, err := buildLoadFile(id, references, n, now)
	if err != nil {
		return loadFile{}, err
	}
	if err := store.Put(ctx, object, bytes.NewReader(body), int64(len(body))); err != nil {
		return loadFile{}, fmt.Errorf("store settlement file: %w", err)
	}
	sum := sha256.Sum256(body)
	return loadFile{Object: object.String(), SHA256: hex.EncodeToString(sum[:]), Bytes: len(body)}, nil
}

func (f loadFile) print(w io.Writer, asJSON bool) error {
	if asJSON {
		return json.MarshalWrite(w, f)
	}
	_, err := fmt.Fprintf(w, "OBJECT=%s SHA256=%s (%d bytes)\n", f.Object, f.SHA256, f.Bytes)
	return err
}
```

- `cmd/dbctl/main.go` gains three commands. Each starts with the same check, before any connection is opened: `ATLAS_ENV` is `local` or `test`, or the error names the variable. It is the only thing between a database password and a session with a step-up nobody made, so it comes first in each command and test 10 holds it.
  - `loadtest-seed -wallets N -postings M -writers W -seed S`: `parseLoadSeed`, `seedLoad`, then `seedPayable` for the first `min(payable, N)` customers.
  - `loadtest-sessions -customers N -step-up=true -out PATH`: `mintSessions`. The four workforce sessions belong to the personas P5-5 and P6-9 added to `db/seeds/dev.sql`; without one of them the command fails and names the role.
  - `loadtest-file -lines N -json`: `putLoadFile` with `objects.NewID()` and, as `id`, the first eight characters of `rand.Text()` in lower case.
- They read, beside what `dbctl` has:
  - `ATLAS_DATABASE_URL`, because sessions, beneficiaries and funding instructions are written by the API's role, and the identity keys, both with the parsers of `cmd/api/config.go`;
  - `ATLAS_PAYOUT_ACCOUNT_SEALING_KEYS` through `payout.NewSealingKeys`, and `ATLAS_PAYOUT_DIGEST_KEY`. `cmd/dbctl/config.go` reads both already (P4-2, P4-7). Nothing here opens a sealed number, so no command of these three asks for the opening keys;
  - for `loadtest-file` alone, `ATLAS_OBJECTS_ENDPOINT` and `ATLAS_OBJECTS_BUCKET` with the parsers of `cmd/worker/config.go` (P5-0), and a key of its own: `ATLAS_LOADTEST_OBJECTS_ACCESS_KEY_ID` (`String`) and `ATLAS_LOADTEST_OBJECTS_SECRET_KEY` (`Secret`). It borrows no process's key.

  Move a parser two programs need into `internal/platform/env` or the module that owns the setting; do not copy it.
- `payout.New` (P4-4) takes the clock, the authorizer, a `*ledger.Ledger`, the sealing keys and the digest key: open the ledger on the API's pool, as `cmd/api` does. `settlement.New` (P5-1) takes the clock and the authorizer. Give both the clock that says `created`.
- The programs that `perf:processes` and the drills start read `deploy/local/dev.env` whole, so `ATLAS_IDEMPOTENCY_HASH_KEY` and the sealing keys of the API, and the opening keys (P4-2) and `ATLAS_MAIL_URL` and `ATLAS_MAIL_SECRET` (P4-8) of the worker, reach them without a line here. The simulator answers for the mail service too, at the same address: a worker that runs without it gives its notices up after their attempts, and `reconcile` counts those as messages given up.
- `payout.Service.CreateBeneficiary`, `settlement.Service.CreateInstruction` and `objects.Store.Put` are called as P4-2, P5-1 and P5-0 define them. If the merged code has another name, the merged code wins.
- Opening a wallet locks no balance row, so a hundred of them in one transaction break no lock order (G-29). Every journal has a transaction of its own.

**The key of `loadtest-file`.** `atlas-local-loadtest` may write to the settlement bucket and do nothing else: it cannot read a file, not even its own, and it has no right to the bucket of statements. `deploy/local/dev.env` gains `ATLAS_LOADTEST_OBJECTS_ACCESS_KEY_ID=atlas-local-loadtest` and `ATLAS_LOADTEST_OBJECTS_SECRET_KEY=dev-only-objects-loadtest-secret`. `task up` does not make the key. `perf:data` does, below, with P5-0's task `objects:key`, which runs

```text
/garage key info atlas-local-loadtest > /dev/null 2>&1 || /garage key import --yes -n loadtest atlas-local-loadtest dev-only-objects-loadtest-secret
/garage bucket allow --write atlas-settlement-local --key atlas-local-loadtest
```

in the store's container. `drill:data` calls `perf:data`, so the drills have it too. The key exists on a local stack and nowhere else: only `loadtest-file` reads it, and that command refuses outside `local` and `test`. Like P5-0's commands, these were not run against a store.

**A bet:** the seeder posts fast enough that the reference dataset is made in one sitting. It prints the seconds of every stage. If 5,000,000 postings take more than two hours on the machine, raise `-writers` to 16; if that does not help, the ledger gains no bulk function: the reference dataset is then made once, and kept with `backup.sh`.

**Diagnostics**

```go
// file: internal/platform/diag/diag.go

// Package diag serves a process's own numbers and profiles to a load test or a
// drill on the same machine. A process serves it only on a loopback address
// and only in the local and test environments; nothing in it is authenticated.
package diag

import (
	"context"
	"encoding/json/v2"
	"fmt"
	"net"
	"net/http"
	"net/http/pprof"
	"net/netip"
	"runtime"
	"runtime/metrics"
	"time"

	"github.com/jackc/pgx/v5/pgxpool"
	sdkmetric "go.opentelemetry.io/otel/sdk/metric"
	"go.opentelemetry.io/otel/sdk/metric/metricdata"
)

// Numbers is the answer of GET /debug/atlas.
type Numbers struct {
	Goroutines int         `json:"goroutines"`
	HeapBytes  uint64      `json:"heap_bytes"` // live heap after the last collection
	CPUMillis  int64       `json:"cpu_ms"`     // processor time used so far, as of the last collection
	Pool       Pool        `json:"pool"`
	Histograms []Histogram `json:"histograms"`
}

// Pool is the state of the process's connection pool.
type Pool struct {
	Max        int32 `json:"max"`
	Acquired   int32 `json:"acquired"`
	Waited     int64 `json:"waited"`    // acquisitions that found no idle connection
	WaitMillis int64 `json:"wait_ms"`   // how long those waited together
	Cancelled  int64 `json:"cancelled"` // acquisitions given up before a connection was free
}

// Histogram is one instrument with one set of attributes. Counts has one entry
// more than Bounds: Counts[i] values were at most Bounds[i], the last above all.
type Histogram struct {
	Name       string            `json:"name"`
	Attributes map[string]string `json:"attributes"`
	Bounds     []int64           `json:"bounds"`
	Counts     []uint64          `json:"counts"`
}

// Handler serves GET /debug/atlas and the profiles under /debug/pprof/. reader
// must be registered with the process's meter provider.
func Handler(pool *pgxpool.Pool, reader *sdkmetric.ManualReader) http.Handler {
	mux := http.NewServeMux()
	mux.HandleFunc("GET /debug/pprof/", pprof.Index)
	mux.HandleFunc("GET /debug/pprof/profile", pprof.Profile)
	mux.HandleFunc("GET /debug/pprof/trace", pprof.Trace)
	mux.HandleFunc("GET /debug/atlas", func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Query().Get("gc") == "1" {
			runtime.GC() // so that the heap is what is live and the processor time is current
		}
		n, err := read(r.Context(), pool, reader)
		if err != nil {
			http.Error(w, "metrics unavailable", http.StatusInternalServerError)
			return
		}
		w.Header().Set("Content-Type", "application/json")
		_ = json.MarshalWrite(w, n) // a reader that has gone away needs no answer
	})
	return mux
}

func read(ctx context.Context, pool *pgxpool.Pool, reader *sdkmetric.ManualReader) (Numbers, error) {
	samples := []metrics.Sample{
		{Name: "/gc/heap/live:bytes"},
		{Name: "/cpu/classes/total:cpu-seconds"},
		{Name: "/cpu/classes/idle:cpu-seconds"},
	}
	metrics.Read(samples)
	stat := pool.Stat()
	n := Numbers{
		Goroutines: runtime.NumGoroutine(),
		HeapBytes:  samples[0].Value.Uint64(),
		CPUMillis:  int64((samples[1].Value.Float64() - samples[2].Value.Float64()) * 1000),
		Pool: Pool{
			Max: stat.MaxConns(), Acquired: stat.AcquiredConns(), Waited: stat.EmptyAcquireCount(),
			WaitMillis: stat.EmptyAcquireWaitTime().Milliseconds(), Cancelled: stat.CanceledAcquireCount(),
		},
	}
	var all metricdata.ResourceMetrics
	if err := reader.Collect(ctx, &all); err != nil {
		return Numbers{}, err
	}
	for _, scope := range all.ScopeMetrics {
		for _, m := range scope.Metrics {
			switch data := m.Data.(type) {
			case metricdata.Histogram[int64]:
				n.Histograms = append(n.Histograms, histograms(m.Name, data)...)
			case metricdata.Histogram[float64]: //nolint:forbidigo // the SDK's type; a metric is not money
				n.Histograms = append(n.Histograms, histograms(m.Name, data)...)
			}
		}
	}
	return n, nil
}

func histograms[N int64 | float64](name string, data metricdata.Histogram[N]) []Histogram { //nolint:forbidigo // as above
	out := make([]Histogram, 0, len(data.DataPoints))
	for _, p := range data.DataPoints {
		h := Histogram{Name: name, Attributes: map[string]string{}, Counts: p.BucketCounts}
		for _, kv := range p.Attributes.ToSlice() {
			h.Attributes[string(kv.Key)] = kv.Value.Emit()
		}
		for _, b := range p.Bounds {
			h.Bounds = append(h.Bounds, int64(b))
		}
		out = append(out, h)
	}
	return out
}

// Serve answers on addr until the returned function is called. An address
// that is not on this machine's loopback interface is refused.
func Serve(addr string, h http.Handler) (stop func(context.Context) error, err error) {
	at, err := netip.ParseAddrPort(addr)
	if err != nil || !at.Addr().IsLoopback() {
		return nil, fmt.Errorf("diagnostics address %q is not a loopback address and port", addr)
	}
	l, err := net.Listen("tcp", addr)
	if err != nil {
		return nil, fmt.Errorf("listen for diagnostics: %w", err)
	}
	s := &http.Server{Handler: h, ReadHeaderTimeout: 5 * time.Second}
	go func() { _ = s.Serve(l) }() // it returns when stop is called; nothing depends on it
	return s.Shutdown, nil
}
```

- `internal/platform/telemetry`: `Options` gains `Reader sdkmetric.Reader`, registered as a second reader when it is not nil.
- `cmd/api/config.go` and `cmd/worker/config.go`: `ATLAS_API_DIAGNOSTICS_ADDR` and `ATLAS_WORKER_DIAGNOSTICS_ADDR`, optional. Set in any environment but `local` and `test`, it is an error. `run` creates a `sdkmetric.NewManualReader()` only when it is set, passes it to telemetry, calls `diag.Serve` once the pool is open, and stops it before the pool closes.
- `deploy/local/dev.env`: `127.0.0.1:18190` for the API, `127.0.0.1:18191` for the worker. (18090 is the simulator's.)
- The report of a run reads `atlas.outbox.wait` (P4-6). The histogram of captures, and the line that prints it, are added by P7-2.

**What the database is asked**

```sql
-- file: db/perf/prepare.sql
-- What a load test reads about the server itself. task perf:data runs this as
-- the superuser of the local database. No migration has it and no other
-- database gets it: the reporting role sees none of this anywhere else.

CREATE EXTENSION IF NOT EXISTS pg_stat_statements WITH SCHEMA public;

-- Other sessions' states, waits and statements.
GRANT pg_read_all_stats TO atlas_reporting_read WITH INHERIT TRUE;
GRANT EXECUTE ON FUNCTION public.pg_stat_statements_reset(oid, oid, bigint, boolean) TO atlas_reporting_read;

-- Whether the queue is empty, and how many messages a topic had. No payload
-- and no identifier is readable.
GRANT SELECT (topic, created_at, processed_at, quarantined_at) ON atlas_platform.outbox TO atlas_reporting_read;
```

`deploy/local/compose.yaml`: the `command` of `postgres` gains `"-c", "shared_preload_libraries=pg_stat_statements"`. The library ships with the image. Without the extension it costs a little shared memory; `db:drill`'s restored server does not load it, and needs to not: the setting is on the command line, not in the data directory.

**Sign-in**

```ts
// file: apps/web/e2e/sign-in-timing.ts

import { chromium } from "@playwright/test";
import { signIn } from "./personas";

// Times real sign-ins, one after another: the redirect to the provider, its
// form with the password, the callback, and the first page. It is not a
// journey and asserts nothing.
const rounds = 20;

const browser = await chromium.launch();
const took: number[] = [];
for (let i = 0; i < rounds; i++) {
  // A new context each time, so the provider remembers nobody.
  const context = await browser.newContext();
  const page = await context.newPage();
  const start = performance.now();
  await signIn(page, "customer");
  took.push(performance.now() - start);
  await context.close();
}
await browser.close();
took.sort((a, b) => a - b);
const at = (share: number) => Math.round(took[Math.min(rounds - 1, Math.floor(rounds * share))] ?? 0);
console.log(`sign-in, ${rounds} one after another: p50 ${at(0.5)} ms, slowest ${at(1)} ms`);
```

`signIn` is the helper of R5-4's `personas`; use its real name and arguments. If R5-4's spike chose chromedp, write the same twenty rounds there. The number includes the browser and the form being filled in, and `PERFORMANCE.md` says so.

**Taskfile**

```yaml
# file: Taskfile.yml (added under tasks)
  build:
    desc: Build every Go program into bin/. A drill and a load run use these and not go run, so that their reports know the commit.
    cmds:
      - go build -o bin/ ./cmd/...

  perf:data:
    desc: Empty the local stack and make a dataset. task perf:data WALLETS=10000 POSTINGS=1000000 WRITERS=8
    cmds:
      - task: down
      - task: up
      - task: objects:key
        vars: { GARAGE: '{{.COMPOSE}} exec -T objects /garage', BUCKET: $ATLAS_OBJECTS_BUCKET, NAME: loadtest, ID: $ATLAS_LOADTEST_OBJECTS_ACCESS_KEY_ID, SECRET: $ATLAS_LOADTEST_OBJECTS_SECRET_KEY, RIGHTS: --write }
      - task: build
      - '{{.COMPOSE}} exec -T postgres sh -c ''psql -v ON_ERROR_STOP=1 -q -U "$POSTGRES_USER" -d "$POSTGRES_DB" -f /database/perf/prepare.sql'''
      - bin/dbctl loadtest-seed -wallets {{.WALLETS | default "10000"}} -postings {{.POSTINGS | default "1000000"}} -writers {{.WRITERS | default "8"}}
      - bin/dbctl verify

  perf:processes:
    desc: Run the simulator, the worker and the API from bin/ until interrupted. The load runs in a second terminal.
    deps: [perf:simulator, perf:worker, perf:api]

  perf:simulator:
    internal: true
    cmds:
      - bin/simulator

  perf:worker:
    internal: true
    cmds:
      - bin/worker
    env:
      ATLAS_LEDGER_VERIFY_INTERVAL: 24h   # a full verification is measured by itself (P7-3), not inside another run

  perf:api:
    internal: true
    cmds:
      - bin/api

  perf:run:
    internal: true
    requires:
      vars: [WORKLOAD, MACHINE]
    vars:
      SENDERS: '{{.SENDERS | default "256"}}'
    cmds:
      - bin/dbctl loadtest-sessions -customers {{mul .SENDERS 2}} -out tmp/loadtest-people.json
      - '{{.COMPOSE}} exec -T postgres cat /sys/fs/cgroup/cpu.stat /sys/fs/cgroup/memory.peak'
      - bin/loadgen -workload {{.WORKLOAD}} -machine '{{.MACHINE}}' -senders {{.SENDERS}} -rate {{.RATE | default "50"}} -duration {{.DURATION | default "2m"}} {{.FLAGS | default ""}}
      - '{{.COMPOSE}} exec -T postgres cat /sys/fs/cgroup/cpu.stat /sys/fs/cgroup/memory.peak'
      - bin/dbctl verify

  perf:transfers-disjoint:
    desc: Transfers between wallets that share nothing. task perf:transfers-disjoint RATE=100 MACHINE='...'
    cmds:
      - task: perf:run
        vars: { WORKLOAD: transfers-disjoint }

  perf:transfers-hot-recipient:
    desc: Transfers into one wallet.
    cmds:
      - task: perf:run
        vars: { WORKLOAD: transfers-hot-recipient }

  perf:transfers-hot-sender:
    desc: Transfers out of one wallet.
    cmds:
      - task: perf:run
        vars: { WORKLOAD: transfers-hot-sender }

  perf:reads:
    desc: Balances and history.
    cmds:
      - task: perf:run
        vars: { WORKLOAD: reads }

  perf:payouts:
    desc: Quotes and payouts that the simulator accepts.
    cmds:
      - task: perf:run
        vars: { WORKLOAD: payouts }

  perf:mixed:
    desc: The mix of P7 §2.
    cmds:
      - task: perf:run
        vars: { WORKLOAD: mixed }

  perf:soak:
    desc: The mix for an hour, or for DURATION.
    cmds:
      - task: perf:run
        vars: { WORKLOAD: mixed, DURATION: '{{.DURATION | default "1h"}}' }

  perf:import:
    desc: One settlement file. First bin/dbctl loadtest-file -lines 200000, then OBJECT= and SHA256= as it prints them.
    requires:
      vars: [OBJECT, SHA256]
    cmds:
      - task: perf:run
        vars: { WORKLOAD: import, FLAGS: '-object {{.OBJECT}} -object-sha256 {{.SHA256}}' }

  perf:statement:
    desc: One statement of 90 days, or of DAYS.
    cmds:
      - task: perf:run
        vars: { WORKLOAD: statement, FLAGS: '-days {{.DAYS | default "90"}}' }

  perf:sign-in:
    desc: Twenty real sign-ins, one after another. Needs task run:web and perf:processes.
    dir: apps/web
    cmds:
      - bun e2e/sign-in-timing.ts
```

**`dbctl verify` gets a statement timeout of its own.** It connects as the worker's role, whose limit is 5 s, and a million postings may not fit in that. Add the flag `-statement-timeout`, a duration, default `2h`, from `1ms` to `24h`. Both of its transactions, the one of `ledger.Verify` and the one of `VerifyHolds` (P4-1 made it call that), begin with a call of this, beside the command in `cmd/dbctl`:

```go
// limitStatements gives the rest of the transaction a statement timeout of its
// own. It is explicit and never 0: a run that will not end is an error
// somebody sees. A finding locks the balances it is about, and after a long
// run it must not be lost to a row that was busy for the role's 250 ms.
func limitStatements(ctx context.Context, tx pgx.Tx, limit time.Duration) error {
	_, err := tx.Exec(ctx, `SELECT set_config('statement_timeout', $1, true), set_config('lock_timeout', '10s', true)`,
		strconv.FormatInt(limit.Milliseconds(), 10))
	if err != nil {
		return fmt.Errorf("set the statement timeout: %w", err)
	}
	return nil
}
```

`true` ends the settings with the transaction. The worker's scheduled run gets nothing of the kind (§2).

**`docs/engineering/PERFORMANCE.md`** begins with these sections, in this order, and no number of ours:

1. *How to read this.* Four sentences: constant arrival rate; latency from the moment due; a refusal is an answer; the generator shares the machine with everything it measures, so these are not the numbers of a deployment.
2. *Targets*, as the PRD gives them for a reference environment ("targets to validate and adjust, not production promises"): internal transfers, 99.9 % with a durable status within 750 ms; balance reads, 99.9 % under 300 ms; outbox messages, 99 % handled within 30 s; invariant violations, none; recovery point 5 minutes and recovery time 60 minutes. Beside each: the workload or drill that measures it, and an empty cell.
3. *Runs*: one heading for each workload, empty.
4. *Hot rows*, *Verification at size*, *Drills*, *Rebuild*: headings, filled by P7-2 to P7-4.
5. *What each number does not say.*

**Tests first**

In `cmd/internal/load`:

1. `TestHistogramBucketsCoverEveryLatencyOnce` — every bucket's upper bound falls in that bucket, and one microsecond more in the next.
2. `TestQuantilesMatchASortedList` — 100,000 values of a fixed sequence: p50, p95, p99 and p99.9 are never below the value of the sorted list and less than 1/128 above it; the maximum is exact.
3. `TestScheduleDoesNotWaitForAnswers` — `testing/synctest`; rate 100, warm-up 1 s, duration 2 s, a server that answers nothing from second 1 to second 2: 300 calls, 200 offered, 0 dropped, and the longest latency is 1 s. A generator that waited would report one slow call.
4. `TestArrivalsPastTheInFlightLimitAreCounted` — rate 10 for 1 s, limit 3, work of 10 s: 10 offered, 7 dropped.

In `cmd/loadgen`:

5. `TestARunNamesItsMachine` — `parse` without `-machine`: an error that names it. With an unknown workload: an error that lists the eight. `import` without `-object`, `-rate 0` and `-days 0`: an error that names the flag.
6. `TestMixIsTheStatedMix` — `pick(2, i, 100)` for `i` from 0 to 99,999: the shares of the four branches are within half a point of 70, 15, 5 and 10. The same seed gives the same sequence twice.
7. `TestEveryRequestCarriesWhatABrowserSends` — against an `httptest.Server` that stands for the API: each `POST` has the cookie, the CSRF token of `GET /v1/me` and an `Idempotency-Key` never seen before; each `GET` has the cookie and no key.
8. `TestRefusalsAreNotFailures` — answers 201, 422, 409, 429, 503, 500, 401 and a closed connection: one succeeded, two refused, one limited, one unavailable, two failed, one broken; the latency histogram holds three.

In `cmd/dbctl` and `internal/identity` (`pgtest`):

9. `TestLoadTestSeedObeysTheLedger` — 40 wallets, 1,000 postings, 4 writers: `sum(posting_seq)` is 1,000, 460 journals of type `transfer`, 40 of type `deposit`; `AssertConsistent`. A second run is refused and changes nothing.
10. `TestLoadTestCommandsRefuseOtherEnvironments` — `ATLAS_ENV` absent, `staging` and `production-reference`: each of the three commands fails, names the variable and opens no connection. P5-0's `TestAProcessReadsNoStoreKeyButItsOwn`, as P6-6 extends it, gains the two settings of `ATLAS_LOADTEST_OBJECTS_`: neither the API, the worker nor the simulator asks for them, and the five key identifiers of `dev.env` differ, and the five secrets.
11. `TestMintedSessionIsAnOrdinarySession` — the minted cookie passes `Sessions.Authenticate`; the actor has the customer's organization and, when asked, a step-up for `payout.create` that `SteppedUpFor` accepts at 4 min 59 s and refuses at 5 min; the eleventh session ends the first (`DECISIONS.md` 6.8). The finance operator's registers a settlement file, and with a clock 5 min later gets `STEP_UP_REQUIRED`. The requester's and the executor's belong to one principal and the approver's to another.
12. `TestLoadFileIsImportable` — `buildLoadFile` with 1,000 lines and three references passes P5-2's validating pass; with 2,000,000 lines it is refused for its size.

In `internal/platform/diag`:

13. `TestDiagnosticsListenOnLoopbackOnly` — `0.0.0.0:0`, `:18190` and `10.0.0.1:18190` are refused; `127.0.0.1:0` serves.
14. `TestDiagnosticsReportTheProcessesNumbers` — a histogram with boundaries 10 and 20 and the values 5, 15 and 25: counts 1, 1, 1; `goroutines` is above zero; `pool.max` is the pool's.
15. `TestDiagnosticsAreRefusedInProduction` — in `cmd/api` and `cmd/worker`: the address set with `ATLAS_ENV=production-reference` fails `load` and names the variable.

**Running it**

1. Commit first: a report from a changed tree says so and is not recorded.
2. `task perf:data`, then `task perf:processes` in one terminal and the workload in another. Nothing else runs on the machine. The dataset's audit entries begin 90 days ago, so the worker of P6-7 seals about 90 days in its first minutes: wait until `SELECT max(day) FROM atlas_platform.audit_manifests` is yesterday (in the first ten minutes of a UTC day, the day before) before the first measured run. The dataset's 2,000 notices (P4-8) go out in the same minutes, to the simulator that `perf:processes` starts: wait also until `SELECT count(*) FROM atlas_platform.outbox WHERE processed_at IS NULL AND quarantined_at IS NULL` is 0, or they are in the *Outbox* line of the run.
3. Run each workload twice. The first run after `perf:processes` starts is the cold one, the second the warm one; record both and say which is which. For a cold database cache as well, restart the container before the first.
4. Raise `RATE` by half until the run drops arrivals, answers 503 or no longer keeps p99 under the target, and record the last rate that did not. That rate, with what ran out first (processor, pool, a lock, the disk), is the result. A run whose own lateness has a p99 above 5 ms measured the generator: say that instead.
5. Do 1 to 4 with the local dataset. Repeat `transfers-disjoint`, `reads` and `mixed` with `WALLETS=200000 POSTINGS=5000000`.
6. `perf:import` with 200,000 lines, then 1,000,000. This is the machine P5's two bets name. If the million lines take more than twenty `settlement.import` messages (`SELECT count(*) FROM atlas_platform.outbox WHERE topic = 'settlement.import'` before and after), or `BenchmarkImport` shows more than 5 s before a resumed import's first chunk, take P5-2's remedy, a worker of its own for that topic. If `BenchmarkApply` shows fewer than 28 lines a second, P5-3's remedy is a change to the ledger's SQL: bring the number to the owner and do not build it here. `perf:import` ends when the file is `imported`; its lines are then still being applied, and `dbctl verify` in the task's last step runs beside that, which is allowed.
7. **P6-6's bet** (what a statement costs on a long account). No wallet of the datasets above has more than some thousands of postings, so make one that has:

   ```sh
   task perf:data WALLETS=2 WRITERS=1 POSTINGS=2000000    # two wallets with 1,000,000 postings each
   task perf:processes                                    # in the other terminal
   task perf:statement SENDERS=1 DAYS=1 MACHINE='...'     # about 11,000 lines, under the 20,000 a statement may have
   ```

   Read *Max ms* of the statement that begins `SELECT a.currency, COALESCE(sum(s.signed_minor)`. If it is over 2,000 ms, P6-6's remedy is the table `atlas_ledger.checkpoints`. That is a change to P1's schema: bring the number to the owner and do not build it here.
8. **P4-6's bets.** *The worker's pool:* `perf:payouts` at the recorded rate, then again from a scratch branch on which `MaxConns` in `cmd/worker/main.go` is 20 instead of 36. If the *Outbox* line shows the same boundary in both, 20 is enough: change the constant back and say so in P4-6's terms. *Inquiries:* the scenario is `(seed + amount) mod 100`, so one run shows one scenario. Run `ATLAS_SIMULATOR_SEED=2 task perf:processes` (accepted, and the submission never answered) and then the same with 5 (three times `pending`, then accepted), each with `perf:payouts RATE=1 DURATION=2m`; one a second, because an unanswered submission keeps one of the sixteen handlers for ten seconds. The *Payouts* line gives inquiries, payouts and the time from created to completed. They say what the constant of five seconds costs. Changing it is the owner's.
9. **The benchmarks other packages left to this machine.** Run each and compare it with the rule in its own document: `BenchmarkImport` and `BenchmarkApply` as in point 6; `BenchmarkReconcile` (P5-4): a page over 500 ms → `comparePage` becomes 200; `BenchmarkVerifyDay` (P6-7): under 1 s for 50,000 entries → `maxVerifiable` becomes 200,000, with the sentence in the contract. A constant that changes is a pull request of its own.
10. Paste each block into `PERFORMANCE.md` as it was printed. "Not run" with the reason is an entry too.

**Steps**

1. `cmd/internal/load` with tests 1 to 4.
2. Diagnostics, telemetry's second reader, the two settings.
3. `internal/identity/loadtest.go`, the three `dbctl` commands, tests 9 to 12.
4. `cmd/loadgen`, tests 5 to 8, the tasks, `prepare.sql`.
5. One run of ten seconds of each workload at `RATE=5`. Read every column: a class called `Failed` with the code of a 400 means the generator is wrong.
6. `PERFORMANCE.md`; then "Running it".

**Accept** `task check`; `task test:db`; `task perf:data WALLETS=600 POSTINGS=20000`, `task perf:processes`, and in a second terminal `task perf:mixed RATE=5 DURATION=30s MACHINE='...'` ends with exit code 0 and prints a block with no `Failed`; `git grep -n "loadtest" -- cmd/api cmd/worker` prints nothing.

**Do not** add k6, vegeta or a metrics server. Do not sign in through a password grant, disable CSRF, share an idempotency key or raise a limit for a run. Do not insert a journal, a posting or a balance with SQL. Do not write a threshold into `loadgen`: it reports, the rules of P7-2 and P7-3 decide. Do not commit `tmp/`. Do not run a workload in CI.

**Commit** `test: drive the running API at a constant arrival rate`

---
## P7-2 · Hot rows

**Goal** The price of the two platform balances that every payout updates, and of one busy wallet, is a number. If the number is bad enough by a rule written here first, the platform accounts are split. If not, nothing changes.

**Needs** P7-1.

**Read first** [P3-6](P3-transfers.md) and its §3, "A busy wallet is one row"; the migrations of P1-1, [P4-1](P4-payouts.md) and P5-3 that define `atlas_ledger._post` and `atlas_ledger.open_account` (`git grep -n "FUNCTION atlas_ledger" -- db/migrations`; P4-1 deleted the draft they came from); P4-1 (`CapturePayout`); P5-3 (the `settlement` journal); `sql.md` S-11.

**Contract first** Nothing.

**What is hot** A capture locks the payer's balance, `provider_payable` and `fee_revenue` of the currency, in the order of their identifiers, until its transaction commits. Two captures for different payers therefore still run one after the other. A deposit locks `provider_receivable`, but a file is applied one line at a time by one handler, so few transactions compete for it. A wallet's own row is locked by everything that touches the wallet.

**Create / Modify**

The wait has to be seen from the process that waits. In `internal/payout`, `Processor.record` (P4-6) measures its call of `complete`, which looks up the wallet, captures and changes the payout's status:

```go
// file: internal/payout/processor.go (added)

// captureBounds are the boundaries of atlas.payout.capture.duration, in
// microseconds. P7-2's rule is about 50 ms, so that is a boundary and the
// share of captures above it is known without estimating.
var captureBounds = []float64{1_000, 2_000, 5_000, 10_000, 20_000, 50_000, 100_000, 250_000, 1_000_000} //nolint:forbidigo // the metric API's type; not money

	// a field of Processor
	capture metric.Int64Histogram // microseconds

	// in NewProcessor; errs becomes [6]error
	p.capture, errs[5] = meter.Int64Histogram("atlas.payout.capture.duration",
		metric.WithUnit("us"), metric.WithExplicitBucketBoundaries(captureBounds...),
		metric.WithDescription("Time to complete a payout in the ledger, waiting for its locks included."))

	// in record
	case answer.Status == provider.Accepted:
		began := p.now()
		err = complete(ctx, tx, p.ledger, po, answer.Reference, at)
		p.capture.Record(ctx, max(0, p.now().Sub(began).Microseconds()))
```

`cmd/loadgen/watch.go` gains the function that reads it, and `report` the line that prints it, directly after the *Payouts* line and inside the same `if`:

```go
// over returns how many values one histogram gained between two readings, and
// how many of those were above bound, which must be one of its boundaries.
func over(before, after diag.Numbers, name string, bound int64) (total, above uint64, err error) {
	sum := func(n diag.Numbers) (total, above uint64, found bool) {
		for _, h := range n.Histograms {
			if h.Name != name {
				continue
			}
			for i, c := range h.Counts {
				total += c
				if i >= len(h.Bounds) || h.Bounds[i] > bound {
					above += c
				}
				found = found || i < len(h.Bounds) && h.Bounds[i] == bound
			}
		}
		return total, above, found
	}
	t1, a1, _ := sum(before)
	t2, a2, found := sum(after)
	if !found {
		return 0, 0, fmt.Errorf("the process reports no histogram %s with a boundary at %d", name, bound)
	}
	return t2 - t1, a2 - a1, nil
}

		// in report
		total, above, err := over(before["worker"], after["worker"], "atlas.payout.capture.duration", 50_000)
		if err != nil {
			return err
		}
		fmt.Fprintf(w, "- Captures: %d, of which over 50 ms: %d.\n", total, above)
```

`max` is there because the worker's clock is a wall clock and may be set back. P5-4's `CompleteFromSettlement` is not measured: one worker calls it, a line at a time.

The time of the call is the time spent waiting for the locks plus three statements' own work. It is therefore an upper bound of the wait: if at most one capture in a hundred took longer than 50 ms, then the 99th percentile of the wait is under 50 ms for certain.

**The rule, before the measurement**

Load: `task perf:payouts` at `RATE=50` for five minutes on the local dataset, second run.

1. The run keeps up: no dropped arrival, every payout ended. If it does not, find what ran out first (P7-1, "Running it", point 4) before reading on. If what ran out is the worker's own limit of 16 messages at a time, that is the finding, and it is written down; raising `batch` is a line in `DECISIONS.md` first.
2. Captures over 50 ms are at most 1 % of all captures: **change nothing.** Write the number under *Hot rows*.
3. They are more than 1 %: find out whether they waited. Repeat at `RATE=1` for five minutes. If more than 1 % are still over 50 ms, the time is the disk's or the function's, and shards would not help: write that down and change nothing. Otherwise run at 50 again and sample every second, in a third terminal, which relation the waiting sessions want:

   ```sql
   -- run as atlas_reporting_read
   SELECT l.locktype, coalesce(l.relation, r.relation)::regclass AS relation, count(*), max(clock_timestamp() - l.waitstart) AS longest
   FROM pg_locks l
   LEFT JOIN pg_locks r ON r.pid = l.pid AND r.locktype = 'tuple' AND r.granted
   JOIN pg_stat_activity a ON a.pid = l.pid AND a.usename = 'atlas_worker'
   WHERE NOT l.granted
   GROUP BY 1, 2;
   ```

   A session that waits for a row waits for the transaction that holds it (`transactionid`) and holds the row's `tuple` lock if it is first in the queue, which names the relation. If the relation is `atlas_ledger.balances`: the payers are different wallets, so the rows are the platform's. **Split the accounts**, as below.

Then, without a rule, for the record: payouts at 10, 25, 50, 75 and 100 a second; `transfers-hot-recipient` and `transfers-hot-sender` at 10, 25, 50, 100 and 200 a second, beside `transfers-disjoint` at the same rates. One row for each: offered, answered, p50, p99, answered 503, longest wait seen.

**A bet:** two platform rows carry 50 payouts a second. The measurement is step 2. The other branch is this whole next part.

**Branch A, at most 1 %: change nothing.** Keep the histogram. Write the table and one sentence: at this rate on this machine the platform rows are not the limit, and the design for splitting them is here.

**Branch B: sixteen accounts instead of one**

A payout is posted to the shard that the last byte of its identifier chooses. That byte is random in a UUIDv7, so no hash function is needed. Two captures now meet in the same shard once in sixteen times. The sum over the shards is the platform's position, and each shard is an ordinary account that `verify` checks like any other.

Two migrations. The first only adds columns, so the running version goes on working:

```sql
-- file: db/migrations/NNNN_ledger_shard_columns.sql
-- Platform accounts can be split into shards. This file only adds the
-- columns: every account that exists is shard 0, and nothing reads them yet.

SET LOCAL ROLE atlas_ledger_owner;

ALTER TABLE atlas_ledger.account_templates
    ADD COLUMN shards smallint NOT NULL DEFAULT 1,  -- how many accounts of this code a currency has
    ADD CONSTRAINT account_templates_shards_check
        CHECK (shards = 1 OR (shards = 16 AND NOT owned));

ALTER TABLE atlas_ledger.accounts
    ADD COLUMN shard smallint NOT NULL DEFAULT 0,
    ADD CONSTRAINT accounts_shard_check
        CHECK (shard BETWEEN 0 AND 15 AND (shard = 0 OR owner_id IS NULL));

RESET ROLE;
```

```sql
-- file: db/migrations/NNNN_ledger_shards.sql
-- provider_payable and fee_revenue get sixteen accounts for each currency.
-- The account that exists is shard 0 and keeps its identifier, its balance
-- and its history.

SET LOCAL ROLE atlas_ledger_owner;

-- Built in this transaction and not CONCURRENTLY: the runner's
-- no-transaction files run as atlas_migration, which does not own this table.
-- The build blocks opening an account and changing its status. It does not
-- block posting, which writes no row of accounts.
ALTER TABLE atlas_ledger.accounts
    ADD CONSTRAINT accounts_code_currency_owner_id_shard_key
        UNIQUE NULLS NOT DISTINCT (code, currency, owner_id, shard);

-- An account's shard is part of its identity.
CREATE OR REPLACE FUNCTION atlas_ledger.reject_account_identity_change() RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog, pg_temp
AS $$
BEGIN
    IF (NEW.account_id, NEW.code, NEW.account_class, NEW.normal_side, NEW.currency,
        NEW.owner_id, NEW.shard, NEW.allow_negative, NEW.created_at)
       IS DISTINCT FROM
       (OLD.account_id, OLD.code, OLD.account_class, OLD.normal_side, OLD.currency,
        OLD.owner_id, OLD.shard, OLD.allow_negative, OLD.created_at)
    THEN
        RAISE EXCEPTION 'ledger: an account''s identity cannot change' USING ERRCODE = 'AL005';
    END IF;
    RETURN NEW;
END;
$$;

-- The body of open_account with a shard. Nobody but the owner may call it.
CREATE FUNCTION atlas_ledger._open_account(
    p_account_id uuid,
    p_code       text,
    p_currency   text,
    p_owner_id   uuid,
    p_shard      smallint,
    p_now        timestamptz,
    OUT o_outcome    text,
    OUT o_account_id uuid
)
LANGUAGE plpgsql
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_template atlas_ledger.account_templates%ROWTYPE;
BEGIN
    SELECT t.* INTO v_template FROM atlas_ledger.account_templates t WHERE t.code = p_code;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'ledger: unknown account code' USING ERRCODE = 'AL002';
    END IF;
    IF p_account_id IS NULL OR p_currency IS NULL OR p_now IS NULL OR p_shard IS NULL
       OR v_template.owned IS DISTINCT FROM (p_owner_id IS NOT NULL)
       OR p_shard NOT BETWEEN 0 AND v_template.shards - 1
    THEN
        RAISE EXCEPTION 'ledger: malformed account request' USING ERRCODE = 'AL001';
    END IF;
    IF NOT v_template.owned AND NOT pg_has_role(session_user, 'atlas_ledger_owner', 'SET') THEN
        RAISE EXCEPTION 'ledger: this role may not open a platform account' USING ERRCODE = '42501';
    END IF;

    INSERT INTO atlas_ledger.accounts
        (account_id, code, account_class, normal_side, currency, owner_id, shard, allow_negative, status, created_at)
    VALUES
        (p_account_id, p_code, v_template.account_class, v_template.normal_side, p_currency, p_owner_id, p_shard,
         v_template.allow_negative, 'active', p_now)
    ON CONFLICT ON CONSTRAINT accounts_code_currency_owner_id_shard_key DO NOTHING;

    IF NOT FOUND THEN
        SELECT a.account_id INTO o_account_id
          FROM atlas_ledger.accounts a
         WHERE a.code = p_code AND a.currency = p_currency
           AND a.owner_id IS NOT DISTINCT FROM p_owner_id AND a.shard = p_shard;
        o_outcome := 'exists';
        RETURN;
    END IF;

    INSERT INTO atlas_ledger.balances
        (account_id, normal_side, allow_negative, posted_debit_minor, posted_credit_minor,
         balance_minor, held_minor, posting_seq, version, updated_at)
    VALUES
        (p_account_id, v_template.normal_side, v_template.allow_negative, 0, 0, 0, 0, 0, 1, p_now);

    o_outcome := 'opened';
    o_account_id := p_account_id;
END;
$$;

-- Same signature, same grants, same answers: an account with an owner has one shard.
CREATE OR REPLACE FUNCTION atlas_ledger.open_account(
    p_account_id uuid,
    p_code       text,
    p_currency   text,
    p_owner_id   uuid,
    p_now        timestamptz,
    OUT o_outcome    text,
    OUT o_account_id uuid
)
LANGUAGE sql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
    SELECT r.o_outcome, r.o_account_id
      FROM atlas_ledger._open_account(p_account_id, p_code, p_currency, p_owner_id, 0::smallint, p_now) AS r;
$$;

ALTER TABLE atlas_ledger.accounts DROP CONSTRAINT accounts_code_currency_owner_id_key;

UPDATE atlas_ledger.account_templates SET shards = 16 WHERE code IN ('provider_payable', 'fee_revenue');

SELECT r.o_outcome
  FROM (VALUES ('provider_payable'), ('fee_revenue')) AS code (code)
 CROSS JOIN (VALUES ('NGN'), ('USD')) AS currency (currency)
 CROSS JOIN generate_series(1, 15) AS shard (shard)
 CROSS JOIN LATERAL atlas_ledger._open_account(
       uuidv7(), code.code, currency.currency, NULL, shard.shard::smallint, '2026-01-01T00:00:00Z') AS r;

REVOKE ALL ON FUNCTION atlas_ledger._open_account FROM PUBLIC;

RESET ROLE;
```

- Both were run on PostgreSQL 18.7 on top of the ledger draft P1-1's migration comes from, with P4's two accounts added: sixteen shards for each code and currency, a payout journal on shard 5, `verify` without a variance on the new accounts, and `atlas_worker` still refused with `42501` when it opens a platform account.
- Before the second is applied, stop the worker, and start the new worker after it. The old binary finds one platform account for each currency when it starts and would keep posting to shard 0, which is correct but not split.
- `allow_negative` is false for both codes, and holds for every shard: settlement may take from a shard only what was posted to it.

```go
// file: internal/ledger/shard.go

package ledger

import (
	"bytes"
	"context"
	"fmt"
	"maps"
	"slices"

	"github.com/jackc/pgx/v5"

	"github.com/MichaelSeveen/atlas/internal/platform/pg"
)

// shards are the accounts of one platform template in one currency, in shard
// order. A template that is not split has one.
type shards []AccountID

// of returns the shard that everything about one business object is posted to.
// The last byte of an identifier is random (UUIDv7), so it spreads by itself.
func (s shards) of(reference [16]byte) AccountID { return s[int(reference[15])%len(s)] }

const platformAccounts = `
	SELECT code, currency, account_id
	FROM atlas_ledger.accounts
	WHERE owner_id IS NULL
	ORDER BY code, currency, shard`

// platform reads every platform account, by template and currency.
func platform(ctx context.Context, db pg.DB) (map[platformAccount]shards, error) {
	rows, err := db.Query(ctx, platformAccounts)
	if err != nil {
		return nil, fmt.Errorf("read platform accounts: %w", err)
	}
	out := map[platformAccount]shards{}
	var (
		of      platformAccount
		account AccountID
	)
	_, err = pgx.ForEachRow(rows, []any{&of.code, &of.currency, &account}, func() error {
		out[of] = append(out[of], account)
		return nil
	})
	if err != nil {
		return nil, fmt.Errorf("read platform accounts: %w", err)
	}
	return out, nil
}

const payableByAccount = `
	SELECT p.account_id, sum(p.amount_minor)::bigint
	FROM atlas_ledger.journals j
	JOIN atlas_ledger.postings p ON p.journal_id = j.journal_id
	JOIN atlas_ledger.accounts a ON a.account_id = p.account_id
	WHERE j.journal_type = 'payout' AND j.reference_type = 'payout' AND j.reference_id = ANY ($1)
	  AND p.side = 'credit' AND a.code = 'provider_payable'
	GROUP BY p.account_id`

// PayableByAccount returns what each account of the provider payable was
// credited for the given payouts, in minor units. Settlement debits exactly
// these accounts. It adds to into, so a caller can read in pages.
func PayableByAccount(ctx context.Context, db pg.DB, payouts [][16]byte, into map[AccountID]int64) error {
	rows, err := db.Query(ctx, payableByAccount, payouts)
	if err != nil {
		return fmt.Errorf("read provider payable: %w", err)
	}
	var (
		account AccountID
		minor   int64
	)
	_, err = pgx.ForEachRow(rows, []any{&account, &minor}, func() error {
		into[account] += minor
		return nil
	})
	if err != nil {
		return fmt.Errorf("read provider payable: %w", err)
	}
	return nil
}

// payableLines debits each account of the provider payable by its part of
// s.Payouts. The parts must add up to it.
func (s Settlement) payableLines() ([]line, error) {
	accounts := slices.SortedFunc(maps.Keys(s.Payable), func(a, b AccountID) int {
		x, y := a.Bytes(), b.Bytes()
		return bytes.Compare(x[:], y[:])
	})
	var (
		lines []line
		sum   int64
	)
	for _, account := range accounts {
		minor := s.Payable[account]
		if minor <= 0 || minor > s.Payouts.MinorUnits()-sum {
			return nil, ErrInvalidAmount
		}
		sum += minor
		lines = append(lines, line{account, debit, minor})
	}
	if sum != s.Payouts.MinorUnits() {
		return nil, ErrInvalidAmount
	}
	return lines, nil
}
```

Changes in `internal/ledger`, all of them:

- `Ledger.platform` (P5-3) becomes `map[platformAccount]shards`, filled by `platform`, whose query replaces `selectPlatformAccounts` (P4-1). `Open` fails when an expected account is missing, as today, and now also when `provider_payable` or `fee_revenue` has a number of shards other than 1 or 16, or any other code has more than one.
- Every lookup gains `.of(…)` with the reference of the journal it is for: `.of(c.Payout)` in `CapturePayout`, `.of(d.Reference)` in the two deposits, `.of(s.Batch)` in `PostSettlement`. For an account that is not split that is its one shard. A capture that is repeated chooses the same shards, so the ledger's comparison of the repeated reference still finds equal lines.
- `Settlement` (P5-3) gains `Payable map[AccountID]int64 // how Payouts divides over the accounts of provider_payable`. In `PostSettlement`, `add("provider_payable", debit, out)` becomes `lines, err := s.payableLines()` before the other three are added. The journal then has at most 16 + 3 lines; the ledger accepts 64.

Change in `internal/settlement`: `settle` (P5-3) calls `payable` when the payouts' sum is above zero and passes the result through `post` as `Payable`. If the parts do not add up to the sum of the lines, `PostSettlement` refuses and the batch stays unsettled.

```go
// file: internal/settlement/payable.go

package settlement

import (
	"context"
	"fmt"

	"github.com/jackc/pgx/v5"

	"github.com/MichaelSeveen/atlas/internal/ledger"
	"github.com/MichaelSeveen/atlas/internal/payout"
)

const settledPayouts = `
	SELECT line_no, payout_id
	FROM atlas_settlement.lines
	WHERE file_id = $1 AND line_no > $2 AND kind = 'payout' AND payout_id IS NOT NULL
	ORDER BY line_no
	LIMIT 1000`

// payable returns how what the file settles of payouts divides over the
// accounts it was credited to when the payouts were captured.
func payable(ctx context.Context, tx pgx.Tx, file FileID) (map[ledger.AccountID]int64, error) {
	into := map[ledger.AccountID]int64{}
	for after := 0; ; {
		rows, err := tx.Query(ctx, settledPayouts, file, after)
		if err != nil {
			return nil, fmt.Errorf("read settled payouts: %w", err)
		}
		var (
			page [][16]byte
			paid payout.ID
		)
		_, err = pgx.ForEachRow(rows, []any{&after, &paid}, func() error {
			page = append(page, paid.Bytes())
			return nil
		})
		if err != nil {
			return nil, fmt.Errorf("read settled payouts: %w", err)
		}
		if len(page) == 0 {
			return into, nil
		}
		if err := ledger.PayableByAccount(ctx, tx, page, into); err != nil {
			return nil, err
		}
	}
}
```

Payouts captured before the split are on shard 0, and this finds them there without knowing when the split happened. The query walks the file by its unique key on `(file_id, line_no)`. A million payout lines are a thousand rounds of two short queries inside the one settling transaction, which holds the batch's row and no balance until its last step.

What does not change: the journal type's legs (a leg names a template, not an account), `verify`, `reverse_journal` (it mirrors the lines of the original), every wallet, the contract.

Afterwards run step 2 again. Record both numbers side by side. If more than 1 % is still over 50 ms, keep the split only if it at least halved the share; otherwise revert the pull request before it is merged and record why.

**A hot wallet** is not split, whatever its number. A wallet's balance is exact because it is one row, and the daily limit depends on it. Splitting a merchant's wallet into sub-accounts changes what "available" means while money sits in the wrong one: that is a product decision. If the number shows that a merchant needs it, it goes to the owner with the number.

**Tests first**

For the histogram, on both branches:

16. `TestCaptureDurationIsRecordedOnce` — one accepted payout: the histogram holds one value; a payout the provider declines adds none.

For branch B only:

17. `TestPayoutsSpreadOverShards` — payouts whose identifiers end in the bytes 0 to 31: every shard of `provider_payable` and of `fee_revenue` has two postings; the sums are the amounts and the fees; `AssertConsistent`.
18. `TestRepeatedCaptureChoosesTheSameShard` — `CapturePayout` twice with one payout: one journal, the same identifier both times.
19. `TestSettlementDebitsTheShardsThatWereCredited` — three payouts posted to shard 0 before the split, arranged by applying the migrations up to the first of the two, and five after it: the settlement journal debits each shard by exactly what it holds, every payable balance is 0, `AssertConsistent`.
20. `TestShardIsPartOfAnAccountsIdentity` — as the ledger's owner, `UPDATE … SET shard = 3` is `AL005`; a second account for the same code, currency and shard is refused by `accounts_code_currency_owner_id_shard_key`; `_open_account` with shard 16, and with shard 1 for an owned template, is `AL001`; `atlas_api` and `atlas_worker` calling `_open_account` get `42501`.
21. `TestCapturesOnDifferentShardsDoNotWait` — two transactions capture payouts on shards 1 and 2 for different payers; the first is held open after its capture; the second commits.

**Steps**

1. The histogram and test 16. Merge nothing yet.
2. The runs, the rule, the table in `PERFORMANCE.md`.
3. Branch B if the rule says so: tests 17 to 21, the migrations, the Go, the runs again.

**Accept** `task check`; `task test:db`; `task db:drill`; `PERFORMANCE.md` has the table, the rule's outcome in one sentence and the commit it was measured at.

**Do not** take branch B on a feeling, with N other than 16, or for `provider_receivable`. Do not post platform lines later, in bulk, from a queue: a journal is whole when it is posted. Do not lower an isolation level or use `SKIP LOCKED` on a balance. Do not add a column that says which shard a payout used: the postings say it.

**Commit** Branch A: `payout: measure how long a capture waits` · Branch B: `ledger: split the accounts every payout posts to`

---

## P7-3 · Verification at size

**Goal** How long a full verification takes at one and ten million postings is known, and at a hundred million where the disk allows it. The worker's scheduled run ends inside its role's 5 s at every size it meets.

**Needs** P7-1.

**Read first** P1-3; [P3-4](P3-transfers.md); P4-1 (`verify_holds`); `docs/runbooks/LEDGER_VARIANCE.md`.

**Contract first** Nothing.

**Create** `db/perf/verify.sql`:

```sql
-- file: db/perf/verify.sql
-- One full verification with the plan of every statement inside it. The
-- transaction is rolled back: this measures and records nothing.
\set ON_ERROR_STOP on
\timing on
LOAD 'auto_explain';
SET auto_explain.log_min_duration = '100ms';  -- below that are only the foreign-key checks
SET auto_explain.log_analyze = on;
SET auto_explain.log_buffers = on;
SET auto_explain.log_timing = off;  -- reading the clock for every row would be a large part of what \timing shows
SET auto_explain.log_nested_statements = on;
SET statement_timeout = 0;
SELECT count(*) AS accounts, sum(posting_seq) AS postings FROM atlas_ledger.balances;
SELECT pg_size_pretty(pg_total_relation_size('atlas_ledger.postings')) AS postings,
       pg_size_pretty(pg_total_relation_size('atlas_ledger.journals')) AS journals;
SET client_min_messages = log;
BEGIN;
SELECT * FROM atlas_ledger.verify(uuidv7(), clock_timestamp());
SELECT o_variances FROM atlas_ledger.verify_holds((SELECT run_id FROM atlas_ledger.verification_runs ORDER BY started_at DESC LIMIT 1));
ROLLBACK;
```

and a task:

```yaml
# file: Taskfile.yml (added under tasks)
  perf:verify:
    desc: One full verification with the plan of every statement in it. First task perf:data with the number of postings.
    cmds:
      - '{{.COMPOSE}} exec -T postgres sh -c ''psql -X -U "$POSTGRES_USER" -d "$POSTGRES_DB" -f /database/perf/verify.sql'' 2>&1'
```

`auto_explain` prints the plan each statement really had, with its buffers, from inside the function. Nothing is copied out of the function to be explained, so the plan cannot be of a statement that has since changed. It ships with the image.

**The sizes**

| Postings | Command | Disk |
|---|---|---|
| 1,000,000 | `task perf:data` | 0.5 GB |
| 10,000,000 | `task perf:data WALLETS=100000 POSTINGS=10000000` | 5 GB |
| 100,000,000 | `task perf:data WALLETS=200000 POSTINGS=100000000` | 47 GB |

The disk column is an estimate of the two large tables with their indexes, about 470 MB for a million postings, taken from the sizes of the tables after a trial with 56,400 postings. The archived log needs at least as much again while the data is made, and the sorts of `verify` write temporary files. A size is run only when three times its figure is free where the containers keep their volumes: 1.5 GB, 15 GB and 141 GB. Before `perf:data`, run `df -h /var/lib/postgresql` in the `postgres` container and write the free space down. With less than 141 GB free the hundred million are not started, and their row in `PERFORMANCE.md` reads "not run: disk", with the free space found. No figure is extrapolated into that row.

At each size: run `task perf:verify` three times, restarting the container before the first. Record all three durations of `verify` and of `verify_holds`, the slowest statement with its plan (buffers read, temporary blocks), and the size of the two tables.

**The rule, before the measurement**, for the median of the three at 10,000,000 postings:

| Full run | Do |
|---|---|
| 5 s or less, the worker's `statement_timeout` | **Branch A**: the scheduled run stays a full one |
| over 5 s | **Branch B**: the scheduled run verifies the whole ledger in pieces, each inside the limit (`DECISIONS.md` 5.12) |

There is no third row. The worker's limit is not raised for a routine run, whatever the measurement says (§2).

**A bet:** a full verification of 10,000,000 postings ends within 5 s. The measurement is the one above; the other way is branch B. Expect to lose it: in a trial on PostgreSQL 18.7 with 3 GB of memory a full run over 10,000,000 postings took 106 to 108 s.

**Branch A.** No code changes. `docs/runbooks/LEDGER_VARIANCE.md` gains two sentences: a scheduled run that its time limit ends counts as `error` and has checked nothing; run `dbctl verify`, which has a limit of its own, and then build branch B of P7-3. Tests 22 and 23 belong to it.

**Branch B.** A *pass* walks the whole ledger, a *piece* at a time. It reads all accounts in the order of `account_id`, then all journals in the order of `journal_id`, then adds up all balances once. When it has ended, the next tick begins another. Nobody starts anything.

*What a piece is.* A contiguous range, given by where the last piece stopped and by how many rows this one may read. For accounts the rows are postings, read in the order of `(account_id, account_seq)`, which is an index that exists. A range of accounts alone would not do: a platform account has a posting for every deposit or payout there ever was, and one such account outgrows any limit. Accounts without postings cost something as well, so a piece also ends after as many accounts as it may read postings. And a piece may end inside an account. It then keeps how far it came and what the postings add up to until there, and the next piece goes on from that. This is safe because a posting never changes and a new one gets a higher number: what was added up stays added up. The balance is compared by the piece that reaches the account's end, in the statement that reads its last postings.

*How large a piece is.* The first ever reads 10,000 rows. After each full one the next is set to what would have taken two seconds, at most double and at least half of the last, never under 1,000 nor over 1,000,000. The two walks keep a size each, because they do not cost the same. The numbers come from the durations the pieces themselves record; nothing estimates. Two seconds leave room for a disk that is suddenly two and a half times slower. A piece that does run into the limit is undone whole, its cursor has not moved, and the worker halves the size in a transaction of its own and goes on from the same place.

*What a piece proves, on one snapshot of its own.*

| Piece | For everything in its range |
|---|---|
| accounts | the balance row exists; its two totals and its sequence are what the postings give; the sequence has no gap; each posting's balance follows from the one before; the amount held is what the active holds reserve |
| journals | at least two lines, debits equal credits, one currency |
| the last one | over all balance rows at one instant, debits equal credits in each currency |

*What a pass proves, and why.* Take everything that was committed before the pass began. Every such account is in exactly one range, because the ranges follow each other without a gap and an account never changes its identifier; so is every such journal. For each account its piece shows that at the piece's instant the balance was what the postings say, and for each journal that it balances. A full run says no more about an account than this. A transfer that commits between two pieces does no harm: it changes a balance and adds a posting in one transaction, so a snapshot has both or neither.

*Zero-sum per currency* is the one invariant about all accounts together. Adding up what the pieces read cannot prove it: account X may be read before a transfer and account Y after it, and the sums then differ by an amount that was never wrong. It does follow by argument from the other two: if every journal balances in one currency, all postings add up to zero, and if every balance equals its postings, so do the balances. The last piece does not rely on the argument. It reads every balance row in one statement and adds them up. It reads one row for each account and no posting, which for 100,002 accounts took 0.08 s in memory and 2.4 s from a cold disk. Halving cannot help this piece. If it runs into the limit the next attempt finds the pages in memory; if it never ends, the pass stays open and `proven_since` stops moving. That number of accounts is a finding for the owner.

*What stays unproven.*

- There is no instant at which all accounts were seen to agree with their postings. The report of P7-5 says so in these words.
- Damage done behind the cursor is found by the next pass and not by this one. `atlas.ledger.verify.proven_since` says how old the proof in use can be.
- The zero-sum shows that something is wrong and not where. It names a currency, so it freezes nobody.
- As with a full run: a posting and a balance that are wrong in the same way, and a journal that is balanced and should not exist, are not found by adding up.

*No separate check of what changed lately.* The worker does not also verify, on each tick, the accounts touched since the last one. That would be a second way to verify, with rules of its own about what "since" means between servers' clocks, and it would prove nothing a pass does not. What it would buy is time: a wrong posting found in fifteen minutes instead of at the end of the pass. At ten million postings a pass takes from two hours to about a day of the worker's ticks (below), and a larger setting shortens it. And it looks in the wrong place. A wrong posting by the ledger's own functions meets the table's constraints first (P1-1). What verification is there to find is a change made around them, and that may be to an account nobody has touched for a year. If a pass ever takes longer than three days with the setting below at its maximum, this is the first thing to reconsider, with the owner.

```sql
-- file: db/migrations/NNNN_ledger_verification_pieces.sql
-- The scheduled verification works in pieces. A pass walks all accounts, then
-- all journals, then adds up the balances once. Its row holds the cursor.

SET LOCAL ROLE atlas_ledger_owner;

CREATE TABLE atlas_ledger.verification_passes (
    pass_id      uuid        NOT NULL,
    started_at   timestamptz NOT NULL,
    finished_at  timestamptz,           -- when its last piece began; NULL while the pass is open
    walk         text        NOT NULL,  -- what the next piece reads
    -- The cursor of the accounts. Every account before account_id is done.
    -- When account_seq is NULL, account_id is done too. When it is not, that
    -- account was too large for one piece: it is checked up to account_seq,
    -- and the three amounts are what its postings add up to that far.
    account_id   uuid        NOT NULL,
    account_seq  bigint,
    debit_minor  bigint,
    credit_minor bigint,
    balance_minor bigint,
    journal_id   uuid        NOT NULL,  -- the cursor of the journals: done up to here
    account_rows bigint      NOT NULL,  -- postings the next piece of accounts may read
    journal_rows bigint      NOT NULL,  -- journals the next piece of journals may read
    pieces       integer     NOT NULL,
    variances    bigint      NOT NULL,
    CONSTRAINT verification_passes_pkey PRIMARY KEY (pass_id),
    CONSTRAINT verification_passes_walk_check CHECK (walk IN ('accounts', 'journals', 'totals')),
    CONSTRAINT verification_passes_account_seq_check
        CHECK (num_nulls(account_seq, debit_minor, credit_minor, balance_minor) IN (0, 4)),
    CONSTRAINT verification_passes_account_rows_check CHECK (account_rows BETWEEN 1000 AND 1000000),
    CONSTRAINT verification_passes_journal_rows_check CHECK (journal_rows BETWEEN 1000 AND 1000000)
);
-- At most one pass is open.
CREATE UNIQUE INDEX verification_passes_finished_at_key
    ON atlas_ledger.verification_passes (finished_at) NULLS NOT DISTINCT WHERE finished_at IS NULL;
CREATE INDEX verification_passes_started_at_idx ON atlas_ledger.verification_passes (started_at);

GRANT SELECT ON atlas_ledger.verification_passes TO atlas_api, atlas_worker, atlas_reporting_read;

-- A piece is a run like any other, so its variances have a run to belong to.
-- A run without a pass is a full one, which every run before this file was.
ALTER TABLE atlas_ledger.verification_runs
    ADD COLUMN pass_id   uuid,
    ADD COLUMN piece_no  integer,
    ADD COLUMN walk      text,
    ADD COLUMN rows_read bigint,   -- postings of accounts, journals, or balances
    ADD COLUMN took_ms   bigint,
    ADD CONSTRAINT verification_runs_pass_id_fkey
        FOREIGN KEY (pass_id) REFERENCES atlas_ledger.verification_passes (pass_id),
    ADD CONSTRAINT verification_runs_pass_id_piece_no_key UNIQUE (pass_id, piece_no),
    ADD CONSTRAINT verification_runs_piece_check
        CHECK (num_nulls(pass_id, piece_no, walk, rows_read, took_ms) IN (0, 5));
CREATE INDEX verification_runs_full_started_at_idx
    ON atlas_ledger.verification_runs (started_at) WHERE pass_id IS NULL;

-- The last piece can find that a currency does not add up to zero. That is
-- about no account and no journal.
ALTER TABLE atlas_ledger.verification_variances
    ADD COLUMN currency text,
    DROP CONSTRAINT verification_variances_run_id_kind_account_id_journal_id_key,
    ADD CONSTRAINT verification_variances_run_id_kind_subject_key
        UNIQUE NULLS NOT DISTINCT (run_id, kind, account_id, journal_id, currency),
    DROP CONSTRAINT verification_variances_kind_check,
    ADD CONSTRAINT verification_variances_kind_check CHECK (kind IN (
        'missing_balance', 'debit_total', 'credit_total', 'sequence', 'sequence_gap',
        'running_balance', 'journal', 'held_total', 'currency_total'
    )),
    DROP CONSTRAINT verification_variances_account_id_journal_id_check,
    ADD CONSTRAINT verification_variances_subject_check
        CHECK (num_nonnulls(account_id, journal_id, currency) = 1);
-- unfreeze_account asks by account.
CREATE INDEX verification_variances_account_id_idx
    ON atlas_ledger.verification_variances (account_id) WHERE account_id IS NOT NULL;
CREATE INDEX verification_variances_journal_id_idx
    ON atlas_ledger.verification_variances (journal_id) WHERE journal_id IS NOT NULL;

-- A piece adds up the active holds of its accounts and must not read the
-- finished ones, which only grow in number.
CREATE INDEX holds_account_id_active_idx ON atlas_ledger.holds (account_id) WHERE status = 'active';

-- The size of the next piece, from the size and the duration of this one:
-- what would have taken two seconds, but never more than twice or less than
-- half of this one, and between a thousand and a million.
CREATE FUNCTION atlas_ledger._next_rows(p_rows bigint, p_took_ms bigint) RETURNS bigint
LANGUAGE sql
IMMUTABLE
SET search_path = pg_catalog, pg_temp
AS $$
    SELECT least(1000000, greatest(1000,
           least(p_rows * 2, greatest(p_rows / 2, p_rows * 2000 / greatest(p_took_ms, 1)))));
$$;

-- Returns the open pass, locked. Opens one when there is none, with the sizes
-- the last one ended with.
CREATE FUNCTION atlas_ledger._open_pass(p_pass_id uuid, p_now timestamptz)
RETURNS atlas_ledger.verification_passes
LANGUAGE plpgsql
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_pass atlas_ledger.verification_passes%ROWTYPE;
    v_account_rows bigint;
    v_journal_rows bigint;
BEGIN
    SELECT p.* INTO v_pass
      FROM atlas_ledger.verification_passes p
     WHERE p.finished_at IS NULL
       FOR UPDATE;
    IF FOUND THEN
        RETURN v_pass;
    END IF;
    SELECT p.account_rows, p.journal_rows INTO v_account_rows, v_journal_rows
      FROM atlas_ledger.verification_passes p
     ORDER BY p.started_at DESC
     LIMIT 1;
    INSERT INTO atlas_ledger.verification_passes AS p
        (pass_id, started_at, walk, account_id, journal_id, account_rows, journal_rows, pieces, variances)
    VALUES
        (p_pass_id, p_now, 'accounts', '00000000-0000-0000-0000-000000000000', '00000000-0000-0000-0000-000000000000',
         coalesce(v_account_rows, 10000), coalesce(v_journal_rows, 10000), 0, 0)
    RETURNING p.* INTO v_pass;
    RETURN v_pass;
END;
$$;

-- Verifies the next piece of the open pass, or the first of a new one, and
-- moves the cursor, all in the caller's transaction: either the piece's
-- result and the new cursor are there, or neither is.
--
-- What is checked is what verify checks, and the held amounts as verify_holds
-- does. Each walk is one statement and so sees one snapshot.
CREATE FUNCTION atlas_ledger.verify_piece(
    p_run_id  uuid,
    p_pass_id uuid,         -- used when this piece opens a pass
    p_now     timestamptz,
    OUT o_pass_id   uuid,
    OUT o_ended     boolean,  -- this was the pass's last piece
    OUT o_accounts  bigint,   -- accounts finished by this piece
    OUT o_variances bigint
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
SET plan_cache_mode = force_custom_plan  -- a plan for these bounds, not for bounds in general
-- PostgreSQL cannot tell how many identifiers lie between two others and takes
-- a narrow range for one row. A nested loop is right for one row, and reads the
-- range again for each of the 200,000 there really are.
SET enable_nestloop = off
AS $$
DECLARE
    v_began    timestamptz := clock_timestamp();  -- a duration, not a time of business
    v_pass     atlas_ledger.verification_passes%ROWTYPE;
    v_max      CONSTANT uuid := 'ffffffff-ffff-ffff-ffff-ffffffffffff';
    v_walk     text;
    v_edge     uuid;
    v_read     bigint;
    v_cut      uuid;    -- the account the piece ended inside of
    v_seq      bigint;
    v_debit    bigint;
    v_credit   bigint;
    v_balance  bigint;
    v_journals uuid[];
    v_affected uuid[];
    v_took     bigint;
BEGIN
    v_pass := atlas_ledger._open_pass(p_pass_id, p_now);
    v_walk := v_pass.walk;
    o_pass_id := v_pass.pass_id;
    o_ended := false;
    o_accounts := 0;

    INSERT INTO atlas_ledger.verification_runs
        (run_id, started_at, accounts_checked, variances, pass_id, piece_no, walk, rows_read, took_ms)
    VALUES (p_run_id, p_now, 0, 0, v_pass.pass_id, v_pass.pieces + 1, v_walk, 0, 0);

    IF v_walk = 'accounts' THEN
        -- Accounts without postings cost something too, so their number is
        -- bounded as well. No row: fewer than that are left.
        SELECT a.account_id INTO v_edge
          FROM atlas_ledger.accounts a
         WHERE a.account_id > v_pass.account_id
         ORDER BY a.account_id
        OFFSET v_pass.account_rows - 1 LIMIT 1;

        WITH slice AS MATERIALIZED (
            SELECT p.account_id, p.account_seq, p.side, p.amount_minor, p.balance_after_minor
              FROM atlas_ledger.postings p
             WHERE (p.account_id, p.account_seq)
                   > (v_pass.account_id, coalesce(v_pass.account_seq, 9223372036854775807))
               AND p.account_id <= coalesce(v_edge, v_max)
             ORDER BY p.account_id, p.account_seq
             LIMIT v_pass.account_rows
        ), size AS (
            SELECT count(*) AS n FROM slice
        ), cut AS (  -- a full slice may have ended inside an account
            SELECT s.account_id, s.account_seq, s.balance_after_minor
              FROM slice s
             WHERE (SELECT z.n FROM size z) = v_pass.account_rows
             ORDER BY s.account_id DESC, s.account_seq DESC
             LIMIT 1
        ), chained AS (
            SELECT s.account_id, s.account_seq, s.side, s.amount_minor,
                   s.account_seq <> 1 + lag(s.account_seq, 1,
                       CASE WHEN s.account_id = v_pass.account_id THEN v_pass.account_seq ELSE 0 END) OVER w AS gap,
                   s.balance_after_minor <> lag(s.balance_after_minor, 1,
                       CASE WHEN s.account_id = v_pass.account_id THEN v_pass.balance_minor ELSE 0 END) OVER w
                       + CASE WHEN s.side = a.normal_side THEN s.amount_minor ELSE -s.amount_minor END AS broken
              FROM slice s
              JOIN atlas_ledger.accounts a ON a.account_id = s.account_id
            WINDOW w AS (PARTITION BY s.account_id ORDER BY s.account_seq)
        ), added AS (
            SELECT c.account_id,
                   coalesce(sum(c.amount_minor) FILTER (WHERE c.side = 'debit'), 0)::bigint  AS debit_minor,
                   coalesce(sum(c.amount_minor) FILTER (WHERE c.side = 'credit'), 0)::bigint AS credit_minor,
                   max(c.account_seq) AS last_seq,
                   bool_or(c.gap)     AS gap,
                   bool_or(c.broken)  AS broken
              FROM chained c
             GROUP BY c.account_id
        ), reserved AS (
            SELECT h.account_id, sum(h.amount_minor - h.captured_minor) AS held_minor
              FROM atlas_ledger.holds h
             WHERE h.status = 'active'
               AND h.account_id >= v_pass.account_id AND h.account_id <= coalesce(v_edge, v_max)
             GROUP BY h.account_id
        ), totals AS (
            SELECT a.account_id,
                   CASE WHEN a.account_id = v_pass.account_id THEN v_pass.debit_minor  ELSE 0 END + coalesce(d.debit_minor, 0)  AS debit_minor,
                   CASE WHEN a.account_id = v_pass.account_id THEN v_pass.credit_minor ELSE 0 END + coalesce(d.credit_minor, 0) AS credit_minor,
                   coalesce(d.last_seq, CASE WHEN a.account_id = v_pass.account_id THEN v_pass.account_seq ELSE 0 END) AS last_seq,
                   coalesce(d.gap, false)    AS gap,
                   coalesce(d.broken, false) AS broken
              FROM atlas_ledger.accounts a
              LEFT JOIN added d ON d.account_id = a.account_id
             WHERE a.account_id >= v_pass.account_id
               AND (a.account_id > v_pass.account_id OR v_pass.account_seq IS NOT NULL)
               AND a.account_id <= coalesce((SELECT c.account_id FROM cut c), v_edge, v_max)
        ), compared AS (  -- every account that is finished by this piece
            SELECT t.account_id,
                   CASE
                       WHEN b.account_id IS NULL                  THEN 'missing_balance'
                       WHEN b.posted_debit_minor  <> t.debit_minor  THEN 'debit_total'
                       WHEN b.posted_credit_minor <> t.credit_minor THEN 'credit_total'
                       WHEN b.posting_seq <> t.last_seq             THEN 'sequence'
                   END AS kind,
                   b.held_minor <> coalesce(r.held_minor, 0) AS misheld
              FROM totals t
              LEFT JOIN atlas_ledger.balances b ON b.account_id = t.account_id
              LEFT JOIN reserved r ON r.account_id = t.account_id
             WHERE NOT EXISTS (SELECT 1 FROM cut c WHERE c.account_id = t.account_id)
        ), found AS (
            INSERT INTO atlas_ledger.verification_variances (run_id, kind, account_id)
            SELECT p_run_id, c.kind, c.account_id FROM compared c WHERE c.kind IS NOT NULL
            UNION ALL
            SELECT p_run_id, 'held_total', c.account_id FROM compared c WHERE c.misheld
            UNION ALL
            SELECT p_run_id, 'sequence_gap', t.account_id FROM totals t WHERE t.gap
            UNION ALL
            SELECT p_run_id, 'running_balance', t.account_id FROM totals t WHERE t.broken
        )
        SELECT z.n, (SELECT count(*) FROM compared), c.account_id, c.account_seq, t.debit_minor, t.credit_minor, c.balance_after_minor
          INTO v_read, o_accounts, v_cut, v_seq, v_debit, v_credit, v_balance
          FROM size z
          LEFT JOIN cut c ON true
          LEFT JOIN totals t ON t.account_id = c.account_id;

        v_pass.account_id := coalesce(v_cut, v_edge, v_max);
        v_pass.account_seq := v_seq;
        v_pass.debit_minor := v_debit;
        v_pass.credit_minor := v_credit;
        v_pass.balance_minor := v_balance;
        IF v_cut IS NULL AND v_edge IS NULL THEN
            v_pass.walk := 'journals';
        END IF;

    ELSIF v_walk = 'journals' THEN
        SELECT j.journal_id INTO v_edge
          FROM atlas_ledger.journals j
         WHERE j.journal_id > v_pass.journal_id
         ORDER BY j.journal_id
        OFFSET v_pass.journal_rows - 1 LIMIT 1;

        -- At least two lines, balanced, in one currency.
        WITH checked AS (
            SELECT j.journal_id,
                   count(p.line_no) < 2
                   OR coalesce(sum(p.amount_minor) FILTER (WHERE p.side = 'debit'), 0)
                      <> coalesce(sum(p.amount_minor) FILTER (WHERE p.side = 'credit'), 0)
                   OR bool_or(p.currency <> j.currency) AS bad
              FROM atlas_ledger.journals j
              LEFT JOIN atlas_ledger.postings p
                ON p.journal_id = j.journal_id
               -- Said twice, because the planner does not carry a range across a join.
               AND p.journal_id > v_pass.journal_id AND p.journal_id <= coalesce(v_edge, v_max)
             WHERE j.journal_id > v_pass.journal_id AND j.journal_id <= coalesce(v_edge, v_max)
             GROUP BY j.journal_id, j.currency
        ), found AS (
            INSERT INTO atlas_ledger.verification_variances (run_id, kind, journal_id)
            SELECT p_run_id, 'journal', c.journal_id FROM checked c WHERE c.bad
        )
        SELECT count(*) INTO v_read FROM checked;

        v_pass.journal_id := coalesce(v_edge, v_max);
        IF v_edge IS NULL THEN
            v_pass.walk := 'totals';
        END IF;

    ELSE
        -- What the pieces cannot show: every balance at one instant.
        WITH sums AS (
            SELECT a.currency, count(*) AS n, sum(b.posted_debit_minor) <> sum(b.posted_credit_minor) AS bad
              FROM atlas_ledger.balances b
              JOIN atlas_ledger.accounts a ON a.account_id = b.account_id
             GROUP BY a.currency
        ), found AS (
            INSERT INTO atlas_ledger.verification_variances (run_id, kind, currency)
            SELECT p_run_id, 'currency_total', s.currency FROM sums s WHERE s.bad
        )
        SELECT coalesce(sum(s.n), 0)::bigint INTO v_read FROM sums s;
        o_ended := true;
    END IF;

    -- Stop the affected accounts, as verify does and in the same order.
    SELECT array_agg(v.journal_id) INTO v_journals
      FROM atlas_ledger.verification_variances v
     WHERE v.run_id = p_run_id AND v.journal_id IS NOT NULL;
    SELECT array_agg(DISTINCT x.account_id) INTO v_affected
      FROM (SELECT v.account_id
              FROM atlas_ledger.verification_variances v
             WHERE v.run_id = p_run_id AND v.account_id IS NOT NULL
            UNION ALL
            SELECT p.account_id
              FROM atlas_ledger.postings p
             WHERE p.journal_id = ANY (v_journals)) AS x;

    PERFORM 1
       FROM atlas_ledger.balances b
      WHERE b.account_id = ANY (v_affected)
      ORDER BY b.account_id
        FOR NO KEY UPDATE;

    UPDATE atlas_ledger.accounts a
       SET status = 'frozen'
     WHERE a.status = 'active' AND a.account_id = ANY (v_affected);

    SELECT count(*) INTO o_variances FROM atlas_ledger.verification_variances v WHERE v.run_id = p_run_id;
    v_took := ceil(extract(epoch FROM clock_timestamp() - v_began) * 1000);

    UPDATE atlas_ledger.verification_runs r
       SET accounts_checked = o_accounts, variances = o_variances, rows_read = v_read, took_ms = v_took
     WHERE r.run_id = p_run_id;

    -- Only a full piece says how long a full piece takes.
    UPDATE atlas_ledger.verification_passes p
       SET walk = v_pass.walk,
           account_id = v_pass.account_id, account_seq = v_pass.account_seq,
           debit_minor = v_pass.debit_minor, credit_minor = v_pass.credit_minor, balance_minor = v_pass.balance_minor,
           journal_id = v_pass.journal_id,
           account_rows = CASE WHEN v_walk = 'accounts' AND v_read = p.account_rows
                               THEN atlas_ledger._next_rows(p.account_rows, v_took) ELSE p.account_rows END,
           journal_rows = CASE WHEN v_walk = 'journals' AND v_read = p.journal_rows
                               THEN atlas_ledger._next_rows(p.journal_rows, v_took) ELSE p.journal_rows END,
           pieces = p.pieces + 1,
           variances = p.variances + o_variances,
           finished_at = CASE WHEN o_ended THEN p_now END
     WHERE p.pass_id = v_pass.pass_id;
END;
$$;

-- For the piece that ran into the statement timeout: its transaction is gone,
-- and with it all it knew. This halves the next one, in a transaction of its own.
CREATE FUNCTION atlas_ledger.shrink_piece(p_pass_id uuid, p_now timestamptz) RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_pass atlas_ledger.verification_passes%ROWTYPE;
BEGIN
    v_pass := atlas_ledger._open_pass(p_pass_id, p_now);
    UPDATE atlas_ledger.verification_passes p
       SET account_rows = CASE p.walk WHEN 'accounts' THEN greatest(1000, p.account_rows / 2) ELSE p.account_rows END,
           journal_rows = CASE p.walk WHEN 'journals' THEN greatest(1000, p.journal_rows / 2) ELSE p.journal_rows END
     WHERE p.pass_id = v_pass.pass_id;
END;
$$;

-- P6-4's function asked the newest run. A piece is the newest run of a few
-- accounts only, so a clean one says nothing about the others. What ends a
-- variance is now a full run that does not find it: a variance counts when it
-- was found by the newest full run or by any run since.
CREATE OR REPLACE FUNCTION atlas_ledger.unfreeze_account(p_account_id uuid, OUT o_outcome text)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_status text;
    v_owner  uuid;
    v_since  timestamptz;
BEGIN
    PERFORM 1 FROM atlas_ledger.balances b WHERE b.account_id = p_account_id FOR NO KEY UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'ledger: unknown account' USING ERRCODE = 'AL002';
    END IF;
    SELECT a.status, a.owner_id INTO v_status, v_owner
      FROM atlas_ledger.accounts a
     WHERE a.account_id = p_account_id;
    IF v_owner IS NULL THEN
        RAISE EXCEPTION 'ledger: a platform account is not unfrozen by request' USING ERRCODE = 'AL001';
    END IF;

    IF v_status = 'closed' THEN
        o_outcome := 'account_closed';
        RETURN;
    END IF;
    IF v_status = 'active' THEN
        o_outcome := 'already_active';
        RETURN;
    END IF;

    SELECT max(r.started_at) INTO v_since
      FROM atlas_ledger.verification_runs r
     WHERE r.pass_id IS NULL;
    IF EXISTS (SELECT 1
                 FROM (SELECT v.run_id
                         FROM atlas_ledger.verification_variances v
                        WHERE v.account_id = p_account_id
                       UNION ALL
                       SELECT v.run_id
                         FROM atlas_ledger.verification_variances v
                         JOIN atlas_ledger.postings p ON p.journal_id = v.journal_id
                        WHERE p.account_id = p_account_id) AS f
                 JOIN atlas_ledger.verification_runs r ON r.run_id = f.run_id
                WHERE v_since IS NULL OR r.started_at >= v_since)
    THEN
        o_outcome := 'variance_open';
        RETURN;
    END IF;

    UPDATE atlas_ledger.accounts a SET status = 'active' WHERE a.account_id = p_account_id;
    o_outcome := 'active';
END;
$$;

REVOKE ALL ON FUNCTION
    atlas_ledger._next_rows, atlas_ledger._open_pass, atlas_ledger.verify_piece, atlas_ledger.shrink_piece
FROM PUBLIC;
GRANT EXECUTE ON FUNCTION atlas_ledger.verify_piece, atlas_ledger.shrink_piece TO atlas_worker;

RESET ROLE;
```

- `CREATE INDEX` on `holds` is not `CONCURRENTLY`, for P7-2's reason: a file that runs outside a transaction runs as a role that does not own the table. It blocks placing and ending a hold while it builds. Apply this file with the worker stopped.
- **`unfreeze_account` changes here because it must.** P6-4's version asks the newest run whether it found something about the account. With pieces, the newest run has nearly always looked at other accounts, and two people could unfreeze a wallet whose books do not agree. The runbook's order stays what it was: repair, run `dbctl verify` until it is clean, then unfreeze.
- **No nested loops.** PostgreSQL cannot tell how many identifiers lie between two others and takes a narrow range for one row. On ten million postings it therefore read the postings of 20,000 journals once for each of those journals, and the piece did not end in a minute. `enable_nestloop = off` on the function leaves hash and merge joins, whose cost follows what is really there. The accounts of a bad journal are looked up through an array and not a join, so that they are found by index all the same.
- A second worker that reaches `_open_pass` waits for the first one's row lock, and the cursor it then reads is the moved one. The advisory lock in front only saves it the wait. No new lock number is needed.

**What ran.** This file was applied to PostgreSQL 18.7 on top of [ledger_draft.sql](ledger_draft.sql) and P6-4's functions, and called as `atlas_worker`.

- *Small, 35,000 postings, 17,500 journals, 3,002 accounts:* a clean pass finds nothing, and its accounts, postings and journals add up to what the tables hold, in 6 pieces and in 12. One damage of each kind planted together (`debit_total`, `credit_total` on the last account, `sequence`, `sequence_gap`, `running_balance` inside a split platform account, `held_total`, `missing_balance`, an unbalanced journal, a journal without lines) was found in one pass, the same set `verify` and `verify_holds` find, with `currency_total` for both currencies. The accounts were frozen. Every piece run and rolled back before it was run: nothing skipped. Damage behind the cursor: nothing in that pass, found in the next. Accounts opened ahead of and behind the cursor, the unfreeze rules, the refusals of test 37 and the sizes of test 34 came out as those tests say. So did the nine pieces of tests 24, 26 and 27, and the mutation below.
- *Two workers and four posting connections for 20 s:* 9,931 transfers, 88 pieces, 29 passes, no variance, no number missing or taken twice. This called `VerifyPiece` through pgx.
- *Ten million postings, 5,000,000 journals, 100,002 accounts, limit 5 s:*

| PostgreSQL | Pass | Pieces | Longest piece |
|---|---|---|---|
| 3 GB of memory, first pass, from size 10,000 | 244 s of work | 125 | 4.6 s |
| the same, second pass, tables mostly in memory | 75 s | 41 | 3.5 s |
| 320 MB, as in `compose.yaml`, stopped after 366,000 postings in 143 s | about 70 minutes of work by that rate, which is about a day at 20 pieces a tick | 51, and 14 ended by the limit and done again | 5.0 s |

These are trials on a machine that did other work, made with synchronous writes off. They say that the design holds and how much the disk decides. They are not the measurement: that is step 3. `verifyPieces` and the metrics were compiled and not run.

```go
// file: internal/ledger/pieces.go

package ledger

import (
	"context"
	"fmt"
	"time"

	"github.com/jackc/pgx/v5"

	"github.com/MichaelSeveen/atlas/internal/platform/id"
	"github.com/MichaelSeveen/atlas/internal/platform/pg"
)

type passKind struct{}

func (passKind) Prefix() string { return "vps" }

// PassID identifies one pass over the whole ledger, which is many runs.
type PassID = id.ID[passKind]

// Piece is what one piece of a pass found. Its Accounts are those it finished.
type Piece struct {
	Report

	Pass  PassID
	Ended bool // it was the last piece of its pass
}

// Progress says how much of the ledger is proven, and since when.
type Progress struct {
	// ProvenSince is the start of the last complete pass or of the last full
	// run, whichever is later, and zero when there was neither. Everything
	// committed before it has been checked at least once since, so no proof
	// in use is older.
	ProvenSince  time.Time
	PassDuration time.Duration // of the last complete pass; zero when there is none
	Open         int64         // variances found by the newest full run or by any run since
}

const (
	verifyPiece = `SELECT o_pass_id, o_ended, o_accounts FROM atlas_ledger.verify_piece($1, $2, $3)`
	shrinkPiece = `SELECT atlas_ledger.shrink_piece($1, $2)`

	selectProgress = `
		WITH pass AS (
			SELECT started_at, finished_at
			FROM atlas_ledger.verification_passes
			WHERE finished_at IS NOT NULL
			ORDER BY started_at DESC
			LIMIT 1
		), whole AS (
			SELECT max(started_at) AS started_at
			FROM atlas_ledger.verification_runs
			WHERE pass_id IS NULL
		)
		SELECT greatest((SELECT started_at FROM pass), (SELECT started_at FROM whole)),
			(SELECT (extract(epoch FROM finished_at - started_at) * 1000000)::bigint FROM pass),
			(SELECT count(*)
			 FROM atlas_ledger.verification_variances v
			 JOIN atlas_ledger.verification_runs r ON r.run_id = v.run_id
			 WHERE r.started_at >= coalesce((SELECT started_at FROM whole), '-infinity'))`
)

// VerifyPiece verifies the next piece of the open pass, or opens one, and
// moves the pass's cursor in the same transaction. It records and freezes as
// Verify does. Only the worker's database role may run it.
func VerifyPiece(ctx context.Context, tx pgx.Tx, at time.Time) (Piece, error) {
	p := Piece{Report: Report{Run: id.New[runKind]()}}
	err := tx.QueryRow(ctx, verifyPiece, p.Run, id.New[passKind](), at).Scan(&p.Pass, &p.Ended, &p.Accounts)
	if err != nil {
		return Piece{}, fmt.Errorf("verify a piece of the ledger: %w", err)
	}
	p.Variances, err = variances(ctx, tx, p.Run)
	return p, err
}

// ShrinkPiece halves the next piece. It is for the caller whose VerifyPiece
// was ended by the statement timeout, in a transaction of its own.
func ShrinkPiece(ctx context.Context, tx pgx.Tx, at time.Time) error {
	if _, err := tx.Exec(ctx, shrinkPiece, id.New[passKind](), at); err != nil {
		return fmt.Errorf("halve the next piece: %w", err)
	}
	return nil
}

// VerificationProgress reads how old the proof of the ledger is.
func VerificationProgress(ctx context.Context, db pg.DB) (Progress, error) {
	var (
		p      Progress
		since  *time.Time
		micros *int64
	)
	if err := db.QueryRow(ctx, selectProgress).Scan(&since, &micros, &p.Open); err != nil {
		return Progress{}, fmt.Errorf("read verification progress: %w", err)
	}
	if since != nil {
		p.ProvenSince = *since
	}
	if micros != nil {
		p.PassDuration = time.Duration(*micros) * time.Microsecond
	}
	return p, nil
}
```

`internal/ledger/verify.go` changes with it: `Variance` gains `Currency string // empty unless the variance is about a currency as a whole`, and the query that `Verify` ends with becomes `variances`, which reads the fourth column too and which `VerifyPiece` shares:

```go
// file: internal/ledger/verify.go (added; Verify ends with a call of variances)

const selectVariances = `
	SELECT kind, account_id, journal_id, coalesce(currency, '')
	FROM atlas_ledger.verification_variances
	WHERE run_id = $1
	ORDER BY kind, account_id, journal_id, currency`

func variances(ctx context.Context, tx pgx.Tx, run RunID) ([]Variance, error) {
	rows, err := tx.Query(ctx, selectVariances, run)
	if err != nil {
		return nil, fmt.Errorf("list variances: %w", err)
	}
	found, err := pgx.CollectRows(rows, scanVariance)
	if err != nil {
		return nil, fmt.Errorf("list variances: %w", err)
	}
	return found, nil
}

func scanVariance(row pgx.CollectableRow) (Variance, error) {
	var v Variance
	err := row.Scan(&v.Kind, &v.Account, &v.Journal, &v.Currency)
	return v, err
}
```

`internal/platform/pg/errors.go` gains one question beside `IsLockTimeout`:

```go
// IsStatementTimeout reports whether PostgreSQL ended a statement that ran too
// long. A statement ended because its context was cancelled has the same code.
func IsStatementTimeout(err error) bool {
	pgErr, ok := errors.AsType[*pgconn.PgError](err)
	return ok && pgErr.Code == "57014"
}
```

```go
// file: cmd/worker/verify.go

package main

import (
	"context"
	"fmt"
	"time"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/MichaelSeveen/atlas/internal/ledger"
	"github.com/MichaelSeveen/atlas/internal/platform/pg"
)

// verifyLock lets one worker verify at a time (sql.md section 5).
const verifyLock = 7238003

// verified is what one tick of the scheduled verification did.
type verified struct {
	pieces    int
	timeouts  int   // pieces the statement timeout ended; they are done again, smaller
	accounts  int64 // finished by these pieces
	variances int
	ended     ledger.PassID // the pass that ended with the last piece; zero when none did
}

// verifyPieces verifies up to limit pieces of the ledger, each in a
// transaction of its own. It stops early when a pass has ended, and when
// another worker is verifying. A piece that runs into the statement timeout
// counts towards limit, so a slow disk cannot keep it here.
func verifyPieces(ctx context.Context, pool *pgxpool.Pool, now func() time.Time, limit int) (verified, error) {
	var done verified
	for done.pieces+done.timeouts < limit {
		var (
			piece ledger.Piece
			mine  bool
		)
		err := pg.InTx(ctx, pool, func(tx pgx.Tx) error {
			err := tx.QueryRow(ctx, `SELECT pg_try_advisory_xact_lock($1)`, verifyLock).Scan(&mine)
			if err != nil {
				return fmt.Errorf("lock verification: %w", err)
			}
			if !mine {
				return nil
			}
			piece, err = ledger.VerifyPiece(ctx, tx, now())
			return err
		})
		if pg.IsStatementTimeout(err) {
			// The piece is undone and its cursor has not moved. The next one
			// begins at the same place and reads half as much.
			err = pg.InTx(ctx, pool, func(tx pgx.Tx) error {
				return ledger.ShrinkPiece(ctx, tx, now())
			})
			if err != nil {
				return done, err
			}
			done.timeouts++
			continue
		}
		if err != nil || !mine {
			return done, err
		}
		done.pieces++
		done.accounts += piece.Accounts
		done.variances += len(piece.Variances)
		if piece.Ended {
			done.ended = piece.Pass
			return done, nil
		}
	}
	return done, nil
}
```

*The worker.* On each tick P3-4's loop calls `verifyPieces` in place of `ledger.Verify` and `VerifyHolds`, and logs one line for the tick with the pieces, the accounts finished and the variances. `cmd/worker/config.go` gains `ATLAS_LEDGER_VERIFY_PIECES`, 1 to 100, default 20: at two seconds each that is at most 40 s of one connection's work in fifteen minutes. A small ledger ends its pass before that and the tick stops there.

*Metrics.* `atlas.ledger.verify.runs` counts pieces, and a piece that ran into the limit as `error`. After each tick `ledger.VerificationProgress` is read once and sets:

| Gauge | Meaning |
|---|---|
| `atlas.ledger.verify.proven_since` | Unix seconds. Now minus this is the most that can have passed since any account or journal was last checked, the ones this pass has not reached included: those were checked by the pass before, which began no earlier. 0 when nothing was ever proven |
| `atlas.ledger.verify.pass_duration` | seconds from the start of the last complete pass to its last piece |
| `atlas.ledger.verify.pieces` | pieces verified in the last tick |
| `atlas.ledger.verify.variances` | as before in P3-4, but counted from the newest full run on, so that a clean piece about other accounts does not set it back to 0 |

`docs/runbooks/LEDGER_VARIANCE.md` gets these conditions that need a person, in place of P3-4's two. No alert is built on them (`DECISIONS.md` 10.9).

1. `variances` above zero. The accounts are frozen already. The way out is unchanged and ends with a clean `dbctl verify`. A `currency_total` names no account: run `dbctl verify`, which names what disagrees; if it finds nothing, a balance and its postings are wrong in the same way, and the restore drill's copy is where to compare.
2. `last_run` older than three intervals, or `pieces` at 0 for three ticks: the pieces fail, or no worker holds the lock. The log line has the error.
3. `proven_since` older than three days: raise `ATLAS_LEDGER_VERIFY_PIECES`. If it is 100 already, bring the number to the owner, with the remedy below.

*The remedy that is not built.* The walk over accounts reads each account's postings from wherever they lie in the table, and that is most of a pass. An index that also holds what the walk reads makes it sequential: `UNIQUE (account_id, account_seq) INCLUDE (side, amount_minor, balance_after_minor)` in place of today's `postings_account_id_account_seq_key`. Tried on the ten million postings with PostgreSQL held to 320 MB: without it a piece of two seconds read about 5,000 postings; with it about 300,000, and the whole walk over accounts took 68 s. The index grew from 387 to 644 MB. Every posting would pay for the wider index, and building it stops posting for minutes at ten million rows. So it is taken only when condition 3 holds at 100 pieces, in a pull request of its own that also runs P1-1's benchmark before and after.

*The full run* stays what it is: `dbctl verify`, as the worker's role, with the limit of P7-1. `ledgertest.AssertConsistent` and the drills use it, and so does a person who wants an answer about one instant. It is no routine and nobody has to remember it. It may run beside a pass: both only read, and where both freeze, each locks balance rows in the same order.

*What a full run costs the others.* While it lasts, its snapshot keeps vacuum from removing row versions, and `balances` is updated in place many times a second. A piece holds a snapshot for about two seconds. Run `perf:mixed` at the recorded rate alone, with `dbctl verify` beside it, and with a worker whose interval is `1m` and whose pieces are 20 beside it, and record all three.

*Putting it into service.* Stop the worker, apply the migration, start the new worker. The first tick opens the first pass. Until that has ended, `proven_since` is the start of the last full run.

**Tests first** (branch A: 22 and 23; branch B: all)

One ledger serves most of them. It has four wallets A, B, C and D, opened in this order; deposits of `1000000` to A, B and C; then 1,500 transfers of `5` from A to B and 500 of `5` from B to C. That is 2,003 journals and 4,006 postings, and nothing on D. A helper `piece` verifies one piece and then, as the owner, sets both sizes back to 1,000, so where a piece ends depends on no clock. A pass is then nine pieces: five of accounts that read 1,000, 1,000, 1,000, 1,000 and 6 postings, three of journals that read 1,000, 1,000 and 3, and the last. The platform's accounts have fixed identifiers that sort before the wallets', so the first piece ends inside A, the second and the third inside B, and the fourth inside C.

22. `TestVerificationPastTheRolesLimitIsAnError` (in `cmd/worker`) — the loop's pool is opened with `statement_timeout=1ms` in its URL, over 2,000 postings: the tick counts one `error`, `verification_runs` has no new row and no account is frozen. A second loop with the role's own limit then ends as `clean`. This holds that the worker lifts nothing. On branch B the tick counts at least one `error`, and test 29 has the rest.
23. `TestFullVerificationHasItsOwnLimit` (in `cmd/dbctl`) — with `statement_timeout=1ms` in the worker's URL and 2,000 postings, `dbctl verify` is clean; with `-statement-timeout 1ms` it fails, exits with 1 and records no run.
24. `TestAPassCoversEverythingOnce` — nine pieces with the numbers above, `Ended` on the ninth only, no variance. The pieces' accounts add up to the rows of `accounts`, their postings to 4,006 and their journals to 2,003. After the third the cursor is B at sequence 1,496 with debits `0`, credits `1007475` and balance `1007475`. A tenth piece opens a second pass.
25. `TestAPassFindsEachKindOfTampering` — a row for each case of P1-3 test 2, and `held_total` as in P4-1: a pass reports the kind that `Verify` and `VerifyHolds` report, for the same account or journal, and freezes the same accounts. A `running_balance` changed at B's sequence 1,000, which is in the middle of a split account, is found too. A balance row whose credit total and balance are raised by `7` also gives `currency_total` with `NGN` in the last piece, which freezes nobody.
26. `TestAVarianceInTheLastPieceIsFoundWithinThePass` — D's credit total and balance are `7` with no posting. The fifth piece reports `credit_total` for D. D is `frozen` once that piece has committed, with the pass still open; A, B and C are `active`.
27. `TestAVarianceBehindTheCursorIsFoundByTheNextPass` — after the third piece A's `posting_seq` is raised by one. The pass ends with no variance, A is `active`, and `ProvenSince` is that pass's start. The next pass reports `sequence` for A in its second piece. The first half of this test is a limit of the design, written down as a test.
28. `TestAnInterruptedPassSkipsNothing` — before each of the nine pieces the same piece is run and rolled back, and the pass's row is equal to what it was, column by column. Then it is run and committed. The end is test 24's.
29. `TestAPieceThatTimesOutIsDoneAgainSmaller` (in `cmd/worker`) — a connection of the test holds `postings` in `ACCESS EXCLUSIVE` mode; the worker's pool has `statement_timeout=500ms` and `lock_timeout=0`. `verifyPieces` with a limit of 2 returns 0 pieces, 2 timeouts and no error; `account_rows` is 2,500 after 10,000, the cursor is at the beginning, and `verification_runs` is empty. The lock is released: the pass then ends as in test 24.
30. `TestAccountsOpenedDuringAPass` — after the third piece one account is opened with a new identifier and one, as the owner, with an identifier below A's. The pass ends without a variance and has counted the first and not the second; the next pass counts both.
31. `TestTwoWorkersNeverTakeTheSamePiece` — two goroutines each call `verifyPieces` with a limit of 100 until three passes have ended: every pass's runs are numbered 1 to `pieces` without a gap or a repeat. While a test's connection holds `7238003`, `verifyPieces` returns 0 pieces without waiting. Without the advisory lock, `VerifyPiece` in two open transactions: the second waits for the first and takes the piece after it.
32. `TestAPassWhilePostingIsClean` — four goroutines post transfers among the wallets while three passes run: no variance, no account frozen.
33. `TestPassAndFullRunAgreeProperty` (`rapid`) — over random histories of deposits, transfers, reversals and holds, with at most one balance row or posting altered at random: a pass finds something exactly when `Verify` and `VerifyHolds` do.
34. `TestNextPieceSize` — `_next_rows` as the owner: 10,000 rows in 100 ms give 20,000; 400,000 in 4,000 ms give 200,000; 100,000 in 2,500 ms give 80,000; 1,000 in 9,000 ms give 1,000; 800,000 in 1,000 ms give 1,000,000; 10,000 in 0 ms give 20,000. A piece that read less than it might leaves the size alone.
35. `TestPiecesReadByIndex` — with `auto_explain` as in `verify.sql`, over 50,000 postings and a piece of 1,000: `postings` is read by `postings_account_id_account_seq_key` in an accounts piece and by `postings_pkey` or `postings_journal_id_account_id_key` in a journals piece, and never by a sequential scan. No `Nested Loop` has `accounts`, `balances`, `journals` or `postings` below it. Fifty thousand postings are too few to make the wrong plan slow, which is why the test reads the plan and not the clock.
36. `TestOnlyAFullRunEndsAVariance` — A's variance is found by a piece and then repaired. `unfreeze_account` answers `variance_open`, also after a whole clean pass; after a clean `Verify` it answers `active`. P6-4 test 11 stays as it is, with `Verify` as its clean run.
37. `TestOnlyTheWorkerMayVerifyAPiece` — `verify_piece` and `shrink_piece` as `atlas_api`: `42501`. `_open_pass`, `_next_rows`, and an `UPDATE` of `verification_passes`, as `atlas_worker`: `42501`.

`TestSuiteDetectsMutatedLedgerFunctions` (P1-3) gains one mutation on branch B: in `verify_piece`, the `>` between `(p.account_id, p.account_seq)` and the cursor becomes `>=`, and test 24 must fail.

**Steps**

1. `verify.sql`, the task, the three sizes. Write the durations down before opening an editor.
2. Apply the rule. Say in the pull request which row of the table it was.
3. The branch and its tests. On branch B then, on the ten million postings and on the reference dataset, a worker with `ATLAS_LEDGER_VERIFY_INTERVAL=1m` and nothing else running, until two passes have ended. No tick may count an `error`. Read the sizes and durations:

   ```sql
   SELECT walk, count(*) AS pieces, max(took_ms), percentile_disc(0.5) WITHIN GROUP (ORDER BY took_ms) AS median_ms, max(rows_read)
   FROM atlas_ledger.verification_runs
   WHERE pass_id = (SELECT pass_id FROM atlas_ledger.verification_passes WHERE finished_at IS NOT NULL ORDER BY started_at DESC LIMIT 1)
   GROUP BY walk;
   ```

   Then the three runs of `perf:mixed` of "What a full run costs the others".
4. On branch B: `sql.md` §5, the row of `7238003` becomes "one scheduled ledger verification, or one piece of one, at a time". `TestRolePrivileges` gains the grants. In `STATUS.md`: the pieces setting, and that no person runs a weekly verification.
5. `PERFORMANCE.md`, *Verification at size*: every duration with its command, on branch B the pass's duration, pieces and largest `took_ms` at each size, and "not run: disk" where that is so.

**Accept** `task check`; `task test:db`; `task test:db:repeat PKG=./cmd/worker RUN=TestTwoWorkersNeverTakeTheSamePiece COUNT=20` on branch B; `task ledger:verify`; `task db:drill`; the table of durations with its commands.

**Do not** sample accounts, verify in parallel sessions, partition `postings`, or move verification to another process. Do not raise or lift the statement timeout in `cmd/worker`. Do not add a second kind of scheduled check beside the pass, a watermark for each account, or a setting for the size of a piece. Do not let the size come from the planner's statistics or from `balances.posting_seq`, which is one of the things being checked. Do not unfreeze anything by itself when a later pass is clean.

**Commit** Branch A: `ledger: measure a full verification at size` · Branch B: `ledger: verify the whole ledger in pieces`

---
## P7-4 · Failure drills

**Goal** Ten ways to break Atlas, each one command. Each ends by comparing every module's rows with the ledger, and says what it measured. None needs a person to judge the result.

**Needs** P7-1.

**Read first** `DECISIONS.md` 5.10, 6.13, 9.1 to 9.5, 10.4; R2-2 (`db/recovery`), R2-7, R2-8, R3-3 (`a.command`), R3-6; P4-5, P4-6, P5-2, P5-3, P6-6, P6-7, P6-8; the four scripts in `db/recovery/`.

**Contract first** Nothing.

**Create**

| File | Content |
|---|---|
| `internal/platform/failpoint/failpoint.go`, `api.go`, `worker.go`, `failpoint_test.go` | the mechanism, and the points of each process |
| `cmd/drill/main.go`, `config.go`, `rig.go`, `traffic.go`, `crash.go`, `outage.go`, `restore.go`, `settlement.go`, `reconcile.go`, `drill_test.go` | the driver |
| `db/recovery/point.sh` | chooses the instant to restore to |

**Failpoints**

```go
// file: internal/platform/failpoint/failpoint.go

// Package failpoint makes a process die at a named place, so that a drill can
// show what a crash there leaves behind. Outside the local and test
// environments nothing can be armed, and an unarmed point does nothing.
package failpoint

import (
	"fmt"
	"slices"
	"sync/atomic"
)

// Point names one place in one process. The points of a process are listed in
// the file named after it.
type Point string

// ExitCode is what an armed process exits with: the code a shell reports for
// a process killed with SIGKILL. No other path in the code exits with it.
const ExitCode = 137

type trap struct {
	at  Point
	die func(Point)
}

var armed atomic.Pointer[trap]

// Arm makes the first Hit of the point called name run die, which must not
// return. known is the process's own list; a name that is not in it is an
// error, so a drill cannot pass because of a spelling mistake. An empty name
// arms nothing. Call it once, before the process takes any work.
func Arm(name string, known []Point, die func(Point)) error {
	if name == "" {
		return nil
	}
	p := Point(name)
	if !slices.Contains(known, p) {
		return fmt.Errorf("failpoint: this process has no point %q", name)
	}
	armed.Store(&trap{at: p, die: die})
	return nil
}

// Hit ends the process if p is armed. Unarmed, it costs one atomic load.
func Hit(p Point) {
	if t := armed.Load(); t != nil && t.at == p {
		t.die(p)
	}
}
```

```go
// file: internal/platform/failpoint/api.go

package failpoint

// The API's points, in the order a command passes them. They are all in
// API.command, so every command with an idempotency key has them.
const (
	// APIChanged: the use case has run and the ledger has posted. The response
	// is not stored and nothing is committed.
	APIChanged Point = "api.command.changed"
	// APIStored: the response is stored in the same transaction, which is not
	// committed.
	APIStored Point = "api.command.stored"
	// APICommitted: the transaction is committed and the client has heard
	// nothing.
	APICommitted Point = "api.command.committed"
)

// API lists every point of cmd/api.
var API = []Point{APIChanged, APIStored, APICommitted}
```

```go
// file: internal/platform/failpoint/worker.go

package failpoint

// The worker's points. Each stands between two steps that cannot be one
// transaction. A place inside a database function is not one of them: there a
// crash rolls the function back, which PostgreSQL's own tests cover.
const (
	// SubmitRecorded: the payout is `submitted`, its hold is committed and its
	// attempt is stored. The provider has not been called.
	SubmitRecorded Point = "worker.submit.recorded"
	// SubmitAnswered: the provider has answered and nothing of it is stored.
	SubmitAnswered Point = "worker.submit.answered"
	// SubmitApplied: the outcome is committed and the message is not marked
	// processed, so it will be delivered again.
	SubmitApplied Point = "worker.submit.applied"
	// InquireClaimed: the inquiry is claimed and not sent.
	InquireClaimed Point = "worker.inquire.claimed"
	// InquireAnswered: the inquiry is answered and nothing of it is stored.
	InquireAnswered Point = "worker.inquire.answered"
	// ImportValidated: a settlement file has passed its first reading and is
	// claimed, and none of its lines is stored.
	ImportValidated Point = "worker.import.validated"
	// ApplyLine: one settlement line is applied and others remain.
	ApplyLine Point = "worker.apply.line"
	// ApplyDone: every line is applied and the settlement journal is not posted.
	ApplyDone Point = "worker.apply.lines_done"
	// StatementStored: a statement's files are in the object store. Their
	// digests are not recorded and the statement is still `generating`.
	StatementStored Point = "worker.statement.stored"
)

// Worker lists every point of cmd/worker.
var Worker = []Point{
	SubmitRecorded, SubmitAnswered, SubmitApplied, InquireClaimed, InquireAnswered,
	ImportValidated, ApplyLine, ApplyDone, StatementStored,
}
```

Where each call goes. A point stands between two steps that are not one transaction, or inside a transaction to show that it is undone whole.

| Point | The line goes |
|---|---|
| `api.command.changed`, `api.command.stored`, `api.command.committed` | in `a.command`, below |
| `worker.submit.recorded` | `internal/payout`, `Processor.advance` (P4-6), in the branch `next.kind == "submit"`: before `p.provider.Submit` |
| `worker.submit.answered` | same branch: after `p.provider.Submit` has returned, whatever it returned |
| `worker.submit.applied` | same function: after the second `pg.InTx` returns nil, when `next.kind == "submit"` |
| `worker.inquire.claimed` | same function, in the other branch: before `p.provider.Inquire` |
| `worker.inquire.answered` | the other branch: after `p.provider.Inquire` has returned |
| `worker.import.validated` | `internal/settlement`, `Worker.importFile` (P5-2): after `w.claim` returns nil, before the second reading |
| `worker.apply.line` | `Worker.Apply` (P5-3): in the `default` branch, after `applied++` |
| `worker.apply.lines_done` | same function: before the last line, `return w.settle(ctx, which)` |
| `worker.statement.stored` | `internal/statement/generate.go`, `Generator.Handle` (P6-6): after the loop over `st.Formats`, before the last line, `return g.finish(ctx, st, doc, made)` |

The statement's artifact rows and the objects' identifiers exist from the first transaction of the first run (P6-6), so the files of a run that dies there are not lost to anybody. The next run reads the same identifiers, renders the same bytes, writes them to the same objects, and `finish` then records the digests and `ready` in one transaction.

A capture and the payout's status are one transaction, so there is no point between them: a crash there is PostgreSQL's to undo, and `worker.submit.answered` leaves exactly that state.

`a.command` (`http.md` §5) gains three lines:

```go
// file: cmd/api/internal/server/command.go (inside command)

		done, err := a.attempt(ctx, tx, r, actor, fn)
		if err != nil {
			return err
		}
		failpoint.Hit(failpoint.APIChanged)
		send, replayed = done.live, false
		if err := idempotency.Complete(ctx, tx, key, done.keep, a.now(), cmp.Or(done.ttl, idempotency.Retention)); err != nil {
			return err
		}
		failpoint.Hit(failpoint.APIStored)
		return nil
	})
	if err != nil {
		return err
	}
	failpoint.Hit(failpoint.APICommitted)
```

`cmd/api/config.go` and `cmd/worker/config.go` read `ATLAS_FAILPOINT`, optional, and the worker reads `ATLAS_CLOCK_OFFSET` (duration, default 0, from -10m to 10m). Either one set outside `local` and `test` is an error that names it. In `run`, before anything else is started:

```go
	err := failpoint.Arm(cfg.failpoint, failpoint.Worker, func(p failpoint.Point) { // failpoint.API in cmd/api
		log.WarnContext(ctx, "failpoint reached", "point", string(p))
		os.Exit(failpoint.ExitCode) // no deferred call runs, as when the machine is lost
	})
	if err != nil {
		return err
	}
```

The worker's clock becomes `func() time.Time { return time.Now().Add(cfg.clockOffset).UTC().Truncate(time.Microsecond) }`. There is one such function in `cmd/worker/main.go`, and everything in the process has it from there.

**The restored server.** `postgres-restore` stays as it is, on a network without a way out, for `db:drill`. The drills need a restored server that the API and the worker can reach:

```yaml
# file: deploy/local/compose.yaml (added under services)
  postgres-drill:
    image: docker.io/library/postgres:18.7-alpine@sha256:8b91ad9fee480dd9c050dd82285299bd6922db2a7cf19afb00fdb936ec561ce5
    profiles: [drill]
    entrypoint: ["/recovery/restore-entrypoint.sh"]
    environment:
      PGDATA: /var/lib/postgresql/restore-data
      ATLAS_POSTGRES_DB: ${ATLAS_POSTGRES_DB:?required}
      ATLAS_POSTGRES_MIGRATION_USER: ${ATLAS_POSTGRES_MIGRATION_USER:?required}
      ATLAS_POSTGRES_MIGRATION_PASSWORD: ${ATLAS_POSTGRES_MIGRATION_PASSWORD:?required}
    volumes:
      - ../../db/recovery:/recovery:ro
      - atlas-postgres-backups:/backups:ro
      - atlas-postgres-wal:/wal-archive:ro
      - atlas-postgres-drill:/var/lib/postgresql/restore-data
    ports:
      - "127.0.0.1:35432:5432"
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -h 127.0.0.1 -p 5432"]
      interval: 2s
      timeout: 2s
      retries: 60
    restart: "no"
    mem_limit: 320m
    pids_limit: 128
    networks: [atlas-drill]
```

with `atlas-drill:` under `networks` and `atlas-postgres-drill:` under `volumes`. The image line is the one `postgres` has on the day the slice is done. `task down` names the profile `drill` too.

```sh
#!/bin/sh
# file: db/recovery/point.sh
# Chooses the instant a drill restores to. "mark" writes the server's clock as
# the recovery target of the base backup in /backups. "archive" makes sure that
# everything committed until now has left the server.
set -eu

run_sql() {
  PGPASSWORD="$ATLAS_POSTGRES_PASSWORD" psql -X -h 127.0.0.1 -U "$ATLAS_POSTGRES_USER" -d "$ATLAS_POSTGRES_DB" -v ON_ERROR_STOP=1 -Atqc "$1"
}

archive() {
  wal_name="$(run_sql "SELECT pg_walfile_name(pg_switch_wal())")"
  deadline="$(( $(date +%s) + 30 ))"
  while [ ! -f "/wal-archive/$wal_name" ]; do
    [ "$(date +%s)" -lt "$deadline" ] || { echo 'the log segment was not archived in 30 s' >&2; exit 1; }
    sleep 1
  done
}

case "${1:-}" in
  mark)
    run_sql 'SELECT clock_timestamp()' > /backups/recovery-target.txt
    sleep 1   # the next commit is later than the target, whatever the clock's resolution
    ;;
  archive) archive ;;
  *) echo 'usage: point.sh mark|archive' >&2; exit 2 ;;
esac
```

**The driver**

```go
// file: cmd/drill/main.go

// Command drill breaks a running Atlas in one named way, checks what is left,
// and prints what it measured as a block for docs/engineering/PERFORMANCE.md.
// It works on the local stack only and on synthetic data only.
package main

import (
	"context"
	"errors"
	"fmt"
	"maps"
	"os"
	"os/signal"
	"slices"
	"strings"
	"time"

	"github.com/MichaelSeveen/atlas/cmd/internal/load"
)

var drills = map[string]func(context.Context, *rig) error{
	"api-killed":       apiKilled,
	"worker-killed":    workerKilled,
	"restore":          restorePoint,
	"redis":            redisDown,
	"idp":              providerDown,
	"postgres-restart": databaseRestart,
	"bad-migration":    badMigration,
	"pool":             poolExhausted,
	"slow-clients":     slowClients,
	"clock-skew":       clockSkew,
}

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt)
	err := run(ctx, os.Args[1:])
	stop()
	if err != nil {
		fmt.Fprintln(os.Stderr, "drill:", err)
		os.Exit(1)
	}
}

func run(ctx context.Context, args []string) error {
	names := strings.Join(slices.Sorted(maps.Keys(drills)), ", ")
	if len(args) != 1 || drills[args[0]] == nil {
		return errors.New("name one drill: " + names)
	}
	s, err := parse(os.LookupEnv)
	if err != nil {
		return err
	}
	r, err := newRig(ctx, s, os.Stdout)
	if err != nil {
		return err
	}
	defer r.close()
	fmt.Fprintf(os.Stdout, "### drill %s · %s\n\n- Command: `task drill:%s`\n- Commit: %s\n", args[0], r.began.Format(time.RFC3339), args[0], load.Revision())
	return drills[args[0]](ctx, r)
}
```

```go
// file: cmd/drill/config.go

package main

import (
	"errors"
	"fmt"
	"net/url"
	"strings"
)

// settings is where the local stack is. Every value comes from
// deploy/local/dev.env, which the Taskfile loads.
type settings struct {
	Env               string
	Compose           string // the Taskfile's compose command
	API               string
	WorkerDiagnostics string
	APIDiagnostics    string
	Simulator         string
	SimulatorToken    string
	URLs              map[string]string // the database settings, by name
	WorkerDB          string
	SealingKeys       string // the public halves of the payout module's account keys, for the restore drill
	OpeningKeys       string // their private halves: a secret, never printed
	Realm             string // the discovery address of the customers' realm
}

func parse(lookup func(string) (string, bool)) (settings, error) {
	var problems []error
	require := func(name string) string {
		v, ok := lookup(name)
		if !ok || v == "" {
			problems = append(problems, fmt.Errorf("%s is not set", name))
		}
		return v
	}
	s := settings{
		Env: require("ATLAS_ENV"), Compose: require("ATLAS_DRILL_COMPOSE"),
		API: require("ATLAS_HTTP_ADDR"), APIDiagnostics: require("ATLAS_API_DIAGNOSTICS_ADDR"),
		WorkerDiagnostics: require("ATLAS_WORKER_DIAGNOSTICS_ADDR"),
		Simulator:         strings.TrimPrefix(require("ATLAS_PROVIDER_URL"), "http://"),
		// The mark says where the value may be used and is no part of it (P4-5).
		SimulatorToken: strings.TrimPrefix(require("ATLAS_PROVIDER_SECRET"), "dev-only:"),
		SealingKeys:    require("ATLAS_PAYOUT_ACCOUNT_SEALING_KEYS"),
		OpeningKeys:    require("ATLAS_PAYOUT_ACCOUNT_OPENING_KEYS"),
		Realm:          require("ATLAS_OIDC_CUSTOMER_ISSUER") + "/.well-known/openid-configuration",
		URLs:           map[string]string{},
	}
	for _, name := range []string{"ATLAS_DATABASE_URL", "ATLAS_WORKER_DATABASE_URL", "ATLAS_REPORTING_DATABASE_URL", "ATLAS_MIGRATION_DATABASE_URL"} {
		s.URLs[name] = require(name)
	}
	s.WorkerDB = s.URLs["ATLAS_WORKER_DATABASE_URL"]
	if s.Env != "" && s.Env != "local" {
		problems = append(problems, errors.New("a drill runs only with ATLAS_ENV=local"))
	}
	return s, errors.Join(problems...)
}

// restoredPort is where compose publishes postgres-drill.
const restoredPort = "35432"

// onRestored returns a database setting with the restored server's port. The
// simulator's setting is never changed: it stands for another company's system,
// which nobody restores with ours.
func onRestored(raw string) (string, error) {
	u, err := url.Parse(raw)
	if err != nil {
		return "", errors.New("a database setting is not a URL") // its value may hold a password
	}
	u.Host = u.Hostname() + ":" + restoredPort
	return u.String(), nil
}
```

```go
// file: cmd/drill/rig.go

package main

import (
	"context"
	"encoding/json/v2"
	"errors"
	"fmt"
	"io"
	"net"
	"net/http"
	"os"
	"os/exec"
	"path/filepath"
	"strconv"
	"strings"
	"time"

	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/MichaelSeveen/atlas/cmd/internal/load"
	"github.com/MichaelSeveen/atlas/internal/platform/failpoint"
	"github.com/MichaelSeveen/atlas/internal/platform/pg"
)

const (
	peopleFile = "tmp/drill/people.json"
	crowd      = 64 // customers a drill signs in
	poll       = 200 * time.Millisecond
)

// rig starts, kills and questions the processes of one drill. It uses the
// programs task built in bin/ and the settings of deploy/local/dev.env.
type rig struct {
	settings settings
	out      io.Writer
	began    time.Time
	restored []string // settings that point a process at the restored server; nil until there is one
	running  map[string]*process
	client   *load.Client
	people   load.People
	db       *pgxpool.Pool // the database in use, as atlas_worker
	patience time.Duration // the longest anything in this drill may take to happen
}

type process struct {
	name string
	cmd  *exec.Cmd
	done chan struct{} // closed when the process has ended
}

func newRig(ctx context.Context, s settings, out io.Writer) (*rig, error) {
	for _, addr := range []string{s.API, s.APIDiagnostics, s.WorkerDiagnostics, s.Simulator} {
		if listening(ctx, addr) {
			return nil, fmt.Errorf("something already listens on %s: stop the API, the worker and the simulator first", addr)
		}
	}
	if err := os.MkdirAll("tmp/drill", 0o700); err != nil {
		return nil, err
	}
	r := &rig{settings: s, out: out, began: time.Now().UTC(), running: map[string]*process{}, client: load.NewClient("http://"+s.API, 256), patience: 90 * time.Second}
	if err := r.connect(ctx, s.WorkerDB); err != nil {
		return nil, err
	}
	if err := r.mint(ctx); err != nil {
		return nil, err
	}
	return r, nil
}

func (r *rig) connect(ctx context.Context, url string) error {
	if r.db != nil {
		r.db.Close()
	}
	db, err := pg.Open(ctx, pg.Config{URL: url, Application: "atlas-drill", MaxConns: 4})
	if err != nil {
		return fmt.Errorf("open the database: %w", err)
	}
	r.db = db
	return nil
}

// close kills whatever the drill started.
func (r *rig) close() {
	for name := range r.running {
		r.kill(name)
	}
	r.client.Close()
	r.db.Close()
}

// start runs bin/<name> with extra settings and returns when it answers.
func (r *rig) start(ctx context.Context, name string, extra ...string) error {
	log, err := os.OpenFile(filepath.Join("tmp", "drill", name+".log"), os.O_CREATE|os.O_APPEND|os.O_WRONLY, 0o600)
	if err != nil {
		return err
	}
	defer log.Close()                  // the child holds its own copy
	cmd := exec.Command("bin/" + name) //nolint:gosec,noctx // a program of this repository, ended by kill
	cmd.Stdout, cmd.Stderr = log, log
	cmd.Env = append(append(os.Environ(), "ATLAS_LEDGER_VERIFY_INTERVAL=24h"), append(r.restored, extra...)...)
	if err := cmd.Start(); err != nil {
		return fmt.Errorf("start %s: %w", name, err)
	}
	p := &process{name: name, cmd: cmd, done: make(chan struct{})}
	r.running[name] = p
	go func() {
		_ = cmd.Wait() // the exit code is read from ProcessState
		close(p.done)
	}()
	return r.until(ctx, name+" answers", func(ctx context.Context) (bool, error) {
		select {
		case <-p.done:
			return false, fmt.Errorf("%s ended while starting: read tmp/drill/%s.log", name, name)
		default:
		}
		return r.ready(ctx, name), nil
	})
}

// kill ends a process at once, as a lost machine would, and waits for it.
func (r *rig) kill(name string) {
	if p := r.running[name]; p != nil {
		_ = p.cmd.Process.Kill() // it may have ended already
		<-p.done
		delete(r.running, name)
	}
}

// died waits until name has ended by itself and checks that it was the armed
// failpoint that ended it.
func (r *rig) died(ctx context.Context, name string) error {
	p := r.running[name]
	select {
	case <-ctx.Done():
		return ctx.Err()
	case <-time.After(r.patience):
		return fmt.Errorf("the %s never reached its failpoint", name)
	case <-p.done:
	}
	delete(r.running, name)
	if code := p.cmd.ProcessState.ExitCode(); code != failpoint.ExitCode {
		return fmt.Errorf("the %s exited with %d, want %d", name, code, failpoint.ExitCode)
	}
	return nil
}

// compose runs the compose command the Taskfile uses.
func (r *rig) compose(ctx context.Context, args ...string) error {
	all := append(strings.Fields(r.settings.Compose), args...)
	cmd := exec.CommandContext(ctx, all[0], all[1:]...) //nolint:gosec // the Taskfile's own command
	if out, err := cmd.CombinedOutput(); err != nil {
		return fmt.Errorf("compose %s: %w\n%s", strings.Join(args, " "), err, out)
	}
	return nil
}

// dbctl runs bin/dbctl against the database in use.
func (r *rig) dbctl(ctx context.Context, args ...string) (string, error) {
	cmd := exec.CommandContext(ctx, "bin/dbctl", args...) //nolint:gosec // a program of this repository
	cmd.Env = append(os.Environ(), r.restored...)
	out, err := cmd.CombinedOutput()
	if err != nil {
		return string(out), fmt.Errorf("dbctl %s: %w\n%s", args[0], err, out)
	}
	return string(out), nil
}

// mint signs the synthetic customers and the finance operator in again, with
// the step-ups for a payout and for registering a settlement file. A step-up
// lasts five minutes.
func (r *rig) mint(ctx context.Context) error {
	if _, err := r.dbctl(ctx, "loadtest-sessions", "-customers", strconv.Itoa(crowd), "-out", peopleFile); err != nil {
		return err
	}
	people, err := load.ReadPeople(peopleFile)
	r.people = people
	return err
}

// until calls check until it is true, and fails after r.patience.
func (r *rig) until(ctx context.Context, what string, check func(context.Context) (bool, error)) error {
	ctx, cancel := context.WithTimeoutCause(ctx, r.patience, fmt.Errorf("waited %s and it is not so: %s", r.patience, what))
	defer cancel()
	for {
		ok, err := check(ctx)
		if ok || err != nil {
			return err
		}
		select {
		case <-ctx.Done():
			return context.Cause(ctx)
		case <-time.After(poll):
		}
	}
}

// ready reports whether the process called name takes work. The simulator has
// no route for this question, so an open port is its answer.
func (r *rig) ready(ctx context.Context, name string) bool {
	switch name {
	case "api":
		return answers(ctx, "http://"+r.settings.API+"/health/ready")
	case "worker":
		return answers(ctx, "http://"+r.settings.WorkerDiagnostics+"/debug/atlas")
	default:
		return listening(ctx, r.settings.Simulator)
	}
}

// listening reports whether something accepts connections on addr.
func listening(ctx context.Context, addr string) bool {
	conn, err := (&net.Dialer{Timeout: time.Second}).DialContext(ctx, "tcp", addr)
	if err != nil {
		return false
	}
	_ = conn.Close() // nothing was written
	return true
}

// answers reports whether url gives a 200.
func answers(ctx context.Context, url string) bool {
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, url, http.NoBody)
	if err != nil {
		return false
	}
	resp, err := http.DefaultClient.Do(req)
	if err != nil {
		return false
	}
	defer resp.Body.Close()
	return resp.StatusCode == http.StatusOK
}

// command is one request that moves money, with the key every repeat uses.
type command struct {
	session *load.Session
	path    string
	body    any
	key     string
	created int // the status of its first answer
}

func (c command) send(ctx context.Context) load.Answer {
	return c.session.Do(ctx, http.MethodPost, c.path, c.body, "Idempotency-Key", c.key)
}

type (
	money struct {
		Minor    string `json:"amount_minor"`
		Currency string `json:"currency"`
	}
	party struct {
		Type   string `json:"type"`
		Wallet string `json:"wallet_id,omitempty"`
		Token  string `json:"recipient_token,omitempty"`
	}
)

// create sends a request that must succeed and returns one member of the answer.
func create(ctx context.Context, s *load.Session, path string, body any, member string) (string, error) {
	a := s.Do(ctx, http.MethodPost, path, body, "Idempotency-Key", load.NewKey())
	var got map[string]any
	if a.Class() != load.Succeeded || json.Unmarshal(a.Body, &got) != nil {
		return "", fmt.Errorf("POST %s: %s", path, a)
	}
	v, ok := got[member].(string)
	if !ok {
		return "", fmt.Errorf("POST %s: the answer has no %s", path, member)
	}
	return v, nil
}

// transfer prepares a transfer of one minor unit from customer i to customer i+1.
func (r *rig) transfer(ctx context.Context, i int) (command, error) {
	from, to := r.people.Customers[i%crowd], r.people.Customers[(i+1)%crowd]
	s, err := r.client.SignIn(ctx, from.Cookie)
	if err != nil {
		return command{}, err
	}
	token, err := create(ctx, s, "/v1/recipient-resolutions", struct {
		Source string `json:"source_wallet_id"`
		To     party  `json:"destination"`
	}{from.Wallet, party{Type: "atlas_wallet", Wallet: to.Wallet}}, "recipient_token")
	if err != nil {
		return command{}, err
	}
	return command{s, "/v1/transfers", struct {
		Source    string `json:"source_wallet_id"`
		To        party  `json:"destination"`
		Amount    money  `json:"amount"`
		Reference string `json:"client_reference"`
	}{from.Wallet, party{Type: "atlas_wallet", Token: token}, money{"1", "NGN"}, "drill-" + strconv.Itoa(i)}, load.NewKey(), http.StatusCreated}, nil
}

// payout prepares a payout of minor from customer i, whose last two digits
// choose what the simulator does with it.
func (r *rig) payout(ctx context.Context, i int, minor string) (command, error) {
	who := r.people.Customers[i%crowd]
	s, err := r.client.SignIn(ctx, who.Cookie)
	if err != nil {
		return command{}, err
	}
	quote, err := create(ctx, s, "/v1/external-transfers/quotes", struct {
		Source      string `json:"source_wallet_id"`
		Beneficiary string `json:"beneficiary_id"`
		Amount      money  `json:"send_amount"`
	}{who.Wallet, who.Beneficiary, money{minor, "NGN"}}, "id")
	if err != nil {
		return command{}, err
	}
	return command{s, "/v1/external-transfers", struct {
		Source      string `json:"source_wallet_id"`
		Beneficiary string `json:"beneficiary_id"`
		Quote       string `json:"quote_id"`
		Reference   string `json:"client_reference"`
	}{who.Wallet, who.Beneficiary, quote, "drill-" + strconv.Itoa(i)}, load.NewKey(), http.StatusAccepted}, nil
}

// resource is what an answer says about the thing it created.
type resource struct {
	ID     string `json:"id"`
	Status string `json:"status"`
}

// accepted sends c and requires its success.
func (r *rig) accepted(ctx context.Context, c command) (resource, error) {
	a := c.send(ctx)
	var got resource
	if a.Status != c.created || json.Unmarshal(a.Body, &got) != nil {
		return resource{}, fmt.Errorf("POST %s: %s, want %d", c.path, a, c.created)
	}
	return got, nil
}

// ends waits until the payout id has a final status and returns it.
func (r *rig) ends(ctx context.Context, s *load.Session, id string) (string, error) {
	var got resource
	err := r.until(ctx, "payout "+id+" has ended", func(ctx context.Context) (bool, error) {
		a := s.Do(ctx, http.MethodGet, "/v1/external-transfers/"+id, nil)
		if a.Class() == load.Unavailable || a.Class() == load.Failed {
			return false, nil
		}
		if a.Class() != load.Succeeded || json.Unmarshal(a.Body, &got) != nil {
			return false, fmt.Errorf("read payout: %s", a)
		}
		return got.Status == "completed" || got.Status == "failed", nil
	})
	return got.Status, err
}

// provider asks the simulator what it did with the payout id: "accepted",
// "declined", "pending", or "" when it has never heard of it.
func (r *rig) provider(ctx context.Context, id string) (string, error) {
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, "http://"+r.settings.Simulator+"/payouts/"+id, http.NoBody)
	if err != nil {
		return "", err
	}
	req.Header.Set("Authorization", "Bearer "+r.settings.SimulatorToken)
	resp, err := http.DefaultClient.Do(req)
	if err != nil {
		return "", fmt.Errorf("ask the simulator: %w", err)
	}
	defer resp.Body.Close()
	switch resp.StatusCode {
	case http.StatusOK:
	case http.StatusNotFound:
		return "", nil
	default:
		return "", fmt.Errorf("the simulator answered %d", resp.StatusCode)
	}
	var got resource
	if err := json.UnmarshalRead(io.LimitReader(resp.Body, 1<<16), &got); err != nil {
		return "", errors.New("the simulator's answer is not JSON")
	}
	return got.Status, nil
}

func (r *rig) say(format string, args ...any) { fmt.Fprintf(r.out, "- "+format+"\n", args...) }
```

```go
// file: cmd/drill/traffic.go

package main

import (
	"context"
	"encoding/json/v2"
	"errors"
	"fmt"
	"sync"
	"time"

	"github.com/MichaelSeveen/atlas/cmd/internal/load"
	"github.com/MichaelSeveen/atlas/internal/transfer"
)

// traffic is what a stream of transfers met. Every client behaves as the
// contract asks: after a 503 or no answer it repeats the request with its key.
type traffic struct {
	mu       sync.Mutex
	first    map[load.Class]int64 // how the first attempts ended
	latency  load.Histogram       // of first attempts that succeeded
	accepted [][16]byte           // the transfers clients were told exist
	gaveUp   int                  // requests that never got an answer
}

// flow sends transfers at rate for d and runs during meanwhile. It returns when
// both are over and every request has been answered or given up.
func (r *rig) flow(ctx context.Context, rate int, d time.Duration, during func(context.Context) error) (*traffic, error) {
	templates := make([]command, crowd)
	for i := range templates {
		c, err := r.transfer(ctx, i)
		if err != nil {
			return nil, err
		}
		templates[i] = c
	}
	t := &traffic{first: map[load.Class]int64{}}
	var (
		wg        sync.WaitGroup
		duringErr error
	)
	wg.Go(func() { duringErr = during(ctx) })
	_, err := load.Plan{Rate: rate, Duration: d, MaxInFlight: 4096}.Run(ctx, func(ctx context.Context, a load.Arrival) {
		c := templates[a.Number%crowd]
		c.key = load.NewKey()
		t.send(ctx, c, a.Due, r.patience)
	})
	wg.Wait()
	return t, errors.Join(err, duringErr)
}

func (t *traffic) send(ctx context.Context, c command, due time.Time, patience time.Duration) {
	for attempt := 0; ; attempt++ {
		a := c.send(ctx)
		took := time.Since(due)
		class := a.Class()
		var made struct {
			ID transfer.ID `json:"id"`
		}
		ok := class == load.Succeeded && json.Unmarshal(a.Body, &made) == nil
		again := class == load.Unavailable || class == load.Failed
		late := took > patience || ctx.Err() != nil

		t.mu.Lock()
		if attempt == 0 {
			t.first[class]++
			if ok {
				t.latency.Record(took)
			}
		}
		if ok {
			t.accepted = append(t.accepted, made.ID.Bytes())
		} else if !again || late {
			t.gaveUp++
		}
		t.mu.Unlock()
		if !again || late {
			return
		}
		select {
		case <-ctx.Done():
		case <-time.After(time.Second): // the contract's Retry-After is the floor; a drill needs no more
		}
	}
}

// settled requires that every request was answered in the end and that every
// transfer a client was told about is in the database (REL-005).
func (r *rig) settled(ctx context.Context, t *traffic) error {
	var found int64
	err := r.db.QueryRow(ctx, `SELECT count(*) FROM atlas_transfer.transfers WHERE transfer_id = ANY($1)`, t.accepted).Scan(&found)
	if err != nil {
		return fmt.Errorf("find the accepted transfers: %w", err)
	}
	r.say("transfers: first attempts %v; %d accepted in the end, %d of them in the database, %d never answered; first attempts that succeeded p99 %s",
		t.first, len(t.accepted), found, t.gaveUp, t.latency.Quantile(99, 100).Round(time.Millisecond))
	if t.gaveUp > 0 || int64(len(t.accepted)) != found {
		return errors.New("an accepted transfer is missing, or a client never got an answer")
	}
	return nil
}
```

```go
// file: cmd/drill/crash.go

package main

import (
	"context"
	"encoding/json/v2"
	"errors"
	"fmt"
	"net/http"
	"time"

	"github.com/MichaelSeveen/atlas/cmd/internal/load"
	"github.com/MichaelSeveen/atlas/internal/platform/failpoint"
)

// The simulator chooses what it does by the last two digits of the amount
// (P4-5). These are the rows the drills use.
const (
	accepts        = "10000" // answers "accepted"
	acceptsSilent  = "10002" // accepts and never answers, so the outcome is unknown until asked
	never          = "10008" // accepts, and answers neither that nor any inquiry
	firstOfTheRest = 10      // customers below this number are used one by one
)

func (r *rig) startAll(ctx context.Context, names ...string) error {
	for _, name := range names {
		if err := r.start(ctx, name); err != nil {
			return err
		}
	}
	return nil
}

// apiKilled ends the API at each of its points while it creates a transfer and
// a payout. The client repeats the request with the same key, twice.
func apiKilled(ctx context.Context, r *rig) error {
	if err := r.startAll(ctx, "simulator", "worker", "api"); err != nil {
		return err
	}
	for i, point := range failpoint.API {
		for j, prepare := range []func() (command, error){
			func() (command, error) { return r.transfer(ctx, 2*i) },
			func() (command, error) { return r.payout(ctx, 2*i+1, accepts) },
		} {
			c, err := prepare()
			if err != nil {
				return err
			}
			r.kill("api")
			if err := r.start(ctx, "api", "ATLAS_FAILPOINT="+string(point)); err != nil {
				return err
			}
			if a := c.send(ctx); a.Err == nil {
				return fmt.Errorf("%s: the API answered %s and should have died", point, a)
			}
			if err := r.died(ctx, "api"); err != nil {
				return err
			}
			if err := r.start(ctx, "api"); err != nil {
				return err
			}
			first, second := c.send(ctx), c.send(ctx)
			var one, two resource
			if first.Status != c.created || second.Status != c.created ||
				json.Unmarshal(first.Body, &one) != nil || json.Unmarshal(second.Body, &two) != nil || one.ID != two.ID {
				return fmt.Errorf("%s: the repeats answered %s and %s", point, first, second)
			}
			// Only after the commit is there an answer to replay.
			replayed := first.Header.Get("Idempotency-Replayed") == "true"
			if want := point == failpoint.APICommitted; replayed != want {
				return fmt.Errorf("%s: the first repeat says replayed=%t, want %t", point, replayed, want)
			}
			if j == 1 {
				if status, err := r.ends(ctx, c.session, one.ID); err != nil || status != "completed" {
					return errors.Join(err, fmt.Errorf("%s: the payout is %q", point, status))
				}
			}
			r.say("API killed at `%s` on %s: the repeat made it once", point, c.path)
		}
	}
	return r.reconcile(ctx)
}

// workerKilled ends the worker at each of its points and starts it again.
func workerKilled(ctx context.Context, r *rig) error {
	r.patience = 3 * time.Minute // a lease of 30 s and then an inquiry that is due after a minute
	if err := r.startAll(ctx, "simulator", "api"); err != nil {
		return err
	}
	for i, point := range failpoint.Worker {
		// A message is delivered again when its lease of 30 s has run out, so
		// the points together take longer than a step-up lasts.
		if err := r.mint(ctx); err != nil {
			return err
		}
		trigger := r.triggerPayout
		switch point {
		case failpoint.ImportValidated, failpoint.ApplyLine, failpoint.ApplyDone:
			trigger = r.triggerImport
		case failpoint.StatementStored:
			trigger = r.triggerStatement
		}
		if err := r.start(ctx, "worker", "ATLAS_FAILPOINT="+string(point)); err != nil {
			return err
		}
		finished, err := trigger(ctx, i, point)
		if err != nil {
			return fmt.Errorf("%s: %w", point, err)
		}
		if err := r.died(ctx, "worker"); err != nil {
			return fmt.Errorf("%s: %w", point, err)
		}
		if err := r.start(ctx, "worker"); err != nil {
			return err
		}
		if err := finished(ctx); err != nil {
			return fmt.Errorf("%s: %w", point, err)
		}
		r.kill("worker")
	}
	if err := r.start(ctx, "worker"); err != nil {
		return err
	}
	// One payout nobody will ever say anything about.
	if err := r.mint(ctx); err != nil {
		return err
	}
	c, err := r.payout(ctx, firstOfTheRest-1, never)
	if err != nil {
		return err
	}
	made, err := r.accepted(ctx, c)
	if err != nil {
		return err
	}
	if err := r.stillOpen(ctx, made.ID); err != nil {
		return err
	}
	r.say("a payout the provider says nothing about: asked about, still open, its money still held")
	return r.reconcile(ctx)
}

// triggerPayout makes one payout that brings the worker to point and returns
// what must be true once a healthy worker has run.
func (r *rig) triggerPayout(ctx context.Context, i int, point failpoint.Point) (func(context.Context) error, error) {
	minor := accepts
	if point == failpoint.InquireClaimed || point == failpoint.InquireAnswered {
		minor = acceptsSilent
	}
	c, err := r.payout(ctx, firstOfTheRest+i, minor)
	if err != nil {
		return nil, err
	}
	made, err := r.accepted(ctx, c)
	if err != nil {
		return nil, err
	}
	return func(ctx context.Context) error {
		status, err := r.ends(ctx, c.session, made.ID)
		if err != nil {
			return err
		}
		said, err := r.provider(ctx, made.ID)
		if err != nil {
			return err
		}
		if said != "accepted" || status != "completed" {
			return fmt.Errorf("the provider says %q and Atlas says %q", said, status)
		}
		var sent int64
		raw, err := resourceID("POST /v1/external-transfers", []byte(`{"id":"`+made.ID+`"}`))
		if err != nil {
			return err
		}
		if err := r.db.QueryRow(ctx, `
			SELECT count(*) FROM atlas_payout.attempts WHERE payout_id = $1 AND kind = 'submit'`, raw).Scan(&sent); err != nil {
			return fmt.Errorf("count submissions: %w", err)
		}
		r.say("worker killed at `%s`: %d submissions under one key, accepted once, completed once", point, sent)
		return nil
	}, nil
}

// stillOpen requires the payout to be unfinished after a healthy worker has
// asked the provider about it at least once more.
func (r *rig) stillOpen(ctx context.Context, id string) error {
	return r.until(ctx, "payout "+id+" was asked about and is still open", func(ctx context.Context) (bool, error) {
		raw, err := resourceID("POST /v1/external-transfers", []byte(`{"id":"`+id+`"}`))
		if err != nil {
			return false, err
		}
		var open, held bool
		var inquiries int64
		err = r.db.QueryRow(ctx, `
			SELECT p.status IN ('submitted', 'outcome_unknown'), h.status = 'active' AND h.committed_at IS NOT NULL,
			       (SELECT count(*) FROM atlas_payout.attempts a
			        WHERE a.payout_id = p.payout_id AND a.kind = 'inquire' AND a.finished_at IS NOT NULL)
			FROM atlas_payout.payouts p
			JOIN atlas_ledger.holds h ON h.hold_id = p.hold_id
			WHERE p.payout_id = $1`, raw).Scan(&open, &held, &inquiries)
		if err != nil {
			return false, err
		}
		if !open || !held {
			return false, errors.New("the payout ended, or its hold did, and nothing proves an outcome")
		}
		return inquiries > 0, nil
	})
}

// triggerImport registers a settlement file of 100 deposit lines.
func (r *rig) triggerImport(ctx context.Context, _ int, point failpoint.Point) (func(context.Context) error, error) {
	raw, err := r.dbctl(ctx, "loadtest-file", "-lines", "100", "-json")
	if err != nil {
		return nil, err
	}
	var file settlementFile
	if err := json.Unmarshal([]byte(raw), &file); err != nil {
		return nil, errors.New("dbctl loadtest-file printed something else than its file")
	}
	if _, _, err := r.register(ctx, file); err != nil {
		return nil, err
	}
	return func(ctx context.Context) error {
		if err := r.applied(ctx, file.Object); err != nil {
			return err
		}
		var journals, lines int64
		err := r.db.QueryRow(ctx, `
			SELECT count(j.journal_id), count(*)
			FROM atlas_settlement.files f
			JOIN atlas_settlement.lines l ON l.file_id = f.file_id
			LEFT JOIN atlas_ledger.journals j
			       ON j.reference_id = l.line_id AND j.journal_type IN ('deposit', 'suspense_deposit')
			WHERE f.object_id = $1`, file.Object).Scan(&journals, &lines)
		if err != nil {
			return err
		}
		if journals != 100 || lines != 100 {
			return fmt.Errorf("%d journals for %d lines, want 100 and 100", journals, lines)
		}
		r.say("worker killed at `%s`: 100 lines, 100 journals, one settlement journal", point)
		return nil
	}, nil
}

// triggerStatement asks for a statement of customer 0's wallet.
func (r *rig) triggerStatement(ctx context.Context, _ int, point failpoint.Point) (func(context.Context) error, error) {
	who := r.people.Customers[0]
	s, err := r.client.SignIn(ctx, who.Cookie)
	if err != nil {
		return nil, err
	}
	id, err := create(ctx, s, "/v1/statements", struct {
		Wallet  string   `json:"wallet_id"`
		Start   string   `json:"period_start"`
		End     string   `json:"period_end"`
		Zone    string   `json:"timezone"`
		Formats []string `json:"formats"`
	}{who.Wallet, r.began.AddDate(0, 0, -30).Format("2006-01-02"), r.began.Format("2006-01-02"), "UTC", []string{"csv", "json", "pdf"}}, "id")
	if err != nil {
		return nil, err
	}
	return func(ctx context.Context) error {
		err := r.until(ctx, "the statement is ready", func(ctx context.Context) (bool, error) {
			a := s.Do(ctx, http.MethodGet, "/v1/statements/"+id, nil)
			var got resource
			if a.Class() != load.Succeeded || json.Unmarshal(a.Body, &got) != nil {
				return false, fmt.Errorf("read the statement: %s", a)
			}
			if got.Status == "failed" {
				return false, errors.New("the statement failed")
			}
			return got.Status == "ready", nil
		})
		if err == nil {
			r.say("worker killed at `%s`: the statement was rendered again and is ready", point)
		}
		return err
	}, nil
}
```

```go
// file: cmd/drill/outage.go

package main

import (
	"bufio"
	"context"
	"errors"
	"fmt"
	"io"
	"net"
	"net/http"
	"sync"
	"time"

	"github.com/MichaelSeveen/atlas/cmd/internal/load"
)

const (
	flowRate = 20 // transfers a second while something is broken
	flowTime = time.Minute
)

// pause waits for d or until ctx ends.
func pause(ctx context.Context, d time.Duration) error {
	select {
	case <-ctx.Done():
		return ctx.Err()
	case <-time.After(d):
		return nil
	}
}

// redisDown stops Redis under load. Nobody's money depends on it, and the
// limiter in front of sign-in goes on refusing from the process's own memory.
func redisDown(ctx context.Context, r *rig) error {
	if err := r.startAll(ctx, "simulator", "worker", "api"); err != nil {
		return err
	}
	t, err := r.flow(ctx, flowRate, flowTime, func(ctx context.Context) error {
		if err := pause(ctx, 10*time.Second); err != nil {
			return err
		}
		if err := r.compose(ctx, "stop", "redis"); err != nil {
			return err
		}
		admitted, limited, err := r.knock(ctx, 300)
		r.say("Redis stopped: of 300 sign-in requests %d were admitted and %d answered 429", admitted, limited)
		if err == nil && (admitted == 0 || limited == 0) {
			err = errors.New("without Redis the limiter admits a few requests and then refuses; it did not")
		}
		return errors.Join(err, r.compose(ctx, "up", "--detach", "--wait", "redis"))
	})
	if err != nil {
		return err
	}
	if n := t.first[load.Succeeded]; n != int64(flowRate)*int64(flowTime/time.Second) {
		return fmt.Errorf("only %d first attempts succeeded: a transfer noticed that Redis was gone", n)
	}
	return errors.Join(r.settled(ctx, t), r.reconcile(ctx))
}

// knock sends n anonymous sign-in requests and counts how many the limiter let
// through. What the route says to those does not matter here.
func (r *rig) knock(ctx context.Context, n int) (admitted, limited int, err error) {
	client := &http.Client{
		Timeout:       10 * time.Second,
		CheckRedirect: func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse },
	}
	for range n {
		req, err := http.NewRequestWithContext(ctx, http.MethodGet, "http://"+r.settings.API+"/v1/auth/login", http.NoBody)
		if err != nil {
			return admitted, limited, err
		}
		resp, err := client.Do(req)
		if err != nil {
			return admitted, limited, fmt.Errorf("sign-in request: %w", err)
		}
		_ = resp.Body.Close() // only the status is read
		switch {
		case resp.StatusCode == http.StatusTooManyRequests:
			limited++
		case resp.StatusCode >= http.StatusInternalServerError:
			return admitted, limited, fmt.Errorf("the sign-in route answered %d", resp.StatusCode)
		default:
			admitted++
		}
	}
	return admitted, limited, nil
}

// providerDown stops the identity provider. Sessions that exist go on; what
// needs a new proof of who is there is refused.
func providerDown(ctx context.Context, r *rig) error {
	if err := r.startAll(ctx, "simulator", "worker", "api"); err != nil {
		return err
	}
	if _, err := r.dbctl(ctx, "loadtest-sessions", "-customers", "1", "-step-up=false", "-out", "tmp/drill/stale.json"); err != nil {
		return err
	}
	stale, err := load.ReadPeople("tmp/drill/stale.json")
	if err != nil {
		return err
	}
	if err := r.compose(ctx, "--profile", "idp", "stop", "keycloak"); err != nil {
		return err
	}
	t, err := r.flow(ctx, flowRate, 20*time.Second, func(context.Context) error { return nil })
	if err != nil {
		return err
	}
	if err := r.settled(ctx, t); err != nil {
		return err
	}
	// loadtest-sessions gave customer 0 a second session, without a step-up.
	r.people.Customers[0] = stale.Customers[0]
	c, err := r.payout(ctx, 0, accepts)
	if err != nil {
		return err
	}
	if a := c.send(ctx); a.Status != http.StatusForbidden || a.Code != "STEP_UP_REQUIRED" {
		return fmt.Errorf("a payout without a step-up answered %s, want 403 STEP_UP_REQUIRED", a)
	}
	r.say("identity provider stopped: signed-in customers read and transfer; a payout without a fresh step-up is refused")

	r.kill("api")
	began := time.Now()
	if err := r.start(ctx, "api"); err == nil {
		return errors.New("an API started without its identity provider, and it must not")
	}
	r.kill("api")
	r.say("an API started meanwhile gave up after %s", time.Since(began).Round(time.Second))
	if err := r.compose(ctx, "--profile", "idp", "start", "keycloak"); err != nil {
		return err
	}
	err = r.until(ctx, "the identity provider answers", func(ctx context.Context) (bool, error) { return answers(ctx, r.settings.Realm), nil })
	if err != nil {
		return err
	}
	if err := r.start(ctx, "api"); err != nil {
		return err
	}
	return r.reconcile(ctx)
}

// databaseRestart restarts PostgreSQL under load.
func databaseRestart(ctx context.Context, r *rig) error {
	if err := r.startAll(ctx, "simulator", "worker", "api"); err != nil {
		return err
	}
	t, err := r.flow(ctx, flowRate, flowTime, func(ctx context.Context) error {
		if err := pause(ctx, 15*time.Second); err != nil {
			return err
		}
		began := time.Now()
		if err := r.compose(ctx, "kill", "postgres"); err != nil { // no checkpoint: it recovers from its log
			return err
		}
		if err := r.compose(ctx, "up", "--detach", "--wait", "postgres"); err != nil {
			return err
		}
		r.say("PostgreSQL killed and healthy again after %s", time.Since(began).Round(time.Second))
		return nil
	})
	if err != nil {
		return err
	}
	if t.first[load.Failed] > 0 {
		r.say("%d first attempts got something other than a 503; the API promises a 503 while the database is away", t.first[load.Failed])
		return errors.New("an outage of the database reached a client as something else than 503")
	}
	return errors.Join(r.settled(ctx, t), r.reconcile(ctx))
}

// poolExhausted sends reads from 64 clients that never pause, and transfers
// beside them, to see whether reads can keep money from moving.
func poolExhausted(ctx context.Context, r *rig) error {
	if err := r.startAll(ctx, "simulator", "worker", "api"); err != nil {
		return err
	}
	alone, err := r.flow(ctx, flowRate, flowTime, func(context.Context) error { return nil })
	if err != nil {
		return err
	}
	if err := r.settled(ctx, alone); err != nil {
		return err
	}
	readCtx, stop := context.WithCancel(ctx)
	defer stop()
	var readers sync.WaitGroup
	for _, who := range r.people.Customers {
		s, err := r.client.SignIn(ctx, who.Cookie)
		if err != nil {
			return err
		}
		readers.Go(func() {
			for readCtx.Err() == nil {
				s.Do(readCtx, http.MethodGet, "/v1/wallets/"+who.Wallet+"/transactions?page_size=100", nil)
				s.Do(readCtx, http.MethodGet, "/v1/transfers?page_size=100", nil)
			}
		})
	}
	beside, err := r.flow(ctx, flowRate, flowTime, func(context.Context) error { return nil })
	stop()
	readers.Wait()
	if err != nil {
		return err
	}
	if err := r.settled(ctx, beside); err != nil {
		return err
	}
	p1, p2 := alone.latency.Quantile(99, 100), beside.latency.Quantile(99, 100)
	verdict := "keep one pool"
	if beside.first[load.Unavailable] > 0 || p2 >= 2*p1 {
		verdict = "give reads a pool of their own (P7-4)"
	}
	r.say("transfers' p99 alone %s, beside the reads %s; first attempts answered 503: %d. By the rule: %s",
		p1.Round(time.Millisecond), p2.Round(time.Millisecond), beside.first[load.Unavailable], verdict)
	return r.reconcile(ctx)
}

// slowClients holds 500 connections that send almost nothing and checks that
// the API closes them by its own limits and serves everybody else meanwhile.
func slowClients(ctx context.Context, r *rig) error {
	if err := r.startAll(ctx, "simulator", "worker", "api"); err != nil {
		return err
	}
	const header = "POST /v1/transfers HTTP/1.1\r\nHost: atlas\r\n"
	kinds := []struct {
		name, opening string
		limit         time.Duration // the server's own limit, http.go
	}{
		{"unfinished headers", header, 5 * time.Second},
		{"unfinished body", header + "Content-Type: application/json\r\nContent-Length: 1000\r\n\r\n{", 10 * time.Second},
	}
	t, err := r.flow(ctx, flowRate, 30*time.Second, func(ctx context.Context) error {
		var (
			wg   sync.WaitGroup
			mu   sync.Mutex
			errs []error
		)
		for i := range 500 {
			k := kinds[i%len(kinds)]
			wg.Go(func() {
				if err := held(ctx, r.settings.API, k.opening, k.limit+3*time.Second); err != nil {
					mu.Lock()
					errs = append(errs, fmt.Errorf("%s: %w", k.name, err))
					mu.Unlock()
				}
			})
		}
		wg.Wait()
		return errors.Join(errs...)
	})
	if err != nil {
		return err
	}
	r.say("500 slow connections: 250 closed within 8 s of unfinished headers, 250 within 13 s of an unfinished body")
	if n := t.first[load.Unavailable] + t.first[load.Failed]; n > 0 {
		return fmt.Errorf("%d transfers failed while slow clients were connected", n)
	}
	return errors.Join(r.settled(ctx, t), r.reconcile(ctx))
}

// held opens a connection, sends opening and then one byte a second, and
// returns nil if the server ends the exchange within limit.
func held(ctx context.Context, addr, opening string, limit time.Duration) error {
	conn, err := (&net.Dialer{Timeout: 5 * time.Second}).DialContext(ctx, "tcp", addr)
	if err != nil {
		return err
	}
	defer conn.Close()
	if _, err := io.WriteString(conn, opening); err != nil {
		return err
	}
	if err := conn.SetReadDeadline(time.Now().Add(limit)); err != nil {
		return err
	}
	stop := make(chan struct{})
	defer close(stop)
	go func() {
		tick := time.NewTicker(time.Second)
		defer tick.Stop()
		for {
			select {
			case <-stop:
				return
			case <-tick.C:
				if _, err := io.WriteString(conn, "x"); err != nil {
					return // the server has closed it, which the reader sees too
				}
			}
		}
	}()
	// An answer (400, 408 or a refusal) or a closed connection both end it.
	_, err = bufio.NewReader(conn).ReadByte()
	var timeout net.Error
	if errors.As(err, &timeout) && timeout.Timeout() {
		return fmt.Errorf("still open after %s", limit)
	}
	return nil
}

// clockSkew runs the worker 90 seconds ahead of the API and then 90 behind.
func clockSkew(ctx context.Context, r *rig) error {
	r.patience = 5 * time.Minute // a message is due when the worker's own clock says so
	if err := r.startAll(ctx, "simulator", "api"); err != nil {
		return err
	}
	for i, offset := range []string{"90s", "-90s"} {
		if err := r.mint(ctx); err != nil { // the wait below may outlast a step-up
			return err
		}
		if err := r.start(ctx, "worker", "ATLAS_CLOCK_OFFSET="+offset); err != nil {
			return err
		}
		for j, minor := range []string{accepts, acceptsSilent} {
			c, err := r.payout(ctx, 2*i+j, minor)
			if err != nil {
				return err
			}
			made, err := r.accepted(ctx, c)
			if err != nil {
				return err
			}
			began := time.Now()
			if status, err := r.ends(ctx, c.session, made.ID); err != nil || status != "completed" {
				return errors.Join(err, fmt.Errorf("worker at %s: the payout is %q", offset, status))
			}
			r.say("worker's clock at %s: payout of %s completed after %s", offset, minor, time.Since(began).Round(time.Second))
		}
		r.kill("worker")
	}
	if err := r.start(ctx, "worker"); err != nil {
		return err
	}
	return r.reconcile(ctx)
}
```

```go
// file: cmd/drill/restore.go

package main

import (
	"context"
	"crypto/ecdh"
	"crypto/rand"
	"encoding/base64"
	"errors"
	"fmt"
	"net/http"
	"os"
	"path/filepath"
	"time"

	"github.com/jackc/pgx/v5"

	"github.com/MichaelSeveen/atlas/cmd/internal/load"
	"github.com/MichaelSeveen/atlas/db"
	"github.com/MichaelSeveen/atlas/internal/platform/failpoint"
	"github.com/MichaelSeveen/atlas/internal/platform/pg"
)

// restorePoint restores to an instant at which one payout had been accepted by
// the provider and Atlas did not know it yet, and another was reserved and was
// sent only afterwards.
func restorePoint(ctx context.Context, r *rig) error {
	r.patience = 3 * time.Minute // the restored payout is asked about a minute after it was sent, and again later
	if err := r.startAll(ctx, "simulator", "worker", "api"); err != nil {
		return err
	}
	if err := r.inPostgres(ctx, "backup.sh"); err != nil {
		return err
	}

	// Before the instant: one payout completes, one is accepted and not known,
	// one is reserved and not sent.
	if _, err := r.pays(ctx, 0); err != nil {
		return err
	}
	open, err := r.payout(ctx, 1, accepts)
	if err != nil {
		return err
	}
	r.kill("worker")
	if err := r.start(ctx, "worker", "ATLAS_FAILPOINT="+string(failpoint.SubmitAnswered)); err != nil {
		return err
	}
	unknown, err := r.accepted(ctx, open)
	if err != nil {
		return err
	}
	if err := r.died(ctx, "worker"); err != nil {
		return err
	}
	waiting, err := r.payout(ctx, 5, accepts)
	if err != nil {
		return err
	}
	reserved, err := r.accepted(ctx, waiting) // no worker runs, so nobody sends it
	if err != nil {
		return err
	}
	instant := time.Now() // a little early, which is the safe side (PAYOUTS.md)
	if err := r.inPostgres(ctx, "point.sh", "mark"); err != nil {
		return err
	}

	// After it: both payouts complete, and a payout and a transfer are made that
	// will be lost.
	if err := r.start(ctx, "worker"); err != nil {
		return err
	}
	if status, err := r.ends(ctx, open.session, unknown.ID); err != nil || status != "completed" {
		return errors.Join(err, fmt.Errorf("the second payout is %q", status))
	}
	if status, err := r.ends(ctx, waiting.session, reserved.ID); err != nil || status != "completed" {
		return errors.Join(err, fmt.Errorf("the third payout is %q", status))
	}
	forgotten, err := r.pays(ctx, 6)
	if err != nil {
		return err
	}
	lost, err := r.transfer(ctx, 2)
	if err != nil {
		return err
	}
	before, err := r.accepted(ctx, lost)
	if err != nil {
		return err
	}
	// What a loss at this moment would cost. It is read before the drill
	// archives the rest, which it does only so that the instant it restores to
	// is in the archive.
	var exposed int64
	if err := r.db.QueryRow(ctx, `
		SELECT coalesce(extract(epoch FROM clock_timestamp() - last_archived_time), -1)::bigint FROM pg_stat_archiver`).Scan(&exposed); err != nil {
		return fmt.Errorf("read the archiver: %w", err)
	}
	if exposed < 0 {
		return errors.New("the server has archived nothing: there is no log to restore from")
	}
	r.say("RPO: %d s since the last log segment was archived; the server closes one at least every 60 s", exposed)
	if err := r.inPostgres(ctx, "point.sh", "archive"); err != nil {
		return err
	}

	// The server is lost.
	r.kill("worker")
	r.kill("api")
	began := time.Now()
	if err := r.restore(ctx); err != nil {
		return err
	}
	r.say("RTO: database restored and out of recovery after %s", time.Since(began).Round(time.Second))
	if _, err := r.dbctl(ctx, "verify"); err != nil {
		return err
	}
	r.say("RTO: ledger verified after %s", time.Since(began).Round(time.Second))

	// The account keys were rotated since the backup (P4-2, PAYOUT_KEYS.md).
	// The API seals under the new pair's public half; the worker still lists
	// the old private half, so it opens what the restored rows hold.
	fresh, err := ecdh.X25519().GenerateKey(rand.Reader)
	if err != nil {
		return fmt.Errorf("make a key pair: %w", err)
	}
	r.restored = append(r.restored,
		"ATLAS_PAYOUT_ACCOUNT_OPENING_KEYS=2:"+base64.RawURLEncoding.EncodeToString(fresh.Bytes())+","+r.settings.OpeningKeys,
		"ATLAS_PAYOUT_ACCOUNT_SEALING_KEYS=2:"+base64.RawURLEncoding.EncodeToString(fresh.PublicKey().Bytes())+","+r.settings.SealingKeys)
	// Before the worker of a restored system starts (ADV-DR-004).
	if _, err := r.dbctl(ctx, "check-payout-keys"); err != nil {
		return err
	}
	r.say("every key version the restored rows name can be opened, and the newest pair belongs together")
	// The restored rows call the third payout reserved, and it was paid. From
	// here on nothing may give its money back before the provider was asked
	// (P4-6, PAYOUTS.md). The command also stops the creation of payouts.
	if _, err := r.dbctl(ctx, "recheck-payouts", "-restored-to", instant.UTC().Format(time.RFC3339)); err != nil {
		return err
	}
	if err := r.rechecked(ctx, reserved.ID); err != nil {
		return err
	}
	if err := r.mint(ctx); err != nil {
		return err
	}
	if err := r.startAll(ctx, "worker", "api"); err != nil {
		return err
	}
	again, err := r.transfer(ctx, 3)
	if err != nil {
		return err
	}
	if _, err := r.accepted(ctx, again); err != nil {
		return err
	}
	r.say("RTO: writes reopened after %s, payouts excepted", time.Since(began).Round(time.Second))

	payer, err := r.client.SignIn(ctx, r.people.Customers[5].Cookie)
	if err != nil {
		return err
	}
	// Version 1 was reserved; the recheck made it 2.
	a := payer.Do(ctx, http.MethodPost, "/v1/external-transfers/"+reserved.ID+"/cancellations", nil,
		"If-Match", `"2"`, "Idempotency-Key", load.NewKey())
	if a.Status != http.StatusConflict {
		return fmt.Errorf("cancelling a payout that was paid after the instant: %s, want 409", a)
	}
	if status, err := r.ends(ctx, payer, reserved.ID); err != nil || status != "completed" {
		return errors.Join(err, fmt.Errorf("the payout that was sent after the instant is %q", status))
	}
	if err := r.askedNotSent(ctx, reserved.ID); err != nil {
		return err
	}
	r.say("a payout reserved at the instant and paid after it could not be cancelled; the provider was asked, and it completed without being sent again")

	owner, err := r.client.SignIn(ctx, r.people.Customers[1].Cookie)
	if err != nil {
		return err
	}
	if status, err := r.ends(ctx, owner, unknown.ID); err != nil || status != "completed" {
		return errors.Join(err, fmt.Errorf("the payout the restore made unknown again is %q", status))
	}
	if said, err := r.provider(ctx, unknown.ID); err != nil || said != "accepted" {
		return errors.Join(err, fmt.Errorf("the provider says %q", said))
	}
	r.say("the payout the provider had accepted was asked about again and completed once")

	// The client whose transfer was lost repeats it with its key.
	lost.session, err = r.client.SignIn(ctx, r.people.Customers[2].Cookie)
	if err != nil {
		return err
	}
	after, err := r.accepted(ctx, lost)
	if err != nil {
		return err
	}
	if after.ID == before.ID {
		return errors.New("the restored database holds a transfer made after the instant it was restored to")
	}
	r.say("a transfer made after the instant was lost; its client repeated it with the same key and it was made once")

	// No payout is made until the provider's file has been looked at. The one
	// that reopen makes goes to an account sealed under the older key.
	if err := r.reopen(ctx, forgotten); err != nil {
		return err
	}
	r.say("RTO: payouts reopened after %s", time.Since(began).Round(time.Second))
	r.say("a payout to an account number sealed under the older key version completed")
	return r.reconcile(ctx)
}

// rechecked requires what dbctl recheck-payouts makes of a reserved payout: it
// counts as sent, and only the worker can end its hold.
func (r *rig) rechecked(ctx context.Context, id string) error {
	raw, err := resourceID("POST /v1/external-transfers", []byte(`{"id":"`+id+`"}`))
	if err != nil {
		return err
	}
	var sent bool
	err = r.db.QueryRow(ctx, `
		SELECT p.status = 'submitted' AND p.version = 2 AND h.status = 'active' AND h.committed_at IS NOT NULL
		FROM atlas_payout.payouts p
		JOIN atlas_ledger.holds h ON h.hold_id = p.hold_id
		WHERE p.payout_id = $1`, raw).Scan(&sent)
	if err != nil {
		return fmt.Errorf("read the rechecked payout: %w", err)
	}
	if !sent {
		return errors.New("a payout reserved at the instant is not submitted with a committed hold after the recheck")
	}
	return nil
}

// askedNotSent requires that the restored system asked the provider about the
// payout and never sent it: the one submission is the row the recheck wrote for
// the request the backup does not know of.
func (r *rig) askedNotSent(ctx context.Context, id string) error {
	raw, err := resourceID("POST /v1/external-transfers", []byte(`{"id":"`+id+`"}`))
	if err != nil {
		return err
	}
	var submissions, inquiries int64
	err = r.db.QueryRow(ctx, `
		SELECT count(*) FILTER (WHERE kind = 'submit'), count(*) FILTER (WHERE kind = 'inquire')
		FROM atlas_payout.attempts
		WHERE payout_id = $1`, raw).Scan(&submissions, &inquiries)
	if err != nil {
		return fmt.Errorf("count attempts: %w", err)
	}
	if submissions != 1 || inquiries == 0 {
		return fmt.Errorf("the payout has %d submissions and %d inquiries, want 1 and at least 1", submissions, inquiries)
	}
	return nil
}

// badMigration applies two migrations to a restored copy, of which the first
// destroys a column and the second fails, and recovers by restoring again.
func badMigration(ctx context.Context, r *rig) error {
	if err := r.startAll(ctx, "simulator", "worker", "api"); err != nil {
		return err
	}
	if err := r.inPostgres(ctx, "backup.sh"); err != nil {
		return err
	}
	instant := time.Now()
	if err := r.inPostgres(ctx, "point.sh", "mark"); err != nil {
		return err
	}
	forgotten, err := r.pays(ctx, 0) // the restores below lose it
	if err != nil {
		return err
	}
	if err := r.inPostgres(ctx, "point.sh", "archive"); err != nil {
		return err
	}
	r.kill("worker")
	r.kill("api")
	if err := r.restore(ctx); err != nil {
		return err
	}
	dir := filepath.Join("tmp", "drill", "migrations")
	if err := os.RemoveAll(dir); err != nil {
		return err
	}
	if err := os.CopyFS(dir, db.Migrations()); err != nil {
		return fmt.Errorf("copy the migrations: %w", err)
	}
	bad := map[string]string{
		"9998_drill_destroys.sql": "ALTER TABLE atlas_transfer.transfers DROP COLUMN client_reference;\n",
		"9999_drill_fails.sql":    "SELECT 1 / 0;\n",
	}
	for name, body := range bad {
		if err := os.WriteFile(filepath.Join(dir, name), []byte(body), 0o600); err != nil {
			return err
		}
	}
	if err := r.migrate(ctx, dir); err == nil {
		return errors.New("the failing migration succeeded")
	}
	has, err := r.hasReference(ctx)
	if err != nil {
		return err
	}
	if has {
		return errors.New("the first migration left no trace: this drill shows nothing")
	}
	r.say("the second of two migrations failed; the first is committed and its column is gone: no file can be applied to undo that")

	began := time.Now()
	if err := r.restore(ctx); err != nil {
		return err
	}
	has, err = r.hasReference(ctx)
	if err != nil {
		return err
	}
	if !has {
		return errors.New("the column is still missing after the restore")
	}
	r.say("restored again in %s, with the column", time.Since(began).Round(time.Second))
	// The two commands that come before the processes of any restored database.
	if _, err := r.dbctl(ctx, "check-payout-keys"); err != nil {
		return err
	}
	if _, err := r.dbctl(ctx, "recheck-payouts", "-restored-to", instant.UTC().Format(time.RFC3339)); err != nil {
		return err
	}
	if err := r.startAll(ctx, "worker", "api"); err != nil {
		return err
	}
	if err := r.reopen(ctx, forgotten); err != nil {
		return err
	}
	return r.reconcile(ctx)
}

// migrate applies the files in dir to the restored server.
func (r *rig) migrate(ctx context.Context, dir string) error {
	url, err := onRestored(r.settings.URLs["ATLAS_MIGRATION_DATABASE_URL"])
	if err != nil {
		return err
	}
	conn, err := pgx.Connect(ctx, url)
	if err != nil {
		return fmt.Errorf("connect to the restored server: %w", err)
	}
	defer conn.Close(ctx)
	return pg.Migrate(ctx, conn, os.DirFS(dir))
}

func (r *rig) hasReference(ctx context.Context) (bool, error) {
	var has bool
	err := r.db.QueryRow(ctx, `
		SELECT EXISTS (SELECT FROM pg_attribute
		               WHERE attrelid = 'atlas_transfer.transfers'::regclass AND attname = 'client_reference' AND NOT attisdropped)`).Scan(&has)
	return has, err
}

// inPostgres runs one of the scripts of db/recovery in the server's container.
func (r *rig) inPostgres(ctx context.Context, script string, args ...string) error {
	return r.compose(ctx, append([]string{"exec", "-T", "postgres", "sh", "/database/recovery/" + script}, args...)...)
}

// restore builds postgres-drill from the backup and the archive, waits until it
// has left recovery, and makes it the database this drill uses from here on.
func (r *rig) restore(ctx context.Context) error {
	if r.restored != nil {
		r.db.Close() // the server these connections go to is about to be replaced
	}
	if err := r.compose(ctx, "--profile", "drill", "up", "--detach", "--force-recreate", "--wait", "postgres-drill"); err != nil {
		return err
	}
	r.restored = nil
	for name, raw := range r.settings.URLs {
		url, err := onRestored(raw)
		if err != nil {
			return fmt.Errorf("%s: %w", name, err)
		}
		r.restored = append(r.restored, name+"="+url)
	}
	worker, err := onRestored(r.settings.WorkerDB)
	if err != nil {
		return err
	}
	if err := r.connect(ctx, worker); err != nil {
		return err
	}
	return r.until(ctx, "the restored server has left recovery", func(ctx context.Context) (bool, error) {
		var recovering bool
		if err := r.db.QueryRow(ctx, `SELECT pg_is_in_recovery()`).Scan(&recovering); err != nil {
			return false, nil //nolint:nilerr // it may not accept connections yet; until gives up in time
		}
		return !recovering, nil
	})
}
```

```go
// file: cmd/drill/settlement.go

package main

import (
	"bytes"
	"context"
	"encoding/json/v2"
	"errors"
	"fmt"
	"io"
	"net/http"
	"slices"
	"strconv"
	"time"

	"github.com/MichaelSeveen/atlas/cmd/internal/load"
	"github.com/MichaelSeveen/atlas/internal/platform/objects"
)

// The purposes stated here: of what the finance operator does with files and
// runs, and of the approval that lets payouts go on.
var (
	reviewing     = []string{"X-Atlas-Purpose", "settlement_review"}
	investigating = []string{"X-Atlas-Purpose", "operations_investigation"}
)

// settlementFile is a file in the object store, as whoever wrote it names it.
type settlementFile struct {
	Object objects.ID `json:"object_id"`
	SHA256 string     `json:"content_sha256"`
}

// register hands a settlement file to Atlas as the finance operator and returns
// the session it used and the file's identifier.
func (r *rig) register(ctx context.Context, f settlementFile) (*load.Session, string, error) {
	s, err := r.client.SignIn(ctx, r.people.Finance)
	if err != nil {
		return nil, "", err
	}
	a := s.Do(ctx, http.MethodPost, "/v1/settlement-files", struct {
		Provider string     `json:"provider"`
		Object   objects.ID `json:"object_id"`
		SHA256   string     `json:"content_sha256"`
		Schema   string     `json:"schema_version"`
	}{"simulator", f.Object, f.SHA256, "1"}, append(slices.Clone(reviewing), "Idempotency-Key", load.NewKey())...)
	var made resource
	if a.Class() != load.Succeeded || json.Unmarshal(a.Body, &made) != nil {
		return nil, "", fmt.Errorf("register the file: %s", a)
	}
	return s, made.ID, nil
}

// applied waits until every line of the file is booked and the batch settled.
func (r *rig) applied(ctx context.Context, object objects.ID) error {
	return r.until(ctx, "the file is applied", func(ctx context.Context) (bool, error) {
		var done bool
		err := r.db.QueryRow(ctx, `
			SELECT EXISTS (SELECT FROM atlas_settlement.batches b
			               JOIN atlas_settlement.files f ON f.file_id = b.file_id
			               WHERE f.object_id = $1 AND b.settled_at IS NOT NULL)`, object).Scan(&done)
		return done, err
	})
}

// paid is a payout that has completed, with the request that made it.
type paid struct {
	customer int
	request  command
	id       string
}

// pays makes a payout for customer i and waits until it has completed.
func (r *rig) pays(ctx context.Context, i int) (paid, error) {
	c, err := r.payout(ctx, i, accepts)
	if err != nil {
		return paid{}, err
	}
	made, err := r.accepted(ctx, c)
	if err != nil {
		return paid{}, err
	}
	if status, err := r.ends(ctx, c.session, made.ID); err != nil || status != "completed" {
		return paid{}, errors.Join(err, fmt.Errorf("the payout of customer %d is %q", i, status))
	}
	return paid{i, c, made.ID}, nil
}

// reopen does what docs/runbooks/PAYOUTS.md does between a restore and the
// first new payout (DECISIONS.md 9.10). lost was paid in the lost interval, so
// the provider knows it and this database does not. recheck-payouts has run,
// and the API and the worker are up.
func (r *rig) reopen(ctx context.Context, lost paid) error {
	if err := r.mint(ctx); err != nil { // the step-ups last five minutes
		return err
	}
	// The client repeats its lost request. This is the second payment that the
	// pause is there to prevent.
	var err error
	if lost.request.session, err = r.client.SignIn(ctx, r.people.Customers[lost.customer].Cookie); err != nil {
		return err
	}
	if err := refused(lost.request.send(ctx)); err != nil {
		return fmt.Errorf("while payouts are paused: %w", err)
	}
	r.say("the client of a payout that was lost repeated it and was refused with PAYOUTS_PAUSED: it was not paid twice")

	file, unknown, err := r.evidence(ctx)
	if err != nil {
		return err
	}
	if len(unknown) != 1 || unknown[0] != lost.id {
		return fmt.Errorf("the provider's file has %d lines without a payout, %q; want one, %s", len(unknown), unknown, lost.id)
	}
	r.say("the provider's files for the lost interval were imported; the one line without a payout is the lost one, reported as missing_internal")

	if err := r.mint(ctx); err != nil { // the import took part of the five minutes
		return err
	}
	if err := r.resume(ctx, file); err != nil {
		return err
	}
	if _, err := r.pays(ctx, lost.customer+1); err != nil {
		return fmt.Errorf("after the pause was lifted: %w", err)
	}
	// The refusal is stored under the request's key, so an app that goes on
	// repeating by itself is still not paid.
	if lost.request.session, err = r.client.SignIn(ctx, r.people.Customers[lost.customer].Cookie); err != nil {
		return err
	}
	if err := refused(lost.request.send(ctx)); err != nil {
		return fmt.Errorf("the lost request, repeated after the pause: %w", err)
	}
	r.say("one member of the workforce asked that payouts go on and another agreed; a new payout completed, and the lost request repeated under its old key is still refused")
	return nil
}

func refused(a load.Answer) error {
	if a.Status != http.StatusConflict || a.Code != "PAYOUTS_PAUSED" {
		return fmt.Errorf("a new payout: %s, want 409 PAYOUTS_PAUSED", a)
	}
	return nil
}

// payoutPause is what the API says of the pause after a restore (P6-10).
type payoutPause struct {
	ID         string    `json:"id"`
	RestoredTo time.Time `json:"restored_to"`
	LostUntil  time.Time `json:"lost_until"`
	Complete   bool      `json:"evidence_complete"`
	Version    int64     `json:"version"`
}

func (r *rig) paused(ctx context.Context) (payoutPause, error) {
	s, err := r.client.SignIn(ctx, r.people.Requester)
	if err != nil {
		return payoutPause{}, err
	}
	var state struct {
		Pause *payoutPause `json:"pause"`
	}
	if err := read(ctx, s, "/v1/operations/payout-pause", &state, investigating...); err != nil {
		return payoutPause{}, err
	}
	if state.Pause == nil {
		return payoutPause{}, errors.New("payouts are not paused after recheck-payouts")
	}
	return *state.Pause, nil
}

// evidence imports the provider's files for the lost interval and waits until
// they are settled. It returns the NGN file and the reference of every line of
// it that Atlas has nothing for. The interval has to be covered in every
// currency, so there is a USD file as well, although it has no line.
func (r *rig) evidence(ctx context.Context) (string, []string, error) {
	p, err := r.paused(ctx)
	if err != nil {
		return "", nil, err
	}
	// A file has whole seconds. One registered before its period has ended is
	// not taken for evidence (P5-4).
	start, end := p.RestoredTo.Truncate(time.Second), p.LostUntil.Truncate(time.Second).Add(time.Second)
	err = r.until(ctx, "the period of the file has ended", func(context.Context) (bool, error) {
		return time.Now().After(end), nil
	})
	if err != nil {
		return "", nil, err
	}
	var (
		file    string
		unknown []string
	)
	for _, currency := range []string{"NGN", "USD"} {
		made, err := r.providersFile(ctx, currency, start, end)
		if err != nil {
			return "", nil, err
		}
		s, registered, err := r.register(ctx, made)
		if err != nil {
			return "", nil, err
		}
		if err := r.applied(ctx, made.Object); err != nil {
			return "", nil, err
		}
		if currency == "NGN" {
			file = registered
			if unknown, err = r.missing(ctx, s, file); err != nil {
				return "", nil, err
			}
		}
	}
	return file, unknown, nil
}

// providersFile asks the simulator for its settlement file of a period.
func (r *rig) providersFile(ctx context.Context, currency string, start, end time.Time) (settlementFile, error) {
	body, err := json.Marshal(struct {
		Currency string    `json:"currency"`
		Start    time.Time `json:"period_start"`
		End      time.Time `json:"period_end"`
		Fault    string    `json:"fault"`
	}{currency, start.UTC(), end.UTC(), "none"})
	if err != nil {
		return settlementFile{}, err
	}
	req, err := http.NewRequestWithContext(ctx, http.MethodPost, "http://"+r.settings.Simulator+"/settlement-files", bytes.NewReader(body))
	if err != nil {
		return settlementFile{}, err
	}
	req.Header.Set("Authorization", "Bearer "+r.settings.SimulatorToken)
	req.Header.Set("Content-Type", "application/json")
	resp, err := http.DefaultClient.Do(req)
	if err != nil {
		return settlementFile{}, fmt.Errorf("ask the simulator for its file: %w", err)
	}
	defer resp.Body.Close()
	var f settlementFile
	if resp.StatusCode != http.StatusCreated || json.UnmarshalRead(io.LimitReader(resp.Body, 1<<16), &f) != nil {
		return settlementFile{}, fmt.Errorf("the simulator answered %d when asked for its file", resp.StatusCode)
	}
	return f, nil
}

// missing reconciles the batch of the file and returns the reference of every
// line that Atlas has nothing for.
func (r *rig) missing(ctx context.Context, s *load.Session, file string) ([]string, error) {
	var batches struct {
		Data []struct {
			ID   string `json:"id"`
			File string `json:"settlement_file_id"`
		} `json:"data"`
	}
	if err := read(ctx, s, "/v1/settlement-batches", &batches, reviewing...); err != nil {
		return nil, err
	}
	var batch string
	for _, b := range batches.Data { // newest first, and this file is the newest
		if b.File == file {
			batch = b.ID
		}
	}
	a := s.Do(ctx, http.MethodPost, "/v1/reconciliation-runs", struct {
		Batch   string `json:"settlement_batch_id"`
		Ruleset string `json:"ruleset_version"`
	}{batch, "exact-1"}, append(slices.Clone(reviewing), "Idempotency-Key", load.NewKey())...)
	var run resource
	if a.Status != http.StatusAccepted || json.Unmarshal(a.Body, &run) != nil {
		return nil, fmt.Errorf("start a reconciliation run: %s", a)
	}
	err := r.until(ctx, "the reconciliation run has ended", func(ctx context.Context) (bool, error) {
		err := read(ctx, s, "/v1/reconciliation-runs/"+run.ID, &run, reviewing...)
		if run.Status == "failed" {
			return false, errors.New("the reconciliation run failed")
		}
		return run.Status == "completed", err
	})
	if err != nil {
		return nil, err
	}
	var found struct {
		Data []struct {
			Class     string `json:"class"`
			Reference string `json:"reference"`
		} `json:"data"`
	}
	if err := read(ctx, s, "/v1/reconciliation-runs/"+run.ID+"/exceptions", &found, reviewing...); err != nil {
		return nil, err
	}
	var references []string
	for _, e := range found.Data {
		if e.Class == "missing_internal" {
			references = append(references, e.Reference)
		}
	}
	return references, nil
}

func read(ctx context.Context, s *load.Session, path string, into any, headers ...string) error {
	a := s.Do(ctx, http.MethodGet, path, nil, headers...)
	if a.Class() != load.Succeeded || json.Unmarshal(a.Body, into) != nil {
		return fmt.Errorf("GET %s: %s", path, a)
	}
	return nil
}

// resume ends the pause (P6-10): a member of operations opens a case about the
// file and asks, a risk analyst agrees, and the first one carries it out.
func (r *rig) resume(ctx context.Context, file string) error {
	p, err := r.paused(ctx)
	if err != nil {
		return err
	}
	if !p.Complete {
		return errors.New("the files are settled and the API says that the lost interval is not covered")
	}
	type subject struct {
		Type string `json:"type"`
		ID   string `json:"id"`
	}
	about, err := r.step(ctx, r.people.Requester, "/v1/cases", struct {
		Type     string    `json:"type"`
		Priority string    `json:"priority"`
		Subjects []subject `json:"subjects"`
		Reason   string    `json:"reason"`
	}{"reconciliation_exception", "high", []subject{{"settlement_file", file}}, "A payout was lost in the restore."}, investigating...)
	if err != nil {
		return fmt.Errorf("open a case: %w", err)
	}
	type payload struct {
		Pause   string `json:"pause_id"`
		Version int64  `json:"expected_pause_version"`
		Case    string `json:"case_id"`
		Reason  string `json:"reason"`
		Purpose string `json:"purpose"`
	}
	asked, err := r.step(ctx, r.people.Requester, "/v1/approvals", struct {
		Action  string  `json:"action_type"`
		Payload payload `json:"payload"`
	}{"payouts.resume", payload{
		p.ID, p.Version, about.ID, "The lost interval was compared with the provider's files.", "operations_investigation",
	}}, investigating...)
	if err != nil {
		return fmt.Errorf("ask that payouts go on: %w", err)
	}
	decided, err := r.step(ctx, r.people.Approver, "/v1/approvals/"+asked.ID+"/decisions", struct {
		Decision string `json:"decision"`
		Purpose  string `json:"purpose"`
	}{"approve", "approval_review"}, "If-Match", etag(asked.Version))
	if err != nil {
		return fmt.Errorf("agree that payouts go on: %w", err)
	}
	done, err := r.step(ctx, r.people.Executor, "/v1/approvals/"+asked.ID+"/executions", nil, "If-Match", etag(decided.Version))
	if err != nil {
		return fmt.Errorf("let payouts go on: %w", err)
	}
	if done.Status != "executed" {
		return fmt.Errorf("the approval that lets payouts go on is %q", done.Status)
	}
	return nil
}

// versioned is the part of a case or an approval that the next step needs.
type versioned struct {
	ID      string `json:"id"`
	Status  string `json:"status"`
	Version int64  `json:"version"`
}

// step sends one of those steps in the session of cookie.
func (r *rig) step(ctx context.Context, cookie, path string, body any, headers ...string) (versioned, error) {
	s, err := r.client.SignIn(ctx, cookie)
	if err != nil {
		return versioned{}, err
	}
	a := s.Do(ctx, http.MethodPost, path, body, append(slices.Clone(headers), "Idempotency-Key", load.NewKey())...)
	var out versioned
	if a.Class() != load.Succeeded || json.Unmarshal(a.Body, &out) != nil {
		return versioned{}, fmt.Errorf("POST %s: %s", path, a)
	}
	return out, nil
}

func etag(version int64) string { return `"` + strconv.FormatInt(version, 10) + `"` }
```

```go
// file: cmd/drill/reconcile.go

package main

import (
	"context"
	"encoding/json/v2"
	"errors"
	"fmt"
	"slices"
	"strings"

	"github.com/jackc/pgx/v5"

	"github.com/MichaelSeveen/atlas/internal/payout"
	"github.com/MichaelSeveen/atlas/internal/transfer"
)

// checks compare what the modules say with what the ledger holds. Each query
// counts the rows that contradict it, so every answer must be 0. $1 is when
// the drill began: the seeder's journals are ledger history without a
// transfer, and they are older.
var checks = []struct{ name, query string }{
	{"transfers whose journal is not their amount from the source to the destination", `
		SELECT count(*)
		FROM atlas_transfer.transfers t
		JOIN atlas_wallet.wallets s ON s.wallet_id = t.source_wallet_id
		JOIN atlas_wallet.wallets d ON d.wallet_id = t.destination_wallet_id
		WHERE t.created_at >= $1
		  AND 2 <> (SELECT count(*)
		            FROM atlas_ledger.postings p
		            WHERE p.journal_id = t.journal_id AND p.amount_minor = t.amount_minor AND p.currency = t.currency
		              AND (p.side, p.account_id) IN (('debit', s.account_id), ('credit', d.account_id)))`},
	{"transfer journals that no transfer names", `
		SELECT count(*)
		FROM atlas_ledger.journals j
		WHERE j.journal_type = 'transfer' AND j.posted_at >= $1
		  AND NOT EXISTS (SELECT FROM atlas_transfer.transfers t WHERE t.journal_id = j.journal_id)`},
	{"payouts whose hold or journal contradicts their status", `
		SELECT count(*)
		FROM atlas_payout.payouts p
		LEFT JOIN atlas_ledger.holds h
		       ON h.hold_id = p.hold_id AND h.purpose = 'payout' AND h.reference_id = p.payout_id
		      AND h.currency = p.currency AND h.amount_minor = p.amount_minor + p.fee_minor
		WHERE p.created_at >= $1
		  AND NOT coalesce(CASE p.status
		          WHEN 'completed' THEN h.status = 'captured' AND h.committed_at IS NOT NULL AND p.journal_id IS NOT NULL
		          WHEN 'failed'    THEN p.journal_id IS NULL
		               AND CASE p.failure_category
		                   WHEN 'not_submitted' THEN h.status = 'expired' AND h.committed_at IS NULL
		                   ELSE h.status = 'released' AND h.committed_at IS NOT NULL
		               END
		          WHEN 'cancelled' THEN h.status = 'released' AND h.committed_at IS NULL AND p.journal_id IS NULL
		          WHEN 'funds_reserved' THEN h.status = 'active' AND h.committed_at IS NULL AND p.journal_id IS NULL
		          ELSE h.status = 'active' AND h.committed_at IS NOT NULL AND p.journal_id IS NULL
		      END, false)`},
	{"payout journals that no payout names", `
		SELECT count(*)
		FROM atlas_ledger.journals j
		WHERE j.journal_type = 'payout' AND j.posted_at >= $1
		  AND NOT EXISTS (SELECT FROM atlas_payout.payouts p WHERE p.journal_id = j.journal_id)`},
	{"payouts at the provider with no inquiry planned", `
		SELECT count(*)
		FROM atlas_payout.payouts
		WHERE created_at >= $1 AND status IN ('submitted', 'outcome_unknown') AND next_inquiry_at IS NULL`},
	{"settlement lines of a posted batch that were not applied", `
		SELECT count(*)
		FROM atlas_settlement.lines l
		JOIN atlas_settlement.batches b ON b.file_id = l.file_id
		WHERE b.created_at >= $1 AND b.settled_at IS NOT NULL AND l.applied_at IS NULL`},
	{"payout holds that no payout names", `
		SELECT count(*)
		FROM atlas_ledger.holds h
		WHERE h.purpose = 'payout' AND h.status = 'active' AND h.created_at >= $1
		  AND NOT EXISTS (SELECT FROM atlas_payout.payouts p WHERE p.payout_id = h.reference_id)`},
	{"reversals of transfers that no executed approval names", `
		SELECT count(*)
		FROM atlas_ledger.journals r
		JOIN atlas_ledger.journals o ON o.journal_id = r.reversal_of
		WHERE r.posted_at >= $1 AND o.journal_type = 'transfer'
		  AND NOT EXISTS (SELECT FROM atlas_approval.approvals a
		                  WHERE a.scope = 'platform' AND a.status = 'executed'
		                    AND a.action_type = 'transfer.reverse' AND a.target_id = o.reference_id)`},
	{"answers and settlement lines that contradict how a payout ended", `
		SELECT (SELECT count(*) FROM atlas_payout.attempts WHERE started_at >= $1 AND failure_category = 'contradiction')
		     + (SELECT count(*) FROM atlas_settlement.evidence_conflicts WHERE created_at >= $1)`},
	{"messages given up on", `
		SELECT count(*) FROM atlas_platform.outbox WHERE created_at >= $1 AND quarantined_at IS NOT NULL`},
}

// accepted commands are found through the answers the API stored for them.
var stored = []struct{ operation, exists, created string }{
	{
		"POST /v1/transfers",
		`SELECT count(*) FROM atlas_transfer.transfers WHERE transfer_id = ANY($1)`,
		`SELECT count(*) FROM atlas_transfer.transfers WHERE created_at >= $1`,
	},
	{
		"POST /v1/external-transfers",
		`SELECT count(*) FROM atlas_payout.payouts WHERE payout_id = ANY($1)`,
		`SELECT count(*) FROM atlas_payout.payouts WHERE created_at >= $1`,
	},
}

// sealedSoFar is what dbctl audit verify --all expects (P6-7): the day before
// last has a manifest, or no entry is older than yesterday.
const sealedSoFar = `
	SELECT EXISTS (SELECT FROM atlas_platform.audit_manifests WHERE day >= d.due)
	    OR NOT EXISTS (SELECT FROM atlas_platform.audit_entries WHERE occurred_at <= (d.due + 1)::timestamp AT TIME ZONE 'UTC')
	FROM (SELECT (clock_timestamp() AT TIME ZONE 'UTC')::date - 2 AS due) AS d`

// reconcile waits until the queue is empty and then compares everything with
// everything (DR-005). It prints one line for each comparison and returns every
// disagreement. A worker must be running.
func (r *rig) reconcile(ctx context.Context) error {
	err := r.until(ctx, "the outbox is empty", func(ctx context.Context) (bool, error) {
		var left int64
		err := r.db.QueryRow(ctx, `
			SELECT count(*) FROM atlas_platform.outbox
			WHERE processed_at IS NULL AND quarantined_at IS NULL`).Scan(&left)
		return left == 0, err
	})
	if err != nil {
		return err
	}
	var wrong []error
	for _, c := range checks {
		var n int64
		if err := r.db.QueryRow(ctx, c.query, r.began).Scan(&n); err != nil {
			return fmt.Errorf("%s: %w", c.name, err)
		}
		r.say("%s: %d", c.name, n)
		if n != 0 {
			wrong = append(wrong, fmt.Errorf("%d %s", n, c.name))
		}
	}
	for _, s := range stored {
		n, err := r.storedAnswers(ctx, s.operation, s.exists, s.created)
		if err != nil {
			return err
		}
		if n != 0 {
			wrong = append(wrong, fmt.Errorf("%d answers of %s and rows do not match", n, s.operation))
		}
	}
	// A dataset begins 90 days ago and a restored server may lack the newest
	// manifests: the worker seals a day at a time, and this waits for it.
	err = r.until(ctx, "the worker has sealed the audit trail", func(ctx context.Context) (bool, error) {
		var sealed bool
		err := r.db.QueryRow(ctx, sealedSoFar).Scan(&sealed)
		return sealed, err
	})
	if err != nil {
		wrong = append(wrong, err)
	}
	for _, command := range [][]string{{"verify"}, {"audit", "verify", "--all"}, {"statements", "verify"}} {
		if _, err := r.dbctl(ctx, command...); err != nil {
			wrong = append(wrong, err)
			continue
		}
		r.say("`dbctl %s`: clean", strings.Join(command, " "))
	}
	return errors.Join(wrong...)
}

// storedAnswers compares the successful answers stored for one operation with
// the rows it made: every answer names a row, and every row has its answer.
func (r *rig) storedAnswers(ctx context.Context, operation, exists, created string) (int64, error) {
	rows, err := r.db.Query(ctx, `
		SELECT response_body FROM atlas_platform.idempotency_keys
		WHERE operation = $1 AND created_at >= $2 AND response_status < 300`, operation, r.began)
	if err != nil {
		return 0, fmt.Errorf("read stored answers: %w", err)
	}
	bodies, err := pgx.CollectRows(rows, pgx.RowTo[[]byte])
	if err != nil {
		return 0, fmt.Errorf("read stored answers: %w", err)
	}
	ids := make([][16]byte, 0, len(bodies))
	for _, body := range bodies {
		id, err := resourceID(operation, body)
		if err != nil {
			return 0, err
		}
		ids = append(ids, id)
	}
	slices.SortFunc(ids, func(a, b [16]byte) int { return slices.Compare(a[:], b[:]) })
	ids = slices.Compact(ids)
	var found, made int64
	if err := r.db.QueryRow(ctx, exists, ids).Scan(&found); err != nil {
		return 0, fmt.Errorf("find what the answers name: %w", err)
	}
	if err := r.db.QueryRow(ctx, created, r.began).Scan(&made); err != nil {
		return 0, fmt.Errorf("count what was made: %w", err)
	}
	r.say("%s: %d answers stored, %d name a row, %d rows made", operation, len(ids), found, made)
	return int64(len(ids)) - found + max(made-found, found-made), nil
}

func resourceID(operation string, body []byte) ([16]byte, error) {
	if operation == "POST /v1/transfers" {
		var a struct {
			ID transfer.ID `json:"id"`
		}
		err := json.Unmarshal(body, &a)
		return a.ID.Bytes(), err
	}
	var a struct {
		ID payout.ID `json:"id"`
	}
	err := json.Unmarshal(body, &a)
	return a.ID.Bytes(), err
}
```

**How a drill lifts the pause.** P6-10 takes P4-6's command `dbctl resume-payouts` away and puts an approval in its place. `reopen` imports a file for each currency a payout can have, because the interval must be covered in all of them, and registers each only after its period has ended, because an earlier one is not evidence (P5-4). `resume` then opens a case, asks as a member of operations, decides as a risk analyst and executes, each in a session with the one step-up that step needs.

Names it takes from other packages: `ATLAS_PROVIDER_URL`, `ATLAS_PROVIDER_SECRET` and the scenarios `accept` (00), `accept_unanswered` (02) and `silent` (08) of [P4-5](P4-payouts.md); `dbctl check-payout-keys` (P4-2) and `dbctl recheck-payouts -restored-to`, the table `atlas_payout.pauses` and the refusal `PAYOUTS_PAUSED` (P4-6); the simulator's `POST /settlement-files` (P5-2); `POST /v1/reconciliation-runs` with the ruleset `exact-1` and its exceptions (P5-4); `settlement.Covers` (P5-4); `createCase` (P6-2); `getPayoutPause`, the approval action `payouts.resume` and the step-up `payouts.resume.request` (P6-10); `committed_at` of `atlas_ledger.holds` (P4-1); the columns of `atlas_payout.attempts` (P4-6), of `atlas_settlement.files`, `lines`, `batches` and `evidence_conflicts` (P5-2 to P5-4), and of `atlas_approval.approvals`, of which the worker's role reads four (P6-8); `dbctl audit verify --all` (P6-7).

**P6-8's checks run here too.** The worker of P6-8 looks for a reversal without an approval and for a hold without a payout while it runs, and opens a case. `checks` asks the same two questions of the database a drill leaves behind, in one statement each and from the rows alone, so they do not depend on the worker's loop having come round. A contradiction after a final answer is what P4-6 stores on the attempt and P5-4 in `evidence_conflicts`. Nothing a drill does may cause any of the three.

**The audit trail after a restore.** P6-7 leaves the full check of a restored trail to this slice. `reconcile` does it at the end of drills 3 and 7, against the restored server: `dbctl audit verify --all` proves with the public keys alone that every sealed day came back as it was sealed. It cannot show what the lost interval held. The restored worker seals again any day whose manifest was lost, and that manifest is valid. Only the digest the first worker logged when it sealed that day shows a difference, so after a real loss an operator compares the log with `audit_manifests`. This slice adds that sentence to `docs/runbooks/AUDIT_MANIFEST.md` (P6-7).

One command is new here. **`dbctl statements verify`** connects as the worker's role and reads `format`, `object_id`, `content_sha256` and `size_bytes` of `atlas_statement.artifacts` for every statement that is `ready` and whose `expires_at` is later than now, five hundred at a time in the order of `(statement_id, format)`. The place to go on from is passed as the identifier's `Bytes()` and the format, and starts as sixteen zero bytes and the empty text: a zero identifier passed as itself is written as `NULL` (R2-3), and the command would find nothing and report that all is well. It gets each object from the bucket `ATLAS_STATEMENTS_BUCKET` with P5-0's endpoint and the worker's key, hashes it as a stream, compares size and SHA-256, prints the statement's identifier and the format of each that is missing or differs, and exits with 1 if there is one. It prints no content.

**The drills**

| Task | What it breaks | What must be true | What it prints |
|---|---|---|---|
| 1 `drill:api-killed` | the API ends at each of its three points while it creates a transfer, then a payout | the client hears nothing; its repeat with the same key succeeds and a second repeat gives the same resource; the first repeat is a replay only after the commit | one line for each point and operation |
| 2 `drill:worker-killed` | the worker ends at each of its nine points | the provider accepted once and Atlas completed once, also when it had to ask, was told `not_found` and sent again under the same key; 100 deposit lines make 100 journals; the statement's files were written again to the same objects, and it is ready; a payout the provider says nothing about stays open with its money held | one line for each point, with the number of submissions |
| 3 `drill:restore` | the database is restored to an instant at which the provider had accepted a payout and Atlas did not know, and another payout was reserved and was sent afterwards | the first payout is asked about again and completes once; the second is `submitted` with a committed hold before the API and the worker start, cannot be cancelled, and completes after an inquiry without being sent again; a transfer made after the instant is gone, and its client's repeat makes it once; a payout made and paid after the instant is gone too, and its client's repeat is refused with `PAYOUTS_PAUSED`; the provider's file for the interval has exactly one line without a payout, and it is that one; after two people have lifted the pause a payout completes; an account number sealed under the older key version still opens after a rotation to a new pair; every sealed audit day verifies | recovery point exposure; restored, verified, writes reopened, payouts reopened, each in seconds since the loss |
| 4 `drill:redis` | Redis stops under 20 transfers a second | no transfer notices; the limiter in front of sign-in admits a few requests and then answers 429 | the two counts |
| 5 `drill:idp` | Keycloak stops | signed-in customers read and transfer; a payout without a fresh step-up is 403 `STEP_UP_REQUIRED`; an API started meanwhile gives up | how long that API tried |
| 6 `drill:postgres-restart` | PostgreSQL is killed under 20 transfers a second and starts again | every client gets 503 and no other failure; every request is answered in the end; every transfer a client was told about exists | first attempts by class; how long the server was away |
| 7 `drill:bad-migration` | on a restored copy, a migration that drops a column commits and the next one fails | the column is gone; restoring again brings it back; the restored copy serves, and creates payouts only after the pause was lifted as in drill 3 | the time of the second restore |
| 8 `drill:pool` | 64 clients read without pause beside 20 transfers a second | every transfer is answered in the end | p99 of the transfers alone and beside the reads, 503s, and what the rule says |
| 9 `drill:slow-clients` | 500 connections send half a header or half a body | each is closed within the server's own limit (5 s and 10 s) and 3 s; no transfer fails | — |
| 10 `drill:clock-skew` | the worker's clock is 90 s ahead of the API's, then 90 s behind | payouts complete once in both cases | how long each took |

Each of them ends with `reconcile`: the queue is empty, no message was given up, and ten comparisons and two sets of stored answers agree; then the ledger, the audit manifests and the statements are verified (DR-005).

What to expect of drill 10, so that the result can be read: a message becomes due by the worker's clock and was stamped by the API's. With the worker behind, every payout waits for the difference; with it ahead, nothing waits. Leases, inquiries and the outbox's own retries use one clock and are not affected. A hold may expire up to the difference early or late, and the sweep only touches payouts that were never sent. Skew delays; it does not duplicate. A constraint that fails in this drill is a defect of the module whose constraint it is.

**The rule of drill 8, before the measurement.** If any first attempt of a transfer was answered 503 while the reads ran, or the 99th percentile of the transfers at least doubled, reads get a pool of their own. Otherwise there is one pool. **A bet:** one pool of 16 connections is enough. The other way, exactly:

- `cmd/api/config.go`: `ATLAS_DATABASE_READ_MAX_CONNS`, from 1 to 100, default 8. `ATLAS_DATABASE_MAX_CONNS` keeps its value.
- `server.Config` gains `Reads *pgxpool.Pool`, opened by `run` with the same URL and the application name `atlas-api-read`. `API` keeps it as `a.reads`.
- Every handler of a `GET` passes `a.reads` where it passes `a.pool` today. `Sessions.Authenticate`, `a.command` and `a.change` stay on `a.pool`. `/health/ready` asks both.
- `TestReadsCannotTakeTheLastWriteConnection` — with every connection of the read pool held by the test, a transfer answers 201 and a balance read answers 503.

Run the drill again and record both results. Two pools do not make the server faster: they decide who waits.

**Taskfile**

```yaml
# file: Taskfile.yml (added under tasks)
  drill:data:
    desc: A small dataset for the drills. They can all run on it, one after another.
    cmds:
      - task: perf:data
        vars: { WALLETS: '400', POSTINGS: '20000' }

  drill:run:
    internal: true
    requires:
      vars: [DRILL]
    cmds:
      - task: build
      - bin/drill {{.DRILL}}
      - '{{.COMPOSE}} --profile drill stop postgres-drill'
    env:
      ATLAS_DRILL_COMPOSE: '{{.COMPOSE}}'

  drill:api-killed:
    desc: The API dies at each point of a command.
    cmds:
      - task: drill:run
        vars: { DRILL: api-killed }

  drill:worker-killed:
    desc: The worker dies at each step of a payout, an import and a statement.
    cmds:
      - task: drill:run
        vars: { DRILL: worker-killed }

  drill:restore:
    desc: Restore to an instant between submission and outcome.
    cmds:
      - task: drill:run
        vars: { DRILL: restore }

  drill:redis:
    desc: Redis stops under load.
    cmds:
      - task: drill:run
        vars: { DRILL: redis }

  drill:idp:
    desc: The identity provider stops.
    cmds:
      - task: drill:run
        vars: { DRILL: idp }

  drill:postgres-restart:
    desc: PostgreSQL is killed under load and starts again.
    cmds:
      - task: drill:run
        vars: { DRILL: postgres-restart }

  drill:bad-migration:
    desc: A migration fails after another has destroyed something, on a restored copy.
    cmds:
      - task: drill:run
        vars: { DRILL: bad-migration }

  drill:pool:
    desc: Reads compete with transfers for connections.
    cmds:
      - task: drill:run
        vars: { DRILL: pool }

  drill:slow-clients:
    desc: Five hundred connections that never finish a request.
    cmds:
      - task: drill:run
        vars: { DRILL: slow-clients }

  drill:clock-skew:
    desc: The worker's clock is 90 s ahead, then 90 s behind.
    cmds:
      - task: drill:run
        vars: { DRILL: clock-skew }
```

A drill starts the API, the worker and the simulator itself, and refuses to run when something already listens on their ports. It stops only what it started. Drills run after `drill:data`, in any order; drill 3 and drill 7 leave the original database as it was. `ATLAS_COMPOSE` may hold a command of several words, and `rig.compose` splits it at spaces, so no part of it may contain one.

**What a restore still loses.** A payout that was created and paid after the instant exists at the provider and not in the restored database, where its money is back in the wallet. `recheck-payouts` pauses new payouts until the provider's files cover the interval and two people agree (P6-10). A repeat sent after that is still paid again. The drill shows the first half: the repeat is refused while payouts are paused, and with its old key also afterwards, because the refusal is stored under it for a day. A repeat with a new key would be a new payout. What stops it is a person who tells the customer, which is what `PAYOUTS.md` asks for before the pause is lifted. The exposure is the recovery point: at most 60 s of log by `archive_timeout`, in a design with one server. Nor does the restored database know of a cancellation made after the instant: that payout is reserved again and will be paid, and `PAYOUTS.md` (P4-6) says to expect a customer who reports it. `PERFORMANCE.md` says all this under *Drills*.

**What the drill's evidence is.** The simulator makes the file from its own records, for the interval between the instant and the end of the recheck. In it is also the third payout, which the restored database still had and has completed by then, so its line matches. The drill looks at `missing_internal` alone: a payout accepted before the instant and completed after it has its line in another file, and is rightly `missing_provider` here. The lost payout's line is booked as no journal and becomes a `missing_internal` exception (P5-4). In `badMigration` the database is restored twice to the same instant, so its interval has one lost payout as well.

**Not tried.** The Go of `cmd/drill` was compiled against stand-ins. No drill has run: neither the pause nor its approval existed when this was written.

**Rebuild (DR-003).** In a new clone in an empty directory, with the container images already present: `time go tool -modfile=tools/task/go.mod task up`, then `task check`. Record the time of the first and whether the images and Go's build cache were warm. Stop the other clone's stack first: the ports are the same.

**Tests first**

38. `TestArmRefusesAnUnknownPoint` — `api.command.chnaged`: an error with the name in it; an empty name arms nothing.
39. `TestOnlyTheArmedPointFires` — armed at `worker.submit.answered` with a function that counts: `Hit` of each point of `Worker` calls it once in all.
40. `TestPointsAreDistinctAndNamedForTheirProcess` — no name occurs twice in `API` and `Worker`; every name begins with `api.` or `worker.`.
41. `TestFailpointsAreRefusedInProduction` — in `cmd/api` and `cmd/worker`: `ATLAS_FAILPOINT` or `ATLAS_CLOCK_OFFSET` set with `ATLAS_ENV=production-reference` fails `load` and names the variable.
42. `TestCommandCrashLeavesNothingOrEverything` — in `cmd/api/internal/server`, with a `die` that panics and a test that recovers: at `changed` and at `stored` no transfer, no key and no journal exists; at `committed` all three do, and the repeat is a replay. `AssertConsistent`. `Arm` is process-wide, so this test does not run in parallel and disarms with `t.Cleanup` by arming a point no code hits.
43. `TestReconcileFindsEachContradiction` — in `cmd/drill`, over a `pgtest` database with one completed payout, one settled file and one transfer that was reversed through P6-3: each of the ten checks answers 0 as `atlas_worker`; then one row of each kind is changed as the owner (the transfer's amount; the transfer deleted; the hold's amount raised by one, and in a case of its own its `committed_at` cleared; a line's `applied_at` cleared; the approval's status set back to `approved`; an active payout hold for an identifier no payout has; an attempt with `failure_category` `contradiction`; and so on. Where a constraint refuses the change, the test drops the constraint first) and the matching check answers 1. A check that no change can make fail is not a check.
44. `TestDrillRunsOnlyLocally` — `parse` with `ATLAS_ENV=test`: an error.
45. `TestStatementsVerifyFindsAMissingAndAnAlteredObject` — one object deleted, one overwritten with one byte changed: both are named, exit code 1. A statement whose `expires_at` has passed and whose objects are gone is not named.

**Steps**

1. `failpoint` with tests 38 to 40; the calls; the settings; tests 41 and 42.
2. `reconcile.go` with test 43; `dbctl statements verify` with test 45.
3. `rig.go`, `traffic.go`, drill 1. Run it. Then plant the defect it is for: move `idempotency.Complete` outside the transaction on a scratch branch, and see drill 1 fail. Say so in the pull request.
4. Drill 2, with the same proof: on the scratch branch let the submit handler call the provider with a random key.
5. The compose service, `point.sh`, drills 3 and 7. Then drills 4, 5, 6, 8, 9, 10.
6. Every drill twice in a row on one dataset. Paste each second output under *Drills*.

**Accept** `task check`; `task test:db`; `task drill:data`, then each of the ten tasks ends with exit code 0; `task down` leaves no container and no volume; `git grep -n "failpoint.Hit" -- internal cmd` lists twelve lines, one for each point.

**Do not** use a build tag, a fault-injection library, a proxy that breaks connections or `kill` on a process the drill did not start. Do not make a drill pass by waiting longer than its own limit; find out what is slow. Do not edit a payout, a hold or a journal to end a drill. Do not add a circuit breaker because a drill was slow. Do not run a drill in CI.

**Commit** `test: break Atlas in ten ways and check what is left`

---

## P7-5 · Signed verification report

**Goal** What a verification found is written down once a day, signed, and kept so that a report somebody later changes or removes is missed (`DECISIONS.md` 5.13). One of them can be handed to a person who has no access to the database: what was checked, how, in which database, at which revision, with what result (LED-034).

**Needs** P7-1, P7-3 (branch B's passes, if it was taken), P7-4 (`postgres-drill`, `reconcile`), P6-7 (the signing key and its names; the day's manifest), P6-1 (`audit.List`).

**Read first** PHASE-03 LED-034; `DECISIONS.md` 5.13, 10.6, 10.7; P1-2 (the triggers); P6-7; [TESTING-AND-CI](../TESTING-AND-CI.md) §8; `.github/workflows/scheduled.yml` and `release.yml`.

**Contract first** Nothing.

**The chain.** A report's digest is SHA-256 over the report's bytes followed by its 64 signature bytes. It is in three places: in the report's own row, inside the next report, which is signed too, and in an audit entry, `ledger.verification.report` with the reason `sha256:<64 hex digits>`, written in the same transaction. P6-7's manifest covers every audit entry of its day, so the day's signed manifest covers the digest. P6-7's format does not change for this.

**The format** One JSON object in the canonical form of RFC 8785: members sorted, no optional space, no line end. Counts are strings, as every 64-bit number in Atlas's JSON is.

| Member | Content |
|---|---|
| `kind`, `version` | `atlas.ledger.verification_report`, 1 |
| `number`, `previous_sha256` | its place in the chain: 1, 2, 3; the digest of the report before it, 64 zeros for the first |
| `method`, `basis` | `full` or `pieces`, and one or more sentences that say what that proves (below) |
| `run_id` or `pass_id` | the row of `verification_runs`, or of `verification_passes` |
| `started_at`, `finished_at` | UTC. For a pass, when its first and its last piece began |
| `accounts`, `journals`, `postings` | what was covered. For a full run counted on its own snapshot; for a pass the sum of what its pieces read |
| `pieces` | for a pass, each piece: its number, run, walk, instant and the rows it read |
| `variances_found`, `variances` | how many; and the first thousand, each with `kind` and `account`, `journal` or `currency`. No amount and no owner |
| `database_system_id` | PostgreSQL's identifier of the cluster, which a restored copy shares with its original |
| `migration_head`, `migration_sha256` | the newest migration applied |
| `commit` | the revision the program was built from |

The signature is Ed25519 with a context string (Ed25519ctx, RFC 8032), over exactly the bytes of the report.

**What a report attests**

| `method` | It says | It does not say |
|---|---|---|
| `full` | on one snapshot, taken at the start, every account and every journal was checked, with this result | anything about the amounts held, which `verify_holds` checks in a transaction of its own (P4-1). `dbctl verify --report` runs it afterwards and exits with 1 if it finds something |
| `pieces` | one complete pass, with its identifier, start and end: each account, its held amount and each journal was checked once, on the snapshot of the piece that is listed; at the instant of the last piece all balances added up to zero in each currency | that there was an instant at which the whole ledger was checked. The pieces are snapshots at different instants. What changed behind the cursor is in the next pass's report |

Both sentences are in the report itself, as `basis`, because its reader may have nothing else.

**Create** the table:

```sql
-- file: db/migrations/NNNN_ledger_verification_reports.sql
-- Signed verification reports, each naming the digest of the one before it.
-- A row that is changed, removed or put in later breaks the chain.

SET LOCAL ROLE atlas_ledger_owner;

CREATE TABLE atlas_ledger.verification_reports (
    report_no       bigint      NOT NULL,  -- 1, 2, 3, without gaps
    created_at      timestamptz NOT NULL,
    body            bytea       NOT NULL,  -- the report, in canonical form
    key_id          text        NOT NULL,
    signature       bytea       NOT NULL,  -- Ed25519, over body
    previous_sha256 bytea       NOT NULL,  -- sha256 of the report before it; 32 zero bytes for the first
    sha256          bytea       NOT NULL,  -- of body and signature, one after the other
    CONSTRAINT verification_reports_pkey PRIMARY KEY (report_no),
    CONSTRAINT verification_reports_report_no_check CHECK (report_no >= 1),
    CONSTRAINT verification_reports_body_check CHECK (octet_length(body) BETWEEN 2 AND 4194304),
    CONSTRAINT verification_reports_key_id_check CHECK (key_id ~ '^[a-z0-9-]{1,40}$'),
    CONSTRAINT verification_reports_signature_check CHECK (octet_length(signature) = 64),
    CONSTRAINT verification_reports_previous_sha256_check CHECK (octet_length(previous_sha256) = 32),
    CONSTRAINT verification_reports_sha256_check CHECK (sha256 = sha256(body || signature))
);

GRANT SELECT ON atlas_ledger.verification_reports TO atlas_worker, atlas_reporting_read;

-- The triggers journals have, for the same reason: the owner's own mistake.
CREATE TRIGGER verification_reports_immutable BEFORE UPDATE OR DELETE ON atlas_ledger.verification_reports
    FOR EACH ROW EXECUTE FUNCTION atlas_ledger.reject_change();
CREATE TRIGGER verification_reports_no_truncate BEFORE TRUNCATE ON atlas_ledger.verification_reports
    FOR EACH STATEMENT EXECUTE FUNCTION atlas_ledger.reject_change();

-- Adds a report to the end of the chain, and only there. p_report_no and
-- p_previous_sha256 are what the signed body says. Of two callers who both
-- read the same last report, the second waits for the first and then gets a
-- unique violation.
CREATE FUNCTION atlas_ledger.append_report(
    p_report_no       bigint,
    p_previous_sha256 bytea,
    p_body            bytea,
    p_key_id          text,
    p_signature       bytea,
    p_now             timestamptz,
    OUT o_sha256 bytea
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    v_last     bigint;
    v_previous bytea;
BEGIN
    SELECT r.report_no, r.sha256 INTO v_last, v_previous
      FROM atlas_ledger.verification_reports r
     ORDER BY r.report_no DESC
     LIMIT 1;
    IF p_report_no IS DISTINCT FROM coalesce(v_last, 0) + 1
       OR p_previous_sha256 IS DISTINCT FROM coalesce(v_previous, decode(repeat('00', 32), 'hex'))
    THEN
        RAISE EXCEPTION 'ledger: the report does not follow the last one' USING ERRCODE = 'AL001';
    END IF;
    o_sha256 := sha256(p_body || p_signature);
    INSERT INTO atlas_ledger.verification_reports
        (report_no, created_at, body, key_id, signature, previous_sha256, sha256)
    VALUES (p_report_no, p_now, p_body, p_key_id, p_signature, p_previous_sha256, o_sha256);
END;
$$;

REVOKE ALL ON FUNCTION atlas_ledger.append_report FROM PUBLIC;
GRANT EXECUTE ON FUNCTION atlas_ledger.append_report TO atlas_worker;

RESET ROLE;
```

- *Append-only* is made of what journals have (P1-2): no role but the owner has `INSERT`, `UPDATE`, `DELETE` or `TRUNCATE`; the owner cannot log in; two triggers stop the owner's own mistake. The one way in is `append_report`, which `atlas_worker` alone may execute and which only ever adds the next number. `atlas_api` may not even read.
- The function cannot check a signature, because PostgreSQL has no Ed25519. So whoever has the worker's database password can add a row that is no report. It cannot pass for one: `reports verify` names it. What it cannot do is replace one.
- `sha256` is a `CHECK`, so a row whose digest does not belong to its content cannot be stored at all.

This applied to PostgreSQL 18.7 on top of [ledger_draft.sql](ledger_draft.sql) without an error, and the refusals of tests 52 and 53 were seen there. `report.go`, `report_pass.go` and `chain.go` below were compiled with stand-ins for the platform packages and run against that database as `atlas_worker`: a full report and one of a pass were made and read back, and each break of test 51 was named. The worker's loop, the commands of `dbctl` and the workflow were not run.

```go
// file: internal/ledger/report.go

package ledger

import (
	"bytes"
	"context"
	"crypto"
	"crypto/ed25519"
	"crypto/sha256"
	"encoding/base64"
	"encoding/hex"
	"encoding/json/jsontext"
	"encoding/json/v2"
	"errors"
	"fmt"
	"strings"
	"time"

	"github.com/jackc/pgx/v5"

	"github.com/MichaelSeveen/atlas/internal/platform/audit"
	"github.com/MichaelSeveen/atlas/internal/platform/logx"
	"github.com/MichaelSeveen/atlas/internal/platform/pg"
)

// reportKind and reportContext tie a signature to this document and to nothing
// else the same key signs. The context goes into the signature itself
// (Ed25519ctx, RFC 8032), so an audit manifest's signature never verifies here.
const (
	reportKind    = "atlas.ledger.verification_report"
	reportContext = "atlas ledger verification report v1"
	reportAction  = "ledger.verification.report" // of the audit entry that names a report's digest
	maxReport     = 4 << 20                      // verification_reports_body_check
	maxListed     = 1000                         // variances written out; all are counted
)

// What a report proves depends on how the ledger was read, and it says so
// itself, to a reader who has nothing else.
const (
	basisFull = "The whole ledger was checked on one snapshot of the database. " +
		"Amounts held were checked apart and are not in this report."
	basisPieces = "The ledger was checked in pieces. Each piece was checked on one snapshot of its own, " +
		"at the time given for it, and the snapshots are of different instants: there is no instant at which " +
		"the whole ledger was checked. Only the last piece saw every balance at once, and it checked that " +
		"each currency adds up to zero."
)

// VerificationReport is what a verification found, and in which database. It
// names accounts and journals and holds no amount and no owner.
type VerificationReport struct {
	Kind             string           `json:"kind"`
	Version          int              `json:"version"`
	Number           int64            `json:"number,string"`
	PreviousSHA256   string           `json:"previous_sha256"`
	Method           string           `json:"method"` // "full" or "pieces"
	Basis            string           `json:"basis"`
	RunID            string           `json:"run_id,omitempty"`  // of a full run
	PassID           string           `json:"pass_id,omitempty"` // of a pass
	StartedAt        time.Time        `json:"started_at"`
	FinishedAt       time.Time        `json:"finished_at"`
	Accounts         int64            `json:"accounts,string"`
	Journals         int64            `json:"journals,string"`
	Postings         int64            `json:"postings,string"`
	Pieces           []ReportPiece    `json:"pieces,omitempty"`
	VariancesFound   int64            `json:"variances_found,string"`
	Variances        []ReportVariance `json:"variances"`
	DatabaseSystemID string           `json:"database_system_id"`
	MigrationHead    string           `json:"migration_head"`
	MigrationSHA256  string           `json:"migration_sha256"`
	Commit           string           `json:"commit"`
}

// ReportPiece is one piece of the pass a report is about.
type ReportPiece struct {
	Number   int       `json:"number"`
	RunID    string    `json:"run_id"`
	Walk     string    `json:"walk"`
	At       time.Time `json:"at"`
	RowsRead int64     `json:"rows_read,string"`
}

// ReportVariance is one variance. Exactly one of its last three members is set.
type ReportVariance struct {
	Kind     string `json:"kind"`
	Account  string `json:"account,omitempty"`
	Journal  string `json:"journal,omitempty"`
	Currency string `json:"currency,omitempty"`
}

// SignedReport is a report with the bytes that were signed.
type SignedReport struct {
	VerificationReport

	Body      []byte
	KeyID     string
	Signature []byte
	SHA256    [32]byte // of Body and Signature; the next report names it
}

// SignatureFile is the text that is kept beside a copy of the report: the
// key's name, a space and the signature in base64url.
func (r SignedReport) SignatureFile() []byte {
	return []byte(r.KeyID + " " + base64.RawURLEncoding.EncodeToString(r.Signature) + "\n")
}

// Reporter signs verification reports and adds them to the chain.
type Reporter struct {
	keyID  string
	key    ed25519.PrivateKey
	commit string
	now    func() time.Time
}

// NewReporter returns a Reporter for the 32-byte seed. commit is the revision
// of the running program. It refuses a seed whose public key is not the one
// keys holds under keyID: a report nobody can check is worth nothing.
func NewReporter(keyID string, seed logx.Secret, keys audit.VerifyKeys, commit string, now func() time.Time) (*Reporter, error) {
	raw := []byte(seed.Reveal())
	if len(raw) != ed25519.SeedSize {
		return nil, errors.New("ledger: the signing key is not 32 bytes")
	}
	key := ed25519.NewKeyFromSeed(raw)
	if known, ok := keys[keyID]; !ok || !known.Equal(key.Public()) {
		return nil, errors.New("ledger: the signing key does not match the verification key of its identifier")
	}
	return &Reporter{keyID: keyID, key: key, commit: commit, now: now}, nil
}

const (
	reportCounts = `
		SELECT (SELECT count(*) FROM atlas_ledger.journals), (SELECT count(*) FROM atlas_ledger.postings)`
	databaseSystem = `SELECT system_identifier::text FROM pg_control_system()`

	selectLastReport = `
		SELECT report_no, sha256, created_at
		FROM atlas_ledger.verification_reports
		ORDER BY report_no DESC
		LIMIT 1`
	appendReport = `SELECT o_sha256 FROM atlas_ledger.append_report($1, $2, $3, $4, $5, $6)`
)

// ReportFull verifies the whole ledger and adds the report of it to the chain.
// tx must be REPEATABLE READ, so that the counts are of exactly what was
// checked. pg.InTx repeats it when an account it has to freeze has moved.
func (r *Reporter) ReportFull(ctx context.Context, tx pgx.Tx) (SignedReport, error) {
	started := r.now().UTC()
	found, err := Verify(ctx, tx, started)
	if err != nil {
		return SignedReport{}, err
	}
	body := VerificationReport{
		Method: "full", Basis: basisFull, RunID: found.Run.String(), StartedAt: started,
		Accounts: found.Accounts, VariancesFound: int64(len(found.Variances)),
		Variances: listed(found.Variances[:min(len(found.Variances), maxListed)]),
	}
	if err := tx.QueryRow(ctx, reportCounts).Scan(&body.Journals, &body.Postings); err != nil {
		return SignedReport{}, fmt.Errorf("count what was verified: %w", err)
	}
	body.FinishedAt = r.now().UTC()
	return r.add(ctx, tx, body)
}

func listed(found []Variance) []ReportVariance {
	out := make([]ReportVariance, len(found))
	for i, v := range found {
		out[i] = ReportVariance{Kind: v.Kind, Currency: v.Currency}
		if !v.Account.IsZero() {
			out[i].Account = v.Account.String()
		}
		if !v.Journal.IsZero() {
			out[i].Journal = v.Journal.String()
		}
	}
	return out
}

// add signs body as the next report, stores it, and records its digest in the
// audit trail, which the day's manifest covers.
func (r *Reporter) add(ctx context.Context, tx pgx.Tx, body VerificationReport) (SignedReport, error) {
	last, previous, _, err := lastReport(ctx, tx)
	if err != nil {
		return SignedReport{}, err
	}
	body.Kind, body.Version, body.Commit = reportKind, 1, r.commit
	body.Number, body.PreviousSHA256 = last+1, hex.EncodeToString(previous[:])
	if err := tx.QueryRow(ctx, databaseSystem).Scan(&body.DatabaseSystemID); err != nil {
		return SignedReport{}, fmt.Errorf("read the database's identifier: %w", err)
	}
	if body.MigrationHead, body.MigrationSHA256, err = pg.NewestMigration(ctx, tx); err != nil {
		return SignedReport{}, err
	}
	out := SignedReport{VerificationReport: body, KeyID: r.keyID}
	if out.Body, err = canonicalReport(body); err != nil {
		return SignedReport{}, err
	}
	if len(out.Body) > maxReport {
		return SignedReport{}, fmt.Errorf("the verification report has %d bytes, more than %d", len(out.Body), maxReport)
	}
	out.Signature, err = r.key.Sign(nil, out.Body, &ed25519.Options{Hash: crypto.Hash(0), Context: reportContext})
	if err != nil {
		return SignedReport{}, fmt.Errorf("sign verification report: %w", err)
	}
	at := r.now()
	var digest []byte
	err = tx.QueryRow(ctx, appendReport, body.Number, previous[:], out.Body, out.KeyID, out.Signature, at).Scan(&digest)
	if err != nil {
		return SignedReport{}, fmt.Errorf("store verification report: %w", err)
	}
	out.SHA256 = reportDigest(out.Body, out.Signature)
	if !bytes.Equal(digest, out.SHA256[:]) {
		return SignedReport{}, errors.New("the database and the program disagree about a report's digest")
	}
	err = audit.Record(ctx, tx, audit.Entry{
		Actor: audit.Actor{Kind: "system"}, Action: reportAction, Outcome: audit.Allowed,
		Reason: digestReason(out.SHA256), At: at,
	})
	if err != nil {
		return SignedReport{}, err
	}
	return out, nil
}

// lastReport returns the number and digest of the newest report and when it
// was made. All three are zero when there is none.
func lastReport(ctx context.Context, db pg.DB) (number int64, digest [32]byte, at time.Time, err error) {
	var raw []byte
	err = db.QueryRow(ctx, selectLastReport).Scan(&number, &raw, &at)
	if errors.Is(err, pgx.ErrNoRows) {
		return 0, digest, time.Time{}, nil
	}
	if err != nil {
		return 0, digest, time.Time{}, fmt.Errorf("read the last verification report: %w", err)
	}
	copy(digest[:], raw)
	return number, digest, at, nil
}

// ReportDue reports whether the UTC day of now has no report yet.
func (r *Reporter) ReportDue(ctx context.Context, db pg.DB) (bool, error) {
	_, _, at, err := lastReport(ctx, db)
	return at.Before(r.now().UTC().Truncate(24 * time.Hour)), err
}

func reportDigest(body, signature []byte) [32]byte {
	return sha256.Sum256(bytes.Join([][]byte{body, signature}, nil))
}

func digestReason(digest [32]byte) string { return "sha256:" + hex.EncodeToString(digest[:]) }

// canonicalReport returns the one byte sequence that stands for r: RFC 8785,
// which sorts the members and leaves no optional space.
func canonicalReport(r VerificationReport) ([]byte, error) {
	raw, err := json.Marshal(r)
	if err != nil {
		return nil, fmt.Errorf("encode verification report: %w", err)
	}
	v := jsontext.Value(raw)
	if err := v.Canonicalize(); err != nil {
		return nil, fmt.Errorf("canonicalize verification report: %w", err)
	}
	return v, nil
}

// readReport returns the report in body if signature is one of keys' over
// exactly those bytes.
func readReport(keys audit.VerifyKeys, body []byte, keyID string, signature []byte) (VerificationReport, error) {
	key, ok := keys[keyID]
	if !ok {
		return VerificationReport{}, fmt.Errorf("no verification key is named %q", keyID)
	}
	if err := ed25519.VerifyWithOptions(key, body, signature, &ed25519.Options{Context: reportContext}); err != nil {
		return VerificationReport{}, errors.New("the signature does not match the report")
	}
	var r VerificationReport
	if err := json.Unmarshal(body, &r, json.RejectUnknownMembers(true)); err != nil {
		return VerificationReport{}, fmt.Errorf("read verification report: %w", err)
	}
	if r.Kind != reportKind || r.Version != 1 {
		return VerificationReport{}, errors.New("this is not a version 1 verification report")
	}
	again, err := canonicalReport(r)
	if err != nil {
		return VerificationReport{}, err
	}
	if !bytes.Equal(again, body) {
		return VerificationReport{}, errors.New("the report is not in canonical form")
	}
	return r, nil
}

// ReadReportFile checks a copy of a report against the signature file kept
// beside it. It needs no database.
func ReadReportFile(keys audit.VerifyKeys, body, signatureFile []byte) (VerificationReport, error) {
	keyID, encoded, ok := strings.Cut(strings.TrimSuffix(string(signatureFile), "\n"), " ")
	if !ok {
		return VerificationReport{}, errors.New("signature file: want a key name, a space and a signature")
	}
	signature, err := base64.RawURLEncoding.Strict().DecodeString(encoded)
	if err != nil {
		return VerificationReport{}, errors.New("signature file: the signature is not base64url")
	}
	return readReport(keys, body, keyID, signature)
}
```

On branch B also the report of a pass. On branch A leave this file out, and `Currency: v.Currency` in `listed`:

```go
// file: internal/ledger/report_pass.go

package ledger

import (
	"context"
	"fmt"
	"time"

	"github.com/jackc/pgx/v5"
)

const (
	selectReportedPass = `
		SELECT started_at, finished_at, variances
		FROM atlas_ledger.verification_passes
		WHERE pass_id = $1 AND finished_at IS NOT NULL`
	selectPieces = `
		SELECT piece_no, run_id, walk, started_at, rows_read, accounts_checked
		FROM atlas_ledger.verification_runs
		WHERE pass_id = $1
		ORDER BY piece_no`
	selectPassVariances = `
		SELECT v.kind, v.account_id, v.journal_id, coalesce(v.currency, '')
		FROM atlas_ledger.verification_runs r
		JOIN atlas_ledger.verification_variances v ON v.run_id = r.run_id
		WHERE r.pass_id = $1
		ORDER BY r.piece_no, v.kind, v.account_id, v.journal_id, v.currency
		LIMIT $2`
)

// ReportPass adds the report of a pass that has ended to the chain. It checks
// nothing again: it says what each piece recorded when it ran.
func (r *Reporter) ReportPass(ctx context.Context, tx pgx.Tx, pass PassID) (SignedReport, error) {
	body := VerificationReport{Method: "pieces", Basis: basisPieces, PassID: pass.String()}
	err := tx.QueryRow(ctx, selectReportedPass, pass).Scan(&body.StartedAt, &body.FinishedAt, &body.VariancesFound)
	if err != nil {
		return SignedReport{}, fmt.Errorf("load the pass to report: %w", err)
	}
	body.StartedAt, body.FinishedAt = body.StartedAt.UTC(), body.FinishedAt.UTC()
	rows, err := tx.Query(ctx, selectPieces, pass)
	if err != nil {
		return SignedReport{}, fmt.Errorf("list the pieces to report: %w", err)
	}
	var (
		piece    ReportPiece
		run      RunID
		at       time.Time
		accounts int64
	)
	_, err = pgx.ForEachRow(rows, []any{&piece.Number, &run, &piece.Walk, &at, &piece.RowsRead, &accounts}, func() error {
		piece.RunID, piece.At = run.String(), at.UTC()
		body.Pieces = append(body.Pieces, piece)
		body.Accounts += accounts
		switch piece.Walk {
		case "accounts":
			body.Postings += piece.RowsRead
		case "journals":
			body.Journals += piece.RowsRead
		}
		return nil
	})
	if err != nil {
		return SignedReport{}, fmt.Errorf("list the pieces to report: %w", err)
	}
	rows, err = tx.Query(ctx, selectPassVariances, pass, maxListed)
	if err != nil {
		return SignedReport{}, fmt.Errorf("list the variances to report: %w", err)
	}
	found, err := pgx.CollectRows(rows, scanVariance)
	if err != nil {
		return SignedReport{}, fmt.Errorf("list the variances to report: %w", err)
	}
	body.Variances = listed(found)
	return r.add(ctx, tx, body)
}
```

```go
// file: internal/ledger/chain.go

package ledger

import (
	"bytes"
	"context"
	"encoding/hex"
	"errors"
	"fmt"
	"time"

	"github.com/jackc/pgx/v5"

	"github.com/MichaelSeveen/atlas/internal/platform/audit"
	"github.com/MichaelSeveen/atlas/internal/platform/pg"
)

// ErrReportNotFound reports a number the chain does not hold.
var ErrReportNotFound = errors.New("ledger: no verification report has this number")

// Chain is what a check of all stored reports found.
type Chain struct {
	Reports int64     // checked and good, counted from the first
	Last    time.Time // when the last good one was made
	Digest  [32]byte  // of the last good one
	Break   string    // what is wrong with the one after it; empty when the chain is whole
}

const (
	selectReports = `
		SELECT report_no, created_at, body, key_id, signature, previous_sha256, sha256
		FROM atlas_ledger.verification_reports
		ORDER BY report_no`
	selectReport = `
		SELECT report_no, created_at, body, key_id, signature, previous_sha256, sha256
		FROM atlas_ledger.verification_reports
		WHERE report_no = $1`
)

// storedReport is a row of the chain as it is, whatever is wrong with it.
type storedReport struct {
	number           int64
	at               time.Time
	body             []byte
	keyID            string
	signature        []byte
	previous, digest []byte
}

func (s *storedReport) fields() []any {
	return []any{&s.number, &s.at, &s.body, &s.keyID, &s.signature, &s.previous, &s.digest}
}

// CheckReports walks the chain from the first report and stops at the first
// thing that does not fit. tx must be REPEATABLE READ: a report and its audit
// entry are then both seen or both not.
func CheckReports(ctx context.Context, tx pgx.Tx, keys audit.VerifyKeys) (Chain, error) {
	recorded, err := recordedDigests(ctx, tx)
	if err != nil {
		return Chain{}, err
	}
	rows, err := tx.Query(ctx, selectReports)
	if err != nil {
		return Chain{}, fmt.Errorf("read verification reports: %w", err)
	}
	defer rows.Close()
	var c Chain
	for rows.Next() {
		var s storedReport
		if err := rows.Scan(s.fields()...); err != nil {
			return Chain{}, fmt.Errorf("read verification reports: %w", err)
		}
		if c.Break = follows(s, c, keys, recorded); c.Break != "" {
			return c, nil
		}
		c.Reports, c.Last, c.Digest = s.number, s.at, [32]byte(s.digest)
		delete(recorded, digestReason(c.Digest))
	}
	if err := rows.Err(); err != nil {
		return Chain{}, fmt.Errorf("read verification reports: %w", err)
	}
	// An entry left over names a report that was here once.
	if len(recorded) > 0 {
		c.Break = fmt.Sprintf("the audit trail records %d reports that are not in the chain", len(recorded))
	}
	return c, nil
}

// follows says what is wrong with s as the report after c, or nothing.
func follows(s storedReport, c Chain, keys audit.VerifyKeys, recorded map[string]bool) string {
	digest := reportDigest(s.body, s.signature)
	if s.number != c.Reports+1 {
		return fmt.Sprintf("it is missing: the next one is number %d", s.number)
	}
	if !bytes.Equal(s.digest, digest[:]) {
		return "its digest is not that of its content"
	}
	if !bytes.Equal(s.previous, c.Digest[:]) {
		return "it does not name the digest of the report before it"
	}
	r, err := readReport(keys, s.body, s.keyID, s.signature)
	if err != nil {
		return err.Error()
	}
	if r.Number != s.number || r.PreviousSHA256 != hex.EncodeToString(s.previous) {
		return "what was signed names another place in the chain"
	}
	if !recorded[digestReason(digest)] {
		return "no audit entry records its digest"
	}
	return ""
}

// recordedDigests returns the reason of every audit entry about a report.
func recordedDigests(ctx context.Context, db pg.DB) (map[string]bool, error) {
	const page = 1000
	digests := map[string]bool{}
	q := audit.Query{Action: reportAction, Limit: page}
	for {
		entries, err := audit.List(ctx, db, q)
		if err != nil {
			return nil, err
		}
		for _, e := range entries {
			digests[e.Reason] = true
		}
		if len(entries) < page {
			return digests, nil
		}
		q.Before = entries[page-1].ID
	}
}

// FindReport returns a stored report, so that a copy can be given to somebody.
func FindReport(ctx context.Context, db pg.DB, keys audit.VerifyKeys, number int64) (SignedReport, error) {
	var s storedReport
	err := db.QueryRow(ctx, selectReport, number).Scan(s.fields()...)
	if errors.Is(err, pgx.ErrNoRows) {
		return SignedReport{}, ErrReportNotFound
	}
	if err != nil {
		return SignedReport{}, fmt.Errorf("read verification report: %w", err)
	}
	r, err := readReport(keys, s.body, s.keyID, s.signature)
	if err != nil {
		return SignedReport{}, err
	}
	return SignedReport{
		VerificationReport: r, Body: s.body, KeyID: s.keyID, Signature: s.signature,
		SHA256: reportDigest(s.body, s.signature),
	}, nil
}
```

```go
// file: cmd/worker/report.go

package main

import (
	"context"
	"encoding/hex"
	"fmt"
	"log/slog"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/MichaelSeveen/atlas/internal/ledger"
	"github.com/MichaelSeveen/atlas/internal/platform/pg"
)

// reportDaily adds a verification report to the chain when the UTC day has
// none yet. write is Reporter.ReportFull, or ReportPass for the pass that has
// just ended.
func reportDaily(ctx context.Context, pool *pgxpool.Pool, r *ledger.Reporter, log *slog.Logger,
	write func(context.Context, pgx.Tx) (ledger.SignedReport, error),
) error {
	due, err := r.ReportDue(ctx, pool)
	if err != nil || !due {
		return err
	}
	var (
		made ledger.SignedReport
		mine bool
	)
	err = pg.InTx(ctx, pool, func(tx pgx.Tx) error {
		// It must come before the transaction's first query.
		if _, err := tx.Exec(ctx, `SET TRANSACTION ISOLATION LEVEL REPEATABLE READ`); err != nil {
			return fmt.Errorf("take one snapshot: %w", err)
		}
		if err := tx.QueryRow(ctx, `SELECT pg_try_advisory_xact_lock($1)`, verifyLock).Scan(&mine); err != nil {
			return fmt.Errorf("lock verification: %w", err)
		}
		if !mine {
			return nil
		}
		var err error
		made, err = write(ctx, tx)
		return err
	})
	if err != nil {
		return fmt.Errorf("report verification: %w", err)
	}
	if mine {
		// This line is a copy of the digest outside the database.
		log.InfoContext(ctx, "verification reported", "number", made.Number, "method", made.Method,
			"variances", made.VariancesFound, "report_sha256", hex.EncodeToString(made.SHA256[:]), "key", made.KeyID)
	}
	return nil
}
```

```go
// file: cmd/dbctl/report.go

package main

import (
	"context"
	"encoding/hex"
	"errors"
	"fmt"
	"io"
	"os"
	"strings"
	"time"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/MichaelSeveen/atlas/internal/ledger"
	"github.com/MichaelSeveen/atlas/internal/platform/audit"
	"github.com/MichaelSeveen/atlas/internal/platform/pg"
)

// maxFile bounds what is read from a report's file: more than any report has.
const maxFile = 8 << 20

// onOneSnapshot runs f in a REPEATABLE READ transaction as the worker's role.
func onOneSnapshot(ctx context.Context, worker *pgxpool.Pool, limit time.Duration, f func(pgx.Tx) error) error {
	return pg.InTx(ctx, worker, func(tx pgx.Tx) error {
		// It must come before the transaction's first query.
		if _, err := tx.Exec(ctx, `SET TRANSACTION ISOLATION LEVEL REPEATABLE READ`); err != nil {
			return fmt.Errorf("take one snapshot: %w", err)
		}
		if err := limitStatements(ctx, tx, limit); err != nil {
			return err
		}
		return f(tx)
	})
}

// reportFull verifies the whole ledger, adds the report of it to the chain and
// writes a copy to path, with its signature beside it. It fails after doing all
// of that when a variance was found: a bad result is reported as faithfully as
// a good one.
func reportFull(ctx context.Context, worker *pgxpool.Pool, r *ledger.Reporter, limit time.Duration, path string) error {
	var made ledger.SignedReport
	err := onOneSnapshot(ctx, worker, limit, func(tx pgx.Tx) error {
		var err error
		made, err = r.ReportFull(ctx, tx)
		return err
	})
	if err != nil {
		return err
	}
	if err := writeCopy(path, made); err != nil {
		return err
	}
	if made.VariancesFound > 0 {
		return fmt.Errorf("the ledger does not agree with its postings: %d variances, in %s", made.VariancesFound, path)
	}
	return nil
}

func writeCopy(path string, r ledger.SignedReport) error {
	if err := os.WriteFile(path, r.Body, 0o644); err != nil { //nolint:gosec // the report is meant to be read
		return err
	}
	return os.WriteFile(signaturePath(path), r.SignatureFile(), 0o644) //nolint:gosec // and so is its signature
}

func signaturePath(report string) string { return strings.TrimSuffix(report, ".json") + ".sig" }

// copyReport writes a copy of a report that is in the chain.
func copyReport(ctx context.Context, db pg.DB, keys audit.VerifyKeys, number int64, path string) error {
	r, err := ledger.FindReport(ctx, db, keys, number)
	if err != nil {
		return err
	}
	return writeCopy(path, r)
}

// checkReports walks the whole chain and prints the first thing that is wrong
// with it. It reports whether the chain is whole.
func checkReports(ctx context.Context, worker *pgxpool.Pool, keys audit.VerifyKeys, limit time.Duration, out io.Writer) (bool, error) {
	var c ledger.Chain
	err := onOneSnapshot(ctx, worker, limit, func(tx pgx.Tx) error {
		var err error
		c, err = ledger.CheckReports(ctx, tx, keys)
		return err
	})
	if err != nil {
		return false, err
	}
	if c.Reports > 0 {
		fmt.Fprintf(out, "reports 1 to %d are good; the last was made %s and has the digest %s\n",
			c.Reports, c.Last.UTC().Format(time.RFC3339), hex.EncodeToString(c.Digest[:]))
	}
	switch {
	case c.Break != "":
		fmt.Fprintf(out, "report %d: %s\n", c.Reports+1, c.Break)
		return false, nil
	case c.Reports == 0:
		fmt.Fprintln(out, "there is no report yet")
	}
	return true, nil
}

// checkFiles checks a copy of a report against its signature and prints what
// it says. It opens no database.
func checkFiles(w io.Writer, keys audit.VerifyKeys, report, signature string) error {
	body, err := readBounded(report)
	if err != nil {
		return err
	}
	sig, err := readBounded(signature)
	if err != nil {
		return err
	}
	r, err := ledger.ReadReportFile(keys, body, sig)
	if err != nil {
		return err
	}
	fmt.Fprintf(w, "signature: good\nreport: %d, after %s\nmethod: %s, %d pieces, %s to %s\n%s\n",
		r.Number, r.PreviousSHA256, r.Method, len(r.Pieces), r.StartedAt.Format(time.RFC3339), r.FinishedAt.Format(time.RFC3339), r.Basis)
	fmt.Fprintf(w, "covered: %d accounts, %d journals, %d postings\nvariances: %d\ndatabase: %s, newest migration %s (%s)\ncommit: %s\n",
		r.Accounts, r.Journals, r.Postings, r.VariancesFound, r.DatabaseSystemID, r.MigrationHead, r.MigrationSHA256, r.Commit)
	if r.VariancesFound > 0 {
		return errors.New("the report is genuine and says that the ledger did not agree with its postings")
	}
	return nil
}

// readBounded reads a file of at most maxFile bytes.
func readBounded(path string) ([]byte, error) {
	f, err := os.Open(path) //nolint:gosec // the path is the operator's own argument
	if err != nil {
		return nil, err
	}
	defer f.Close()
	b, err := io.ReadAll(io.LimitReader(f, maxFile+1))
	if err != nil {
		return nil, err
	}
	if len(b) > maxFile {
		return nil, fmt.Errorf("%s is larger than %d bytes", path, maxFile)
	}
	return b, nil
}
```

**Modify**

- `internal/platform/pg`: `NewestMigration(ctx, db) (name, sha256 string, err error)` returns the last row of the migration ledger with its digest in hex. Its statement is `SELECT name, encode(sha256, 'hex') FROM atlas_platform.schema_migrations ORDER BY name DESC LIMIT 1`.
- `cmd/worker/main.go`: after each tick of the verification loop, `reportDaily`. On branch A with `Reporter.ReportFull`: once a day the ledger is verified twice in a tick, and the second time is the report's. It has the role's 5 s for each statement like the first. On branch B only when the tick's `ended` is not zero, with a function that calls `ReportPass` for it. If a pass takes longer than a day, there is a report for each pass and not for each day. An error is logged and counted as `error`; the next tick tries again. The gauge `atlas.ledger.verify.last_report` is the Unix time of the newest report, read at start and after each one.
- `cmd/worker/config.go` has the key since P6-7. `ledger.NewReporter` is built from it at start with the revision of `debug.ReadBuildInfo`, and an error ends the process.
- `cmd/dbctl/main.go`, each as the worker's role, with the limit of P7-1:
  - `dbctl verify --report PATH` calls `reportFull`, then `VerifyHolds` as `dbctl verify` does. The report goes into the chain of the database that was verified, and a copy with its signature to `PATH`.
  - `dbctl reports verify` calls `checkReports`, prints how far the chain is good and the first break, and exits with 1 if there is one.
  - `dbctl reports write -number N -out PATH` calls `copyReport`.
  - `dbctl verify --check REPORT SIGNATURE` calls `checkFiles` and opens no database.
  - `dbctl verify` without a flag is unchanged.
- `cmd/dbctl/config.go`: P6-7 gave `dbctl` only `ATLAS_AUDIT_VERIFY_KEYS`. `--check` and `reports` read that. `--report` reads `ATLAS_AUDIT_SIGNING_KEY` and `ATLAS_AUDIT_SIGNING_KEY_ID` as well, with the parsers of `cmd/worker/config.go`; no other command asks for them.
- `cmd/drill/reconcile.go`: the list of commands gains `{"reports", "verify"}` after `{"audit", "verify", "--all"}`. So drills 3 and 7 check the restored chain.
- `internal/ledger/schema_test.go`: `TestSchemaConventions` lists eight triggers instead of six, and `sql.md` S-8 says "the ledger's eight immutability guards". `sql.md` §5, the row of `7238003`, ends with "or the day's report". `TestRolePrivileges` gains the grants.
- `docs/runbooks/LEDGER_VARIANCE.md` gains a condition: `last_report` older than two days, or on branch B than two passes. And a section, *The chain of reports*, with `dbctl reports verify`, the sentences of "What this gives" and those of "After a restore" below.

```yaml
# file: Taskfile.yml (added under tasks)
  ledger:reports:
    desc: Walk the chain of verification reports and name the first break.
    deps: [build]
    cmds:
      - bin/dbctl reports verify

  ledger:report:
    desc: Restore a small dataset into the drill server, verify it there, and write a copy of the signed report to tmp/report.
    cmds:
      - task: perf:data
        vars: { WALLETS: '200', POSTINGS: '20000' }
      - '{{.COMPOSE}} exec -T postgres sh /database/recovery/backup.sh'
      - '{{.COMPOSE}} --profile drill up --detach --force-recreate --wait postgres-drill'
      - '{{.COMPOSE}} --profile drill exec -T postgres-drill sh /recovery/verify-restore.sh'   # it waits until recovery has ended
      - mkdir -p tmp/report
      - task: ledger:report:write
      - bin/dbctl verify --check tmp/report/ledger-verification.json tmp/report/ledger-verification.sig
      - '{{.COMPOSE}} --profile drill stop postgres-drill'

  ledger:report:write:
    internal: true
    env:
      ATLAS_WORKER_DATABASE_URL: '{{.ATLAS_WORKER_DATABASE_URL | replace ":15432/" ":35432/"}}'
    cmds:
      - bin/dbctl verify --report tmp/report/ledger-verification.json
      - bin/dbctl reports verify
```

**The workflow makes a copy for people outside.** It is a convenience: the record is the chain. `.github/workflows/scheduled.yml` gains one job, between `drill` and `fuzz`:

```yaml
  ledger-report:
    # An attestation says "made by this workflow on main". A run on another branch must not make one.
    if: github.event_name != 'push' && github.ref == 'refs/heads/main'
    runs-on: ubuntu-24.04
    timeout-minutes: 30
    permissions:
      contents: read
      id-token: write       # the identity the attestation is signed with
      attestations: write
    steps:
      - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1
        with:
          persist-credentials: false
      - uses: actions/setup-go@d8cbb8045d7f43706b9177cceb36c1f91a6644d5 # v7.1.0
        with: { go-version-file: go.mod }
      - run: go tool -modfile=tools/task/go.mod task ledger:report
      - uses: actions/attest@1e69f48acb82d1966a394da916b4c1698aa569d6 # v4.2.2
        with:
          subject-path: |
            tmp/report/ledger-verification.json
            tmp/report/ledger-verification.sig
      - uses: actions/upload-artifact@cf430e030ddbb5b0abf93d22962f4752f3646cd9 # v7.0.2
        with:
          name: ledger-verification
          path: tmp/report/
          if-no-files-found: error
          retention-days: 90
```

and the `report` job changes in two places: `needs` gains `ledger-report`, and its first `jq` line takes only what really failed, because this job is skipped on a branch:

```yaml
          failed=$(jq -r 'to_entries[] | select(.value.result != "success" and .value.result != "skipped") | .key' <<<"$NEEDS" | paste -sd ' ' -)
```

The four commits are the ones the workflows pin today. If Dependabot has moved one, use the newer one the other workflows have.

**Checking it, by anyone:**

```sh
gh run download --repo MichaelSeveen/atlas --name ledger-verification
gh attestation verify ledger-verification.json --repo MichaelSeveen/atlas \
  --signer-workflow MichaelSeveen/atlas/.github/workflows/scheduled.yml
go tool -modfile=tools/task/go.mod task build
bin/dbctl verify --check ledger-verification.json ledger-verification.sig
```

**What this gives and what it does not.** The chain is evidence of tampering. It is not protection from it. A report that is changed, removed, put in another place or added later is named by `dbctl reports verify`, as long as the one who did it does not also hold the signing key. It stops nobody: a superuser of the database can delete every row, and the reports are then gone. PostgreSQL has no way to refuse its superuser, and no immutable store is claimed. Three more limits:

- Whoever can delete the newest report *and* its audit entry before that day's manifest is sealed leaves a chain that is whole and one shorter. What shows it is the digest in the worker's log line `verification reported`, or a copy somebody kept.
- The key in the repository is a development key that anyone can read. There a signature shows that the mechanism works and nothing about who signed. For the copy of the workflow the attestation carries the proof: it is made with GitHub's identity for the run, is entered in a public log, and proves that these bytes came out of this workflow at this commit. The artifact ends after 90 days; the attestation stays, and a copy that somebody kept can be checked against it.
- The workflow's report speaks of a synthetic dataset made minutes earlier, not of an institution's books.

**After a restore** the chain is whole and ends earlier. The reports of the lost interval are gone, and so are their audit entries, so `reports verify` finds nothing wrong with what is left. The next report takes the number the first lost one had and names the last one that was restored. Two different reports with one number then exist: the new one in the database, the old one in the log line and in any copy. That is how a restore shows, and it is no forgery. The operator compares the last digest `reports verify` prints with the newest `verification reported` in the log before the loss, and writes the difference into the record of the restore.

**Tests first**

46. `TestReportRoundTrips` — a report with two variances is signed, checked, and equal to what was signed; its bytes are canonical: `accounts` is the first member and there is no space outside a string.
47. `TestAlteredReportIsRefused` — one flipped byte; one space added; the signature of another report; a key name that is not listed; a plain Ed25519 signature by the right key without the context; an audit manifest's signature: each is refused. `NewReporter` with a seed whose public half `ATLAS_AUDIT_VERIFY_KEYS` does not list under its identifier is an error.
48. `TestReportCoversWhatItCounts` (`pgtest`) — while four goroutines post transfers, ten full reports: in each, `postings` is twice `journals`, and there is no variance.
49. `TestReportOfADamagedLedgerIsSignedAndFails` — a tampered balance: the report is in the chain, both files exist and check as genuine, the variance is in it, the account is frozen, and `--report` and `--check` both exit with 1.
50. `TestCheckNeedsNoDatabase` — `--check` with every database variable unset succeeds.
51. `TestEachBreakInTheChainIsNamed` — a chain of three reports, whole. Then one change at a time, as the owner with the triggers disabled, undone before the next:

| Change | `Reports` | `Break` |
|---|---|---|
| none | 3 | empty |
| report 2 removed | 1 | `it is missing: the next one is number 3` |
| report 1 removed | 0 | `it is missing: the next one is number 2` |
| report 3 removed | 2 | `the audit trail records 1 reports that are not in the chain` |
| one byte of report 2's body changed, `sha256` computed anew | 1 | `the signature does not match the report` |
| reports 2 and 3 exchange their numbers | 1 | `it does not name the digest of the report before it` |
| the audit entry of report 2 removed | 1 | `no audit entry records its digest` |

52. `TestOnlyTheWorkerAddsAReport` — as `atlas_api`: `INSERT`, `SELECT` and `append_report` are `42501`. As `atlas_worker`: `INSERT`, `UPDATE`, `DELETE` and `TRUNCATE` are `42501`. As the owner: `UPDATE`, `DELETE` and `TRUNCATE` are refused by the triggers. A row the worker's role adds with `append_report` and a signature of 64 zero bytes is stored, and `CheckReports` names it: `the signature does not match the report`.
53. `TestAReportMustFollowTheLastOne` — `append_report` with number 5 after 3, with number 3 again, and with number 4 and another previous digest: `AL001` each time, and three rows. Two transactions that both add number 4: one commits, the other gets a unique violation.
54. `TestTheDaysManifestCoversTheReport` — a report, then the day is sealed (P6-7) with a clock one day later. The report's row and its audit entry are both deleted as the owner: `CheckReports` finds the chain whole and one shorter, and `audit.VerifyDay` names the missing entry.
55. `TestOneReportADay` (in `cmd/worker`) — with a clock at 23:59 UTC, two ticks: one report. At 00:01: a second. While another connection holds `7238003`: none, and no error.
56. `TestAReportOfAPassSaysItIsInPieces` (branch B) — the ledger of P7-3's tests, one pass of nine pieces: `method` is `pieces`, there is no `run_id`, `pieces` has nine members with the walks and rows of test 24, `postings` is `"4006"`, `journals` is `"2003"`, and `basis` contains "there is no instant at which the whole ledger was checked". A pass that is still open is an error and no row.
57. `TestARestoredChainGoesOnFromItsEnd` — three reports; the last two and their audit entries are deleted, as a restore would leave it; the chain is whole with `Reports` 1. The next report has number 2, names report 1, and its digest is not the one the lost number 2 had. This is a limit written down as a test.

**Steps**

1. The migration with tests 52 and 53. 2. `report.go` and `chain.go`, tests 46 to 48, 51, 54 and 57; on branch B `report_pass.go` with test 56. 3. The worker, test 55. 4. The commands, tests 49 and 50. 5. The tasks, run locally; drills 3 and 7 once more. 6. The workflow. Push the branch: the job is skipped there, and the pull request says so. After the merge, start the workflow once by hand (`gh workflow run scheduled.yml`) and check its artifact with the four commands above. Write the run's address in `STATUS.md`.

**Accept** `task check`; `task test:db`; `task ledger:report`; `task drill:restore`; a worker that ran for one tick, then `task ledger:reports` says "reports 1 to 1 are good"; after the merge, the commands above.

**Do not** put a private key into a repository secret for this, sign with a key made in the job, attest on a push or a pull request, or commit a report to the repository. Do not add amounts, owners or wallet identifiers to the report. Do not repair a broken chain, renumber it or begin a new one: a break stays, and is explained in the record of the incident. Do not call the chain immutable, tamper-proof or a protection anywhere.

**Commit** `ledger: a chain of signed verification reports`

---

## P7-6 · The write-up

**Goal** A stranger reads one page, sees what is claimed, runs the command beside a claim and gets the same result. A test fails when the page names evidence that does not exist.

**Needs** P7-1 to P7-5.

**Step 1 is a pull request of its own: the house-rule change** (`DECISIONS.md` 2.7). It is merged before anything else here is begun. `testing.md` §6 lists three purposes for which a test may read a repository file, and this slice needs a fourth: "to hold that every public claim in the README names a test or a task that exists (`TestEveryClaimNamesExistingEvidence`)". The reason, for that pull request: the README is what people outside read, nothing else fails when a named test is renamed, and the test compares names with declarations, not prose with prose. The owner has approved it (`DECISIONS.md` 3.19, D-46).

**Read first** PHASE-13; `docs/atlas-prd/06-governance/CLAIMS_LEDGER.csv`; `DECISIONS.md` 1.1 to 1.5; [TESTING-AND-CI](../TESTING-AND-CI.md) §12; `README.md`; the "Not in" table of every product document.

**Contract first** Nothing.

**Create / Modify**

- `README.md`: *Status* is rewritten to what exists; after *Quick start* come **What is proven** and **What is not claimed**.
- `docs/engineering/PERFORMANCE.md`: finished.
- `docs/engineering/DEMO.md`, `docs/engineering/SECURITY-COVERAGE.md`.
- `internal/claims_test.go`.
- [TESTING-AND-CI](../TESTING-AND-CI.md) §12: its table is replaced by a sentence that points to the README, so there is one.
- `docs/engineering/STATUS.md`: the section **Measured** of P3-6 moves to `PERFORMANCE.md` as the first measurement; a link stays.

**What is proven.** One table with exactly this header, and at least the rows below. `Evidence` holds names in backticks and nothing else that is in backticks: a top-level test, or `task <name>`. `Last verified` is the day the evidence last passed for the author, as a date.

```markdown
| Claim | Evidence | Scope | Last verified | Limitation |
|---|---|---|---|---|
| The database refuses an unbalanced, malformed or altered ledger entry, whoever writes it | `TestDatabaseRefusesMalformedJournals`, `TestPostedRowsCannotChangeEvenForTheOwner`, `TestApplicationRolesCannotWriteLedgerTables` | every journal type | <date> | a superuser can disable a trigger; verification then finds the change |
| Balances always follow from the postings | `TestRandomHistoryMatchesModelProperty`, `TestVerifyFindsEachKindOfTampering` | random histories against a model kept in the test | <date> | random is not exhaustive |
| Money cannot be spent twice at the same time | `TestConcurrentDebitsNeverOverdraw`, `TestConcurrentTransfersCannotSpendTheSameMoney` | one PostgreSQL server | <date> | nothing is claimed for more than one server |
| A repeated request has one effect | `TestSameKeySentConcurrentlyCreatesOneTransfer`, `task drill:api-killed` | requests repeated with their key within 24 hours | <date> | a later repeat is a new request |
| A worker that dies at any step leaves one payout and one journal | `TestAWorkerThatDiesAnywhereSendsOnce`, `task drill:worker-killed` | nine named points | <date> | a crash between two of the points is not simulated |
| A payout with an unknown outcome is ended only by evidence | `TestATimeoutIsNotAFailure`, `TestInquiriesSlowDownAndNeverStop`, `task drill:worker-killed` | the simulator's behaviours | <date> | the provider is a simulator written for this project |
| The database can be restored to a chosen instant and the books agree | `task db:drill`, `task drill:restore` | a base backup and the archived log on one machine | <date> | up to a minute of accepted commands can be lost. Creating payouts is refused after a restore until two people have compared the lost interval with the provider's evidence. A client that sends a lost payout again after that is paid twice. Backups are not encrypted |
| Transfers go on without Redis, and the limiter still refuses | `task drill:redis` | one API process | <date> | with several processes each has its own allowance |
| When PostgreSQL restarts, no accepted transfer is lost | `task drill:postgres-restart` | 20 transfers a second, one kill | <date> | clients must repeat after a 503 |
| Nobody learns that another organization's wallet or transfer exists | `TestOthersResourcesLookLikeMissingOnes` | every operation that takes an identifier | <date> | response times are not compared |
| Every operation behaves as the published contract says | `TestRoutesMatchContract`, `TestEveryOperationAnswersItsHappyPath` | the OpenAPI document of this revision | <date> | |
| Throughput and latency under a constant arrival rate | `task perf:mixed`, `task perf:transfers-disjoint` | numbers, machine and dataset in PERFORMANCE.md | <date> | generator, database and API share one machine |
| The whole ledger is verified again and again without a person starting it | `TestAPassCoversEverythingOnce`, `TestAnInterruptedPassSkipsNothing`, `TestAVarianceBehindTheCursorIsFoundByTheNextPass` | in pieces, each on one snapshot; the size and duration of a pass in PERFORMANCE.md | <date> | there is no instant at which the whole ledger was checked; damage to a part already checked is found by the next pass |
| Changing or removing a stored verification report shows | `TestEachBreakInTheChainIsNamed`, `TestTheDaysManifestCoversTheReport` | one signed report a day | <date> | this is evidence of tampering and not protection from it: a superuser can delete the reports; the newest one can be removed without a trace in the database until its day is sealed; a restore loses the reports of the lost interval |
| A verification report can be checked without the database | `task ledger:report`, `TestAlteredReportIsRefused` | weekly, on a synthetic dataset | <date> | the copy in the repository's workflow is signed with a development key, and the attestation carries the proof; GitHub keeps it for 90 days |
```

If P7-3 took branch A, the row about pieces reads "The whole ledger is verified every fifteen minutes", with `TestVerificationRunsOnEachTick` and `TestVerifyFindsEachKindOfTampering`, and its limitation is that a run which exceeds 5 s checks nothing. A limitation may not be empty; for the contract row write what the test does not compare. Add a row for each thing P4, P5 and P6 prove that a reader would ask about, with these tests: account numbers at rest (`TestABeneficiaryIsSavedSealed`, `TestAnAccountNumberNeverComesBack`), settlement lines that arrive twice (`TestADepositIsCreditedOnceHoweverOftenItArrives`), freezing (`TestFreezeRacesATransfer`, `TestTwoPeopleEndAFreeze`), reversal by two people (`TestReversalNeedsTwoPeopleAndRestoresBothBalances`), statements whose three formats agree (`TestTheThreeFormatsAgree`), audit records that cannot be altered unseen once their day is sealed (`TestEachKindOfTamperingIsFound`, `TestNobodyCanChangeAManifest`), and money that moved without its approval or its payout (`TestAReversalWithoutAnApprovalOpensACase`, `TestAHoldWithoutAPayoutOpensACase`). A claim whose evidence did not pass on the commit is removed, not softened.

**What is not claimed**, as a list. The words of the PRD's forbidden list do not appear in it either: say what is missing, not which slogan is untrue.

- No real money, bank, card, identity document or provider. The provider is a simulator.
- No compliance with, or certification against, any standard. No independent review and no penetration test.
- Not ready for production: one maintainer, one server of each kind, no failover, no on-call, no alert with a tested receiver.
- No availability figure, and no service level. The PRD's targets are printed beside our measurements and promise nothing.
- Performance numbers are of one developer machine that also ran the load generator.
- Backups are not encrypted, not scheduled and not off the machine. Objects (settlement files and statements) are not in the database backup.
- A restore can lose up to a minute of accepted commands. Creating payouts is refused after a restore until two people have compared the lost interval with the provider's evidence. A client that sends a lost payout again after that is paid twice.
- The scheduled verification checks the ledger in pieces, each on a snapshot of its own. There is no instant at which the whole ledger was checked. Damage to a part that was already checked is found by the next pass. (Leave this line out if P7-3 took branch A.)
- Verification reports are signed and chained in the database. That is evidence of tampering and not protection from it. They are not stored immutably.
- Every "Not in" row of P1 to P7, one line each, grouped as: customers and KYC; merchants' payments; webhooks and callbacks; risk rules, limit tiers and velocity; reconciliation workflow; notifications and events; hosting.

**The test**

```go
// file: internal/claims_test.go

package internal

import (
	"go/ast"
	"go/parser"
	"go/token"
	"io/fs"
	"os"
	"path/filepath"
	"regexp"
	"strings"
	"testing"
	"time"
)

// claim is one row of the README's table "What is proven".
type claim struct {
	text, evidence, scope, verified, limitation string
}

const claimHeader = "| Claim | Evidence | Scope | Last verified | Limitation |"

// claims returns the rows of the one table that has claimHeader.
func claims(t *testing.T, readme string) []claim {
	t.Helper()
	_, after, found := strings.Cut(readme, claimHeader+"\n")
	if !found {
		t.Fatalf("README.md has no table headed %q", claimHeader)
	}
	var out []claim
	for i, line := range strings.Split(after, "\n") {
		if !strings.HasPrefix(line, "|") {
			break
		}
		if i == 0 {
			continue // the rule under the header
		}
		cells := strings.Split(strings.Trim(line, "|"), "|")
		if len(cells) != 5 {
			t.Errorf("claim row has %d cells, want 5: %s", len(cells), line)
			continue
		}
		for j := range cells {
			cells[j] = strings.TrimSpace(cells[j])
			if cells[j] == "" {
				t.Errorf("claim row has an empty cell %d: %s", j+1, line)
			}
		}
		out = append(out, claim{cells[0], cells[1], cells[2], cells[3], cells[4]})
	}
	return out
}

// testNames returns the name of every top-level test, fuzz target and
// benchmark under the module's Go directories.
func testNames(t *testing.T, root string) map[string]bool {
	t.Helper()
	names := map[string]bool{}
	for _, dir := range []string{"cmd", "db", "internal"} {
		err := filepath.WalkDir(filepath.Join(root, dir), func(path string, d fs.DirEntry, err error) error {
			if err != nil || d.IsDir() || !strings.HasSuffix(path, "_test.go") {
				return err
			}
			file, err := parser.ParseFile(token.NewFileSet(), path, nil, parser.SkipObjectResolution)
			if err != nil {
				return err
			}
			for _, decl := range file.Decls {
				if f, ok := decl.(*ast.FuncDecl); ok && f.Recv == nil {
					names[f.Name.Name] = true
				}
			}
			return nil
		})
		if err != nil {
			t.Fatal(err)
		}
	}
	return names
}

var (
	quoted   = regexp.MustCompile("`([^`]+)`")
	goTest   = regexp.MustCompile(`^(Test|Fuzz|Benchmark)[A-Z]\w*$`)
	taskCall = regexp.MustCompile(`^task ([a-z][a-z0-9:-]*)( |$)`)
	taskName = regexp.MustCompile(`(?m)^  ([a-z][a-z0-9:-]*):$`)
)

// overstated are the phrases PHASE-13 forbids, and nothing measured here could
// support one of them.
var overstated = []string{"bank-grade", "unhackable", "exactly once", "exactly-once", "infinitely scalable", "fully compliant"}

func TestEveryClaimNamesExistingEvidence(t *testing.T) {
	const root = ".."
	readme := read(t, filepath.Join(root, "README.md"))
	_, tasksSection, found := strings.Cut(read(t, filepath.Join(root, "Taskfile.yml")), "\ntasks:\n")
	if !found {
		t.Fatal("Taskfile.yml has no tasks")
	}
	tasks := map[string]bool{}
	for _, m := range taskName.FindAllStringSubmatch(tasksSection, -1) {
		tasks[m[1]] = true
	}
	tests := testNames(t, root)

	rows := claims(t, readme)
	if len(rows) < 10 {
		t.Errorf("the README makes %d claims: the table was not read whole", len(rows))
	}
	for _, c := range rows {
		names := quoted.FindAllStringSubmatch(c.evidence, -1)
		if len(names) == 0 {
			t.Errorf("claim %q names no evidence", c.text)
		}
		for _, m := range names {
			name := m[1]
			switch call := taskCall.FindStringSubmatch(name); {
			case goTest.MatchString(name) && !tests[name]:
				t.Errorf("claim %q: no test %s exists", c.text, name)
			case call != nil && !tasks[call[1]]:
				t.Errorf("claim %q: no task %s exists", c.text, call[1])
			case call == nil && !goTest.MatchString(name):
				t.Errorf("claim %q: %q is neither a test nor a task", c.text, name)
			}
		}
		if _, err := time.Parse(time.DateOnly, c.verified); err != nil {
			t.Errorf("claim %q: last verified %q is not a date", c.text, c.verified)
		}
	}
	// The security table names tests too, and a name in it must be as real.
	for _, m := range quoted.FindAllStringSubmatch(read(t, filepath.Join(root, "docs", "engineering", "SECURITY-COVERAGE.md")), -1) {
		if goTest.MatchString(m[1]) && !tests[m[1]] {
			t.Errorf("SECURITY-COVERAGE.md: no test %s exists", m[1])
		}
	}
	for _, phrase := range overstated {
		if strings.Contains(strings.ToLower(readme), phrase) {
			t.Errorf("README.md says %q", phrase)
		}
	}
}

func read(t *testing.T, path string) string {
	t.Helper()
	b, err := os.ReadFile(path)
	if err != nil {
		t.Fatal(err)
	}
	return strings.ReplaceAll(string(b), "\r\n", "\n")
}
```

It proves that the evidence exists, not that it passed: that is what `check` and `test` are for, and what `Last verified` says of a task that CI does not run.

**`PERFORMANCE.md`** Check that every cell of every table has a number with its command and commit, or "not run" with the reason. Beside each of the PRD's targets write the measured value; where it was missed, say so in the same row, and name what ran out first and what would be done next (the PRD's "documented bottleneck and next trigger").

**`DEMO.md`** Fifteen minutes on the local stack. For each step: what to click or run, what to look at, which claim it shows.

| Minute | Step |
|---|---|
| 0 | `task up`, `task run:simulator`, `task run:worker`, `task run:api`, `task run:web`, all started before the demo. Say: everything here is synthetic |
| 1 | sign in as the seeded customer; both wallets (P2-2) |
| 2 | send money to the merchant: the masked name, the receipt; press Send twice (P3-5). An amount under NGN 500,000.00 needs no step-up (P3-1) |
| 4 | save a bank account, which needs a step-up: its mask, the 24 hours it has to wait. Pay to the one `dbctl seed` saved, with another step-up: quote, fee, status (P4-7) |
| 6 | a payout of an amount the simulator accepts and never answers: *outcome unknown*, then completed by an inquiry |
| 8 | as the finance operator: the settlement file, its batch, the exception, the suspense item (P5-5) |
| 10 | as the operator: search for the transfer with a purpose, freeze the wallet, a refused transfer, a second person unfreezes (P6-9) |
| 12 | `task drill:api-killed` in a terminal |
| 14 | `dbctl verify`; then change a balance row as the superuser and run it again: the variance, the frozen account. `task down` afterwards |

`dbctl seed` saves one bank account of the development customer that has cooled off already (`payout.Seed`, P4-7). `run:simulator` is P4-5's task.

**`SECURITY-COVERAGE.md`** One table: *Risk or requirement*, *What Atlas does*, *Tests*, *Gap*. It begins with one sentence: this maps tests to published lists; it is not an assessment. The rows and their first tests; add the names P4 to P6 gave theirs:

| Risk or requirement | Tests | Gap |
|---|---|---|
| API1 Broken object level authorization | `TestOthersResourcesLookLikeMissingOnes`, `TestAUserCannotSeeOrRevokeAnotherUsersSession` | response times are not compared |
| API2 Broken authentication | `TestRevokedSessionIsRefusedOnTheNextRequest`, `TestSessionEndsAtItsIdleAndAbsoluteLimits`, `TestSignInRotatesTheSession`, `TestUnknownKeyAndWrongSecretAreIndistinguishable` | the provider's own defences are Keycloak's |
| API3 Broken object property level authorization | `TestEveryOperationWithABodyIsStrict`, `TestSecretIsShownOnceAndRedactedOnReplay` | |
| API4 Unrestricted resource consumption | `TestKeyRequestsAreLimitedBeforeTheKeyIsLookedUp`, `task drill:slow-clients`, `task drill:pool` | a signed-in session has no rate limit |
| API5 Broken function level authorization | `TestRolePermissionMatrix`, `TestEveryPermissionHasARule`, `TestEveryProtectedOperationRefusesAnAnonymousCaller` | |
| API6 Unrestricted access to sensitive business flows | `TestDailyLimitIsARollingWindow`, `TestANewBeneficiaryCannotBePaidForADay`, `TestPayoutLimitCountsWhatIsNotGivenBack` | no velocity or risk rules |
| API7 Server side request forgery | none: no request carries an address the server calls | |
| API8 Security misconfiguration | `TestDiagnosticsAreRefusedInProduction`, `TestFailpointsAreRefusedInProduction`, the CORS, CSP and header tests of R3 and R5 | nothing is deployed, so no deployment is tested |
| API9 Improper inventory management | `TestRoutesMatchContract` | |
| API10 Unsafe consumption of APIs | `TestAnAnswerAboutSomethingElseProvesNothing`, `TestAnAnswerIsReadWithinItsBounds`, `TestEveryScenarioEndsAsItsTableSays` | one provider |
| ASVS: sessions and cookies | `TestStateChangingRequestWithoutCSRFIs403`, `TestCSRFTokenIsBoundToSessionAndRotation`, `TestReturnToMustMatchExactly` | |
| ASVS: access control for privileged actions | `TestSecurityRevocationNeedsWorkforcePurposeAndStepUp`, `TestTheMakerCannotCheck`, `TestFreezeFollowsRolePurposeAndStepUp` | |
| ASVS: cryptography at rest | `TestASealOpensOnlyForItsBeneficiary`, `TestResealMovesEveryNumberToTheNewestKey`, `TestTheAPIHoldsNoKeyThatOpensAnAccountNumber`, `TestRequestHashIsKeyed` | two key sets in configuration (the API seals, the worker opens), no key service; whoever takes over the API can guess a number with the digest key (P4 §3) |
| ASVS: logging | `TestDeniedReadIsAuditedOnce`, `TestPayoutLogsCarryNoSecret`, `TestEachKindOfTamperingIsFound`, `TestNobodyCanChangeAManifest` | the newest day is protected by grants alone until it is sealed |
| ASVS: input and files | `TestParseRefusesWhatIsOverALimit`, `TestARejectionNamesItsReasonAndLine`, `TestContentOtherThanRegisteredIsRejected`; `task fuzz` | |
| Supply chain | `task vuln`; the image scan, SBOM and attestation of the workflows | no reproducible build |

Findings (SEV-008): an issue labelled `security` in the repository, or the private route of `SECURITY.md`. The page links the label and states no count.

**Tests first**

58. `TestEveryClaimNamesExistingEvidence` — above. Before the README is written it fails with "README.md has no table headed". Prove that it bites: rename one named test on a scratch branch and paste the failure into the pull request.

**Steps**

1. **The house-rule pull request**, alone, and merged. 2. Test 58, failing. 3. `SECURITY-COVERAGE.md`: for each row, open the test and read what it asserts before naming it. 4. The README. Run every named task once more on this commit and write that day into `Last verified`. 5. `PERFORMANCE.md`. 6. `DEMO.md`: follow it with a clock, on an empty stack, and correct it. 7. Ask someone who has not worked on the page, or a fresh agent session with only the clone, to run three of the claims from the README alone; fix what they could not find.

**Accept** `task check`; `task test:db`; `task e2e`; `task contracts`; every relative link in the four pages opens a file.

**Do not** state a number in the README: it links to `PERFORMANCE.md`. Do not copy a claim from `CLAIMS_LEDGER.csv` that has no test. Do not write "secure", "scalable" or "enterprise" about Atlas anywhere. Do not add badges for things no workflow checks. Do not record a demo with anything but the seeded personas on the screen.

**Commit** `docs: every claim names the command that shows it`

---

## 3. Risks, named

- **Everything runs on one machine.** The generator, the API, the worker, PostgreSQL and the simulator share processors and one disk, and PostgreSQL has 320 MB. The numbers compare workloads and find what runs out first. They do not predict a deployment. A second machine for the generator is the first thing to change, and needs only another `ATLAS_HTTP_ADDR`.
- **A way to mint sessions exists in the repository.** `MintForLoadTest` makes a session for anyone. It is reachable only from `dbctl`, which refuses outside `local` and `test` and needs the API's database password and the session keys: whoever holds those can write a session row without it. `tmp/loadtest-people.json` holds live cookies for minutes. It is ignored by git, readable by its owner alone except on Windows, and useless against any other stack.
- **A failpoint is compiled into the shipped program.** One atomic load for each command. If an operator could set the environment of a production process they could stop it anyway; the setting is refused there all the same.
- **The diagnostics listener has no authentication.** It is on loopback, off by default, and refused outside `local` and `test`. A profile can hold fragments of memory, which on this stack are synthetic.
- **The dataset is not a history anybody lived.** Its transfers have journals and no rows in `atlas_transfer`, amounts are small and regular, and nothing was ever reversed. The ledger's cost depends on the number and spread of postings, which is what it reproduces. A list of transfers over a long history is measured only by what the runs themselves create.
- **A crash between two named points is not simulated.** The points are the boundaries of transactions and calls. If someone adds a step to a handler without a point, no drill covers it. The table in P7-4 is the list to compare with.
- **A pass is not an instant** (P7-3, branch B). Its pieces see the ledger at different moments. Each account and each journal is proven, and zero-sum over all balances once at the end, but never all of it together. Damage behind the cursor waits for the next pass, and how long that is depends on the disk: `proven_since` is the number to look at, not the interval of the worker.
- **PostgreSQL misjudges ranges of identifiers** (P7-3, branch B). It takes a narrow range of `uuid` for one row. `verify_piece` therefore forbids nested loops for itself. Whoever edits it runs it again at ten million postings: at 50,000 the wrong plan looks fast.
- **The chain of reports is evidence and not protection** (P7-5). Whoever holds the signing key and owns the database can write it anew from the first report, audit entries and manifests included. The worker holds the key and can only append. Only a digest kept elsewhere, in the log or in a copy, contradicts such a chain.
- **Shards make a position a sum** (P7-2, branch B). Anyone who reads `provider_payable` as one row, in a report or by hand, is wrong from that day. `git grep provider_payable` before the change, and read every result.
- **The size estimate for a hundred million postings is a multiplication.** It was taken from a table two thousand times smaller. Watch the disk during the ten million and correct the figure before going on. Where 141 GB are not free the size is not run, and nothing is then known about it: neither that a verification of it ends nor how long it takes.
- **A restore can still lead to a second payment** (P7-4, drills 3 and 7). Creating payouts is refused after a restore until two people have compared the lost interval with the provider's evidence. A client that sends a lost payout again after that is paid twice. The window is the unarchived log. Closing it needs a synchronous copy of the log on a second machine, which this project does not have and does not claim. And the pause begins with a command that a person runs: a restored system started without `recheck-payouts` pays at once.
- **Names in the claim table are checked, results are not.** A task that CI does not run can rot while its name still exists. `Last verified` is the only sign of it, and a date older than the last change to what it covers is a claim to run again.

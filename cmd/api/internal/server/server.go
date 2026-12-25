// Package server implements the Atlas HTTP API and identity BFF boundary.
package server

import (
	"context"
	"crypto/rand"
	"errors"
	"io"
	"regexp"
	"sync"
	"time"

	metricapi "go.opentelemetry.io/otel/metric"
	"go.opentelemetry.io/otel/propagation"
	traceapi "go.opentelemetry.io/otel/trace"

	"github.com/MichaelSeveen/atlas/internal/identity"
	"github.com/MichaelSeveen/atlas/internal/operations"
	"github.com/MichaelSeveen/atlas/internal/platform/clock"
	"github.com/MichaelSeveen/atlas/internal/platform/correlation"
	"github.com/MichaelSeveen/atlas/internal/platform/identifier"
	"github.com/MichaelSeveen/atlas/internal/platform/logging"
)

const ContractVersion = "2026-07-20"

var sourceRevisionPattern = regexp.MustCompile(`^(development|[0-9a-f]{7,64})$`)

type BuildInfo struct {
	SourceRevision  string
	ContractVersion string
	BuildTime       time.Time
}

type ReadinessState struct {
	DependenciesReady bool
	MigrationsCurrent bool
}

func (s ReadinessState) Ready() bool {
	return s.DependenciesReady && s.MigrationsCurrent
}

type ReadinessChecker interface {
	Check(context.Context) ReadinessState
}

type ReadinessFunc func(context.Context) ReadinessState

func (f ReadinessFunc) Check(ctx context.Context) ReadinessState {
	return f(ctx)
}

type IDGenerator func(prefix string) (identifier.ID, error)

type Options struct {
	Build            BuildInfo
	Readiness        ReadinessChecker
	Clock            clock.Clock
	NewID            IDGenerator
	Entropy          io.Reader
	Tracer           traceapi.Tracer
	Meter            metricapi.Meter
	Propagator       propagation.TextMapPropagator
	Logs             logging.Recorder
	Identity         *identity.Service
	Approvals        *operations.Service
	WebOrigin        string
	CORS             CORSConfig
	MaxBodyBytes     int64
	ReadinessTimeout time.Duration
}

type App struct {
	build              BuildInfo
	readiness          ReadinessChecker
	clock              clock.Clock
	newID              IDGenerator
	entropy            io.Reader
	entropyMu          sync.Mutex
	tracer             traceapi.Tracer
	propagator         propagation.TextMapPropagator
	logs               logging.Recorder
	identity           *identity.Service
	approvals          *operations.Service
	webOrigin          string
	requestCounter     metricapi.Int64Counter
	requestDuration    metricapi.Float64Histogram
	identityCounter    metricapi.Int64Counter
	identityDuration   metricapi.Float64Histogram
	approvalCounter    metricapi.Int64Counter
	approvalDuration   metricapi.Float64Histogram
	approvalStatus     metricapi.Int64Counter
	approvalAge        metricapi.Float64Histogram
	approvalConflict   metricapi.Int64Counter
	approvalIntegrity  metricapi.Int64Counter
	credentialAuth     metricapi.Int64Counter
	credentialAnomaly  metricapi.Int64Counter
	credentialRate     metricapi.Int64Counter
	credentialFallback metricapi.Int64Counter
	cors               corsPolicy
	maxBodyBytes       int64
	readinessTimeout   time.Duration
	emergencyContext   correlation.Context
}

func New(options Options) (*App, error) {
	if !sourceRevisionPattern.MatchString(options.Build.SourceRevision) {
		return nil, errors.New("invalid source revision metadata")
	}
	if options.Build.ContractVersion != ContractVersion {
		return nil, errors.New("contract version does not match the canonical API")
	}
	if options.Build.BuildTime.IsZero() {
		return nil, errors.New("build time is required")
	}
	options.Build.BuildTime = options.Build.BuildTime.UTC()

	if options.Readiness == nil {
		return nil, errors.New("readiness checker is required")
	}
	if options.Identity != nil || options.Approvals != nil {
		if err := validateWebOrigin(options.WebOrigin); err != nil {
			return nil, err
		}
	}
	if options.Clock == nil {
		options.Clock = clock.System{}
	}
	if options.NewID == nil {
		options.NewID = identifier.New
	}
	if options.Entropy == nil {
		options.Entropy = rand.Reader
	}
	if options.Propagator == nil {
		options.Propagator = propagation.TraceContext{}
	}
	if options.Logs == nil {
		options.Logs = logging.Discard{}
	}
	if options.MaxBodyBytes == 0 {
		options.MaxBodyBytes = 1 << 20
	}
	if options.MaxBodyBytes < 1 || options.MaxBodyBytes > 8<<20 {
		return nil, errors.New("request body limit is outside the foundation policy")
	}
	if options.ReadinessTimeout == 0 {
		options.ReadinessTimeout = 2 * time.Second
	}
	if options.ReadinessTimeout < 10*time.Millisecond || options.ReadinessTimeout > 5*time.Second {
		return nil, errors.New("readiness timeout is outside the foundation policy")
	}
	cors, err := newCORSPolicy(options.CORS)
	if err != nil {
		return nil, err
	}

	emergencyRequestID, err := generatedID(options.NewID, "req")
	if err != nil {
		return nil, errors.New("request identifier generator is unavailable")
	}
	emergencyCorrelationID, err := generatedID(options.NewID, "cor")
	if err != nil {
		return nil, errors.New("correlation identifier generator is unavailable")
	}
	emergencyContext, err := correlation.New(emergencyRequestID, emergencyCorrelationID)
	if err != nil {
		return nil, errors.New("emergency request context is invalid")
	}
	var requestCounter metricapi.Int64Counter
	var requestDuration metricapi.Float64Histogram
	var identityCounter metricapi.Int64Counter
	var identityDuration metricapi.Float64Histogram
	var approvalCounter metricapi.Int64Counter
	var approvalDuration metricapi.Float64Histogram
	var approvalStatus metricapi.Int64Counter
	var approvalAge metricapi.Float64Histogram
	var approvalConflict metricapi.Int64Counter
	var approvalIntegrity metricapi.Int64Counter
	var credentialAuth metricapi.Int64Counter
	var credentialAnomaly metricapi.Int64Counter
	var credentialRate metricapi.Int64Counter
	var credentialFallback metricapi.Int64Counter
	if options.Meter != nil {
		requestCounter, err = options.Meter.Int64Counter("http.server.request.count",
			metricapi.WithDescription("Completed foundation HTTP requests."), metricapi.WithUnit("{request}"))
		if err != nil {
			return nil, errors.New("create request counter")
		}
		requestDuration, err = options.Meter.Float64Histogram("http.server.request.duration",
			metricapi.WithDescription("Foundation HTTP request duration."), metricapi.WithUnit("s"))
		if err != nil {
			return nil, errors.New("create request duration")
		}
		identityCounter, err = options.Meter.Int64Counter("atlas.identity.operation.count",
			metricapi.WithDescription("Completed bounded Identity operations."), metricapi.WithUnit("{operation}"))
		if err != nil {
			return nil, errors.New("create identity operation counter")
		}
		identityDuration, err = options.Meter.Float64Histogram("atlas.identity.operation.duration",
			metricapi.WithDescription("Bounded Identity operation duration."), metricapi.WithUnit("s"))
		if err != nil {
			return nil, errors.New("create identity operation duration")
		}
		approvalCounter, err = options.Meter.Int64Counter("atlas.operations.approval.operation.count",
			metricapi.WithDescription("Completed bounded approval operations."), metricapi.WithUnit("{operation}"))
		if err != nil {
			return nil, errors.New("create approval operation counter")
		}
		approvalDuration, err = options.Meter.Float64Histogram("atlas.operations.approval.operation.duration",
			metricapi.WithDescription("Bounded approval operation duration."), metricapi.WithUnit("s"))
		if err != nil {
			return nil, errors.New("create approval operation duration")
		}
		approvalStatus, err = options.Meter.Int64Counter("atlas.operations.approval.status.count",
			metricapi.WithDescription("Observed bounded approval workflow statuses."), metricapi.WithUnit("{approval}"))
		if err != nil {
			return nil, errors.New("create approval status counter")
		}
		approvalAge, err = options.Meter.Float64Histogram("atlas.operations.approval.age",
			metricapi.WithDescription("Age of a bounded approval at a mutation attempt."), metricapi.WithUnit("s"))
		if err != nil {
			return nil, errors.New("create approval age histogram")
		}
		approvalConflict, err = options.Meter.Int64Counter("atlas.operations.approval.conflict.count",
			metricapi.WithDescription("Bounded approval concurrency and state conflicts."), metricapi.WithUnit("{conflict}"))
		if err != nil {
			return nil, errors.New("create approval conflict counter")
		}
		approvalIntegrity, err = options.Meter.Int64Counter("atlas.operations.approval.integrity_failure.count",
			metricapi.WithDescription("Approval payload or maker-checker integrity failures."), metricapi.WithUnit("{failure}"))
		if err != nil {
			return nil, errors.New("create approval integrity counter")
		}
		credentialAuth, err = options.Meter.Int64Counter("atlas.identity.api_credential.authentication.count",
			metricapi.WithDescription("Bounded API-credential authentication outcomes."), metricapi.WithUnit("{attempt}"))
		if err != nil {
			return nil, errors.New("create credential authentication counter")
		}
		credentialAnomaly, err = options.Meter.Int64Counter("atlas.identity.api_credential.anomaly.count",
			metricapi.WithDescription("Detected API-credential network anomalies."), metricapi.WithUnit("{anomaly}"))
		if err != nil {
			return nil, errors.New("create credential anomaly counter")
		}
		credentialRate, err = options.Meter.Int64Counter("atlas.identity.api_credential.rate_rejection.count",
			metricapi.WithDescription("Rejected API-credential requests by bounded limiter mode."), metricapi.WithUnit("{rejection}"))
		if err != nil {
			return nil, errors.New("create credential rate-rejection counter")
		}
		credentialFallback, err = options.Meter.Int64Counter("atlas.identity.api_credential.rate_fallback.count",
			metricapi.WithDescription("API-credential requests evaluated by the conservative local fallback."), metricapi.WithUnit("{attempt}"))
		if err != nil {
			return nil, errors.New("create credential rate-fallback counter")
		}
	}

	return &App{
		build:              options.Build,
		readiness:          options.Readiness,
		clock:              options.Clock,
		newID:              options.NewID,
		entropy:            options.Entropy,
		tracer:             options.Tracer,
		propagator:         options.Propagator,
		logs:               options.Logs,
		identity:           options.Identity,
		approvals:          options.Approvals,
		webOrigin:          options.WebOrigin,
		requestCounter:     requestCounter,
		requestDuration:    requestDuration,
		identityCounter:    identityCounter,
		identityDuration:   identityDuration,
		approvalCounter:    approvalCounter,
		approvalDuration:   approvalDuration,
		approvalStatus:     approvalStatus,
		approvalAge:        approvalAge,
		approvalConflict:   approvalConflict,
		approvalIntegrity:  approvalIntegrity,
		credentialAuth:     credentialAuth,
		credentialAnomaly:  credentialAnomaly,
		credentialRate:     credentialRate,
		credentialFallback: credentialFallback,
		cors:               cors,
		maxBodyBytes:       options.MaxBodyBytes,
		readinessTimeout:   options.ReadinessTimeout,
		emergencyContext:   emergencyContext,
	}, nil
}

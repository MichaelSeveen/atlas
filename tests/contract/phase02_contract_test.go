package contract_test

import (
	"encoding/csv"
	"os"
	"path/filepath"
	"sort"
	"strings"
	"testing"
)

func TestPhase02OpenAPISurface(t *testing.T) {
	document := readOpenAPIDocument(t)
	paths := objectAt(t, document, "paths")
	expected := map[string]map[string]string{
		"/v1/customers":                                       {"post": "createCustomer"},
		"/v1/customers/{customer_id}":                         {"get": "getCustomer", "patch": "updateCustomerProfile"},
		"/v1/customers/{customer_id}/contact-points":          {"get": "listCustomerContactPoints"},
		"/v1/customers/{customer_id}/contact-change-requests": {"post": "createContactChangeRequest"},
		"/v1/customers/{customer_id}/contact-change-requests/{request_id}/verifications": {"post": "verifyContactChangeRequest"},
		"/v1/customers/{customer_id}/contact-change-requests/{request_id}/activations":   {"post": "activateContactChangeRequest"},
		"/v1/customers/{customer_id}/contact-change-requests/{request_id}/cancellations": {"post": "cancelContactChangeRequest"},
		"/v1/kyc/cases":                                    {"get": "listKYCCases", "post": "createKYCCase"},
		"/v1/kyc/cases/{case_id}":                          {"get": "getKYCCase"},
		"/v1/kyc/cases/{case_id}/submissions":              {"post": "submitKYCCase"},
		"/v1/kyc/cases/{case_id}/decisions":                {"post": "decideKYCCase"},
		"/v1/provider-callbacks/kyc":                       {"post": "receiveKYCProviderCallback"},
		"/v1/privacy/notices/current":                      {"get": "getCurrentPrivacyNotice"},
		"/v1/privacy/notices/{notice_id}":                  {"get": "getPrivacyNotice"},
		"/v1/privacy/acknowledgements":                     {"post": "createPrivacyAcknowledgement"},
		"/v1/privacy/preferences":                          {"get": "getPrivacyPreferences", "patch": "updatePrivacyPreferences"},
		"/v1/privacy/retention-runs":                       {"post": "createRetentionDryRun"},
		"/v1/privacy/retention-runs/{run_id}":              {"get": "getRetentionDryRun"},
		"/v1/customers/{customer_id}/restrictions":         {"get": "listCustomerRestrictions"},
		"/v1/customers/{customer_id}/restriction-requests": {"post": "createCustomerRestrictionRequest"},
	}
	for path, methods := range expected {
		pathItem, ok := paths[path].(map[string]any)
		if !ok {
			t.Errorf("Phase 02 path %s is absent", path)
			continue
		}
		for method, operationID := range methods {
			operation, ok := pathItem[method].(map[string]any)
			if !ok {
				t.Errorf("Phase 02 operation %s %s is absent", strings.ToUpper(method), path)
				continue
			}
			if got := stringAt(t, operation, "operationId"); got != operationID {
				t.Errorf("%s %s operationId=%q, want %q", strings.ToUpper(method), path, got, operationID)
			}
		}
	}
}

func TestPhase02CanonicalPhaseSurfaceMatchesOpenAPI(t *testing.T) {
	content, err := os.ReadFile(filepath.Join(repositoryRoot(t), "docs", "atlas-prd", "02-phases", "PHASE-02_CUSTOMER_KYC_PRIVACY.md"))
	if err != nil {
		t.Fatal(err)
	}
	paths := objectAt(t, readOpenAPIDocument(t), "paths")
	for _, line := range strings.Split(string(content), "\n") {
		line = strings.TrimSpace(line)
		if !strings.HasPrefix(line, "- `") || !strings.HasSuffix(line, "`") {
			continue
		}
		contract := strings.TrimSuffix(strings.TrimPrefix(line, "- `"), "`")
		parts := strings.SplitN(contract, " ", 2)
		if len(parts) != 2 || !strings.HasPrefix(parts[1], "/v1/") {
			continue
		}
		path := strings.TrimSuffix(strings.SplitN(parts[1], " ", 2)[0], "`")
		operation, ok := paths[path].(map[string]any)
		if !ok {
			t.Errorf("canonical Phase 02 path %s is absent", path)
			continue
		}
		if _, ok := operation[strings.ToLower(parts[0])].(map[string]any); !ok {
			t.Errorf("canonical Phase 02 operation %s %s is absent", parts[0], path)
		}
	}
}

func TestPhase02CookieMutationsDeclareCSRFAndIdempotency(t *testing.T) {
	paths := objectAt(t, readOpenAPIDocument(t), "paths")
	mutations := []struct{ method, path string }{
		{"post", "/v1/customers"},
		{"patch", "/v1/customers/{customer_id}"},
		{"post", "/v1/customers/{customer_id}/contact-change-requests"},
		{"post", "/v1/customers/{customer_id}/contact-change-requests/{request_id}/verifications"},
		{"post", "/v1/customers/{customer_id}/contact-change-requests/{request_id}/activations"},
		{"post", "/v1/customers/{customer_id}/contact-change-requests/{request_id}/cancellations"},
		{"post", "/v1/kyc/cases"},
		{"post", "/v1/kyc/cases/{case_id}/submissions"},
		{"post", "/v1/kyc/cases/{case_id}/decisions"},
		{"post", "/v1/privacy/acknowledgements"},
		{"patch", "/v1/privacy/preferences"},
		{"post", "/v1/privacy/retention-runs"},
		{"post", "/v1/customers/{customer_id}/restriction-requests"},
	}
	for _, mutation := range mutations {
		operation := objectAt(t, objectAt(t, paths, mutation.path), mutation.method)
		refs := operationParameterRefs(t, operation)
		for _, required := range []string{"#/components/parameters/XAtlasCSRFToken", "#/components/parameters/IdempotencyKey"} {
			if !refs[required] {
				t.Errorf("%s %s omits %s", strings.ToUpper(mutation.method), mutation.path, required)
			}
		}
	}
	versioned := []struct{ method, path string }{
		{"patch", "/v1/customers/{customer_id}"},
		{"post", "/v1/customers/{customer_id}/contact-change-requests"},
		{"post", "/v1/customers/{customer_id}/contact-change-requests/{request_id}/verifications"},
		{"post", "/v1/customers/{customer_id}/contact-change-requests/{request_id}/activations"},
		{"post", "/v1/customers/{customer_id}/contact-change-requests/{request_id}/cancellations"},
		{"post", "/v1/kyc/cases/{case_id}/submissions"},
		{"post", "/v1/kyc/cases/{case_id}/decisions"},
		{"patch", "/v1/privacy/preferences"},
	}
	for _, mutation := range versioned {
		operation := objectAt(t, objectAt(t, paths, mutation.path), mutation.method)
		if !operationParameterRefs(t, operation)["#/components/parameters/IfMatch"] {
			t.Errorf("%s %s omits If-Match", strings.ToUpper(mutation.method), mutation.path)
		}
		if _, ok := objectAt(t, operation, "responses")["412"].(map[string]any); !ok {
			t.Errorf("%s %s omits 412", strings.ToUpper(mutation.method), mutation.path)
		}
	}
}

func TestPhase02ProfileAndReviewSchemasFailClosed(t *testing.T) {
	source := readOpenAPI(t)
	for _, schema := range []string{
		"CreateCustomerRequest", "CustomerProfileInput", "UpdateCustomerProfileRequest", "CustomerAddress", "Customer",
		"CreateContactChangeRequest", "ContactChangeRequest", "VerifyContactChangeRequest", "CancelContactChangeRequest",
		"CreateKYCCaseRequest", "SubmitKYCCaseRequest", "KYCEvidenceMetadata", "KYCDecision", "KYCCase", "CreateKYCDecisionRequest",
		"KYCProviderCallback", "KYCProviderCallbackAccepted", "PrivacyNotice", "CreatePrivacyAcknowledgementRequest",
		"PrivacyAcknowledgement", "PrivacyPreference", "PrivacyPreferences", "UpdatePrivacyPreferencesRequest",
		"CreateRetentionRunRequest", "RetentionRun", "CustomerRestriction", "CustomerRestrictionSet", "CreateCustomerRestrictionRequest",
	} {
		if !strings.Contains(componentBlock(t, source, schema), "additionalProperties: false") {
			t.Errorf("%s permits undeclared fields", schema)
		}
	}
	patch := componentBlock(t, source, "UpdateCustomerProfileRequest")
	for _, forbidden := range []string{"principal_id:", "tenant_id:", "lifecycle_state:", "kyc_tier:", "restriction_status:", "version:"} {
		if strings.Contains(patch, forbidden) {
			t.Errorf("profile patch exposes read-only field %q", forbidden)
		}
	}
	for _, allowed := range []string{"display_name:", "date_of_birth:", "residential_address:"} {
		if !strings.Contains(patch, allowed) {
			t.Errorf("profile patch omits %q", allowed)
		}
	}
	if !strings.Contains(componentBlock(t, source, "VerifyContactChangeRequest"), "writeOnly: true") {
		t.Error("contact verification code is not write-only")
	}
	for _, forbidden := range []string{"document_image", "biometric", "passport", "bank_account", "card_number"} {
		if strings.Contains(strings.ToLower(componentBlock(t, source, "SubmitKYCCaseRequest")), forbidden) {
			t.Errorf("KYC submission exposes forbidden field %q", forbidden)
		}
	}
}

func TestPhase02ProviderCallbackClosesSigningReplayAndBinding(t *testing.T) {
	document := readOpenAPIDocument(t)
	operation := objectAt(t, objectAt(t, objectAt(t, document, "paths"), "/v1/provider-callbacks/kyc"), "post")
	security := arrayAt(t, operation, "security")
	if len(security) != 1 {
		t.Fatalf("callback security=%#v", security)
	}
	securityEntry, ok := security[0].(map[string]any)
	if !ok {
		t.Fatalf("callback security=%#v", security)
	}
	if _, ok := securityEntry["kycProviderSignature"].([]any); !ok {
		t.Fatalf("callback security=%#v", security)
	}
	parameters := arrayAt(t, operation, "parameters")
	wantHeaders := map[string]bool{
		"X-Atlas-Provider-Key-Id":    false,
		"X-Atlas-Provider-Timestamp": false,
		"X-Atlas-Provider-Event-Id":  false,
	}
	for _, raw := range parameters {
		parameter := raw.(map[string]any)
		if name, ok := parameter["name"].(string); ok {
			if _, wanted := wantHeaders[name]; wanted {
				wantHeaders[name] = parameter["required"] == true
			}
		}
	}
	for name, found := range wantHeaders {
		if !found {
			t.Errorf("callback omits required %s", name)
		}
	}
	scheme := objectAt(t, objectAt(t, objectAt(t, document, "components"), "securitySchemes"), "kycProviderSignature")
	description := stringAt(t, scheme, "description")
	for _, fragment := range []string{"Ed25519", "exact_raw_body", "timestamp", "event_id"} {
		if !strings.Contains(description, fragment) {
			t.Errorf("callback signing contract omits %q", fragment)
		}
	}
	policy := readJSONDocument(t, phase02PolicyPath(t))
	callback := objectAt(t, policy, "provider_callback")
	for key, want := range map[string]string{
		"signature_algorithm":         "ed25519",
		"body_digest":                 "sha256-over-exact-raw-body",
		"replay_key":                  "provider-alias-and-event-id",
		"same_event_different_digest": "409-and-quarantine-without-transition",
		"audit_and_ledger_atomicity":  "provider-event-ledger-case-attempt-and-audit-one-transaction",
	} {
		assertString(t, callback, key, want)
	}
	if intAt(t, callback, "allowed_clock_skew_seconds") != 300 || intAt(t, callback, "maximum_body_bytes") != 32768 {
		t.Errorf("callback bounds=%#v", callback)
	}
}

func TestPhase02PolicyClosesAllTwentyFourDecisions(t *testing.T) {
	policy := readJSONDocument(t, phase02PolicyPath(t))
	for key, want := range map[string]string{
		"decision":              "ADR-0017",
		"phase":                 "PHASE-02_CUSTOMER_KYC_PRIVACY",
		"status":                "ratified-contract-runtime-not-implemented",
		"default_authorization": "deny",
		"authoritative_store":   "postgresql",
	} {
		assertString(t, policy, key, want)
	}
	decisions := objectAt(t, policy, "decisions")
	if len(decisions) != 24 {
		t.Fatalf("decision count=%d, want 24", len(decisions))
	}
	for index := 1; index <= 24; index++ {
		key := "P02-D" + twoDigits(index)
		value, ok := decisions[key].(string)
		if !ok || value == "" {
			t.Errorf("decision %s is absent or empty", key)
		}
	}

	customer := objectAt(t, policy, "customer")
	assertString(t, customer, "cardinality", "exactly-one-customer-per-customer-principal")
	assertString(t, objectAt(t, customer, "lifecycle_rules"), "closing_and_closed_mutations", "reserved-deny-until-phase-11")
	contact := objectAt(t, policy, "contact_change")
	if intAt(t, contact, "cooling_off_hours") != 24 || intAt(t, contact, "step_up_freshness_minutes") != 5 {
		t.Errorf("contact security bounds=%#v", contact)
	}
	assertString(t, contact, "runtime_step_up_action_activation", "P02-S04-with-handler-support-not-P02-S02")

	kyc := objectAt(t, policy, "kyc")
	if len(arrayAt(t, kyc, "case_states")) != 7 || len(arrayAt(t, kyc, "terminal_states")) != 3 {
		t.Errorf("KYC states=%#v", kyc)
	}
	assertString(t, kyc, "late_or_invalid_transition", "record-authenticated-attempt-and-do-not-apply")
	evidence := objectAt(t, policy, "evidence")
	assertString(t, evidence, "download_api", "none-in-phase-02")
	assertString(t, evidence, "raw_document_images", "forbidden")
	assertString(t, evidence, "biometric_templates", "forbidden")

	capability := objectAt(t, policy, "capability_policy")
	for key, raw := range objectAt(t, capability, "phase_02_financial_values") {
		if key == "permitted_currencies" {
			if values, ok := raw.([]any); !ok || len(values) != 0 {
				t.Errorf("permitted currencies=%#v, want empty", raw)
			}
			continue
		}
		if raw != "reserved-deny" {
			t.Errorf("financial facet %s=%#v, want reserved-deny", key, raw)
		}
	}

	privacy := objectAt(t, policy, "privacy")
	assertString(t, privacy, "mandatory_processing_optional_consent", "forbidden")
	assertString(t, privacy, "required_disclaimer", "Atlas is a synthetic portfolio environment. Its controls are mapped to recognized standards and Nigerian regulatory themes for educational demonstration. It is not licensed, certified, audited, or suitable for real funds or real identity data.")
	retention := objectAt(t, policy, "retention")
	assertString(t, retention, "mode", "dry-run-only")
	assertString(t, retention, "deletion_mode", "absent-and-rejected")
	assertString(t, retention, "broker_or_outbox", "none")
	restrictions := objectAt(t, policy, "restrictions")
	assertString(t, restrictions, "effective_composition", "set-union-of-active-effects-most-restrictive-wins")
	assertString(t, restrictions, "remove_or_weaken", "typed-maker-checker-approval-required")
	audit := objectAt(t, policy, "audit")
	assertString(t, audit, "privileged_mutation_atomicity", "same-postgresql-transaction")
	assertString(t, audit, "checkpoint", "separate-worker-ed25519-signs-daily-partition-head-count-and-date")
	cryptography := objectAt(t, policy, "cryptography")
	assertString(t, cryptography, "field_encryption", "aes-256-gcm-envelope-encryption")
	assertString(t, cryptography, "lookup_token", "hmac-sha256-with-separate-purpose-and-version-bound-key")
	events := objectAt(t, policy, "events_and_jobs")
	assertString(t, events, "asyncapi_change", "none")
	assertString(t, events, "outbox", "none")
	if len(arrayAt(t, events, "phase_02_domain_events")) != 0 {
		t.Error("Phase 02 domain events are not empty")
	}
}

func TestPhase02DoesNotActivateStepUpOrPublishEvents(t *testing.T) {
	policy := readJSONDocument(t, identityAccessPolicyPath(t))
	reserved := stringSetAt(t, objectAt(t, policy, "step_up"), "reserved_deny_until_owner_phase")
	for _, action := range []string{"customer.contact.change", "customer.restriction.remove"} {
		if !reserved[action] {
			t.Errorf("Phase 01 no longer reserves %s", action)
		}
	}
	openAPI := readOpenAPIDocument(t)
	schemas := objectAt(t, objectAt(t, openAPI, "components"), "schemas")
	stepUpActions := stringSetAt(t, stepUpActionsObject(t, schemas), "enum")
	for _, action := range []string{"customer.contact.change", "customer.kyc.decision", "customer.restriction.change"} {
		if stepUpActions[action] {
			t.Errorf("P02-S02 prematurely activated step-up action %s", action)
		}
	}
	asyncAPI, err := os.ReadFile(filepath.Join(repositoryRoot(t), "docs", "atlas-prd", "03-contracts", "asyncapi.yaml"))
	if err != nil {
		t.Fatal(err)
	}
	for _, event := range []string{"customer.restriction.changed.v1", "data_rights.request.status_changed.v1", "kyc.case.changed.v1"} {
		if strings.Contains(string(asyncAPI), event) {
			t.Errorf("P02-S02 publishes %s", event)
		}
	}
	catalogue, err := os.ReadFile(filepath.Join(repositoryRoot(t), "docs", "atlas-prd", "03-contracts", "EVENT_CATALOG.md"))
	if err != nil {
		t.Fatal(err)
	}
	for _, fragment := range []string{"future planning inventory, not publication authority", "not a Phase 02 event", "remains reserved to Phase 11"} {
		if !strings.Contains(string(catalogue), fragment) {
			t.Errorf("event catalogue omits boundary %q", fragment)
		}
	}
}

func TestPhase02ErrorCodesAreCatalogued(t *testing.T) {
	content, err := os.ReadFile(filepath.Join(repositoryRoot(t), "docs", "atlas-prd", "03-contracts", "ERROR_CATALOG.md"))
	if err != nil {
		t.Fatal(err)
	}
	for _, code := range []string{
		"CUSTOMER_PROFILE_PRECONDITION_FAILED",
		"CUSTOMER_POLICY_VERSION_CONFLICT",
		"CONTACT_CHANGE_STATE_CONFLICT",
		"CONTACT_CHANGE_COOLING_OFF",
		"CONTACT_VERIFICATION_INVALID",
		"KYC_CASE_STATE_CONFLICT",
		"KYC_DUPLICATE_REVIEW_REQUIRED",
		"KYC_REVIEW_NOTE_REJECTED",
		"KYC_PROVIDER_EVENT_CONFLICT",
		"KYC_PROVIDER_BINDING_MISMATCH",
		"PRIVACY_NOTICE_STALE",
		"RETENTION_MODE_UNAVAILABLE",
		"RESTRICTION_APPROVAL_REQUIRED",
	} {
		if !strings.Contains(string(content), "`"+code+"`") {
			t.Errorf("Phase 02 error code %s is absent", code)
		}
	}
}

func TestPhase02TraceabilityRemainsPlanned(t *testing.T) {
	file, err := os.Open(filepath.Join(repositoryRoot(t), "docs", "atlas-prd", "06-governance", "REQUIREMENTS_TRACEABILITY.csv"))
	if err != nil {
		t.Fatal(err)
	}
	defer file.Close()
	records, err := csv.NewReader(file).ReadAll()
	if err != nil {
		t.Fatal(err)
	}
	want := map[string]bool{}
	for index := 1; index <= 5; index++ {
		want["CUS-00"+string(rune('0'+index))] = false
	}
	for _, id := range []string{"CUS-030", "CUS-031", "CUS-032", "CUS-033"} {
		want[id] = false
	}
	for index := 1; index <= 8; index++ {
		want["KYC-00"+string(rune('0'+index))] = false
	}
	for _, id := range []string{"PRV-010", "PRV-011", "PRV-012", "PRV-013", "PRV-014", "PRV-020", "PRV-021", "PRV-022", "PRV-023"} {
		want[id] = false
	}
	if len(want) != 26 {
		t.Fatalf("test requirement inventory=%d", len(want))
	}
	for _, record := range records[1:] {
		if len(record) < 10 {
			t.Fatalf("traceability row has %d columns", len(record))
		}
		if _, ok := want[record[0]]; !ok {
			continue
		}
		if record[8] != "Planned" {
			t.Errorf("%s status=%q, want Planned", record[0], record[8])
		}
		want[record[0]] = true
	}
	missing := []string{}
	for id, found := range want {
		if !found {
			missing = append(missing, id)
		}
	}
	sort.Strings(missing)
	if len(missing) != 0 {
		t.Errorf("Phase 02 traceability rows absent: %v", missing)
	}
}

func phase02PolicyPath(t *testing.T) string {
	t.Helper()
	if override := os.Getenv("ATLAS_CUSTOMER_KYC_PRIVACY_POLICY_PATH"); override != "" {
		return override
	}
	return filepath.Join(repositoryRoot(t), "docs", "atlas-prd", "03-contracts", "customer-kyc-privacy-policy.json")
}

func operationParameterRefs(t *testing.T, operation map[string]any) map[string]bool {
	t.Helper()
	refs := map[string]bool{}
	for _, raw := range arrayAt(t, operation, "parameters") {
		parameter, ok := raw.(map[string]any)
		if !ok {
			t.Fatalf("parameter has type %T", raw)
		}
		if ref, ok := parameter["$ref"].(string); ok {
			refs[ref] = true
		}
	}
	return refs
}

func twoDigits(value int) string {
	if value < 10 {
		return "0" + string(rune('0'+value))
	}
	return string([]byte{byte('0' + value/10), byte('0' + value%10)})
}

func stepUpActionsObject(t *testing.T, schemas map[string]any) map[string]any {
	t.Helper()
	request := objectAt(t, schemas, "StepUpChallengeRequest")
	return objectAt(t, objectAt(t, request, "properties"), "action")
}

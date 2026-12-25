package server

import (
	"encoding/json"
	"errors"
	"io"
	"mime"
	"net/http"
	"net/url"
	"strconv"
	"strings"
	"time"

	"go.opentelemetry.io/otel/attribute"
	metricapi "go.opentelemetry.io/otel/metric"

	"github.com/MichaelSeveen/atlas/internal/identity"
	"github.com/MichaelSeveen/atlas/internal/platform/identifier"
)

type principalResponse struct {
	ID                   string   `json:"id"`
	Type                 string   `json:"type"`
	DisplayName          string   `json:"display_name"`
	ActiveTenantID       any      `json:"active_tenant_id"`
	Assurance            string   `json:"assurance"`
	Permissions          []string `json:"permissions"`
	AuthorizationVersion int64    `json:"authorization_version"`
	SessionExpiresAt     any      `json:"session_expires_at"`
}

type sessionResponse struct {
	ID                string `json:"id"`
	Population        string `json:"population"`
	Assurance         string `json:"assurance"`
	Current           bool   `json:"current"`
	ClientLabel       any    `json:"client_label"`
	CreatedAt         string `json:"created_at"`
	LastSeenAt        string `json:"last_seen_at"`
	IdleExpiresAt     string `json:"idle_expires_at"`
	AbsoluteExpiresAt string `json:"absolute_expires_at"`
	RevokedAt         any    `json:"revoked_at"`
}

type revokeAllRequest struct {
	IncludeCurrent bool `json:"include_current"`
}

type adminRevokeSessionRequest struct {
	Purpose string `json:"purpose"`
	Reason  string `json:"reason"`
}

type stepUpRequest struct {
	Action string `json:"action"`
}

type stepUpResponse struct {
	ID                string `json:"id"`
	Action            string `json:"action"`
	RequiredAssurance string `json:"required_assurance"`
	AuthorizationURL  string `json:"authorization_url"`
	ExpiresAt         string `json:"expires_at"`
}

type setActiveOrganizationRequest struct {
	OrganizationID string `json:"organization_id"`
}

type organizationResponse struct {
	ID                string `json:"id"`
	DisplayName       string `json:"display_name"`
	PrincipalRole     string `json:"principal_role"`
	MembershipVersion int64  `json:"membership_version"`
}

type organizationMemberResponse struct {
	ID             string `json:"id"`
	OrganizationID string `json:"organization_id"`
	PrincipalID    string `json:"principal_id"`
	EmailHint      any    `json:"email_hint"`
	Role           string `json:"role"`
	Status         string `json:"status"`
	Version        int64  `json:"version"`
	CreatedAt      string `json:"created_at"`
	RevokedAt      any    `json:"revoked_at"`
}

type pageInfoResponse struct {
	NextCursor any  `json:"next_cursor"`
	HasMore    bool `json:"has_more"`
}

type createOrganizationInvitationRequest struct {
	Email string `json:"email"`
	Role  string `json:"role"`
}

type updateOrganizationMemberRoleRequest struct {
	Role    string `json:"role"`
	Purpose string `json:"purpose"`
}

type invitationTokenRequest struct {
	AcceptanceToken string `json:"acceptance_token"`
}

type organizationInvitationResponse struct {
	ID             string `json:"id"`
	OrganizationID string `json:"organization_id"`
	EmailHint      string `json:"email_hint"`
	Role           string `json:"role"`
	Status         string `json:"status"`
	ExpiresAt      string `json:"expires_at"`
	CreatedAt      string `json:"created_at"`
}

type organizationInvitationCreatedResponse struct {
	Invitation      organizationInvitationResponse `json:"invitation"`
	AcceptanceToken any                            `json:"acceptance_token"`
	SecretDisclosed bool                           `json:"secret_disclosed"`
}

func (a *App) routeIdentity(response http.ResponseWriter, request *http.Request) {
	if !a.requireMethod(response, request) {
		return
	}
	if a.identity == nil {
		a.writeProblem(response, request, http.StatusServiceUnavailable, "service-unavailable", "Service unavailable", "SERVICE_UNAVAILABLE", true)
		return
	}
	switch identityRoute(request.URL.Path) {
	case "/v1/auth/login":
		a.beginLogin(response, request)
	case "/v1/auth/callback":
		a.completeLogin(response, request)
	case "/v1/me":
		a.currentPrincipal(response, request)
	case "/v1/logout":
		a.logout(response, request)
	case "/v1/sessions":
		a.listSessions(response, request)
	case "/v1/sessions/{session_id}":
		a.revokeSession(response, request)
	case "/v1/sessions/revoke-all":
		a.revokeAllSessions(response, request)
	case "/v1/security/sessions/{session_id}/revocations":
		a.revokeSessionForSecurity(response, request)
	case "/v1/step-up/challenges":
		a.beginStepUp(response, request)
	case "/v1/me/active-organization":
		a.setActiveOrganization(response, request)
	case "/v1/organizations":
		a.listOrganizations(response, request)
	case "/v1/organizations/{organization_id}/members":
		a.listOrganizationMembers(response, request)
	case "/v1/organizations/{organization_id}/members/{member_id}":
		if request.Method == http.MethodDelete {
			a.revokeOrganizationMember(response, request)
			return
		}
		a.updateOrganizationMemberRole(response, request)
	case "/v1/organizations/{organization_id}/invitations":
		a.createOrganizationInvitation(response, request)
	case "/v1/organization-invitations/{invitation_id}/authentication":
		a.beginInvitationAuthentication(response, request)
	case "/v1/organization-invitations/{invitation_id}/acceptance":
		a.acceptOrganizationInvitation(response, request)
	default:
		a.writeProblem(response, request, http.StatusNotFound, "route-not-found", "Not found", "ROUTE_NOT_FOUND", false)
	}
}

func (a *App) updateOrganizationMemberRole(response http.ResponseWriter, request *http.Request) {
	if request.URL.RawQuery != "" {
		a.malformed(response, request)
		return
	}
	var body updateOrganizationMemberRoleRequest
	if err := decodeStrictJSON(request, &body); err != nil {
		a.malformed(response, request)
		return
	}
	organizationID, membershipID, err := organizationMemberIDsFromPath(request.URL.Path)
	if err != nil {
		a.writeIdentityError(response, request, identity.ErrMembershipNotFound)
		return
	}
	cookie, err := sessionCookie(request)
	if err != nil {
		a.writeIdentityError(response, request, identity.ErrAuthenticationRequired)
		return
	}
	csrfToken, ok := singleHeader(request.Header, identity.CSRFHeaderName)
	if !ok {
		a.writeIdentityError(response, request, identity.ErrCSRFValidationFailed)
		return
	}
	idempotencyKey, ok := singleHeader(request.Header, "Idempotency-Key")
	if !ok {
		a.malformed(response, request)
		return
	}
	ifMatch, ok := singleHeader(request.Header, "If-Match")
	if !ok {
		a.malformed(response, request)
		return
	}
	correlationID, ok := requestCorrelationID(request)
	if !ok {
		a.writeIdentityError(response, request, identity.ErrIdentityUnavailable)
		return
	}
	if body.Role == "merchant_admin" && a.approvals != nil {
		a.createMembershipRoleApprovalFromPatch(
			response, request, cookie, csrfToken, idempotencyKey, correlationID,
			organizationID, membershipID, ifMatch, body.Role, body.Purpose,
		)
		return
	}
	result, err := a.identity.UpdateOrganizationMemberRole(
		request.Context(), identity.UpdateOrganizationMemberRoleRequest{
			CookieValue: cookie, CSRFToken: csrfToken, OrganizationID: organizationID,
			MembershipID: membershipID, Role: body.Role, Purpose: body.Purpose,
			IfMatch: ifMatch, IdempotencyKey: idempotencyKey, CorrelationID: correlationID,
		},
	)
	if !result.DecisionID.IsZero() {
		response.Header().Set("X-Authorization-Decision-Id", result.DecisionID.String())
	}
	if err != nil {
		if errors.Is(err, identity.ErrMembershipApprovalRequired) && a.approvals != nil {
			a.createMembershipRoleApprovalFromPatch(
				response, request, cookie, csrfToken, idempotencyKey, correlationID,
				organizationID, membershipID, ifMatch, body.Role, body.Purpose,
			)
			return
		}
		a.writeIdentityError(response, request, err)
		return
	}
	response.Header().Set("ETag", identity.OrganizationMemberETag(result.Member.Version))
	response.Header().Set("Idempotency-Replayed", strconv.FormatBool(result.Replay))
	writeJSON(response, http.StatusOK, organizationMemberFromDomain(result.Member))
}

func (a *App) revokeOrganizationMember(response http.ResponseWriter, request *http.Request) {
	if request.URL.RawQuery != "" || requestHasBody(request) {
		a.malformed(response, request)
		return
	}
	organizationID, membershipID, err := organizationMemberIDsFromPath(request.URL.Path)
	if err != nil {
		a.writeIdentityError(response, request, identity.ErrMembershipNotFound)
		return
	}
	cookie, err := sessionCookie(request)
	if err != nil {
		a.writeIdentityError(response, request, identity.ErrAuthenticationRequired)
		return
	}
	csrfToken, ok := singleHeader(request.Header, identity.CSRFHeaderName)
	if !ok {
		a.writeIdentityError(response, request, identity.ErrCSRFValidationFailed)
		return
	}
	idempotencyKey, ok := singleHeader(request.Header, "Idempotency-Key")
	if !ok {
		a.malformed(response, request)
		return
	}
	ifMatch, ok := singleHeader(request.Header, "If-Match")
	if !ok {
		a.malformed(response, request)
		return
	}
	correlationID, ok := requestCorrelationID(request)
	if !ok {
		a.writeIdentityError(response, request, identity.ErrIdentityUnavailable)
		return
	}
	result, err := a.identity.RevokeOrganizationMember(
		request.Context(), identity.RevokeOrganizationMemberRequest{
			CookieValue: cookie, CSRFToken: csrfToken, OrganizationID: organizationID,
			MembershipID: membershipID, IfMatch: ifMatch,
			IdempotencyKey: idempotencyKey, CorrelationID: correlationID,
		},
	)
	if !result.DecisionID.IsZero() {
		response.Header().Set("X-Authorization-Decision-Id", result.DecisionID.String())
	}
	if err != nil {
		a.writeIdentityError(response, request, err)
		return
	}
	response.Header().Set("Idempotency-Replayed", strconv.FormatBool(result.Replay))
	response.WriteHeader(http.StatusNoContent)
}

func organizationMemberIDsFromPath(path string) (identifier.ID, identifier.ID, error) {
	remainder := strings.TrimPrefix(path, "/v1/organizations/")
	parts := strings.Split(remainder, "/members/")
	if len(parts) != 2 || parts[0] == "" || parts[1] == "" ||
		strings.Contains(parts[0], "/") || strings.Contains(parts[1], "/") {
		return identifier.ID{}, identifier.ID{}, errors.New("invalid organization member path")
	}
	organizationID, err := identifier.Parse(parts[0])
	if err != nil || organizationID.Prefix() != "ten" {
		return identifier.ID{}, identifier.ID{}, errors.New("invalid organization identifier")
	}
	membershipID, err := identifier.Parse(parts[1])
	if err != nil || membershipID.Prefix() != "mem" {
		return identifier.ID{}, identifier.ID{}, errors.New("invalid membership identifier")
	}
	return organizationID, membershipID, nil
}

func (a *App) beginInvitationAuthentication(response http.ResponseWriter, request *http.Request) {
	if request.URL.RawQuery != "" {
		a.malformed(response, request)
		return
	}
	var body invitationTokenRequest
	if err := decodeStrictJSON(request, &body); err != nil {
		a.malformed(response, request)
		return
	}
	invitationID, err := invitationIDFromPath(request.URL.Path, "/authentication")
	if err != nil {
		a.writeIdentityError(response, request, identity.ErrInvitationNotFound)
		return
	}
	result, err := a.identity.BeginInvitationAuthentication(
		request.Context(), invitationID, body.AcceptanceToken, optionalSessionCookie(request),
	)
	if err != nil {
		a.writeIdentityError(response, request, err)
		return
	}
	response.Header().Set("Location", result.AuthorizationURL)
	response.WriteHeader(http.StatusSeeOther)
}

func (a *App) acceptOrganizationInvitation(response http.ResponseWriter, request *http.Request) {
	if request.URL.RawQuery != "" {
		a.malformed(response, request)
		return
	}
	var body invitationTokenRequest
	if err := decodeStrictJSON(request, &body); err != nil {
		a.malformed(response, request)
		return
	}
	invitationID, err := invitationIDFromPath(request.URL.Path, "/acceptance")
	if err != nil {
		a.writeIdentityError(response, request, identity.ErrInvitationNotFound)
		return
	}
	cookie, err := sessionCookie(request)
	if err != nil {
		a.writeIdentityError(response, request, identity.ErrAuthenticationRequired)
		return
	}
	csrfToken, ok := singleHeader(request.Header, identity.CSRFHeaderName)
	if !ok {
		a.writeIdentityError(response, request, identity.ErrCSRFValidationFailed)
		return
	}
	idempotencyKey, ok := singleHeader(request.Header, "Idempotency-Key")
	if !ok {
		a.malformed(response, request)
		return
	}
	correlationID, ok := requestCorrelationID(request)
	if !ok {
		a.writeIdentityError(response, request, identity.ErrIdentityUnavailable)
		return
	}
	result, err := a.identity.AcceptOrganizationInvitation(
		request.Context(), identity.AcceptInvitationRequest{
			CookieValue: cookie, CSRFToken: csrfToken, InvitationID: invitationID,
			AcceptanceToken: body.AcceptanceToken, IdempotencyKey: idempotencyKey,
			CorrelationID: correlationID,
		},
	)
	if !result.DecisionID.IsZero() {
		response.Header().Set("X-Authorization-Decision-Id", result.DecisionID.String())
		response.Header().Set("Idempotency-Replayed", strconv.FormatBool(result.Replay))
	}
	if err != nil {
		a.writeIdentityError(response, request, err)
		return
	}
	if result.CookieValue != "" {
		setSessionCookie(response, result.CookieValue, result.Session.AbsoluteExpiresAt)
	}
	response.Header().Set(identity.CSRFHeaderName, result.CSRFToken)
	writeJSON(response, http.StatusOK, organizationMemberFromDomain(result.Member))
}

func invitationIDFromPath(path, suffix string) (identifier.ID, error) {
	value := strings.TrimSuffix(
		strings.TrimPrefix(path, "/v1/organization-invitations/"), suffix,
	)
	invitationID, err := identifier.Parse(value)
	if err != nil || invitationID.Prefix() != "inv" {
		return identifier.ID{}, errors.New("invalid invitation identifier")
	}
	return invitationID, nil
}

func organizationMemberFromDomain(member identity.OrganizationMember) organizationMemberResponse {
	emailHint := any(nil)
	if member.EmailHint != nil {
		emailHint = *member.EmailHint
	}
	revokedAt := any(nil)
	if member.RevokedAt != nil {
		revokedAt = member.RevokedAt.Format(time.RFC3339)
	}
	return organizationMemberResponse{
		ID: member.MembershipID.String(), OrganizationID: member.OrganizationID.String(),
		PrincipalID: member.PrincipalID.String(), EmailHint: emailHint,
		Role: member.Role, Status: member.Status, Version: member.Version,
		CreatedAt: member.CreatedAt.Format(time.RFC3339), RevokedAt: revokedAt,
	}
}

func (a *App) listOrganizationMembers(response http.ResponseWriter, request *http.Request) {
	if requestHasBody(request) {
		a.malformed(response, request)
		return
	}
	query, err := url.ParseQuery(request.URL.RawQuery)
	if err != nil || len(query) > 2 {
		a.malformed(response, request)
		return
	}
	for key, values := range query {
		if (key != "page_size" && key != "cursor") || len(values) != 1 {
			a.malformed(response, request)
			return
		}
	}
	organizationText := strings.TrimSuffix(
		strings.TrimPrefix(request.URL.Path, "/v1/organizations/"), "/members",
	)
	organizationID, err := identifier.Parse(organizationText)
	if err != nil || organizationID.Prefix() != "ten" {
		a.writeIdentityError(response, request, identity.ErrOrganizationNotFound)
		return
	}
	cookie, err := sessionCookie(request)
	if err != nil {
		a.writeIdentityError(response, request, identity.ErrAuthenticationRequired)
		return
	}
	correlationID, ok := requestCorrelationID(request)
	if !ok {
		a.writeIdentityError(response, request, identity.ErrIdentityUnavailable)
		return
	}
	purpose, ok := optionalAuthorizationPurpose(request.Header)
	if !ok {
		a.malformed(response, request)
		return
	}
	result, err := a.identity.OrganizationMembers(
		request.Context(), identity.ListOrganizationMembersRequest{
			CookieValue: cookie, OrganizationID: organizationID, Purpose: purpose,
			PageSize: query.Get("page_size"), PageSizeProvided: query.Has("page_size"),
			Cursor: query.Get("cursor"), CursorProvided: query.Has("cursor"),
			CorrelationID: correlationID,
		},
	)
	if !result.DecisionID.IsZero() {
		response.Header().Set("X-Authorization-Decision-Id", result.DecisionID.String())
	}
	if err != nil {
		a.writeIdentityError(response, request, err)
		return
	}
	data := make([]organizationMemberResponse, 0, len(result.Page.Members))
	for _, member := range result.Page.Members {
		emailHint := any(nil)
		if member.EmailHint != nil {
			emailHint = *member.EmailHint
		}
		revokedAt := any(nil)
		if member.RevokedAt != nil {
			revokedAt = member.RevokedAt.Format(time.RFC3339)
		}
		data = append(data, organizationMemberResponse{
			ID: member.MembershipID.String(), OrganizationID: member.OrganizationID.String(),
			PrincipalID: member.PrincipalID.String(), EmailHint: emailHint,
			Role: member.Role, Status: member.Status, Version: member.Version,
			CreatedAt: member.CreatedAt.Format(time.RFC3339), RevokedAt: revokedAt,
		})
	}
	nextCursor := any(nil)
	if result.Page.NextCursor != "" {
		nextCursor = result.Page.NextCursor
	}
	writeJSON(response, http.StatusOK, struct {
		Data []organizationMemberResponse `json:"data"`
		Page pageInfoResponse             `json:"page"`
	}{Data: data, Page: pageInfoResponse{
		NextCursor: nextCursor, HasMore: result.Page.HasMore,
	}})
}

func (a *App) createOrganizationInvitation(response http.ResponseWriter, request *http.Request) {
	if request.URL.RawQuery != "" {
		a.malformed(response, request)
		return
	}
	var body createOrganizationInvitationRequest
	if err := decodeStrictJSON(request, &body); err != nil {
		a.malformed(response, request)
		return
	}
	organizationText := strings.TrimSuffix(
		strings.TrimPrefix(request.URL.Path, "/v1/organizations/"), "/invitations",
	)
	organizationID, err := identifier.Parse(organizationText)
	if err != nil || organizationID.Prefix() != "ten" {
		a.writeIdentityError(response, request, identity.ErrOrganizationNotFound)
		return
	}
	cookie, err := sessionCookie(request)
	if err != nil {
		a.writeIdentityError(response, request, identity.ErrAuthenticationRequired)
		return
	}
	csrfToken, ok := singleHeader(request.Header, identity.CSRFHeaderName)
	if !ok {
		a.writeIdentityError(response, request, identity.ErrCSRFValidationFailed)
		return
	}
	idempotencyKey, ok := singleHeader(request.Header, "Idempotency-Key")
	if !ok {
		a.malformed(response, request)
		return
	}
	correlationID, ok := requestCorrelationID(request)
	if !ok {
		a.writeIdentityError(response, request, identity.ErrIdentityUnavailable)
		return
	}
	result, err := a.identity.CreateOrganizationInvitation(
		request.Context(), identity.CreateInvitationRequest{
			CookieValue: cookie, CSRFToken: csrfToken, OrganizationID: organizationID,
			Email: body.Email, Role: body.Role, IdempotencyKey: idempotencyKey,
			CorrelationID: correlationID,
		},
	)
	if !result.DecisionID.IsZero() {
		response.Header().Set("X-Authorization-Decision-Id", result.DecisionID.String())
		response.Header().Set("Idempotency-Replayed", strconv.FormatBool(result.Replay))
	}
	if err != nil {
		a.writeIdentityError(response, request, err)
		return
	}
	acceptanceToken := any(result.AcceptanceToken)
	if !result.SecretDisclosed {
		acceptanceToken = nil
	}
	response.Header().Set(
		"Location", "/v1/organization-invitations/"+result.Invitation.InvitationID.String(),
	)
	writeJSON(response, http.StatusCreated, organizationInvitationCreatedResponse{
		Invitation: organizationInvitationResponse{
			ID:             result.Invitation.InvitationID.String(),
			OrganizationID: result.Invitation.OrganizationID.String(),
			EmailHint:      result.Invitation.EmailHint, Role: result.Invitation.Role,
			Status:    result.Invitation.Status,
			ExpiresAt: result.Invitation.ExpiresAt.Format(time.RFC3339),
			CreatedAt: result.Invitation.CreatedAt.Format(time.RFC3339),
		},
		AcceptanceToken: acceptanceToken, SecretDisclosed: result.SecretDisclosed,
	})
}

func (a *App) listOrganizations(response http.ResponseWriter, request *http.Request) {
	if request.URL.RawQuery != "" || requestHasBody(request) {
		a.malformed(response, request)
		return
	}
	cookie, err := sessionCookie(request)
	if err != nil {
		a.writeIdentityError(response, request, identity.ErrAuthenticationRequired)
		return
	}
	organizations, err := a.identity.Organizations(request.Context(), cookie)
	if err != nil {
		a.writeIdentityError(response, request, err)
		return
	}
	data := make([]organizationResponse, 0, len(organizations))
	for _, organization := range organizations {
		data = append(data, organizationResponse{
			ID: organization.OrganizationID.String(), DisplayName: organization.DisplayName,
			PrincipalRole:     organization.PrincipalRole,
			MembershipVersion: organization.MembershipVersion,
		})
	}
	writeJSON(response, http.StatusOK, struct {
		Data []organizationResponse `json:"data"`
	}{Data: data})
}

func (a *App) setActiveOrganization(response http.ResponseWriter, request *http.Request) {
	if request.URL.RawQuery != "" {
		a.malformed(response, request)
		return
	}
	var body setActiveOrganizationRequest
	if err := decodeStrictJSON(request, &body); err != nil {
		a.malformed(response, request)
		return
	}
	organizationID, err := identifier.Parse(body.OrganizationID)
	if err != nil || organizationID.Prefix() != "ten" {
		a.malformed(response, request)
		return
	}
	cookie, err := sessionCookie(request)
	if err != nil {
		a.writeIdentityError(response, request, identity.ErrAuthenticationRequired)
		return
	}
	csrfToken, ok := singleHeader(request.Header, identity.CSRFHeaderName)
	if !ok {
		a.writeIdentityError(response, request, identity.ErrCSRFValidationFailed)
		return
	}
	correlationID, ok := requestCorrelationID(request)
	if !ok {
		a.writeIdentityError(response, request, identity.ErrIdentityUnavailable)
		return
	}
	result, err := a.identity.SwitchActiveOrganization(
		request.Context(), cookie, csrfToken, organizationID, correlationID,
	)
	if err != nil {
		a.writeIdentityError(response, request, err)
		return
	}
	setSessionCookie(response, result.CookieValue, result.Session.AbsoluteExpiresAt)
	response.Header().Set(identity.CSRFHeaderName, result.CSRFToken)
	response.Header().Set("X-Authorization-Decision-Id", result.DecisionID.String())
	writeJSON(response, http.StatusOK, principalFromSession(result.Session))
}

func (a *App) beginLogin(response http.ResponseWriter, request *http.Request) {
	if requestHasBody(request) {
		a.malformed(response, request)
		return
	}
	query, err := exactQuery(request.URL.RawQuery, "population", "return_to")
	if err != nil || len(query["population"]) != 1 || len(query) < 1 {
		a.malformed(response, request)
		return
	}
	population, err := identity.ParsePopulation(query.Get("population"))
	if err != nil {
		a.malformed(response, request)
		return
	}
	returnTo := ""
	if values, found := query["return_to"]; found {
		if len(values) != 1 {
			a.malformed(response, request)
			return
		}
		returnTo = values[0]
	}
	result, err := a.identity.BeginLogin(request.Context(), identity.BeginLoginRequest{
		Population: population, ReturnTo: returnTo, CookieValue: optionalSessionCookie(request),
	})
	if err != nil {
		a.writeIdentityError(response, request, err)
		return
	}
	response.Header().Set("Location", result.AuthorizationURL)
	response.WriteHeader(http.StatusSeeOther)
}

func (a *App) completeLogin(response http.ResponseWriter, request *http.Request) {
	if requestHasBody(request) {
		a.malformed(response, request)
		return
	}
	query, err := exactQuery(request.URL.RawQuery, "code", "state", "iss", "session_state")
	if err != nil || len(query["code"]) != 1 || len(query["state"]) != 1 ||
		(query.Has("iss") && !validOIDCIssuer(query.Get("iss"))) ||
		(query.Has("session_state") && !validOIDCSessionState(query.Get("session_state"))) {
		clearSessionCookie(response)
		a.malformed(response, request)
		return
	}
	correlationID, ok := requestCorrelationID(request)
	if !ok {
		clearSessionCookie(response)
		a.writeProblem(response, request, http.StatusServiceUnavailable, "service-unavailable", "Service unavailable", "SERVICE_UNAVAILABLE", true)
		return
	}
	result, err := a.identity.CompleteLogin(request.Context(), identity.CompleteLoginRequest{
		State: query.Get("state"), Code: query.Get("code"),
		AuthorizationIssuer: query.Get("iss"),
		CorrelationID:       correlationID, ClientLabel: "browser",
	})
	if err != nil {
		clearSessionCookie(response)
		a.writeIdentityError(response, request, err)
		return
	}
	setSessionCookie(response, result.CookieValue, result.Session.AbsoluteExpiresAt)
	response.Header().Set("Location", a.webOrigin+result.ReturnTo)
	response.WriteHeader(http.StatusSeeOther)
}

func (a *App) currentPrincipal(response http.ResponseWriter, request *http.Request) {
	if request.URL.RawQuery != "" || requestHasBody(request) {
		a.malformed(response, request)
		return
	}
	authorizationValues := request.Header.Values("Authorization")
	if len(authorizationValues) > 0 {
		if len(authorizationValues) != 1 || optionalSessionCookie(request) != "" {
			a.writeIdentityError(response, request, identity.ErrAuthenticationRequired)
			return
		}
		machine, err := a.identity.AuthenticateAPICredential(
			request.Context(), authorizationValues[0], request.RemoteAddr,
		)
		a.recordCredentialAuthentication(request, machine, err)
		if err != nil {
			a.writeIdentityError(response, request, err)
			return
		}
		writeJSON(response, http.StatusOK, principalFromMachine(machine))
		return
	}
	cookie, err := sessionCookie(request)
	if err != nil {
		a.writeIdentityError(response, request, identity.ErrAuthenticationRequired)
		return
	}
	session, csrfToken, err := a.identity.Current(request.Context(), cookie)
	if err != nil {
		a.writeIdentityError(response, request, err)
		return
	}
	response.Header().Set(identity.CSRFHeaderName, csrfToken)
	writeJSON(response, http.StatusOK, principalFromSession(session))
}

func (a *App) recordCredentialAuthentication(
	request *http.Request,
	machine identity.MachinePrincipal,
	err error,
) {
	outcome := "success"
	switch {
	case errors.Is(err, identity.ErrCredentialRateLimited):
		outcome = "rate_limited"
	case errors.Is(err, identity.ErrAuthenticationRequired):
		outcome = "invalid"
	case err != nil:
		outcome = "unavailable"
	}
	safeAdd(a.credentialAuth, request.Context(), 1, metricapi.WithAttributes(
		attribute.String("atlas.identity.credential_auth_outcome", outcome),
	))
	if machine.AnomalousNetwork && err == nil {
		safeAdd(a.credentialAnomaly, request.Context(), 1, metricapi.WithAttributes(
			attribute.String("atlas.identity.credential_anomaly", "new_network_signal"),
		))
	}
	if machine.RateFallback {
		fallbackOutcome := "allowed"
		if err != nil {
			fallbackOutcome = "rejected"
		}
		safeAdd(a.credentialFallback, request.Context(), 1, metricapi.WithAttributes(
			attribute.String("atlas.outcome", fallbackOutcome),
		))
	}
	if errors.Is(err, identity.ErrCredentialRateLimited) {
		mode := "redis"
		if machine.RateFallback {
			mode = "local_fallback"
		}
		safeAdd(a.credentialRate, request.Context(), 1, metricapi.WithAttributes(
			attribute.String("atlas.identity.credential_rate_mode", mode),
		))
	}
}

func (a *App) logout(response http.ResponseWriter, request *http.Request) {
	if request.URL.RawQuery != "" || requestHasBody(request) {
		a.malformed(response, request)
		return
	}
	cookie, _ := sessionCookie(request)
	csrfToken, ok := singleHeader(request.Header, identity.CSRFHeaderName)
	if cookie != "" && !ok {
		a.writeIdentityError(response, request, identity.ErrCSRFValidationFailed)
		return
	}
	correlationID, ok := requestCorrelationID(request)
	if !ok {
		a.writeIdentityError(response, request, identity.ErrIdentityUnavailable)
		return
	}
	if err := a.identity.Logout(request.Context(), cookie, csrfToken, correlationID); err != nil {
		a.writeIdentityError(response, request, err)
		return
	}
	clearSessionCookie(response)
	response.WriteHeader(http.StatusNoContent)
}

func (a *App) listSessions(response http.ResponseWriter, request *http.Request) {
	if request.URL.RawQuery != "" || requestHasBody(request) {
		a.malformed(response, request)
		return
	}
	cookie, err := sessionCookie(request)
	if err != nil {
		a.writeIdentityError(response, request, identity.ErrAuthenticationRequired)
		return
	}
	sessions, err := a.identity.Sessions(request.Context(), cookie)
	if err != nil {
		a.writeIdentityError(response, request, err)
		return
	}
	data := make([]sessionResponse, 0, len(sessions))
	for _, session := range sessions {
		data = append(data, sessionFromSummary(session))
	}
	writeJSON(response, http.StatusOK, struct {
		Data []sessionResponse `json:"data"`
	}{Data: data})
}

func (a *App) revokeSession(response http.ResponseWriter, request *http.Request) {
	if request.URL.RawQuery != "" || requestHasBody(request) {
		a.malformed(response, request)
		return
	}
	cookie, err := sessionCookie(request)
	if err != nil {
		a.writeIdentityError(response, request, identity.ErrAuthenticationRequired)
		return
	}
	csrfToken, ok := singleHeader(request.Header, identity.CSRFHeaderName)
	if !ok {
		a.writeIdentityError(response, request, identity.ErrCSRFValidationFailed)
		return
	}
	targetText := strings.TrimPrefix(request.URL.Path, "/v1/sessions/")
	target, err := identifier.Parse(targetText)
	if err != nil || target.Prefix() != "ses" {
		a.writeIdentityError(response, request, identity.ErrSessionNotFound)
		return
	}
	correlationID, ok := requestCorrelationID(request)
	if !ok {
		a.writeIdentityError(response, request, identity.ErrIdentityUnavailable)
		return
	}
	result, err := a.identity.RevokeOne(
		request.Context(), cookie, csrfToken, target, correlationID,
	)
	if err != nil {
		a.writeIdentityError(response, request, err)
		return
	}
	if result.CurrentRevoked {
		clearSessionCookie(response)
	}
	response.WriteHeader(http.StatusNoContent)
}

func (a *App) revokeAllSessions(response http.ResponseWriter, request *http.Request) {
	if request.URL.RawQuery != "" {
		a.malformed(response, request)
		return
	}
	var body revokeAllRequest
	if err := decodeStrictJSON(request, &body); err != nil {
		a.malformed(response, request)
		return
	}
	cookie, err := sessionCookie(request)
	if err != nil {
		a.writeIdentityError(response, request, identity.ErrAuthenticationRequired)
		return
	}
	csrfToken, ok := singleHeader(request.Header, identity.CSRFHeaderName)
	if !ok {
		a.writeIdentityError(response, request, identity.ErrCSRFValidationFailed)
		return
	}
	idempotencyKey, ok := singleHeader(request.Header, "Idempotency-Key")
	if !ok {
		a.malformed(response, request)
		return
	}
	correlationID, ok := requestCorrelationID(request)
	if !ok {
		a.writeIdentityError(response, request, identity.ErrIdentityUnavailable)
		return
	}
	result, err := a.identity.RevokeAll(
		request.Context(), cookie, csrfToken, body.IncludeCurrent,
		idempotencyKey, correlationID,
	)
	if err != nil {
		a.writeIdentityError(response, request, err)
		return
	}
	if result.CurrentRevoked {
		clearSessionCookie(response)
	}
	response.WriteHeader(http.StatusNoContent)
}

func (a *App) revokeSessionForSecurity(response http.ResponseWriter, request *http.Request) {
	if request.URL.RawQuery != "" {
		a.malformed(response, request)
		return
	}
	var body adminRevokeSessionRequest
	if err := decodeStrictJSON(request, &body); err != nil {
		a.malformed(response, request)
		return
	}
	cookie, err := sessionCookie(request)
	if err != nil {
		a.writeIdentityError(response, request, identity.ErrAuthenticationRequired)
		return
	}
	csrfToken, ok := singleHeader(request.Header, identity.CSRFHeaderName)
	if !ok {
		a.writeIdentityError(response, request, identity.ErrCSRFValidationFailed)
		return
	}
	idempotencyKey, ok := singleHeader(request.Header, "Idempotency-Key")
	if !ok {
		a.malformed(response, request)
		return
	}
	targetText := strings.TrimSuffix(
		strings.TrimPrefix(request.URL.Path, "/v1/security/sessions/"),
		"/revocations",
	)
	target, err := identifier.Parse(targetText)
	if err != nil || target.Prefix() != "ses" {
		a.writeIdentityError(response, request, identity.ErrSessionNotFound)
		return
	}
	correlationID, ok := requestCorrelationID(request)
	if !ok {
		a.writeIdentityError(response, request, identity.ErrIdentityUnavailable)
		return
	}
	result, err := a.identity.RevokeForSecurity(
		request.Context(),
		identity.AdminRevokeSessionRequest{
			CookieValue: cookie, CSRFToken: csrfToken, TargetSessionID: target,
			Purpose: body.Purpose, Reason: body.Reason,
			IdempotencyKey: idempotencyKey, CorrelationID: correlationID,
		},
	)
	if !result.DecisionID.IsZero() {
		response.Header().Set("X-Authorization-Decision-Id", result.DecisionID.String())
		response.Header().Set("Idempotency-Replayed", strconv.FormatBool(result.Replay))
	}
	if err != nil {
		a.writeIdentityError(response, request, err)
		return
	}
	if result.CurrentRevoked {
		clearSessionCookie(response)
	}
	response.WriteHeader(http.StatusNoContent)
}

func (a *App) beginStepUp(response http.ResponseWriter, request *http.Request) {
	if request.URL.RawQuery != "" {
		a.malformed(response, request)
		return
	}
	var body stepUpRequest
	if err := decodeStrictJSON(request, &body); err != nil {
		a.malformed(response, request)
		return
	}
	cookie, err := sessionCookie(request)
	if err != nil {
		a.writeIdentityError(response, request, identity.ErrAuthenticationRequired)
		return
	}
	csrfToken, ok := singleHeader(request.Header, identity.CSRFHeaderName)
	if !ok {
		a.writeIdentityError(response, request, identity.ErrCSRFValidationFailed)
		return
	}
	idempotencyKey, ok := singleHeader(request.Header, "Idempotency-Key")
	if !ok {
		a.malformed(response, request)
		return
	}
	correlationID, ok := requestCorrelationID(request)
	if !ok {
		a.writeIdentityError(response, request, identity.ErrIdentityUnavailable)
		return
	}
	result, err := a.identity.BeginStepUp(request.Context(), identity.BeginStepUpRequest{
		CookieValue: cookie, CSRFToken: csrfToken, Action: body.Action,
		IdempotencyKey: idempotencyKey, CorrelationID: correlationID,
	})
	if err != nil {
		a.writeIdentityError(response, request, err)
		return
	}
	requiredAssurance := "stepped_up"
	if result.Population == identity.PopulationWorkforce {
		requiredAssurance = "phishing_resistant"
	}
	response.Header().Set("Location", result.AuthorizationURL)
	writeJSON(response, http.StatusCreated, stepUpResponse{
		ID: result.TransactionID.String(), Action: body.Action,
		RequiredAssurance: requiredAssurance, AuthorizationURL: result.AuthorizationURL,
		ExpiresAt: result.ExpiresAt.Format(time.RFC3339),
	})
}

func principalFromSession(session identity.Session) principalResponse {
	var tenant any
	if !session.TenantID.IsZero() {
		tenant = session.TenantID.String()
	}
	principalType := session.PrincipalType
	if principalType == "merchant" {
		principalType = "merchant_user"
	}
	return principalResponse{
		ID: session.PrincipalID.String(), Type: principalType,
		DisplayName: session.DisplayName, ActiveTenantID: tenant,
		Assurance:            session.Assurance.ContractValue(),
		Permissions:          append([]string{}, session.Permissions...),
		AuthorizationVersion: session.AuthorizationVersion,
		SessionExpiresAt:     session.AbsoluteExpiresAt.Format(time.RFC3339),
	}
}

func principalFromMachine(machine identity.MachinePrincipal) principalResponse {
	return principalResponse{
		ID: machine.PrincipalID.String(), Type: "machine", DisplayName: machine.DisplayName,
		ActiveTenantID: machine.TenantID.String(), Assurance: identity.AssuranceBaseline.ContractValue(),
		Permissions:          append([]string(nil), machine.Permissions...),
		AuthorizationVersion: machine.AuthorizationVersion, SessionExpiresAt: nil,
	}
}

func sessionFromSummary(session identity.SessionSummary) sessionResponse {
	var clientLabel any
	if session.ClientLabel != "" {
		clientLabel = session.ClientLabel
	}
	var revokedAt any
	if !session.RevokedAt.IsZero() {
		revokedAt = session.RevokedAt.Format(time.RFC3339)
	}
	return sessionResponse{
		ID: session.SessionID.String(), Population: string(session.Population),
		Assurance: session.Assurance.ContractValue(), Current: session.Current,
		ClientLabel: clientLabel, CreatedAt: session.CreatedAt.Format(time.RFC3339),
		LastSeenAt:        session.LastSeenAt.Format(time.RFC3339),
		IdleExpiresAt:     session.IdleExpiresAt.Format(time.RFC3339),
		AbsoluteExpiresAt: session.AbsoluteExpiresAt.Format(time.RFC3339),
		RevokedAt:         revokedAt,
	}
}

func (a *App) writeIdentityError(response http.ResponseWriter, request *http.Request, err error) {
	switch {
	case errors.Is(err, identity.ErrOIDCTransactionInvalid):
		a.writeProblem(response, request, http.StatusUnauthorized, "oidc-transaction-invalid", "Authentication required", "OIDC_TRANSACTION_INVALID", false)
	case errors.Is(err, identity.ErrSessionExpired):
		clearSessionCookie(response)
		a.writeProblem(response, request, http.StatusUnauthorized, "session-expired", "Authentication required", "SESSION_EXPIRED", false)
	case errors.Is(err, identity.ErrSessionRevoked):
		clearSessionCookie(response)
		a.writeProblem(response, request, http.StatusUnauthorized, "session-revoked", "Authentication required", "SESSION_REVOKED", false)
	case errors.Is(err, identity.ErrAuthenticationRequired):
		a.writeProblem(response, request, http.StatusUnauthorized, "authentication-required", "Authentication required", "AUTHENTICATION_REQUIRED", false)
	case errors.Is(err, identity.ErrCSRFValidationFailed):
		a.writeProblem(response, request, http.StatusForbidden, "csrf-validation-failed", "Action not authorized", "CSRF_VALIDATION_FAILED", false)
	case errors.Is(err, identity.ErrActionNotAuthorized):
		a.writeProblem(response, request, http.StatusForbidden, "action-not-authorized", "Action not authorized", "ACTION_NOT_AUTHORIZED", false)
	case errors.Is(err, identity.ErrStepUpRequired):
		a.writeProblem(response, request, http.StatusForbidden, "step-up-required", "Additional verification required", "STEP_UP_REQUIRED", false)
	case errors.Is(err, identity.ErrSessionNotFound):
		a.writeProblem(response, request, http.StatusNotFound, "not-found-or-concealed", "Not found", "NOT_FOUND_OR_CONCEALED", false)
	case errors.Is(err, identity.ErrOrganizationNotFound):
		a.writeProblem(response, request, http.StatusNotFound, "not-found-or-concealed", "Not found", "NOT_FOUND_OR_CONCEALED", false)
	case errors.Is(err, identity.ErrInvitationNotFound):
		a.writeProblem(response, request, http.StatusNotFound, "not-found-or-concealed", "Not found", "NOT_FOUND_OR_CONCEALED", false)
	case errors.Is(err, identity.ErrMembershipNotFound):
		a.writeProblem(response, request, http.StatusNotFound, "not-found-or-concealed", "Not found", "NOT_FOUND_OR_CONCEALED", false)
	case errors.Is(err, identity.ErrCredentialNotFound):
		a.writeProblem(response, request, http.StatusNotFound, "not-found-or-concealed", "Not found", "NOT_FOUND_OR_CONCEALED", false)
	case errors.Is(err, identity.ErrMembershipPreconditionFailed):
		a.writeProblem(response, request, http.StatusPreconditionFailed, "precondition-failed", "Precondition failed", "MEMBERSHIP_PRECONDITION_FAILED", false)
	case errors.Is(err, identity.ErrMembershipApprovalRequired):
		a.writeProblem(response, request, http.StatusConflict, "approval-required", "Conflict", "MEMBERSHIP_APPROVAL_REQUIRED", false)
	case errors.Is(err, identity.ErrMembershipAdministratorRemovalUnavailable):
		a.writeProblem(response, request, http.StatusConflict, "conflict", "Conflict", "MEMBERSHIP_ADMINISTRATOR_REMOVAL_UNAVAILABLE", false)
	case errors.Is(err, identity.ErrSessionConflict):
		a.writeProblem(response, request, http.StatusConflict, "conflict", "Conflict", "CONFLICT", false)
	case errors.Is(err, identity.ErrCredentialConflict):
		a.writeProblem(response, request, http.StatusConflict, "conflict", "Conflict", "API_CREDENTIAL_CONFLICT", false)
	case errors.Is(err, identity.ErrCredentialRateLimited):
		response.Header().Set("Retry-After", strconv.Itoa(int(identity.CredentialRateWindow/time.Second)))
		a.writeProblem(response, request, http.StatusTooManyRequests, "rate-limited", "Too many requests", "RATE_LIMITED", true)
	case errors.Is(err, identity.ErrIdempotencyConflict):
		a.writeProblem(response, request, http.StatusConflict, "idempotency-conflict", "Conflict", "IDEMPOTENCY_KEY_REUSED_WITH_DIFFERENT_REQUEST", false)
	case errors.Is(err, identity.ErrIdempotencyInProgress):
		a.writeProblem(response, request, http.StatusConflict, "idempotency-in-progress", "Conflict", "IDEMPOTENCY_REQUEST_IN_PROGRESS", true)
	case errors.Is(err, identity.ErrInputInvalid):
		a.malformed(response, request)
	case errors.Is(err, identity.ErrValidationFailed):
		a.writeProblem(response, request, http.StatusUnprocessableEntity, "validation-failed", "Validation failed", "VALIDATION_FAILED", false)
	default:
		a.writeProblem(response, request, http.StatusServiceUnavailable, "service-unavailable", "Service unavailable", "SERVICE_UNAVAILABLE", true)
	}
}

func (a *App) malformed(response http.ResponseWriter, request *http.Request) {
	a.writeProblem(response, request, http.StatusBadRequest, "request-malformed", "Malformed request", "REQUEST_MALFORMED", false)
}

func exactQuery(raw string, allowed ...string) (url.Values, error) {
	values, err := url.ParseQuery(raw)
	if err != nil {
		return nil, err
	}
	allowlist := make(map[string]struct{}, len(allowed))
	for _, key := range allowed {
		allowlist[key] = struct{}{}
	}
	for key, entries := range values {
		if _, ok := allowlist[key]; !ok || len(entries) != 1 || entries[0] == "" {
			return nil, errors.New("query is malformed")
		}
	}
	return values, nil
}

func validOIDCIssuer(value string) bool {
	if len(value) < 12 || len(value) > 2048 {
		return false
	}
	parsed, err := url.Parse(value)
	return err == nil &&
		(parsed.Scheme == "http" || parsed.Scheme == "https") &&
		parsed.Host != "" &&
		parsed.Path != "" &&
		parsed.User == nil &&
		parsed.RawQuery == "" &&
		parsed.Fragment == "" &&
		parsed.String() == value
}

func validOIDCSessionState(value string) bool {
	if len(value) == 0 || len(value) > 512 {
		return false
	}
	for _, character := range value {
		if (character >= 'A' && character <= 'Z') ||
			(character >= 'a' && character <= 'z') ||
			(character >= '0' && character <= '9') ||
			character == '.' || character == '_' || character == '~' || character == '-' {
			continue
		}
		return false
	}
	return true
}

func sessionCookie(request *http.Request) (string, error) {
	var value string
	for _, cookie := range request.Cookies() {
		if cookie.Name != identity.SessionCookieName {
			continue
		}
		if value != "" || cookie.Value == "" {
			return "", errors.New("session cookie is ambiguous")
		}
		value = cookie.Value
	}
	if value == "" {
		return "", errors.New("session cookie is absent")
	}
	return value, nil
}

func optionalSessionCookie(request *http.Request) string {
	value, err := sessionCookie(request)
	if err != nil {
		return ""
	}
	return value
}

func singleHeader(headers http.Header, name string) (string, bool) {
	values := headers.Values(name)
	if len(values) != 1 {
		return "", false
	}
	value := strings.TrimSpace(values[0])
	return value, value != ""
}

func optionalAuthorizationPurpose(headers http.Header) (string, bool) {
	values := headers.Values("X-Atlas-Purpose")
	if len(values) == 0 {
		return "", true
	}
	if len(values) != 1 || len(values[0]) < 3 || len(values[0]) > 64 ||
		strings.TrimSpace(values[0]) != values[0] {
		return "", false
	}
	for _, character := range values[0] {
		if (character < 'a' || character > 'z') && character != '_' {
			return "", false
		}
	}
	return values[0], true
}

func requestCorrelationID(request *http.Request) (identifier.ID, bool) {
	state, found := requestContextFrom(request.Context())
	if !found {
		return identifier.ID{}, false
	}
	return state.correlation.CorrelationID(), true
}

func decodeStrictJSON(request *http.Request, destination any) error {
	mediaType, _, err := mime.ParseMediaType(request.Header.Get("Content-Type"))
	if err != nil || mediaType != "application/json" || !requestHasBody(request) {
		return errors.New("JSON request is malformed")
	}
	decoder := json.NewDecoder(request.Body)
	decoder.DisallowUnknownFields()
	if err := decoder.Decode(destination); err != nil {
		return err
	}
	var trailing any
	if err := decoder.Decode(&trailing); !errors.Is(err, io.EOF) {
		return errors.New("JSON request has trailing content")
	}
	return nil
}

func setSessionCookie(response http.ResponseWriter, value string, expires time.Time) {
	http.SetCookie(response, &http.Cookie{
		Name: identity.SessionCookieName, Value: value, Path: "/",
		Expires:  expires.UTC(),
		HttpOnly: true, Secure: true, SameSite: http.SameSiteLaxMode,
	})
}

func clearSessionCookie(response http.ResponseWriter) {
	http.SetCookie(response, &http.Cookie{
		Name: identity.SessionCookieName, Value: "", Path: "/",
		Expires: time.Unix(1, 0).UTC(), MaxAge: -1,
		HttpOnly: true, Secure: true, SameSite: http.SameSiteLaxMode,
	})
}

func validateWebOrigin(value string) error {
	parsed, err := url.Parse(value)
	if err != nil || parsed.Scheme == "" || parsed.Host == "" || parsed.User != nil ||
		parsed.RawQuery != "" || parsed.Fragment != "" ||
		(parsed.Path != "" && parsed.Path != "/") ||
		(parsed.Scheme != "http" && parsed.Scheme != "https") ||
		parsed.Scheme+"://"+parsed.Host != value {
		return errors.New("web origin must be a canonical exact HTTP origin")
	}
	return nil
}

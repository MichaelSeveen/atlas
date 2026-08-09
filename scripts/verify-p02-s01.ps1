[CmdletBinding()]
param(
    [Parameter()]
    [string]$CatalogueRelativePath = 'evidence/phase-02/architecture/P02-S01-evidence-catalogue-precommit.json'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$repositoryRoot = [IO.Path]::GetFullPath((Split-Path -Parent $PSScriptRoot))
$planPath = Join-Path $repositoryRoot 'docs/engineering/PHASE-02-PLAN.md'
$reportPath = Join-Path $repositoryRoot 'evidence/phase-02/architecture/S01-canonical-audit-and-execution-planning.md'
$policyPath = Join-Path $repositoryRoot 'docs/engineering/phase-02-evidence-policy.json'
$traceabilityPath = Join-Path $repositoryRoot 'docs/atlas-prd/06-governance/REQUIREMENTS_TRACEABILITY.csv'
$openAPIPath = Join-Path $repositoryRoot 'docs/atlas-prd/03-contracts/openapi.yaml'
$runtimeRoutesPath = Join-Path $repositoryRoot 'cmd/api/internal/server/handlers.go'
$cataloguePath = Join-Path $repositoryRoot $CatalogueRelativePath

$expectedRequirements = @(
    'CUS-001', 'CUS-002', 'CUS-003', 'CUS-004', 'CUS-005',
    'CUS-030', 'CUS-031', 'CUS-032', 'CUS-033',
    'KYC-001', 'KYC-002', 'KYC-003', 'KYC-004', 'KYC-005', 'KYC-006', 'KYC-007', 'KYC-008',
    'PRV-010', 'PRV-011', 'PRV-012', 'PRV-013', 'PRV-014',
    'PRV-020', 'PRV-021', 'PRV-022', 'PRV-023'
)

$expectedOperations = @(
    'GET /v1/customers/{customer_id}',
    'PATCH /v1/customers/{customer_id}',
    'GET /v1/customers/{customer_id}/contact-points',
    'POST /v1/customers/{customer_id}/contact-change-requests',
    'GET /v1/kyc/cases/{case_id}',
    'POST /v1/kyc/cases',
    'POST /v1/kyc/cases/{case_id}/submissions',
    'POST /v1/kyc/cases/{case_id}/decisions',
    'GET /v1/privacy/notices/current',
    'POST /v1/privacy/acknowledgements',
    'GET /v1/customers/{customer_id}/restrictions',
    'POST /v1/customers/{customer_id}/restriction-requests'
)

$expectedPaths = @(
    '/v1/customers/{customer_id}',
    '/v1/customers/{customer_id}/contact-points',
    '/v1/customers/{customer_id}/contact-change-requests',
    '/v1/kyc/cases/{case_id}',
    '/v1/kyc/cases',
    '/v1/kyc/cases/{case_id}/submissions',
    '/v1/kyc/cases/{case_id}/decisions',
    '/v1/privacy/notices/current',
    '/v1/privacy/acknowledgements',
    '/v1/customers/{customer_id}/restrictions',
    '/v1/customers/{customer_id}/restriction-requests'
)

function Get-CurrentSourceIdentity {
    $revision = (& git -C $repositoryRoot rev-parse HEAD 2>$null | Out-String).Trim()
    if ($LASTEXITCODE -ne 0 -or $revision -notmatch '^[a-f0-9]{40}$') {
        throw 'P02-S01 evidence requires a valid 40-hex Git base revision.'
    }
    $changes = (& git -C $repositoryRoot status --porcelain=v1 --untracked-files=normal | Out-String).Trim()
    if ($changes.Length -eq 0) { return $revision }
    return "UNCOMMITTED_WORKTREE(base=$revision)"
}

function Get-AcceptedCatalogueSource([string]$DeclaredSource) {
    $currentSource = Get-CurrentSourceIdentity
    if ($DeclaredSource -eq $currentSource) { return $DeclaredSource }

    if ($currentSource -match '^[a-f0-9]{40}$' -and
        $DeclaredSource -match '^UNCOMMITTED_WORKTREE\(base=([a-f0-9]{40})\)$') {
        $baseRevision = $Matches[1]
        & git -C $repositoryRoot merge-base --is-ancestor $baseRevision $currentSource
        if ($LASTEXITCODE -eq 0) { return $DeclaredSource }
    }
    throw "Stale evidence source identity: $DeclaredSource"
}

function Test-SafeRelativePath([string]$Relative) {
    if ([string]::IsNullOrWhiteSpace($Relative) -or [IO.Path]::IsPathRooted($Relative)) { return $false }
    $normalized = $Relative.Replace('\', '/')
    if ($normalized -match '(^|/)\.\.(/|$)') { return $false }
    $resolved = [IO.Path]::GetFullPath((Join-Path $repositoryRoot $Relative))
    $rootPrefix = $repositoryRoot.TrimEnd('\', '/') + [IO.Path]::DirectorySeparatorChar
    return $resolved.StartsWith($rootPrefix, [StringComparison]::OrdinalIgnoreCase)
}

function Copy-JsonObject([object]$Value) {
    return ($Value | ConvertTo-Json -Depth 30 | ConvertFrom-Json)
}

function Copy-Rows([object[]]$Rows) {
    return @(Copy-JsonObject $Rows)
}

function Assert-PlanningArtifacts(
    [string]$Plan,
    [string]$Report,
    [object[]]$Rows,
    [string]$OpenAPI,
    [string]$RuntimeRoutes,
    [object]$Policy
) {
    $phaseRows = @($Rows | Where-Object { $_.Phase -eq 'PHASE-02_CUSTOMER_KYC_PRIVACY' })
    if ($phaseRows.Count -ne 26) {
        throw "Phase 02 traceability row count is $($phaseRows.Count), expected 26."
    }
    $actualIDs = @($phaseRows | ForEach-Object { [string]$_.'Requirement ID' } | Sort-Object)
    $wantedIDs = @($expectedRequirements | Sort-Object)
    if (($actualIDs -join ',') -ne ($wantedIDs -join ',')) {
        throw 'Phase 02 traceability requirement inventory is not the exact canonical 26-ID set.'
    }
    $badStatus = @($phaseRows | Where-Object { $_.Status -ne 'Planned' })
    if ($badStatus.Count -ne 0) {
        throw "Every Phase 02 row must remain Planned in P02-S01; found $($badStatus[0].'Requirement ID')=$($badStatus[0].Status)."
    }

    foreach ($requirement in $expectedRequirements) {
        if (-not $Plan.Contains($requirement)) {
            throw "Phase 02 plan is missing requirement $requirement."
        }
        if (-not $Report.Contains($requirement)) {
            throw "P02-S01 audit report is missing requirement $requirement."
        }
    }
    foreach ($operation in $expectedOperations) {
        if (-not $Plan.Contains($operation) -or -not $Report.Contains($operation)) {
            throw "P02-S01 planning evidence is missing proposed operation $operation."
        }
    }
    foreach ($path in $expectedPaths) {
        if ($OpenAPI.Contains("  ${path}:")) {
            throw "Phase 02 path was invented in OpenAPI during planning-only P02-S01: $path"
        }
        if ($RuntimeRoutes.Contains('"' + $path + '"')) {
            throw "Phase 02 runtime route was implemented during planning-only P02-S01: $path"
        }
    }

    if ($Plan -match '(?im)^\s*-\s*\*\*OpenAPI implementation:\*\*\s*(implemented|present|enabled)') {
        throw 'P02-S01 contains an invented OpenAPI implementation claim.'
    }
    if ($Plan -match '(?im)^\s*-\s*\*\*P02-S01 financial runtime:\*\*\s*(implemented|present|enabled)') {
        throw 'P02-S01 leaks forbidden financial runtime scope.'
    }

    foreach ($decisionNumber in 1..24) {
        $decision = 'P02-D{0:D2}' -f $decisionNumber
        if (-not $Plan.Contains($decision)) {
            throw "Phase 02 decision register is missing $decision."
        }
    }
    foreach ($threat in @('THR-009', 'THR-022', 'THR-026', 'THR-027', 'THR-028', 'THR-037', 'THR-043', 'THR-045', 'THR-050')) {
        if (-not $Plan.Contains($threat)) { throw "Phase 02 plan is missing mandatory threat $threat." }
    }
    foreach ($risk in @('RSK-005', 'RSK-006', 'RSK-007', 'RSK-009', 'RSK-014', 'RSK-015', 'RSK-017', 'RSK-022', 'RSK-024', 'RSK-025', 'RSK-027', 'RSK-028', 'RSK-029', 'RSK-030', 'RSK-031', 'RSK-032')) {
        if (-not $Plan.Contains($risk)) { throw "Phase 02 plan is missing mandatory risk $risk." }
    }
    if (-not $Plan.Contains('| 15 | Explanation uses stored policy/factors')) {
        throw 'Phase 02 plan does not disposition all 15 tests most agents will skip.'
    }
    if (-not $Plan.Contains('all 26 Phase 02 rows remain `Planned`') -or
        -not $Report.Contains('All 26 traceability rows remain `Planned`')) {
        throw 'P02-S01 planning-only traceability limitation is missing.'
    }
    foreach ($boundary in @(
        'PostgreSQL', 'Redis', 'browser', 'caller-transaction', 'at-least-once',
        'Independent human review', 'real funds or real identity data'
    )) {
        if (-not $Plan.Contains($boundary)) { throw "Phase 02 plan is missing boundary language: $boundary" }
    }
    if (-not $Plan.Contains('f28bac694d7dacd4ec3b23f69f258ee9da524a30') -or
        -not $Plan.Contains('a5c16a2830854905600f0710a2bfb48b35a2a7b6')) {
        throw 'Phase 02 plan is not bound to the audited source revision and tree.'
    }
    if (-not $Report.Contains('EVD-P02-S01-AUDIT') -or
        -not $Report.Contains('UNCOMMITTED_WORKTREE(base=f28bac694d7dacd4ec3b23f69f258ee9da524a30)')) {
        throw 'P02-S01 audit evidence identity is incomplete.'
    }

    if ($Policy.schema_version -ne 1 -or
        $Policy.phase -ne 'PHASE-02_CUSTOMER_KYC_PRIVACY' -or
        $Policy.scope -ne 'P02-S01-planning-only' -or
        $Policy.predecessor.phase_01_implementation -ne '067a31607dc173f02cb628db1f380f88ab2d411f' -or
        $Policy.predecessor.phase_01_evidence_binding -ne 'ea901dba10821ef8ce9ff3b8f04a34f908d6261a' -or
        $Policy.predecessor.rebind_for_phase_02 -ne $false) {
        throw 'Phase 02 evidence continuity policy is invalid.'
    }
    $canaries = @($Policy.required_canaries | ForEach-Object { [string]$_ })
    foreach ($requiredCanary in @(
        'missing-phase-02-requirement', 'invented-openapi-implementation-claim',
        'financial-runtime-scope-leak', 'unsafe-artifact-path', 'stale-source-identity',
        'falsely-verified-traceability-row', 'artifact-tamper', 'duplicate-evidence-id'
    )) {
        if ($requiredCanary -notin $canaries) {
            throw "Phase 02 evidence policy is missing canary $requiredCanary."
        }
    }
}

function Assert-Catalogue([object]$Catalogue, [string]$AcceptedSource, [bool]$VerifyFiles) {
    if ($Catalogue.schema_version -ne 1 -or
        $Catalogue.phase -ne 'PHASE-02_CUSTOMER_KYC_PRIVACY' -or
        $Catalogue.slice -ne 'P02-S01') {
        throw 'P02-S01 evidence catalogue identity is invalid.'
    }
    if ([string]$Catalogue.source_revision -ne $AcceptedSource) {
        throw "Stale evidence source identity: $($Catalogue.source_revision)"
    }
    if ([string]::IsNullOrWhiteSpace([string]$Catalogue.sanitization)) {
        throw 'P02-S01 evidence catalogue requires a sanitization statement.'
    }

    $seen = @{}
    foreach ($artifact in @($Catalogue.artifacts)) {
        $evidenceID = [string]$artifact.evidence_id
        if ($evidenceID -notmatch '^EVD-P02-S01-[A-Z0-9-]+$') {
            throw "Invalid P02-S01 evidence ID: $evidenceID"
        }
        if ($seen.ContainsKey($evidenceID)) { throw "Duplicate evidence ID: $evidenceID" }
        $seen[$evidenceID] = $true
        if (-not (Test-SafeRelativePath ([string]$artifact.path))) {
            throw "Unsafe artifact path: $($artifact.path)"
        }
        if ([string]$artifact.sha256 -notmatch '^[a-f0-9]{64}$') {
            throw "Invalid artifact digest for $evidenceID"
        }
        if ($artifact.result -ne 'PASS') { throw "Artifact does not pass: $evidenceID" }
        if (@($artifact.requirements).Count -eq 0 -or @($artifact.threats).Count -eq 0 -or
            [string]::IsNullOrWhiteSpace([string]$artifact.reproduce) -or
            [string]::IsNullOrWhiteSpace([string]$artifact.limitation) -or
            [string]::IsNullOrWhiteSpace([string]$artifact.revalidate_by)) {
            throw "Evidence metadata is incomplete for $evidenceID"
        }
        if ($VerifyFiles) {
            $artifactPath = Join-Path $repositoryRoot ([string]$artifact.path)
            if (-not (Test-Path -LiteralPath $artifactPath -PathType Leaf)) {
                throw "Missing evidence artifact: $($artifact.path)"
            }
            $actual = (Get-FileHash -LiteralPath $artifactPath -Algorithm SHA256).Hash.ToLowerInvariant()
            if ($actual -ne [string]$artifact.sha256) {
                throw "Evidence artifact digest mismatch: $evidenceID"
            }
        }
    }
    if ($seen.Count -lt 8) { throw 'P02-S01 evidence catalogue is incomplete.' }
}

function Assert-PlanningCanaryRejected(
    [scriptblock]$Assertion,
    [string]$Label
) {
    $rejected = $false
    try { & $Assertion }
    catch { $rejected = $true }
    if (-not $rejected) { throw "P02-S01 planning canary was accepted: $Label" }
    Write-Output "p02_s01_canary=$Label`:PASS(rejected)"
}

function Assert-CatalogueCanaryRejected(
    [scriptblock]$Mutation,
    [string]$Label,
    [string]$AcceptedSource
) {
    $candidate = Copy-JsonObject $script:catalogue
    & $Mutation $candidate
    $rejected = $false
    try { Assert-Catalogue $candidate $AcceptedSource $true }
    catch { $rejected = $true }
    if (-not $rejected) { throw "P02-S01 evidence canary was accepted: $Label" }
    Write-Output "p02_s01_evidence_canary=$Label`:PASS(rejected)"
}

Push-Location -LiteralPath $repositoryRoot
try {
    foreach ($requiredPath in @($planPath, $reportPath, $policyPath, $traceabilityPath, $openAPIPath, $runtimeRoutesPath, $cataloguePath)) {
        if (-not (Test-Path -LiteralPath $requiredPath -PathType Leaf)) {
            throw "Required P02-S01 artifact is missing: $requiredPath"
        }
    }

    $plan = Get-Content -LiteralPath $planPath -Raw
    $report = Get-Content -LiteralPath $reportPath -Raw
    $policy = Get-Content -LiteralPath $policyPath -Raw | ConvertFrom-Json
    $rows = @(Import-Csv -LiteralPath $traceabilityPath)
    $openAPI = Get-Content -LiteralPath $openAPIPath -Raw
    $runtimeRoutes = Get-Content -LiteralPath $runtimeRoutesPath -Raw
    Assert-PlanningArtifacts $plan $report $rows $openAPI $runtimeRoutes $policy

    $script:catalogue = Get-Content -LiteralPath $cataloguePath -Raw | ConvertFrom-Json
    $currentSource = Get-CurrentSourceIdentity
    $acceptedSource = Get-AcceptedCatalogueSource ([string]$script:catalogue.source_revision)
    Assert-Catalogue $script:catalogue $acceptedSource $true

    $sidecarPath = "$cataloguePath.sha256"
    if (-not (Test-Path -LiteralPath $sidecarPath -PathType Leaf)) {
        throw 'P02-S01 evidence catalogue sidecar is missing.'
    }
    $expectedCatalogueHash = ((Get-Content -LiteralPath $sidecarPath -Raw).Trim() -split '\s+')[0].ToLowerInvariant()
    $actualCatalogueHash = (Get-FileHash -LiteralPath $cataloguePath -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($expectedCatalogueHash -ne $actualCatalogueHash) {
        throw 'P02-S01 evidence catalogue sidecar digest mismatch.'
    }

    $missingRequirementPlan = $plan.Replace('CUS-001', 'CUS-X01')
    Assert-PlanningCanaryRejected {
        Assert-PlanningArtifacts $missingRequirementPlan $report $rows $openAPI $runtimeRoutes $policy
    } 'missing-phase-02-requirement'

    $inventedClaimPlan = $plan + "`n- **OpenAPI implementation:** implemented`n"
    Assert-PlanningCanaryRejected {
        Assert-PlanningArtifacts $inventedClaimPlan $report $rows $openAPI $runtimeRoutes $policy
    } 'invented-openapi-implementation-claim'

    $financialLeakPlan = $plan + "`n- **P02-S01 financial runtime:** enabled`n"
    Assert-PlanningCanaryRejected {
        Assert-PlanningArtifacts $financialLeakPlan $report $rows $openAPI $runtimeRoutes $policy
    } 'financial-runtime-scope-leak'

    $verifiedRows = Copy-Rows $rows
    $verifiedRow = $verifiedRows | Where-Object { $_.'Requirement ID' -eq 'CUS-001' } | Select-Object -First 1
    $verifiedRow.Status = 'Verified'
    Assert-PlanningCanaryRejected {
        Assert-PlanningArtifacts $plan $report $verifiedRows $openAPI $runtimeRoutes $policy
    } 'falsely-verified-traceability-row'

    Assert-CatalogueCanaryRejected { param($c) $c.artifacts[0].path = '../escape.txt' } `
        'unsafe-artifact-path' $acceptedSource
    Assert-CatalogueCanaryRejected { param($c) $c.source_revision = ('0' * 40) } `
        'stale-source-identity' $acceptedSource
    Assert-CatalogueCanaryRejected { param($c) $c.artifacts[0].sha256 = ('0' * 64) } `
        'artifact-tamper' $acceptedSource
    Assert-CatalogueCanaryRejected {
        param($c)
        $c.artifacts = @($c.artifacts) + @(Copy-JsonObject $c.artifacts[0])
    } 'duplicate-evidence-id' $acceptedSource

    & go test ./internal/architecture -run '^(TestCanonicalPRDManifest|TestPhase02KickoffPromptIsCompleteAndFailClosed)$' -count=1
    if ($LASTEXITCODE -ne 0) { throw 'Canonical PRD manifest or Phase 02 handoff policy regression failed.' }

    Write-Output 'p02_s01_requirements=PLANNED(26/26)'
    Write-Output 'p02_s01_openapi_operations=ABSENT(12/12,decision-gap)'
    Write-Output 'p02_s01_runtime=ABSENT(customer,kyc,privacy,retention,restrictions,financial)'
    Write-Output "p02_s01_source=$currentSource"
    Write-Output "p02_s01_evidence_source=$acceptedSource"
    Write-Output 'p02_s01_evidence_integrity=PASS'
    Write-Output 'p02_s01_verification=PASS'
}
finally {
    Pop-Location
}

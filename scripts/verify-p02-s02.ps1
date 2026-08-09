[CmdletBinding()]
param(
    [Parameter()]
    [string]$CatalogueRelativePath = 'evidence/phase-02/architecture/P02-S02-evidence-catalogue-precommit.json'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$repositoryRoot = [IO.Path]::GetFullPath((Split-Path -Parent $PSScriptRoot))
$cataloguePath = Join-Path $repositoryRoot $CatalogueRelativePath
$policyPath = Join-Path $repositoryRoot 'docs/atlas-prd/03-contracts/customer-kyc-privacy-policy.json'
$evidencePolicyPath = Join-Path $repositoryRoot 'docs/engineering/phase-02-s02-evidence-policy.json'
$traceabilityPath = Join-Path $repositoryRoot 'docs/atlas-prd/06-governance/REQUIREMENTS_TRACEABILITY.csv'
$openAPIPath = Join-Path $repositoryRoot 'docs/atlas-prd/03-contracts/openapi.yaml'
$asyncAPIPath = Join-Path $repositoryRoot 'docs/atlas-prd/03-contracts/asyncapi.yaml'
$runtimeRoutesPath = Join-Path $repositoryRoot 'cmd/api/internal/server/handlers.go'
$planningCommit = '0fc2848516a03151bb0fc96da653be5655d74a6b'
$temporaryRoot = Join-Path $repositoryRoot '.tmp/p02-s02-verifier'

$env:GOTELEMETRY = 'off'
$env:GOCACHE = Join-Path $repositoryRoot '.tmp/go-build'
$env:GOMODCACHE = Join-Path $repositoryRoot '.tmp/go-mod'

$expectedRequirements = @(
    'CUS-001', 'CUS-002', 'CUS-003', 'CUS-004', 'CUS-005',
    'CUS-030', 'CUS-031', 'CUS-032', 'CUS-033',
    'KYC-001', 'KYC-002', 'KYC-003', 'KYC-004', 'KYC-005', 'KYC-006', 'KYC-007', 'KYC-008',
    'PRV-010', 'PRV-011', 'PRV-012', 'PRV-013', 'PRV-014',
    'PRV-020', 'PRV-021', 'PRV-022', 'PRV-023'
)

$expectedRuntimeAbsentPaths = @(
    '/v1/customers',
    '/v1/customers/{customer_id}',
    '/v1/customers/{customer_id}/contact-points',
    '/v1/customers/{customer_id}/contact-change-requests',
    '/v1/kyc/cases',
    '/v1/kyc/cases/{case_id}',
    '/v1/provider-callbacks/kyc',
    '/v1/privacy/notices/current',
    '/v1/privacy/acknowledgements',
    '/v1/privacy/preferences',
    '/v1/privacy/retention-runs',
    '/v1/customers/{customer_id}/restrictions',
    '/v1/customers/{customer_id}/restriction-requests'
)

function Invoke-NativeChecked([string]$Command, [string[]]$Arguments = @(), [string]$WorkingDirectory = $repositoryRoot) {
    Push-Location -LiteralPath $WorkingDirectory
    try {
        & $Command @Arguments
        if ($LASTEXITCODE -ne 0) { throw "Command failed: $Command $($Arguments -join ' ')" }
    }
    finally {
        Pop-Location
    }
}

function Get-CurrentSourceIdentity {
    $revision = (& git -C $repositoryRoot rev-parse HEAD 2>$null | Out-String).Trim()
    if ($LASTEXITCODE -ne 0 -or $revision -notmatch '^[a-f0-9]{40}$') {
        throw 'P02-S02 evidence requires a valid 40-hex Git base revision.'
    }
    $changes = (& git -C $repositoryRoot status --porcelain=v1 --untracked-files=normal | Out-String).Trim()
    if ($changes.Length -eq 0) { return $revision }
    return "UNCOMMITTED_WORKTREE(base=$revision)"
}

function Get-AcceptedCatalogueSource([string]$DeclaredSource, [string]$CurrentSource) {
    if ($DeclaredSource -eq $CurrentSource) { return $DeclaredSource }
    if ($CurrentSource -match '^[a-f0-9]{40}$' -and
        $DeclaredSource -match '^UNCOMMITTED_WORKTREE\(base=([a-f0-9]{40})\)$') {
        $baseRevision = $Matches[1]
        & git -C $repositoryRoot merge-base --is-ancestor $baseRevision $CurrentSource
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
    return ($Value | ConvertTo-Json -Depth 40 | ConvertFrom-Json)
}

function Assert-RuntimeBoundaries([string]$RuntimeRoutes, [string]$AsyncAPI) {
    foreach ($path in $expectedRuntimeAbsentPaths) {
        if ($RuntimeRoutes.Contains('"' + $path + '"')) { throw "P02-S02 runtime route leak: $path" }
    }
    foreach ($event in @('customer.restriction.changed.v1', 'data_rights.request.status_changed.v1', 'kyc.case.changed.v1')) {
        if ($AsyncAPI.Contains($event)) { throw "P02-S02 AsyncAPI event leak: $event" }
    }
}

function Assert-BoundaryCanaryRejected([string]$RuntimeRoutes, [string]$AsyncAPI, [string]$Label) {
    $rejected = $false
    try { Assert-RuntimeBoundaries $RuntimeRoutes $AsyncAPI }
    catch { $rejected = $true }
    if (-not $rejected) { throw "P02-S02 boundary canary was accepted: $Label" }
    Write-Output "p02_s02_boundary_canary=$Label`:PASS(rejected)"
}

function Assert-Phase02Rows([object[]]$Rows) {
    if ($Rows.Count -ne 26) { throw "Phase 02 row count is $($Rows.Count), expected 26." }
    $actualIDs = @($Rows | ForEach-Object { [string]$_.'Requirement ID' } | Sort-Object)
    if (($actualIDs -join ',') -ne (@($expectedRequirements | Sort-Object) -join ',')) { throw 'Phase 02 requirement inventory drifted.' }
    $verified = @($Rows | Where-Object { $_.Status -ne 'Planned' })
    if ($verified.Count -ne 0) { throw "P02-S02 contract evidence cannot mark $($verified[0].'Requirement ID') $($verified[0].Status)." }
}

function Assert-Catalogue([object]$Catalogue, [string]$ExpectedSource, [bool]$VerifyFiles) {
    if ($Catalogue.schema_version -ne 1 -or
        $Catalogue.phase -ne 'PHASE-02_CUSTOMER_KYC_PRIVACY' -or
        $Catalogue.slice -ne 'P02-S02' -or
        [string]$Catalogue.source_revision -ne $ExpectedSource) {
        throw 'P02-S02 evidence catalogue identity is invalid or stale.'
    }
    if ([string]::IsNullOrWhiteSpace([string]$Catalogue.sanitization)) {
        throw 'P02-S02 evidence catalogue requires a sanitization statement.'
    }
    $seen = @{}
    foreach ($artifact in @($Catalogue.artifacts)) {
        $evidenceID = [string]$artifact.evidence_id
        if ($evidenceID -notmatch '^EVD-P02-S02-[A-Z0-9-]+$') { throw "Invalid evidence ID: $evidenceID" }
        if ($seen.ContainsKey($evidenceID)) { throw "Duplicate evidence ID: $evidenceID" }
        $seen[$evidenceID] = $true
        if (-not (Test-SafeRelativePath ([string]$artifact.path))) { throw "Unsafe artifact path: $($artifact.path)" }
        if ([string]$artifact.sha256 -notmatch '^[a-f0-9]{64}$') { throw "Invalid artifact digest: $evidenceID" }
        if ($artifact.result -ne 'PASS' -or @($artifact.requirements).Count -eq 0 -or @($artifact.threats).Count -eq 0 -or
            [string]::IsNullOrWhiteSpace([string]$artifact.reproduce) -or
            [string]::IsNullOrWhiteSpace([string]$artifact.limitation) -or
            [string]::IsNullOrWhiteSpace([string]$artifact.revalidate_by)) {
            throw "Incomplete evidence metadata: $evidenceID"
        }
        if ($VerifyFiles) {
            $path = Join-Path $repositoryRoot ([string]$artifact.path)
            if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "Missing evidence artifact: $($artifact.path)" }
            $actual = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant()
            if ($actual -ne [string]$artifact.sha256) { throw "Evidence artifact digest mismatch: $evidenceID" }
        }
    }
    if ($seen.Count -lt 10) { throw 'P02-S02 evidence catalogue is incomplete.' }
}

function Assert-CatalogueCanaryRejected([scriptblock]$Mutation, [string]$Label, [object]$Original, [string]$ExpectedSource) {
    $candidate = Copy-JsonObject $Original
    & $Mutation $candidate
    $rejected = $false
    try { Assert-Catalogue $candidate $ExpectedSource $true }
    catch { $rejected = $true }
    if (-not $rejected) { throw "P02-S02 evidence canary was accepted: $Label" }
    Write-Output "p02_s02_evidence_canary=$Label`:PASS(rejected)"
}

function Assert-PlanningCatalogueAtCommittedSource {
    $catalogueRelative = 'evidence/phase-02/architecture/P02-S01-evidence-catalogue-precommit.json'
    & git -C $repositoryRoot merge-base --is-ancestor $planningCommit HEAD
    if ($LASTEXITCODE -ne 0) { throw 'P02-S01 planning commit is not an ancestor of P02-S02.' }
    $catalogueText = (& git -C $repositoryRoot show "${planningCommit}:$catalogueRelative" 2>$null | Out-String)
    if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($catalogueText)) {
        throw 'Committed P02-S01 catalogue is unavailable.'
    }
    $catalogue = $catalogueText | ConvertFrom-Json
    if ($catalogue.slice -ne 'P02-S01' -or @($catalogue.artifacts).Count -lt 8) {
        throw 'Committed P02-S01 catalogue identity is invalid.'
    }
    foreach ($artifact in @($catalogue.artifacts)) {
        $relative = [string]$artifact.path
        if (-not (Test-SafeRelativePath $relative)) { throw "Unsafe committed P02-S01 artifact path: $relative" }
        & git -C $repositoryRoot cat-file -e "${planningCommit}:$relative" 2>$null
        if ($LASTEXITCODE -ne 0) { throw "Committed P02-S01 artifact is unavailable: $relative" }
    }
    & git -C $repositoryRoot cat-file -e "${planningCommit}:$catalogueRelative.sha256" 2>$null
    if ($LASTEXITCODE -ne 0) { throw 'Committed P02-S01 catalogue sidecar is unavailable.' }
    Write-Output 'p02_s01_historical_evidence=PASS(commit-bound-read-only)'
}

Push-Location -LiteralPath $repositoryRoot
try {
    if (Test-Path -LiteralPath $temporaryRoot) { Remove-Item -LiteralPath $temporaryRoot -Recurse -Force }
    New-Item -ItemType Directory -Path $temporaryRoot | Out-Null

    foreach ($required in @($cataloguePath, $policyPath, $evidencePolicyPath, $traceabilityPath, $openAPIPath, $asyncAPIPath, $runtimeRoutesPath)) {
        if (-not (Test-Path -LiteralPath $required -PathType Leaf)) { throw "Required P02-S02 artifact is missing: $required" }
    }

    $policy = Get-Content -LiteralPath $policyPath -Raw | ConvertFrom-Json
    if ($policy.decision -ne 'ADR-0017' -or $policy.status -ne 'ratified-contract-runtime-not-implemented' -or
        $policy.default_authorization -ne 'deny' -or $policy.authoritative_store -ne 'postgresql') {
        throw 'Phase 02 Customer/KYC/privacy policy identity is invalid.'
    }
    $decisionNames = @($policy.decisions.PSObject.Properties.Name | Sort-Object)
    $expectedDecisions = @(1..24 | ForEach-Object { 'P02-D{0:D2}' -f $_ } | Sort-Object)
    if (($decisionNames -join ',') -ne ($expectedDecisions -join ',')) { throw 'P02-S02 does not close the exact P02-D01..P02-D24 set.' }
    if ($policy.retention.deletion_mode -ne 'absent-and-rejected' -or
        $policy.events_and_jobs.asyncapi_change -ne 'none' -or
        @($policy.events_and_jobs.phase_02_domain_events).Count -ne 0) {
        throw 'P02-S02 retention/event boundary is not fail closed.'
    }
    foreach ($property in $policy.capability_policy.phase_02_financial_values.PSObject.Properties) {
        if ($property.Name -eq 'permitted_currencies') {
            if (@($property.Value).Count -ne 0) { throw 'P02-S02 permits a currency prematurely.' }
        }
        elseif ($property.Value -ne 'reserved-deny') {
            throw "P02-S02 financial facet is not reserved deny: $($property.Name)"
        }
    }

    $phaseRows = @(Import-Csv -LiteralPath $traceabilityPath | Where-Object { $_.Phase -eq 'PHASE-02_CUSTOMER_KYC_PRIVACY' })
    Assert-Phase02Rows $phaseRows

    $traceabilityCanary = @(Copy-JsonObject $phaseRows)
    $traceabilityCanary[0].Status = 'Verified'
    $traceabilityRejected = $false
    try { Assert-Phase02Rows $traceabilityCanary }
    catch { $traceabilityRejected = $true }
    if (-not $traceabilityRejected) { throw 'P02-S02 falsely-verified traceability canary was accepted.' }
    Write-Output 'p02_s02_boundary_canary=falsely-verified-traceability-row:PASS(rejected)'

    $runtimeRoutes = Get-Content -LiteralPath $runtimeRoutesPath -Raw
    $asyncAPI = Get-Content -LiteralPath $asyncAPIPath -Raw
    Assert-RuntimeBoundaries $runtimeRoutes $asyncAPI
    Assert-BoundaryCanaryRejected ($runtimeRoutes + "`n`"/v1/customers`"`n") $asyncAPI 'runtime-route-leak'
    Assert-BoundaryCanaryRejected $runtimeRoutes ($asyncAPI + "`ncustomer.restriction.changed.v1`n") 'asyncapi-event-leak'
    $customerRuntimeFiles = @(Get-ChildItem -LiteralPath (Join-Path $repositoryRoot 'internal/customer') -File -ErrorAction SilentlyContinue | Where-Object { $_.Name -ne '.gitkeep' })
    if ($customerRuntimeFiles.Count -ne 0) { throw "P02-S02 created a Customer runtime file: $($customerRuntimeFiles[0].Name)" }
    if (Get-ChildItem -LiteralPath (Join-Path $repositoryRoot 'db/migrations') -File | Where-Object { $_.Name -match 'customer|kyc|privacy|restriction' }) {
        throw 'P02-S02 created a Customer/KYC/privacy migration.'
    }

    $unformatted = (& gofmt -l ./internal/architecture ./tests/contract | Out-String).Trim()
    if ($unformatted.Length -ne 0) { throw "Unformatted Go source:`n$unformatted" }
    Invoke-NativeChecked 'go' @('run', './cmd/contractctl', 'lint', 'docs/atlas-prd/03-contracts/openapi.yaml', 'docs/atlas-prd/03-contracts/asyncapi.yaml')
    Invoke-NativeChecked 'go' @('test', './tests/contract', '-count=1')
    Invoke-NativeChecked 'go' @('test', './internal/architecture', '-count=1')
    & (Join-Path $PSScriptRoot 'test-p02-s02-contract-canary.ps1')
    if (-not $?) { throw 'P02-S02 contract canaries failed.' }
    & (Join-Path $PSScriptRoot 'test-s07-contract-compatibility.ps1') -BaseRef HEAD
    if (-not $?) { throw 'P02-S02 additive contract compatibility failed.' }
    Invoke-NativeChecked 'bun' @('run', 'check:api') (Join-Path $repositoryRoot 'apps/web')

    $currentSource = Get-CurrentSourceIdentity
    $catalogue = Get-Content -LiteralPath $cataloguePath -Raw | ConvertFrom-Json
    $acceptedSource = Get-AcceptedCatalogueSource ([string]$catalogue.source_revision) $currentSource
    Assert-Catalogue $catalogue $acceptedSource $true
    $sidecar = "$cataloguePath.sha256"
    if (-not (Test-Path -LiteralPath $sidecar -PathType Leaf)) { throw 'P02-S02 catalogue sidecar is missing.' }
    $expectedHash = ((Get-Content -LiteralPath $sidecar -Raw).Trim() -split '\s+')[0].ToLowerInvariant()
    $actualHash = (Get-FileHash -LiteralPath $cataloguePath -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($expectedHash -ne $actualHash) { throw 'P02-S02 catalogue sidecar digest mismatch.' }
    Assert-CatalogueCanaryRejected { param($c) $c.artifacts[0].path = '../escape.txt' } 'unsafe-artifact-path' $catalogue $acceptedSource
    Assert-CatalogueCanaryRejected { param($c) $c.source_revision = ('0' * 40) } 'stale-source-identity' $catalogue $acceptedSource
    Assert-CatalogueCanaryRejected { param($c) $c.artifacts[0].sha256 = ('0' * 64) } 'artifact-tamper' $catalogue $acceptedSource
    Assert-CatalogueCanaryRejected { param($c) $c.artifacts = @($c.artifacts) + @(Copy-JsonObject $c.artifacts[0]) } 'duplicate-evidence-id' $catalogue $acceptedSource

    Assert-PlanningCatalogueAtCommittedSource

    Write-Output 'p02_s02_decisions=RATIFIED(24/24)'
    Write-Output 'p02_s02_openapi=RATIFIED(20-path-items,23-operations)'
    Write-Output 'p02_s02_asyncapi=UNCHANGED(no-phase-02-events)'
    Write-Output 'p02_s02_requirements=PLANNED(26/26)'
    Write-Output 'p02_s02_runtime=ABSENT(schema,handlers,step-up-actions,provider-input,worker-job,objects,product-ui,financial)'
    Write-Output "p02_s02_source=$currentSource"
    Write-Output "p02_s02_evidence_source=$acceptedSource"
    Write-Output 'p02_s02_evidence_integrity=PASS'
    Write-Output 'p02_s02_verification=PASS'
}
finally {
    if (Test-Path -LiteralPath $temporaryRoot) { Remove-Item -LiteralPath $temporaryRoot -Recurse -Force }
    Pop-Location
}

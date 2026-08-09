[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$repositoryRoot = Split-Path -Parent $PSScriptRoot
$canaryRoot = Join-Path $repositoryRoot '.tmp/p02-s02-contract-canary'
$resolvedRepository = [IO.Path]::GetFullPath($repositoryRoot)
$resolvedCanary = [IO.Path]::GetFullPath($canaryRoot)
if (-not $resolvedCanary.StartsWith(($resolvedRepository.TrimEnd('\', '/') + [IO.Path]::DirectorySeparatorChar), [StringComparison]::OrdinalIgnoreCase)) {
    throw "Unsafe canary directory: $resolvedCanary"
}

$previousOpenAPI = $env:ATLAS_OPENAPI_PATH
$previousPolicy = $env:ATLAS_CUSTOMER_KYC_PRIVACY_POLICY_PATH
$env:GOTELEMETRY = 'off'
$env:GOCACHE = Join-Path $repositoryRoot '.tmp/go-build'
$env:GOMODCACHE = Join-Path $repositoryRoot '.tmp/go-mod'

function Assert-GoTestRejects([string]$TestName, [string]$Label) {
    $output = & go test ./tests/contract -run "^$TestName$" -count=1 2>&1
    if ($LASTEXITCODE -eq 0) {
        throw "$Label canary was accepted."
    }
    Write-Output "p02_s02_canary=$Label`:PASS(rejected)"
}

function Write-Mutant([string]$Path, [string]$Content) {
    [IO.File]::WriteAllText($Path, $Content, [Text.UTF8Encoding]::new($false))
}

Push-Location -LiteralPath $repositoryRoot
try {
    if (Test-Path -LiteralPath $resolvedCanary) {
        Remove-Item -LiteralPath $resolvedCanary -Recurse -Force
    }
    New-Item -ItemType Directory -Path $resolvedCanary | Out-Null

    $openAPI = Get-Content -LiteralPath 'docs/atlas-prd/03-contracts/openapi.yaml' -Raw
    $missingCallback = $openAPI.Replace('  /v1/provider-callbacks/kyc:', '  /v1/provider-callbacks/kyc-canary-removed:')
    if ($missingCallback -eq $openAPI) { throw 'Missing-callback mutation did not apply.' }
    $openAPIPath = Join-Path $resolvedCanary 'openapi-missing-callback.yaml'
    Write-Mutant $openAPIPath $missingCallback
    $env:ATLAS_OPENAPI_PATH = $openAPIPath
    Assert-GoTestRejects 'TestPhase02OpenAPISurface' 'missing-provider-callback'
    Remove-Item Env:ATLAS_OPENAPI_PATH

    $writableTier = $openAPI.Replace('    UpdateCustomerProfileRequest:', "    UpdateCustomerProfileRequest:`n      description: kyc_tier writable canary`n      properties:`n        kyc_tier: {type: string}`n    UpdateCustomerProfileRequestCanary:")
    if ($writableTier -eq $openAPI) { throw 'Writable-tier mutation did not apply.' }
    $openAPIPath = Join-Path $resolvedCanary 'openapi-writable-tier.yaml'
    Write-Mutant $openAPIPath $writableTier
    $env:ATLAS_OPENAPI_PATH = $openAPIPath
    Assert-GoTestRejects 'TestPhase02ProfileAndReviewSchemasFailClosed' 'profile-mass-assignment'
    Remove-Item Env:ATLAS_OPENAPI_PATH

    $policy = Get-Content -LiteralPath 'docs/atlas-prd/03-contracts/customer-kyc-privacy-policy.json' -Raw
    $allowPolicy = $policy.Replace('"default_authorization": "deny"', '"default_authorization": "allow"')
    if ($allowPolicy -eq $policy) { throw 'Allow-policy mutation did not apply.' }
    $policyPath = Join-Path $resolvedCanary 'policy-allow.json'
    Write-Mutant $policyPath $allowPolicy
    $env:ATLAS_CUSTOMER_KYC_PRIVACY_POLICY_PATH = $policyPath
    Assert-GoTestRejects 'TestPhase02PolicyClosesAllTwentyFourDecisions' 'allow-by-default-policy'

    $deletePolicy = $policy.Replace('"deletion_mode": "absent-and-rejected"', '"deletion_mode": "enabled"')
    if ($deletePolicy -eq $policy) { throw 'Deletion-mode mutation did not apply.' }
    $policyPath = Join-Path $resolvedCanary 'policy-deletion-enabled.json'
    Write-Mutant $policyPath $deletePolicy
    $env:ATLAS_CUSTOMER_KYC_PRIVACY_POLICY_PATH = $policyPath
    Assert-GoTestRejects 'TestPhase02PolicyClosesAllTwentyFourDecisions' 'retention-deletion-enabled'

    $financialPolicy = $policy.Replace('"balance_ceiling": "reserved-deny"', '"balance_ceiling": "enabled"')
    if ($financialPolicy -eq $policy) { throw 'Financial-capability mutation did not apply.' }
    $policyPath = Join-Path $resolvedCanary 'policy-financial-enabled.json'
    Write-Mutant $policyPath $financialPolicy
    $env:ATLAS_CUSTOMER_KYC_PRIVACY_POLICY_PATH = $policyPath
    Assert-GoTestRejects 'TestPhase02PolicyClosesAllTwentyFourDecisions' 'premature-financial-capability'

    Write-Output 'p02_s02_contract_canaries=PASS'
}
finally {
    if ($null -eq $previousOpenAPI) {
        Remove-Item Env:ATLAS_OPENAPI_PATH -ErrorAction SilentlyContinue
    }
    else {
        $env:ATLAS_OPENAPI_PATH = $previousOpenAPI
    }
    if ($null -eq $previousPolicy) {
        Remove-Item Env:ATLAS_CUSTOMER_KYC_PRIVACY_POLICY_PATH -ErrorAction SilentlyContinue
    }
    else {
        $env:ATLAS_CUSTOMER_KYC_PRIVACY_POLICY_PATH = $previousPolicy
    }
    if (Test-Path -LiteralPath $resolvedCanary) {
        Remove-Item -LiteralPath $resolvedCanary -Recurse -Force
    }
    Pop-Location
}

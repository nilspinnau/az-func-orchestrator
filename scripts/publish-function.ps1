<#
.SYNOPSIS
    Publish the function app code to Azure.

.PARAMETER FunctionAppName
    Name of the Function App (from Terraform output).

.PARAMETER ResourceGroupName
    Resource group containing the Function App.

.EXAMPLE
    ./scripts/publish-function.ps1 -FunctionAppName "func-orch-abc123" -ResourceGroupName "rg-orchestrator"
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string]$FunctionAppName,

    [Parameter(Mandatory)]
    [string]$ResourceGroupName
)

$ErrorActionPreference = "Stop"

# Verify prerequisites
foreach ($tool in @("func", "az")) {
    if (-not (Get-Command $tool -ErrorAction SilentlyContinue)) {
        throw "'$tool' is required. Install Azure Functions Core Tools and Azure CLI."
    }
}

$functionAppDir = Join-Path $PSScriptRoot ".." "function-app"

Write-Host "Publishing function app from '$functionAppDir' to '$FunctionAppName'..."

Push-Location $functionAppDir
try {
    func azure functionapp publish $FunctionAppName --powershell
    if ($LASTEXITCODE -ne 0) { throw "Function App publish failed" }
}
finally {
    Pop-Location
}

$baseUrl = "https://${FunctionAppName}.azurewebsites.net"

Write-Host ""
Write-Host "=== Deployment Complete ===" -ForegroundColor Green
Write-Host "Function App URL: $baseUrl"
Write-Host ""
Write-Host "Retrieve your function key:" -ForegroundColor Cyan
Write-Host "  az functionapp function keys list -g $ResourceGroupName -n $FunctionAppName --function-name HttpStart --query default -o tsv"
Write-Host ""
Write-Host "Trigger an orchestration:" -ForegroundColor Cyan
Write-Host "  curl -X POST `"$baseUrl/api/HttpStart?code=<FUNCTION_KEY>`" -H `"Content-Type: application/json`" -d @config/example-request.json"

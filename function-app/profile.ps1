# Azure Functions profile - runs on each worker cold start.
using namespace System.Net

# Authenticate to Azure using the Function App's managed identity.
# Requires Az.Accounts module bundled in function-app/Modules/.
if ($env:IDENTITY_ENDPOINT) {
    try {
        Disable-AzContextAutosave -Scope Process | Out-Null
        Connect-AzAccount -Identity -AccountId $env:AZURE_CLIENT_ID | Out-Null
    }
    catch {
        Write-Warning "Failed to connect with managed identity. If your activities use Az cmdlets, bundle Az.Accounts in Modules/."
    }
}

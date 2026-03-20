<#
.SYNOPSIS
    HTTP trigger that starts a durable orchestration.

.DESCRIPTION
    POST a JSON request body to start the orchestration workflow.
    Returns 202 Accepted with management URLs for monitoring.

    Request body schema:
    {
        "tasks": [
            { "name": "task-1", "parameters": { ... } }
        ]
    }
#>
param($Request, $TriggerMetadata)

$config = $Request.Body

# ─── Input validation ─────────────────────────────────────────────────────────

if (-not $config.tasks -or $config.tasks.Count -eq 0) {
    Push-OutputBinding -Name Response -Value ([HttpResponseContext]@{
        StatusCode = 400
        Body       = '{"error": "tasks is required and must contain at least one entry"}'
        Headers    = @{ "Content-Type" = "application/json" }
    })
    return
}

foreach ($task in $config.tasks) {
    if (-not $task.name) {
        Push-OutputBinding -Name Response -Value ([HttpResponseContext]@{
            StatusCode = 400
            Body       = '{"error": "Each task must have a name"}'
            Headers    = @{ "Content-Type" = "application/json" }
        })
        return
    }
}

# ─── Start orchestration ─────────────────────────────────────────────────────

try {
    $instanceId = Start-DurableOrchestration -FunctionName 'Orchestrator' -Input ($config | ConvertTo-Json -Depth 10 -Compress)
}
catch {
    Write-Host "Failed to start orchestration: $_"
    Push-OutputBinding -Name Response -Value ([HttpResponseContext]@{
        StatusCode = 500
        Body       = '{"error": "Failed to start orchestration"}'
        Headers    = @{ "Content-Type" = "application/json" }
    })
    return
}

Write-Host "Started orchestration with ID = '$instanceId'"

$mgmtUrls = New-DurableOrchestrationCheckStatusResponse -Request $Request -InstanceId $instanceId
Push-OutputBinding -Name Response -Value $mgmtUrls

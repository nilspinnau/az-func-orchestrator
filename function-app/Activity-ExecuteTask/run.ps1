<#
.SYNOPSIS
    Activity function: execute a single task.

.DESCRIPTION
    Replace this with your actual task logic — e.g., deploy a resource,
    run a script, call an API, etc.

    Input: { runId, taskName, parameters }
    Output: { taskName, status, result }
#>
param($activityInput)

# ─── Parse input ──────────────────────────────────────────────────────────────

$inputData = @($activityInput)
$raw = if ($inputData.Count -eq 1) { $inputData[0] } else { $inputData }
$params = if ($raw -is [string]) { $raw | ConvertFrom-Json } else { $raw }

$runId    = $params.runId
$taskName = $params.taskName

if (-not $taskName) { throw "Missing required field: taskName" }

Write-Host "[$taskName] Starting task..."

# ─── Your logic here ─────────────────────────────────────────────────────────

try {
    # Example: Deploy a resource, run a command, call an API
    # $result = Invoke-AzRestMethod -Method PUT -Path "..." -Payload $body
    # $result = Invoke-RestMethod -Uri "https://api.example.com/..." -Method POST

    $result = @{
        message = "Task '$taskName' completed successfully"
        # Add your result data here
    }

    Write-Host "[$taskName] Task completed"

    @{
        taskName = $taskName
        status   = "succeeded"
        result   = $result
    }
}
catch {
    Write-Host "[$taskName] Task failed: $_"

    @{
        taskName = $taskName
        status   = "failed"
        error    = $_.Exception.Message
    }
}

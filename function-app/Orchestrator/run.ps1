<#
.SYNOPSIS
    Durable orchestrator: fan-out/fan-in pattern for parallel task execution.

.DESCRIPTION
    1. Setup     — prepare shared resources (e.g., create resource group)
    2. Fan-out   — run tasks in parallel via activity functions
    3. Collect   — gather and consolidate results
    4. Cleanup   — tear down temporary resources
    5. Return    — consolidated results
#>
param($Context)

# ─── Parse input ──────────────────────────────────────────────────────────────

$rawInput = $Context.Input
if ($rawInput -is [string]) { $config = $rawInput | ConvertFrom-Json } else { $config = $rawInput }

$runId     = $Context.InstanceId
$timestamp = $Context.CurrentUtcDateTime.ToString("yyyyMMddTHHmmssZ")

if (-not $config.tasks -or $config.tasks.Count -eq 0) {
    throw "tasks array is required"
}

# ─── Step 1: Setup (optional — create shared resources) ──────────────────────

# TODO: Call a setup activity if needed
# $setupResult = Invoke-DurableActivity -FunctionName 'Activity-Setup' -Input $setupInput
Write-Host "Run $runId started at $timestamp with $($config.tasks.Count) tasks"

# ─── Step 2: Fan-out — run tasks in parallel ─────────────────────────────────

$parallelTasks = @()
foreach ($task in $config.tasks) {
    $input = @{
        runId      = $runId
        taskName   = $task.name
        parameters = $task.parameters
    } | ConvertTo-Json -Depth 10 -Compress

    $parallelTasks += Invoke-DurableActivity -FunctionName 'Activity-ExecuteTask' -Input $input -NoWait
}

$taskResults = Wait-DurableTask -Task $parallelTasks
Write-Host "All $(@($taskResults).Count) tasks completed"

# ─── Step 3: Collect and consolidate results ─────────────────────────────────

$succeeded = @($taskResults | Where-Object { $_.status -eq 'succeeded' })
$failed    = @($taskResults | Where-Object { $_.status -ne 'succeeded' })

$summary = [ordered]@{
    run_id         = $runId
    completed_at   = $Context.CurrentUtcDateTime.ToString('o')
    total_tasks    = $config.tasks.Count
    succeeded      = $succeeded.Count
    failed         = $failed.Count
    results        = $taskResults
}

# TODO: Upload consolidated report to storage if needed

# ─── Step 4: Cleanup (optional) ──────────────────────────────────────────────

# TODO: Call cleanup activity if needed
# $null = Invoke-DurableActivity -FunctionName 'Activity-Cleanup' -Input $cleanupInput

Write-Host "Orchestration $runId complete: $($succeeded.Count)/$($config.tasks.Count) succeeded"

return ($summary | ConvertTo-Json -Depth 20 -Compress)

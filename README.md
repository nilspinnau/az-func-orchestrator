# Azure Durable Functions Orchestrator — Starter Template

A production-ready template for building **Azure Durable Functions** orchestrators using **PowerShell** and **Terraform**. Implements the fan-out/fan-in pattern with enterprise security baked in from the start.

Use this as a starting point whenever you need to run parallel tasks in Azure — deploying resources, running tests, executing batch operations, or coordinating multi-step workflows.

## Architecture

```
HTTP POST ──▶ HttpStart ──▶ Orchestrator ──┬──▶ Activity-ExecuteTask (task 1)
                                           ├──▶ Activity-ExecuteTask (task 2)
                                           └──▶ Activity-ExecuteTask (task N)
                                                        │
                                           ◀── consolidated results ◀──┘
```

- **HttpStart** — HTTP trigger, validates input, starts the orchestration
- **Orchestrator** — Fan-out/fan-in coordinator, runs tasks in parallel, collects results
- **Activity-ExecuteTask** — Skeleton activity function (replace with your logic)

### Infrastructure

| Resource | Purpose |
|---|---|
| Function App (Flex Consumption FC1) | Serverless compute, PowerShell 7.4 |
| VNet + Subnets | Network isolation for Function App + private endpoints |
| Network Security Groups | Micro-segmentation on all subnets |
| Storage Account (private) | Function runtime storage, no public access |
| Private Endpoints (blob, table, queue) | Private connectivity to storage |
| Private DNS Zones | DNS resolution for private endpoints |
| Log Analytics + App Insights | Monitoring and diagnostics |
| User-Assigned Managed Identity | Identity-based auth, no keys or secrets |

## Security

This template follows zero-trust principles out of the box:

- **No shared keys** — Storage accounts use `shared_access_key_enabled = false`, all access via Entra ID
- **Private networking** — Function storage is fully private (`public_network_access_enabled = false`) with private endpoints
- **VNet integration** — All outbound traffic routes through the VNet (default for Flex Consumption with VNet integration)
- **Network Security Groups** — NSGs attached to all subnets; private endpoint network policies enforced. Add custom rules for your workload's traffic patterns.
- **Managed identity** — User-assigned identity for all Azure operations, no credentials in code
- **Least privilege RBAC** — Only Storage Blob/Table/Queue Data Contributor on the function's own storage account
- **TLS 1.2 minimum** — Enforced on all storage accounts
- **Infrastructure encryption** — Double encryption on storage (service + infrastructure layer)
- **No basic auth** — WebDeploy basic authentication disabled on the Function App, forces Entra ID
- **Storage network rules** — Default deny firewall on storage as defense-in-depth
- **Cross-tenant replication disabled** — Prevents data exfiltration to other tenants
- **App Insights local auth disabled** — Telemetry queries require Entra ID, no API keys
- **Function-level auth** — HTTP trigger requires a function key (`authLevel: function`)
- **Log Analytics backing** — Application Insights connected to a Log Analytics workspace for audit trails

## Prerequisites

- [Azure CLI](https://learn.microsoft.com/cli/azure/install-azure-cli) (logged in)
- [Azure Functions Core Tools](https://learn.microsoft.com/azure/azure-functions/functions-run-local) v4+
- [Terraform](https://developer.hashicorp.com/terraform/install) >= 1.5
- PowerShell 7+

## Quick Start

### 1. Clone and configure

```bash
git clone <your-repo-url>
cd durable-orchestrator-template
cp infra/terraform.tfvars.example infra/terraform.tfvars
```

Edit `infra/terraform.tfvars` with your Azure subscription ID and preferences:

```hcl
subscription_id       = "your-subscription-id"
resource_group_name   = "rg-orchestrator"
location              = "germanywestcentral"
durable_task_hub_name = "orchestrator"
```

For local development, set up the function app settings:

```bash
cp function-app/local.settings.json.example function-app/local.settings.json
```

### 2. Deploy infrastructure

```bash
cd infra
terraform init
terraform plan -out=tfplan
terraform apply tfplan
```

Retrieve the outputs:

```bash
terraform output
```

You'll need `function_app_name` and `resource_group_name` for the next step.

### 3. Publish function app

```powershell
./scripts/publish-function.ps1 -FunctionAppName "func-orch-SUFFIX" -ResourceGroupName "rg-orchestrator"
```

### 4. Trigger the orchestration

```bash
FUNC_URL=$(az functionapp function show \
  --name "func-orch-SUFFIX" \
  --resource-group "rg-orchestrator" \
  --function-name "HttpStart" \
  --query "invokeUrlTemplate" -o tsv)

FUNC_KEY=$(az functionapp function keys list \
  --name "func-orch-SUFFIX" \
  --resource-group "rg-orchestrator" \
  --function-name "HttpStart" \
  --query "default" -o tsv)

curl -X POST "${FUNC_URL}?code=${FUNC_KEY}" \
  -H "Content-Type: application/json" \
  -d @config/example-request.json
```

The response returns a 202 with management URLs to check orchestration status.

## Customization

### Adding your task logic

Edit `function-app/Activity-ExecuteTask/run.ps1` — replace the placeholder with your actual logic:

```powershell
try {
    # Your logic here — examples:
    # Deploy a resource via ARM REST API
    # $result = Invoke-AzRestMethod -Method PUT -Path "..." -Payload $body

    # Run a command on a VM
    # $result = Invoke-AzRestMethod -Method PUT -Path ".../runCommands/..."

    # Call an external API
    # $result = Invoke-RestMethod -Uri "https://api.example.com/..." -Method POST

    @{
        taskName = $taskName
        status   = "succeeded"
        result   = $result
    }
}
catch {
    @{
        taskName = $taskName
        status   = "failed"
        error    = $_.Exception.Message
    }
}
```

### Adding more activities

1. Create a new folder under `function-app/` (e.g., `Activity-DeployVM/`)
2. Add `function.json`:
   ```json
   {
     "bindings": [
       {
         "name": "activityInput",
         "type": "activityTrigger",
         "direction": "in"
       }
     ]
   }
   ```
3. Add `run.ps1` with your logic
4. Call it from the Orchestrator: `Invoke-DurableActivity -FunctionName 'Activity-DeployVM' -Input $input -NoWait`

### Adding RBAC for your workload

The template only grants storage roles for the function runtime. Add roles your activities need in `infra/modules/function-app/main.tf`:

```hcl
# Example: Allow the orchestrator to manage VMs in a specific resource group
resource "azurerm_role_assignment" "vm_contributor" {
  scope                = "/subscriptions/.../resourceGroups/rg-workload"
  role_definition_name = "Virtual Machine Contributor"
  principal_id         = azurerm_user_assigned_identity.this.principal_id
}
```

Always scope roles as narrowly as possible — prefer resource or resource group scope over subscription scope.

### Adding setup/cleanup steps

Uncomment and implement the TODO sections in `function-app/Orchestrator/run.ps1`:

```powershell
# Step 1: Setup
$setupResult = Invoke-DurableActivity -FunctionName 'Activity-Setup' -Input $setupInput

# Step 4: Cleanup
$null = Invoke-DurableActivity -FunctionName 'Activity-Cleanup' -Input $cleanupInput
```

### Bundling PowerShell modules

If your activities use Az PowerShell modules, bundle them in `function-app/Modules/`:

```
function-app/Modules/
  Az.Accounts/5.3.3/
  Az.Compute/11.4.0/
  ...
```

The `requirements.psd1` has managed dependencies disabled — you manage the modules you ship.

## Project Structure

```
├── config/
│   └── example-request.json        # Sample request payload
├── function-app/
│   ├── host.json                    # Durable Functions runtime config
│   ├── profile.ps1                  # Managed identity auth on startup
│   ├── requirements.psd1            # PowerShell module management
│   ├── HttpStart/                   # HTTP trigger → starts orchestration
│   ├── Orchestrator/                # Fan-out/fan-in coordination
│   └── Activity-ExecuteTask/        # Skeleton activity (your logic here)
├── infra/
│   ├── main.tf                      # Root module
│   ├── variables.tf                 # Input variables
│   ├── outputs.tf                   # Deployment outputs
│   ├── terraform.tfvars.example     # Example variable values
│   └── modules/
│       ├── function-app/            # Function App + networking
│       │   ├── main.tf
│       │   ├── variables.tf
│       │   └── outputs.tf
│       └── storage/                 # Storage account + private endpoints + RBAC
│           ├── main.tf
│           ├── variables.tf
│           └── outputs.tf
├── .github/workflows/
│   ├── infra.yml                    # Terraform plan/apply (OIDC)
│   └── deploy-function.yml          # Function app deployment (OIDC)
└── scripts/
    └── publish-function.ps1         # Deploy function code locally
```

## CI/CD with GitHub Actions

The template includes two GitHub Actions workflows that authenticate via **OIDC federated credentials** with a managed identity — no secrets stored in GitHub.

### Prerequisites

A managed identity with federated credentials for your GitHub repository must be provisioned separately. Then configure these **GitHub repository variables**:

| Variable | Description |
|---|---|
| `AZURE_CLIENT_ID` | Client ID of the managed identity with federation |
| `AZURE_TENANT_ID` | Entra ID tenant ID |
| `AZURE_SUBSCRIPTION_ID` | Target Azure subscription ID |
| `FUNCTION_APP_NAME` | Name of the deployed Function App (for function deploy workflow) |
| `RESOURCE_GROUP_NAME` | Resource group containing the Function App |

Create two GitHub environments: **plan** (for Terraform plan) and **production** (for apply + function deploy). Add protection rules (e.g., required reviewers) on **production**.

### Workflows

**Infrastructure** (`.github/workflows/infra.yml`):
- Triggers on changes to `infra/**` on push to `main` or PR
- PRs get a plan comment; pushes to `main` plan + apply
- Uses the `plan` environment for planning, `production` for apply

**Function App** (`.github/workflows/deploy-function.yml`):
- Triggers on changes to `function-app/**` on push to `main`
- Can also be triggered manually with optional name overrides
- Deploys using Azure Functions Core Tools via OIDC

### Required RBAC for the CI/CD identity

The managed identity used by GitHub Actions needs:
- **Contributor** on the target resource group (for Terraform to create resources)
- **User Access Administrator** on the target resource group (for Terraform to assign RBAC roles)
- **Storage Blob Data Contributor** on the Terraform state storage account (if using remote backend)

Scope these as narrowly as possible.

## Request Schema

```json
{
    "tasks": [
        {
            "name": "unique-task-name",
            "parameters": {
                "key": "value"
            }
        }
    ]
}
```

- `tasks` — Required. Array of tasks to execute in parallel.
- `tasks[].name` — Required. Identifier for the task (passed to the activity).
- `tasks[].parameters` — Optional. Arbitrary key-value pairs for the task.

## License

MIT

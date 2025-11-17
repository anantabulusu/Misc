<#
.SYNOPSIS
    Checks Power BI workspace capacity and XMLA endpoint availability
#>

param(
    [Parameter(Mandatory=$false)]
    [string]$ConfigFile = "config.json"
)

# Load configuration
$config = Get-Content $ConfigFile | ConvertFrom-Json
$tenantId = $config.TenantId
$clientId = $config.ClientId
$clientSecret = $config.ClientSecret
$workspaceId = $config.WorkspaceId

Write-Host "=== Checking Workspace Capacity ===" -ForegroundColor Cyan

# Get Azure AD token
$tokenEndpoint = "https://login.microsoftonline.com/$tenantId/oauth2/v2.0/token"
$tokenBody = @{
    client_id     = $clientId
    scope         = "https://analysis.windows.net/powerbi/api/.default"
    client_secret = $clientSecret
    grant_type    = "client_credentials"
}

try {
    $tokenResponse = Invoke-RestMethod -Method Post -Uri $tokenEndpoint -Body $tokenBody -ContentType "application/x-www-form-urlencoded"
    $accessToken = $tokenResponse.access_token
} catch {
    Write-Host "Authentication failed: $_" -ForegroundColor Red
    exit 1
}

$headers = @{
    "Authorization" = "Bearer $accessToken"
}

# Get workspace details
$workspaceUrl = "https://api.powerbi.com/v1.0/myorg/groups/$workspaceId"

try {
    $workspace = Invoke-RestMethod -Method Get -Uri $workspaceUrl -Headers $headers
    
    Write-Host "`nWorkspace Name: $($workspace.name)" -ForegroundColor Cyan
    Write-Host "Workspace ID: $($workspace.id)" -ForegroundColor Cyan
    Write-Host "Type: $($workspace.type)" -ForegroundColor Cyan
    Write-Host "Is Read Only: $($workspace.isReadOnly)" -ForegroundColor Cyan
    Write-Host "Is On Dedicated Capacity: $($workspace.isOnDedicatedCapacity)" -ForegroundColor $(if ($workspace.isOnDedicatedCapacity) { "Green" } else { "Red" })
    
    if ($workspace.capacityId) {
        Write-Host "Capacity ID: $($workspace.capacityId)" -ForegroundColor Cyan
    } else {
        Write-Host "`nWarning: No Premium capacity assigned to this workspace" -ForegroundColor Yellow
        Write-Host "XMLA endpoint requires Premium capacity (P SKU) or Premium Per User (PPU)" -ForegroundColor Yellow
    }
    
} catch {
    Write-Host "Failed to retrieve workspace details: $_" -ForegroundColor Red
    Write-Host $_.Exception.Message -ForegroundColor Red
    exit 1
}

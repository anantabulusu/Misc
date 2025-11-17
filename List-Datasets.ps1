<#
.SYNOPSIS
    Lists all datasets in a Power BI workspace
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

Write-Host "=== Power BI Workspace Datasets ===" -ForegroundColor Cyan
Write-Host "Workspace ID: $workspaceId`n"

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
    Write-Host "Authenticated successfully`n" -ForegroundColor Green
} catch {
    Write-Host "Authentication failed: $_" -ForegroundColor Red
    exit 1
}

# Get datasets
$headers = @{
    "Authorization" = "Bearer $accessToken"
}

$datasetsUrl = "https://api.powerbi.com/v1.0/myorg/groups/$workspaceId/datasets"

try {
    $response = Invoke-RestMethod -Method Get -Uri $datasetsUrl -Headers $headers
    
    Write-Host "Found $($response.value.Count) dataset(s):`n" -ForegroundColor Yellow
    
    foreach ($dataset in $response.value) {
        Write-Host "Dataset Name: $($dataset.name)" -ForegroundColor Cyan
        Write-Host "Dataset ID: $($dataset.id)" -ForegroundColor Green
        Write-Host "Configured By: $($dataset.configuredBy)"
        Write-Host "---" -ForegroundColor Gray
    }
} catch {
    Write-Host "Failed to retrieve datasets: $_" -ForegroundColor Red
    exit 1
}

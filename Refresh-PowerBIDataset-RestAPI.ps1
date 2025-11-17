<#
.SYNOPSIS
    Refreshes a Power BI dataset using REST API
.DESCRIPTION
    This script authenticates using Azure AD Service Principal and triggers a dataset refresh
    via the Power BI REST API (works with all workspace types)
.NOTES
    Uses Power BI REST API - no Premium workspace required
#>

param(
    [Parameter(Mandatory=$false)]
    [string]$ConfigFile = "config.json"
)

# Load configuration
if (-not (Test-Path $ConfigFile)) {
    Write-Host "Error: Configuration file '$ConfigFile' not found!" -ForegroundColor Red
    exit 1
}

$config = Get-Content $ConfigFile | ConvertFrom-Json

# Extract configuration
$tenantId = $config.TenantId
$clientId = $config.ClientId
$clientSecret = $config.ClientSecret
$workspaceId = $config.WorkspaceId
$datasetId = $config.DatasetId

Write-Host "`n=== Power BI Dataset Refresh via REST API ===" -ForegroundColor Cyan
Write-Host "Workspace ID: $workspaceId"
Write-Host "Dataset ID: $datasetId"

# Get Azure AD token for Power BI
Write-Host "`nAuthenticating with Azure AD..." -ForegroundColor Yellow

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
    Write-Host "Success: Successfully authenticated" -ForegroundColor Green
} catch {
    Write-Host "Error: Authentication failed" -ForegroundColor Red
    Write-Host $_.Exception.Message -ForegroundColor Red
    exit 1
}

# Set up headers
$headers = @{
    "Authorization" = "Bearer $accessToken"
    "Content-Type" = "application/json"
}

# Get dataset information
Write-Host "`nGetting dataset information..." -ForegroundColor Yellow
$datasetUrl = "https://api.powerbi.com/v1.0/myorg/groups/$workspaceId/datasets/$datasetId"

try {
    $dataset = Invoke-RestMethod -Method Get -Uri $datasetUrl -Headers $headers
    Write-Host "Success: Dataset found" -ForegroundColor Green
    Write-Host "  Name: $($dataset.name)" -ForegroundColor Cyan
    Write-Host "  ID: $($dataset.id)" -ForegroundColor Cyan
} catch {
    Write-Host "Error: Failed to get dataset information" -ForegroundColor Red
    Write-Host $_.Exception.Message -ForegroundColor Red
    exit 1
}

# Trigger refresh
Write-Host "`nTriggering dataset refresh..." -ForegroundColor Yellow
$refreshUrl = "https://api.powerbi.com/v1.0/myorg/groups/$workspaceId/datasets/$datasetId/refreshes"

$refreshBody = @{
    notifyOption = "NoNotification"
} | ConvertTo-Json

try {
    $refreshResponse = Invoke-RestMethod -Method Post -Uri $refreshUrl -Headers $headers -Body $refreshBody
    Write-Host "Success: Refresh triggered successfully!" -ForegroundColor Green
} catch {
    Write-Host "Error: Failed to trigger refresh" -ForegroundColor Red
    Write-Host $_.Exception.Message -ForegroundColor Red
    
    if ($_.Exception.Response) {
        $reader = New-Object System.IO.StreamReader($_.Exception.Response.GetResponseStream())
        $reader.BaseStream.Position = 0
        $responseBody = $reader.ReadToEnd()
        Write-Host "Response: $responseBody" -ForegroundColor Red
    }
    exit 1
}

# Check refresh status
Write-Host "`nChecking refresh status..." -ForegroundColor Yellow
$refreshHistoryUrl = "https://api.powerbi.com/v1.0/myorg/groups/$workspaceId/datasets/$datasetId/refreshes?`$top=1"

Start-Sleep -Seconds 2

try {
    $refreshHistory = Invoke-RestMethod -Method Get -Uri $refreshHistoryUrl -Headers $headers
    
    if ($refreshHistory.value -and $refreshHistory.value.Count -gt 0) {
        $latestRefresh = $refreshHistory.value[0]
        
        Write-Host "`nLatest Refresh Status:" -ForegroundColor Cyan
        Write-Host "  Status: $($latestRefresh.status)" -ForegroundColor $(if ($latestRefresh.status -eq "Completed") { "Green" } elseif ($latestRefresh.status -eq "Failed") { "Red" } else { "Yellow" })
        Write-Host "  Start Time: $($latestRefresh.startTime)" -ForegroundColor Cyan
        
        if ($latestRefresh.endTime) {
            Write-Host "  End Time: $($latestRefresh.endTime)" -ForegroundColor Cyan
        }
        
        if ($latestRefresh.serviceExceptionJson) {
            Write-Host "`nError Details:" -ForegroundColor Red
            Write-Host $latestRefresh.serviceExceptionJson -ForegroundColor Red
        }
    }
} catch {
    Write-Host "Warning: Could not retrieve refresh status" -ForegroundColor Yellow
}

Write-Host "`n=== Refresh Request Complete ===" -ForegroundColor Cyan
Write-Host "Note: The refresh is running asynchronously. Check Power BI portal for final status." -ForegroundColor Yellow

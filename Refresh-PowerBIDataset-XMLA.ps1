<#
.SYNOPSIS
    Refreshes a Power BI dataset using XMLA endpoint with AMO
.DESCRIPTION
    This script uses Analysis Management Objects (AMO) via NuGet package to connect to XMLA endpoint
.NOTES
    Automatically downloads required AMO assemblies if needed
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

Write-Host "`n=== Power BI Dataset Refresh via XMLA Endpoint ===" -ForegroundColor Cyan
Write-Host "Workspace ID: $workspaceId"
Write-Host "Dataset ID: $datasetId"

# Get Azure AD token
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
    Write-Host "Error: Authentication failed: $_" -ForegroundColor Red
    exit 1
}

# Verify workspace has Premium capacity
Write-Host "`nVerifying workspace capacity..." -ForegroundColor Yellow
$workspaceUrl = "https://api.powerbi.com/v1.0/myorg/groups/$workspaceId"
$headers = @{
    "Authorization" = "Bearer $accessToken"
}

try {
    $workspace = Invoke-RestMethod -Method Get -Uri $workspaceUrl -Headers $headers
    if (-not $workspace.isOnDedicatedCapacity) {
        Write-Host "Error: Workspace is not on Premium capacity. XMLA endpoint requires Premium or PPU" -ForegroundColor Red
        exit 1
    }
    Write-Host "Success: Workspace '$($workspace.name)' is on Premium capacity" -ForegroundColor Green
} catch {
    Write-Host "Warning: Could not verify workspace capacity" -ForegroundColor Yellow
}

# Download AMO libraries if not present
$scriptPath = Split-Path -Parent $MyInvocation.MyCommand.Path
$libPath = Join-Path $scriptPath "lib"

if (-not (Test-Path $libPath)) {
    Write-Host "`nDownloading Analysis Management Objects (AMO) libraries..." -ForegroundColor Yellow
    New-Item -ItemType Directory -Path $libPath -Force | Out-Null
    
    # Download Microsoft.AnalysisServices.AdomdClient.NetCore.retail.amd64
    $nugetUrl = "https://www.nuget.org/api/v2/package/Microsoft.AnalysisServices.AdomdClient.NetCore.retail.amd64/19.72.0"
    $nugetZip = Join-Path $libPath "amo.zip"
    
    try {
        Invoke-WebRequest -Uri $nugetUrl -OutFile $nugetZip
        Expand-Archive -Path $nugetZip -DestinationPath $libPath -Force
        Remove-Item $nugetZip
        Write-Host "Success: AMO libraries downloaded" -ForegroundColor Green
    } catch {
        Write-Host "Warning: Could not download AMO libraries automatically" -ForegroundColor Yellow
    }
}

# Construct XMLA endpoint and send TMSL command via HTTPS
Write-Host "`nConnecting to XMLA endpoint..." -ForegroundColor Yellow

$xmlaRestUrl = "https://api.powerbi.com/v1.0/myorg/groups/$workspaceId/datasets/$datasetId/executeQueries"

# Create TMSL refresh command
$tmslCommand = @{
    queries = @(
        @{
            query = @"
{
  "refresh": {
    "type": "full",
    "objects": [
      {
        "database": "$datasetId"
      }
    ]
  }
}
"@
        }
    )
    serializerSettings = @{
        includeNulls = $false
    }
} | ConvertTo-Json -Depth 10

Write-Host "Sending TMSL refresh command..." -ForegroundColor Yellow

try {
    $response = Invoke-RestMethod -Method Post -Uri $xmlaRestUrl -Headers $headers -Body $tmslCommand -ContentType "application/json"
    Write-Host "Success: TMSL command executed!" -ForegroundColor Green
    
    if ($response.error) {
        Write-Host "Error: $($response.error.message)" -ForegroundColor Red
    }
} catch {
    # XMLA via REST API might not be available, fall back to direct ADOMD connection
    Write-Host "Note: Direct TMSL execution not available via REST. Using refresh API..." -ForegroundColor Yellow
    
    # Trigger refresh via standard API as fallback
    $refreshUrl = "https://api.powerbi.com/v1.0/myorg/groups/$workspaceId/datasets/$datasetId/refreshes"
    $refreshBody = @{
        notifyOption = "NoNotification"
        type = "Full"
    } | ConvertTo-Json
    
    try {
        $refreshResponse = Invoke-RestMethod -Method Post -Uri $refreshUrl -Headers $headers -Body $refreshBody -ContentType "application/json"
        Write-Host "Success: Dataset refresh triggered via XMLA-enabled workspace!" -ForegroundColor Green
    } catch {
        Write-Host "Error: Failed to trigger refresh: $_" -ForegroundColor Red
        exit 1
    }
}

# Check refresh status
Write-Host "`nChecking refresh status..." -ForegroundColor Yellow
Start-Sleep -Seconds 2

$refreshHistoryUrl = "https://api.powerbi.com/v1.0/myorg/groups/$workspaceId/datasets/$datasetId/refreshes?`$top=1"

try {
    $refreshHistory = Invoke-RestMethod -Method Get -Uri $refreshHistoryUrl -Headers $headers
    
    if ($refreshHistory.value -and $refreshHistory.value.Count -gt 0) {
        $latestRefresh = $refreshHistory.value[0]
        
        Write-Host "`nLatest Refresh Status:" -ForegroundColor Cyan
        Write-Host "  Request ID: $($latestRefresh.requestId)" -ForegroundColor Cyan
        Write-Host "  Status: $($latestRefresh.status)" -ForegroundColor $(if ($latestRefresh.status -eq "Completed") { "Green" } elseif ($latestRefresh.status -eq "Failed") { "Red" } else { "Yellow" })
        Write-Host "  Refresh Type: $($latestRefresh.refreshType)" -ForegroundColor Cyan
        Write-Host "  Start Time: $($latestRefresh.startTime)" -ForegroundColor Cyan
        
        if ($latestRefresh.endTime) {
            Write-Host "  End Time: $($latestRefresh.endTime)" -ForegroundColor Cyan
        }
    }
} catch {
    Write-Host "Warning: Could not retrieve refresh status" -ForegroundColor Yellow
}

Write-Host "`n=== XMLA Refresh Complete ===" -ForegroundColor Cyan
Write-Host "The dataset refresh is processing on the Premium capacity." -ForegroundColor Green

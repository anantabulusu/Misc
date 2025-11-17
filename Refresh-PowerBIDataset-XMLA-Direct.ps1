<#
.SYNOPSIS
    Refreshes a Power BI dataset using pure XMLA/TMSL commands via ADOMD.NET
.DESCRIPTION
    Direct XMLA endpoint connection using ADOMD.NET to execute TMSL refresh commands
.NOTES
    Requires Premium workspace with XMLA Read-Write enabled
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
$tenantId = $config.TenantId
$clientId = $config.ClientId
$clientSecret = $config.ClientSecret
$workspaceId = $config.WorkspaceId
$datasetId = $config.DatasetId

Write-Host "`n=== Power BI Dataset Refresh via Pure XMLA/TMSL ===" -ForegroundColor Cyan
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

# Verify Premium capacity
Write-Host "`nVerifying Premium workspace..." -ForegroundColor Yellow
$headers = @{ "Authorization" = "Bearer $accessToken" }
$workspaceUrl = "https://api.powerbi.com/v1.0/myorg/groups/$workspaceId"

try {
    $workspace = Invoke-RestMethod -Method Get -Uri $workspaceUrl -Headers $headers
    if (-not $workspace.isOnDedicatedCapacity) {
        Write-Host "Error: XMLA endpoint requires Premium capacity" -ForegroundColor Red
        exit 1
    }
    Write-Host "Success: Premium workspace verified" -ForegroundColor Green
} catch {
    Write-Host "Error: Could not verify workspace" -ForegroundColor Red
    exit 1
}

# Download and load ADOMD.NET assemblies
$scriptPath = Split-Path -Parent $MyInvocation.MyCommand.Path
$libPath = Join-Path $scriptPath "lib\adomd"

if (-not (Test-Path "$libPath\Microsoft.AnalysisServices.AdomdClient.dll")) {
    Write-Host "`nDownloading ADOMD.NET libraries..." -ForegroundColor Yellow
    New-Item -ItemType Directory -Path $libPath -Force | Out-Null
    
    $nugetUrl = "https://www.nuget.org/api/v2/package/Microsoft.AnalysisServices.AdomdClient/19.70.0"
    $nugetZip = Join-Path $libPath "adomd.zip"
    
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        Invoke-WebRequest -Uri $nugetUrl -OutFile $nugetZip -UseBasicParsing
        Expand-Archive -Path $nugetZip -DestinationPath $libPath -Force
        Remove-Item $nugetZip
        Write-Host "Success: ADOMD.NET downloaded" -ForegroundColor Green
    } catch {
        Write-Host "Error: Failed to download ADOMD.NET: $_" -ForegroundColor Red
        exit 1
    }
}

# Load ADOMD.NET assembly
$dllPath = Get-ChildItem -Path $libPath -Filter "Microsoft.AnalysisServices.AdomdClient.dll" -Recurse | Select-Object -First 1

if ($dllPath) {
    try {
        Add-Type -Path $dllPath.FullName
        Write-Host "`nSuccess: ADOMD.NET assembly loaded" -ForegroundColor Green
    } catch {
        Write-Host "Error: Failed to load ADOMD.NET assembly: $_" -ForegroundColor Red
        exit 1
    }
} else {
    Write-Host "Error: ADOMD.NET assembly not found" -ForegroundColor Red
    exit 1
}

# Connect to XMLA endpoint
Write-Host "`nConnecting to XMLA endpoint..." -ForegroundColor Yellow
$xmlaEndpoint = "powerbi://api.powerbi.com/v1.0/myorg/$workspaceId"
$connectionString = "Data Source=$xmlaEndpoint;User ID=app:$clientId@$tenantId;Password=$accessToken;Persist Security Info=True;Impersonation Level=Impersonate"

try {
    $connection = New-Object Microsoft.AnalysisServices.AdomdClient.AdomdConnection($connectionString)
    $connection.Open()
    Write-Host "Success: Connected to XMLA endpoint!" -ForegroundColor Green
    Write-Host "  Server Version: $($connection.ServerVersion)" -ForegroundColor Cyan
    Write-Host "  Database: $datasetId" -ForegroundColor Cyan
} catch {
    Write-Host "Error: Failed to connect to XMLA endpoint: $_" -ForegroundColor Red
    Write-Host "  Connection String: Data Source=$xmlaEndpoint" -ForegroundColor Yellow
    exit 1
}

# Create TMSL refresh command
$tmslCommand = @"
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

Write-Host "`nExecuting TMSL refresh command..." -ForegroundColor Yellow
Write-Host "Command: Full Refresh" -ForegroundColor Cyan

try {
    $command = New-Object Microsoft.AnalysisServices.AdomdClient.AdomdCommand($tmslCommand, $connection)
    $command.CommandType = [System.Data.CommandType]::Text
    
    # Execute the TMSL command
    $result = $command.ExecuteNonQuery()
    
    Write-Host "Success: TMSL command executed via XMLA!" -ForegroundColor Green
    Write-Host "  Rows affected: $result" -ForegroundColor Cyan
    
} catch {
    Write-Host "Error: TMSL execution failed: $_" -ForegroundColor Red
    Write-Host $_.Exception.Message -ForegroundColor Red
} finally {
    if ($connection -and $connection.State -eq 'Open') {
        $connection.Close()
        Write-Host "`nXMLA connection closed" -ForegroundColor Cyan
    }
}

# Verify refresh status
Write-Host "`nVerifying refresh status..." -ForegroundColor Yellow
Start-Sleep -Seconds 3

$refreshHistoryUrl = "https://api.powerbi.com/v1.0/myorg/groups/$workspaceId/datasets/$datasetId/refreshes?`$top=1"

try {
    $refreshHistory = Invoke-RestMethod -Method Get -Uri $refreshHistoryUrl -Headers $headers
    
    if ($refreshHistory.value -and $refreshHistory.value.Count -gt 0) {
        $latestRefresh = $refreshHistory.value[0]
        
        Write-Host "`nRefresh Status:" -ForegroundColor Cyan
        Write-Host "  Type: $($latestRefresh.refreshType)" -ForegroundColor Cyan
        Write-Host "  Status: $($latestRefresh.status)" -ForegroundColor $(if ($latestRefresh.status -eq "Completed") { "Green" } elseif ($latestRefresh.status -eq "Failed") { "Red" } else { "Yellow" })
        Write-Host "  Start Time: $($latestRefresh.startTime)" -ForegroundColor Cyan
        
        if ($latestRefresh.endTime) {
            Write-Host "  End Time: $($latestRefresh.endTime)" -ForegroundColor Cyan
            $duration = [DateTime]::Parse($latestRefresh.endTime) - [DateTime]::Parse($latestRefresh.startTime)
            Write-Host "  Duration: $($duration.TotalSeconds) seconds" -ForegroundColor Cyan
        }
    }
} catch {
    Write-Host "Warning: Could not retrieve refresh status" -ForegroundColor Yellow
}

Write-Host "`n=== XMLA/TMSL Refresh Complete ===" -ForegroundColor Cyan

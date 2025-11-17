param([string]$ConfigFile = "config.json")

$config = Get-Content $ConfigFile | ConvertFrom-Json
$tenantId = $config.TenantId
$clientId = $config.ClientId
$clientSecret = $config.ClientSecret
$workspaceId = $config.WorkspaceId
$datasetId = $config.DatasetId

Write-Host "`n=== Direct XMLA Endpoint Connection ===" -ForegroundColor Cyan

# Authenticate
$tokenEndpoint = "https://login.microsoftonline.com/$tenantId/oauth2/v2.0/token"
$tokenBody = @{
    client_id = $clientId
    scope = "https://analysis.windows.net/powerbi/api/.default"
    client_secret = $clientSecret
    grant_type = "client_credentials"
}

$tokenResponse = Invoke-RestMethod -Method Post -Uri $tokenEndpoint -Body $tokenBody -ContentType "application/x-www-form-urlencoded"
$accessToken = $tokenResponse.access_token
Write-Host "Authenticated" -ForegroundColor Green

# Load ADOMD.NET
$adomdPath = "C:\Program Files\Microsoft.NET\ADOMD.NET\160\Microsoft.AnalysisServices.AdomdClient.dll"
if (-not (Test-Path $adomdPath)) {
    Write-Host "ADOMD.NET not found. Install SSMS first." -ForegroundColor Red
    exit 1
}

Add-Type -Path $adomdPath
Write-Host "ADOMD.NET loaded" -ForegroundColor Green

# Get workspace name
$headers = @{ "Authorization" = "Bearer $accessToken" }
$workspaceInfo = Invoke-RestMethod -Method Get -Uri "https://api.powerbi.com/v1.0/myorg/groups/$workspaceId" -Headers $headers
$workspaceName = [System.Uri]::EscapeDataString($workspaceInfo.name)

# Retrieve dataset metadata (name is required for XMLA operations)
$datasetInfo = Invoke-RestMethod -Method Get -Uri "https://api.powerbi.com/v1.0/myorg/groups/$workspaceId/datasets/$datasetId" -Headers $headers
$datasetName = $datasetInfo.name

Write-Host "Workspace: $($workspaceInfo.name)" -ForegroundColor Cyan
Write-Host "Dataset:  $datasetName" -ForegroundColor Cyan

# Connect to XMLA
$xmlaEndpoint = "powerbi://api.powerbi.com/v1.0/myorg/$workspaceName"
$userName = "app:$clientId@$tenantId"
$connectionString = "Data Source=$xmlaEndpoint;Initial Catalog=$datasetName;User ID=$userName;Password=$clientSecret"

Write-Host "`nConnecting to XMLA..." -ForegroundColor Yellow

try {
    $connection = New-Object Microsoft.AnalysisServices.AdomdClient.AdomdConnection($connectionString)
    $connection.Open()
    
    Write-Host "Connected! Server: $($connection.ServerVersion)" -ForegroundColor Green
    Write-Host "Database: $($connection.Database)" -ForegroundColor Cyan
    
    # Execute TMSL refresh - Power BI uses TMSL (JSON format) not XMLA commands
    Write-Host "`nExecuting TMSL refresh..." -ForegroundColor Yellow
    
    # Use TMSL JSON format (for Tabular models like Power BI)
    $tmslCommand = @"
{
  "refresh": {
    "type": "full",
    "objects": [
      {
        "database": "$datasetName"
      }
    ]
  }
}
"@
    
    Write-Host "TMSL Command:" -ForegroundColor Cyan
    Write-Host $tmslCommand -ForegroundColor Gray
    
    $command = New-Object Microsoft.AnalysisServices.AdomdClient.AdomdCommand($tmslCommand, $connection)
    
    Write-Host "`nExecuting..." -ForegroundColor Yellow
    $command.ExecuteNonQuery() | Out-Null
    
    Write-Host "SUCCESS: Refresh executed via direct XMLA/ADOMD connection!" -ForegroundColor Green
    Write-Host "This connection supports 10+ hour refreshes like SSMS" -ForegroundColor Green
    
    $connection.Close()
    
} catch {
    Write-Host "Error: $_" -ForegroundColor Red
    if ($connection -and $connection.State -eq 'Open') {
        $connection.Close()
    }
}

Write-Host "`n=== Complete ===" -ForegroundColor Cyan

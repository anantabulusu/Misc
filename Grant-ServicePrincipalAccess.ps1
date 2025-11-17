param([string]$ConfigFile = "config.json")

$config = Get-Content $ConfigFile | ConvertFrom-Json
$tenantId = $config.TenantId
$clientId = $config.ClientId
$clientSecret = $config.ClientSecret
$workspaceId = $config.WorkspaceId
$datasetId = $config.DatasetId

Write-Host "`n=== Grant Service Principal Admin Access to Dataset ===" -ForegroundColor Cyan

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

Write-Host "Workspace: $($workspaceInfo.name)" -ForegroundColor Cyan
Write-Host "Dataset ID: $datasetId" -ForegroundColor Cyan

# Connect to XMLA
$xmlaEndpoint = "powerbi://api.powerbi.com/v1.0/myorg/$workspaceName"
$connectionString = "Data Source=$xmlaEndpoint;Password=$accessToken"

Write-Host "`nConnecting to XMLA..." -ForegroundColor Yellow

try {
    $connection = New-Object Microsoft.AnalysisServices.AdomdClient.AdomdConnection($connectionString)
    $connection.Open()
    
    Write-Host "Connected!" -ForegroundColor Green
    
    # Create TMSL command to add Service Principal as admin
    Write-Host "`nGranting admin permissions to Service Principal..." -ForegroundColor Yellow
    
    $memberName = "app:$clientId@$tenantId"
    Write-Host "Service Principal: $memberName" -ForegroundColor Cyan
    
    $tmslCommand = @"
{
  "createOrReplace": {
    "object": {
      "database": "$datasetId",
      "role": "ServicePrincipalAdmin"
    },
    "role": {
      "name": "ServicePrincipalAdmin",
      "modelPermission": "administrator",
      "members": [
        {
          "memberName": "$memberName",
          "identityProvider": "AzureAD"
        }
      ]
    }
  }
}
"@
    
    Write-Host "`nExecuting TMSL command..." -ForegroundColor Yellow
    
    $command = New-Object Microsoft.AnalysisServices.AdomdClient.AdomdCommand($tmslCommand, $connection)
    $result = $command.ExecuteNonQuery()
    
    Write-Host "`nSUCCESS! Service Principal now has admin access to the dataset." -ForegroundColor Green
    Write-Host "You can now run long-running refreshes via XMLA endpoint." -ForegroundColor Green
    
    $connection.Close()
    
} catch {
    Write-Host "`nError: $_" -ForegroundColor Red
    Write-Host $_.Exception.Message -ForegroundColor Red
    
    if ($_.Exception.Message -like "*does not exist*" -or $_.Exception.Message -like "*permissions*") {
        Write-Host "`nAlternative: Add Service Principal via Power BI Service UI" -ForegroundColor Yellow
        Write-Host "1. Go to workspace settings" -ForegroundColor Cyan
        Write-Host "2. Add the Service Principal as Admin" -ForegroundColor Cyan
        Write-Host "3. Or grant Build permission on the dataset" -ForegroundColor Cyan
        Write-Host "`nService Principal App ID: $clientId" -ForegroundColor Cyan
    }
    
    if ($connection -and $connection.State -eq 'Open') {
        $connection.Close()
    }
}

Write-Host "`n=== Complete ===" -ForegroundColor Cyan

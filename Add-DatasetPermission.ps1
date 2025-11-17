param([string]$ConfigFile = "config.json")

$config = Get-Content $ConfigFile | ConvertFrom-Json

# Authenticate
$tokenEndpoint = "https://login.microsoftonline.com/$($config.TenantId)/oauth2/v2.0/token"
$tokenBody = @{
    client_id = $config.ClientId
    scope = "https://analysis.windows.net/powerbi/api/.default"
    client_secret = $config.ClientSecret
    grant_type = "client_credentials"
}

$tokenResponse = Invoke-RestMethod -Method Post -Uri $tokenEndpoint -Body $tokenBody -ContentType "application/x-www-form-urlencoded"
$headers = @{ 
    "Authorization" = "Bearer $($tokenResponse.access_token)"
    "Content-Type" = "application/json"
}

Write-Host "`n=== Granting Dataset Permissions ===" -ForegroundColor Cyan

# Grant dataset permissions to the service principal (itself)
$permissionBody = @{
    identifier = "f7175584-dafd-4d01-a4b0-8bddd2d1e623"  # Service Principal Object ID
    principalType = "App"
    datasetUserAccessRight = "ReadWriteReshareExplore"
} | ConvertTo-Json

Write-Host "Adding Build permission to Service Principal on dataset..." -ForegroundColor Yellow

try {
    $result = Invoke-RestMethod -Method Post -Uri "https://api.powerbi.com/v1.0/myorg/groups/$($config.WorkspaceId)/datasets/$($config.DatasetId)/users" -Headers $headers -Body $permissionBody
    Write-Host "SUCCESS: Build permission granted!" -ForegroundColor Green
} catch {
    Write-Host "Note: $_" -ForegroundColor Yellow
    Write-Host "Service Principal may already have permissions via workspace access" -ForegroundColor Cyan
}

Write-Host "`nNow testing XMLA connection..." -ForegroundColor Yellow
Start-Sleep -Seconds 2

.\Refresh-XMLA-Direct.ps1

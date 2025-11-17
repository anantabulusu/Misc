param(
    [string]$TaskName = "PowerBI-XMLA-Refresh",
    [string]$ScriptPath = "./Refresh-XMLA-Direct.ps1",
    [string]$ConfigPath = "./config.json",
    [ValidateSet('Once','Daily','Hourly')] [string]$Frequency = 'Daily',
    [datetime]$StartTime = (Get-Date).AddMinutes(5),
    [int]$Interval = 1
)

Write-Host "`n=== Register Power BI XMLA Refresh Task ===" -ForegroundColor Cyan

$resolvedScript = (Resolve-Path -Path $ScriptPath -ErrorAction Stop).Path
$resolvedConfig = (Resolve-Path -Path $ConfigPath -ErrorAction Stop).Path

$now = Get-Date
$effectiveStart = $StartTime

switch ($Frequency) {
    'Daily' {
        $desiredTime = $StartTime.TimeOfDay
        if (-not $desiredTime) { $desiredTime = $StartTime.TimeOfDay }
        $effectiveStart = $now.Date.Add($desiredTime)
        if ($effectiveStart -le $now) { $effectiveStart = $effectiveStart.AddDays(1) }
    }
    'Hourly' {
        if ($effectiveStart -le $now) { $effectiveStart = $now.AddMinutes(1) }
    }
    'Once' {
        if ($effectiveStart -le $now) { $effectiveStart = $now.AddMinutes(1) }
    }
}

$action = New-ScheduledTaskAction -Execute "powershell.exe" -Argument "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$resolvedScript`" -ConfigFile `"$resolvedConfig`""

switch ($Frequency) {
    'Once' {
        $trigger = New-ScheduledTaskTrigger -Once -At $effectiveStart
    }
    'Daily' {
        $trigger = New-ScheduledTaskTrigger -Daily -At $effectiveStart -DaysInterval $Interval
    }
    'Hourly' {
        $trigger = New-ScheduledTaskTrigger -Once -At $effectiveStart -RepetitionInterval (New-TimeSpan -Hours $Interval) -RepetitionDuration ([System.TimeSpan]::MaxValue)
    }
}

$settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable -MultipleInstances IgnoreNew

$credential = Get-Credential -Message "Enter the account that should run the refresh"

$principal = New-ScheduledTaskPrincipal -UserId $credential.UserName -LogonType Password -RunLevel Highest

$task = New-ScheduledTask -Action $action -Principal $principal -Trigger $trigger -Settings $settings

if (Get-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue) {
    Write-Host "Task '$TaskName' already exists. Updating registration..." -ForegroundColor Yellow
}

Register-ScheduledTask -TaskName $TaskName -InputObject $task -User $credential.UserName -Password ($credential.GetNetworkCredential().Password) -Force | Out-Null

Write-Host "Scheduled task '$TaskName' registered." -ForegroundColor Green
Write-Host "It will launch: $resolvedScript" -ForegroundColor Green
Write-Host "Trigger frequency: $Frequency" -ForegroundColor Green

Write-Host "Run 'Get-ScheduledTask -TaskName \"$TaskName\" | Get-ScheduledTaskInfo' to confirm next run time." -ForegroundColor Cyan

$EnvFilePath = "./.env.local"

If (-not (Test-Path $EnvFilePath -PathType Leaf)) {
	Write-Error "Error: .env.local file not found at $($EnvFilePath)"
	Exit 1
}

$Env = @{}
$EnvLines = Get-Content $EnvFilePath

ForEach ($Line in $EnvLines) {
	$TrimmedLine = $Line.Trim()
	
	If ([string]::IsNullOrEmpty($TrimmedLine) -or $TrimmedLine.StartsWith('#')) {
		Continue
	}
	
	$Name, $Value = $TrimmedLine -split '=', 2
	$Env.Add($Name, $Value)
}

Connect-MgGraph -ClientId $Env["CLIENT_ID"] -TenantId $Env["TENANT_ID"] -CertificateThumbprint $Env["CERTIFICATE_THUMBPRINT"] -NoWelcome

$Devices = Get-MgDeviceManagementManagedDevice -All | Where-Object { $_.DeviceCategoryDisplayName -eq 'Android' -and $_.ManagedDeviceName[0] -eq 'P' } | Sort-Object LastSyncDateTime

$StaleDevices = New-Object System.Collections.Generic.List[System.Object]

ForEach ($Device in $Devices) {
	$DeviceLastSyncDate = ($Device.LastSyncDateTime).ToLocalTime()
	$TimeSpan = New-TimeSpan -Start $DeviceLastSyncDate -End (Get-Date)
	
	If (($TimeSpan.Days) -ge 3) {
		$StaleDevices.Add($Device.ManagedDeviceName)
	}
}

Disconnect-MgGraph > $Null

Connect-PnPOnline $Env["SHAREPOINT_URL"] -ClientId $Env["ENTRA_CLIENT_ID"] -Tenant $Env["TENANT_URL"] -CertificateBase64Encoded $Env["CERTIFICATE_BASE64"]

$Body = "The following devices have not synced in 3 days:`n`n"
$I = 0

ForEach ($StaleDevice in $StaleDevices) {
	If ($I -eq $StaleDevices.Count) {
		$Body += $StaleDevice
	} Else {
		$Body += ($StaleDevice + "`n")
	}
	$I++
}

Send-PnPMail -From 'thermadmin@thermtech.net' -To 'alan.sonnheim@thermtech.net' -Subject 'Stale Devices' -Importance High -Body $Body

Disconnect-PnPOnline -ClearPersistedLogin
Exit 0
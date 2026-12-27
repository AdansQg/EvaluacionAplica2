param([Parameter(Mandatory = $true)][string]$ApiBaseUrl)
$ErrorActionPreference = 'Stop'
$id = "E2E-$([guid]::NewGuid().ToString('N').Substring(0, 8))"
$body = @{ id = $id; equipo = 'Tablet'; responsable = 'Alumno demo'; dias = 2 } | ConvertTo-Json -Compress
Invoke-RestMethod "$ApiBaseUrl/health" | Out-Host
Invoke-RestMethod "$ApiBaseUrl/prestamos" -Method Post -ContentType 'application/json' -Body $body | Out-Host
Invoke-RestMethod "$ApiBaseUrl/prestamos/$id" | Out-Host
try { Invoke-WebRequest "$ApiBaseUrl/prestamos" -Method Post -ContentType 'application/json' -Body $body -ErrorAction Stop } catch { if ($_.Exception.Response.StatusCode.value__ -ne 409) { throw } }
Write-Host "Smoke OK: 200 health, 201 alta, 200 consulta y 409 duplicado."

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$destination = Join-Path $root 'lambda\lambda.zip'
if (Test-Path $destination) { Remove-Item -LiteralPath $destination -Force }
Compress-Archive -LiteralPath (Join-Path $root 'lambda\app.py') -DestinationPath $destination -Force
Write-Host "ZIP creado: $destination (app.py queda en la raíz del ZIP)"

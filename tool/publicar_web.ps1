# Publica la web de MoodyDo en Netlify, con los avisos.
# Uso, desde la raíz del proyecto:  powershell -ExecutionPolicy Bypass -File tool\publicar_web.ps1
# La primera vez abre el navegador para entrar a Netlify y elegir el sitio.
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
function Invoke-Step([scriptblock]$step) { & $step; if ($LASTEXITCODE -ne 0) { throw "Falló el paso: $step" } }

Set-Location $root
Invoke-Step { flutter build web --release }
Copy-Item (Join-Path $root 'netlify\web\*') (Join-Path $root 'build\web') -Force

Set-Location (Join-Path $root 'netlify')
Invoke-Step { npm install --no-fund --no-audit }
npx --yes netlify-cli@latest status | Out-Null
if ($LASTEXITCODE -ne 0) { Invoke-Step { npx --yes netlify-cli@latest login } }
if (-not (Test-Path '.netlify\state.json')) { Invoke-Step { npx --yes netlify-cli@latest link } }

# Las claves de los avisos se crean una sola vez y quedan solo en Netlify.
$public = npx --yes netlify-cli@latest env:get VAPID_PUBLIC_KEY
if ("$public" -notmatch '^B[A-Za-z0-9_-]{80,}$') {
  $keys = npx --yes web-push generate-vapid-keys --json | ConvertFrom-Json
  Invoke-Step { npx --yes netlify-cli@latest env:set VAPID_PUBLIC_KEY $keys.publicKey | Out-Null }
  Invoke-Step { npx --yes netlify-cli@latest env:set VAPID_PRIVATE_KEY $keys.privateKey | Out-Null }
  Write-Output 'Claves de avisos creadas.'
}
Invoke-Step { npx --yes netlify-cli@latest deploy --prod --no-build --dir ../build/web --functions functions }

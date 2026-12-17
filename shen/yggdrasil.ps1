$ErrorActionPreference = 'Stop'
$caller = $PWD.ProviderPath
$work = Join-Path ([IO.Path]::GetTempPath()) ([Guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $work
try {
    Copy-Item -LiteralPath "$PSScriptRoot/KLambda", "$PSScriptRoot/yggdrasil.shen" -Destination $work -Recurse
    $image = "$PSScriptRoot/ygg-image.exe"
    Push-Location -LiteralPath $PSScriptRoot
    try {
        & $image $image $caller $work @args
        $code = $LASTEXITCODE
    } finally { Pop-Location }
} finally { Remove-Item -LiteralPath $work -Recurse -Force }
exit $code

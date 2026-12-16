param(
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$FlutterTestArgs
)

$repoRoot = Split-Path -Parent $PSScriptRoot
$childCommand = {
    param(
        [string]$RepoRoot,
        [string[]]$TestArgs
    )

    $env:NO_PROXY = 'localhost,127.0.0.1,::1'
    Remove-Item Env:HTTP_PROXY,Env:HTTPS_PROXY,Env:http_proxy,Env:https_proxy -ErrorAction SilentlyContinue
    Set-Location -LiteralPath $RepoRoot
    & fvm flutter test @TestArgs
    exit $LASTEXITCODE
}

# 用子进程隔离代理环境变量；统一用 pwsh（PowerShell 7），不再依赖 Windows PowerShell 5.1。
& pwsh -NoProfile -Command $childCommand -args $repoRoot, $FlutterTestArgs
exit $LASTEXITCODE

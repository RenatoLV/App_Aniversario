# Compila la version actual y la abre en el navegador, sin Firebase ni progreso real.
$ErrorActionPreference = 'Stop'
$appDirectory = Join-Path $PSScriptRoot 'app'
$flutterCommand = 'C:\src\flutter\bin\flutter.bat'
$pythonCommand = 'C:\Python314\python.exe'
$port = 7361
$url = "http://127.0.0.1:$port/telefono.html"
$serverScript = Join-Path $appDirectory 'tool\web_preview\serve.py'
$webDirectory = Join-Path $appDirectory 'build\web-prueba'

try {
    if (!(Test-Path -LiteralPath $flutterCommand) -or !(Test-Path -LiteralPath $pythonCommand)) {
        throw 'No se encontro Flutter o Python en las rutas configuradas.'
    }
    Set-Location -LiteralPath $appDirectory
    Write-Host 'Compilando la version de prueba (cerca de 1 minuto)...' -ForegroundColor Cyan
    & $flutterCommand build web --release --no-wasm-dry-run --output $webDirectory --dart-define=ANIVERMARU_LOCAL_PREVIEW=true
    if ($LASTEXITCODE -ne 0) { throw 'La compilacion fallo. Revisa los mensajes anteriores.' }

    $listener = Get-NetTCPConnection -LocalPort $port -State Listen -ErrorAction SilentlyContinue
    if ($listener) {
        $serverProcess = Get-CimInstance Win32_Process -Filter "ProcessId = $($listener[0].OwningProcess)"
        if ($serverProcess.CommandLine -notlike '*web_preview*serve.py*') {
            throw "El puerto $port esta ocupado por otra aplicacion."
        }
    } else {
        Start-Process -FilePath $pythonCommand -ArgumentList @(
            "`"$serverScript`"", "`"$webDirectory`"", "$port"
        ) -WindowStyle Hidden
    }
    $ready = $false
    for ($attempt = 0; $attempt -lt 20; $attempt++) {
        try {
            if ((Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 2).StatusCode -eq 200) { $ready = $true; break }
        } catch { Start-Sleep -Milliseconds 300 }
    }
    if (!$ready) { throw 'El servidor de prueba no respondio.' }
    Start-Process $url
    Write-Host "Listo: $url" -ForegroundColor Green
} catch {
    Write-Host $_.Exception.Message -ForegroundColor Red
    exit 1
}

# COA 서버 설치 (회의록 서버 PC에서 관리자 PowerShell로 실행)
#   powershell -ExecutionPolicy Bypass -File .\install.ps1
#   제거: powershell -ExecutionPolicy Bypass -File .\install.ps1 -Uninstall
param([int]$Port = 8447, [switch]$Uninstall)

$ErrorActionPreference = 'Stop'
$TaskName = 'COA Server'
$RuleName = "COA Server (TCP $Port)"
$Here = Split-Path -Parent $MyInvocation.MyCommand.Path

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) { throw '관리자 권한 PowerShell에서 실행하세요.' }

if ($Uninstall) {
    Stop-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue
    Unregister-ScheduledTask -TaskName $TaskName -Confirm:$false -ErrorAction SilentlyContinue
    Get-NetFirewallRule -DisplayName $RuleName -ErrorAction SilentlyContinue | Remove-NetFirewallRule
    Write-Host '제거했습니다.'
    return
}

# 1) Python 찾기 (py 런처 우선, Microsoft Store 가짜 python.exe 제외)
$python = $null
try { $python = (& py -3 -c 'import sys; print(sys.executable)' 2>$null) } catch {}
if (-not $python) {
    $cmd = Get-Command python.exe -ErrorAction SilentlyContinue | Where-Object { $_.Source -notlike '*WindowsApps*' } | Select-Object -First 1
    if ($cmd) { $python = $cmd.Source }
}
if (-not $python -or -not (Test-Path $python)) { throw 'Python을 찾지 못했습니다. 회의록 서버가 쓰는 Python 경로를 확인하세요.' }
$python = $python.Trim()
$pythonw = Join-Path (Split-Path $python) 'pythonw.exe'
if (Test-Path $pythonw) { $python = $pythonw }
Write-Host "Python: $python"

# 2) 포트 사용 여부
if (Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue) {
    throw "포트 $Port 를 이미 다른 프로그램이 쓰고 있습니다. -Port 로 다른 번호를 지정하세요."
}

# 3) 방화벽: 사설망(사내) 주소에서만 허용
Get-NetFirewallRule -DisplayName $RuleName -ErrorAction SilentlyContinue | Remove-NetFirewallRule
New-NetFirewallRule -DisplayName $RuleName -Direction Inbound -Action Allow -Protocol TCP -LocalPort $Port `
    -RemoteAddress @('10.0.0.0/8', '172.16.0.0/12', '192.168.0.0/16') -Profile Any | Out-Null
Write-Host "방화벽 규칙 추가: $RuleName"

# 4) 부팅 시 자동 시작 (로그인 없이, 꺼지면 1분 뒤 재시작)
$server = Join-Path $Here 'server.py'
$action = New-ScheduledTaskAction -Execute $python -Argument "`"$server`" --port $Port" -WorkingDirectory $Here
$trigger = New-ScheduledTaskTrigger -AtStartup
$settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries `
    -ExecutionTimeLimit ([TimeSpan]::Zero) -RestartCount 999 -RestartInterval (New-TimeSpan -Minutes 1)
$principal = New-ScheduledTaskPrincipal -UserId 'SYSTEM' -LogonType ServiceAccount -RunLevel Highest
Register-ScheduledTask -TaskName $TaskName -Action $action -Trigger $trigger -Settings $settings -Principal $principal -Force | Out-Null
Start-ScheduledTask -TaskName $TaskName
Start-Sleep -Seconds 3

if (Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue) {
    $ip = (Get-NetIPAddress -AddressFamily IPv4 | Where-Object { $_.IPAddress -like '172.16.*' } | Select-Object -First 1).IPAddress
    Write-Host "완료: https://$($ip):$Port/ 로 접속하세요." -ForegroundColor Green
} else {
    Write-Warning "서버가 아직 뜨지 않았습니다. '$python `"$server`"' 를 직접 실행해 오류를 확인하세요."
}

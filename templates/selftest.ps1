# selftest.ps1 —— 多 agent 协作本机自检（模板，按需改路径）
#
# 只读检查：策略/仓库/计划任务/锁/状态新鲜度/目录/自动化。
# 用法：
#   powershell -NoProfile -ExecutionPolicy Bypass -File selftest.ps1
#   powershell -NoProfile -ExecutionPolicy Bypass -File selftest.ps1 -Quiet

param(
    [string]$Root = $PSScriptRoot,
    [switch]$Quiet
)

$ErrorActionPreference = 'Continue'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }

$fails = 0
function Item([string]$name, [bool]$ok, [string]$detail, [switch]$WarnOnly) {
    $tag = if ($ok) { 'PASS' } else { if ($WarnOnly) { 'WARN' } else { 'FAIL' } }
    if (-not $ok) { if ($WarnOnly) { $script:warns++ } else { $script:fails++ } }
    if (-not $Quiet -or -not $ok) { Write-Host ("[" + $tag + "] " + $name + "  " + $detail) }
}
$warns = 0

Write-Host '====== 多 agent 协作自检 ======'
Write-Host ("time: " + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'))

# 1 策略文件（按你的项目改）
$policyPath = Join-Path $Root 'inbox-policy.json'
$policy = $null
if (Test-Path $policyPath) {
    try { $policy = Get-Content $policyPath -Raw -Encoding UTF8 | ConvertFrom-Json } catch { }
}
Item 'policy 可解析' ([bool]$policy -or -not (Test-Path $policyPath)) $policyPath -WarnOnly

# 2 仓库路径
$repo = $null
if ($policy -and $policy.repoPath) {
    $repo = $policy.repoPath
    if (-not [System.IO.Path]::IsPathRooted($repo)) { $repo = [System.IO.Path]::GetFullPath((Join-Path $Root $repo)) }
}
Item '仓库目录存在' ([bool]$repo -and (Test-Path $repo)) ([string]$repo)

# 3 计划任务（按你的任务名改）
$taskName = 'agent-inbox'   # ← 改成你的任务名
$task = schtasks /query /tn $taskName /fo LIST 2>&1 | Out-String
Item ('计划任务已安装 ' + $taskName) ($task -match [regex]::Escape($taskName)) $taskName -WarnOnly

# 4 锁文件（若你的脚本用了单实例锁）
Item 'watcher 锁干净' (-not (Test-Path (Join-Path $Root '.watcher.lock'))) '(无 .watcher.lock)'
Item 'daemon 锁干净' (-not (Test-Path (Join-Path $Root '.daemon.lock'))) '(无 .daemon.lock)'

# 5 状态新鲜度
$statePath = Join-Path $Root 'inbox-state.json'
if (Test-Path $statePath) {
    try {
        $st = Get-Content $statePath -Raw -Encoding UTF8 | ConvertFrom-Json
        $fresh = ((Get-Date) - [datetime]::Parse([string]$st.lastRun)).TotalMinutes -lt 10
        Item '上次运行 <10 分钟' $fresh ([string]$st.lastRun)
    } catch { Item '状态可解析' $false 'inbox-state.json' }
} else {
    Item '状态文件' $false '（还没跑过，首跑后生成）' -WarnOnly
}

# 6 队列/事件目录
foreach ($d in @('queue', 'events', 'logs')) {
    if (Test-Path (Join-Path $Root $d)) { Item ('目录存在 ' + $d) $true '' }
}
$q = @(Get-ChildItem (Join-Path $Root 'queue') -File -ErrorAction SilentlyContinue | Where-Object { $_.Name -ne 'latest.md' })
Write-Host ("[INFO] 待处理队列: " + $q.Count + " 条")

Write-Host '=============================='
Write-Host ("FAIL=" + $fails + "  WARN=" + $warns)
if ($fails -gt 0) { exit 1 }
exit 0

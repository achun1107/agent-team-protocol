# shared-memory-check.ps1 —— 共享记忆校验（模板，按你的仓库结构改路径）
#
# 校验 docs/shared-memory/entries/*.md：
#   · frontmatter 字段齐全：id / date / agent / scope / status / supersedes / evidence
#   · id 格式 SM-YYYYMMDD-NNN、全局唯一
#   · status 只能是 active / superseded / stale
#   · evidence 至少 1 条、最多 5 条，每条有 kind + ref
#   · 正文 ≤ 40 行
#   · supersedes 指向的条目必须存在，且被取代条目 status=superseded
#   · 条目总数 ≤ 200
#   · INDEX.md 里能找到所有条目 id（索引一致性）
#
# 用法：
#   powershell -NoProfile -ExecutionPolicy Bypass -File shared-memory-check.ps1
#   powershell -NoProfile -ExecutionPolicy Bypass -File shared-memory-check.ps1 -Root docs/shared-memory -Strict
#
# 退出码：0 通过（Strict 下无 warning）；1 有错误/严格模式有 warning。

param(
    [string]$Root = 'docs/shared-memory',
    [switch]$Strict
)

$ErrorActionPreference = 'Continue'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }

$entriesDir = Join-Path $Root 'entries'
$indexPath = Join-Path $Root 'INDEX.md'
$script:errors = @()
$script:warns = @()

function Add-Err([string]$m) { $script:errors += $m }
function Add-Warn([string]$m) { $script:warns += $m }

if (-not (Test-Path $entriesDir)) {
    Write-Host ("[ERROR] 目录不存在: " + $entriesDir)
    exit 1
}

$files = @(Get-ChildItem $entriesDir -Filter '*.md' -File -ErrorAction SilentlyContinue)
Write-Host '====== shared memory check ======'
Write-Host ("root   : " + (Resolve-Path $Root).Path)
Write-Host ("entries: " + $files.Count)
if ($files.Count -gt 200) { Add-Err ("条目总数 " + $files.Count + " > 200") }

$allowedStatus = @('active', 'superseded', 'stale')
$ids = @{}
$parsed = @()

foreach ($f in $files) {
    $lines = @(Get-Content $f.FullName -Encoding UTF8)
    $name = $f.Name
    if ($lines.Count -lt 3 -or $lines[0].Trim() -ne '---') { Add-Err ($name + ': 缺 frontmatter（首行必须是 ---）'); continue }
    $end = -1
    for ($i = 1; $i -lt $lines.Count; $i++) { if ($lines[$i].Trim() -eq '---') { $end = $i; break } }
    if ($end -lt 0) { Add-Err ($name + ': frontmatter 未闭合'); continue }

    $fm = @($lines[1..($end - 1)])
    $data = @{ evidence = @() }
    $curKey = ''
    $ev = @()
    $lastEv = -1
    foreach ($line in $fm) {
        if ($line -match '^([A-Za-z][A-Za-z0-9_-]*):\s*(.*)$') {
            $curKey = $Matches[1]
            $val = $Matches[2].Trim()
            if ($curKey -eq 'evidence') {
                $data.evidence = @()
            } else {
                $data[$curKey] = $val
            }
        } elseif ($curKey -eq 'evidence' -and $line -match '^\s*-\s*kind:\s*(.+)$') {
            $ev += [pscustomobject]@{ kind = ($Matches[1].Trim().Trim('"', "'")); ref = '' }
            $lastEv = $ev.Count - 1
        } elseif ($curKey -eq 'evidence' -and $lastEv -ge 0 -and $line -match '^\s*ref:\s*(.+)$') {
            $ev[$lastEv].ref = ($Matches[1].Trim().Trim('"', "'"))
        } elseif ($line.Trim() -ne '') {
            Add-Warn ($name + ': frontmatter 有无法识别的行: ' + $line.Trim())
        }
    }
    $data.evidence = $ev

    # id
    $id = [string]$data['id']
    if (-not $id) {
        Add-Err ($name + ': 缺 id')
    } elseif ($id -notmatch '^SM-\d{8}-\d{3}$') {
        Add-Err ($name + ': id 格式应为 SM-YYYYMMDD-NNN，实际 ' + $id)
    } elseif ($ids.ContainsKey($id)) {
        Add-Err ($name + ': id 重复 ' + $id + '（也出现在 ' + $ids[$id] + '）')
    } else {
        $ids[$id] = $name
    }

    # date
    if (-not ([string]$data['date'] -match '^\d{4}-\d{2}-\d{2}$')) { Add-Err ($name + ': date 缺失或不是 YYYY-MM-DD') }
    # agent / scope
    if (-not [string]$data['agent']) { Add-Err ($name + ': 缺 agent') }
    if (-not [string]$data['scope']) { Add-Err ($name + ': 缺 scope') }
    # status
    $status = [string]$data['status']
    if ($allowedStatus -notcontains $status) { Add-Err ($name + ': status 必须是 active/superseded/stale，实际 "' + $status + '"') }
    # evidence
    $ec = @($data.evidence).Count
    if ($ec -lt 1) { Add-Err ($name + ': evidence 至少 1 条') }
    if ($ec -gt 5) { Add-Err ($name + ': evidence 最多 5 条，实际 ' + $ec) }
    foreach ($e in @($data.evidence)) {
        if (-not $e.kind -or -not $e.ref) { Add-Err ($name + ': evidence 每条都要有 kind 和 ref（当前: ' + $e.kind + ' / ' + $e.ref + '）') }
    }
    # 正文行数（frontmatter 之后）
    $body = @($lines[($end + 1)..($lines.Count - 1)])
    $body = @($body | Where-Object { $_.Trim() -ne '' })
    if ($body.Count -gt 40) { Add-Err ($name + ': 正文 ' + $body.Count + ' 行 > 40（拆条）') }

    $parsed += [pscustomobject]@{
        name       = $name
        id         = $id
        status     = $status
        supersedes = [string]$data['supersedes']
    }
}

# supersedes 关系
foreach ($p in $parsed) {
    $s = $p.supersedes
    if (-not $s -or $s -eq '[]') { continue }
    $refs = @()
    if ($s -match '\[(.*)\]') { $refs = @($Matches[1] -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ }) }
    elseif ($s -match '^SM-') { $refs = @($s.Trim()) }
    foreach ($r in $refs) {
        if (-not $ids.ContainsKey($r)) {
            Add-Err ($p.name + ': supersedes 指向不存在的条目 ' + $r)
        } else {
            $target = @($parsed | Where-Object { $_.id -eq $r })[0]
            if ($target.status -ne 'superseded') {
                Add-Err ($p.name + ': 取代了 ' + $r + '，但后者 status 不是 superseded（现为 ' + $target.status + '）')
            }
        }
    }
}

# 索引一致性
if (Test-Path $indexPath) {
    $idx = Get-Content $indexPath -Raw -Encoding UTF8
    foreach ($p in $parsed) {
        if ($p.id -and -not $idx.Contains($p.id)) { Add-Warn ($p.name + ': INDEX.md 里找不到 ' + $p.id) }
    }
} else {
    Add-Warn ('缺少索引文件: ' + $indexPath)
}

# 输出
foreach ($e in $script:errors) { Write-Host ('[FAIL] ' + $e) }
foreach ($w in $script:warns) { Write-Host ('[WARN] ' + $w) }
Write-Host '=============================='
Write-Host ('errors=' + $script:errors.Count + '  warnings=' + $script:warns.Count)
if ($script:errors.Count -gt 0) { exit 1 }
if ($Strict -and $script:warns.Count -gt 0) { exit 1 }
exit 0

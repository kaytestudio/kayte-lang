# Compiles and runs each program here with the given kayte.exe and compares
# what it prints with <name>.expected; run.sh does the same elsewhere.
# A crash shows as an NTSTATUS code (C0000005 is an access violation).
#
#   pwsh tests/ci/smoke/run.ps1 path\to\kayte.exe

param([Parameter(Mandatory)] [string] $Kayte)

$here = $PSScriptRoot
$tmp = New-Item -ItemType Directory (Join-Path ([IO.Path]::GetTempPath()) ([Guid]::NewGuid()))
$failed = 0

foreach ($src in Get-ChildItem $here -File | Where-Object Extension -in '.kayte', '.bas') {
  $name = $src.BaseName
  $bc = Join-Path $tmp "$name.bc"
  $flags = @()
  if ($src.Extension -eq '.bas') { $flags = @('--qbs') }
  $log = & $Kayte @flags --compile $src.FullName -o $bc 2>&1
  if ($LASTEXITCODE -ne 0) {
    "FAIL {0}: didn't compile (exit 0x{1:X8})" -f $name, $LASTEXITCODE
    $log; $failed++; continue
  }
  $log = @(& $Kayte --run $bc 2>&1 | ForEach-Object { "$_".TrimEnd() })
  $code = $LASTEXITCODE
  # What the program printed: between kayte's own lines around the run.
  $start = -1; $end = -1
  for ($i = 0; $i -lt $log.Count; $i++) {
    if ($start -lt 0 -and $log[$i] -like 'Total instructions*') { $start = $i }
    elseif ($start -ge 0 -and $log[$i] -like 'Execution finished successfully*') { $end = $i; break }
  }
  $out = if ($start -ge 0 -and $end -gt $start + 1) { @($log[($start + 1)..($end - 1)]) } else { @() }
  $want = @(Get-Content (Join-Path $here "$name.expected") | ForEach-Object { $_.TrimEnd() })
  if ($code -ne 0 -or (Compare-Object $want $out -SyncWindow 0)) {
    "FAIL {0} (exit 0x{1:X8})" -f $name, $code
    '  expected:'; $want | ForEach-Object { "    $_" }
    '  got:'; $log | ForEach-Object { "    $_" }
    $failed++
  } else {
    "ok   $name"
  }
}
Remove-Item -Recurse $tmp
exit $failed

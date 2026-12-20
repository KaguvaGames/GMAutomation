param([Parameter(Mandatory)][string]$Out, [ValidateSet('Windows', 'HTML5')][string]$Target = 'Windows', [string]$Config = 'Automation',
      [string]$Project = '', [string]$Runtime = '')
# Builds a GameMaker project from a COPY, with the Igor of GameMaker's newest 2024.14 runtime.
#   powershell -ExecutionPolicy Bypass -File tools\windows\build.ps1 -Out <folder> [-Target HTML5] [-Config Default] [-Project <.yyp>]
# Output: <Out>\bin, ready for: python -m gmautomation test ... --game <Out>\bin
$repo = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
if (-not $Project) { $Project = "$repo\source\GMAutomation_gml\GMAutomation.yyp" }
if (-not $Runtime) { $Runtime = (Get-ChildItem 'C:\ProgramData\GameMakerStudio2\Cache\runtimes\runtime-2024.14.*' | Sort-Object { [version]($_.Name -replace 'runtime-') } | Select-Object -Last 1).FullName }
$user = (Get-ChildItem "$env:APPDATA\GameMakerStudio2" -Directory | Where-Object { Test-Path "$($_.FullName)\licence.plist" } | Select-Object -First 1).FullName
if (-not $Runtime -or -not $user) { throw 'GameMaker 2024.14 with a login is needed' }
New-Item -ItemType Directory -Force $Out | Out-Null; $Out = (Resolve-Path $Out).Path
foreach ($d in 'bin', 'copy', 'cache', 'temp') { Remove-Item -Recurse -Force "$Out\$d" -ErrorAction SilentlyContinue }
New-Item -ItemType Directory "$Out\bin" | Out-Null
Copy-Item -Recurse (Split-Path (Resolve-Path $Project).Path -Parent) "$Out\copy"
$name = Split-Path $Project -Leaf
$a = @('-j=4', "--project=$Out\copy\$name", "--rp=$Runtime", "--uf=$user", "--cache=$Out\cache", "--temp=$Out\temp", "--config=$Config", '-r=VM')
Push-Location "$Out\copy"
if ($Target -eq 'HTML5') { & "$Runtime\bin\igor\windows\x64\Igor.exe" @a "--of=$Out\bin\game.zip" "--tf=$Out\bin\game.zip" -- HTML5 zip *> "$Out\igor.log"; $ok = Test-Path "$Out\bin\index.html" }
else { & "$Runtime\bin\igor\windows\x64\Igor.exe" @a "--of=$Out\bin\game.win" "--tf=$Out\game.zip" -- Windows PackageZip *> "$Out\igor.log"; $ok = Test-Path "$Out\game.zip"; if ($ok) { Expand-Archive "$Out\game.zip" "$Out\bin" -Force } }
Pop-Location
foreach ($d in 'copy', 'cache', 'temp', 'game.zip') { Remove-Item -Recurse -Force "$Out\$d" -ErrorAction SilentlyContinue }
if (-not $ok) { Select-String "$Out\igor.log" -Pattern 'error' | Select-Object -First 20 | ForEach-Object { $_.Line }; throw "The build failed: see $Out\igor.log" }
"built: $Out\bin"

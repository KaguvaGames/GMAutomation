param([Parameter(Mandatory)][string]$Out, [string]$Config = "Automation", [string]$Android = "D:\Android", [switch]$SelfTest)
# Builds the demo APK from a COPY of the project (never the repo folder).
#   powershell -ExecutionPolicy Bypass -File tools\windows\apk.ps1 -Out <folder> [-Config Default] [-Android <folder>] [-SelfTest]
# -SelfTest: the app runs the self-test inside the game when it starts (an Android app can't be given -autotest) and ends;
# its result is in logcat ("[autotest] RESULT=PASS") and in files/gmautomation_autotest_log.txt.
# Output: <Out>\gmautomation-<config>-debugkey-<yyyyMMdd-HHmm>-<commit>.apk, a release build signed with Android's
# debug key. Then: python -m gmautomation test tests\lab tests\sample --game <apk>
# The -Android folder holds jdk17, sdk and gm_user, a copy of GameMaker's user folder (licence + local_settings.json
# with the jdk / sdk / ndk paths), so the IDE's own settings stay untouched. Runtime 2024.14.4.268.
# Igor's release build stops at Gradle without a keystore: the script then removes the empty release signing from the
# generated Gradle project, signs with the debug key and runs assembleRelease itself.
$ErrorActionPreference = "Continue"  # PowerShell 5 turns a native tool's stderr into errors: failures are checked below
$repo = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
$project = "$repo\source\GMAutomation_gml"
$rt = "C:\ProgramData\GameMakerStudio2\Cache\runtimes\runtime-2024.14.4.268"
$igor = "$rt\bin\igor\windows\x64\Igor.exe"
$env:JAVA_HOME = "$Android\jdk17"; $env:ANDROID_HOME = "$Android\sdk"; $env:ANDROID_SDK_ROOT = "$Android\sdk"

$stamp = Get-Date -Format "yyyyMMdd-HHmm"
$commit = (git -C $repo rev-parse --short HEAD 2>$null)
if (-not $commit) { $commit = "nocommit" } else { $commit = $commit.Trim() }
if (git -C $repo status --porcelain 2>$null) { $commit += "-dirty" }
$src = "$Out\src_$stamp"
# a list of helper programs of its own: "gradle --stop" of another build would end this one
$env:GRADLE_OPTS = "-Dorg.gradle.daemon=false -Dorg.gradle.daemon.registry.base=$("$src\_daemon".Replace('\', '/'))"
New-Item -ItemType Directory -Force $src | Out-Null
robocopy $project $src /E /NFL /NDL /NJH /NJS /NP | Out-Null
# phones (arm64) and emulators (x86_64)
$opt = "$src\options\android\options_android.yy"
[IO.File]::WriteAllText($opt, [IO.File]::ReadAllText($opt).Replace('"option_android_arch_x86_64":false', '"option_android_arch_x86_64":true'))
if ($SelfTest) {
    $at = "$src\scripts\scr_autotest\scr_autotest.gml"
    [IO.File]::WriteAllText($at, [regex]::Replace([IO.File]::ReadAllText($at), "function autotest_wanted\(\)\r?\n\{", "function autotest_wanted()`n{`n    return true;", 1))
}
$pkg = "com.kaguva.gmautomation"

$log = "$Out\igor_$stamp.log"
Start-Process -WindowStyle Hidden "$env:ANDROID_HOME\platform-tools\adb.exe" "start-server"; Start-Sleep 3
Push-Location $src   # Igor writes output\<Project> under the folder it starts from: keep it in the copy
& $igor -j=2 "--project=$src\GMAutomation.yyp" "--user=$Android\gm_user" "--runtimePath=$rt" "--cache=$src\_cache" "--temp=$src\_temp" "--config=$Config" "--tf=$src\GMAutomation.apk" -- Android Package *> $log
Pop-Location
$proj = "$src\_cache\android\$Config"
$gradle = "$proj\$pkg\build.gradle"
if (-not (Test-Path $gradle)) { throw "Igor made no Gradle project: see $log" }
$g = [IO.File]::ReadAllText($gradle)
$g = [regex]::Replace($g, "(?s)\tsigningConfigs \{.*?\n    \}\r?\n", "", 1)
$g = $g.Replace("signingConfig signingConfigs.release", "")
$g = $g.Replace("getIsDefault().set(true)", "getIsDefault().set(true)`n`t`t`tsigningConfig signingConfigs.debug")
[IO.File]::WriteAllText($gradle, $g)
Remove-Item "$proj\$pkg\build\outputs\apk\release\*.apk" -ErrorAction SilentlyContinue
& cmd /c "`"$proj\gradle\gradlew.bat`" --no-daemon -p `"$proj`" assembleRelease" *>> $log
$apk = Get-ChildItem "$proj\$pkg\build\outputs\apk\release\*.apk" -ErrorAction SilentlyContinue | Select-Object -First 1 -ExpandProperty FullName
if (-not $apk) { throw "No APK: see $log" }
$final = "$Out\gmautomation-$($Config.ToLower())$(if ($SelfTest) { '-selftest' })-debugkey-$stamp-$commit.apk"
Copy-Item $apk $final
"APK: $final ($([math]::Round((Get-Item $final).Length/1MB, 1)) MB)"
"Log: $log"

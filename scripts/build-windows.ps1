# Builds FDC2 Studio for Windows and packs the installer.
#   ./scripts/build-windows.ps1 -QtDir C:\Qt\6.12.1\msvc2022_64 [-Version 1.0.0] [-SkipTests]
# Needs: Visual Studio 2022 build tools (run from the "x64 Native Tools" prompt), CMake, Ninja, NSIS (makensis) and Python 3.
# Steps: build  ->  cmake --install into stage\  ->  windeployqt (Qt's own DLLs and QML)  ->  bundle a small Python with numpy
#        ->  start-up checks  ->  makensis  ->  dist\FDC2-Studio-Setup-<version>.exe
param(
    [Parameter(Mandatory = $true)][string]$QtDir,
    [string]$Version = "1.0.0",
    [string]$PythonVersion = "3.12.8",
    [switch]$SkipTests
)
$ErrorActionPreference = "Stop"
$root  = Resolve-Path (Join-Path $PSScriptRoot "..")
$build = Join-Path $root "build-windows"
$stage = Join-Path $root "stage"
$work  = Join-Path $root "build-windows-work"
$dist  = Join-Path $root "dist"
foreach ($d in @($stage, $work, $dist)) { if (Test-Path $d) { Remove-Item -Recurse -Force $d }; New-Item -ItemType Directory -Force $d | Out-Null }

function Run([string]$what, [scriptblock]$cmd) {
    Write-Host "=== $what"
    & $cmd
    if ($LASTEXITCODE -ne 0) { throw "$what failed (exit code $LASTEXITCODE)" }
}

# 1. build and lay out the program
Run "Configure" { cmake -S $root -B $build -G Ninja -DCMAKE_BUILD_TYPE=Release "-DCMAKE_PREFIX_PATH=$QtDir" "-DFDC2_VERSION=$Version" }
Run "Build" { cmake --build $build }
Run "Install into stage" { cmake --install $build --prefix $stage }

# 2. Qt's DLLs, plugins and QML modules next to the program
$deploy = Join-Path $QtDir "bin\windeployqt.exe"
Run "windeployqt" { & $deploy --release --no-translations --no-system-d3d-compiler --qmldir (Join-Path $root "fdc2ui") --qmldir (Join-Path $root "studio") (Join-Path $stage "fdc2-studio.exe") }

# 3. the Visual C++ runtime (the Qt DLLs need it; the installer must not depend on it being there)
$crt = Get-ChildItem "$env:VCToolsRedistDir\x64\Microsoft.VC*.CRT" -Filter *.dll -ErrorAction SilentlyContinue
if ($crt) { $crt | Copy-Item -Destination $stage } else { Write-Warning "Visual C++ runtime DLLs not found: the installer will rely on the PC having them" }

# 4. a small Python with numpy for the 3D model upload (tools\blender\glb_to_car_mesh.py needs only numpy)
$py = Join-Path $stage "python"
$zip = Join-Path $work "python-embed.zip"
Run "Download embeddable Python" { Invoke-WebRequest "https://www.python.org/ftp/python/$PythonVersion/python-$PythonVersion-embed-amd64.zip" -OutFile $zip }
Expand-Archive $zip -DestinationPath $py
$short = ($PythonVersion -split '\.')[0..1] -join ''
Set-Content (Join-Path $py "python$short._pth") "python$short.zip`n.`nsite-packages`nimport site"
Run "numpy and OpenEXR" { python -m pip install numpy OpenEXR --target (Join-Path $py "site-packages") --only-binary=:all: --platform win_amd64 --python-version ($PythonVersion -replace '\.\d+$','') --implementation cp --no-compile --disable-pip-version-check }
# pip adds two small unsigned programs (f2py.exe, numpy-config.exe) that the Studio never uses. They point at this build machine and are the
# sort of file virus checkers distrust, so they are left out of the installer
$bin = Join-Path $py "site-packages\bin"
if (Test-Path $bin) { Remove-Item -Recurse -Force $bin }
Get-ChildItem (Join-Path $py "site-packages") -Recurse -Directory -Filter tests | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue

# 5. start-up checks (the program with no window: needs only the Qt "offscreen" platform)
function RunStudio([string]$name, [string[]]$argv, [int[]]$okCodes = @(0)) {
    $out = Join-Path $work "$name.log"
    $env:QT_QPA_PLATFORM = "offscreen"
    $p = Start-Process (Join-Path $stage "fdc2-studio.exe") -ArgumentList $argv -Wait -PassThru -NoNewWindow -RedirectStandardOutput $out -RedirectStandardError "$out.err"
    Remove-Item Env:QT_QPA_PLATFORM
    Write-Host "--- $name (exit $($p.ExitCode))"; Get-Content $out -TotalCount 20; Get-Content "$out.err" -TotalCount 20
    if ($okCodes -notcontains $p.ExitCode) { throw "check '$name' failed (exit code $($p.ExitCode)); see $out" }
}
if (-not $SkipTests) {
    $theme = Join-Path $work "new.fdc2theme"; $data = Join-Path $work "studio-data"
    RunStudio "new-theme"   @("--data", $data, "--new-theme", $theme)
    # an empty new theme is reported as "has no items" (exit 1): that is right, so this only proves the program ran and read the file
    RunStudio "check-theme" @("--data", $data, "--check-theme", $theme) @(0, 1)
    if (-not (Select-String -Path (Join-Path $work "check-theme.log") -Pattern "^Theme:" -Quiet)) { throw "check-theme did not read the theme file" }
    RunStudio "drive-test"  @("--data", $data, "--drive-test")
    Run "bundled Python has numpy" { & (Join-Path $py "python.exe") -c "import numpy, struct, json, re, zipfile, zlib, OpenEXR; print('numpy', numpy.__version__)" }
}

# nothing but the Studio itself may be an unsigned program
$unsigned = @(Get-ChildItem $stage -Recurse -Filter *.exe | Where-Object { $_.Name -ne "fdc2-studio.exe" -and (Get-AuthenticodeSignature $_.FullName).Status -ne "Valid" })
if ($unsigned.Count -gt 0) { Write-Warning "Unsigned programs in the installer: $($unsigned.FullName -join ', ')" }

# 6. the installer
Run "makensis" { makensis /V2 "/DVERSION=$Version" "/DSTAGE=$stage" "/DOUTFILE=$(Join-Path $dist "FDC2-Studio-Setup-$Version.exe")" (Join-Path $root "installer\fdc2-studio.nsi") }
Write-Host "`nDone: $(Join-Path $dist "FDC2-Studio-Setup-$Version.exe")"

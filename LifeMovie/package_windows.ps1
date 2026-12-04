$ErrorActionPreference = "Stop"

$godotVersion = "4.7.2-stable"
$pythonVersion = "3.14.10"
$releaseVersion = "v0.1.0"
$godotAssetName = "Godot_v$godotVersion`_win64.exe.zip"
$pythonAssetName = "python-$pythonVersion-embed-amd64.zip"
$projectRoot = $PSScriptRoot
$distRoot = Join-Path $projectRoot "dist"
$buildRoot = Join-Path $distRoot "build"
$stageRoot = Join-Path $distRoot "LifeMovie-Windows-Portable"
$zipPath = Join-Path $distRoot "LifeMovie-Windows-Portable.zip"

if (Test-Path $zipPath) {
    throw "El paquete ya existe: $zipPath"
}
if (Test-Path $stageRoot) {
    Remove-Item -LiteralPath $stageRoot -Recurse -Force
}

$null = New-Item -ItemType Directory -Force -Path $buildRoot
$null = New-Item -ItemType Directory -Force -Path $stageRoot
$godotZip = Join-Path $buildRoot $godotAssetName
$godotExtract = Join-Path $buildRoot "godot"
$pythonZip = Join-Path $buildRoot $pythonAssetName
$pythonExtract = Join-Path $buildRoot "python"

$godotRelease = Invoke-RestMethod `
    -Uri "https://api.github.com/repos/godotengine/godot/releases/tags/$godotVersion" `
    -Headers @{ "User-Agent" = "LifeMovie-packager" }
$godotAsset = $godotRelease.assets | Where-Object name -EQ $godotAssetName | Select-Object -First 1
$sumsAsset = $godotRelease.assets | Where-Object name -EQ "SHA512-SUMS.txt" | Select-Object -First 1
if ($null -eq $godotAsset -or $null -eq $sumsAsset) {
    throw "No se encontraron los archivos oficiales de Godot $godotVersion."
}

$sumsPath = Join-Path $buildRoot "godot-SHA512-SUMS.txt"
if (-not (Test-Path $godotZip)) {
    Invoke-WebRequest -Uri $godotAsset.browser_download_url -UseBasicParsing -OutFile $godotZip
}
if (-not (Test-Path $sumsPath)) {
    Invoke-WebRequest -Uri $sumsAsset.browser_download_url -UseBasicParsing -OutFile $sumsPath
}
$sumLine = Get-Content $sumsPath | Where-Object { $_ -match [regex]::Escape($godotAssetName) } | Select-Object -First 1
if (-not $sumLine) {
    throw "No se encontro el checksum SHA-512 de $godotAssetName."
}
$expectedGodotHash = ($sumLine.Trim() -split "\s+")[0].ToLowerInvariant()
$actualGodotHash = (Get-FileHash $godotZip -Algorithm SHA512).Hash.ToLowerInvariant()
if ($actualGodotHash -ne $expectedGodotHash) {
    throw "El checksum de Godot no coincide."
}

$pythonUrl = "https://www.python.org/ftp/python/$pythonVersion/$pythonAssetName"
if (-not (Test-Path $pythonZip)) {
    Invoke-WebRequest -Uri $pythonUrl -UseBasicParsing -OutFile $pythonZip
}
$expectedPythonHash = "90905e64a840557d8c1bc4f5b74db3d7ee85e3ffb217611cac1c7813acea4159"
$actualPythonHash = (Get-FileHash $pythonZip -Algorithm SHA256).Hash.ToLowerInvariant()
if ($actualPythonHash -ne $expectedPythonHash) {
    throw "El checksum de Python $pythonVersion no coincide."
}

if (Test-Path $godotExtract) {
    Remove-Item -LiteralPath $godotExtract -Recurse -Force
}
if (Test-Path $pythonExtract) {
    Remove-Item -LiteralPath $pythonExtract -Recurse -Force
}
Expand-Archive -LiteralPath $godotZip -DestinationPath $godotExtract
Expand-Archive -LiteralPath $pythonZip -DestinationPath $pythonExtract

$godotExe = Get-ChildItem $godotExtract -Filter "Godot_v$godotVersion`_win64.exe" -File | Select-Object -First 1
if ($null -eq $godotExe) {
    throw "No se encontro el ejecutable oficial de Godot."
}

$projectStage = Join-Path $stageRoot "LifeMovie"
$null = New-Item -ItemType Directory -Force -Path $projectStage
robocopy $projectRoot $projectStage /E `
    /XD ".godot" "__pycache__" "tests" "dist" "build" "export_templates" "feature_profiles" "script_templates" "text_editor_themes" `
    /XF "*.pyc" "*.mp4" "*.mov" "*.mkv" "*.avi" "*.webm" "*.wav" "Iniciar_Life_Movie.bat" "package_windows.ps1" | Out-Null
if ($LASTEXITCODE -ge 8) {
    throw "No se pudo preparar el código fuente del proyecto (robocopy $LASTEXITCODE)."
}

Copy-Item $godotExe.FullName (Join-Path $stageRoot "LifeMovie.exe")
$pythonStage = Join-Path $stageRoot "runtime\python"
$null = New-Item -ItemType Directory -Force -Path $pythonStage
Copy-Item (Join-Path $pythonExtract "*") $pythonStage -Recurse

$godotLicenseUrl = "https://raw.githubusercontent.com/godotengine/godot/$godotVersion/COPYRIGHT.txt"
Invoke-WebRequest -Uri $godotLicenseUrl -UseBasicParsing -OutFile (Join-Path $stageRoot "Godot-COPYRIGHT.txt")
$pythonLicenseUrl = "https://raw.githubusercontent.com/python/cpython/v$pythonVersion/LICENSE"
Invoke-WebRequest -Uri $pythonLicenseUrl -UseBasicParsing -OutFile (Join-Path $stageRoot "Python-LICENSE.txt")
Copy-Item (Join-Path $projectRoot "Iniciar_Life_Movie.bat") $stageRoot
Copy-Item (Join-Path $projectRoot "README.md") (Join-Path $stageRoot "LEEME.md")

$portablePython = Join-Path $pythonStage "python.exe"
$pythonCheck = & $portablePython -c "import json, sys; print(sys.version.split()[0])"
if ($LASTEXITCODE -ne 0 -or $pythonCheck -ne $pythonVersion) {
    throw "El Python portable no inició correctamente."
}

$appOutput = & (Join-Path $stageRoot "LifeMovie.exe") --headless --path $projectStage --quit-after 3 2>&1
$appOutputText = $appOutput -join "`n"
if ($appOutputText -match "SCRIPT ERROR|Parse Error|ERROR: Failed to load script") {
    throw "Godot reportó errores al iniciar Life Movie:`n$appOutputText"
}

Add-Type -AssemblyName System.IO.Compression.FileSystem
[System.IO.Compression.ZipFile]::CreateFromDirectory(
    $stageRoot,
    $zipPath,
    [System.IO.Compression.CompressionLevel]::Optimal,
    $false
)
Remove-Item -LiteralPath $stageRoot -Recurse -Force
Remove-Item -LiteralPath $buildRoot -Recurse -Force
Write-Output "Paquete $releaseVersion creado: $zipPath"

# Laedt alle Blender-Modelle neu hoch, diesmal mit der Gruppe als Besitzer,
# und pusht die neuen Asset-IDs nach GitHub.
#
# Hintergrund: Das Spiel (Universe 10784780001) gehoert seit 16.12.2026 der
# Gruppe "TheLongRide-Studio" (ID 920408312). Modelle, die einer Person gehoeren,
# laden darin nicht ("User is not authorized to access Asset").
#
# Start (im Repo-Ordner, PowerShell):
#   powershell -ExecutionPolicy Bypass -File tools\roblox\gruppe_upload.ps1
#
# Das Skript fragt einmal nach dem API-Schluessel der Gruppe (von Valentin).
# Der Schluessel wird NICHT gespeichert, nur fuer diesen Lauf benutzt.
# Bricht etwas ab: einfach neu starten, schon Hochgeladenes wird uebersprungen.

$ErrorActionPreference = "Stop"
$GroupId = "920408312"

# In den Repo-Ordner wechseln (zwei Ebenen ueber diesem Skript)
$Repo = Resolve-Path (Join-Path $PSScriptRoot "..\..")
Set-Location $Repo
Write-Host "Repo: $Repo"

# Python suchen
$Py = $null
foreach ($c in @("python", "py", "python3")) {
    if (Get-Command $c -ErrorAction SilentlyContinue) { $Py = $c; break }
}
if (-not $Py) {
    Write-Host "Python fehlt. Installieren: https://www.python.org/downloads/ (Haken bei 'Add to PATH')." -ForegroundColor Red
    exit 1
}

# Schluessel abfragen (wird beim Tippen nicht angezeigt)
$Secure = Read-Host -AsSecureString "API-Schluessel der Gruppe einfuegen (Rechtsklick = Einfuegen), dann Enter"
$Bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($Secure)
$Key = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($Bstr)
[Runtime.InteropServices.Marshal]::ZeroFreeBSTR($Bstr)
if ([string]::IsNullOrWhiteSpace($Key)) {
    Write-Host "Kein Schluessel eingegeben, Abbruch." -ForegroundColor Red
    exit 1
}

$env:ROBLOX_API_KEY = $Key.Trim()
$env:ROBLOX_GROUP_ID = $GroupId
Remove-Item Env:ROBLOX_USER_ID -ErrorAction SilentlyContinue

try {
    Write-Host "`n1) Probe-Lauf (laedt noch nichts hoch):" -ForegroundColor Cyan
    & $Py tools/roblox/upload_assets.py --dry-run
    if ($LASTEXITCODE -ne 0) { throw "Probe-Lauf fehlgeschlagen" }

    Write-Host "`n2) Hochladen fuer die Gruppe $GroupId ..." -ForegroundColor Cyan
    & $Py tools/roblox/upload_assets.py --force
    if ($LASTEXITCODE -ne 0) { throw "Upload fehlgeschlagen. Einfach nochmal starten, Erledigtes wird uebersprungen." }

    Write-Host "`n3) Neue Asset-IDs nach GitHub ..." -ForegroundColor Cyan
    git add src/shared/ModelIds.luau assets/asset_ids.json
    git diff --cached --quiet
    if ($LASTEXITCODE -ne 0) {
        git commit -m "Modelle neu hochgeladen: Besitzer ist jetzt die Gruppe $GroupId"
        git push
        if ($LASTEXITCODE -ne 0) { throw "git push fehlgeschlagen" }
    } else {
        Write-Host "Keine neuen IDs zum Committen."
    }
    Write-Host "`nFertig. In Studio Rojo verbinden und Play druecken: Baeume und Haeuser sollten wieder da sein." -ForegroundColor Green
}
finally {
    # Schluessel aus dem Speicher dieses Fensters entfernen
    Remove-Item Env:ROBLOX_API_KEY -ErrorAction SilentlyContinue
    $Key = $null
}

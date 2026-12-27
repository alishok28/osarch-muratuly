# Collects the Lab 12 evidence on Windows: before, onboarding, after, diff, second run.
# Usage (as administrator): .\run-windows.ps1 -UserName <username> -FullName "<Full Name>"
param(
    [string]$UserName,
    [string]$FullName
)

$ErrorActionPreference = 'Stop'

if (-not $UserName -or -not $FullName) {
    Write-Host 'Usage: .\run-windows.ps1 -UserName <username> -FullName "<Full Name>"'
    exit 1
}
if (Get-LocalUser -Name $UserName -ErrorAction SilentlyContinue) {
    Write-Host "User '$UserName' already exists, so a 'before' state cannot be captured. Use another username."
    exit 1
}

$onboard = Join-Path $PSScriptRoot 'onboard.ps1'
$evidence = Join-Path (Split-Path $PSScriptRoot -Parent) 'evidence'
New-Item -ItemType Directory -Path $evidence -Force | Out-Null

function Save-Text([string]$Name, $Lines) {
    # UTF-8 without BOM, so the files read correctly on Linux and GitHub
    $text = ($Lines | Out-String -Width 200) -replace "`r`n", "`n"
    [IO.File]::WriteAllText((Join-Path $evidence $Name), $text, (New-Object Text.UTF8Encoding($false)))
}

function Get-State {
    "# captured: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') on $env:COMPUTERNAME"
    'PS> Get-LocalUser'
    Get-LocalUser | Sort-Object Name | Format-Table Name, Enabled, FullName, PasswordExpires -AutoSize | Out-String -Width 200
    'PS> Get-LocalGroup'
    Get-LocalGroup | Sort-Object Name | Format-Table Name -AutoSize | Out-String -Width 200
    foreach ($sid in 'S-1-5-32-544', 'S-1-5-32-545') {
        $group = Get-LocalGroup -SID $sid
        "PS> net localgroup $($group.Name)"
        net localgroup $group.Name
    }
    'PS> net localgroup LabStaff'
    if (Get-LocalGroup -Name LabStaff -ErrorAction SilentlyContinue) { net localgroup LabStaff } else { 'group does not exist' }
    foreach ($folder in 'C:\LabStaff', "C:\LabHomes\$UserName") {
        "PS> icacls $folder"
        if (Test-Path -LiteralPath $folder) { icacls $folder } else { 'folder does not exist' }
    }
    "PS> net user $UserName"
    if (Get-LocalUser -Name $UserName -ErrorAction SilentlyContinue) { net user $UserName } else { 'user does not exist' }
    "PS> ([ADSI]'WinNT://./$UserName,user').PasswordExpired.Value   # 1 = must change password at next logon"
    if (Get-LocalUser -Name $UserName -ErrorAction SilentlyContinue) { ([ADSI]"WinNT://./$UserName,user").PasswordExpired.Value } else { 'user does not exist' }
    'PS> net accounts'
    net accounts
}

$before = ((Get-State) -join "`n") -split "`r?`n"
Save-Text 'windows-before.txt' $before

& $onboard -UserName $UserName -FullName $FullName
if ($LASTEXITCODE -ne 0) {
    Write-Host 'Onboarding did not finish, so no "after" state was saved.'
    exit 1
}

$after = ((Get-State) -join "`n") -split "`r?`n"
Save-Text 'windows-after.txt' $after

$diff = Compare-Object $before $after | Where-Object { $_.InputObject.Trim() } | ForEach-Object {
    if ($_.SideIndicator -eq '=>') { "+ $($_.InputObject)" } else { "- $($_.InputObject)" }
}
Save-Text 'windows-diff.txt' $diff

$second = & $onboard -UserName $UserName -FullName $FullName *>&1
$code = $LASTEXITCODE
Save-Text 'second-run-windows.txt' @(
    '=== Windows: second run with the same input ==='
    "PS> .\onboard.ps1 -UserName $UserName -FullName `"$FullName`""
    $second
    "exit code: $code"
)

Get-Content (Join-Path $evidence 'windows-diff.txt')
Get-Content (Join-Path $evidence 'second-run-windows.txt')

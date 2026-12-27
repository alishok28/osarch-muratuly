# Onboard a new employee: account, groups, home, shared folder, password policy.
# Usage (as administrator): .\onboard.ps1 -UserName <username> -FullName "<Full Name>"
param(
    [string]$UserName,
    [string]$FullName
)

$ErrorActionPreference = 'Stop'

$Group = 'LabStaff'
$Shared = 'C:\LabStaff'
$HomeRoot = 'C:\LabHomes'
$MinLength = 12

function Stop-WithMessage([string]$Message) {
    Write-Host "Error: $Message"
    exit 1
}

function Invoke-Native([string]$Program, [string[]]$Arguments) {
    $output = & $Program @Arguments
    if ($LASTEXITCODE -ne 0) {
        throw "$Program failed with exit code ${LASTEXITCODE}: $output"
    }
}

function ConvertTo-PlainText([securestring]$Secure) {
    (New-Object System.Net.NetworkCredential('', $Secure)).Password
}

# 1. Validate everything before changing anything
if (-not $UserName -or -not $FullName) {
    Stop-WithMessage 'both parameters are required. Usage: .\onboard.ps1 -UserName <username> -FullName "<Full Name>"'
}
if ($UserName -cnotmatch '^[a-z][a-z0-9-]{1,19}$') {
    Stop-WithMessage "username '$UserName' is invalid. Use 2-20 characters: lower-case letters, digits, hyphens; start with a letter."
}
$identity = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $identity.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Stop-WithMessage 'administrator rights are required. Open PowerShell with "Run as administrator".'
}
if (Get-LocalUser -Name $UserName -ErrorAction SilentlyContinue) {
    Stop-WithMessage "user '$UserName' already exists. Nothing was changed. Choose another username or remove the old account first."
}
if (Get-LocalGroup -Name $UserName -ErrorAction SilentlyContinue) {
    Stop-WithMessage "a group named '$UserName' already exists. Nothing was changed. Choose another username."
}
$userHome = Join-Path $HomeRoot $UserName
if (Test-Path -LiteralPath $userHome) {
    Stop-WithMessage "$userHome already exists without an account. Nothing was changed. Check whose files these are first."
}

$password = Read-Host "Temporary password (at least $MinLength characters)" -AsSecureString
$repeated = Read-Host 'Repeat the password' -AsSecureString
if ((ConvertTo-PlainText $password) -cne (ConvertTo-PlainText $repeated)) {
    Stop-WithMessage 'the passwords do not match. Nothing was changed.'
}
if ($password.Length -lt $MinLength) {
    Stop-WithMessage "the password is shorter than $MinLength characters. Nothing was changed."
}

$created = $false
try {
    # 2. Department group and its shared folder (kept if they already exist)
    if (-not (Get-LocalGroup -Name $Group -ErrorAction SilentlyContinue)) {
        New-LocalGroup -Name $Group -Description 'Lab staff: access to the shared folder only' | Out-Null
    }
    New-Item -ItemType Directory -Path $Shared, $HomeRoot -Force | Out-Null
    # S-1-5-18 = SYSTEM, S-1-5-32-544 = Administrators (SIDs work in every language)
    Invoke-Native icacls @($Shared, '/inheritance:r', '/grant:r', '*S-1-5-18:(OI)(CI)F', '*S-1-5-32-544:(OI)(CI)F', "${Group}:(OI)(CI)M")

    # 3. Account: standard user plus the department group
    New-LocalUser -Name $UserName -FullName $FullName -Password $password -Description 'Created by onboard.ps1' | Out-Null
    $created = $true
    Add-LocalGroupMember -SID 'S-1-5-32-545' -Member $UserName
    Add-LocalGroupMember -Name $Group -Member $UserName

    # 4. Private home folder
    New-Item -ItemType Directory -Path $userHome | Out-Null
    Invoke-Native icacls @($userHome, '/inheritance:r', '/grant:r', '*S-1-5-18:(OI)(CI)F', '*S-1-5-32-544:(OI)(CI)F', "${UserName}:(OI)(CI)M")

    # 5. Password policy: never blank, must be changed at first logon, then expires by the system rule
    Set-LocalUser -Name $UserName -PasswordNeverExpires $false
    Invoke-Native net @('user', $UserName, "/homedir:$userHome", '/passwordreq:yes', '/logonpasswordchg:yes')
}
catch {
    Write-Host "Error: onboarding failed. $($_.Exception.Message)"
    if ($created) {
        Remove-LocalUser -Name $UserName
        if (Test-Path -LiteralPath $userHome) {
            Remove-Item -LiteralPath $userHome -Recurse -Force
        }
        Write-Host "The incomplete account '$UserName' was removed. Fix the problem and run again."
    }
    exit 1
}

Write-Host "User '$UserName' ($FullName) was created."
Write-Host "Groups: Users, $Group"
Write-Host "Home: $userHome (private). Shared folder: $Shared."
Write-Host 'The password must be changed at first logon.'
exit 0

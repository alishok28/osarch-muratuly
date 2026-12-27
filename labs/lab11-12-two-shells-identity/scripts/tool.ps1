param([string]$Action)

$ErrorActionPreference = 'Stop'

function Show-Disk {
    Get-PSDrive -PSProvider FileSystem |
        Select-Object Name,
            @{Name = 'UsedGB'; Expression = { [math]::Round($_.Used / 1GB, 2) }},
            @{Name = 'FreeGB'; Expression = { [math]::Round($_.Free / 1GB, 2) }},
            Root |
        Format-Table -AutoSize | Out-String -Width 200
}

function Show-Largest {
    $path = Read-Host 'Path'

    if ([string]::IsNullOrWhiteSpace($path) -or -not (Test-Path -LiteralPath $path -PathType Container)) {
        Write-Host "Directory '$path' not found. Enter an existing directory, for example C:\Windows."
        return
    }

    Get-ChildItem -LiteralPath $path -File -Recurse -ErrorAction SilentlyContinue -ErrorVariable skipped |
        Sort-Object Length -Descending |
        Select-Object -First 10 Length, FullName |
        Format-Table -AutoSize | Out-String -Width 200

    if ($skipped) {
        Write-Host "Warning: some directories in '$path' could not be read. Run as administrator to include them."
    }
}

function Show-Logs {
    Get-WinEvent -LogName System -MaxEvents 20 |
        Select-Object TimeCreated, Id, LevelDisplayName, ProviderName |
        Format-Table -AutoSize | Out-String -Width 200
}

function Show-Users {
    quser | Out-String
}

# With an argument: run one action and exit (used by Task Scheduler)
if ($Action) {
    try {
        switch ($Action) {
            'disk'  { Show-Disk }
            'logs'  { Show-Logs }
            'users' { Show-Users }
            default {
                Write-Host "Unknown action '$Action'. Use: .\tool.ps1 disk, logs or users. Run without arguments for the menu."
                exit 1
            }
        }
    }
    catch {
        Write-Host "Error: $($_.Exception.Message)"
        exit 1
    }
    exit 0
}

while ($true) {
    Write-Host "`n1) Disk usage`n2) Ten largest files`n3) Last 20 log entries`n4) Logged-on users`n0) Exit"
    $choice = Read-Host 'Choose [0-4]'
    try {
        switch ($choice) {
            '1' { Show-Disk }
            '2' { Show-Largest }
            '3' { Show-Logs }
            '4' { Show-Users }
            '0' { exit 0 }
            default { Write-Host "Invalid choice '$choice'. Enter a number from 0 to 4." }
        }
    }
    catch {
        Write-Host "Error: $($_.Exception.Message)"
    }
}
<#
.SYNOPSIS
    Cleans the HR staff export and builds a report by department.

.DESCRIPTION
    Reads the staff list, repairs names with broken encoding, normalises
    names, emails, departments and dates, and removes duplicates by email.
    A row that cannot be repaired is kept, marked CHECK and explained.
    Nothing is dropped without being counted in the summary.

    Writes two files to OutputDir:
      staff-clean.csv    one row per person, with Status and Issues columns
      staff-report.html  totals and staff grouped by department

    Works in Windows PowerShell 5.1 and in PowerShell 7.

.PARAMETER InputPath
    Path to the source CSV. The separator can be a comma, a semicolon or a tab.

.PARAMETER OutputDir
    Directory for staff-clean.csv and staff-report.html. It is created if it
    does not exist. Earlier versions of the two files are replaced.

.EXAMPLE
    .\Build-StaffReport.ps1 -InputPath .\input\staff-raw.csv -OutputDir .\output

.NOTES
    Exit codes: 0 = report built, 1 = nothing was built, see the message.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$InputPath,
    [Parameter(Mandatory)][string]$OutputDir
)

$ErrorActionPreference = 'Stop'

# Spellings of each department. A new department must be added here,
# otherwise its rows are marked CHECK.
$Departments = @{
    'Accounting' = 'accounting', 'accounts', 'бухгалтерия'
    'HR'         = 'hr', 'human resources', 'кадры'
    'IT'         = 'it', 'i.t.', 'information technology'
    'Logistics'  = 'logistics', 'логистика'
    'Management' = 'management', 'руководство'
    'Marketing'  = 'marketing', 'маркетинг'
    'Sales'      = 'sales', 'продажи'
}

# Headers accepted for each column, compared without spaces and case.
$Columns = [ordered]@{
    Name       = 'fullname', 'name', 'employee', 'фио'
    Email      = 'email', 'e-mail', 'mail'
    Department = 'department', 'dept', 'отдел'
    Position   = 'position', 'jobtitle', 'title', 'должность'
    HireDate   = 'hiredate', 'startdate', 'датаприема'
}

$Culture = [Globalization.CultureInfo]::InvariantCulture

function Stop-WithMessage([string]$Message) {
    [Console]::Error.WriteLine("Error: $Message")
    exit 1
}

function Read-TextFile([string]$Path) {
    # UTF-8 if the bytes are valid UTF-8, otherwise Windows-1251.
    $bytes = [IO.File]::ReadAllBytes($Path)
    try {
        $text = (New-Object Text.UTF8Encoding($false, $true)).GetString($bytes)
    }
    catch {
        $text = [Text.Encoding]::GetEncoding(1251).GetString($bytes)
    }
    $text.TrimStart([char]0xFEFF)
}

function Repair-Encoding([string]$Text) {
    # UTF-8 text that was once opened as Windows-1251 or 1252. Undo that step,
    # and accept the result only if the bytes are valid UTF-8.
    if ($Text -notmatch '[^\x00-\x7F]') { return $Text }
    $strict = New-Object Text.UTF8Encoding($false, $true)
    foreach ($codePage in 1252, 1251) {
        $encoding = [Text.Encoding]::GetEncoding($codePage,
            [Text.EncoderFallback]::ExceptionFallback, [Text.DecoderFallback]::ExceptionFallback)
        try {
            $bytes = foreach ($char in $Text.ToCharArray()) {
                # Bytes with no letter in the code page stay as control characters
                if ([int]$char -ge 0x80 -and [int]$char -le 0x9F) { [byte][int]$char }
                else { $encoding.GetBytes([string]$char) }
            }
            return $strict.GetString([byte[]]$bytes)
        }
        catch { continue }
    }
    $Text
}

function Format-Name([string]$Text) {
    $name = (Repair-Encoding $Text) -replace '\s+', ' '
    $name = $name.Trim()
    if ($name -match '^([^,]+), ([^,]+)$') { $name = "$($Matches[2]) $($Matches[1])" }
    if ($name -and ($name -ceq $name.ToUpper() -or $name -ceq $name.ToLower())) {
        $name = $Culture.TextInfo.ToTitleCase($name.ToLower())
    }
    $name
}

function ConvertTo-HireDate([string]$Text) {
    # Returns yyyy-MM-dd, or $null if the date is invalid or can be read two ways.
    $formats = [string[]]('yyyy-MM-dd', 'd.M.yyyy')
    if ($Text -match '^(\d{1,2})/(\d{1,2})/\d{4}$') {
        $formats = [string[]]('d/M/yyyy', 'M/d/yyyy')
        if ([int]$Matches[1] -le 12 -and [int]$Matches[2] -le 12 -and [int]$Matches[1] -ne [int]$Matches[2]) {
            return $null
        }
    }
    $date = [datetime]::MinValue
    if ([datetime]::TryParseExact($Text, $formats, $Culture, 'None', [ref]$date)) {
        return $date.ToString('yyyy-MM-dd', $Culture)
    }
    $null
}

function ConvertTo-HtmlText([string]$Text) { [Net.WebUtility]::HtmlEncode($Text) }

function ConvertTo-HtmlTable([string[]]$Headers, $Rows) {
    # Each row is an array of cells. Everything is encoded, so a name cannot break the page.
    '<table><thead><tr>' + (($Headers | ForEach-Object { "<th>$(ConvertTo-HtmlText $_)</th>" }) -join '') + '</tr></thead><tbody>'
    foreach ($row in $Rows) {
        '<tr>' + (($row | ForEach-Object { "<td>$(ConvertTo-HtmlText $_)</td>" }) -join '') + '</tr>'
    }
    '</tbody></table>'
}

# ---------- 1. Check the input ----------

if (-not (Test-Path -LiteralPath $InputPath -PathType Leaf)) {
    Stop-WithMessage "Input file not found: $InputPath. Check the path and try again."
}

try {
    # .NET does not follow the PowerShell folder, so relative paths are made full
    $inputFile = (Resolve-Path -LiteralPath $InputPath).ProviderPath
    $outputFolder = $PSCmdlet.GetUnresolvedProviderPathFromPSPath($OutputDir)

    $text = Read-TextFile $inputFile
    $header = ($text -split "`r?`n", 2)[0]
    $delimiter = ',', ';', "`t" | Sort-Object { $header.Split($_).Count } -Descending | Select-Object -First 1
    $raw = @($text | ConvertFrom-Csv -Delimiter $delimiter)
    if ($raw.Count -eq 0) { Stop-WithMessage "The file has no data rows: $InputPath" }

    $sourceNames = @($raw[0].PSObject.Properties.Name)
    $map = @{}
    foreach ($column in $Columns.Keys) {
        $map[$column] = $sourceNames | Where-Object { ($_ -replace '[\s_]', '').ToLower() -in $Columns[$column] } | Select-Object -First 1
    }
    $missing = @($Columns.Keys | Where-Object { -not $map[$_] })
    if ($missing) {
        Stop-WithMessage "Columns not found: $($missing -join ', '). The file has: $($sourceNames -join ', ')."
    }
    $unused = @($sourceNames | Where-Object { $_ -notin $map.Values })

    # ---------- 2. Clean every row ----------

    $blank = 0
    $line = 1
    $rows = foreach ($item in $raw) {
        $line++
        $value = @{}
        foreach ($column in $Columns.Keys) { $value[$column] = ([string]$item.($map[$column])).Trim() }
        if (-not ($value.Values -join '')) { $blank++; continue }

        $issues = New-Object Collections.Generic.List[string]

        $name = Format-Name $value.Name
        if (-not $name) { $issues.Add('Name is empty') }
        elseif ($name -match '[?\uFFFD]') { $issues.Add('Name is damaged, the letters are lost') }

        $email = $value.Email.ToLower()
        if (-not $email) { $issues.Add('Email is empty') }
        elseif ($email -notmatch '^[^@\s]+@[^@\s]+\.[^@\s]+$') { $issues.Add("Email is not valid: $email") }

        $source = (Repair-Encoding $value.Department) -replace '\s+', ' '
        $department = $Departments.Keys | Where-Object { $source.ToLower() -in $Departments[$_] } | Select-Object -First 1
        if (-not $source) { $issues.Add('Department is empty') }
        elseif (-not $department) { $issues.Add("Department is not known: $source") }

        $position = Repair-Encoding $value.Position
        if (-not $position) { $issues.Add('Position is empty') }

        $hireDate = ''
        if (-not $value.HireDate) { $issues.Add('Hire date is empty') }
        else {
            $hireDate = ConvertTo-HireDate $value.HireDate
            if (-not $hireDate) { $issues.Add("Hire date is invalid or can be read two ways: $($value.HireDate)") }
        }

        [pscustomobject]@{
            Name = $name; Email = $email; Department = [string]$department; Position = $position
            HireDate = [string]$hireDate; Issues = $issues; SourceRow = [string]$line
        }
    }
    $rows = @($rows)

    # ---------- 3. Remove duplicates: same email and same name ----------

    $duplicates = 0
    $result = New-Object Collections.Generic.List[object]
    $seen = @{}
    foreach ($row in $rows) {
        $key = "$($row.Email)|$($row.Name.ToLower())"
        if (-not $row.Email -or -not $row.Name -or -not $seen.ContainsKey($key)) {
            $seen[$key] = $row
            $result.Add($row)
            continue
        }
        # The first row stays. A value it does not have is taken from the duplicate.
        $duplicates++
        $kept = $seen[$key]
        $kept.SourceRow += ", $($row.SourceRow)"
        foreach ($field in @{ Department = 'Department'; Position = 'Position'; HireDate = 'Hire date' }.GetEnumerator()) {
            $old = $kept.($field.Key)
            $new = $row.($field.Key)
            if (-not $old -and $new) {
                $kept.($field.Key) = $new
                [void]$kept.Issues.RemoveAll([Predicate[string]] { param($issue) $issue.StartsWith($field.Value) })
            }
            elseif ($old -and $new -and $old -ne $new) {
                $kept.Issues.Add("Duplicates disagree on $($field.Value.ToLower()): $old or $new")
            }
        }
    }

    # Similar rows that may be different people are only marked, never merged
    foreach ($group in $result | Where-Object Email | Group-Object Email | Where-Object Count -gt 1) {
        foreach ($row in $group.Group) { $row.Issues.Add('Email is shared by different names') }
    }
    foreach ($group in $result | Where-Object { $_.Name -and $_.Name -notmatch '[?\uFFFD]' } | Group-Object Name | Where-Object Count -gt 1) {
        foreach ($row in $group.Group) { $row.Issues.Add('Same name with another email, possible duplicate') }
    }

    $clean = @($result | Sort-Object { -not $_.Department }, Department, Name | ForEach-Object {
        [pscustomobject]@{
            Name = $_.Name; Email = $_.Email; Department = $_.Department; Position = $_.Position; HireDate = $_.HireDate
            Status = $(if ($_.Issues.Count) { 'CHECK' } else { 'OK' })
            Issues = $_.Issues -join '; '
            SourceRow = $_.SourceRow
        }
    })
    $flagged = @($clean | Where-Object Status -eq 'CHECK')

    # ---------- 4. Write both files ----------

    [void][IO.Directory]::CreateDirectory($outputFolder)
    $csvPath = Join-Path $outputFolder 'staff-clean.csv'
    $htmlPath = Join-Path $outputFolder 'staff-report.html'
    if ($csvPath -eq $inputFile) { Stop-WithMessage 'The output would replace the input file. Choose another OutputDir.' }

    $utf8Bom = New-Object Text.UTF8Encoding($true)   # Excel needs the BOM to show Kazakh and Russian names
    [IO.File]::WriteAllLines($csvPath, [string[]]($clean | ConvertTo-Csv -NoTypeInformation), $utf8Bom)

    $groups = @($clean | Group-Object { if ($_.Department) { $_.Department } else { 'No department' } } |
        Sort-Object { $_.Name -eq 'No department' }, Name)
    $totals = @(foreach ($group in $groups) {
        , @($group.Name, $group.Count, @($group.Group | Where-Object Status -eq 'CHECK').Count)
    }) + , @('Total', $clean.Count, $flagged.Count)

    $html = @(
        '<!DOCTYPE html><html lang="en"><head><meta charset="utf-8"><title>Staff report</title><style>'
        'body{font:15px/1.5 "Segoe UI",Arial,sans-serif;max-width:1000px;margin:32px auto;padding:0 16px;color:#1f2933}'
        'table{border-collapse:collapse;width:100%;margin:8px 0 28px}th,td{text-align:left;padding:6px 10px;border-bottom:1px solid #d5dbe1;vertical-align:top}'
        'th{background:#eef2f6}h2{margin-bottom:0}.totals{max-width:460px}.totals tr:last-child td{font-weight:600}'
        '</style></head><body><h1>Staff by department</h1>'
        "<p>Source: $(ConvertTo-HtmlText (Split-Path $inputFile -Leaf)). Built: $((Get-Date).ToString('yyyy-MM-dd HH:mm', $Culture)).</p>"
        "<p>Rows in: $($raw.Count). Blank rows: $blank. Duplicates removed: $duplicates. People in the list: $($clean.Count). Rows to check: $($flagged.Count).</p>"
        '<h2>Totals</h2><div class="totals">'
        ConvertTo-HtmlTable @('Department', 'People', 'To check') $totals
        '</div>'
        if ($flagged) {
            '<h2>Rows to check</h2><p>These could not be repaired automatically. They are also included in the lists below.</p>'
            ConvertTo-HtmlTable @('Row in file', 'Name', 'Email', 'What to check') @($flagged | ForEach-Object { , @($_.SourceRow, $_.Name, $_.Email, $_.Issues) })
        }
        foreach ($group in $groups) {
            "<h2>$(ConvertTo-HtmlText $group.Name) ($($group.Count))</h2>"
            ConvertTo-HtmlTable @('Name', 'Position', 'Email', 'Hire date', 'Status') @($group.Group | ForEach-Object { , @($_.Name, $_.Position, $_.Email, $_.HireDate, $_.Status) })
        }
        '</body></html>'
    )
    [IO.File]::WriteAllLines($htmlPath, [string[]]$html, $utf8Bom)
}
catch {
    Stop-WithMessage "The report was not built. $($_.Exception.Message)"
}

# ---------- 5. Summary ----------

Write-Output "Rows in:                          $($raw.Count)"
Write-Output "Blank rows:                       $blank"
Write-Output "Duplicates removed:               $duplicates"
Write-Output "People in the clean list:         $($clean.Count)"
Write-Output "Rows flagged as unrepairable:     $($flagged.Count)"
if ($unused) { Write-Output "Columns not used:                 $($unused -join ', ')" }
Write-Output "Clean list:  $csvPath"
Write-Output "Report:      $htmlPath"
exit 0

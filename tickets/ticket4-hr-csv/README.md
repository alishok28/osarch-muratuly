# Ticket 4 — HR sent a spreadsheet and it is a disaster

## 1. What was asked

> From: Aliya B. (HR)
> Subject: staff list
>
> Attached is our staff list. I need it by department with totals, and
> some people are in there twice I think. Also the names look strange
> in some places. Could you just clean it up? We will need this every
> month from now on.

## 2. What was actually needed

**Where the request is wrong or incomplete**

- **"Could you just clean it up?"** sounds like a one-off job, but the last sentence says *every month*. Cleaning the file by hand would answer the email and fail next month. The real request is a tool that HR can run on a new file.
- **"With totals"** does not say totals of what. It could be people, salaries or vacancies. The file has no money in it, so I count people, and I also count the rows that need attention.
- **"In there twice I think"** does not define a duplicate. The same email with the same name is one person. The same email with two different names, or the same name with two emails, may be two people, and only HR can tell.
- **"The names look strange in some places"** is really two different faults. Some names were saved in the wrong encoding, and that can be undone. Others are already `????`: the letters are gone, and no script can bring them back.
- **What she did not mention:** the same department is written in several ways (`IT`, `I.T.`, `Information Technology`), dates come in several formats, and some required fields are empty.

**What I would have asked Aliya**

1. Totals of what: only people, or also salaries?
2. Is email unique for every employee, or are some mailboxes shared?
3. What is the official list of departments?
4. Is `05/06/2023` the 5th of June or the 6th of May?
5. Who will run this every month, and on which computer?

**What I assumed instead**

- Totals are the number of people in each department.
- Two rows are one person only if the email **and** the name match. Everything else that looks similar is marked for HR, not merged.
- The department list is the one at the top of the script. A name that is not in it is marked, not guessed.
- A date that can be read two ways is not guessed either. A wrong hire date that looks right is worse than an empty one with a note.
- Aliya works in Excel on Windows, so the script runs in the built-in Windows PowerShell 5.1, and the CSV opens correctly in Excel.

**The input file is not from the instructor.** I did not have the HR file from the ticket, so `input/staff-raw.csv` is a practice file with invented people and the faults the request describes. The script does not depend on it: it finds the columns by their headers, detects the separator, and reads UTF-8 and Windows-1251.

## 3. What I did

```powershell
.\Build-StaffReport.ps1 -InputPath .\input\staff-raw.csv -OutputDir .\output
```

The script works in this order:

1. **Checks the input.** A missing file, an empty file or missing columns stops it with one readable sentence and exit code 1.
2. **Cleans each row:** spaces, letter case, encoding of names, email, department, date.
3. **Removes duplicates.** The first row stays, and a value it does not have is taken from the duplicate.
4. **Marks what it could not repair** as `CHECK`, with the reason and the row number in the source file.
5. **Writes** `staff-clean.csv` and `staff-report.html`, and prints the summary.

### Result

| | Rows |
|---|---|
| Rows in | 34 |
| Blank rows | 1 |
| Duplicates removed | 4 |
| **People in the clean list** | **29** |
| of them flagged as unrepairable | 12 |

34 = 29 + 4 + 1, so every row is accounted for.

### Decisions

| Decision | Alternative | Why |
|---|---|---|
| Duplicate = same email and same name | Email only, as in the example header | `y.akhmetov@…` belongs to both Yerlan and Yerbol. By email alone, one of them would disappear from the staff list. |
| Flag conflicts between duplicates | Keep the first row silently | Dina Orazova is in Marketing in one row and Sales in the other. The script does not know which is current. |
| Undo the wrong encoding and accept the result only if it is valid UTF-8 | A table of replacements such as `Ð` → a letter | The check makes the repair safe: a name that was correct is not changed. |
| Flagged people stay in the report and the totals | A separate file for bad rows | They are real employees. Without them the department totals would be wrong. |
| Department spellings are a table in the script | Fuzzy matching | Fuzzy matching would put a new department into a similar old one without telling anybody. The price is that a new department has to be added by hand. |
| `[Console]::Error` and `exit 1` for errors | `Write-Error` | In PowerShell 5.1 `Write-Error` also prints the line and category, which looks like a crash to an HR manager. |

## 4. Evidence

| File | What it proves |
|---|---|
| [`output/staff-clean.csv`](output/staff-clean.csv) | The clean list with the `Status`, `Issues` and `SourceRow` columns |
| [`output/staff-report.html`](output/staff-report.html) | The report by department, with totals and the rows to check |
| [`evidence/get-help-output.txt`](evidence/get-help-output.txt) | `Get-Help` works on the script |
| [`evidence/missing-file-error.txt`](evidence/missing-file-error.txt) | A wrong path gives a clear message and exit code 1, and no output folder is created |
| [`evidence/run-on-another-machine.txt`](evidence/run-on-another-machine.txt) | The script runs in Windows PowerShell 5.1, from an unrelated folder and from a path with a space |

**Limit of the last file:** it should be a run by a partner on their computer. I had no partner for this ticket, so it is my own Windows VM. The script was written and first tested in PowerShell 7 on Linux, so this was a different system and a different PowerShell version, but it was not a stranger's machine.

That run was still useful. The numbers were the same, but the output files were not: PowerShell 5.1 and 7 put the row without a department in different places. I made the order explicit and ran it again.

## 5. What I would do differently

- **Ask for the department list and the date format before writing code.** Two of the five questions above would have removed several `CHECK` rows.
- **Move the department table into a separate CSV.** Now HR has to edit the script to add a department, and that should not be their job.
- **Get a real run on somebody else's computer.** My VM has my settings, and a stranger's machine could fail in a way I did not think of.
- **Test in PowerShell 5.1 from the beginning.** The first tests were in version 7, and the difference in sorting appeared only at the end.

## AI assistance

Claude (Anthropic) wrote the script and the practice input file, ran the tests in my Windows VM and drafted this report.

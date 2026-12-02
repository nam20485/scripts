function Get-OpenSshServerDefaultShell {
    # Returns the DefaultShell path, or $null if the value is not set.
    $defaultShell = Get-ItemProperty -Path "HKLM:\SOFTWARE\OpenSSH" -Name DefaultShell -ErrorAction SilentlyContinue
    return $defaultShell.DefaultShell
}

function Set-OpenSshServerDefaultShell {
    [CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High', PositionalBinding = $false)]
    param (
        [Parameter(Mandatory = $true)]
        [string]$ShellPath
    )

    if (-not (Test-Path $ShellPath)) {
        # Write-Warning/Write-Host rather than Write-Output: Write-Output would become part of the return value.
        Write-Warning "The path you entered does not exist. Please check the path and try again."
        return $false
    }

    # ConfirmImpact = 'High' makes ShouldProcess prompt "Are you sure you want to perform this action?".
    if ($PSCmdlet.ShouldProcess("HKLM:\SOFTWARE\OpenSSH", "Set DefaultShell to $ShellPath")) {
        New-ItemProperty -Path "HKLM:\SOFTWARE\OpenSSH" -Name DefaultShell -Value $ShellPath -PropertyType String -Force -ErrorAction Stop | Out-Null
        return $true
    }

    Write-Host "Operation cancelled by user."
    return $false
}

# Writing to HKLM requires an elevated session.
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    throw "This script must be run as Administrator."
}

$currentShell = Get-OpenSshServerDefaultShell
Write-Host "Current default shell: $currentShell"

# export the current registry key to a reg file for backup purposes
# (reg.exe export handles .reg escaping/encoding and backs up every value in the key)
$regFilePath = "C:\OpenSshServerDefaultShellBackup.reg"
reg.exe export "HKLM\SOFTWARE\OpenSSH" $regFilePath /y

# Have user select a new default shell from a list of options or enter their own.
$defaultShellOptions = @(
    "I want to enter my own shell path",
    "C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe",
    "C:\Windows\System32\cmd.exe",
    "C:\Program Files\PowerShell\7\pwsh.exe",
    "C:\Windows\System32\bash.exe"
)

$shellIndex = 1
foreach ($option in $defaultShellOptions) {
    Write-Host "${shellIndex}: $option"
    $shellIndex++
}

$shellUpdated = $false
$keepCurrent = $false

do {
    $shellSelection = (Read-Host "Enter selection (1-$($defaultShellOptions.Count)), or leave blank to keep current default shell").Trim()
    $parsedSelection = 0

    if ($shellSelection -eq "") {
        Write-Host "Keeping current default shell."
        $keepCurrent = $true
    }
    elseif ([int]::TryParse($shellSelection, [ref]$parsedSelection) -and $parsedSelection -ge 1 -and $parsedSelection -le $defaultShellOptions.Count) {
        if ($parsedSelection -eq 1) {
            $selectedShell = Read-Host "Enter your own shell path"
        }
        else {
            # The menu is 1-based, the array is 0-based
            $selectedShell = $defaultShellOptions[$parsedSelection - 1]
        }
        $shellUpdated = Set-OpenSshServerDefaultShell -ShellPath $selectedShell
    }
    else {
        Write-Host "Invalid selection. Please select a valid option."
    }
} while (-not $shellUpdated -and -not $keepCurrent)

if ($shellUpdated) {
    Write-Host "Default shell updated successfully."
}
else {
    Write-Host "No changes made."
}

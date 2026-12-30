# Perfect Parry Extender - companion control panel for the Lies of P UE4SS mod.
# Writes control.txt (read by the mod) and shows status.txt (written by the mod).

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

$ModDir      = Split-Path -Parent $MyInvocation.MyCommand.Path
$ControlFile = Join-Path $ModDir 'control.txt'
$StatusFile  = Join-Path $ModDir 'status.txt'
$VanillaWindow = 0.155   # seconds, used for labels before the game reports the real value
$Fps = 60.0

# single instance
$createdNew = $false
$mutex = New-Object System.Threading.Mutex($true, 'Local\PerfectParryExtenderPanel', [ref]$createdNew)
if (-not $createdNew) {
    [System.Windows.Forms.MessageBox]::Show('The Parry Panel is already open.', 'Perfect Parry Extender') | Out-Null
    exit
}

$Multipliers = @(1.0, 1.25, 1.5, 2.0, 3.0, 5.0, 10.0)

function Read-KeyValues([string]$path) {
    $map = @{}
    if (-not (Test-Path $path)) { return $map }
    try {
        $text = [System.IO.File]::ReadAllText($path)
    } catch { return $null }
    foreach ($line in $text -split "`r?`n") {
        $i = $line.IndexOf('=')
        if ($i -gt 0) { $map[$line.Substring(0, $i).Trim()] = $line.Substring($i + 1).Trim() }
    }
    return $map
}

function Format-Window([double]$seconds) {
    '{0:0.000} s ({1:0.0} frames @60)' -f $seconds, ($seconds * $Fps)
}

function Get-OptionLabel([double]$m, [double]$base) {
    $tag = ''
    if ($m -eq 1.0)  { $tag = '  - vanilla' }
    if ($m -eq 10.0) { $tag = '  - test: should be obvious' }
    '{0}x   {1:0.000} s{2}' -f $m, ($base * $m), $tag
}

# ---------------------------------------------------------------- UI
$form = New-Object System.Windows.Forms.Form
$form.Text = 'Perfect Parry Extender'
$form.FormBorderStyle = 'FixedDialog'
$form.MaximizeBox = $false
$form.TopMost = $true
$form.StartPosition = 'Manual'
$form.Location = New-Object System.Drawing.Point(40, 40)
$form.ClientSize = New-Object System.Drawing.Size(380, 268)
$form.Font = New-Object System.Drawing.Font('Segoe UI', 9.5)

$chkEnabled = New-Object System.Windows.Forms.CheckBox
$chkEnabled.Text = 'Extension enabled'
$chkEnabled.Location = New-Object System.Drawing.Point(16, 14)
$chkEnabled.AutoSize = $true
$chkEnabled.Font = New-Object System.Drawing.Font('Segoe UI', 10.5, [System.Drawing.FontStyle]::Bold)
$form.Controls.Add($chkEnabled)

$lblMult = New-Object System.Windows.Forms.Label
$lblMult.Text = 'Parry window multiplier:'
$lblMult.Location = New-Object System.Drawing.Point(16, 50)
$lblMult.AutoSize = $true
$form.Controls.Add($lblMult)

$cmbMult = New-Object System.Windows.Forms.ComboBox
$cmbMult.DropDownStyle = 'DropDownList'
$cmbMult.Location = New-Object System.Drawing.Point(16, 72)
$cmbMult.Size = New-Object System.Drawing.Size(348, 26)
foreach ($m in $Multipliers) { [void]$cmbMult.Items.Add((Get-OptionLabel $m $VanillaWindow)) }
$form.Controls.Add($cmbMult)

$sep = New-Object System.Windows.Forms.Label
$sep.BorderStyle = 'Fixed3D'
$sep.Location = New-Object System.Drawing.Point(16, 112)
$sep.Size = New-Object System.Drawing.Size(348, 2)
$form.Controls.Add($sep)

function New-Row([string]$caption, [int]$y) {
    $c = New-Object System.Windows.Forms.Label
    $c.Text = $caption
    $c.Location = New-Object System.Drawing.Point(16, $y)
    $c.Size = New-Object System.Drawing.Size(80, 20)
    $c.ForeColor = [System.Drawing.Color]::DimGray
    $form.Controls.Add($c)
    $v = New-Object System.Windows.Forms.Label
    $v.Location = New-Object System.Drawing.Point(96, $y)
    $v.Size = New-Object System.Drawing.Size(270, 20)
    $form.Controls.Add($v)
    return $v
}

$valGame    = New-Row 'Game:'     124
$valMod     = New-Row 'Mod:'      148
$valVanilla = New-Row 'Vanilla:'  172
$valActive  = New-Row 'Active:'   196
$valUpdated = New-Row 'Applied:'  220

$lblHint = New-Object System.Windows.Forms.Label
$lblHint.Text = 'In game: F7 on/off, F8 next multiplier (this panel follows along)'
$lblHint.Location = New-Object System.Drawing.Point(16, 244)
$lblHint.AutoSize = $true
$lblHint.ForeColor = [System.Drawing.Color]::Gray
$lblHint.Font = New-Object System.Drawing.Font('Segoe UI', 8)
$form.Controls.Add($lblHint)

# ---------------------------------------------------------------- control file
$script:suppress = $false
$script:lastControlWrite = [datetime]::MinValue

function Set-ControlsFromFile {
    $c = Read-KeyValues $ControlFile
    if ($null -eq $c) { return }
    $en = $true; $m = 1.5
    if ($c.ContainsKey('enabled')) { $en = ($c['enabled'] -eq '1') }
    if ($c.ContainsKey('multiplier')) {
        $parsed = 0.0
        if ([double]::TryParse($c['multiplier'], [System.Globalization.NumberStyles]::Float,
                [System.Globalization.CultureInfo]::InvariantCulture, [ref]$parsed)) { $m = $parsed }
    }
    $idx = -1
    for ($i = 0; $i -lt $Multipliers.Count; $i++) { if ([math]::Abs($Multipliers[$i] - $m) -lt 0.0001) { $idx = $i } }
    $script:suppress = $true
    $chkEnabled.Checked = $en
    if ($idx -ge 0 -and $cmbMult.SelectedIndex -ne $idx) { $cmbMult.SelectedIndex = $idx }
    $script:suppress = $false
}

function Write-ControlFile {
    if ($script:suppress) { return }
    $idx = [math]::Max(0, $cmbMult.SelectedIndex)
    $m = $Multipliers[$idx].ToString([System.Globalization.CultureInfo]::InvariantCulture)
    $en = if ($chkEnabled.Checked) { 1 } else { 0 }
    try {
        [System.IO.File]::WriteAllText($ControlFile, "enabled=$en`nmultiplier=$m`n")
        $script:lastControlWrite = Get-Date
    } catch {}
}

$chkEnabled.Add_CheckedChanged({ Write-ControlFile })
$cmbMult.Add_SelectedIndexChanged({
    if (-not $script:suppress -and $Multipliers[$cmbMult.SelectedIndex] -gt 1.0 -and -not $chkEnabled.Checked) {
        # choosing a multiplier implies you want it on
        $script:suppress = $true; $chkEnabled.Checked = $true; $script:suppress = $false
    }
    Write-ControlFile
})

# ---------------------------------------------------------------- status polling
$script:lastBase = $null

function Update-Status {
    # follow hotkey changes made in game (but not right after our own write)
    if (((Get-Date) - $script:lastControlWrite).TotalSeconds -gt 1) { Set-ControlsFromFile }

    $s = Read-KeyValues $StatusFile
    if ($null -eq $s) { return }   # file busy, try next tick

    $age = [double]::MaxValue
    if ($s.ContainsKey('heartbeat')) {
        $hb = 0L
        if ([long]::TryParse($s['heartbeat'], [ref]$hb)) {
            $age = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds() - $hb
        }
    }

    if ($age -le 3) {
        $valGame.Text = 'Running - mod connected'
        $valGame.ForeColor = [System.Drawing.Color]::ForestGreen
    } else {
        $valGame.Text = 'Not running (settings apply when the game starts)'
        $valGame.ForeColor = [System.Drawing.Color]::DimGray
        $valMod.Text = '-'; $valMod.ForeColor = [System.Drawing.Color]::DimGray
        $valActive.Text = '-'; $valActive.ForeColor = [System.Drawing.Color]::Black
        $valUpdated.Text = '-'
        $valVanilla.Text = Format-Window ($(if ($script:lastBase) { $script:lastBase } else { $VanillaWindow }))
        return
    }

    $found = ($s['found'] -eq '1')
    $inv = [System.Globalization.CultureInfo]::InvariantCulture
    $base = 0.0; $cur = 0.0
    $hasBase = [double]::TryParse($s['base'], [System.Globalization.NumberStyles]::Float, $inv, [ref]$base)
    $hasCur  = [double]::TryParse($s['current'], [System.Globalization.NumberStyles]::Float, $inv, [ref]$cur)

    if ($found -and $hasBase) {
        $isDefault = ($s['object'] -like '*class default*')
        if ($isDefault) {
            $valMod.Text = 'Found defaults - load into the world'
            $valMod.ForeColor = [System.Drawing.Color]::DarkOrange
        } else {
            $valMod.Text = 'Found parry setting - applied'
            $valMod.ForeColor = [System.Drawing.Color]::ForestGreen
        }
        $valVanilla.Text = Format-Window $base
        if ($hasCur) {
            $valActive.Text = Format-Window $cur
            $valActive.ForeColor = $(if ($cur -gt $base + 0.0001) { [System.Drawing.Color]::ForestGreen } else { [System.Drawing.Color]::Black })
        }
        if ($script:lastBase -ne $base -and -not $isDefault) {
            $script:lastBase = $base
            $sel = $cmbMult.SelectedIndex
            $script:suppress = $true
            for ($i = 0; $i -lt $Multipliers.Count; $i++) { $cmbMult.Items[$i] = Get-OptionLabel $Multipliers[$i] $base }
            $cmbMult.SelectedIndex = $sel
            $script:suppress = $false
        }
    } else {
        $valMod.Text = 'Searching... (load a save; press F6 if this stays)'
        $valMod.ForeColor = [System.Drawing.Color]::DarkOrange
        $valActive.Text = '-'
    }
    $valUpdated.Text = $s['lastapply']
}

$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 500
$timer.Add_Tick({ Update-Status })

# initial state
if (-not (Test-Path $ControlFile)) {
    [System.IO.File]::WriteAllText($ControlFile, "enabled=1`nmultiplier=1.5`n")
}
Set-ControlsFromFile
if ($cmbMult.SelectedIndex -lt 0) { $script:suppress = $true; $cmbMult.SelectedIndex = 2; $script:suppress = $false }
Update-Status
$timer.Start()

[void]$form.ShowDialog()
$timer.Stop()
$mutex.ReleaseMutex()

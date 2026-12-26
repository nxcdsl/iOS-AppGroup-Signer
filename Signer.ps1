# ============================================================
#  iOS AppGroup Signer —— AltServer 图形化外壳
#  作用：把 AltServer 藏在托盘里的「Sideload .ipa…」做成一个按钮，
#        自动完成打开托盘菜单、选择 IPA、把路径填进文件对话框。
#  Apple ID 密码与双重认证验证码，始终由用户在 AltServer 弹出的窗口里亲自输入。
#  本项目不收集、不保存、不上传任何账号信息。
# ============================================================

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName UIAutomationTypes

$native = @"
using System;
using System.Runtime.InteropServices;
public class Native {
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int X, int Y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint dwFlags, uint dx, uint dy, uint dwData, int dwExtraInfo);
  [DllImport("user32.dll")] public static extern void keybd_event(byte bVk, byte bScan, uint dwFlags, int dwExtraInfo);
  [DllImport("user32.dll")] public static extern IntPtr FindWindow(string lpClassName, string lpWindowName);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hWnd);
}
"@
Add-Type -TypeDefinition $native -ErrorAction SilentlyContinue

$script:ALTSERVER = "C:\Program Files (x86)\AltServer\AltServer.exe"
$script:DEFAULT_IPA = ""

# ---------------- 界面 ----------------
$form = New-Object System.Windows.Forms.Form
$form.Text = "iOS AppGroup Signer"
$form.Size = New-Object System.Drawing.Size(660, 560)
$form.StartPosition = "CenterScreen"
$form.FormBorderStyle = "FixedSingle"
$form.MaximizeBox = $false
$form.BackColor = [System.Drawing.Color]::FromArgb(45, 45, 48)

$title = New-Object System.Windows.Forms.Label
$title.Text = "iOS AppGroup Signer"
$title.Font = New-Object System.Drawing.Font("Microsoft YaHei UI", 16, [System.Drawing.FontStyle]::Bold)
$title.ForeColor = [System.Drawing.Color]::White
$title.Location = New-Object System.Drawing.Point(20, 14)
$title.AutoSize = $true
$form.Controls.Add($title)

$sub = New-Object System.Windows.Forms.Label
$sub.Text = "用自己的 Apple ID 签名安装 IPA · 自动申请并保留 App Group"
$sub.Font = New-Object System.Drawing.Font("Microsoft YaHei UI", 9)
$sub.ForeColor = [System.Drawing.Color]::FromArgb(180, 180, 186)
$sub.Location = New-Object System.Drawing.Point(22, 50)
$sub.AutoSize = $true
$form.Controls.Add($sub)

$lblIpa = New-Object System.Windows.Forms.Label
$lblIpa.Text = "IPA 安装包："
$lblIpa.Font = New-Object System.Drawing.Font("Microsoft YaHei UI", 9)
$lblIpa.ForeColor = [System.Drawing.Color]::White
$lblIpa.Location = New-Object System.Drawing.Point(22, 92)
$lblIpa.AutoSize = $true
$form.Controls.Add($lblIpa)

$txtIpa = New-Object System.Windows.Forms.TextBox
$txtIpa.Location = New-Object System.Drawing.Point(22, 114)
$txtIpa.Size = New-Object System.Drawing.Size(490, 26)
$txtIpa.Font = New-Object System.Drawing.Font("Microsoft YaHei UI", 9)
$txtIpa.Text = $script:DEFAULT_IPA
$form.Controls.Add($txtIpa)

$btnBrowse = New-Object System.Windows.Forms.Button
$btnBrowse.Text = "浏览…"
$btnBrowse.Location = New-Object System.Drawing.Point(520, 112)
$btnBrowse.Size = New-Object System.Drawing.Size(96, 30)
$btnBrowse.FlatStyle = "Flat"
$btnBrowse.FlatAppearance.BorderColor = [System.Drawing.Color]::FromArgb(90, 90, 96)
$btnBrowse.BackColor = [System.Drawing.Color]::FromArgb(62, 62, 66)
$btnBrowse.ForeColor = [System.Drawing.Color]::White
$btnBrowse.Font = New-Object System.Drawing.Font("Microsoft YaHei UI", 9)
$form.Controls.Add($btnBrowse)

$lblStatus = New-Object System.Windows.Forms.Label
$lblStatus.Text = "就绪"
$lblStatus.Font = New-Object System.Drawing.Font("Microsoft YaHei UI", 9)
$lblStatus.ForeColor = [System.Drawing.Color]::FromArgb(120, 200, 120)
$lblStatus.Location = New-Object System.Drawing.Point(22, 158)
$lblStatus.AutoSize = $true
$form.Controls.Add($lblStatus)

$btnStart = New-Object System.Windows.Forms.Button
$btnStart.Text = "开始签名"
$btnStart.Location = New-Object System.Drawing.Point(22, 190)
$btnStart.Size = New-Object System.Drawing.Size(280, 56)
$btnStart.FlatStyle = "Flat"
$btnStart.FlatAppearance.BorderColor = [System.Drawing.Color]::FromArgb(0, 122, 204)
$btnStart.BackColor = [System.Drawing.Color]::FromArgb(0, 122, 204)
$btnStart.ForeColor = [System.Drawing.Color]::White
$btnStart.Font = New-Object System.Drawing.Font("Microsoft YaHei UI", 13, [System.Drawing.FontStyle]::Bold)
$form.Controls.Add($btnStart)

$btnMenu = New-Object System.Windows.Forms.Button
$btnMenu.Text = "只打开签名菜单"
$btnMenu.Location = New-Object System.Drawing.Point(316, 190)
$btnMenu.Size = New-Object System.Drawing.Size(300, 56)
$btnMenu.FlatStyle = "Flat"
$btnMenu.FlatAppearance.BorderColor = [System.Drawing.Color]::FromArgb(90, 90, 96)
$btnMenu.BackColor = [System.Drawing.Color]::FromArgb(62, 62, 66)
$btnMenu.ForeColor = [System.Drawing.Color]::White
$btnMenu.Font = New-Object System.Drawing.Font("Microsoft YaHei UI", 10)
$form.Controls.Add($btnMenu)

$lblLog = New-Object System.Windows.Forms.Label
$lblLog.Text = "运行记录"
$lblLog.Font = New-Object System.Drawing.Font("Microsoft YaHei UI", 9)
$lblLog.ForeColor = [System.Drawing.Color]::FromArgb(180, 180, 186)
$lblLog.Location = New-Object System.Drawing.Point(22, 262)
$lblLog.AutoSize = $true
$form.Controls.Add($lblLog)

$txtLog = New-Object System.Windows.Forms.TextBox
$txtLog.Location = New-Object System.Drawing.Point(22, 284)
$txtLog.Size = New-Object System.Drawing.Size(594, 200)
$txtLog.Multiline = $true
$txtLog.ScrollBars = "Vertical"
$txtLog.ReadOnly = $true
$txtLog.BackColor = [System.Drawing.Color]::FromArgb(30, 30, 33)
$txtLog.ForeColor = [System.Drawing.Color]::FromArgb(200, 220, 200)
$txtLog.Font = New-Object System.Drawing.Font("Consolas", 9)
$form.Controls.Add($txtLog)

$lblTip = New-Object System.Windows.Forms.Label
$lblTip.Text = "提示：手机要解锁、点过「信任」、并关掉手机上的 VPN/代理。"
$lblTip.Font = New-Object System.Drawing.Font("Microsoft YaHei UI", 8.5)
$lblTip.ForeColor = [System.Drawing.Color]::FromArgb(150, 150, 156)
$lblTip.Location = New-Object System.Drawing.Point(22, 490)
$lblTip.AutoSize = $true
$form.Controls.Add($lblTip)

# ---------------- 工具函数 ----------------
function Log($msg) {
    $stamp = (Get-Date).ToString("HH:mm:ss")
    $txtLog.AppendText("[$stamp] $msg`r`n")
    $txtLog.SelectionStart = $txtLog.TextLength
    $txtLog.ScrollToCaret()
    [System.Windows.Forms.Application]::DoEvents()
}

function Set-Status($text, $color) {
    $lblStatus.Text = $text
    $lblStatus.ForeColor = $color
    [System.Windows.Forms.Application]::DoEvents()
}

function Pause($ms) {
    $t = New-Object System.Windows.Forms.Timer
    $t.Interval = $ms
    $script:tick = $false
    $t.Add_Tick({ $script:tick = $true; $t.Stop() })
    $t.Start()
    while (-not $script:tick) { [System.Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 15 }
    $t.Dispose()
}

function LeftClick($x, $y) {
    [Native]::SetCursorPos([int]$x, [int]$y) | Out-Null
    Start-Sleep -Milliseconds 120
    [Native]::mouse_event(0x0002, 0, 0, 0, 0)
    Start-Sleep -Milliseconds 60
    [Native]::mouse_event(0x0004, 0, 0, 0, 0)
}

function ShiftClick($x, $y) {
    [Native]::SetCursorPos([int]$x, [int]$y) | Out-Null
    Start-Sleep -Milliseconds 150
    [Native]::keybd_event(0x10, 0, 0, 0)
    Start-Sleep -Milliseconds 80
    [Native]::mouse_event(0x0002, 0, 0, 0, 0)
    Start-Sleep -Milliseconds 80
    [Native]::mouse_event(0x0004, 0, 0, 0, 0)
    Start-Sleep -Milliseconds 80
    [Native]::keybd_event(0x10, 0, 2, 0)
}

function Get-ChevronRect {
    # 先用 Win+B 把焦点放到任务栏的「显示隐藏的图标」，再取焦点元素的坐标（最稳）
    [Native]::keybd_event(0x5B, 0, 0, 0)
    Start-Sleep -Milliseconds 60
    [Native]::keybd_event(0x42, 0, 0, 0)
    Start-Sleep -Milliseconds 60
    [Native]::keybd_event(0x42, 0, 2, 0)
    Start-Sleep -Milliseconds 60
    [Native]::keybd_event(0x5B, 0, 2, 0)
    Start-Sleep -Milliseconds 700

    $focused = [System.Windows.Automation.AutomationElement]::FocusedElement
    if ($focused -ne $null) {
        $r = $focused.Current.BoundingRectangle
        if ($r.Width -gt 0 -and $r.Height -gt 0) { return $r }
    }

    $root = [System.Windows.Automation.AutomationElement]::RootElement
    $all = $root.FindAll([System.Windows.Automation.TreeScope]::Descendants, [System.Windows.Automation.Condition]::TrueCondition)
    foreach ($e in $all) {
        if ($e.Current.ControlType.ProgrammaticName -match 'Button' -and $e.Current.Name -match '隐藏的图标') {
            return $e.Current.BoundingRectangle
        }
    }
    return $null
}

function Find-MenuItem($pattern) {
    $root = [System.Windows.Automation.AutomationElement]::RootElement
    $all = $root.FindAll([System.Windows.Automation.TreeScope]::Descendants, [System.Windows.Automation.Condition]::TrueCondition)
    foreach ($e in $all) {
        if ($e.Current.ControlType.ProgrammaticName -match 'MenuItem' -and $e.Current.Name -match $pattern) {
            return $e
        }
    }
    return $null
}

function Test-Device {
    try {
        $d = Get-CimInstance Win32_PnPEntity -ErrorAction Stop | Where-Object { $_.Name -match 'Apple Mobile Device|iPhone' }
        if ($d) { return $true }
    } catch { }
    return $false
}

function Ensure-AltServer {
    $p = Get-Process -Name "AltServer" -ErrorAction SilentlyContinue
    if ($p) { Log "AltServer 已在运行（PID $($p[0].Id)）"; return $true }
    if (!(Test-Path -LiteralPath $script:ALTSERVER)) {
        Log "找不到 AltServer：$($script:ALTSERVER)"
        return $false
    }
    Log "启动 AltServer…"
    Start-Process -FilePath $script:ALTSERVER
    Pause 4000
    return [bool](Get-Process -Name "AltServer" -ErrorAction SilentlyContinue)
}

function Open-SideloadMenu {
    $rect = Get-ChevronRect
    if ($rect -eq $null) { Log "找不到任务栏的「显示隐藏的图标」按钮"; return $false }
    $cx = $rect.X + ($rect.Width / 2)
    $cy = $rect.Y + ($rect.Height / 2)
    Log "打开托盘溢出区…"
    [Native]::keybd_event(0x0D, 0, 0, 0)
    Start-Sleep -Milliseconds 80
    [Native]::keybd_event(0x0D, 0, 2, 0)
    Pause 1000
    # AltServer 是菱形图标，位于溢出面板第一格（相对任务栏小箭头的固定偏移）
    $ax = $cx - 67
    $ay = $cy - 162
    Log "Shift+左键点击 AltServer 图标 ($([int]$ax), $([int]$ay))…"
    ShiftClick $ax $ay
    Pause 1200
    return $true
}

function Invoke-Sideload {
    $item = Find-MenuItem "Sideload"
    if ($item -eq $null) { Log "没找到「Sideload .ipa…」菜单项"; return $false }
    Log "点击「Sideload .ipa…」"
    try {
        $item.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke()
    } catch {
        $r = $item.Current.BoundingRectangle
        LeftClick ($r.X + $r.Width / 2) ($r.Y + $r.Height / 2)
    }
    Pause 1500
    return $true
}

# ---------------- 事件 ----------------
$btnBrowse.Add_Click({
    $dlg = New-Object System.Windows.Forms.OpenFileDialog
    $dlg.Filter = "IPA 安装包 (*.ipa)|*.ipa|所有文件 (*.*)|*.*"
    if (Test-Path -LiteralPath $txtIpa.Text) { $dlg.InitialDirectory = (Split-Path -LiteralPath $txtIpa.Text) }
    if ($dlg.ShowDialog($form) -eq "OK") { $txtIpa.Text = $dlg.FileName }
})

$btnMenu.Add_Click({
    Log "--- 只打开 AltServer 的签名菜单 ---"
    if (Ensure-AltServer) { [void](Open-SideloadMenu) }
})

$btnStart.Add_Click({
    $ipa = $txtIpa.Text.Trim()
    Log "--- 开始 ---"
    if (!(Test-Path -LiteralPath $ipa)) {
        Log "错误：找不到 IPA 文件：$ipa"
        Set-Status "IPA 路径不对" ([System.Drawing.Color]::FromArgb(240, 120, 120))
        return
    }
    Log "IPA：$ipa"

    if (!(Test-Device)) {
        Log "警告：电脑现在没检测到 iPhone。请插线、解锁手机、点「信任」，并关掉手机上的 VPN/代理。"
        Set-Status "没检测到手机，仍会继续" ([System.Drawing.Color]::FromArgb(240, 200, 90))
    } else {
        Log "已检测到 iPhone。"
    }

    if (!(Ensure-AltServer)) {
        Set-Status "AltServer 没起来" ([System.Drawing.Color]::FromArgb(240, 120, 120))
        return
    }
    Set-Status "正在打开签名菜单…" ([System.Drawing.Color]::FromArgb(120, 200, 120))

    if (!(Open-SideloadMenu)) {
        Set-Status "打开菜单失败" ([System.Drawing.Color]::FromArgb(240, 120, 120))
        return
    }
    if (!(Invoke-Sideload)) {
        Set-Status "点击菜单失败" ([System.Drawing.Color]::FromArgb(240, 120, 120))
        return
    }

    Log "等待 AltServer 的文件选择窗口…"
    Pause 2500
    $dlg = [Native]::FindWindow("#32770", $null)
    if ($dlg -ne [IntPtr]::Zero) {
        Log "找到文件窗口，正在填入 IPA 路径…"
        [Native]::SetForegroundWindow($dlg) | Out-Null
        Pause 500
        [System.Windows.Forms.SendKeys]::SendWait("^a")
        Pause 200
        [System.Windows.Forms.SendKeys]::SendWait($ipa)
        Pause 400
        [System.Windows.Forms.SendKeys]::SendWait("{ENTER}")
        Pause 1500
    } else {
        Log "没找到文件窗口，可能需要你手动选一次文件。"
    }

    Set-Status "请在 AltServer 窗口里输入 Apple ID 密码" ([System.Drawing.Color]::FromArgb(120, 200, 120))
    Log "接下来："
    Log "  1) AltServer 会让你输入 Apple ID 和密码（请直接在它的窗口里输入）"
    Log "  2) 手机上会弹出验证码，把它填进电脑的窗口"
    Log "  3) 看到 Installation Succeeded 就是装好了"
    Log "  4) 手机上：设置 → 通用 → VPN与设备管理 → 信任你的 Apple ID"
    Log "  5) 手机上：设置 → 隐私与安全性 → 开发者模式 → 打开 → 重启"
})

$form.Add_Shown({
    Log "iOS AppGroup Signer 已启动。"
    Log "签名由 AltServer 完成，App Group 权限由它自动申请。"
    if (Test-Device) { Log "状态：已检测到 iPhone。" } else { Log "状态：还没检测到 iPhone，插上线再来点「开始签名」。" }
})

[void]$form.ShowDialog()

# iOS AppGroup 签名工具
# Impactor 式单窗口前端。后台仅调用 iPASide Engine CLI。
# 不使用 UIAutomation、鼠标模拟或键盘模拟；密码不保存、不写入日志。

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$script:WORK = Join-Path $env:LOCALAPPDATA 'iOSAppGroupSigner'
$script:PYTHON = Join-Path $env:LOCALAPPDATA 'Programs\iPASide\engine\python\python.exe'
$script:SETTINGS = Join-Path $script:WORK 'settings.cfg'
$script:LOGFILE = Join-Path $script:WORK 'signer.log'
$script:MIN_ENGINE_VERSION = [version]'1.2.21'
$script:SETUP_VERSION = '1.2.21'
$script:SETUP_SHA256 = '141DAC134BFB62A60B1A76902617165026B58C68D7B081DF5EC1F468E09833C0'
$script:QUEUE = New-Object 'System.Collections.Concurrent.ConcurrentQueue[string]'
$script:PROC = $null
$script:MODE = 'idle'
$script:PENDING_SIGN = $false
$script:BUSY = $false
$script:AUTH_PASSWORD = ''
$script:RAW_OUTPUT = ''
New-Item -ItemType Directory -Path $script:WORK -Force | Out-Null

$savedEmail = ''
$savedIpa = ''
$savedUdid = ''
if (Test-Path -LiteralPath $script:SETTINGS) {
    foreach ($line in (Get-Content -LiteralPath $script:SETTINGS -ErrorAction SilentlyContinue)) {
        if ($line -match '^email=(.*)$') { $savedEmail = $Matches[1] }
        if ($line -match '^ipa=(.*)$') { $savedIpa = $Matches[1] }
        if ($line -match '^udid=(.*)$') { $savedUdid = $Matches[1] }
    }
}

# ---------------- 界面 ----------------
$form = New-Object System.Windows.Forms.Form
$form.Text = 'iOS AppGroup 签名工具'
$form.Size = New-Object System.Drawing.Size(790, 825)
$form.StartPosition = 'CenterScreen'
$form.FormBorderStyle = 'FixedSingle'
$form.MaximizeBox = $false
$form.BackColor = [System.Drawing.Color]::FromArgb(34, 35, 40)
$form.ForeColor = [System.Drawing.Color]::White
$form.Font = New-Object System.Drawing.Font('Microsoft YaHei UI', 9)

$title = New-Object System.Windows.Forms.Label
$title.Text = 'iOS AppGroup 签名工具'
$title.Font = New-Object System.Drawing.Font('Microsoft YaHei UI', 18, [System.Drawing.FontStyle]::Bold)
$title.Location = New-Object System.Drawing.Point(22, 16)
$title.AutoSize = $true
$form.Controls.Add($title)

$sub = New-Object System.Windows.Forms.Label
$sub.Text = '纯脚本后端 · 任意 IPA · 自动保留 App Group · 无虚拟点击'
$sub.ForeColor = [System.Drawing.Color]::FromArgb(174, 178, 190)
$sub.Location = New-Object System.Drawing.Point(25, 58)
$sub.AutoSize = $true
$form.Controls.Add($sub)

$lblEmail = New-Object System.Windows.Forms.Label
$lblEmail.Text = 'Apple ID 邮箱'
$lblEmail.Location = New-Object System.Drawing.Point(24, 102)
$lblEmail.AutoSize = $true
$form.Controls.Add($lblEmail)

$txtEmail = New-Object System.Windows.Forms.TextBox
$txtEmail.Location = New-Object System.Drawing.Point(25, 126)
$txtEmail.Size = New-Object System.Drawing.Size(560, 28)
$txtEmail.Text = $savedEmail
$form.Controls.Add($txtEmail)

$chkRemember = New-Object System.Windows.Forms.CheckBox
$chkRemember.Text = '记住邮箱和 IPA'
$chkRemember.Checked = $true
$chkRemember.Location = New-Object System.Drawing.Point(605, 128)
$chkRemember.AutoSize = $true
$form.Controls.Add($chkRemember)

$lblPassword = New-Object System.Windows.Forms.Label
$lblPassword.Text = '密码（已登录过可留空；绝不保存）'
$lblPassword.Location = New-Object System.Drawing.Point(24, 168)
$lblPassword.AutoSize = $true
$form.Controls.Add($lblPassword)

$txtPassword = New-Object System.Windows.Forms.TextBox
$txtPassword.Location = New-Object System.Drawing.Point(25, 192)
$txtPassword.Size = New-Object System.Drawing.Size(560, 28)
$txtPassword.UseSystemPasswordChar = $true
$form.Controls.Add($txtPassword)

$btnLogout = New-Object System.Windows.Forms.Button
$btnLogout.Text = '退出已保存账号'
$btnLogout.Location = New-Object System.Drawing.Point(605, 189)
$btnLogout.Size = New-Object System.Drawing.Size(150, 33)
$btnLogout.FlatStyle = 'Flat'
$btnLogout.BackColor = [System.Drawing.Color]::FromArgb(62, 64, 72)
$btnLogout.ForeColor = [System.Drawing.Color]::White
$form.Controls.Add($btnLogout)

$lblIpa = New-Object System.Windows.Forms.Label
$lblIpa.Text = '要签名的 IPA'
$lblIpa.Location = New-Object System.Drawing.Point(24, 240)
$lblIpa.AutoSize = $true
$form.Controls.Add($lblIpa)

$txtIpa = New-Object System.Windows.Forms.TextBox
$txtIpa.Location = New-Object System.Drawing.Point(25, 264)
$txtIpa.Size = New-Object System.Drawing.Size(610, 28)
$txtIpa.Text = $savedIpa
$form.Controls.Add($txtIpa)

$btnBrowse = New-Object System.Windows.Forms.Button
$btnBrowse.Text = '导入 IPA'
$btnBrowse.Location = New-Object System.Drawing.Point(650, 261)
$btnBrowse.Size = New-Object System.Drawing.Size(105, 33)
$btnBrowse.FlatStyle = 'Flat'
$btnBrowse.BackColor = [System.Drawing.Color]::FromArgb(62, 64, 72)
$btnBrowse.ForeColor = [System.Drawing.Color]::White
$form.Controls.Add($btnBrowse)

$lblUdid = New-Object System.Windows.Forms.Label
$lblUdid.Text = '设备 UDID（已自动检测，可修改）'
$lblUdid.Location = New-Object System.Drawing.Point(24, 314)
$lblUdid.AutoSize = $true
$form.Controls.Add($lblUdid)

$txtUdid = New-Object System.Windows.Forms.TextBox
$txtUdid.Location = New-Object System.Drawing.Point(25, 338)
$txtUdid.Size = New-Object System.Drawing.Size(610, 28)
$txtUdid.Text = $savedUdid
$form.Controls.Add($txtUdid)

$btnDetect = New-Object System.Windows.Forms.Button
$btnDetect.Text = '重新检测'
$btnDetect.Location = New-Object System.Drawing.Point(650, 335)
$btnDetect.Size = New-Object System.Drawing.Size(105, 33)
$btnDetect.FlatStyle = 'Flat'
$btnDetect.BackColor = [System.Drawing.Color]::FromArgb(62, 64, 72)
$btnDetect.ForeColor = [System.Drawing.Color]::White
$form.Controls.Add($btnDetect)

$chkExtensions = New-Object System.Windows.Forms.CheckBox
$chkExtensions.Text = '保留扩展，并为扩展分别申请 App ID（免费账号每周约 10 个配额）'
$chkExtensions.Checked = $true
$chkExtensions.Location = New-Object System.Drawing.Point(25, 382)
$chkExtensions.AutoSize = $true
$form.Controls.Add($chkExtensions)

$btnStart = New-Object System.Windows.Forms.Button
$btnStart.Text = 'Start — 签名并安装'
$btnStart.Location = New-Object System.Drawing.Point(25, 416)
$btnStart.Size = New-Object System.Drawing.Size(730, 58)
$btnStart.FlatStyle = 'Flat'
$btnStart.BackColor = [System.Drawing.Color]::FromArgb(0, 122, 204)
$btnStart.ForeColor = [System.Drawing.Color]::White
$btnStart.Font = New-Object System.Drawing.Font('Microsoft YaHei UI', 13, [System.Drawing.FontStyle]::Bold)
$form.Controls.Add($btnStart)

$lbl2fa = New-Object System.Windows.Forms.Label
$lbl2fa.Text = '双重认证验证码（苹果要求时在这里输入）'
$lbl2fa.Location = New-Object System.Drawing.Point(24, 494)
$lbl2fa.AutoSize = $true
$form.Controls.Add($lbl2fa)

$txt2fa = New-Object System.Windows.Forms.TextBox
$txt2fa.Location = New-Object System.Drawing.Point(25, 518)
$txt2fa.Size = New-Object System.Drawing.Size(250, 28)
$txt2fa.MaxLength = 6
$txt2fa.Enabled = $false
$form.Controls.Add($txt2fa)

$btn2fa = New-Object System.Windows.Forms.Button
$btn2fa.Text = '提交验证码'
$btn2fa.Location = New-Object System.Drawing.Point(290, 515)
$btn2fa.Size = New-Object System.Drawing.Size(145, 34)
$btn2fa.FlatStyle = 'Flat'
$btn2fa.BackColor = [System.Drawing.Color]::FromArgb(62, 64, 72)
$btn2fa.ForeColor = [System.Drawing.Color]::White
$btn2fa.Enabled = $false
$form.Controls.Add($btn2fa)

$lblStatus = New-Object System.Windows.Forms.Label
$lblStatus.Text = '就绪'
$lblStatus.ForeColor = [System.Drawing.Color]::FromArgb(130, 200, 145)
$lblStatus.Location = New-Object System.Drawing.Point(465, 523)
$lblStatus.AutoSize = $true
$form.Controls.Add($lblStatus)

$txtLog = New-Object System.Windows.Forms.TextBox
$txtLog.Location = New-Object System.Drawing.Point(25, 570)
$txtLog.Size = New-Object System.Drawing.Size(730, 165)
$txtLog.Multiline = $true
$txtLog.ScrollBars = 'Vertical'
$txtLog.ReadOnly = $true
$txtLog.BackColor = [System.Drawing.Color]::FromArgb(22, 23, 27)
$txtLog.ForeColor = [System.Drawing.Color]::FromArgb(195, 215, 200)
$txtLog.Font = New-Object System.Drawing.Font('Consolas', 8.5)
$form.Controls.Add($txtLog)

$lblTip = New-Object System.Windows.Forms.Label
$lblTip.Text = '手机需插线、解锁并信任电脑。后端：iPASide Engine 1.2.21+（MIT 开源）。'
$lblTip.ForeColor = [System.Drawing.Color]::FromArgb(150, 154, 166)
$lblTip.Location = New-Object System.Drawing.Point(25, 753)
$lblTip.AutoSize = $true
$form.Controls.Add($lblTip)

# ---------------- 日志与状态 ----------------
function Log($msg) {
    $stamp = (Get-Date).ToString('HH:mm:ss')
    $txtLog.AppendText("[$stamp] $msg`r`n")
    $txtLog.SelectionStart = $txtLog.TextLength
    $txtLog.ScrollToCaret()
    try { Add-Content -LiteralPath $script:LOGFILE -Value "[$stamp] $msg" -Encoding UTF8 } catch { }
}

function Set-Status($text, $kind) {
    $lblStatus.Text = $text
    if ($kind -eq 'error') { $lblStatus.ForeColor = [System.Drawing.Color]::FromArgb(245, 120, 120) }
    elseif ($kind -eq 'wait') { $lblStatus.ForeColor = [System.Drawing.Color]::FromArgb(240, 200, 90) }
    else { $lblStatus.ForeColor = [System.Drawing.Color]::FromArgb(130, 200, 145) }
}

function Set-Busy($busy) {
    $script:BUSY = $busy
    $btnStart.Enabled = -not $busy
    $btnLogout.Enabled = -not $busy
    $btnBrowse.Enabled = -not $busy
    $btnDetect.Enabled = -not $busy
    if ($busy) {
        $txt2fa.Enabled = $false
        $btn2fa.Enabled = $false
    }
}

function Save-Settings {
    $email = ''
    $ipa = ''
    if ($chkRemember.Checked) { $email = $txtEmail.Text.Trim(); $ipa = $txtIpa.Text.Trim() }
    $content = @("email=$email", "ipa=$ipa", ('udid=' + $txtUdid.Text.Trim()))
    [IO.File]::WriteAllLines($script:SETTINGS, $content, (New-Object System.Text.UTF8Encoding($true)))
}

function Quote-Arg($value) { return '"' + ([string]$value).Replace('"', '\"') + '"' }

function Get-EngineVersion {
    if (!(Test-Path -LiteralPath $script:PYTHON)) { return $null }
    try {
        $json = (& $script:PYTHON -m ipaside_engine version --json 2>$null | Out-String)
        $result = $json | ConvertFrom-Json
        return [version]$result.version
    } catch { return $null }
}

function Detect-Udid {
    if (Get-EngineVersion) {
        try {
            $json = (& $script:PYTHON -m ipaside_engine devices --json 2>$null | Out-String)
            $devices = @($json | ConvertFrom-Json)
            foreach ($d in $devices) {
                if ($d.udid) { return ([string]$d.udid).ToUpper() }
                if ($d.identifier) { return ([string]$d.identifier).ToUpper() }
            }
        } catch { }
    }
    try {
        $devices = Get-CimInstance Win32_PnPEntity -ErrorAction Stop | Where-Object { $_.Name -match 'Apple Mobile Device|iPhone|iPad' }
        foreach ($d in $devices) {
            $hay = [string]$d.DeviceID + ' ' + [string]$d.Name
            if ($hay -match '(?i)([0-9a-f]{8}-[0-9a-f]{16}|[0-9a-f]{40})') { return $Matches[1].ToUpper() }
        }
    } catch { }
    return ''
}

# ---------------- 下载、校验并静默安装签名后端 ----------------
function Ensure-Backend {
    $version = Get-EngineVersion
    if ($version -and $version -ge $script:MIN_ENGINE_VERSION) { return $true }
    Set-Status '准备签名后端' 'wait'
    Log '首次运行或后端过旧：正在下载 iPASide Engine…'
    $setup = Join-Path $script:WORK ('iPASide-Setup-' + $script:SETUP_VERSION + '-x64.exe')
    $urls = @(
        ('https://gh-proxy.com/https://github.com/pwnapplehat/iPASide/releases/download/v' + $script:SETUP_VERSION + '/iPASide-Setup-' + $script:SETUP_VERSION + '-x64.exe'),
        ('https://github.com/pwnapplehat/iPASide/releases/download/v' + $script:SETUP_VERSION + '/iPASide-Setup-' + $script:SETUP_VERSION + '-x64.exe')
    )
    $ok = $false
    foreach ($url in $urls) {
        try {
            Invoke-WebRequest -Uri $url -OutFile $setup -UseBasicParsing
            if ((Get-Item -LiteralPath $setup).Length -gt 1000000) { $ok = $true; break }
        } catch { Log '一个下载源不可用，正在尝试备用源…' }
    }
    if (-not $ok) { Log '后端下载失败，请检查网络。'; return $false }
    $hash = (Get-FileHash -LiteralPath $setup -Algorithm SHA256).Hash
    if ($hash -ne $script:SETUP_SHA256) {
        Move-Item -LiteralPath $setup -Destination ($setup + '.rejected') -Force
        Log ('后端 SHA-256 校验不一致，已拒绝运行。实际值：' + $hash)
        return $false
    }
    Log '安装包已通过官方 SHA-256 校验，正在静默安装…'
    $before = @(Get-Process -Name iPASide -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Id)
    try {
        $p = Start-Process -FilePath $setup -ArgumentList '/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART','/CURRENTUSER','/SP-' -Wait -PassThru
        if ($p.ExitCode -ne 0) { Log ('安装器退出码：' + $p.ExitCode); return $false }
    } catch { Log ('安装失败：' + $_.Exception.Message); return $false }
    Get-Process -Name iPASide -ErrorAction SilentlyContinue | Where-Object { $before -notcontains $_.Id } | Stop-Process -Force -ErrorAction SilentlyContinue
    $version = Get-EngineVersion
    if ($version -and $version -ge $script:MIN_ENGINE_VERSION) { Log ('后端就绪：iPASide Engine ' + $version); return $true }
    Log '安装后仍无法调用命令行引擎。'
    return $false
}

# ---------------- 纯命令行进程控制（日志文件轮询，无异步回调） ----------------
function Start-Backend($arguments, $mode) {
    $script:OUT_FILE = Join-Path $script:WORK ('backend-' + (Get-Date).ToString('yyyyMMdd-HHmmss-fff') + '.log')
    $script:OUT_POS = [int64]0
    $script:OUT_BUFFER = ''
    $script:RAW_OUTPUT = ''
    $script:EXIT_SENT = $false
    $script:MODE = $mode

    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $env:ComSpec
    $cmdLine = (Quote-Arg $script:PYTHON) + ' -m ipaside_engine ' + $arguments + ' > ' + (Quote-Arg $script:OUT_FILE) + ' 2>&1'
    $psi.Arguments = '/d /s /c "' + $cmdLine + '"'
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    $psi.RedirectStandardInput = $false
    $psi.RedirectStandardOutput = $false
    $psi.RedirectStandardError = $false
    if ($mode -eq 'login' -or $mode -eq '2fa') {
        # 密码只进入子进程环境，不出现在命令行、设置文件或日志中。
        $psi.EnvironmentVariables['IPASIDE_APPLE_PASSWORD'] = $script:AUTH_PASSWORD
    }

    $script:PROC = New-Object System.Diagnostics.Process
    $script:PROC.StartInfo = $psi
    [void]$script:PROC.Start()
    Log ('后端进程已启动，PID=' + $script:PROC.Id)
}

function Read-BackendOutput([bool]$flush = $false) {
    if (!$script:OUT_FILE -or !(Test-Path -LiteralPath $script:OUT_FILE)) { return }
    try {
        $fs = New-Object System.IO.FileStream($script:OUT_FILE, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite)
        $fs.Position = $script:OUT_POS
        $sr = New-Object System.IO.StreamReader($fs, [Text.Encoding]::UTF8)
        $text = $sr.ReadToEnd()
        $script:OUT_POS = $fs.Position
        $sr.Close()
        if ($text) {
            $script:RAW_OUTPUT += $text
            $script:OUT_BUFFER += $text
        }
        while ($script:OUT_BUFFER.Contains("`n")) {
            $idx = $script:OUT_BUFFER.IndexOf("`n")
            $one = $script:OUT_BUFFER.Substring(0, $idx).TrimEnd("`r")
            $script:OUT_BUFFER = $script:OUT_BUFFER.Substring($idx + 1)
            if ($one) { $script:QUEUE.Enqueue($one) }
        }
        if ($flush -and $script:OUT_BUFFER) {
            $script:QUEUE.Enqueue($script:OUT_BUFFER)
            $script:OUT_BUFFER = ''
        }
    } catch { Log ('读取后端日志失败：' + $_.Exception.Message) }
}

function Get-LoginResult {
    $raw = $script:RAW_OUTPUT.Trim()
    $start = $raw.IndexOf('{')
    $end = $raw.LastIndexOf('}')
    if ($start -ge 0 -and $end -gt $start) {
        try { return ($raw.Substring($start, $end - $start + 1) | ConvertFrom-Json) } catch { }
    }
    return $null
}

function Start-Login($pendingSign) {
    $script:PENDING_SIGN = $pendingSign
    $script:AUTH_PASSWORD = $txtPassword.Text
    Set-Busy $true
    Set-Status '正在登录 Apple ID' 'wait'
    Log '正在通过 iPASide 登录；新版会自动轮换身份服务器…'
    Start-Backend ('login --email ' + (Quote-Arg $txtEmail.Text.Trim()) + ' --json') 'login'
    $txtPassword.Text = ''
}

function Start-Sign {
    Set-Busy $true
    Set-Status '正在签名并安装' 'wait'
    Log '正在读取 IPA 中的 App Group，申请证书、组和描述文件…'
    $args = 'sideload ' + (Quote-Arg $txtIpa.Text.Trim()) + ' --udid ' + (Quote-Arg $txtUdid.Text.Trim()) + ' --json'
    if ($chkExtensions.Checked) { $args += ' --no-remove-extensions --own-extension-app-ids' }
    Start-Backend $args 'sign'
}

function Complete-Login {
    $script:AUTH_PASSWORD = ''
    Log 'Apple ID 登录成功，会话已保存到 iPASide 的本机账号库。'
    if ($script:PENDING_SIGN) { $script:PENDING_SIGN = $false; Start-Sign; return }
    $script:MODE = 'idle'
    Set-Status '登录成功' 'ok'
    Set-Busy $false
}

function Finish-Operation($mode, $code) {
    if ($mode -eq 'login' -or $mode -eq '2fa') {
        $result = Get-LoginResult
        if ($code -eq 0 -and $result -and $result.status -eq '2fa_required') {
            $script:MODE = 'await2fa'
            Set-Busy $false
            $txt2fa.Enabled = $true
            $btn2fa.Enabled = $true
            $txt2fa.Focus()
            Set-Status '需要双重认证' 'wait'
            Log '苹果已要求双重认证。请在本窗口输入 6 位验证码，然后继续。'
            return
        }
        if ($code -eq 0 -and $result -and $result.status -ne 'error') { Complete-Login; return }
        $script:AUTH_PASSWORD = ''
        $script:PENDING_SIGN = $false
        Set-Status '登录失败' 'error'
        if ($result -and $result.error) { Log ('登录失败：' + $result.error) }
        else { Log '登录未成功，请查看上方后端返回的信息。' }
    } elseif ($mode -eq 'sign') {
        if ($code -eq 0) { Set-Status '签名安装完成' 'ok'; Log '完成！手机上请信任开发者并打开开发者模式。' }
        else { Set-Status '签名或安装失败' 'error'; Log '签名流程未成功，请查看上方后端返回的信息。' }
    } elseif ($mode -eq 'logout') {
        if ($code -eq 0) { Set-Status '账号已退出' 'ok'; Log '已删除本机保存的所选账号会话。' }
        else { Set-Status '退出账号失败' 'error' }
    }
    $script:MODE = 'idle'
    Set-Busy $false
}

$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 180
$timer.Add_Tick({
  try {
    if ($script:PROC -ne $null) {
        Read-BackendOutput $false
        if ($script:PROC.HasExited -and -not $script:EXIT_SENT) {
            Read-BackendOutput $true
            $script:EXIT_SENT = $true
            $script:QUEUE.Enqueue('__EXIT__:' + $script:MODE + ':' + $script:PROC.ExitCode)
        }
    }
    $line = ''
    while ($script:QUEUE.TryDequeue([ref]$line)) {
        if ($line.StartsWith('__EXIT__:')) {
            $parts = $line.Split(':')
            Finish-Operation $parts[1] ([int]$parts[2])
            continue
        }
        Log $line
        if ($line -match '"status"\s*:\s*"installed"|Installation complete|Install complete') { Set-Status '安装完成' 'ok' }
        if ($line -match 'not signed in|Not signed in|No account') { Set-Status '请先填写密码登录' 'error' }
    }
  } catch { Log ('界面事件异常：' + $_.Exception.Message) }
})
$timer.Start()

function Submit-TwoFactor {
    if ($script:MODE -ne 'await2fa' -or !$script:AUTH_PASSWORD) { Set-Status '当前无需提交验证码' 'error'; return }
    $code = $txt2fa.Text.Trim()
    if ($code -notmatch '^\d{6}$') { Set-Status '验证码应为6位数字' 'error'; return }
    Set-Busy $true
    Set-Status '正在验证验证码' 'wait'
    Log '正在把验证码交给后端完成登录…'
    Start-Backend ('login --email ' + (Quote-Arg $txtEmail.Text.Trim()) + ' --code ' + (Quote-Arg $code) + ' --json') '2fa'
    $txt2fa.Text = ''
}

# ---------------- 界面事件 ----------------
$btnBrowse.Add_Click({
    $dlg = New-Object System.Windows.Forms.OpenFileDialog
    $dlg.Filter = 'IPA 安装包 (*.ipa)|*.ipa|所有文件 (*.*)|*.*'
    if (Test-Path -LiteralPath $txtIpa.Text) { $dlg.InitialDirectory = Split-Path -LiteralPath $txtIpa.Text }
    if ($dlg.ShowDialog($form) -eq 'OK') { $txtIpa.Text = $dlg.FileName }
})

$btnDetect.Add_Click({
    if ($script:BUSY) { return }
    if (!(Ensure-Backend)) { Set-Status '后端准备失败' 'error'; return }
    $u = Detect-Udid
    if ($u) { $txtUdid.Text = $u; Set-Status '已检测到设备' 'ok' } else { Set-Status '未检测到设备' 'error' }
})

$btn2fa.Add_Click({ Submit-TwoFactor })
$txt2fa.Add_KeyDown({ if ($_.KeyCode -eq 'Enter') { Submit-TwoFactor } })

$btnLogout.Add_Click({
    if ($script:BUSY) { return }
    if (!(Ensure-Backend)) { return }
    Set-Busy $true
    Set-Status '正在退出账号' 'wait'
    $args = 'login --logout --json'
    if ($txtEmail.Text.Trim() -match '^[^@]+@[^@]+\.[^@]+$') { $args += ' --email ' + (Quote-Arg $txtEmail.Text.Trim()) }
    Start-Backend $args 'logout'
})

$btnStart.Add_Click({
    if ($script:BUSY) { return }
    if ($txtEmail.Text.Trim() -notmatch '^[^@]+@[^@]+\.[^@]+$') { Set-Status '邮箱格式不对' 'error'; return }
    if (!(Test-Path -LiteralPath $txtIpa.Text.Trim())) { Set-Status 'IPA 路径不存在' 'error'; return }
    if ($txtUdid.Text.Trim() -notmatch '(?i)^([0-9a-f]{8}-[0-9a-f]{16}|[0-9a-f]{40})$') { Set-Status 'UDID 格式不对' 'error'; return }
    Save-Settings
    if (!(Ensure-Backend)) { Set-Status '后端准备失败' 'error'; return }
    if ($txtPassword.Text) { Start-Login $true } else {
        $script:PENDING_SIGN = $false
        Log '密码为空：直接使用 iPASide 已保存的账号会话。'
        Start-Sign
    }
})

$form.Add_Shown({
    Log '纯脚本版已启动：不操作 AltServer，不模拟鼠标键盘。'
    if (Ensure-Backend) {
        Log ('后端版本：iPASide Engine ' + (Get-EngineVersion))
        $u = Detect-Udid
        if ($u) { $txtUdid.Text = $u; Log '已自动读取当前连接设备的 UDID。' }
        else { Log '当前未重新识别设备，保留已保存的 UDID。' }
    }
})

$form.Add_FormClosing({
    $timer.Stop()
    $script:AUTH_PASSWORD = ''
    $txtPassword.Text = ''
})
[void]$form.ShowDialog()

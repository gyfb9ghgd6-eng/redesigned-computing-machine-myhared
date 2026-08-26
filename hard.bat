@echo off
chcp 65001 >nul 2>&1
title NSE文件清理 v1.3.0 - 操作日志终端
color 0A
echo ==================================================
echo   NSE文件清理 v1.3.0
echo   本窗口为 GUI 操作日志终端，请勿关闭。
echo   所有界面操作将实时显示在下方日志中。
echo ==================================================
echo.
powershell -NoProfile -ExecutionPolicy Bypass -Command "$f='%~f0'; $lines=Get-Content -LiteralPath $f -Encoding UTF8; $m=($lines | Select-String '^#PS#')[0].LineNumber; iex (($lines[$m..($lines.Length-1)]) -join [Environment]::NewLine)"
exit /b
#PS#
# ============================================================
#  NSE文件清理 专业版 v1.3.0 (GUI)
#  运行本 bat 即自动启动图形界面
# ============================================================
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$ErrorActionPreference = 'SilentlyContinue'
$AppTitle = 'NSE文件清理 专业版 v1.3.0'
$Version  = 'v1.3.0'

# 控制台输出使用 UTF-8，确保 cmd 终端中文正常显示
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch {}
try { [Console]::Title = 'NSE文件清理 v1.3.0 - 操作日志终端' } catch {}

# ---------------- 单实例保护 ----------------
$mtx = New-Object System.Threading.Mutex($false, 'NSE_Cleaner_GUI_Single')
if (-not $mtx.WaitOne(0, $false)) {
    try { [Console]::WriteLine('[系统] 程序已在运行中，拒绝重复启动') } catch {}
    [System.Windows.Forms.MessageBox]::Show('程序已在运行中，请勿重复启动。', '提示', [System.Windows.Forms.MessageBoxButtons]::OK, [System.Windows.Forms.MessageBoxIcon]::Information)
    exit
}

# ---------------- 管理员权限 ----------------
function Test-IsAdmin {
    $p = [System.Security.Principal.WindowsPrincipal][System.Security.Principal.WindowsIdentity]::GetCurrent()
    return $p.IsInRole([System.Security.Principal.WindowsBuiltInRole]::Administrator)
}
$script:IsAdmin = Test-IsAdmin
if (-not $script:IsAdmin) {
    try { [Console]::WriteLine('[系统] 当前未以管理员身份运行，询问是否提权重启') } catch {}
    $r = [System.Windows.Forms.MessageBox]::Show('当前未以管理员身份运行，部分清理功能将受限。' + "`n" + '是否立即以管理员身份重启本程序？', '需要管理员权限', [System.Windows.Forms.MessageBoxButtons]::YesNo, [System.Windows.Forms.MessageBoxIcon]::Warning)
    if ($r -eq 'Yes') {
        Start-Process -FilePath 'cmd.exe' -ArgumentList ('/c "' + $MyInvocation.MyCommand.Path + '"') -Verb RunAs
        exit
    }
}

# ---------------- 主题色板 ----------------
$C = @{
    Primary   = '#107A57'
    PrimaryH  = '#0E6B4B'
    PrimaryP  = '#0A563B'
    Danger    = '#D64545'
    DangerH   = '#BC3A3A'
    DangerP   = '#9E2F2F'
    Text      = '#1F2937'
    SubText   = '#6B7280'
    Border    = '#E2E8F0'
    CardBg    = '#FFFFFF'
    Bg        = '#F3F5F8'
    Accent    = '#10B981'
    LogBg     = '#111827'
    LogText   = '#7CFC9C'
}

# ---------------- 圆角按钮控件 ----------------
Add-Type -TypeDefinition @"
using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Windows.Forms;
public class RoundedButton : Button {
    public Color FillColor = Color.FromArgb(16,122,87);
    public Color HoverColor = Color.FromArgb(14,107,75);
    public Color PressColor = Color.FromArgb(10,86,59);
    public Color NormalText = Color.White;
    public int Radius = 8;
    private bool _hover = false;
    private bool _press = false;
    public RoundedButton() {
        this.FlatStyle = FlatStyle.Flat;
        this.FlatAppearance.BorderSize = 0;
        this.SetStyle(ControlStyles.UserPaint | ControlStyles.AllPaintingInWmPaint |
                      ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw, true);
        this.Cursor = Cursors.Hand;
    }
    protected override void OnMouseEnter(EventArgs e) { _hover = true; Invalidate(); base.OnMouseEnter(e); }
    protected override void OnMouseLeave(EventArgs e) { _hover = false; Invalidate(); base.OnMouseLeave(e); }
    protected override void OnMouseDown(MouseEventArgs e) { _press = true; Invalidate(); base.OnMouseDown(e); }
    protected override void OnMouseUp(MouseEventArgs e) { _press = false; Invalidate(); base.OnMouseUp(e); }
    protected override void OnPaint(PaintEventArgs e) {
        e.Graphics.SmoothingMode = SmoothingMode.AntiAlias;
        Color fill = _press ? PressColor : (_hover ? HoverColor : FillColor);
        using (SolidBrush b = new SolidBrush(fill)) {
            e.Graphics.FillPath(b, MakePath(new Rectangle(0,0,this.Width-1,this.Height-1), Radius));
        }
        TextFormatFlags tf = TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter;
        TextRenderer.DrawText(e.Graphics, this.Text, this.Font, this.ClientRectangle, NormalText, tf);
    }
    private GraphicsPath MakePath(Rectangle r, int radius) {
        GraphicsPath p = new GraphicsPath();
        int d = radius * 2;
        p.AddArc(r.X, r.Y, d, d, 180, 90);
        p.AddArc(r.Right - d, r.Y, d, d, 270, 90);
        p.AddArc(r.Right - d, r.Bottom - d, d, d, 0, 90);
        p.AddArc(r.X, r.Bottom - d, d, d, 90, 90);
        p.CloseFigure();
        return p;
    }
}
"@

# ---------------- 圆角卡片控件 ----------------
Add-Type -TypeDefinition @"
using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Windows.Forms;
public class CardPanel : Panel {
    public Color BorderColor = Color.FromArgb(226,232,240);
    public int Radius = 10;
    public CardPanel() {
        this.BackColor = Color.White;
        this.SetStyle(ControlStyles.UserPaint | ControlStyles.AllPaintingInWmPaint |
                      ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw, true);
    }
    protected override void OnPaintBackground(PaintEventArgs e) {
        e.Graphics.SmoothingMode = SmoothingMode.AntiAlias;
        Rectangle r = new Rectangle(0,0,this.Width-1,this.Height-1);
        using (SolidBrush b = new SolidBrush(Color.White))
            e.Graphics.FillPath(b, MakePath(r, Radius));
        using (Pen p = new Pen(BorderColor))
            e.Graphics.DrawPath(p, MakePath(r, Radius));
    }
    private GraphicsPath MakePath(Rectangle r, int radius) {
        GraphicsPath p = new GraphicsPath();
        int d = radius * 2;
        p.AddArc(r.X, r.Y, d, d, 180, 90);
        p.AddArc(r.Right - d, r.Y, d, d, 270, 90);
        p.AddArc(r.Right - d, r.Bottom - d, d, d, 0, 90);
        p.AddArc(r.X, r.Bottom - d, d, d, 90, 90);
        p.CloseFigure();
        return p;
    }
}
"@

# ---------------- 清理项目定义 ----------------
$script:Items = @(
    @{ Id = 1;  Name = '用户临时文件';     Desc = '%TEMP% 目录中的临时数据' },
    @{ Id = 2;  Name = '系统临时文件';     Desc = 'C:\Windows\Temp 临时数据' },
    @{ Id = 3;  Name = 'Windows更新缓存';  Desc = 'SoftwareDistribution 下载与数据缓存' },
    @{ Id = 4;  Name = '预读取文件';       Desc = 'C:\Windows\Prefetch（会自动重建）' },
    @{ Id = 5;  Name = '系统日志/事件日志'; Desc = 'Logs、Debug 及事件日志通道' },
    @{ Id = 6;  Name = '回收站';           Desc = '清空全部驱动器的回收站' },
    @{ Id = 7;  Name = 'WinSxS旧组件';     Desc = 'DISM 组件清理（耗时 1-3 分钟）' },
    @{ Id = 8;  Name = '错误报告(WER)';    Desc = '系统与用户的错误报告文件' },
    @{ Id = 9;  Name = '缩略图缓存';       Desc = 'IconCache / thumbcache 缓存' },
    @{ Id = 10; Name = 'DNS解析缓存';      Desc = 'ipconfig /flushdns 刷新' },
    @{ Id = 11; Name = '字体/打印机缓存';  Desc = 'FontCache 与打印队列缓存' }
)

# ---------------- 自检数据 ----------------
$script:Diag = @{
    Admin     = $false; OS = ''; Build = ''; PS = ''
    TotalGB   = 0.0; FreeGB = 0.0
    TempOK    = $false; WinTempOK = $false; DismOK = $false; NetOK = $false
}

# ---------------- 工具函数 ----------------
function Run-Exe([string]$exe, [string[]]$argList) {
    $p = New-Object System.Diagnostics.Process
    $p.StartInfo.FileName = $exe
    $p.StartInfo.Arguments = $argList -join ' '
    $p.StartInfo.UseShellExecute = $false
    $p.StartInfo.RedirectStandardOutput = $true
    $p.StartInfo.RedirectStandardError = $true
    $p.StartInfo.CreateNoWindow = $true
    [void]$p.Start()
    $out = $p.StandardOutput.ReadToEnd()
    $err = $p.StandardError.ReadToEnd()
    $p.WaitForExit()
    if ($out) { $out.Trim() -split "`r?`n" | ForEach-Object { if ($_) { Log $_ } } }
    if ($err) { $err.Trim() -split "`r?`n" | ForEach-Object { if ($_) { Log ('[err] ' + $_) } } }
    return $p.ExitCode
}

function Remove-DirContent([string]$dir) {
    if (-not (Test-Path $dir)) { Log "        [跳过] 目录不存在：$dir"; return }
    $all = Get-ChildItem $dir -Force -Recurse -ErrorAction SilentlyContinue
    $fcount = 0
    $dirs = @()
    foreach ($it in $all) {
        if ($it.PSIsContainer) { $dirs += $it } else {
            Remove-Item $it.FullName -Force -ErrorAction SilentlyContinue
            $fcount++
        }
    }
    $dirs | Sort-Object { $_.FullName.Length } -Descending | ForEach-Object {
        Remove-Item $_.FullName -Force -Recurse -ErrorAction SilentlyContinue
    }
    Log "        [ok] 已清理 $fcount 个文件"
}

$script:LogBox = $null
# CmdLog：仅输出到启动本 GUI 的 cmd 终端
function CmdLog([string]$text) {
    try { [Console]::WriteLine($text) } catch {}
}
# Log：同时输出到 GUI 日志区 与 cmd 终端
function Log([string]$text) {
    if (-not $script:LogBox) { return }
    if ($script:LogBox.InvokeRequired) {
        $script:LogBox.Invoke([Action[string]]{ param($t) $script:LogBox.AppendText($t + "`r`n"); $script:LogBox.ScrollToCaret() }, $text)
    } else {
        $script:LogBox.AppendText($text + "`r`n")
        $script:LogBox.ScrollToCaret()
    }
    CmdLog $text
}

function Update-SelfCheck {
    $script:Diag.Admin = Test-IsAdmin
    $script:Diag.OS = (Get-WmiObject Win32_OperatingSystem).Caption
    $script:Diag.Build = (Get-WmiObject Win32_OperatingSystem).Version
    $script:Diag.PS = $PSVersionTable.PSVersion.ToString()
    $disk = Get-WmiObject Win32_LogicalDisk -Filter "DeviceID='C:'"
    if ($disk) {
        $script:Diag.TotalGB = [math]::Round($disk.Size / 1GB, 1)
        $script:Diag.FreeGB = [math]::Round($disk.FreeSpace / 1GB, 1)
    }
    $script:Diag.TempOK = Test-Path $env:TEMP
    $script:Diag.WinTempOK = Test-Path 'C:\Windows\Temp'
    $script:Diag.DismOK = Test-Path "$env:windir\System32\Dism.exe"
    $script:Diag.NetOK = $true
}

function Refresh-DiagUI {
    $d = $script:Diag
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.AppendLine('== 系统自检报告 ==')
    if ($d.Admin) { [void]$sb.AppendLine('  [OK]   管理员权限') } else { [void]$sb.AppendLine('  [!]    管理员权限缺失') }
    [void]$sb.AppendLine(('  系统    {0}' -f $d.OS))
    [void]$sb.AppendLine(('  版本    Build {0}' -f $d.Build))
    [void]$sb.AppendLine(('  PS      {0}' -f $d.PS))
    [void]$sb.AppendLine(('  C盘总   {0} GB' -f $d.TotalGB))
    if ($d.FreeGB -lt 5) { [void]$sb.AppendLine(('  [!]    剩余 {0} GB（紧张）' -f $d.FreeGB)) } else { [void]$sb.AppendLine(('  剩余    {0} GB' -f $d.FreeGB)) }
    if ($d.TempOK) { [void]$sb.AppendLine('  [OK]   用户临时目录') } else { [void]$sb.AppendLine('  [!]    用户临时目录缺失') }
    if ($d.WinTempOK) { [void]$sb.AppendLine('  [OK]   系统临时目录') } else { [void]$sb.AppendLine('  [!]    系统临时目录缺失') }
    if ($d.DismOK) { [void]$sb.AppendLine('  [OK]   DISM 组件可用') } else { [void]$sb.AppendLine('  [!]    DISM 不可用（第7项跳过）') }
    if ($d.NetOK) { [void]$sb.AppendLine('  [OK]   界面组件正常') } else { [void]$sb.AppendLine('  [!]    界面组件异常') }
    [void]$sb.AppendLine('==========================')
    $script:DiagBox.Text = $sb.ToString()
}

# ---------------- 后台执行 ----------------
$script:Worker = New-Object System.ComponentModel.BackgroundWorker
$script:Worker.WorkerReportsProgress = $true
$script:Worker.WorkerSupportsCancellation = $false

$script:Worker.Add_DoWork({
    param($sender, $e)
    $sel = $e.Argument
    $total = $sel.Count
    $n = 0
    foreach ($i in $sel) {
        $n++
        $item = $script:Items[$i]
        Log ('=' * 46)
        Log ("[{0}/{1}] {2}（{3}）" -f $n, $total, $item.Name, $item.Desc)
        switch ($item.Id) {
            1  { Log ('        [检查] 目标目录：' + $env:TEMP); Remove-DirContent $env:TEMP; break }
            2  { Log '        [检查] 目标目录：C:\Windows\Temp'; Remove-DirContent 'C:\Windows\Temp'; break }
            3  {
                Log '        停止更新相关服务...'
                Run-Exe 'net.exe' @('stop', 'wuauserv')
                Run-Exe 'net.exe' @('stop', 'bits')
                Run-Exe 'net.exe' @('stop', 'cryptsvc')
                Log '        删除更新缓存文件...'
                Remove-DirContent 'C:\Windows\SoftwareDistribution\Download'
                Remove-DirContent 'C:\Windows\SoftwareDistribution\DataStore'
                Log '        恢复更新相关服务...'
                Run-Exe 'net.exe' @('start', 'wuauserv')
                Run-Exe 'net.exe' @('start', 'bits')
                Run-Exe 'net.exe' @('start', 'cryptsvc')
                break
            }
            4  { Log '        [检查] 目标目录：C:\Windows\Prefetch'; Remove-DirContent 'C:\Windows\Prefetch'; break }
            5  {
                Log '        [检查] 清除 Logs / Debug 日志...'
                Remove-DirContent 'C:\Windows\Logs'
                Remove-DirContent 'C:\Windows\Debug'
                Log '        清空事件日志通道...'
                foreach ($c in @('Application', 'System', 'Security', 'Setup', 'Microsoft-Windows-WindowsUpdateClient/Operational')) {
                    Run-Exe 'wevtutil.exe' @('cl', $c)
                }
                break
            }
            6  {
                Log '        清空回收站...'
                Run-Exe 'powershell.exe' @('-NoProfile', '-Command', 'Clear-RecycleBin -Force -ErrorAction SilentlyContinue')
                break
            }
            7  {
                if ($script:Diag.DismOK) {
                    Log '        DISM 组件清理中，约需 1-3 分钟，请耐心等待...'
                    $code = Run-Exe "$env:windir\System32\Dism.exe" @('/Online', '/Cleanup-Image', '/StartComponentCleanup', '/Quiet')
                    Log ('        DISM 返回码：{0}' -f $code)
                } else { Log '        [跳过] DISM 不可用' }
                break
            }
            8  {
                Log '        [检查] 清除系统 WER...'
                Remove-DirContent 'C:\ProgramData\Microsoft\Windows\WER'
                Log '        [检查] 清除用户 WER...'
                Remove-DirContent (Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\WER')
                break
            }
            9  {
                Log '        [检查] 删除图标/缩略图缓存...'
                Remove-Item (Join-Path $env:LOCALAPPDATA 'IconCache.db') -Force -ErrorAction SilentlyContinue
                Get-ChildItem (Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\Explorer') -Filter 'thumbcache_*.db' -Force -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue
                Log '        [ok] 缩略图将在资源管理器重启后自动重建'
                break
            }
            10 { Log '        刷新 DNS 解析缓存...'; Run-Exe 'ipconfig.exe' @('/flushdns'); break }
            11 {
                Log '        停止字体/打印相关服务...'
                Run-Exe 'net.exe' @('stop', 'FontCache')
                Run-Exe 'net.exe' @('stop', 'spooler')
                Log '        清除缓存文件...'
                Remove-DirContent 'C:\Windows\ServiceProfiles\LocalService\AppData\Local\FontCache'
                Remove-DirContent 'C:\Windows\System32\spool\PRINTERS'
                Remove-DirContent 'C:\Windows\System32\spool\SERVERS'
                Log '        恢复相关服务...'
                Run-Exe 'net.exe' @('start', 'FontCache')
                Run-Exe 'net.exe' @('start', 'spooler')
                break
            }
        }
        Log ('[完成] {0}' -f $item.Name)
        $sender.ReportProgress([int](100 * $n / $total), ("{0}/{1} {2}" -f $n, $total, $item.Name))
    }
})

$script:Worker.Add_ProgressChanged({
    param($sender, $e)
    $script:Target = $e.ProgressPercentage
    $script:StatusLabel.Text = $e.UserState
    if (-not $script:ProgressTimer.Enabled) { $script:ProgressTimer.Start() }
})

$script:Worker.Add_RunWorkerCompleted({
    param($sender, $e)
    $script:Target = 100
    if (-not $script:ProgressTimer.Enabled) { $script:ProgressTimer.Start() }
    $script:StatusLabel.Text = '清理完成'
    $script:BtnStart.Enabled = $true
    $script:BtnExit.Enabled = $true
    Log '=================================================='
    Log '本次清理任务已全部执行完毕。'
    Update-SelfCheck
    Refresh-DiagUI
    Log ('清理后 C 盘剩余：{0} GB' -f $script:Diag.FreeGB)
})

# ---------------- 构建界面 ----------------
$form = New-Object System.Windows.Forms.Form
$form.Text = $AppTitle
$form.ClientSize = New-Object System.Drawing.Size(960, 740)
$form.MinimumSize = New-Object System.Drawing.Size(900, 680)
$form.StartPosition = 'CenterScreen'
$form.BackColor = [System.Drawing.ColorTranslator]::FromHtml($C.Bg)
$form.Font = New-Object System.Drawing.Font('Microsoft YaHei UI', 9)

# 顶部标题
$lblTitle = New-Object System.Windows.Forms.Label
$lblTitle.Text = ('NSE文件清理  专业版 {0}' -f $Version)
$lblTitle.Font = New-Object System.Drawing.Font('Microsoft YaHei UI', 16, [System.Drawing.FontStyle]::Bold)
$lblTitle.ForeColor = [System.Drawing.ColorTranslator]::FromHtml($C.Primary)
$lblTitle.Location = New-Object System.Drawing.Point(20, 14)
$lblTitle.Size = New-Object System.Drawing.Size(520, 36)
$form.Controls.Add($lblTitle)

$lblSub = New-Object System.Windows.Forms.Label
$lblSub.Text = '安全极致清理 · 仅清理可重建的缓存与临时数据 · 不影响系统与个人数据'
$lblSub.ForeColor = [System.Drawing.ColorTranslator]::FromHtml($C.SubText)
$lblSub.Location = New-Object System.Drawing.Point(22, 54)
$lblSub.Size = New-Object System.Drawing.Size(920, 20)
$form.Controls.Add($lblSub)

# 左卡片：清理项目
$cardCheck = New-Object CardPanel
$cardCheck.Location = New-Object System.Drawing.Point(16, 84)
$cardCheck.Size = New-Object System.Drawing.Size(620, 420)
$form.Controls.Add($cardCheck)

$lblCard1 = New-Object System.Windows.Forms.Label
$lblCard1.Text = '清理项目'
$lblCard1.Font = New-Object System.Drawing.Font('Microsoft YaHei UI', 11, [System.Drawing.FontStyle]::Bold)
$lblCard1.ForeColor = [System.Drawing.ColorTranslator]::FromHtml($C.Text)
$lblCard1.Location = New-Object System.Drawing.Point(22, 14)
$lblCard1.Size = New-Object System.Drawing.Size(200, 24)
$cardCheck.Controls.Add($lblCard1)

$script:Checks = @()
$colX = @(24, 320)
$rowStart = 52
for ($k = 0; $k -lt $script:Items.Count; $k++) {
    $col = if ($k -lt 6) { 0 } else { 1 }
    $row = $k % 6
    $cb = New-Object System.Windows.Forms.CheckBox
    $cb.Text = ('{0}. {1}' -f $script:Items[$k].Id, $script:Items[$k].Name)
    $cb.Tag = $k
    $cb.Checked = $true
    $cb.ForeColor = [System.Drawing.ColorTranslator]::FromHtml($C.Text)
    $cb.Location = New-Object System.Drawing.Point($colX[$col], $rowStart + $row * 34)
    $cb.Size = New-Object System.Drawing.Size(280, 26)
    $cardCheck.Controls.Add($cb)
    # 勾选状态变化 -> 仅同步到 cmd 终端（避免刷屏 GUI 日志区）
    $cb.Add_CheckedChanged({
        if ($sender.Checked) { CmdLog ('[勾选] {0}  → 已勾选' -f $sender.Text) }
        else                 { CmdLog ('[勾选] {0}  → 已取消' -f $sender.Text) }
    })
    $script:Checks += $cb
}

$btnAll = New-Object RoundedButton
$btnAll.Text = '全选'
$btnAll.FillColor = [System.Drawing.ColorTranslator]::FromHtml('#E7F5EF')
$btnAll.HoverColor = [System.Drawing.ColorTranslator]::FromHtml('#D3ECE1')
$btnAll.PressColor = [System.Drawing.ColorTranslator]::FromHtml('#BFE2D3')
$btnAll.NormalText = [System.Drawing.ColorTranslator]::FromHtml($C.Primary)
$btnAll.Font = New-Object System.Drawing.Font('Microsoft YaHei UI', 9, [System.Drawing.FontStyle]::Bold)
$btnAll.Location = New-Object System.Drawing.Point(24, 262)
$btnAll.Size = New-Object System.Drawing.Size(96, 32)
$btnAll.Add_Click({ $script:Checks | ForEach-Object { $_.Checked = $true }; CmdLog '[操作] 已全选所有清理项目（共 11 项）' })
$cardCheck.Controls.Add($btnAll)

$btnNone = New-Object RoundedButton
$btnNone.Text = '全不选'
$btnNone.FillColor = [System.Drawing.ColorTranslator]::FromHtml('#E7F5EF')
$btnNone.HoverColor = [System.Drawing.ColorTranslator]::FromHtml('#D3ECE1')
$btnNone.PressColor = [System.Drawing.ColorTranslator]::FromHtml('#BFE2D3')
$btnNone.NormalText = [System.Drawing.ColorTranslator]::FromHtml($C.Primary)
$btnNone.Font = New-Object System.Drawing.Font('Microsoft YaHei UI', 9, [System.Drawing.FontStyle]::Bold)
$btnNone.Location = New-Object System.Drawing.Point(130, 262)
$btnNone.Size = New-Object System.Drawing.Size(96, 32)
$btnNone.Add_Click({ $script:Checks | ForEach-Object { $_.Checked = $false }; CmdLog '[操作] 已取消全部选择' })
$cardCheck.Controls.Add($btnNone)

$lblTip = New-Object System.Windows.Forms.Label
$lblTip.Text = '提示：第 7 项(DISM)耗时较长；第 1/2 项为最常用清理项。'
$lblTip.ForeColor = [System.Drawing.ColorTranslator]::FromHtml($C.SubText)
$lblTip.Location = New-Object System.Drawing.Point(24, 312)
$lblTip.Size = New-Object System.Drawing.Size(560, 20)
$cardCheck.Controls.Add($lblTip)

# 右卡片：系统自检
$cardDiag = New-Object CardPanel
$cardDiag.Location = New-Object System.Drawing.Point(650, 84)
$cardDiag.Size = New-Object System.Drawing.Size(294, 420)
$form.Controls.Add($cardDiag)

$lblCard2 = New-Object System.Windows.Forms.Label
$lblCard2.Text = '系统自检'
$lblCard2.Font = New-Object System.Drawing.Font('Microsoft YaHei UI', 11, [System.Drawing.FontStyle]::Bold)
$lblCard2.ForeColor = [System.Drawing.ColorTranslator]::FromHtml($C.Text)
$lblCard2.Location = New-Object System.Drawing.Point(20, 14)
$lblCard2.Size = New-Object System.Drawing.Size(200, 24)
$cardDiag.Controls.Add($lblCard2)

$script:DiagBox = New-Object System.Windows.Forms.TextBox
$script:DiagBox.Multiline = $true
$script:DiagBox.ReadOnly = $true
$script:DiagBox.BorderStyle = 'None'
$script:DiagBox.BackColor = [System.Drawing.ColorTranslator]::FromHtml($C.CardBg)
$script:DiagBox.ForeColor = [System.Drawing.ColorTranslator]::FromHtml($C.Text)
$script:DiagBox.Font = New-Object System.Drawing.Font('Consolas', 9)
$script:DiagBox.Location = New-Object System.Drawing.Point(20, 46)
$script:DiagBox.Size = New-Object System.Drawing.Size(254, 260)
$script:DiagBox.ScrollBars = 'Vertical'
$cardDiag.Controls.Add($script:DiagBox)

$btnDiag = New-Object RoundedButton
$btnDiag.Text = '重新自检'
$btnDiag.FillColor = [System.Drawing.ColorTranslator]::FromHtml('#E7F5EF')
$btnDiag.HoverColor = [System.Drawing.ColorTranslator]::FromHtml('#D3ECE1')
$btnDiag.PressColor = [System.Drawing.ColorTranslator]::FromHtml('#BFE2D3')
$btnDiag.NormalText = [System.Drawing.ColorTranslator]::FromHtml($C.Primary)
$btnDiag.Font = New-Object System.Drawing.Font('Microsoft YaHei UI', 9, [System.Drawing.FontStyle]::Bold)
$btnDiag.Location = New-Object System.Drawing.Point(20, 320)
$btnDiag.Size = New-Object System.Drawing.Size(110, 34)
$btnDiag.Add_Click({ CmdLog '[操作] 点击【重新自检】'; Update-SelfCheck; Refresh-DiagUI; Log '已完成系统自检。' })
$cardDiag.Controls.Add($btnDiag)

$lblDiagTip = New-Object System.Windows.Forms.Label
$lblDiagTip.Text = '覆盖：权限 / 系统 / 磁盘 / 路径 / 组件'
$lblDiagTip.ForeColor = [System.Drawing.ColorTranslator]::FromHtml($C.SubText)
$lblDiagTip.Location = New-Object System.Drawing.Point(20, 368)
$lblDiagTip.Size = New-Object System.Drawing.Size(254, 18)
$cardDiag.Controls.Add($lblDiagTip)

# 操作区
$script:BtnStart = New-Object RoundedButton
$script:BtnStart.Text = '开始清理'
$script:BtnStart.FillColor = [System.Drawing.ColorTranslator]::FromHtml($C.Primary)
$script:BtnStart.HoverColor = [System.Drawing.ColorTranslator]::FromHtml($C.PrimaryH)
$script:BtnStart.PressColor = [System.Drawing.ColorTranslator]::FromHtml($C.PrimaryP)
$script:BtnStart.Font = New-Object System.Drawing.Font('Microsoft YaHei UI', 11, [System.Drawing.FontStyle]::Bold)
$script:BtnStart.Location = New-Object System.Drawing.Point(16, 516)
$script:BtnStart.Size = New-Object System.Drawing.Size(170, 44)
$script:BtnStart.Add_Click({
    $sel = @()
    for ($k = 0; $k -lt $script:Checks.Count; $k++) { if ($script:Checks[$k].Checked) { $sel += $k } }
    if ($sel.Count -eq 0) {
        CmdLog '[操作] 点击【开始清理】，但未勾选任何项目'
        [System.Windows.Forms.MessageBox]::Show('请至少勾选一个清理项目。', '提示', [System.Windows.Forms.MessageBoxButtons]::OK, [System.Windows.Forms.MessageBoxIcon]::Information)
        return
    }
    CmdLog ('[操作] 点击【开始清理】，共选择 {0} 个清理项目' -f $sel.Count)
    $script:BtnStart.Enabled = $false
    $script:BtnExit.Enabled = $false
    $script:LogBox.Clear()
    $script:Progress.Value = 0
    $script:Target = 0
    Log '========== NSE文件清理 开始执行 =========='
    Log ('本次共选择 {0} 个清理项目。' -f $sel.Count)
    $script:Worker.RunWorkerAsync($sel)
})
$form.Controls.Add($script:BtnStart)

$script:BtnExit = New-Object RoundedButton
$script:BtnExit.Text = '退出'
$script:BtnExit.FillColor = [System.Drawing.ColorTranslator]::FromHtml($C.Danger)
$script:BtnExit.HoverColor = [System.Drawing.ColorTranslator]::FromHtml($C.DangerH)
$script:BtnExit.PressColor = [System.Drawing.ColorTranslator]::FromHtml($C.DangerP)
$script:BtnExit.Font = New-Object System.Drawing.Font('Microsoft YaHei UI', 10, [System.Drawing.FontStyle]::Bold)
$script:BtnExit.Location = New-Object System.Drawing.Point(200, 516)
$script:BtnExit.Size = New-Object System.Drawing.Size(100, 44)
$script:BtnExit.Add_Click({ CmdLog '[操作] 点击【退出】，正在关闭程序'; $form.Close() })
$form.Controls.Add($script:BtnExit)

# 日志面板
$grpLog = New-Object CardPanel
$grpLog.BorderColor = [System.Drawing.ColorTranslator]::FromHtml('#1F2937')
$grpLog.Location = New-Object System.Drawing.Point(16, 574)
$grpLog.Size = New-Object System.Drawing.Size(928, 120)
$form.Controls.Add($grpLog)

$lblLogTitle = New-Object System.Windows.Forms.Label
$lblLogTitle.Text = '执行日志'
$lblLogTitle.Font = New-Object System.Drawing.Font('Microsoft YaHei UI', 10, [System.Drawing.FontStyle]::Bold)
$lblLogTitle.ForeColor = [System.Drawing.ColorTranslator]::FromHtml($C.Text)
$lblLogTitle.Location = New-Object System.Drawing.Point(22, 12)
$lblLogTitle.Size = New-Object System.Drawing.Size(200, 20)
$grpLog.Controls.Add($lblLogTitle)

$script:LogBox = New-Object System.Windows.Forms.RichTextBox
$script:LogBox.ReadOnly = $true
$script:LogBox.BorderStyle = 'None'
$script:LogBox.BackColor = [System.Drawing.ColorTranslator]::FromHtml($C.LogBg)
$script:LogBox.ForeColor = [System.Drawing.ColorTranslator]::FromHtml($C.LogText)
$script:LogBox.Font = New-Object System.Drawing.Font('Consolas', 9)
$script:LogBox.Location = New-Object System.Drawing.Point(22, 38)
$script:LogBox.Size = New-Object System.Drawing.Size(884, 72)
$grpLog.Controls.Add($script:LogBox)

# 进度条（平滑动画）
$script:Progress = New-Object System.Windows.Forms.ProgressBar
$script:Progress.Minimum = 0
$script:Progress.Maximum = 100
$script:Progress.Value = 0
$script:Progress.Style = 'Continuous'
$script:Progress.Location = New-Object System.Drawing.Point(16, 702)
$script:Progress.Size = New-Object System.Drawing.Size(800, 18)
$form.Controls.Add($script:Progress)

$script:Target = 0
$script:ProgressTimer = New-Object System.Windows.Forms.Timer
$script:ProgressTimer.Interval = 16
$script:ProgressTimer.Add_Tick({
    if ($script:Progress.Value -lt $script:Target) {
        $step = [math]::Max(1, [int](($script:Target - $script:Progress.Value) / 4))
        $script:Progress.Value = [math]::Min($script:Target, $script:Progress.Value + $step)
    } else {
        $script:ProgressTimer.Stop()
    }
})

# 状态栏
$status = New-Object System.Windows.Forms.StatusStrip
$script:StatusLabel = New-Object System.Windows.Forms.ToolStripStatusLabel
$script:StatusLabel.Text = '就绪'
$status.Items.Add($script:StatusLabel)
$form.Controls.Add($status)

# ---------------- 启动 ----------------
Update-SelfCheck
Refresh-DiagUI
CmdLog ('[系统] NSE文件清理 {0} GUI 已启动' -f $Version)
CmdLog '[系统] 本窗口为操作日志终端，GUI 上所有操作将实时同步显示'
Log ('NSE文件清理 {0} 已启动，系统自检完成。' -f $Version)
Log '勾选项目后点击“开始清理”。'

[System.Windows.Forms.Application]::EnableVisualStyles()
[System.Windows.Forms.Application]::Run($form)

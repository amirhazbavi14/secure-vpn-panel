# LEGACY alternative (v2.5.0 main app is panel.py Python GUI + panel-cli.js Node CLI)
<#
.SYNOPSIS
    Secure VPN Panel - graphical Windows edition (WPF, no HTML/browser).

.DESCRIPTION
    Native Windows GUI built with WPF from Windows PowerShell 5.1.
    No browser, no HTML, no external dependencies. Launched by the
    Desktop / Start Menu shortcut created by install.ps1:

        irm https://raw.githubusercontent.com/amirhazbavi14/secure-vpn-panel/main/install.ps1 | iex

    Shares the same local JSON data store as the terminal edition
    (panel.ps1): %USERPROFILE%\secure-vpn-panel-data\panel-data.json
    (UTF-8, Persian names supported). The VPS agent token is typed in
    the GUI and is never saved to disk.

    The panel alone does not provide a VPN: a real connection needs
    your own VPS with the agent + Xray/WireGuard (docs/online-vps.md).
#>

$ErrorActionPreference = 'Stop'
$PanelVersion = '2.4.0'

try {
    [Net.ServicePointManager]::SecurityProtocol =
        [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
} catch { }

Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase

$DataDir  = Join-Path $env:USERPROFILE 'secure-vpn-panel-data'
$DataFile = Join-Path $DataDir 'panel-data.json'
$LogFile  = Join-Path $DataDir 'panel.log'

$Locations = @(
    'Germany - Frankfurt',
    'Germany - Berlin',
    'Netherlands - Amsterdam',
    'France - Paris',
    'UK - London',
    'Finland - Helsinki',
    'Sweden - Stockholm',
    'Norway - Oslo',
    'Denmark - Copenhagen',
    'Poland - Warsaw',
    'Czechia - Prague',
    'Austria - Vienna',
    'Switzerland - Zurich',
    'Italy - Milan',
    'Spain - Madrid',
    'Portugal - Lisbon',
    'Ireland - Dublin',
    'Belgium - Brussels',
    'Romania - Bucharest',
    'Bulgaria - Sofia',
    'Turkey - Istanbul',
    'UAE - Dubai',
    'Qatar - Doha',
    'Saudi Arabia - Riyadh',
    'Israel - Tel Aviv',
    'Iran - Tehran (domestic)',
    'India - Mumbai',
    'India - Delhi',
    'Singapore - Singapore',
    'Japan - Tokyo',
    'South Korea - Seoul',
    'Hong Kong - Hong Kong',
    'Taiwan - Taipei',
    'Thailand - Bangkok',
    'Vietnam - Hanoi',
    'Indonesia - Jakarta',
    'Malaysia - Kuala Lumpur',
    'Australia - Sydney',
    'Australia - Melbourne',
    'New Zealand - Auckland',
    'USA - New York',
    'USA - Los Angeles',
    'USA - Chicago',
    'USA - Dallas',
    'USA - Seattle',
    'Canada - Toronto',
    'Canada - Vancouver',
    'Brazil - Sao Paulo',
    'Chile - Santiago',
    'South Africa - Johannesburg',
    'Egypt - Cairo'
)

# ---------- storage (same store as panel.ps1) ----------
function New-EmptyData {
    return [pscustomobject]@{ servers = @(); users = @(); plans = @(); orders = @() }
}

function Load-Data {
    if (-not (Test-Path $DataDir)) { New-Item -ItemType Directory -Path $DataDir -Force | Out-Null }
    if (-not (Test-Path $DataFile)) { return (New-EmptyData) }
    try {
        $raw = Get-Content -Path $DataFile -Raw -Encoding UTF8
        if (-not $raw) { return (New-EmptyData) }
        $data = $raw | ConvertFrom-Json
        foreach ($key in @('servers','users','plans','orders')) {
            if (-not $data.PSObject.Properties[$key] -or $null -eq $data.$key) {
                $data | Add-Member -NotePropertyName $key -NotePropertyValue @() -Force
            } else { $data.$key = @($data.$key) }
        }
        return $data
    } catch {
        $backup = "$DataFile.corrupt-$(Get-Date -Format 'yyyyMMddHHmmss')"
        Copy-Item $DataFile $backup -Force
        return (New-EmptyData)
    }
}

function Save-Data {
    if (-not (Test-Path $DataDir)) { New-Item -ItemType Directory -Path $DataDir -Force | Out-Null }
    $json = $script:Data | ConvertTo-Json -Depth 8
    [System.IO.File]::WriteAllText($DataFile, $json, (New-Object System.Text.UTF8Encoding($false)))
}

function Write-Log([string]$Message) {
    try {
        if (-not (Test-Path $DataDir)) { New-Item -ItemType Directory -Path $DataDir -Force | Out-Null }
        $line = '{0} {1}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Message
        [System.IO.File]::AppendAllText($LogFile, $line + [Environment]::NewLine,
            (New-Object System.Text.UTF8Encoding($false)))
    } catch { }
}

function New-Uuid { return [guid]::NewGuid().ToString() }

function New-Token {
    $bytes = New-Object byte[] 24
    [System.Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
    return ([Convert]::ToBase64String($bytes) -replace '\+','-' -replace '/','_' -replace '=','')
}

function Show-Msg([string]$Text, [string]$Title = 'Secure VPN Panel') {
    [void][System.Windows.MessageBox]::Show($Text, $Title, 'OK', 'Information')
}

function Copy-Text([string]$Text) {
    if ($Text) { [System.Windows.Clipboard]::SetText($Text); Show-Msg 'کپی شد ✅' }
}

# ---------- XAML ----------
$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Secure VPN Panel v2.4.0" Width="1120" Height="720"
        MinWidth="820" MinHeight="560" WindowStartupLocation="CenterScreen"
        Background="#121826" FontFamily="Segoe UI, Tahoma" FlowDirection="RightToLeft">
  <Window.Resources>
    <Style TargetType="Button">
      <Setter Property="Background" Value="#2563EB"/>
      <Setter Property="Foreground" Value="White"/>
      <Setter Property="Padding" Value="14,7"/>
      <Setter Property="Margin" Value="4"/>
      <Setter Property="BorderThickness" Value="0"/>
      <Setter Property="FontSize" Value="14"/>
      <Setter Property="Cursor" Value="Hand"/>
    </Style>
    <Style TargetType="TextBox">
      <Setter Property="Background" Value="#1E293B"/>
      <Setter Property="Foreground" Value="White"/>
      <Setter Property="BorderBrush" Value="#334155"/>
      <Setter Property="Padding" Value="7"/>
      <Setter Property="Margin" Value="4"/>
      <Setter Property="FontSize" Value="14"/>
      <Setter Property="CaretBrush" Value="White"/>
    </Style>
    <Style TargetType="PasswordBox">
      <Setter Property="Background" Value="#1E293B"/>
      <Setter Property="Foreground" Value="White"/>
      <Setter Property="BorderBrush" Value="#334155"/>
      <Setter Property="Padding" Value="7"/>
      <Setter Property="Margin" Value="4"/>
      <Setter Property="FontSize" Value="14"/>
    </Style>
    <Style TargetType="ComboBox">
      <Setter Property="Background" Value="#1E293B"/>
      <Setter Property="Foreground" Value="#111827"/>
      <Setter Property="Padding" Value="7"/>
      <Setter Property="Margin" Value="4"/>
      <Setter Property="FontSize" Value="14"/>
    </Style>
    <Style TargetType="ListBox">
      <Setter Property="Background" Value="#1E293B"/>
      <Setter Property="Foreground" Value="White"/>
      <Setter Property="BorderBrush" Value="#334155"/>
      <Setter Property="Margin" Value="4"/>
      <Setter Property="FontSize" Value="14"/>
    </Style>
    <Style TargetType="TextBlock">
      <Setter Property="Foreground" Value="#E5E7EB"/>
      <Setter Property="Margin" Value="4"/>
      <Setter Property="FontSize" Value="14"/>
      <Setter Property="VerticalAlignment" Value="Center"/>
    </Style>
    <Style TargetType="TabItem">
      <Setter Property="Background" Value="#1E293B"/>
      <Setter Property="Foreground" Value="White"/>
      <Setter Property="Padding" Value="14,7"/>
      <Setter Property="FontSize" Value="14"/>
    </Style>
  </Window.Resources>
  <Grid Margin="10">
    <Grid.RowDefinitions>
      <RowDefinition Height="Auto"/>
      <RowDefinition Height="*"/>
      <RowDefinition Height="Auto"/>
    </Grid.RowDefinitions>
    <TextBlock Grid.Row="0" Text="🛡️ Secure VPN Panel — پنل گرافیکی ویندوز v2.4.0"
               FontSize="22" FontWeight="Bold" Foreground="#4ADE80"/>
    <TabControl Grid.Row="1" Background="#121826" BorderThickness="0">

      <TabItem Header="📊 داشبورد">
        <StackPanel Margin="10">
          <TextBlock x:Name="txtDash" FontSize="17" TextWrapping="Wrap"/>
          <Button x:Name="btnRefreshDash" Content="🔄 به‌روزرسانی" HorizontalAlignment="Left"/>
          <TextBlock TextWrapping="Wrap" Foreground="#FACC15"
            Text="نکته: پنل به‌تنهایی VPN نمی‌دهد؛ برای اتصال واقعی به VPS خودت با ایجنت و Xray/WireGuard نیاز داری (تب VPS آنلاین)."/>
        </StackPanel>
      </TabItem>

      <TabItem Header="👤 کاربرها">
        <Grid Margin="10">
          <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="320"/></Grid.ColumnDefinitions>
          <ListBox x:Name="lstUsers" Grid.Column="0"/>
          <StackPanel Grid.Column="1">
            <TextBlock Text="نام کاربر"/><TextBox x:Name="txtUserName"/>
            <TextBlock Text="روز اعتبار"/><TextBox x:Name="txtUserDays" Text="30"/>
            <TextBlock Text="ترافیک (GB، صفر = نامحدود)"/><TextBox x:Name="txtUserTraffic" Text="0"/>
            <TextBlock Text="سرور (اختیاری)"/><TextBox x:Name="txtUserServer"/>
            <Button x:Name="btnAddUser" Content="➕ ساخت کاربر"/>
            <Button x:Name="btnRemoveUser" Content="🗑️ حذف کاربر انتخاب‌شده" Background="#DC2626"/>
            <TextBlock Text="UUID"/>
            <TextBox x:Name="txtUuidOut" IsReadOnly="True" FlowDirection="LeftToRight"/>
            <StackPanel Orientation="Horizontal">
              <Button x:Name="btnGenUuid" Content="🎲 ساخت UUID"/>
              <Button x:Name="btnCopyUuid" Content="📋 کپی"/>
            </StackPanel>
          </StackPanel>
        </Grid>
      </TabItem>

      <TabItem Header="🖥️ سرورها">
        <Grid Margin="10">
          <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="320"/></Grid.ColumnDefinitions>
          <ListBox x:Name="lstServers" Grid.Column="0"/>
          <StackPanel Grid.Column="1">
            <TextBlock Text="نام سرور"/><TextBox x:Name="txtServerName"/>
            <TextBlock Text="هاست / دامنه / IP"/>
            <TextBox x:Name="txtServerHost" FlowDirection="LeftToRight"/>
            <TextBlock Text="پورت"/><TextBox x:Name="txtServerPort" Text="443"/>
            <TextBlock Text="لوکیشن"/><ComboBox x:Name="cmbLocation"/>
            <Button x:Name="btnAddServer" Content="➕ افزودن سرور"/>
            <Button x:Name="btnRemoveServer" Content="🗑️ حذف سرور انتخاب‌شده" Background="#DC2626"/>
          </StackPanel>
        </Grid>
      </TabItem>

      <TabItem Header="⚡ VLESS">
        <ScrollViewer><StackPanel Margin="10">
          <TextBlock Text="هاست / دامنه سرور"/><TextBox x:Name="txtVlessHost" FlowDirection="LeftToRight"/>
          <TextBlock Text="پورت"/><TextBox x:Name="txtVlessPort" Text="443"/>
          <TextBlock Text="UUID (خالی = خودکار)"/><TextBox x:Name="txtVlessUuid" FlowDirection="LeftToRight"/>
          <TextBlock Text="کلید عمومی REALITY ‏(pbk)"/><TextBox x:Name="txtVlessPbk" FlowDirection="LeftToRight"/>
          <TextBlock Text="Short ID ‏(sid)"/><TextBox x:Name="txtVlessSid" FlowDirection="LeftToRight"/>
          <TextBlock Text="SNI"/><TextBox x:Name="txtVlessSni" Text="www.speedtest.net" FlowDirection="LeftToRight"/>
          <TextBlock Text="نام کانفیگ"/><TextBox x:Name="txtVlessName" Text="SecureVPN"/>
          <StackPanel Orientation="Horizontal">
            <Button x:Name="btnGenVless" Content="⚡ ساخت لینک VLESS"/>
            <Button x:Name="btnCopyVless" Content="📋 کپی لینک"/>
          </StackPanel>
          <TextBox x:Name="txtVlessOut" IsReadOnly="True" TextWrapping="Wrap" Height="90" FlowDirection="LeftToRight"/>
        </StackPanel></ScrollViewer>
      </TabItem>

      <TabItem Header="🔐 WireGuard">
        <ScrollViewer><StackPanel Margin="10">
          <TextBlock Text="هاست / IP سرور"/><TextBox x:Name="txtWgHost" FlowDirection="LeftToRight"/>
          <TextBlock Text="پورت"/><TextBox x:Name="txtWgPort" Text="51820"/>
          <TextBlock Text="آدرس کلاینت"/><TextBox x:Name="txtWgAddress" Text="10.8.0.2/32" FlowDirection="LeftToRight"/>
          <TextBlock Text="کلید خصوصی کلاینت (اختیاری)"/><TextBox x:Name="txtWgPriv" FlowDirection="LeftToRight"/>
          <TextBlock Text="کلید عمومی سرور (اختیاری)"/><TextBox x:Name="txtWgServerPub" FlowDirection="LeftToRight"/>
          <TextBlock Text="DNS"/><TextBox x:Name="txtWgDns" Text="1.1.1.1" FlowDirection="LeftToRight"/>
          <StackPanel Orientation="Horizontal">
            <Button x:Name="btnGenWg" Content="🔐 ساخت کانفیگ"/>
            <Button x:Name="btnCopyWg" Content="📋 کپی کانفیگ"/>
          </StackPanel>
          <TextBox x:Name="txtWgOut" IsReadOnly="True" TextWrapping="Wrap" Height="170"
                   FlowDirection="LeftToRight" FontFamily="Consolas"/>
          <TextBlock TextWrapping="Wrap" Foreground="#FACC15"
            Text="کلید واقعی را روی VPS با wg genkey و wg pubkey بساز؛ جای خالی‌ها placeholder هستند."/>
        </StackPanel></ScrollViewer>
      </TabItem>

      <TabItem Header="🔗 ساب">
        <StackPanel Margin="10">
          <TextBlock Text="نام کاربر"/><TextBox x:Name="txtSubUser"/>
          <TextBlock Text="دامنه ساب (مثل sub.example.com)"/>
          <TextBox x:Name="txtSubDomain" FlowDirection="LeftToRight"/>
          <StackPanel Orientation="Horizontal">
            <Button x:Name="btnSub" Content="🔗 ساخت لینک ساب"/>
            <Button x:Name="btnCopySub" Content="📋 کپی"/>
          </StackPanel>
          <TextBox x:Name="txtSubOut" IsReadOnly="True" TextWrapping="Wrap" Height="110" FlowDirection="LeftToRight"/>
          <TextBlock TextWrapping="Wrap" Foreground="#FACC15"
            Text="لینک ساب را با Cloudflare Worker یا ایجنت VPS میزبانی کن (docs/domain-cloudflare.md)."/>
        </StackPanel>
      </TabItem>

      <TabItem Header="🛒 فروش">
        <Grid Margin="10">
          <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="320"/></Grid.ColumnDefinitions>
          <StackPanel Grid.Column="0">
            <TextBlock x:Name="txtSales" FontSize="16" TextWrapping="Wrap"/>
            <TextBlock Text="پلن‌ها" FontWeight="Bold"/><ListBox x:Name="lstPlans" Height="130"/>
            <TextBlock Text="سفارش‌ها" FontWeight="Bold"/><ListBox x:Name="lstOrders" Height="130"/>
          </StackPanel>
          <StackPanel Grid.Column="1">
            <TextBlock Text="نام پلن"/><TextBox x:Name="txtPlanName"/>
            <TextBlock Text="قیمت (تومان)"/><TextBox x:Name="txtPlanPrice"/>
            <TextBlock Text="روز"/><TextBox x:Name="txtPlanDays" Text="30"/>
            <Button x:Name="btnAddPlan" Content="➕ افزودن پلن"/>
            <TextBlock Text="کاربر سفارش"/><TextBox x:Name="txtOrderUser"/>
            <TextBlock Text="پلن سفارش"/><TextBox x:Name="txtOrderPlan"/>
            <TextBlock Text="مبلغ (خالی = قیمت پلن)"/><TextBox x:Name="txtOrderAmount"/>
            <Button x:Name="btnAddOrder" Content="🧾 ثبت سفارش پرداخت‌شده"/>
          </StackPanel>
        </Grid>
      </TabItem>

      <TabItem Header="🟢 VPS آنلاین">
        <Grid Margin="10">
          <Grid.ColumnDefinitions><ColumnDefinition Width="340"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
          <StackPanel Grid.Column="0">
            <TextBlock Text="آدرس ایجنت (https://agent.example.com)"/>
            <TextBox x:Name="txtAgentUrl" FlowDirection="LeftToRight"/>
            <TextBlock Text="توکن ایجنت (ذخیره نمی‌شود)"/>
            <PasswordBox x:Name="pwdToken" FlowDirection="LeftToRight"/>
            <StackPanel Orientation="Horizontal">
              <Button x:Name="btnVpsHealth" Content="❤️ سلامت"/>
              <Button x:Name="btnVpsStatus" Content="📊 وضعیت"/>
              <Button x:Name="btnVpsOnline" Content="🟢 آنلاین‌ها"/>
            </StackPanel>
            <TextBlock Text="نام کاربر جدید روی VPS"/><TextBox x:Name="txtVpsName"/>
            <TextBlock Text="روز اعتبار"/><TextBox x:Name="txtVpsDays" Text="30"/>
            <Button x:Name="btnVpsAddUser" Content="➕ ساخت کاربر آنلاین (UUID از VPS)"/>
            <TextBlock Text="UUID کاربر برای کانفیگ"/>
            <TextBox x:Name="txtVpsUuid" FlowDirection="LeftToRight"/>
            <StackPanel Orientation="Horizontal">
              <Button x:Name="btnVpsConfig" Content="📄 گرفتن کانفیگ آنلاین"/>
              <Button x:Name="btnCopyVps" Content="📋 کپی خروجی"/><Button x:Name="btnVpsPull" Content="⬇️ کشیدن همه از VPS (کاربر+کانفیگ+وضعیت)"/>
            </StackPanel>
          </StackPanel>
          <TextBox x:Name="txtVpsOut" Grid.Column="1" IsReadOnly="True" TextWrapping="Wrap"
                   VerticalScrollBarVisibility="Auto" FlowDirection="LeftToRight" FontFamily="Consolas"/>
        </Grid>
      </TabItem>

      <TabItem Header="🌍 لوکیشن‌ها">
        <StackPanel Margin="10">
          <TextBlock TextWrapping="Wrap"
            Text="لوکیشن یعنی VPS واقعاً کجاست؛ انتخابش در پنل سرور را جابه‌جا نمی‌کند و هر کشور VPS خودش را می‌خواهد."/>
          <ListBox x:Name="lstLocations" Height="420"/>
        </StackPanel>
      </TabItem>

      <TabItem Header="🧾 لاگ">
        <StackPanel Margin="10">
          <Button x:Name="btnRefreshLogs" Content="🔄 به‌روزرسانی لاگ" HorizontalAlignment="Left"/>
          <TextBox x:Name="txtLogs" IsReadOnly="True" TextWrapping="Wrap" Height="440"
                   VerticalScrollBarVisibility="Auto" FlowDirection="LeftToRight" FontFamily="Consolas"/>
        </StackPanel>
      </TabItem>



      <TabItem Header="☁️ کلادفلر ۵۰ کاربر">
        <Grid Margin="10"><Grid.ColumnDefinitions><ColumnDefinition Width="360"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
        <StackPanel Grid.Column="0">
          <TextBlock TextWrapping="Wrap" Text="توکن API کلادفلر (فقط در حافظه، ذخیره نمی‌شود)"/>
          <PasswordBox x:Name="pwdCfToken" FlowDirection="LeftToRight"/>
          <TextBlock Text="Account ID کلادفلر"/><TextBox x:Name="txtCfAccount" FlowDirection="LeftToRight"/>
          <TextBlock Text="نام Worker"/><TextBox x:Name="txtCfName" Text="svp-50users" FlowDirection="LeftToRight"/>
          <TextBlock Text="لوکیشن نمایشی"/><TextBox x:Name="txtCfLoc" Text="Germany - Frankfurt"/>
          <Button x:Name="btnCfBuild" Content="☁️ ساخت Worker + ۵۰ کاربر ۹۰ روزه (VLESS)"/>
          <Button x:Name="btnCfGenOnly" Content="فقط ساخت ۵۰ کانفیگ (بدون آپلود)"/>
          <Button x:Name="btnCfCopy" Content="📋 کپی همه لینک‌ها"/>
          <Button x:Name="btnCfExport" Content="💾 خروجی JSON کاربرها"/>
          <TextBlock TextWrapping="Wrap" Foreground="#F59E0B" Text="محدودیت صادقانه: پلن رایگان کلادفلر سقف درخواست روزانه و قوانین خودش را دارد؛ «نامحدود ۹۰ روزه» یعنی اعتبار کانفیگ و بدون سقف ترافیک در Worker، نه تضمین ماندن سرویس یا دور زدن فیلترینگ. خروجی واقعی به ORIGIN یعنی Xray روی VPS تو نیاز دارد."/>
        </StackPanel>
        <TextBox x:Name="txtCfOut" Grid.Column="1" IsReadOnly="True" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto" FlowDirection="LeftToRight" FontFamily="Consolas"/>
        </Grid>
      </TabItem>

      <TabItem Header="🏠 NetworkHome">
        <StackPanel Margin="10">
          <TextBlock TextWrapping="Wrap" Text="تانل لحظه‌ای NetworkHome: یک کلیک، بهترین مدل خودکار (پیش‌فرض VLESS)، پروفایل شبکه خانه و قوانین نت ملی."/>
          <TextBlock Text="آدرس سرور خانه / VPS"/><TextBox x:Name="txtNhHost" Text="home.example.com" FlowDirection="LeftToRight"/>
          <StackPanel Orientation="Horizontal">
            <Button x:Name="btnNhInstant" Content="⚡ تانل لحظه‌ای بساز"/>
            <Button x:Name="btnNhCopy" Content="📋 کپی"/>
            <Button x:Name="btnProxyRun" Content="▶ اجرای پروکسی (Xray)"/>
            <Button x:Name="btnProxyStop" Content="⏹ توقف پروکسی"/>
            <Button x:Name="btnUpdate" Content="🔄 بررسی آپدیت خودکار"/>
          </StackPanel>
          <TextBox x:Name="txtNhOut" IsReadOnly="True" TextWrapping="Wrap" Height="420" VerticalScrollBarVisibility="Auto" FlowDirection="LeftToRight" FontFamily="Consolas"/>
        </StackPanel>
      </TabItem>

      <TabItem Header="🚇 ۳۵ مدل تانل">
        <Grid Margin="10"><Grid.ColumnDefinitions><ColumnDefinition Width="380"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
        <StackPanel Grid.Column="0">
          <TextBlock TextWrapping="Wrap" Text="۳۵ مدل تانل + نت ملی خودکار. پیش‌فرض همیشه VLESS است."/>
          <ListBox x:Name="lstTun35" Height="380"/>
          <Button x:Name="btnTunAuto" Content="🤖 انتخاب خودکار بهترین مدل"/>
          <Button x:Name="btnTunCopy" Content="📋 کپی خروجی"/>
        </StackPanel>
        <TextBox x:Name="txtTunOut" Grid.Column="1" IsReadOnly="True" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto" FlowDirection="LeftToRight" FontFamily="Consolas"/>
        </Grid>
      </TabItem>

      <TabItem Header="⌨️ ترمینال">
        <StackPanel Margin="10">
          <TextBlock x:Name="txtTermDir" FlowDirection="LeftToRight" Foreground="#94A3B8"/>
          <TextBox x:Name="txtTermOut" IsReadOnly="True" TextWrapping="Wrap" Height="350"
                   VerticalScrollBarVisibility="Auto" FlowDirection="LeftToRight"
                   FontFamily="Consolas" Background="#0B1220" Foreground="#4ADE80"/>
          <Grid>
            <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/><ColumnDefinition Width="Auto"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
            <TextBox x:Name="txtTermInput" Grid.Column="0" FlowDirection="LeftToRight" FontFamily="Consolas"/>
            <Button x:Name="btnTermRun" Grid.Column="1" Content="▶ اجرا"/>
            <Button x:Name="btnTermStop" Grid.Column="2" Content="⏹ توقف" Background="#DC2626" IsEnabled="False"/>
            <Button x:Name="btnTermClear" Grid.Column="3" Content="🧹 پاک کردن"/>
          </Grid>
          <StackPanel Orientation="Horizontal">
            <Button x:Name="btnQHelp" Content="help"/>
            <Button x:Name="btnQDashboard" Content="dashboard"/>
            <Button x:Name="btnQUsers" Content="list-users"/>
            <Button x:Name="btnQUuid" Content="gen-uuid"/>
            <Button x:Name="btnQVless" Content="gen-vless …"/>
            <Button x:Name="btnQVps" Content="vps-status …"/>
          </StackPanel>
          <TextBlock TextWrapping="Wrap" Foreground="#94A3B8"
            Text="ترمینال واقعی PowerShell است؛ دستور را بنویس و Enter بزن. با ↑ و ↓ تاریخچه دستورها را ببین. دکمه‌های gen-vless و vps-status قالب دستور را می‌گذارند تا پارامترها را کامل کنی."/>
        </StackPanel>
      </TabItem>

      <TabItem Header="❓ راهنما">
        <TextBox x:Name="txtHelp" Margin="10" IsReadOnly="True" TextWrapping="Wrap"
                 VerticalScrollBarVisibility="Auto" FlowDirection="LeftToRight" FontFamily="Consolas"/>
      </TabItem>

    </TabControl>
    <TextBlock Grid.Row="2" x:Name="txtStatus" Foreground="#94A3B8"
               Text="داده محلی مشترک با نسخه ترمینالی (panel.ps1) — توکن VPS ذخیره نمی‌شود."/>
  </Grid>
</Window>
'@

$script:Window = [Windows.Markup.XamlReader]::Parse($xaml)
function C([string]$Name) { return $script:Window.FindName($Name) }
$script:Data = Load-Data

# ---------- refresh ----------
function Refresh-Dashboard {
    $now = Get-Date
    $active = @($script:Data.users | Where-Object { $_.enabled -ne $false -and ([datetime]$_.expires) -gt $now }).Count
    $expired = @($script:Data.users | Where-Object { ([datetime]$_.expires) -le $now }).Count
    $revenue = 0
    foreach ($o in @($script:Data.orders | Where-Object { $_.status -eq 'paid' -or $_.status -eq 'active' })) {
        $revenue += [double]$o.amount
    }
    (C 'txtDash').Text = "🖥️ سرورها: $(@($script:Data.servers).Count)`n" +
        "👤 کاربرها: $(@($script:Data.users).Count) (فعال $active ، منقضی $expired)`n" +
        "🛒 پلن‌ها: $(@($script:Data.plans).Count)    🧾 سفارش‌ها: $(@($script:Data.orders).Count)`n" +
        "💰 درآمد پرداخت‌شده: $revenue`n📁 داده: $DataFile"
    (C 'txtSales').Text = "💰 درآمد پرداخت‌شده: $revenue | سفارش‌ها: $(@($script:Data.orders).Count) | پلن‌ها: $(@($script:Data.plans).Count)"
}

function Refresh-Lists {
    $lstUsers = C 'lstUsers'; $lstUsers.Items.Clear()
    $now = Get-Date
    foreach ($u in @($script:Data.users)) {
        $status = 'فعال'
        if ($u.enabled -eq $false) { $status = 'غیرفعال' }
        elseif (([datetime]$u.expires) -le $now) { $status = 'منقضی' }
        [void]$lstUsers.Items.Add("$($u.name) | $status | انقضا: $($u.expires) | $($u.uuid)")
    }
    $lstServers = C 'lstServers'; $lstServers.Items.Clear()
    foreach ($s in @($script:Data.servers)) {
        [void]$lstServers.Items.Add("$($s.name) | $($s.host):$($s.port) | $($s.location)")
    }
    $lstPlans = C 'lstPlans'; $lstPlans.Items.Clear()
    foreach ($p in @($script:Data.plans)) {
        [void]$lstPlans.Items.Add("$($p.name) | $($p.price) $($p.currency) | $($p.days) روز")
    }
    $lstOrders = C 'lstOrders'; $lstOrders.Items.Clear()
    foreach ($o in @($script:Data.orders)) {
        [void]$lstOrders.Items.Add("$($o.id) | $($o.user) | $($o.plan) | $($o.amount) | $($o.status)")
    }
    Refresh-Dashboard
}

function Refresh-Logs {
    if (Test-Path $LogFile) {
        (C 'txtLogs').Text = (Get-Content $LogFile -Tail 100 -Encoding UTF8) -join "`n"
    } else { (C 'txtLogs').Text = 'هنوز لاگی نیست.' }
}

# ---------- VPS agent ----------
function Invoke-AgentGui([string]$Method, [string]$Path, $Body = $null, [switch]$NoAuth) {
    $url = (C 'txtAgentUrl').Text.Trim().TrimEnd('/')
    if (-not $url -and $env:SVP_AGENT_URL) { $url = $env:SVP_AGENT_URL.TrimEnd('/') }
    if (-not $url) { return 'آدرس ایجنت را وارد کن (https://agent.example.com).' }
    $headers = @{}
    if (-not $NoAuth) {
        $token = (C 'pwdToken').Password
        if (-not $token -and $env:SVP_AGENT_TOKEN) { $token = $env:SVP_AGENT_TOKEN }
        if (-not $token) { return 'توکن ایجنت را وارد کن (ذخیره نمی‌شود).' }
        $headers['Authorization'] = 'Bearer ' + $token
    }
    $params = @{ Method = $Method; Uri = "$url$Path"; Headers = $headers
                 TimeoutSec = 15; UseBasicParsing = $true }
    if ($null -ne $Body) {
        $params['Body'] = ($Body | ConvertTo-Json -Depth 6)
        $params['ContentType'] = 'application/json; charset=utf-8'
    }
    try {
        $result = Invoke-RestMethod @params
        return ($result | ConvertTo-Json -Depth 8)
    } catch {
        $status = ''
        if ($_.Exception.Response) { $status = [int]$_.Exception.Response.StatusCode }
        return "خطا ($Method $Path) HTTP $status : $($_.Exception.Message)`nآدرس ایجنت، پروکسی HTTPS و توکن را چک کن (docs/vps-connection.md)."
    }
}


# ---------- real terminal (PowerShell process, async) ----------
$PanelDir = $PSScriptRoot
if (-not $PanelDir) { $PanelDir = Join-Path $env:USERPROFILE 'secure-vpn-panel' }
$script:TermProc = $null
$script:TermOutTask = $null
$script:TermErrTask = $null
$script:TermHistory = New-Object System.Collections.ArrayList
$script:TermHistIdx = -1

function Append-Term([string]$Text) {
    $box = C 'txtTermOut'
    $box.AppendText($Text)
    $box.ScrollToEnd()
}

function Finish-Terminal {
    if ($script:TermTimer) { $script:TermTimer.Stop() }
    try {
        $out = $script:TermOutTask.Result
        $err = $script:TermErrTask.Result
        if ($out) { Append-Term $out }
        if ($err) { Append-Term $err }
        Append-Term ("`n[exit code: {0}]`n`n" -f $script:TermProc.ExitCode)
    } catch {
        Append-Term "`n[terminal stopped]`n`n"
    }
    $script:TermProc = $null
    (C 'btnTermRun').IsEnabled = $true
    (C 'btnTermStop').IsEnabled = $false
    (C 'txtTermInput').Focus() | Out-Null
}

function Invoke-Terminal([string]$Command) {
    $Command = $Command.Trim()
    if (-not $Command) { return }
    if ($script:TermProc) { Show-Msg 'یک دستور در حال اجراست؛ صبر کن یا توقف را بزن.'; return }
    [void]$script:TermHistory.Add($Command)
    $script:TermHistIdx = $script:TermHistory.Count
    Append-Term ("PS $PanelDir> $Command`n")
    Write-Log "gui terminal: $Command"
    # Real PowerShell process; stdin closed so prompts fail instead of hanging.
    $wrapped = "try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }; " +
               "`$OutputEncoding = [System.Text.Encoding]::UTF8; " +
               "try { $Command } catch { `$_ | Out-String | Write-Host; exit 1 }"
    $encoded = [Convert]::ToBase64String([System.Text.Encoding]::Unicode.GetBytes($wrapped))
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
    if (-not (Test-Path $psi.FileName)) { $psi.FileName = 'powershell.exe' }
    $psi.Arguments = "-NoProfile -ExecutionPolicy Bypass -EncodedCommand $encoded"
    $psi.WorkingDirectory = $PanelDir
    $psi.UseShellExecute = $false
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.RedirectStandardInput = $true
    $psi.CreateNoWindow = $true
    $psi.StandardOutputEncoding = [System.Text.Encoding]::UTF8
    $psi.StandardErrorEncoding = [System.Text.Encoding]::UTF8
    $proc = New-Object System.Diagnostics.Process
    $proc.StartInfo = $psi
    [void]$proc.Start()
    $proc.StandardInput.Close()
    $script:TermProc = $proc
    $script:TermOutTask = $proc.StandardOutput.ReadToEndAsync()
    $script:TermErrTask = $proc.StandardError.ReadToEndAsync()
    (C 'btnTermRun').IsEnabled = $false
    (C 'btnTermStop').IsEnabled = $true
    if (-not $script:TermTimer) {
        $script:TermTimer = New-Object System.Windows.Threading.DispatcherTimer
        $script:TermTimer.Interval = [TimeSpan]::FromMilliseconds(300)
        $script:TermTimer.Add_Tick({
            if ($script:TermProc -and $script:TermOutTask.IsCompleted -and $script:TermErrTask.IsCompleted) {
                Finish-Terminal
            }
        })
    }
    $script:TermTimer.Start()
}

# ---------- wire up ----------
foreach ($loc in $Locations) {
    [void](C 'cmbLocation').Items.Add($loc)
    [void](C 'lstLocations').Items.Add($loc)
}
(C 'cmbLocation').SelectedIndex = 0
if ($env:SVP_AGENT_URL) { (C 'txtAgentUrl').Text = $env:SVP_AGENT_URL }

(C 'txtHelp').Text = @'
Secure VPN Panel v2.4.0 - graphical Windows edition (panel-gui.ps1)

Install / update (one line in PowerShell, no ZIP):
  irm https://raw.githubusercontent.com/amirhazbavi14/secure-vpn-panel/main/install.ps1 | iex

The installer creates a "Secure VPN Panel" shortcut on your Desktop
and Start Menu and opens this graphical program (no HTML, no browser,
no terminal window). Local data is shared with the terminal edition:
  %USERPROFILE%\secure-vpn-panel-data\panel-data.json

Terminal edition (alternative):  .\panel.ps1 help
All terminal commands are documented in README.md / README.fa.md.

A real VPN connection needs your own VPS with the agent +
Xray/WireGuard installed (docs/online-vps.md). The VPS token typed
in the GUI is never saved to disk.
'@

(C 'btnRefreshDash').Add_Click({ $script:Data = Load-Data; Refresh-Lists })
(C 'btnRefreshLogs').Add_Click({ Refresh-Logs })

(C 'btnAddUser').Add_Click({
    $name = (C 'txtUserName').Text.Trim()
    if (-not $name) { Show-Msg 'نام کاربر را وارد کن.'; return }
    $days = 30; [void][int]::TryParse((C 'txtUserDays').Text, [ref]$days)
    $traffic = 0; [void][double]::TryParse((C 'txtUserTraffic').Text, [ref]$traffic)
    $user = [pscustomobject]@{
        name = $name; uuid = (New-Uuid); subToken = (New-Token)
        server = (C 'txtUserServer').Text.Trim(); trafficGB = $traffic; enabled = $true
        created = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
        expires = (Get-Date).AddDays($days).ToString('yyyy-MM-dd HH:mm:ss')
    }
    $script:Data.users = @($script:Data.users) + $user
    Save-Data; Write-Log "gui add-user $name uuid=$($user.uuid) days=$days"
    (C 'txtUuidOut').Text = $user.uuid
    Refresh-Lists
    Show-Msg "کاربر ساخته شد: $name`nUUID: $($user.uuid)`nانقضا: $($user.expires)"
})

(C 'btnRemoveUser').Add_Click({
    $idx = (C 'lstUsers').SelectedIndex
    if ($idx -lt 0) { Show-Msg 'اول یک کاربر را از لیست انتخاب کن.'; return }
    $user = @($script:Data.users)[$idx]
    $script:Data.users = @($script:Data.users | Where-Object { $_.uuid -ne $user.uuid })
    Save-Data; Write-Log "gui remove-user $($user.name)"
    Refresh-Lists
})

(C 'btnGenUuid').Add_Click({ (C 'txtUuidOut').Text = New-Uuid })
(C 'btnCopyUuid').Add_Click({ Copy-Text (C 'txtUuidOut').Text })

(C 'btnAddServer').Add_Click({
    $name = (C 'txtServerName').Text.Trim()
    $hostName = (C 'txtServerHost').Text.Trim()
    if (-not $name -or -not $hostName) { Show-Msg 'نام و هاست سرور را وارد کن.'; return }
    if (@($script:Data.servers | Where-Object { $_.name -eq $name }).Count -gt 0) {
        Show-Msg "سرور '$name' از قبل هست."; return
    }
    $port = 443; [void][int]::TryParse((C 'txtServerPort').Text, [ref]$port)
    $script:Data.servers = @($script:Data.servers) + [pscustomobject]@{
        name = $name; host = $hostName; port = $port
        location = [string](C 'cmbLocation').SelectedItem
        created = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
    }
    Save-Data; Write-Log "gui add-server $name $hostName`:$port"
    Refresh-Lists
})

(C 'btnRemoveServer').Add_Click({
    $idx = (C 'lstServers').SelectedIndex
    if ($idx -lt 0) { Show-Msg 'اول یک سرور را از لیست انتخاب کن.'; return }
    $server = @($script:Data.servers)[$idx]
    $script:Data.servers = @($script:Data.servers | Where-Object { $_.name -ne $server.name })
    Save-Data; Write-Log "gui remove-server $($server.name)"
    Refresh-Lists
})

(C 'btnGenVless').Add_Click({
    $hostName = (C 'txtVlessHost').Text.Trim()
    if (-not $hostName) { Show-Msg 'هاست سرور را وارد کن.'; return }
    $uuid = (C 'txtVlessUuid').Text.Trim(); if (-not $uuid) { $uuid = New-Uuid; (C 'txtVlessUuid').Text = $uuid }
    $pbk = (C 'txtVlessPbk').Text.Trim(); if (-not $pbk) { $pbk = 'REPLACE_WITH_REALITY_PUBLIC_KEY' }
    $port = (C 'txtVlessPort').Text.Trim(); if (-not $port) { $port = '443' }
    $sni = (C 'txtVlessSni').Text.Trim(); if (-not $sni) { $sni = 'www.speedtest.net' }
    $sid = (C 'txtVlessSid').Text.Trim()
    $remark = [uri]::EscapeDataString((C 'txtVlessName').Text.Trim())
    if (-not $remark) { $remark = 'SecureVPN' }
    (C 'txtVlessOut').Text = "vless://$uuid@$hostName`:$port" +
        "?encryption=none&flow=xtls-rprx-vision&security=reality" +
        "&sni=$sni&fp=chrome&pbk=$pbk&sid=$sid&type=tcp&headerType=none#$remark"
    Write-Log "gui gen-vless uuid=$uuid"
    if ($pbk -eq 'REPLACE_WITH_REALITY_PUBLIC_KEY') {
        Show-Msg 'کلید عمومی REALITY سرور (pbk) را وارد کن؛ الان placeholder است.'
    }
})
(C 'btnCopyVless').Add_Click({ Copy-Text (C 'txtVlessOut').Text })

(C 'btnGenWg').Add_Click({
    $hostName = (C 'txtWgHost').Text.Trim()
    if (-not $hostName) { Show-Msg 'هاست سرور را وارد کن.'; return }
    $port = (C 'txtWgPort').Text.Trim(); if (-not $port) { $port = '51820' }
    $priv = (C 'txtWgPriv').Text.Trim(); if (-not $priv) { $priv = 'REPLACE_WITH_CLIENT_PRIVATE_KEY' }
    $serverPub = (C 'txtWgServerPub').Text.Trim(); if (-not $serverPub) { $serverPub = 'REPLACE_WITH_SERVER_PUBLIC_KEY' }
    (C 'txtWgOut').Text = @"
[Interface]
PrivateKey = $priv
Address = $((C 'txtWgAddress').Text.Trim())
DNS = $((C 'txtWgDns').Text.Trim())

[Peer]
PublicKey = $serverPub
Endpoint = $hostName`:$port
AllowedIPs = 0.0.0.0/0, ::/0
PersistentKeepalive = 25
"@
    Write-Log "gui gen-wireguard $hostName`:$port"
})
(C 'btnCopyWg').Add_Click({ Copy-Text (C 'txtWgOut').Text })

(C 'btnSub').Add_Click({
    $name = (C 'txtSubUser').Text.Trim()
    $domain = (C 'txtSubDomain').Text.Trim()
    if (-not $name -or -not $domain) { Show-Msg 'نام کاربر و دامنه ساب را وارد کن.'; return }
    $user = @($script:Data.users | Where-Object { $_.name -eq $name }) | Select-Object -First 1
    if (-not $user) { Show-Msg "کاربر '$name' پیدا نشد؛ اول در تب کاربرها بسازش."; return }
    (C 'txtSubOut').Text = "https://$domain/sub/$($user.subToken)`n" +
        "https://$domain/sub/$($user.subToken)?format=clash`n" +
        "https://$domain/sub/$($user.subToken)?format=singbox"
    Write-Log "gui sub-link $name"
})
(C 'btnCopySub').Add_Click({ Copy-Text (C 'txtSubOut').Text })

(C 'btnAddPlan').Add_Click({
    $name = (C 'txtPlanName').Text.Trim()
    $price = 0; [void][double]::TryParse((C 'txtPlanPrice').Text, [ref]$price)
    if (-not $name -or $price -le 0) { Show-Msg 'نام پلن و قیمت را وارد کن.'; return }
    $days = 30; [void][int]::TryParse((C 'txtPlanDays').Text, [ref]$days)
    $script:Data.plans = @($script:Data.plans) + [pscustomobject]@{
        name = $name; price = $price; currency = 'Toman'; days = $days; trafficGB = 0
    }
    Save-Data; Write-Log "gui add-plan $name $price"
    Refresh-Lists
})

(C 'btnAddOrder').Add_Click({
    $user = (C 'txtOrderUser').Text.Trim()
    $planName = (C 'txtOrderPlan').Text.Trim()
    if (-not $user) { Show-Msg 'نام کاربر سفارش را وارد کن.'; return }
    $amount = 0; [void][double]::TryParse((C 'txtOrderAmount').Text, [ref]$amount)
    if ($amount -le 0 -and $planName) {
        $plan = @($script:Data.plans | Where-Object { $_.name -eq $planName }) | Select-Object -First 1
        if ($plan) { $amount = [double]$plan.price }
    }
    if ($amount -le 0) { Show-Msg 'مبلغ سفارش را وارد کن.'; return }
    $order = [pscustomobject]@{
        id = (New-Uuid).Substring(0, 8); user = $user; plan = $planName
        amount = $amount; status = 'paid'
        created = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
    }
    $script:Data.orders = @($script:Data.orders) + $order
    Save-Data; Write-Log "gui add-order $($order.id) $user $amount"
    Refresh-Lists
})

(C 'btnVpsHealth').Add_Click({ (C 'txtVpsOut').Text = Invoke-AgentGui 'GET' '/api/health' $null -NoAuth })
(C 'btnVpsStatus').Add_Click({ (C 'txtVpsOut').Text = Invoke-AgentGui 'GET' '/api/status' })
(C 'btnVpsOnline').Add_Click({ (C 'txtVpsOut').Text = Invoke-AgentGui 'GET' '/api/online' })
(C 'btnVpsAddUser').Add_Click({
    $name = (C 'txtVpsName').Text.Trim()
    if (-not $name) { Show-Msg 'نام کاربر را وارد کن.'; return }
    $days = 30; [void][int]::TryParse((C 'txtVpsDays').Text, [ref]$days)
    (C 'txtVpsOut').Text = Invoke-AgentGui 'POST' '/api/online-users' @{ name = $name; days = $days }
    Write-Log "gui vps-add-user $name"
})
(C 'btnVpsConfig').Add_Click({
    $uuid = (C 'txtVpsUuid').Text.Trim()
    if (-not $uuid) { Show-Msg 'UUID کاربر را وارد کن.'; return }
    (C 'txtVpsOut').Text = Invoke-AgentGui 'GET' "/api/online-users/$([uri]::EscapeDataString($uuid))/config"
})
(C 'btnCopyVps').Add_Click({ Copy-Text (C 'txtVpsOut').Text })


# ---------- terminal tab wiring ----------
(C 'txtTermDir').Text = "Working directory: $PanelDir"
Append-Term "Secure VPN Panel terminal - real PowerShell. Type a command and press Enter.`nTry: .\panel.ps1 help`n`n"
(C 'btnTermRun').Add_Click({
    $cmd = (C 'txtTermInput').Text
    (C 'txtTermInput').Text = ''
    Invoke-Terminal $cmd
})
(C 'btnTermStop').Add_Click({
    if ($script:TermProc) {
        try { $script:TermProc.Kill() } catch { }
        Append-Term "`n[stopping...]`n"
    }
})
(C 'btnTermClear').Add_Click({ (C 'txtTermOut').Text = '' })
(C 'txtTermInput').Add_KeyDown({
    param($sender, $e)
    if ($e.Key -eq [System.Windows.Input.Key]::Return) {
        $cmd = (C 'txtTermInput').Text
        (C 'txtTermInput').Text = ''
        Invoke-Terminal $cmd
        $e.Handled = $true
    } elseif ($e.Key -eq [System.Windows.Input.Key]::Up) {
        if ($script:TermHistory.Count -gt 0 -and $script:TermHistIdx -gt 0) {
            $script:TermHistIdx--
            (C 'txtTermInput').Text = [string]$script:TermHistory[$script:TermHistIdx]
            (C 'txtTermInput').CaretIndex = (C 'txtTermInput').Text.Length
        }
        $e.Handled = $true
    } elseif ($e.Key -eq [System.Windows.Input.Key]::Down) {
        if ($script:TermHistIdx -lt ($script:TermHistory.Count - 1)) {
            $script:TermHistIdx++
            (C 'txtTermInput').Text = [string]$script:TermHistory[$script:TermHistIdx]
        } else {
            $script:TermHistIdx = $script:TermHistory.Count
            (C 'txtTermInput').Text = ''
        }
        $e.Handled = $true
    }
})
(C 'btnQHelp').Add_Click({ Invoke-Terminal '.\panel.ps1 help' })
(C 'btnQDashboard').Add_Click({ Invoke-Terminal '.\panel.ps1 dashboard' })
(C 'btnQUsers').Add_Click({ Invoke-Terminal '.\panel.ps1 list-users' })
(C 'btnQUuid').Add_Click({ Invoke-Terminal '.\panel.ps1 gen-uuid' })
(C 'btnQVless').Add_Click({
    (C 'txtTermInput').Text = '.\panel.ps1 gen-vless -HostName vpn.example.com -PublicKey <pbk> -Name Ali'
    (C 'txtTermInput').Focus() | Out-Null
})
(C 'btnQVps').Add_Click({
    (C 'txtTermInput').Text = '.\panel.ps1 vps-status -Url https://agent.example.com'
    (C 'txtTermInput').Focus() | Out-Null
})


# ---------- v2.4.0: Cloudflare 50 / NetworkHome / 35 tunnels / auto-update ----------
$script:TunnelModels35 = @(
    'VLESS+REALITY (default)',
    'VLESS+WS+TLS',
    'VLESS+gRPC',
    'VLESS+XHTTP',
    'VLESS+HTTPUpgrade',
    'VLESS+QUIC',
    'VMess+WS+TLS',
    'VMess+gRPC',
    'Trojan+TLS',
    'Trojan+WS',
    'Shadowsocks 2022',
    'Shadowsocks+plugin',
    'Hysteria2',
    'TUIC v5',
    'WireGuard',
    'AmneziaWG',
    'OpenVPN UDP',
    'OpenVPN TCP 443',
    'IKEv2/IPsec',
    'L2TP/IPsec',
    'SSTP',
    'SSH SOCKS5',
    'SSH local forward',
    'SSH remote forward',
    'wstunnel WS',
    'FRP reverse',
    'Cloudflare Tunnel',
    'Cloudflare Worker VLESS-WS',
    'Xray KCP',
    'Xray mKCP+seed',
    'DNS tunnel (iodine)',
    'ICMP tunnel',
    'NaiveProxy',
    'Juicity',
    'ShadowTLS'
)
$script:CfUsers = @()
$script:ProxyProc = $null
function New-Cf50Users([string]$HostName,[string]$Loc) {
    $exp = (Get-Date).AddDays(90).ToString('yyyy-MM-dd'); $out = @()
    foreach ($i in 1..50) {
        $uuid = [guid]::NewGuid().ToString(); $token = [guid]::NewGuid().ToString('N')
        $link = "vless://$uuid@$HostName`:443?encryption=none&security=tls&sni=$HostName&type=ws&host=$HostName&path=%2Fvless%2F$uuid#" + [uri]::EscapeDataString("$Loc user$i 90d unlimited")
        $out += [pscustomobject]@{ name="user$i"; uuid=$uuid; token=$token; expires=$exp; traffic='unlimited'; location=$Loc; link=$link; sub="https://$HostName/sub/$token" }
    }
    return $out
}
function Show-CfUsers {
    (C 'txtCfOut').Text = ($script:CfUsers | ForEach-Object { "$($_.name) | exp $($_.expires) | $($_.link)`n  sub: $($_.sub)" }) -join "`n"
}
function Build-CfWorkerCode {
    $json = $script:CfUsers | ConvertTo-Json -Compress
    return @"
const USERS=$json;
function alive(u){return u&&(!u.expires||new Date(u.expires)>new Date())}
function link(host,u){return "vless://"+u.uuid+"@"+host+":443?encryption=none&security=tls&sni="+host+"&type=ws&host="+host+"&path="+encodeURIComponent("/vless/"+u.uuid)+"#"+encodeURIComponent((u.location||"Cloudflare")+" "+u.name+" 90d unlimited")}
addEventListener('fetch',e=>{e.respondWith(handle(e.request))});
async function handle(req){const url=new URL(req.url),host=url.hostname;
 const json=(o,s=200)=>new Response(JSON.stringify(o,null,2),{status:s,headers:{'content-type':'application/json','cache-control':'no-store'}});
 if(url.pathname==='/health')return json({ok:true,version:'2.4.0',users:USERS.length,alive:USERS.filter(alive).length,protocol:'vless'});
 let m=url.pathname.match(/^\/sub\/([A-Za-z0-9_-]+)$/);
 if(m){const u=USERS.find(x=>x.token===m[1]);if(!alive(u))return json({error:'unknown or expired'},404);
  return new Response(btoa(link(host,u)),{headers:{'content-type':'text/plain','cache-control':'no-store','profile-title':'Secure VPN Panel '+u.name}});}
 m=url.pathname.match(/^\/config\/([0-9a-fA-F-]{36})$/);
 if(m){const u=USERS.find(x=>x.uuid===m[1]);if(!alive(u))return json({error:'unknown or expired'},404);
  return json({name:u.name,uuid:u.uuid,expires:u.expires,traffic:'unlimited',location:u.location,protocol:'vless',link:link(host,u)});}
 return json({service:'secure-vpn-panel-worker',version:'2.4.0',endpoints:['/health','/sub/<token>','/config/<uuid>']});}
"@
}
function Invoke-CfBuild {
    $token = (C 'pwdCfToken').Password; $acct = (C 'txtCfAccount').Text.Trim(); $name = (C 'txtCfName').Text.Trim()
    if (-not $name) { $name = 'svp-50users' }
    $script:CfUsers = New-Cf50Users "$name.workers.dev" (C 'txtCfLoc').Text.Trim()
    if (-not $token -or -not $acct) { Show-CfUsers; (C 'txtCfOut').Text += "`n`nتوکن یا Account ID وارد نشده؛ فقط ۵۰ کانفیگ ساخته شد، آپلود انجام نشد."; return }
    try {
        $headers = @{ Authorization = "Bearer $token" }
        $code = Build-CfWorkerCode
        Invoke-RestMethod -Method Put -Uri "https://api.cloudflare.com/client/v4/accounts/$acct/workers/scripts/$name" -Headers $headers -ContentType 'application/javascript' -Body $code | Out-Null
        try { Invoke-RestMethod -Method Post -Uri "https://api.cloudflare.com/client/v4/accounts/$acct/workers/scripts/$name/subdomain" -Headers $headers -ContentType 'application/json' -Body '{"enabled":true}' | Out-Null } catch { }
        $sub = ''
        try { $sub = (Invoke-RestMethod -Method Get -Uri "https://api.cloudflare.com/client/v4/accounts/$acct/workers/subdomain" -Headers $headers).result.subdomain } catch { }
        if ($sub) { $script:CfUsers = New-Cf50Users "$name.$sub.workers.dev" (C 'txtCfLoc').Text.Trim()
            $code = Build-CfWorkerCode
            Invoke-RestMethod -Method Put -Uri "https://api.cloudflare.com/client/v4/accounts/$acct/workers/scripts/$name" -Headers $headers -ContentType 'application/javascript' -Body $code | Out-Null }
        Show-CfUsers
        (C 'txtCfOut').Text = "✅ Worker ساخته شد: https://$name.$sub.workers.dev/health`n" + (C 'txtCfOut').Text
        Write-Log 'cloudflare worker built (50 users)'
    } catch { (C 'txtCfOut').Text = "خطای کلادفلر: $($_.Exception.Message)`nتوکن باید مجوز Workers Scripts Edit داشته باشد." }
}
function New-NetworkHome {
    $hostName = (C 'txtNhHost').Text.Trim(); if (-not $hostName) { $hostName = 'home.example.com' }
    $uuid = [guid]::NewGuid().ToString()
    $cfg = [ordered]@{ log=@{loglevel='warning'}; inbounds=@(@{port=10808;listen='127.0.0.1';protocol='socks';settings=@{udp=$true}});
      outbounds=@(@{protocol='vless';tag='proxy';settings=@{vnext=@(@{address=$hostName;port=443;users=@(@{id=$uuid;encryption='none';flow='xtls-rprx-vision'})})};
        streamSettings=@{network='tcp';security='reality';realitySettings=@{serverName='www.speedtest.net';fingerprint='chrome';publicKey='REPLACE_WITH_REALITY_PBK';shortId=''}}};
        @{protocol='freedom';tag='direct'});
      routing=@{domainStrategy='IPIfNonMatch';rules=@(
        @{type='field';outboundTag='direct';domain=@('domain:ir','geosite:category-ir','domain:shaparak.ir')},
        @{type='field';outboundTag='direct';ip=@('geoip:ir','geoip:private','192.168.0.0/16','10.0.0.0/8','172.16.0.0/12')},
        @{type='field';outboundTag='proxy';network='tcp,udp'})} }
    $path = Join-Path $DataDir 'networkhome.json'
    ($cfg | ConvertTo-Json -Depth 10) | Set-Content -Path $path -Encoding UTF8
    (C 'txtNhOut').Text = "🏠 NetworkHome instant tunnel (auto best: $($script:TunnelModels35[0]))`n" +
      "vless://$uuid@$hostName`:443?encryption=none&security=reality&sni=www.speedtest.net&fp=chrome&type=tcp&flow=xtls-rprx-vision#NetworkHome`n" +
      "LAN + national-net direct: .ir/banking/geoip:ir/private; rest via VLESS.`nXray config: $path`nLocal SOCKS: 127.0.0.1:10808"
    Write-Log 'networkhome generated'
}
function Test-AutoUpdate([switch]$Silent) {
    try {
        $remote = Invoke-RestMethod -Uri 'https://raw.githubusercontent.com/amirhazbavi14/secure-vpn-panel/main/panel-gui.ps1' -TimeoutSec 8
        if ($remote -match "\`$PanelVersion = '([0-9.]+)'") {
            $rv = [version]$Matches[1]; $lv = [version]$PanelVersion
            if ($rv -gt $lv) {
                $ans = [System.Windows.MessageBox]::Show("نسخه جدید $rv آماده است (فعلی $lv). الان آپدیت کنم؟",'آپدیت خودکار','YesNo')
                if ($ans -eq 'Yes') { git -C $PSScriptRoot pull --ff-only; [System.Windows.MessageBox]::Show('آپدیت شد؛ برنامه را ببند و دوباره باز کن.') }
                return
            }
        }
        if (-not $Silent) { [System.Windows.MessageBox]::Show("آخرین نسخه را داری: v$PanelVersion") }
    } catch { if (-not $Silent) { [System.Windows.MessageBox]::Show("بررسی آپدیت نشد: $($_.Exception.Message)") } }
}
foreach ($m in $script:TunnelModels35) { [void](C 'lstTun35').Items.Add($m) }
(C 'lstTun35').SelectedIndex = 0
(C 'btnCfBuild').Add_Click({ Invoke-CfBuild })
(C 'btnCfGenOnly').Add_Click({ $script:CfUsers = New-Cf50Users ((C 'txtCfName').Text.Trim() + '.workers.dev') (C 'txtCfLoc').Text.Trim(); Show-CfUsers })
(C 'btnCfCopy').Add_Click({ Copy-Text (($script:CfUsers | ForEach-Object { $_.link }) -join "`n") })
(C 'btnCfExport').Add_Click({ $f = Join-Path $DataDir 'cloudflare-50users.json'; ($script:CfUsers | ConvertTo-Json -Depth 5) | Set-Content $f -Encoding UTF8; (C 'txtCfOut').Text = "ذخیره شد: $f" })
(C 'btnNhInstant').Add_Click({ New-NetworkHome })
(C 'btnNhCopy').Add_Click({ Copy-Text (C 'txtNhOut').Text })
(C 'btnUpdate').Add_Click({ Test-AutoUpdate })
(C 'btnProxyRun').Add_Click({
    $xray = Get-Command xray -ErrorAction SilentlyContinue
    if (-not $xray) { (C 'txtNhOut').Text = "Xray روی این سیستم نیست. از https://github.com/XTLS/Xray-core/releases دانلودش کن و xray.exe را کنار پنل یا در PATH بگذار، بعد دوباره بزن."; return }
    New-NetworkHome
    $script:ProxyProc = Start-Process -FilePath $xray.Source -ArgumentList @('run','-c',(Join-Path $DataDir 'networkhome.json')) -PassThru -WindowStyle Hidden
    (C 'txtNhOut').Text += "`n▶ پروکسی اجرا شد (PID $($script:ProxyProc.Id)) — SOCKS 127.0.0.1:10808"
})
(C 'btnProxyStop').Add_Click({ if ($script:ProxyProc) { Stop-Process -Id $script:ProxyProc.Id -Force -ErrorAction SilentlyContinue; $script:ProxyProc = $null; (C 'txtNhOut').Text += "`n⏹ پروکسی متوقف شد." } })
(C 'btnTunAuto').Add_Click({
    (C 'lstTun35').SelectedIndex = 0
    (C 'txtTunOut').Text = "🤖 مدل خودکار انتخاب شد: $($script:TunnelModels35[0])`nپروتکل پیش‌فرض: VLESS | SNI: www.speedtest.net`nنت ملی: .ir و بانک‌ها مستقیم، بقیه از تانل.`nهمه ۳۵ مدل:`n" + (($script:TunnelModels35 | ForEach-Object { "- $_" }) -join "`n")
})
(C 'lstTun35').Add_SelectionChanged({
    $m = [string](C 'lstTun35').SelectedItem
    (C 'txtTunOut').Text = "مدل: $m`nقالب ساخت در docs/tunnels.md و docs/networkhome.md است؛ برای ساخت لحظه‌ای از تب NetworkHome یا کلادفلر استفاده کن. پیش‌فرض پنل همیشه VLESS است."
})
(C 'btnTunCopy').Add_Click({ Copy-Text (C 'txtTunOut').Text })
(C 'btnVpsPull').Add_Click({
    $h = Invoke-AgentGui 'GET' '/api/health' $null -NoAuth
    $st = Invoke-AgentGui 'GET' '/api/status'
    $on = Invoke-AgentGui 'GET' '/api/online'
    $us = Invoke-AgentGui 'GET' '/api/online-users'
    (C 'txtVpsOut').Text = "HEALTH:`n$h`n`nSTATUS:`n$st`n`nONLINE:`n$on`n`nUSERS:`n$us"
})


Refresh-Lists
Refresh-Logs
Test-AutoUpdate -Silent
Write-Log 'gui started'
[void]$script:Window.ShowDialog()

#requires -Version 5.1
param([switch]$Force)
$ErrorActionPreference = 'Stop'
$base = Join-Path $env:LOCALAPPDATA 'nCoreActivityCheck'
$data = Join-Path $base 'Data'
$statePath = Join-Path $data 'state.json'
$credentialPath = Join-Path $data 'credential.json'
$logPath = Join-Path $base 'activity.log'
$loginUrl = [Uri]'https://ncore.pro/login.php'
$homeUrl = [Uri]'https://ncore.pro/torrents.php'
$indexUrl = [Uri]'https://ncore.pro/index.php'
New-Item -ItemType Directory -Force -Path $data | Out-Null
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

function Write-Log([string]$message) {
    Add-Content -LiteralPath $logPath -Value ("{0:u} {1}" -f [DateTime]::UtcNow,$message) -Encoding UTF8
}
function Notify([string]$title,[string]$message) {
    try {
        Add-Type -AssemblyName System.Windows.Forms
        Add-Type -AssemblyName System.Drawing
        $icon = New-Object System.Windows.Forms.NotifyIcon
        $icon.Icon = [System.Drawing.SystemIcons]::Information
        $icon.Visible = $true
        $icon.BalloonTipTitle = $title
        $icon.BalloonTipText = $message
        $icon.ShowBalloonTip(10000)
        Start-Sleep -Seconds 10
        $icon.Dispose()
    } catch { Write-Log 'A Windows értesítés megjelenítése nem sikerült.' }
}
function Open-ManualPage([string]$reason) {
    Write-Log $reason
    Notify 'nCore kézi belépés szükséges' 'Az automatikus belépés biztonságosan nem folytatható. Megnyitom az nCore belépési oldalát; jelentkezz be kézzel, majd használd a visszaigazoló parancsikont.'
    try { Start-Process $loginUrl.AbsoluteUri } catch { Write-Log 'A böngésző megnyitása nem sikerült.' }
}
function Invoke-NcoreRequest([Uri]$uri,[string]$method,[string]$body,[Net.CookieContainer]$cookies) {
    if ($uri.Scheme -ne 'https' -or $uri.Host -ne 'ncore.pro') { throw 'Eltérő célállomás; kérés leállítva.' }
    $request = [Net.HttpWebRequest]::Create($uri)
    $request.Method = $method
    $request.CookieContainer = $cookies
    $request.AllowAutoRedirect = $false
    $request.Timeout = 30000
    $request.ReadWriteTimeout = 30000
    $request.UserAgent = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) WindowsPowerShell nCoreActivityCheck'
    if ($method -eq 'POST') {
        $bytes = [Text.Encoding]::UTF8.GetBytes($body)
        $request.ContentType = 'application/x-www-form-urlencoded'
        $request.ContentLength = $bytes.Length
        $stream = $request.GetRequestStream()
        try { $stream.Write($bytes,0,$bytes.Length) } finally { $stream.Dispose() }
    }
    $response = $null
    try { $response = $request.GetResponse() }
    catch [Net.WebException] { $response = $_.Exception.Response; if (-not $response) { throw } }
    try {
        $reader = New-Object IO.StreamReader($response.GetResponseStream())
        try { $html = $reader.ReadToEnd() } finally { $reader.Dispose() }
        return [pscustomobject]@{
            Status = [int]$response.StatusCode
            Html = $html
            Uri = [Uri]$response.ResponseUri
            Location = [string]$response.Headers['Location']
        }
    } finally { $response.Dispose() }
}
function Get-NcorePage([Uri]$uri,[Net.CookieContainer]$cookies) {
    for ($i=0; $i -lt 4; $i++) {
        $result = Invoke-NcoreRequest $uri 'GET' '' $cookies
        if ($result.Status -notin @(301,302,303,307,308)) { return $result }
        if (-not $result.Location) { return $result }
        $next = [Uri]::new($uri,$result.Location)
        if ($next.Scheme -ne 'https' -or $next.Host -ne 'ncore.pro') { throw 'Az oldal másik címre irányítana; kérés leállítva.' }
        $uri = $next
    }
    throw 'Túl sok átirányítás.'
}
function Get-Attribute([string]$tag,[string]$name) {
    $pattern = '(?is)(?:^|\s)' + [regex]::Escape($name) + '\s*=\s*(?:"([^"]*)"|''([^'']*)''|([^\s>]+))'
    $m = [regex]::Match($tag,$pattern)
    if (-not $m.Success) { return $null }
    foreach ($i in 1,2,3) { if ($m.Groups[$i].Success) { return [Net.WebUtility]::HtmlDecode($m.Groups[$i].Value) } }
    return $null
}
function Save-Success([string]$evidence) {
    $now = [DateTime]::UtcNow
    [ordered]@{ LastConfirmedSuccessUtc = $now.ToString('o'); Confirmation = $evidence } |
        ConvertTo-Json | Set-Content -LiteralPath $statePath -Encoding UTF8
    Write-Log 'Az nCore belépést sikerjelző profilhivatkozás igazolta; a következő napi ellenőrzés időzítve.'
    Notify 'nCore belépés sikeres' 'Az nCore belépését az oldal profilhivatkozása igazolta. A következő ellenőrzés 24 óra múlva esedékes.'
}

$now = [DateTime]::UtcNow
$state = $null
$last = $null
$lastAttempt = $null
if (Test-Path -LiteralPath $statePath) {
    try {
        $state = Get-Content -LiteralPath $statePath -Raw | ConvertFrom-Json
        if ($state.LastConfirmedSuccessUtc) { $last = [DateTime]::Parse($state.LastConfirmedSuccessUtc).ToUniversalTime() }
        if ($state.LastAttemptUtc) { $lastAttempt = [DateTime]::Parse($state.LastAttemptUtc).ToUniversalTime() }
    }
    catch { Write-Log 'A státuszfájl nem olvasható; ellenőrzés szükséges.'; $state = $null }
}
if (-not $Force -and $last -and ($now - $last).TotalHours -lt 24) { exit 0 }
if (-not $Force -and $lastAttempt -and ($now - $lastAttempt).TotalHours -lt 24) { exit 0 }
if (-not (Test-Path -LiteralPath $credentialPath)) { Open-ManualPage 'Nincs tárolt DPAPI-hitelesítő adat; kézi belépés szükséges.'; exit 0 }

try {
    $stored = Get-Content -LiteralPath $credentialPath -Raw | ConvertFrom-Json
    $username = [string]$stored.Username
    $securePassword = ConvertTo-SecureString -String ([string]$stored.PasswordDpapi)
    if (-not $username -or $securePassword.Length -eq 0) { throw 'Hiányos hitelesítő adat.' }
} catch { Open-ManualPage 'A DPAPI-hitelesítő adat nem olvasható ebben a Windows-fiókban; kézi belépés szükséges.'; exit 0 }

$attemptState = [ordered]@{}
if ($state) { foreach ($property in $state.PSObject.Properties) { $attemptState[$property.Name] = $property.Value } }
$attemptState['LastAttemptUtc'] = [DateTime]::UtcNow.ToString('o')
$attemptState | ConvertTo-Json | Set-Content -LiteralPath $statePath -Encoding UTF8
Write-Log 'Esedékes automatikus belépési próbálkozás indult.'

$cookies = New-Object Net.CookieContainer
try {
    $page = Get-NcorePage $loginUrl $cookies
    Write-Log ("Belépési oldal: HTTP {0}, útvonal={1}, válaszhossz={2}." -f $page.Status,$page.Uri.AbsolutePath,$page.Html.Length)
    if ($page.Status -ne 200 -or $page.Uri.Host -ne 'ncore.pro') { Open-ManualPage ("A bejelentkezési oldal HTTP állapota: {0}." -f $page.Status); exit 0 }
    # The login page also contains a separate registration form with CAPTCHA; only
    # browser-wide anti-bot/challenge markers are checked before locating the login form.
    if ($page.Html -match '(?i)cf-chl-|challenge-platform|__cf_chl_tk|cf-turnstile|checking your browser|biztonsági ellenőrzés') {
        Open-ManualPage 'Az oldal CAPTCHA-t vagy biztonsági ellenőrzést mutatott; automatikus beküldés nélkül kézi belépés szükséges.'
        exit 0
    }

    $form = $null
    foreach ($candidate in [regex]::Matches($page.Html,'(?is)<form\b[^>]*>.*?</form>')) {
        $openTag = [regex]::Match($candidate.Value,'(?is)^<form\b[^>]*>').Value
        if ((Get-Attribute $openTag 'id') -match '^login') { $form = $candidate.Value; break }
    }
    if (-not $form) { Open-ManualPage 'A várt nCore belépési űrlap nem található; az oldal megváltozhatott.'; exit 0 }
    if ($form -match '(?i)captcha|recaptcha|turnstile|challenge|biztonsági ellenőrzés') { Open-ManualPage 'A belépési űrlap biztonsági ellenőrzést tartalmaz; kézi belépés szükséges.'; exit 0 }

    $formOpen = [regex]::Match($form,'(?is)^<form\b[^>]*>').Value
    if ((Get-Attribute $formOpen 'method') -and (Get-Attribute $formOpen 'method') -notmatch '^(?i:post)$') { Open-ManualPage 'A belépési űrlap nem POST módszert használ; kézi belépés szükséges.'; exit 0 }
    $action = Get-Attribute $formOpen 'action'
    if (-not $action) { $action = $page.Uri.AbsoluteUri }
    $postUri = [Uri]::new($page.Uri,$action)
    if ($postUri.Scheme -ne 'https' -or $postUri.Host -ne 'ncore.pro') { Open-ManualPage 'A belépési űrlap célcíme eltér az ncore.pro címtől; kérés leállítva.'; exit 0 }
    $inputFields = @{}
    foreach ($tagMatch in [regex]::Matches($form,'(?is)<input\b[^>]*>')) {
        $tag = $tagMatch.Value
        $name = Get-Attribute $tag 'name'
        if (-not $name) { continue }
        $type = [string](Get-Attribute $tag 'type')
        $value = [string](Get-Attribute $tag 'value')
        if (-not $inputFields.ContainsKey($name)) { $inputFields[$name] = [pscustomobject]@{Type=$type;Value=$value} }
    }
    if (-not $inputFields.ContainsKey('nev') -or -not $inputFields.ContainsKey('pass') -or $inputFields['pass'].Type -ne 'password') {
        Open-ManualPage 'A belépési űrlap mezői eltérnek a frissen ellenőrzött nCore formátumtól; kézi belépés szükséges.'; exit 0
    }
    # These hidden submission fields are documented by nCore integrations; use the
    # live form's values when present and only supply their documented defaults if absent.
    foreach ($pair in @(@('submitted','1'),@('set_lang','hu'),@('ne_leptessen_ki','1'))) {
        if (-not $inputFields.ContainsKey($pair[0])) { $inputFields[$pair[0]] = [pscustomobject]@{Type='hidden';Value=$pair[1]} }
    }
    Write-Log ("Belépési űrlap ellenőrizve; mezőnevek={0}; célútvonal={1}." -f ([string]::Join(',',@($inputFields.Keys | Sort-Object))),$postUri.AbsolutePath)

    $bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($securePassword)
    try { $plainPassword = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr) }
    finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr) }
    $parts = New-Object 'System.Collections.Generic.List[string]'
    foreach ($key in $inputFields.Keys) {
        if ($inputFields[$key].Type -eq 'hidden' -and $key -notin @('nev','pass')) {
            $parts.Add(([Uri]::EscapeDataString([string]$key) + '=' + [Uri]::EscapeDataString([string]$inputFields[$key].Value)))
        }
    }
    foreach ($pair in @(@('submitted','1'),@('set_lang','hu'),@('ne_leptessen_ki','1'))) {
        if (-not $inputFields.ContainsKey($pair[0]) -or $inputFields[$pair[0]].Type -ne 'hidden') {
            $parts.Add(([Uri]::EscapeDataString($pair[0]) + '=' + [Uri]::EscapeDataString($pair[1])))
        }
    }
    $parts.Add('nev=' + [Uri]::EscapeDataString($username))
    $parts.Add('pass=' + [Uri]::EscapeDataString($plainPassword))
    $body = [string]::Join('&',$parts.ToArray())
    $plainPassword = $null
    $post = Invoke-NcoreRequest $postUri 'POST' $body $cookies
    $body = $null
    $postError = $post.Html -match '(?is)<div\b[^>]*id\s*=\s*["'']hibauzenet["'']'
    $redirectPath = ''
    if ($post.Location) { try { $redirectPath = ([Uri]::new($postUri,$post.Location)).AbsolutePath } catch { $redirectPath = '(érvénytelen)' } }
    Write-Log ("Belépési válasz: HTTP {0}, átirányítás={1}, hibajelzés={2}, válaszhossz={3}." -f $post.Status,$redirectPath,$postError,$post.Html.Length)
    if ($postError) { Open-ManualPage 'Az nCore a beküldött belépést hibásnak jelezte; ellenőrizd a hitelesítő adatokat.'; exit 0 }
    if ($post.Status -in @(301,302,303,307,308) -and $post.Location) {
        $redirect = [Uri]::new($postUri,$post.Location)
        if ($redirect.Scheme -ne 'https' -or $redirect.Host -ne 'ncore.pro') { Open-ManualPage 'A belépés utáni átirányítás eltérő címre mutatott; további kérés leállítva.'; exit 0 }
    } elseif ($post.Status -ge 400 -or $post.Html -match '(?i)cf-chl-|challenge-platform|captcha|recaptcha|turnstile') {
        Open-ManualPage ("A belépési kérés HTTP állapota {0}, vagy biztonsági ellenőrzés jelent meg." -f $post.Status); exit 0
    }

    $check = Get-NcorePage $homeUrl $cookies
    $profileLinkFound = $check.Html -match '(?is)<a\b[^>]*href\s*=\s*["''][^"'']*profile\.php'
    $loginErrorFound = $check.Html -match '(?is)<div\b[^>]*id\s*=\s*["'']hibauzenet["'']'
    $challengeFound = $check.Html -match '(?i)cf-chl-|challenge-platform|__cf_chl_tk|cf-turnstile|checking your browser|biztonsági ellenőrzés'
    Write-Log ("Sikerellenőrzés: HTTP {0}, útvonal={1}, profilhivatkozás={2}, hibajelzés={3}, biztonsági jel={4}, válaszhossz={5}." -f $check.Status,$check.Uri.AbsolutePath,$profileLinkFound,$loginErrorFound,$challengeFound,$check.Html.Length)
    if (-not $profileLinkFound) {
        $indexCheck = Get-NcorePage $indexUrl $cookies
        $indexProfileLinkFound = $indexCheck.Html -match '(?is)<a\b[^>]*href\s*=\s*["''][^"'']*profile\.php'
        Write-Log ("Tartalék sikerellenőrzés: HTTP {0}, útvonal={1}, profilhivatkozás={2}." -f $indexCheck.Status,$indexCheck.Uri.AbsolutePath,$indexProfileLinkFound)
        if ($indexProfileLinkFound) { $check = $indexCheck; $profileLinkFound = $true }
    }
    if ($check.Status -eq 200 -and $profileLinkFound) {
        Save-Success 'Verified by profile.php link on index.php'
        exit 0
    }
    if ($loginErrorFound) {
        Open-ManualPage 'Az nCore bejelentkezési hibajelzést adott; ellenőrizd a jelszót vagy a fiók állapotát.'; exit 0
    }
    Open-ManualPage 'A profilhivatkozásos sikerellenőrzés nem igazolta a belépést; a dátumot nem frissítettem.'
} catch {
    $body = $null; $plainPassword = $null
    Open-ManualPage 'Hálózati vagy oldalhiba történt; a hitelesítő adat nem került naplóba, a siker dátuma nem változott.'
}

# nCore Activity Check (English)

[Magyar dokumentáció](README.md)

A Windows 11 PowerShell package that helps keep an nCore account active. When due, it attempts to sign in to `https://ncore.pro` and records success only after finding the account profile link on an nCore page. If the site has changed, rejects the login, or presents a security check, it notifies you and switches to manual sign-in.

## Features

- 24-hour check interval.
- Runs at every user logon (including after restart), daily, and when returning from sleep/hibernation; after a failed due attempt, it retries at most once every 24 hours.
- Password stored using Windows DPAPI `CurrentUser` protection.
- Sign-in verification by looking for the profile link on an nCore content page.
- Windows notifications and logging; passwords and form values are not written to the log.
- A hidden launcher runs scheduled checks without flashing a PowerShell console.
- Does not bypass CAPTCHA, Cloudflare checks, or other security controls.
- `.cmd` launchers for install, uninstall, password update, run now, and manual success confirmation.

## Requirements

- Windows 11
- Windows PowerShell 5.1
- An interactive Windows user session for notifications and opening the browser

## Installation

1. Download or clone this repository to a permanent folder.
2. Run `Install.cmd`.
3. Enter your nCore username and password. The password is entered as a hidden prompt and stored under `%LOCALAPPDATA%\nCoreActivityCheck\Data` using Windows DPAPI `CurrentUser` protection.
4. The installer creates a scheduled task and desktop shortcuts, then starts an immediate sign-in attempt.

The `.cmd` launchers use a temporary `ExecutionPolicy Bypass` only for the PowerShell process they start; they do not change the machine's execution policy.

## Usage

- `Install.cmd` – install or update, then immediately try to sign in. During an update, leave the credential prompts blank to keep the previously stored credentials.
- `Update-Password.cmd` – update the locally DPAPI-protected password. Change the password on the website separately.
- `Run-Now.cmd` – force an immediate check, regardless of the 24-hour interval.
- `Confirm-Success.cmd` – use only after a successful manual sign-in to record your confirmation.
- `Uninstall.cmd` – remove the scheduled task and desktop shortcuts. The log and encrypted data are retained.

## Behavior and limitations

The package uses the normal nCore login form over HTTPS. It sends credentials only to `ncore.pro` and stops if a redirect would send them to a different host. It does not infer success from the form submission response: it makes a separate request to a signed-in page and looks for the profile link.

nCore may change its form, reject direct HTTP sign-in, or present a CAPTCHA/security check. The program does not attempt to bypass those controls. It notifies you, opens the login page, and leaves the last-success date unchanged. After signing in manually, run `Confirm-Success.cmd`.

The program does not select nCore's “Reduced security” option, which may store sensitive data in a browser cookie. DPAPI-protected data is tied to the Windows user account that installed the package.

Log: `%LOCALAPPDATA%\nCoreActivityCheck\activity.log`.

## Disclaimer and contact

This is an unofficial community project and is not affiliated with nCore. The software is provided “as is,” without warranties of any kind, express or implied. Review the code before use and follow nCore's rules. See [LICENSE](LICENSE) for the license terms.

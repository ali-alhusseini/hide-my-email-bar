# Hide My Email Bar

A tiny macOS menu bar app that shows your iCloud **Hide My Email** addresses, with instant search and one-click copy.

Built with SwiftUI. Runs on macOS 14 and later, and uses Apple's Liquid Glass design on macOS 26.

## Features

- **Lives in the menu bar.** No Dock icon, no main window.
- **Search** across address, label and note as you type.
- **Copy** with one click on a row, or press <kbd>Return</kbd> to copy the top result.
- **Keyboard friendly.** <kbd>↑</kbd> and <kbd>↓</kbd> pick an address, <kbd>Return</kbd> copies it, <kbd>Esc</kbd> clears the search.
- **Hide inactive addresses** with one click in the **⋯** menu.
- **Launch at login**, also from the **⋯** menu.
- **Offline cache.** The last list you loaded stays visible even after your session expires.
- **Longer sessions.** When iCloud renews your session cookies, the app saves the new ones.
- **Liquid Glass UI.** Glass search field, merged glass toolbar buttons, glass copy buttons and a tinted "Copied" toast on macOS 26, with a frosted-material look on macOS 14 and 15.

## Requirements

- macOS 14 or later to run
- Xcode 26 or later to build (it needs the macOS 26 SDK for Liquid Glass)
- An iCloud+ subscription with Hide My Email

## Getting started

```bash
git clone https://github.com/ali-alhusseini/hide-my-email-bar.git
open hide-my-email-bar/HideMyEmailBar.xcodeproj
```

Press <kbd>⌘R</kbd> in Xcode. An envelope icon appears in the menu bar. Click it, choose **Sign In…**, and sign in to iCloud.com in the window that opens. Tick **Keep me signed in** so the session lasts longer.

## How it works

Apple doesn't offer a public API for Hide My Email, so the app uses the same private endpoints that [www.icloud.com](https://www.icloud.com) uses:

1. You sign in on Apple's own iCloud.com page, shown inside the app. The app never sees your password.
2. Once signed in, the app saves only the iCloud session cookies, in your login **Keychain**. When iCloud sends renewed cookies, it replaces the saved ones.
3. It validates the session (`setup.icloud.com/setup/ws/1/validate`) to find the Hide My Email service, then loads your addresses from `…/v2/hme/list`.
4. The address list (no credentials) is cached in the app's sandbox container under Application Support.

**Sign Out** in the **⋯** menu deletes the Keychain entry and the cache.

### Project layout

All source files are in the `HideMyEmailBar/` folder.

| File | Purpose |
| --- | --- |
| `HideMyEmailBarApp.swift` | App entry point: the menu bar popover |
| `ContentView.swift` | Popover UI: search, list, Liquid Glass controls |
| `GlassCompat.swift` | Liquid Glass on macOS 26, material fallback on macOS 14 and 15 |
| `SignInView.swift` | Sign-in window with embedded iCloud.com that captures the session cookies |
| `ICloudClient.swift` | Calls to iCloud's private endpoints |
| `AliasStore.swift` | App state, refresh, copy and offline cache |
| `CookieVault.swift` | Reads and writes the session cookies in the Keychain |
| `Models.swift` | Alias model and errors |

## Troubleshooting

If the list doesn't load, the popover shows the error. For more detail, read the app's logs. They include request status codes but never cookie values or response contents.

```bash
log show --last 10m --predicate 'subsystem == "local.hidemyemailbar"' --style compact
```

- **"Session expired".** Sign in again from the popover.
- **Unexpected response or decoding error.** Apple probably changed the private API. Check `ICloudClient.swift`, especially `clientBuildNumber` and the endpoint paths.

## Disclaimer

This project is not affiliated with or endorsed by Apple. It relies on undocumented iCloud endpoints that may change or stop working at any time. It isn't suitable for the Mac App Store. Use it at your own risk.


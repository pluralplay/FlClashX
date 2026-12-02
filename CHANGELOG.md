# Changelog

## v0.5.10 (2026-12-02)

**Features**

- **proxies** The card of the proxy in use has a thin outline, so it stands out in a long list (ae45845)

**Bug Fixes**

- **linux** After a deb upgrade from 0.4 the install directory belongs to root again, so the Helper installs and TUN turns on — thanks to Samriel (1af2def)
- **linux** On Linux with the proprietary NVIDIA driver the window shows the whole interface again instead of a corner of it — thanks to Samriel (b141b04)

## v0.5.9 (2026-11-30)

**Features**

- Intel Macs on macOS 11.3 Big Sur get their own legacy DMG (df60723)
- **providers** Updating a subscription also picks up changed rule sets right away (7438a79)
- **subscription** Subscriptions download over HTTP/2 when the server supports it (1226534)
- **android** A 1x1 home screen widget turns the VPN on and off and shows its state (324c290)

**Bug Fixes**

- **headers** The app colour no longer changes to the system accent when switching to a profile that does not set one (107803f)
- **linux** On Linux the Core started by the Helper reaches the app again instead of failing with EACCES, so the VPN turns on — thanks to libmur-dev (36baa22)

## v0.5.8 (2026-11-18)

**Features**

- **tray** The tray menu has a Restart item again (df1c1fc)
- **headers** flclashx-special: simple hides the fine settings, leaving the dashboard, proxies, profiles, logs and the basic settings (d10a072)
- **headers** flclashx-special: onlytun keeps the system proxy off and out of the tray and hotkeys; noglobal frees its hotkey and gives Global back on a profile without it (b9ce19f)
- **headers** An Android TV identifies itself to the panel as AndroidTV, in x-device-os and the User-Agent (fb0e2bf)

**Bug Fixes**

- **settings** The filter presets and the excluded domains no longer show Chinese text, stored ones included (a9c3fb8)
- **dashboard** A status card removed from the dashboard stays removed and no longer flashes at startup under denywidgets (dac14fd)
- **dashboard** The service list checks every enabled service as it opens; the card keeps checking only its own tiles (2f43844)
- **dashboard** “All available” on the service card now speaks for every enabled service, not only the tiles shown — thanks to libmur-dev (9b4b58c)
- **profiles** A rule aimed at a group or proxy of the subscription is no longer marked invalid in the profile editor — thanks to libmur-dev (cbbd9f9)
- **profiles** MATCH-TARGET also replaces the subscription’s own MATCH rule — thanks to libmur-dev (18fa160)

## v0.5.7 (2026-11-16)

**Features**

- **headers** Theme, proxies page look, dashboard cards, app switches and the hideip and novibrate specials from a subscription apply only while its profile is selected, and the user's own settings come back on a profile that does not set them (7117ff4)
- **update** An update that finished downloading is installed without downloading again after the dialog was closed, and the installer is removed from the cache once the update is in (5a0ea2d)
- **dashboard** The status card shows the exit IP's country flag; with Hide IP on the app makes no IP checks at all and the flag comes from the server's name (a58aab1)

**Bug Fixes**

- **proxies** With onegroup, Global mode shows the proxies page with its group headers instead of an empty page (11ae136)
- **dashboard** A long announcement is shown in full on a wide window instead of spilling out of its card or losing lines (61e099c)
- **dashboard** With providermode the dashboard stays a centered column on a wide window instead of stretching each card across a row (1bc0f76)
- **core** A proxy name a provider shares with a declared proxy always tests the provider's node instead of either one at random after a restart (d221a9c)
- **macos** The macOS core is built with Go 1.26 again and runs on macOS 12 Monterey (ae557e7)

## v0.5.6 (2026-11-15)

**Features**

- **dashboard** The Core heartbeat is dark green while the Core runs, whatever the theme colour (1e30319)
- **update** Provider update manifests take a minVersion that makes the update required for older apps (e007013)
- **headers** flclashx-view takes proxies.hidetimeout to hide or show proxies that timed out (d608a21)
- **dashboard** The service status card shows the outbound location, a flag and the node's name, instead of the IP (4049f88)
- **android** On Android, pulling the dashboard down updates the subscription and pulling the proxies page down tests the delays (641f761)
- **dashboard** The extended dashboard is replaced by flclashx-special: providermode, which adds the provider's logo, name and a start button to the standard dashboard; app.board is no longer read (02bed3b)

**Bug Fixes**

- **windows** Self-update on Windows recognises installs upgraded from 0.4 instead of treating them as portable (1a434eb)

## v0.5.5 (2026-11-14)

**Features**

- **dashboard** The Core status button shows a heartbeat that morphs between running, connecting and down instead of a green or red fill (3b06ac9)
- **desktop** FlClashX --restart-core restarts the Core of the running app from a script or terminal on Windows, macOS and Linux, with an exit code for the result (#155) (d499d7f)

**Bug Fixes**

- **android** Themed launcher icons show the X alone instead of a dark square around it (ae53900)
- **android** Tapping the Quick Settings tile no longer closes the notification shade (f57fc26)

## v0.5.4 (2026-11-14)

**Features**

- **proxies** The proxies page's top buttons are glass, as on every other page (287aaec)
- **headers** flclashx-special takes onegroup (the proxies page shows only the server group's proxies), nologo (no service logo on the hero page) and noservice (no logo or name there) (2883815)
- **dashboard** Flags on the dashboard and in service status come from the server's name, not the outbound IP's country, and the hero card keeps its swap arrows with the IP hidden (63402f7)
- **profiles** Adding a profile by link asks only for the link, with a one-tap Add from clipboard and the HWID always sent; the dashboard adds by link right away and stays open (a0c08d6)
- **theme** The Background blur switch is gone from Theme settings; it changed nothing visible (4b1018c)
- **dashboard** With the IP hidden, the status card shows the current server, and tapping it changes the server (c5671a0)

**Bug Fixes**

- **profiles** A subscription's remaining, used and total data show two decimals, so 14.65 TB no longer reads as 14.7 TB (65276c5)

## v0.5.3 (2026-11-14)

**Features**

- **profiles** The current profile's menu on the Profiles page opens its details: counts, subscription and external resources (376b12c)
- **l10n** The Windows installer offers Chinese, and the README has a Chinese translation (#153) (6cd2a43)

**Bug Fixes**

- **headers** Dashboard cards you arranged stay put when the subscription updates, unless the panel denies editing them (1d18f35)
- **linux** TUN on Linux reports a Core the Helper refuses instead of failing silently, and AUR packages no longer break the Core's checksum (#156) (7c98452)
- **profiles** Rules added to a profile can target its proxy groups again (#154) (eb61bd8)
- **update** The update reminder's Hide skips only that release, and the download shows its progress in the Download button (9bd0c0d)
- **settings** Picking a language no longer fails when the settings page is rebuilt during the menu's close (ef4eada)
- **linux** An autostarted Linux session waits for the Helper instead of asking to install it again (a4d80c6)
- **windows** Windows PCs whose install date is out of range start again and send their HWID (a4359ea)

**Performance**

- **ui** Glass cards scroll smoother on weak phones (f235adc)
- **android** Android starts smoother on first run (2c34c9e)

## v0.5.2 (2026-11-13)

**Bug Fixes**

- **profiles** Windows devices send the same HWID as in FlClashX 0.4 again, so a device limit no longer counts them twice (8f4ad5c)

## v0.5.1 (2026-11-13)

**Features**

- **dashboard** The wide dashboard on desktop and TV shows the cards flclashx-widgets picks, in its order, and can be edited (4b8b6e4)
- **release** Pre-releases install as a separate FlClashX Pre app and copy the stable app's profiles on first launch (e64104f)
- **profiles** Proxy chains (beta): route a group through two or three hops from the profile's extension page (630903d)
- **dashboard** A hidden outbound IP is left out rather than shown as asterisks, and the dashboard's server name takes over switching the server; Hide IP has its own switch on the Theme page (a12e0a0)
- **update** An update from a provider's mirror installs only when FlClashX signed it, so a mirror cannot hand out another build (fb54dc4)
- **update** Updates can come from a provider's own mirror named in the subscription (4532a8f)
- **update** Updates download inside the app, are checked against the release's checksum and signing identity, and install with one tap (fe8371f)
- **backup** Backups now include the proxy chains of each profile (1a43b3d)
- **proxies** Added rules of a profile can now send traffic through its proxy chains (8085c69)

**Bug Fixes**

- **headers** A panel that stops sending hideip or novibrate shows the IP and turns vibration back on (ea002c5)
- **android** On Android TV, Back from the dashboard keeps the VPN running, and the bundled Zashboard no longer gives way to an old MetaCubeXD (44a0353)
- **profiles** A profile QR code can be read from an image on Windows and Linux again (b1b05cf)
- **proxies** The proxy chains section no longer shows two add buttons while it is empty (bc4a15e)
- **proxies** Switching or applying a profile while it was still loading no longer fails with a disposed-ref error (df81615)

## v0.5.0 (2026-11-12)

**Breaking Changes**

- **profiles** Custom overwrites are removed; rebuild them as custom profiles (c2f57e9)
- **settings** The DNS and NTP override toggles are removed; DNS, NTP, sniffer and TUN are set per key, and picked keys apply to every profile (c2f57e9)
- **tun** Desktop TUN settings follow the profile until you pick them; values you changed carry over (c2f57e9)
- **settings** Settings the subscription sets belong to the provider; each one can be taken over and handed back (c2f57e9)
- **settings** TLS certificates are always checked; the toggle to turn the check off is gone (bb0e6d6)

**Features**

- **core** Built on FlClash 0.9.2 with the mihomo v1.19.34 core (c2f57e9)
- **headers** Subscription headers: flclashx-view, widgets, settings, special, newdomain, service name and logo, serverinfo, buyplan, buytraffic and background (c2f57e9)
- **headers** hideip hides the outbound IP, and app.theme lets the panel set the app theme (c2f57e9)
- **headers** flclashx-override works on the profile's own GLOBAL group (c2f57e9)
- **profiles** Subscription expiry notices; the renewal button appears on its day without waiting for an update (c2f57e9)
- **profiles** External controller and Zashboard from the subscription (c2f57e9)
- **proxies** Group and server descriptions; a group's description shows in place of the node it picked (c2f57e9)
- **settings** The subscription's authentication sets the proxy account (c2f57e9)
- **profiles** App links add a profile without a confirmation and say so (c2f57e9)
- **settings** Every setting the config names (ports, mode, TUN, stack, MTU, congestion control, routes, geo and more) is locked to the provider: a closed lock marks the provider's, an open one yours (c2f57e9)
- **settings** Take any provider setting over and hand it back one at a time; settings the config leaves out stay yours (c2f57e9)
- **settings** Panel header settings apply once per subscription update or profile switch (c2f57e9)
- **settings** strict as a third process-finding mode (c2f57e9)
- **ui** iOS-style interface: stretchy stacked sheets, context menus and slide-to-pick, drag to go back, docked search and long-press reordering (c2f57e9)
- **ui** Sidebar and floating dock; bar buttons lift on hover (c2f57e9)
- **ui** Optional two-tier Liquid Glass with frosted dashboard cards, sheets and setting groups, stepping down for good, and out of the subscription's hands, when the GPU falls behind (c2f57e9)
- **theme** Redesigned theme colors, a higher-contrast dark mode, a refreshed app icon, new glyphs, empty states and theme page (c2f57e9)
- **l10n** French, Spanish and Korean translations, seven languages in all, and a reviewed Russian translation (c2f57e9)
- **dashboard** A redesigned dashboard around the current exit, with more cards and IP quality cached for 3 days (c2f57e9)
- **dashboard** Enhanced view on new installs; movable status card and announcement (c2f57e9)
- **dashboard** Provider logo and name on one row, with the logo cached on disk (c2f57e9)
- **dashboard** Tapping the delay opens the server picker; core restart button, now on Android too (c2f57e9)
- **dashboard** Service checks through the proxy for Gosuslugi, Sberbank, VK, Yandex and Kinopoisk, and outbound IP risk kept off Cloudflare (c2f57e9)
- **proxies** Groups as cards and group tabs as chips (c2f57e9)
- **proxies** Search, mode, test all and fold all in one button group, the rest under More; expand or collapse every group at once (c2f57e9)
- **proxies** Hide timed-out nodes and search every list (c2f57e9)
- **proxies** Add proxies to local proxies; adjustable delay test timeout (c2f57e9)
- **proxies** A profile just added opens on its first group (c2f57e9)
- **profiles** Custom profiles, with include-all in custom groups (c2f57e9)
- **profiles** Profile QR codes and phone-to-TV links (c2f57e9)
- **profiles** Share link import, .mrs rule sets and more proxy fields (c2f57e9)
- **editor** Word wrap and snippets (c2f57e9)
- **config** DNS, NTP, sniffer and TUN set per key; DNS, Hosts and ports apply without a restart; optional general overrides (c2f57e9)
- **config** DNS query log; clear the DNS cache by hand or on a network change (c2f57e9)
- **views** Sortable tables for connections, requests and DNS; recent requests and live connections on one page; punycode hosts shown in Unicode (c2f57e9)
- **core** mihomo v1.19.34: Firefox 148 and Safari 26.3 TLS fingerprints, Snell v6 and several users on a Shadowsocks listener (c2f57e9)
- **core** A crashed desktop Core restarts on its own, at most twice in a row, and names the cause (c2f57e9)
- **android** A rising vibration as the app opens; holding the start/stop button for five seconds toggles the proxy under a rising vibration (c2f57e9)
- **android** Constant 120 Hz; the Core runs in its own process and restarts without restarting the app (c2f57e9)
- **android** The VPN notification shows the service or profile name, optionally with a stop button only (c2f57e9)
- **android** TUN include and exclude packages always apply and override access control; smart selection of Russian apps and a status bar in access control; TUN routes from the subscription (c2f57e9)
- **android** Launcher shortcuts and one-step on-demand access; no Firebase analytics or crash reporting (c2f57e9)
- **android** Share today's logs from the settings (c2f57e9)
- **android** Says why the VPN did not start when its permission is refused, pointing Android 17 users at the Nearby devices permission (c2f57e9)
- **desktop** The first window opens in the phone layout at the top of the screen, so it can always be moved on small screens (c2f57e9)
- **tray** Colored tray status icons with a monochrome option on macOS; tray hotkeys, nodes and a delay test (c2f57e9)
- **app** File logs and app reset; no China presets; disclaimer and About updated; README rewritten with the subscription headers documented on flclashx.app (c2f57e9)
- **migration** Profiles and settings carry over from FlClashX 0.4 on macOS (ebfe1af)
- **proxies** A one-line proxy card size, also set by proxies.card:oneline (ec1fc89)
- **settings** A switch turns vibration off, and a panel can turn it off with novibrate (ea1c50c)
- **ui** An animated GIF or WebP works as the panel background; animated WebP is recommended, being several times smaller than a GIF. It stops on its first frame under reduced motion or when the GPU falls behind (4bd9cbb)

**Bug Fixes**

- **proxies** Updating a subscription no longer switches url-test and fallback groups to a dead first node (c2f57e9)
- **proxies** A node picked while a subscription update applies is no longer lost (c2f57e9)
- **proxies** Load balancers are tested by their nodes, and groups without a URL by the app's test URL, without doubled pings (c2f57e9)
- **profiles** A profile chosen while the app is still starting is no longer ignored, and changes typed during a save are kept (c2f57e9)
- **core** Long-lived connections keep their route; traffic of a UDP session that moved routes is counted on the new route at once (c2f57e9)
- **core** A rule set or geo download past 128 MiB, a malformed .mrs file or a profile with runaway YAML aliases can no longer exhaust memory or freeze the app (c2f57e9)
- **core** Updating the GeoIP or ASN database no longer risks crashing the Core (c2f57e9)
- **backup** A damaged or oversized backup is rejected instead of restored (c2f57e9)
- **android** A VPN start from Quick Settings while the app is starting is no longer lost, and opening the app no longer reloads a running VPN (c2f57e9)
- **android** A start cancelled right before the VPN permission prompt no longer blocks later starts (c2f57e9)
- **android** A stop on an excluded Wi-Fi network keeps the VPN off after leaving it, and VPN settings changed before exiting apply to the next Quick Settings start (c2f57e9)
- **android** Per-app rules on Android 7–9 no longer apply another app's policy to a shared UDP socket (c2f57e9)
- **desktop** Making the window narrow no longer closes an open profile editor or loses its changes (c2f57e9)
- **desktop** A system proxy FlClashX did not set is left alone; it is released while the Core is down and cleared after a crashed or killed run (c2f57e9)
- **tun** A desktop TUN that fails to start is reported and turned off instead of showing as on (c2f57e9)
- **macos** TUN runs through a root-owned copy of the Core outside the app and no longer fails after the password prompt (c2f57e9)
- **macos** The menu bar popover survives a Dock reopen; logout, restart and shutdown are no longer cancelled; launch at login works on macOS 12; tray groups are capped at 100 nodes (c2f57e9)
- **linux** TUN without systemd runs through a per-user copy of the Core and no longer locks other users out; the AppImage starts again (c2f57e9)
- **windows** The Helper and client shut down fully before installing, and a stale system proxy is cleared (c2f57e9)
- **ui** Many fixes to the interface, keyboard and TV remote focus, and to keeping data through downloads, backups and header updates (c2f57e9)
- **android** Any Android APK now installs over any earlier one, whichever ABI variant either is (82fb0a0)
- **android** The VPN follows a move from one Wi-Fi network to another when networks are excluded (2ef7698)
- **linux** The Linux RPM and AppImage start on desktops that have no AppIndicator library installed (802fe79)
- **windows** The Windows installer upgrades a 0.4 install in place instead of installing beside it (61437ab)
- **proxy** The copied proxy variable on Windows works when pasted into PowerShell (9319a55)
- **proxy** Stopping the system proxy on macOS no longer turns off an automatic proxy (PAC) configuration (5b7d97e)
- **migration** An upgrade from 0.4 keeps a rule list that replaced the subscription's rules (a34e9da)
- **migration** An upgrade from 0.4 keeps running the selected script (37af2b9)
- **migration** An upgrade from 0.4 keeps the settings its override switches protected from the subscription (c79eb6c)

**Performance**

- **editor** Smoother editing of large files; a bracket next to the cursor or thousands of same-named share links no longer stall it (c2f57e9)
- **rules** Quick Edit no longer freezes the app on very long rule lists (c2f57e9)
- **android** Smoother UI while the proxy is busy (c2f57e9)

<!-- changelog:frozen -->
<!-- Entries below predate the structured pipeline. Their wording is kept as written; only the heading and list style were normalized. -->


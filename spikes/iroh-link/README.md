# iroh phone link spike

Throwaway experiment. Question: can a Tauri 2 iOS app reach the Mac with
iroh (pair by QR once, then dial by key), and how does it behave on Wi-Fi,
cellular, background, and local only discovery. Run on 2026-11-11 with an
iPhone 16 Pro and the Mac on home Wi-Fi.

## Layout

- `link/`: shared code. Endpoint setup per mode, the `flz://pair` URI,
  a line based echo protocol, path reporting (direct or relay).
- `mac/`: `link-mac serve` holds a persistent key in `.state/`, writes the
  pairing QR to `.state/pair-qr.svg`, logs every connection and every phone
  report to `logs/mac-serve.jsonl`. `link-mac dial` is a Mac side client.
- `app/`: the Tauri 2 iOS app. A guided checklist (pair, Wi-Fi, short
  break, long break, mobile data, LAN only). Every result is sent to the
  Mac over the iroh connection, so the Mac log holds the evidence.

Modes: `internet` (n0 DNS lookup plus public relays), `internet-mdns`,
`lan-only` (no relay, no DNS: only mDNS can find the peer).

## Results

| Test | Result |
| --- | --- |
| Phone to Mac, home Wi-Fi, dial by key only | direct LAN, median 10 to 11 ms, p95 42 to 48 ms, 0 of 30 lost |
| Phone (cellular) to Mac (home Wi-Fi), 3 runs | direct to the home public address, median 58 to 64 ms, p95 151 to 207 ms, 0 lost |
| Phone to Mac, `lan-only` (mDNS only) | works: median 10 ms; found in 0.3 to 0.5 s; first try failed with "no addressing information" |
| First dial by key | starts on the relay (RTT 320 to 740 ms), switches to direct within 0.4 s; connect 21 ms to 3.3 s |
| Away 25 s | same connection, working in 0.3 s |
| Away 78 s and 277 s | connection gone, new connection in 0.45 to 0.5 s |
| Mac restarted (new port) | phone found it again by key, no new pairing |
| Mac to Mac over the relay | median 340 ms (relay is US West) |
| ICMP from the Mac to free relays | US West 157 ms, US East 208 ms, EU 241 ms, Singapore 272 ms |

iOS prompts seen: camera (at scan) and local network (at first connect).

The Mac never saw the phone's own mDNS announcement, while the phone did
discover the Mac. iOS lets the app receive multicast but not send it
without the `com.apple.developer.networking.multicast` entitlement
(matches iroh issue #3038). Phone dials Mac only needs receive.

The cellular direct path used the Mac's public address with the same port
as its LAN socket, which points at iroh's UPnP or NAT-PMP port mapping on
the home router. A router without it may leave cellular on the relay.

## Build problems hit

- `libc 0.2.191` gates `in6_ifreq` to macOS only; `netdev 0.46.3` (via
  iroh's `netwatch`) uses it on all Apple targets, so iOS fails to compile.
  Fixed by pinning `libc` to 0.2.189 in `Cargo.lock`.
- Xcode's Rust build phase does not see the mise toolchain; fixed by
  `rust-toolchain.toml`.
- `run()` needs `#[cfg_attr(mobile, tauri::mobile_entry_point)]`.
- `bundle.iOS.frameworks` lists `SystemConfiguration` and `Network`
  (iroh needs `nw_interface_get_index`).
- Signing needs `APPLE_DEVELOPMENT_TEAM` for a team with an Xcode account;
  the generated `app/src-tauri/gen/` is ignored so no team id is committed.

## Run it

```sh
cargo run -p link-mac -- serve internet-mdns     # Mac; QR in .state/pair-qr.svg
cd app && APPLE_DEVELOPMENT_TEAM=<team> cargo tauri ios init --ci
APPLE_DEVELOPMENT_TEAM=<team> cargo tauri ios build --debug --target aarch64 --export-method debugging
xcrun devicectl device install app --device <udid> src-tauri/gen/apple/build/arm64/LinkSpike.ipa
```

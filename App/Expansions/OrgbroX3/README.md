# Temporary ORGBRO X3 expansion

Port of the local OpenLabel project's MIT-licensed Swift Q2/YK protocol and CoreBluetooth transport. No vendor app, assets, account, or SDK is included. OpenLabel's notice is bundled as `Resources/Licenses/OpenLabel.txt`.

Entry: graph Export → Advanced → Print directly to ORGBRO X3. Bluetooth is initialized only after Scan is tapped. Choose a device explicitly, review the exact one-bit raster, then Print. The 864-dot raster has centered content for 80 mm or 50 mm paper. Paper alignment and protocol compatibility need physical verification on the user's printer.

The driver requires FF02 with write-without-response. It sends setup, four-row frames with six-bit sequence numbers, and trailing feed. Writes respect negotiated size and Bluetooth backpressure. Build 54 uses 2 ms pacing (up to 120 KB/s before Bluetooth backpressure and timer scheduling); the Slow transfer toggle restores the original 80 ms pacing (up to 3 KB/s). Small test print sends 216 rows plus 200 feed steps on the 80 mm setting, instead of a full plot. No printer status/acknowledgments are decoded; completion indicates transport submission only. Disconnecting/backgrounding stops transfer, and may leave a partial print. A power cycle may be needed after cancellation.

## Disable or remove

1. Remove `CLOCKWORK_X3_EXPANSION` from `SWIFT_ACTIVE_COMPILATION_CONDITIONS` in project.yml and run `xcodegen generate`. All expansion source, tests, and three integration points in GraphingView are conditionally compiled. JPEG/Photos export remains available.
2. For complete removal, delete this directory, Tests/OrgbroX3Tests.swift (and its project.yml entry), the `#if CLOCKWORK_X3_EXPANSION` blocks and `x3PrintingAvailable` helper in GraphingView, the Bluetooth usage description in project.yml, and the OpenLabel license if no other ported code remains (also remove its entries in AboutView and Scripts/audit-distribution.py). Restore the paper-width picker's condition to `if x3Export`.
3. Regenerate the Xcode project and build. No saved calculation/history schema depends on this expansion.

The feature-off build is checked separately. Packet framing and raster-preview equivalence are covered by OrgbroX3Tests. Physical printing must still be tested; do not describe transport completion as confirmed printing.

## Validation (2026-11-29, build 52)

Three protocol/raster tests and the Advanced print-preview UI test passed. The feature-disabled device build and distribution audit passed. On the user's Duo, Device Hub confirmed X3 discovery, connection through FF02, and a completed transfer of the saved plot (1,089 raster rows, 80 mm setting). The user confirmed that the plot printed correctly, but reported slow transfer.

The user confirmed build 53’s 10 ms mode printed correctly. Build 54 raises the transfer ceiling another 5× and extends the test strip for easier tearing; physical throughput depends on the printer and negotiated Bluetooth connection.

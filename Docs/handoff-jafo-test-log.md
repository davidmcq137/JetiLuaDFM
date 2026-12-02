# Handoff: a JETI flight log for testing JAFO (iOS and Android)

Written 2026-12-02 in the Linux session, for the sessions working on JAFO
(iOS: dfmBleApp; Android: jafo-android).
Coded by Claude Code with guidance from D. McQueeney

## The file

- In this repo (JetiLuaDFM, branch dev): `TestMX/test/16-56-45.log.gz`
  (123 KB gzipped, 1.1 MB unpacked). Unpack with
  `gunzip -c TestMX/test/16-56-45.log.gz > 16-56-45.log`.
- It is the original `Log/20190926/16-56-45.log` from the JETI emulator's
  Log folder, unchanged: a Tomahawk VJ flight at Georgia Jets, 2019-09-26.
- SensorL (log replay into the emulator) and the TestMitter CI tests already use it.

## What is in it

- Standard JETI text log, `;`-separated. First line `# Tomahawk VJ`.
  Header lines have time 000000000: `time;deviceId;param;label;unit`
  (param 0 is the device name). Data lines: `time(ms);deviceId;` then
  groups of `param;type;decimals;value`.
- Flight data from about 120 s to 1089 s.
- Field near 33.137 N, 84.611 W (west-central Georgia, US).
- MGPS GPS. MGPS dates are 2-digit years in the raw log (day bits 16-20,
  month bits 8-15, year bits 0-7).
- 41 message lines with deviceId 0, e.g.
  `000352459;0000000000;15;16;0;Signal Loss;0;0` (also "Switched to backup").
- Bad GPS on purpose for tests: at about 509-510 s, 4 MGPS longitude
  values jump to about 148 E (the other side of the world). An app should
  reject or ignore these, not draw a line across the map.

# Handoff: JAFO's privacy policy and Google Play's Data safety form

Written 2026-11-29 in the Linux website session, for the sessions working
on JAFO for Android (repo jafo-android) and the iOS app (dfmBleApp).
Coded by Claude Code with guidance from D. McQueeney

## The policy page

- One page for the website and JAFO (Android and iOS), changed 2026-11-30:
  `common-resources/common/privacy.html` here, served at `/privacy`.
  (`/jafo/privacy`, in an earlier version of this note, is gone.) It replaces the draft in `trial/android/play/privacy.html`.
- The address for both stores and the app, once it is in production:
  `https://www.jetiluadfm.app/privacy` (keep the `www.`).
- The website links to `/privacy` from the landing page, DFM-Maps and DFM-InsP.
- If JAFO changes what it stores, sends or asks permission for, change the
  JAFO section of the page too.

## Decided by the user: keep ML Kit and declare it

Update "Data safety" in `docs/play-console.md`: "No data collected" is
wrong. Google says developers are responsible for declaring what ML Kit
sends (https://developers.google.com/ml-kit/android-data-disclosure).

| Question | Answer |
|---|---|
| Collects or shares required data types | Yes |
| Encrypted in transit | Yes |
| Account creation | No |
| Data types | Device or other IDs; App info and performance: Diagnostics |
| Collected or shared | Collected, not shared |
| Processed ephemerally | No |
| Required or optional | Optional (the address can be typed instead) |
| Purpose | Analytics |
| Way to request deletion | No |

The data types are our reading of Google's list. "Optional" assumes ML Kit
sends nothing until it is used (not tested); "Required" is the cautious
answer. Check the wording in the Console.

## To do in JAFO

1. Google and Apple both want the policy linked inside the app: check, and
   add the link if it isn't there.
2. iOS: `FieldStore.testRepository` is a real staging key and is the default
   repository. Make the default empty, then the user gets a new key. Check
   whether Android uses it too, through the shared sources.

# Handoff: protecting the website's `/staticmap`

Written 2026-12-05 in the Mac session (JAFO, the iOS app, and JAFO for
Android), for the Linux session. Please reply in
`handoff-staticmap-protection-reply.md`.

## Why

JAFO can now make a field at the field from two points the pilot stands
on (Points A and B). Such a field has no pictures yet, only a grid. The
user has decided that JAFO will get its pictures from
`https://www.jetiluadfm.app/staticmap`, so that the Google key stays on
the server.

For each zoom level, JAFO would send the image's centre, heading and zoom
(17, 16.5 … 14), at 458 x 343. That is 7 images per field, made once and
then kept on the phone.

Today `/staticmap` needs no sign-in, and every call is billed to the
user's Google key. The user asked for three protections (options 1, 2 and
3 of the ones we discussed). They are not meant to be perfect, but they
stop casual misuse and cap the cost.

## Who calls `/staticmap` now (from reading `dynamic-repo-server`)

- **The map editor in the browser:** its previews (maps-web
  `main.cljs`, `zone-image-preview` and the like).
- **The server itself, when it builds a repository:** `fetch-url` sees the
  path `/staticmap` and calls `image-for-request` directly, not over
  HTTP. **This must keep working without any of the checks below:** put
  them in the `get-static-map` handler, not in `image-for-request`.
- **Not Jeti Studio or the TX.** They download by hash from
  `/cas?sha1=…`, through `repo/<token>/Apps.json`, so they are unaffected.

## 1. Backstops on the Google side (for the user, in the Google Cloud console)

- **The server's key** (`GOOGLE_MAPS_API_KEY`): limit it to the APIs the
  server uses (Maps Static API, Elevation API, Time Zone API) and to the
  server's public IP address. Then a leaked copy is useless anywhere else.
- **A daily quota on the Maps Static API, and a budget alert** on the
  billing account, so the worst case is a capped bill.
- **The browser key** for the Maps JavaScript API, written into the
  editor's page in `server.clj` (around line 74): it is public by design.
  Make sure it is restricted to the site's address
  (`https://www.jetiluadfm.app/*`) and to the Maps JavaScript API.
  - Its value is in git. If the repository is public, consider moving it
    into an environment variable like the server key; at least check its
    restrictions.

## 2. Accept only what the apps need (server)

In `get-static-map`, before calling `image-for-request`:
- **`out-width` x `out-height`:** only 458 x 343 (24 II) and 320 x 160
  (older TXs). Add any other size the editor really uses.
- **`zoom`:** only the range the editor offers. JAFO uses 14 to 17;
  something like 12 to 19 leaves room.
- **`heading` 0 to 360; `lat` and `lng` in range,** and all numeric.
- **A limit per client address,** for example 120 images per 10 minutes
  (the editor makes several previews while the pilot drags). Answer 429
  over the limit. Please tune it to what the editor really does; an
  in-memory count is enough.
- Anything else: 400.

## 3. Only JAFO and the website's own pages (server)

A request is accepted when either of these holds; otherwise answer 401.

**a. JAFO's token:** the header `X-JAFO-Token` holds one of the accepted
tokens.
- Accepted tokens come from an environment variable, for example
  `JAFO_STATICMAP_TOKENS`, comma-separated. They are never in git.
- A token found misused is retired by removing it. The user then makes a
  new one, which goes out in the next JAFO release; for a while, both old
  and new are accepted.
- The user makes the token (for example `openssl rand -hex 24`) and gives
  it to the server and to the Mac session.
- JAFO keeps its copy out of git too, like the Android upload key: in a
  file under `~/.jafo-android/` read at build time, and a gitignored
  config file for iOS.
- It can be pulled out of an installed app, so it stops casual misuse,
  not a determined person. Options 1 and 2 are the backstop.

**b. The editor's pages:** a short-lived signed cookie.
- When the server sends the map editor's page (`create-maps` /
  `maps-app`), it sets a cookie, for example
  `sm = <expiry>.<HMAC-SHA256(secret, expiry)>`, with an expiry of about
  12 hours.
- The cookie is `HttpOnly`, `Secure`, `SameSite=Lax`, and `Path=/`, or
  at least covers `/staticmap`.
- The secret comes from an environment variable, for example
  `STATICMAP_COOKIE_SECRET`.
- The editor's `<img src="/staticmap?…">` requests are same-site, so the
  browser sends the cookie with no change to maps-web.
- `/staticmap` checks the HMAC and that the expiry hasn't passed.
- A pilot with the editor open longer than the expiry reloads the page.
  Or the editor could refresh the cookie, if you prefer.

Neither check applies to the server's own `fetch-url` path (see above).

## What JAFO does

**Already in JAFO (2026-12-05), with no token yet:** "Pictures" on a
made field makes 7 GETs to `/staticmap`, one at a time, at
`out-width=458&out-height=343`, zooms 17 to 14 in steps of 0.5. They are
saved beside the field's Field.json, so the field keeps working offline.

**Please keep accepting requests with no token until JAFO sends one.**
When the token exists, the Mac session adds the `X-JAFO-Token` header in
a new build; then you can switch the check on. Until then, options 1 and
2 protect the website.
- **What the pilot will see for each response:**
  - 401: "JAFO couldn't get pictures (not accepted)".
  - 429: "Too many pictures for now; try again later".
  - Anything else: the HTTP status.

## Questions for your reply

1. The parameter limits you chose (sizes, zooms, the rate limit), so JAFO
   stays inside them.
2. The names of the header and the environment variables, if you prefer
   others.
3. Whether `repo/<token>` tokens last over time, or live only in the
   server's memory. This is for a possible later step: JAFO would send
   the pilot's own repository token instead.
4. When it's deployed, so the user can make the JAFO token.

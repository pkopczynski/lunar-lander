# What telemetry a Godot web game can record and send

Research for [What telemetry a Godot web game can record and send](https://github.com/pkopczynski/lunar-lander/issues/245). Checked on 27 December 2026 against Godot **4.7.2-stable** source, the 4.7 docs and the sources linked below.

This file records facts and constraints. [Which playtest data we record and where it goes](https://github.com/pkopczynski/lunar-lander/issues/254) makes the choice. The GDPR part is a reading of the law's text, not legal advice.

**Tested** marks what I ran myself: a throwaway Godot 4.7.2 project, exported with the official single-threaded release template, in Chrome Headless Shell 159 on macOS. The receiver was a local server on another origin. Nothing was tested in Firefox, Safari, on a phone, or on the real itch.io.

## Short answer

- Any event the game's own code sees can be recorded, and sent as JSON with GDScript only.
- `HTTPRequest` works while the game runs. It doesn't work as the tab closes. `navigator.sendBeacon()`, called through `JavaScriptBridge`, does.
- itch.io and GitHub Pages serve the game but give no documented place to store data. Sending needs a separate receiver over HTTPS.
- Without a receiver, a file download works on both. Copying to the clipboard fails on itch.io in Chromium browsers.
- Leaving out names and IDs doesn't by itself make the data anonymous in law: a receiver also sees the IP address, and the EU rule on reading data from a device covers non-personal data too.

## 1. Sending while the game runs: `HTTPRequest`

- The web export supports `HTTPRequest`, `HTTPClient`, WebSocket (client) and WebRTC. HTTP has limits: no threads or blocking mode, one step per frame, no chunked responses, and the browser's same-origin policy applies ([Exporting for the Web](https://docs.godotengine.org/en/4.7/tutorials/export/exporting_for_web.html#networking)).
- Under it is the browser's `fetch(url, {method, headers, body})`, with no other options ([library_godot_fetch.js, `create`](https://github.com/godotengine/godot/blob/4.7.2-stable/platform/web/js/libs/library_godot_fetch.js#L80-L100)). So GDScript can't set `keepalive`, `mode` or `credentials` through it.
- **CORS.** The game and the receiver are on different origins, so the receiver must answer with `Access-Control-Allow-Origin`, or the browser hides the response ([MDN: CORS](https://developer.mozilla.org/en-US/docs/Web/HTTP/Guides/CORS)).
- **Preflight.** A POST with no `Content-Type`, or with `text/plain`, is a "simple request" and is sent at once. `application/json` makes the browser ask first with `OPTIONS`, which the receiver must also answer ([MDN: simple requests](https://developer.mozilla.org/en-US/docs/Web/HTTP/Guides/CORS#simple_requests)).

**Tested**, `HTTPRequest` POST with a JSON string as the body:

| Header set in GDScript | Receiver sends CORS headers | Receiver sends none |
|---|---|---|
| none | arrives; result 0, code 200 | **arrives**, but the game gets result 4, code 0 |
| `Content-Type: text/plain` | same | same |
| `Content-Type: application/json` | `OPTIONS`, then arrives | only `OPTIONS` arrives; the data is never sent |

Result 4 is `RESULT_CONNECTION_ERROR` ([HTTPRequest](https://docs.godotengine.org/en/4.7/classes/class_httprequest.html)). With no CORS headers the game can't tell "delivered" from "failed", so retrying would create duplicates.

- `timeout` is 0 by default, which means never; the docs advise 1 to 10 s for simple requests ([HTTPRequest](https://docs.godotengine.org/en/4.7/classes/class_httprequest.html#class-httprequest-property-timeout)).
- One `HTTPRequest` node handles one request at a time; a second one returns `ERR_BUSY` (same page).

## 2. Sending as the tab closes

- **`visibilitychange` to `hidden` is the event to use.** MDN calls it "the last event that's reliably observable by the page" and "the likely end of the user's session" ([MDN: visibilitychange](https://developer.mozilla.org/en-US/docs/Web/API/Document/visibilitychange_event)). `beforeunload`, `unload` and `pagehide` often don't fire, above all on mobile ([MDN: sendBeacon](https://developer.mozilla.org/en-US/docs/Web/API/Navigator/sendBeacon)).
- It also fires when the player switches tabs or minimises, so one session can send several times (MDN: visibilitychange). A beacon there is a "so far" snapshot, not a certain end.
- **Godot doesn't tell the game about it.** The `index.js` that the 4.7.2 release template exports has no `pagehide` or `beforeunload` listener, and its only `visibilitychange` one is for a WebXR session, not the page (**tested** by searching the exported file). The close request comes only from the page calling `Module.request_quit()` ([library_godot_os.js](https://github.com/godotengine/godot/blob/4.7.2-stable/platform/web/js/libs/library_godot_os.js#L233)). The window focus notifications come from the canvas's `focus` and `blur` ([library_godot_display.js](https://github.com/godotengine/godot/blob/4.7.2-stable/platform/web/js/libs/library_godot_display.js#L728-L737)), which isn't the same thing.
- **GDScript can listen itself.** `JavaScriptBridge.get_interface("document")` plus `create_callback()` is enough. The callback takes exactly one `Array`, and the script must keep a reference to it or it never fires ([The JavaScriptBridge singleton](https://docs.godotengine.org/en/4.7/tutorials/platform/web/javascript_bridge.html#callbacks)). In a single-threaded build the callback runs at once, inside the browser event, not on the next frame ([javascript_bridge_singleton.cpp](https://github.com/godotengine/godot/blob/4.7.2-stable/platform/web/javascript_bridge_singleton.cpp#L255-L283)).
- **`HTTPRequest` fails there.** It needs several frames before it calls `fetch`: resolving, connecting, connected, then the request ([http_client_web.cpp, `poll`](https://github.com/godotengine/godot/blob/4.7.2-stable/platform/web/http_client_web.cpp#L210-L224)). A hidden tab gets no frames ([Exporting for the Web, Background processing](https://docs.godotengine.org/en/4.7/tutorials/export/exporting_for_web.html#background-processing)).
- **`sendBeacon(url, data)` works.** It is a POST the browser finishes after the page is gone. All queued data together is limited to 64 KiB. It returns `true` when *queued*, not when delivered, and the response can't be read (MDN: sendBeacon).
- A beacon with a string body is sent as `text/plain`, so there's no preflight, and it includes cookies for the receiver's origin (`credentials: include`) ([W3C Beacon](https://www.w3.org/TR/beacon/)). With another content type the receiver must handle a preflight.
- `fetch` with `keepalive: true` does the same with more control and the same 64 KiB limit ([MDN: RequestInit](https://developer.mozilla.org/en-US/docs/Web/API/RequestInit#keepalive)), but needs JavaScript in `JavaScriptBridge.eval()`. `fetchLater()` is marked experimental ([MDN: fetchLater](https://developer.mozilla.org/en-US/docs/Web/API/Window/fetchLater)).

**Tested:** the game registered a `visibilitychange` callback from GDScript, and on `hidden` called both `navigator.sendBeacon()` and `HTTPRequest.request()`:

| How the page ended | Beacon | `HTTPRequest` |
|---|---|---|
| Tab closed, game at top level (like GitHub Pages) | arrived | never arrived (`request()` still returned `OK`) |
| Tab closed, game in a cross-origin iframe (like itch.io) | arrived | never arrived |
| Navigated away, same iframe | arrived | never arrived |
| Tab closed, iframe, receiver without CORS headers | arrived | never arrived |

What this used, shortened:

```gdscript
_doc = JavaScriptBridge.get_interface("document")
_on_hide = JavaScriptBridge.create_callback(_visibility_changed)  # keep both references
_doc.addEventListener("visibilitychange", _on_hide)

func _visibility_changed(_args: Array) -> void:
	if str(_doc.visibilityState) == "hidden":
		JavaScriptBridge.get_interface("navigator").sendBeacon(URL, JSON.stringify(log))
```

No beacon helps when the browser or device crashes, the network is off, or a content blocker stops the request. Sending each event as it happens loses less than one report at the end. (This point is reasoning, not from a source.)

## 3. Not sending: a local log

- **Keeping it.** A file in `user://` is kept in IndexedDB and written a frame or more after the file is closed. A write made as the tab closes can be lost, and storage can be wiped (private windows, clearing site data, Safari's 7-day rule). Details: [How Godot web builds save data](https://github.com/pkopczynski/lunar-lander/blob/research/godot-web-save-data/research/godot-web-save-data.md).
- **Download.** `JavaScriptBridge.download_buffer(buffer, name, mime)` saves a file. Browsers may block it when it isn't started by a user action such as a click, or when several come quickly ([JavaScriptBridge](https://docs.godotengine.org/en/4.7/classes/class_javascriptbridge.html#class-javascriptbridge-method-download-buffer)). **Tested:** a click on a Godot `Button` downloaded the file, at top level and in a cross-origin iframe. An iframe with a `sandbox` attribute would need `allow-downloads` ([MDN: iframe](https://developer.mozilla.org/en-US/docs/Web/HTML/Reference/Elements/iframe#allow-downloads)); the itch.io iframes I looked at have no `sandbox` (section 4).
- **Copy.** `DisplayServer.clipboard_set()` calls `navigator.clipboard.writeText()`, which must come from user input. On failure Godot only logs to the browser console, so the game isn't told ([library_godot_display.js](https://github.com/godotengine/godot/blob/4.7.2-stable/platform/web/js/libs/library_godot_display.js#L565-L575)). It also needs HTTPS ([MDN: writeText](https://developer.mozilla.org/en-US/docs/Web/API/Clipboard/writeText)).
- **Copy in an iframe.** Chromium also requires the embedding page to grant `clipboard-write`. Firefox and Safari don't use that permission and only need the user action ([MDN: Clipboard API](https://developer.mozilla.org/en-US/docs/Web/API/Clipboard_API#security_considerations)). **Tested:** in an iframe without the grant, Chromium refused with "blocked because of a permissions policy". A *successful* copy wasn't confirmed: the headless browser denied clipboard writes even at top level.
- With either way the data reaches us only if the tester sends it on. A tester who quits early, the one we'd most like to hear from, probably won't. (Reasoning, not from a source.)

## 4. What the likely hosts allow

| | itch.io | GitHub Pages |
|---|---|---|
| What it is | Static HTML game, shown in an iframe on the game page ([HTML5 games](https://itch.io/docs/creators/html5)) | Static hosting for HTML, CSS and JavaScript ([What is GitHub Pages?](https://docs.github.com/en/pages/getting-started-with-github-pages/what-is-github-pages)) |
| Own server code or storage | None in the HTML5 docs | None: static files only |
| Calling another domain | Allowed, must be HTTPS ("talk to an API on another domain … must be requested with HTTPS", HTML5 games) | No limit found in the docs. The page is HTTPS, so plain HTTP is blocked as mixed content ([MDN](https://developer.mozilla.org/en-US/docs/Web/Security/Defenses/Mixed_content)) |
| Private playtest | Restricted page with a password or download keys, or a Draft with a secret link ([Access control](https://itch.io/docs/creators/access-control)) | On GitHub Free only from public repositories; on paid plans also from private ones ([Limits](https://docs.github.com/en/pages/getting-started-with-github-pages/github-pages-limits)) |
| What the host collects itself | IP address, browser type, cookies, Google Analytics; Cloudflare is its CDN ([Privacy policy](https://itch.io/docs/legal/privacy-policy)) | Logs and stores each visitor's IP address for security (What is GitHub Pages?) |
| Limits | 1,000 files, 500 MB unpacked, 200 MB per file (HTML5 games) | 1 GB site, 100 GB a month soft limit; not for commercial sites (Limits) |

- **The itch.io iframe**, read on 27 December 2026 from three live Godot games ([1](https://91nuggets.itch.io/abandonware), [2](https://auguste-eden.itch.io/amber-forest), [3](https://bippinbits.itch.io/ravenhaul)): it loads from `html-classic.itch.zone`, has no `sandbox`, and its `allow` list has no `clipboard-write`. So `clipboard_set()` should fail there in Chromium. itch.io documents none of this and can change it.
- **Origins.** A receiver that checks the origin sees `https://html-classic.itch.zone`, which other itch.io games share, or `https://<owner>.github.io`. An `Origin` check therefore doesn't prove that a report came from this game, and programs outside a browser can send any `Origin`.
- This repo already uses its GitHub Pages site for the roadmap (`.github/workflows/roadmap.yml`), and a repository has only one Pages site (What is GitHub Pages?). The game would have to share it, under another path.

## 5. Minimal receivers

Everything in the exported game can be read by its players, so **no secret can be shipped in it**. Any open receiver can get junk data.

| Receiver | Works with GDScript only | Facts and limits |
|---|---|---|
| **Small serverless function** (example: Cloudflare Worker with D1 or KV) | Yes: any POST, and we control CORS | Free plan: 100,000 requests a day ([Workers pricing](https://developers.cloudflare.com/workers/platform/pricing/)). D1: 100,000 rows written a day, 5 GB ([D1 pricing](https://developers.cloudflare.com/d1/platform/pricing/)). KV: 1,000 writes a day ([KV limits](https://developers.cloudflare.com/kv/platform/limits/)). D1 can be tied to a jurisdiction such as the EU, but only when it's created ([D1 data location](https://developers.cloudflare.com/d1/configuration/data-location/)). The Worker sees the IP in `CF-Connecting-IP` ([headers](https://developers.cloudflare.com/fundamentals/reference/http-headers/)) and needn't store it. It's code to write and an account to run |
| **Google Apps Script web app** into a Sheet | Probably; not tested | `doPost(e)` gets the body in `e.postData.contents`, and can run as the owner ([Web apps](https://developers.google.com/apps-script/guides/web)). Replies are redirected to `script.googleusercontent.com` ([Content service](https://developers.google.com/apps-script/guides/content#redirects)). **Not verified:** whether the game can read the reply under CORS |
| **Pre-filled Google Form** | Yes, by opening a link (`OS.shell_open`) | Official feature: a link with answers filled in, which the tester reviews and submits ([Forms help](https://support.google.com/docs/answer/2839588)). The tester sees exactly what is sent, and the same form can ask "why". Posting to a form without the tester is not documented |
| **Pre-filled GitHub issue** | Yes, by opening a link | Title and body go in the URL; one that is too long fails with 414 ([Creating an issue](https://docs.github.com/en/issues/tracking-your-work-with-issues/using-issues/creating-an-issue#creating-an-issue-from-a-url-query)). The tester needs a GitHub account, and in a public repo the report is public under their name |
| **Discord webhook** | Yes technically | A message holds 2,000 characters. The webhook's URL is its only secret: whoever has it can post, **change or delete** the webhook without logging in ([Webhook](https://docs.discord.com/developers/resources/webhook)). Shipping it in the game publishes it |
| **Web analytics** (example: GoatCounter) | Yes, by HTTP or its script | Counts named events. Stores daily or hourly totals "with no way to link data between them" ([Privacy](https://www.goatcounter.com/help/privacy)), so it can't show that *one* player repeated the detour, unless the event itself says so ("second detour") |
| **No receiver** | Yes | Section 3: the tester sends a file |

I didn't look for every service of each kind; these are examples. Prices and limits were read on 27 December 2026.

## 6. Consent and privacy

Two EU laws apply separately. References are to the [GDPR](https://eur-lex.europa.eu/eli/reg/2016/679/oj/eng) and the [ePrivacy Directive](https://eur-lex.europa.eu/legal-content/EN/TXT/HTML/?uri=CELEX:02002L0058-20091219) (text read through the EU Publications Office).

### When the GDPR applies

- It doesn't apply to **anonymous** information, where nobody can be identified by means "reasonably likely to be used", including singling out (recital 26).
- Online identifiers count as personal data when they can identify someone: Article 4(1) names them, and recital 30 names IP addresses and cookie identifiers. A random ID per tester that we can match to a person is **pseudonymous**, which is still personal data (Article 4(5), recital 26).
- A website operator's log of dynamic IP addresses is personal data if it has legal means to identify the person through the internet provider ([Court of Justice, C-582/14 *Breyer*](https://eur-lex.europa.eu/legal-content/EN/TXT/?uri=CELEX:62014CJ0582)). Every HTTP receiver sees the IP address, even when the report holds none.
- With a handful of testers we know, a time, a browser name or a free-text answer may be enough to tell who it was. (Applies recital 26; my reading.)
- The exemption for "purely personal or household activity" needs "no connection to a professional or commercial activity" (Article 2(2)(c), recital 18). Whether a hobby game's public playtest fits is **not settled here**; don't rely on it.

### What the GDPR asks if the data is personal

- **A legal basis** (Article 6(1)): consent, or legitimate interests, are the two that could fit.
- **Consent** must be a clear affirmative act, freely given, specific and informed (Article 4(11)). We must be able to show it was given, and withdrawing must be as easy as giving it (Article 7). A pre-ticked box isn't consent (recital 32).
- **Telling the tester**, when the data is collected: who we are and how to reach us, the purpose and legal basis, who receives the data, any transfer outside the EU, how long it's kept, their rights, and the right to complain to a regulator (Article 13).
- **Only what's needed, for no longer than needed** (Article 5(1)(c) and (e)). The law gives no fixed period.
- **Deleting or showing the data** on request (Articles 15 and 17). If we can show that we can't tell whose data it is, those rights mostly don't apply, and we say so (Article 11).
- **A contract with the receiver's provider**, as a processor (Article 28).
- **Children:** consent for an online service offered directly to a child is valid from 16, or lower where the country's law says so, but not below 13 (Article 8). Younger children need a parent's consent.

### The ePrivacy rule applies even to anonymous data

- Article 5(3): storing information on a user's device, or gaining access to information already stored there, needs **consent** after clear information, unless it's strictly necessary for a service the user explicitly asked for. It says "information", not personal data.
- The European Data Protection Board reads this widely. It applies when someone "distributes software on the terminal equipment" that then calls "an … (‘API’) endpoint over the network"; that the information is "being produced locally does not preclude the application of Article 5(3)" ([Guidelines 2/2023, version 2.0, paragraphs 33, 52 and 53](https://www.edpb.europa.eu/system/files/2024-10/edpb_guidelines_202302_technical_scope_art_53_eprivacydirective_v2_en_0.pdf)). A game sending its event log fits that description (applying it to a game is my reading).
- The Guidelines add that being covered "does not systematically mean that consent needs to be collected": an exemption may fit (paragraph 56). Playtest statistics help the developer, so "strictly necessary" for playing is hard to argue (my reading).
- Some countries exempt simple audience measurement. France's regulator does, on conditions that include telling users, letting them object, and shortening the IP address, and it warns that this varies by country ([CNIL, sheet 16](https://www.cnil.fr/en/sheet-ndeg16-use-analytics-your-websites-and-applications)). **Not checked:** the law and regulator of the developer's own country.
- A log that stays on the device until the tester sends it themselves avoids automatic sending. Keeping it in `user://` is still storage under Article 5(3).
- **The rules may change.** The EU's "Digital Omnibus" would add new exceptions. A [news report of 25 October 2026](https://ppc.land/eu-council-agrees-4-month-cookie-re-ask-wait-for-digital-omnibus-talks/) says the Council agreed its position on 21 October 2026 and Parliament hadn't. The Council's own page blocked my reader, so this is second-hand. Until it passes, today's rules hold.

### What this means in practice

- An opt-in question before anything is sent, which says what, why, where, how long and whom to contact, covers the consent both laws can ask for. "No" must still let the tester play (Article 7(4), and recitals 42 and 43 on free consent).
- The data gets closer to anonymous with: no name or email, no ID kept between sessions, no stored IP address or full browser string, coarse times, and no free text next to the log.
- **There's a trade-off for the playtest's question.** "Did this player choose the detour again?" needs events of one player linked together. An ID that lives only in memory links one session without storing anything on the device. Linking sessions on different days needs a stored ID or a counter in the save, which makes the data easier to tie to a person.

## 7. What the browser and engine give for free

- `OS.get_unique_id()` isn't available on the Web ([os_web.cpp](https://github.com/godotengine/godot/blob/4.7.2-stable/platform/web/os_web.cpp#L148-L150)). Any session ID must be made by the game.
- `OS.has_feature("web")` tells whether `JavaScriptBridge` can be used; on other platforms its calls return `null` ([The JavaScriptBridge singleton](https://docs.godotengine.org/en/4.7/tutorials/platform/web/javascript_bridge.html#the-eval-interface)). Official export templates include it ([JavaScriptBridge](https://docs.godotengine.org/en/4.7/classes/class_javascriptbridge.html)).
- `GameVersion.VERSION` (`version.gd`) can say which build a report came from.
- The frame loop stops in a hidden tab (section 2), so time measured by frames leaves hidden time out, while clock time includes it.

## Not verified

- Beacon, download and clipboard behaviour in Firefox, Safari and on phones.
- Any of it on the real itch.io or GitHub Pages; the iframe case was imitated locally.
- A successful clipboard copy from a Godot web build.
- Google Apps Script's reply to a browser game under CORS.
- National law: the ePrivacy rules and the consent age in the developer's country.
- The Digital Omnibus's status from an official source.

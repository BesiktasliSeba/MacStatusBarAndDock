# webapps/cookies: cookie banners in web apps (1.9.0, ADD 3 of brief 291b)

A web app opens straight to the site's content: no cookie consent page ("Before you continue to YouTube").

- `optout-rules.json`: the opt-out ("reject") cookie rules of Mozilla's cookie-banner-rules-list,
  https://github.com/mozilla/cookie-banner-rules-list commit 7a68fd23729932a6dbd168b33b58b23442bc4754 (7 Jan 2025),
  150 rules for 486 domains. Mozilla Public License 2.0 (https://mozilla.org/MPL/2.0/). Only `id`, `domains` and
  `cookies.optOut` are kept; opt-in cookies and click rules are left out (never "Accept all" for the user).
- `msbd-webapps.cfg.js`: the engine's start-up script (Gecko AutoConfig). `tools/stage-webapps.py` puts the rules into it and stages
  `msbd-webapps.cfg`; msbdwebapp puts it into each engine copy (`GeckoView.framework/Frameworks/`), with `1-webapps-autoconfig.js` in
  `defaults/pref/`, which names it.
- The person's own choice on the page always stands: a cookie the site already has is never replaced, the script never clicks or hides
  anything, and when the site keeps its own answer for one of these names next to ours (under another host, e.g. `www.`), ours is taken
  away (291c), so the site only ever reads the person's answer.
- Known limitation (291c): "pay or accept" walls. Some sites (La Vanguardia: "Rechazar y suscribirse / Aceptar y continuar") offer
  rejection only together with a subscription. No reject cookie can answer that, so the wall shows and the person chooses on the page.
  The script never accepts for the person. Seen on the A12Z on 16 Dec (291b-a12z, row C3).
- Why not Gecko's own Cookie Banner Handling: the pinned engine (Reynard 0.22.1, and 0.25.1 and 0.26.0 / Gecko 162 the same) is built without it (no `cookiebanners.*` prefs, no
  service, no rules list). The script does what that service's cookie injector does in mode 1 (reject), with the same rules.

To update the rules: download the list from that repository, filter it with `tools/stage-webapps.py --filter-cookie-rules <list.json> webapps/cookies/optout-rules.json`,
check the result (git diff), and change the commit above.

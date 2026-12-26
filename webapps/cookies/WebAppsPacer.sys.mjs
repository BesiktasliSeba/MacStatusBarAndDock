/* This Source Code Form is subject to the terms of the Mozilla Public
 * License, v. 2.0. If a copy of the MPL was not distributed with this
 * file, You can obtain one at https://mozilla.org/MPL/2.0/. */

// WebAppsPacer.sys.mjs -- dynamic commit coalescing for MacStatusBar&Dock web apps.
// Keeps the display's full native refresh rate for all scrolling, touch, wheel,
// pointer, keyboard, video and page animations (0 timers running at rest).
// Coalesces display and layout commits to PACED_HZ only while sustained DOM text
// or element streaming mutates a quiet page that is neither scrolling nor animating.

const PACED_HZ = 15;
const HOLD_FULL_MS = 700;
const HOLD_FLING_MS = 1600;
const WINDOW_MS = 2400;
const MIN_SPAN_MS = 350;
const MIN_TURNS = 3;
const TURN_GAP_MS = 25;
const QUIET_MS = 1600;
const CHECK_CACHE_MS = 200;
const MAX_BADGE_SIDE = 64;
const MAX_BADGE_AREA = 4096;
const MAX_STRIP_HEIGHT = 36;

const activeActors = new Set();
let appliedCoalesce = false;

function applyParentRate(coalesce, prefsSvc) {
  const S = prefsSvc || (typeof Services !== "undefined" ? Services : null);
  if (!S || !S.prefs) {
    return false;
  }
  const want = !!coalesce;
  if (want === appliedCoalesce) {
    return want;
  }
  try {
    const db = typeof S.prefs.getDefaultBranch === "function" ? S.prefs.getDefaultBranch("") : null;
    if (want) {
      if (db) {
        db.setIntPref("gfx.display.max-frame-rate", PACED_HZ);
        db.setIntPref("layout.frame_rate", PACED_HZ);
      }
      if (typeof S.prefs.setIntPref === "function") {
        S.prefs.setIntPref("gfx.display.max-frame-rate", PACED_HZ);
        S.prefs.setIntPref("layout.frame_rate", PACED_HZ);
      }
      if (S.env && typeof S.env.set === "function") {
        S.env.set("MSBD_WEBAPP_PACED_HZ", String(PACED_HZ));
      }
    } else {
      if (db) {
        db.setIntPref("gfx.display.max-frame-rate", 0);
        db.setIntPref("layout.frame_rate", -1);
      }
      if (typeof S.prefs.clearUserPref === "function") {
        for (const k of ["gfx.display.max-frame-rate", "layout.frame_rate"]) {
          try {
            if (typeof S.prefs.prefHasUserValue !== "function" || S.prefs.prefHasUserValue(k)) {
              S.prefs.clearUserPref(k);
            }
          } catch (e) {}
        }
      }
      if (S.env && typeof S.env.set === "function") {
        S.env.set("MSBD_WEBAPP_PACED_HZ", "0");
      }
    }
    appliedCoalesce = want;
  } catch (e) {}
  return appliedCoalesce;
}

let BaseParent = class {};
let BaseChild = class {};
try {
  if (typeof JSWindowActorParent !== "undefined") {
    BaseParent = JSWindowActorParent;
  }
  if (typeof JSWindowActorChild !== "undefined") {
    BaseChild = JSWindowActorChild;
  }
} catch (e) {}

export class WebAppsPacerParent extends BaseParent {
  receiveMessage(msg) {
    if (!msg || msg.name !== "WebAppsPacer:Set") {
      return;
    }
    if (msg.data && msg.data.coalesce) {
      activeActors.add(this);
    } else {
      activeActors.delete(this);
    }
    applyParentRate(activeActors.size > 0);
  }

  didDestroy() {
    if (activeActors.delete(this)) {
      applyParentRate(activeActors.size > 0);
    }
  }

  static resetAll(prefsSvc) {
    activeActors.clear();
    appliedCoalesce = true;
    applyParentRate(false, prefsSvc);
  }
}

export class WebAppsPacerChild extends BaseChild {
  constructor() {
    super();
    this._attached = false;
    this._coalescing = false;
    this._holdFullUntil = 0;
    this._turns = [];
    this._lastTurnAt = 0;
    this._quietTimer = null;
    this._timerArmedAt = 0;
    this._mediaCheckAt = -1000;
    this._mediaActive = false;
    this._mo = null;
    this._win = null;
    this._doc = null;
    this._onInteract = () => this.noteInteraction(HOLD_FULL_MS);
    this._onFling = () => this.noteInteraction(HOLD_FLING_MS);
    this._onVis = () => {
      if (this._docHidden()) {
        this._turns.length = 0;
        this._setCoalesce(false);
      }
    };
  }

  _now() {
    const w = this._win;
    return w && w.performance && typeof w.performance.now === "function"
      ? w.performance.now()
      : Date.now();
  }

  _docHidden() {
    const d = this._doc;
    return !!(d && d.hidden);
  }

  handleEvent(ev) {
    if (!ev) {
      return;
    }
    if (ev.type === "DOMContentLoaded" || ev.type === "pageshow") {
      this._attach();
    } else if (ev.type === "pagehide") {
      this._teardown(true);
    }
  }

  _attach() {
    let win = null;
    let doc = null;
    try {
      win = this.contentWindow;
      doc = this.document;
    } catch (e) {
      return;
    }
    if (!win || !doc || !doc.documentElement) {
      return;
    }
    if (this._attached && this._doc === doc) {
      return;
    }
    this._teardown(false);
    this._win = win;
    this._doc = doc;
    this._attached = true;
    const opts = { capture: true, passive: true };
    try {
      doc.addEventListener("visibilitychange", this._onVis, opts);
      for (const type of ["touchstart", "touchmove", "touchcancel", "wheel", "pointerdown", "keydown"]) {
        win.addEventListener(type, this._onInteract, opts);
      }
      win.addEventListener("touchend", this._onFling, opts);
      const MO = win.MutationObserver || (typeof MutationObserver !== "undefined" ? MutationObserver : null);
      if (MO) {
        this._mo = new MO(() => this.noteMutation());
        this._mo.observe(doc.documentElement, {
          childList: true,
          characterData: true,
          subtree: true,
        });
      }
    } catch (e) {}
  }

  noteInteraction(holdMs) {
    const dur = Number(holdMs) > 0 ? Number(holdMs) : HOLD_FULL_MS;
    this._holdFullUntil = Math.max(this._holdFullUntil, this._now() + dur);
    this._turns.length = 0;
    if (this._coalescing) {
      this._setCoalesce(false);
    }
  }

  _hasActiveMediaOrAnim(now) {
    if (now - this._mediaCheckAt < CHECK_CACHE_MS) {
      return this._mediaActive;
    }
    this._mediaCheckAt = now;
    let active = false;
    const doc = this._doc;
    try {
      if (doc && typeof doc.querySelectorAll === "function") {
        const vids = doc.querySelectorAll("video");
        for (let i = 0; i < vids.length; i++) {
          const v = vids[i];
          if (v && !v.paused && !v.ended && (v.readyState === undefined || v.readyState >= 2)) {
            active = true;
            break;
          }
        }
      }
      if (!active && doc && typeof doc.getAnimations === "function") {
        const anims = doc.getAnimations();
        for (let i = 0; i < anims.length; i++) {
          const a = anims[i];
          if (!a || a.playState !== "running") {
            continue;
          }
          const target = a.effect && a.effect.target;
          if (target && typeof target.getBoundingClientRect === "function") {
            const r = target.getBoundingClientRect();
            const w = Math.max(0, Number(r.width) || 0);
            const h = Math.max(0, Number(r.height) || 0);
            if ((w <= MAX_BADGE_SIDE && h <= MAX_BADGE_SIDE && w * h <= MAX_BADGE_AREA) || h <= MAX_STRIP_HEIGHT) {
              continue;
            }
          }
          active = true;
          break;
        }
      }
    } catch (e) {}
    this._mediaActive = active;
    return active;
  }

  noteMutation() {
    const t = this._now();
    if (this._docHidden() || t < this._holdFullUntil) {
      if (this._coalescing) {
        this._setCoalesce(false);
      }
      return;
    }
    if (this._turns.length && t - this._turns[this._turns.length - 1] < TURN_GAP_MS) {
      if (this._coalescing && t - this._timerArmedAt >= 200) {
        this._armQuietTimer(t);
      }
      return;
    }
    this._lastTurnAt = t;
    this._turns.push(t);
    const cutoff = t - WINDOW_MS;
    while (this._turns.length && this._turns[0] < cutoff) {
      this._turns.shift();
    }
    if (this._turns.length < MIN_TURNS || t - this._turns[0] < MIN_SPAN_MS) {
      return;
    }
    if (this._hasActiveMediaOrAnim(t)) {
      if (this._coalescing) {
        this._setCoalesce(false);
      }
      return;
    }
    this._setCoalesce(true);
    if (!this._quietTimer || t - this._timerArmedAt >= 200) {
      this._armQuietTimer(t);
    }
  }

  _armQuietTimer(now) {
    const win = this._win;
    const setT = (win && win.setTimeout) || (typeof setTimeout === "function" ? setTimeout : null);
    const clrT = (win && win.clearTimeout) || (typeof clearTimeout === "function" ? clearTimeout : null);
    if (!setT) {
      return;
    }
    if (this._quietTimer !== null && clrT) {
      clrT(this._quietTimer);
      this._quietTimer = null;
    }
    this._timerArmedAt = now;
    this._quietTimer = setT(() => {
      this._quietTimer = null;
      const elapsed = this._now() - this._lastTurnAt;
      if (elapsed >= QUIET_MS - 40) {
        this._turns.length = 0;
        this._setCoalesce(false);
      } else {
        this._armQuietTimer(this._now());
      }
    }, QUIET_MS);
  }

  _clearQuietTimer() {
    if (this._quietTimer !== null) {
      const win = this._win;
      const clrT = (win && win.clearTimeout) || (typeof clearTimeout === "function" ? clearTimeout : null);
      if (clrT) {
        try {
          clrT(this._quietTimer);
        } catch (e) {}
      }
      this._quietTimer = null;
    }
  }

  _setCoalesce(want) {
    const next = !!want;
    if (!next) {
      this._clearQuietTimer();
    }
    if (next === this._coalescing) {
      return;
    }
    this._coalescing = next;
    try {
      this.sendAsyncMessage("WebAppsPacer:Set", { coalesce: next });
    } catch (e) {}
  }

  _teardown(notifyParent) {
    this._clearQuietTimer();
    if (this._mo) {
      try {
        this._mo.disconnect();
      } catch (e) {}
      this._mo = null;
    }
    const opts = { capture: true };
    if (this._doc) {
      try {
        this._doc.removeEventListener("visibilitychange", this._onVis, opts);
      } catch (e) {}
    }
    if (this._win) {
      try {
        for (const type of ["touchstart", "touchmove", "touchcancel", "wheel", "pointerdown", "keydown"]) {
          this._win.removeEventListener(type, this._onInteract, opts);
        }
        this._win.removeEventListener("touchend", this._onFling, opts);
      } catch (e) {}
    }
    this._turns.length = 0;
    if (notifyParent && this._coalescing) {
      this._setCoalesce(false);
    } else {
      this._coalescing = false;
    }
    this._attached = false;
    this._win = null;
    this._doc = null;
  }

  didDestroy() {
    this._teardown(false);
  }
}

// ---- WebAppsPages (505): what a hidden web app's pages would lose with the engine's graphics helper ------------------------------------------
// MacStatusBar&Dock ends a hidden web app's graphics helper (110 to 150 MB); the page stays. Lost with it is what only the helper holds: the
// contents of every canvas (2D and 3D), a video's picture, a call. So when the web app hides, every frame is asked ONCE whether it has any of
// these; nothing listens, runs or is created in a page before that. A frame that does not answer in time makes the answer "not sure", and a web
// app that is not sure keeps its helper (common/WebAppHiddenHelperRule.h).
const PAGE_CANVAS = 1;
const PAGE_VIDEO = 2;
const PAGE_CAPTURE = 4;
const PAGE_UNSURE = 8;
const PAGES_ANSWER_MS = 1500;
const PAGES_ENV = "MSBD_WEBAPP_PAGES";
const PAINTED_ENV = "MSBD_WEBAPP_PAINTED";
const PAINTED_WATCH_MS = 5000;
const PAINTED_GAP_MS = 40;
const PAINTED_MOST = 25;

// The engine's allocator marks freed pages as reusable, and iPadOS goes on counting them against the app until they are really given back. The
// engine gives them back (freed pages only, nothing in use, no cache dropped) when its own memory reporter is asked for `resident`.
export function giveBackFreed() {
  try {
    return Cc["@mozilla.org/memory-reporter-manager;1"].getService(Ci.nsIMemoryReporterManager).resident;
  } catch (e) {
    return -1;
  }
}

// One document and the shadow trees in it (its frames answer for themselves).
export function pageBits(root) {
  let bits = 0;
  const all = root.querySelectorAll("*");
  for (let i = 0; i < all.length; i++) {
    const el = all[i];
    const name = el.localName;
    if (name === "canvas") {
      bits |= PAGE_CANVAS;
    } else if (name === "video") {
      if (el.srcObject || !el.paused || el.readyState >= 2) {
        bits |= PAGE_VIDEO;
      }
    }
    const shadow = el.openOrClosedShadowRoot;
    if (shadow) {
      bits |= pageBits(shadow);
    }
  }
  return bits;
}

export class WebAppsPagesParent extends BaseParent {
  receiveMessage(msg) {
    if (msg && msg.name === "WebAppsPages:Painted") {
      pagePainted();
    }
  }
}

export class WebAppsPagesChild extends BaseChild {
  // On the way back only: says when a paint of this page has reached the screen (the engine's own MozAfterPaint: after the graphics helper has
  // shown it), a few times, for five seconds at most.
  watchPaints() {
    this.stopPaints();
    const at = this.docShell && this.docShell.chromeEventHandler;
    if (!at) {
      return;
    }
    const from = Date.now();
    let last = 0;
    let said = 0;
    const heard = () => {
      const now = Date.now();
      if (now - from > PAINTED_WATCH_MS || said >= PAINTED_MOST) {
        this.stopPaints();
      } else if (now - last >= PAINTED_GAP_MS) {
        last = now;
        said++;
        try {
          this.sendAsyncMessage("WebAppsPages:Painted");
        } catch (e) {
          this.stopPaints();
        }
      }
    };
    at.addEventListener("MozAfterPaint", heard, true);
    this.paints = () => at.removeEventListener("MozAfterPaint", heard, true);
  }
  stopPaints() {
    const stop = this.paints;
    this.paints = null;
    if (stop) {
      try {
        stop();
      } catch (e) {}
    }
  }
  didDestroy() {
    this.stopPaints();
  }
  receiveMessage(msg) {
    if (msg && msg.name === "WebAppsPages:Watch") {
      this.watchPaints();
      return undefined;
    }
    if (msg && msg.name === "WebAppsPages:Rest") {
      this.stopPaints();
      return undefined;
    }
    if (msg && msg.name === "WebAppsPages:GiveBack") {
      giveBackFreed();
      return undefined;
    }
    if (!msg || msg.name !== "WebAppsPages:Ask") {
      return undefined;
    }
    let bits = 0;
    try {
      bits = this.document ? pageBits(this.document) : PAGE_UNSURE;
    } catch (e) {
      return PAGE_UNSURE;
    }
    try {
      const svc = Cc["@mozilla.org/mediaManagerService;1"].getService(Ci.nsIMediaManagerService);
      const list = svc.activeMediaCaptureWindows;
      if (list && list.length > 0) {
        bits |= PAGE_CAPTURE;
      }
    } catch (e) {
      bits |= PAGE_UNSURE;
    }
    return bits;
  }
}

// Every frame of every window of the web app. Resolves to the bits; never rejects.
export async function askPages(services, after) {
  let bits = 0;
  const waits = [];
  try {
    for (const win of services.wm.getEnumerator(null)) {
      const browsers = win.document ? win.document.querySelectorAll("browser") : [];
      for (const b of browsers) {
        const top = b.browsingContext;
        if (!top) {
          continue;
        }
        for (const bc of top.getAllBrowsingContextsInSubtree()) {
          const wg = bc.currentWindowGlobal;
          if (!wg) {
            continue;
          }
          if (typeof wg.hasActivePeerConnections === "function" && wg.hasActivePeerConnections()) {
            bits |= PAGE_CAPTURE;
          }
          waits.push(wg.getActor("WebAppsPages").sendQuery("WebAppsPages:Ask").catch(() => PAGE_UNSURE));
        }
      }
    }
  } catch (e) {
    return bits | PAGE_UNSURE;
  }
  if (!waits.length) {
    return bits | PAGE_UNSURE;
  }
  const late = new Promise(done => after(PAGES_ANSWER_MS, () => done(null)));
  const got = await Promise.race([Promise.all(waits), late]);
  if (!got) {
    return bits | PAGE_UNSURE;
  }
  for (const g of got) {
    bits |= typeof g === "number" ? g : PAGE_UNSURE;
  }
  return bits;
}

let pagesTurn = 0;
let pagesEnv = null;
// Every web app window's own page (not its frames): one message.
function tellPages(services, name) {
  try {
    for (const win of services.wm.getEnumerator(null)) {
      for (const b of win.document ? win.document.querySelectorAll("browser") : []) {
        const wg = b.browsingContext && b.browsingContext.currentWindowGlobal;
        if (wg) {
          wg.getActor("WebAppsPages").sendAsyncMessage(name);
        }
      }
    }
  } catch (e) {}
}
function pagePainted() {
  if (pagesEnv) {
    pagesEnv.set(PAINTED_ENV, String(Date.now()));
  }
}
export function pagesHidden(services, after) {
  const turn = ++pagesTurn;
  services.env.set(PAGES_ENV, "");
  pagesEnv = null;
  tellPages(services, "WebAppsPages:Rest");
  return askPages(services, after).then(bits => {
    if (turn === pagesTurn) {
      services.env.set(PAGES_ENV, Date.now() + ":" + bits);
      giveBackFreed();
      tellPages(services, "WebAppsPages:GiveBack");
    }
  });
}
export function pagesShown(services) {
  pagesTurn++;
  services.env.set(PAGES_ENV, "");
  services.env.set(PAINTED_ENV, "");
  pagesEnv = services.env;
  tellPages(services, "WebAppsPages:Watch");
}

// ---- WebAppsNotify (570): a web app's notifications and the number on its icon ---------------------------------------------------------------
// Only with the web app's Notifications and Badges switch on. The app's own process asks iPadOS, shows and counts (appbridge/WebAppNotify.m);
// here is what only the engine can do: the two badge calls this engine does not have, the answer it keeps for each website, the service worker
// behind a notification from before the web app's last start, and the word that website data was cleared.
const NOTIFY_PERM = "desktop-notification";
const CLEARED_FLAGS = 1 | 16 | 64 | 512;   // (cookies, storage: what "Clear Cookies and Website Data" always takes; permissions; everything)

// The argument of setAppBadge as the standard reads it (a whole number from 0 to 2^53 - 1): -1 without one (only a mark), null when it is none.
export function badgeCount(value) {
  if (value === undefined) {
    return -1;
  }
  let n = NaN;
  if (typeof value !== "bigint" && typeof value !== "symbol") {
    try {
      n = Math.trunc(Number(value));
    } catch (e) {}
  }
  return Number.isFinite(n) && n >= 0 && n <= Number.MAX_SAFE_INTEGER ? n + 0 : null;
}

export class WebAppsNotifyParent extends BaseParent {
  receiveMessage(msg) {
    const count = msg && msg.name === "WebAppsNotify:Badge" && msg.data ? msg.data.count : null;
    if (!notifyBus || !Number.isInteger(count) || count < -1) {
      return;
    }
    let url = "";
    try {
      url = this.manager.documentPrincipal.URI.spec;   // (the page's own address, never what the page says it is)
    } catch (e) {
      return;
    }
    notifyBus.sendRequest("MSBDWebApp:Badge", { count, url });
  }
}

export class WebAppsNotifyChild extends BaseChild {
  handleEvent(ev) {
    if (ev && ev.type === "DOMWindowCreated") {
      this.addBadgeCalls(this.contentWindow);
    }
  }
  addBadgeCalls(win) {
    if (!win || !win.isSecureContext) {
      return;
    }
    const to = win.Navigator && win.Navigator.prototype;
    if (!to || "setAppBadge" in to) {
      return;
    }
    const answer = count =>
      new win.Promise((resolve, reject) => {
        if (count === null) {
          reject(new win.TypeError("The badge's number is not a whole number from 0."));
          return;
        }
        try {
          this.sendAsyncMessage("WebAppsNotify:Badge", { count });
        } catch (e) {}
        resolve();
      });
    Cu.exportFunction(contents => answer(badgeCount(contents)), to, { defineAs: "setAppBadge" });
    Cu.exportFunction(() => answer(0), to, { defineAs: "clearAppBadge" });
  }
}

let notifyServices = null;
let notifyBus = null;
function notifyPerms() {
  return notifyServices.perms.getAllByTypes([NOTIFY_PERM]);
}
// The answer kept for each website against the web app's one answer (iPadOS's settings may have changed since).
async function notifySite(p) {
  let want = null;
  try {
    want = await notifyBus.sendRequestForResult("MSBDWebApp:Site", { url: p.principal.URI.spec });
  } catch (e) {}
  if (want === 0) {
    notifyServices.perms.removePermission(p);
  } else if ((want === 1 || want === 2) && want !== p.capability) {
    notifyServices.perms.addFromPrincipal(p.principal, NOTIFY_PERM, want, notifyServices.perms.EXPIRE_NEVER);
  }
}
export async function notifyCheck() {
  for (const p of notifyPerms()) {
    await notifySite(p);
  }
}
// The app layer's own list of websites still has answers from before the switch and writes them back at every page's start.
const notifyKept = {
  observe(p, topic, what) {
    const kept = what === "added" || what === "changed" ? p.QueryInterface(Ci.nsIPermission) : null;
    if (kept && kept.type === NOTIFY_PERM) {
      notifySite(kept).catch(() => {});
    }
  },
};
function notifyForgetSites() {
  for (const p of notifyPerms()) {
    notifyServices.perms.removePermission(p);
  }
}
// A tap on a notification from an earlier start: its website's service worker gets the click. Without one in the engine's list the web app has
// just opened, and that is all (the engine's own fallback would load the website's front page over the one the web app starts with).
async function notifyTapped(id, site) {
  const p = notifyPerms().find(x => x.capability === 1 && [x.principal.URI.hostPort, x.principal.URI.host].includes(site));
  if (!p) {
    return false;
  }
  const kept = await Cc["@mozilla.org/notificationStorage;1"].getService(Ci.nsINotificationStorage).getById(p.principal.origin, id);
  if (!kept) {
    return false;
  }
  await Cc["@mozilla.org/notification-handler;1"].getService(Ci.nsINotificationHandler).respondOnClick(p.principal, id, "", true);
  return true;
}
// A service worker's clients.openWindow (a notification's click): in the web app's own window, for an address of the web app. This app layer
// has no answer for it, so the call always failed.
async function notifyOpen(url, callback) {
  let name = null;
  try {
    if (await notifyBus.sendRequestForResult("MSBDWebApp:Inside", { url })) {
      for (const win of notifyServices.wm.getEnumerator(null)) {
        if (win.name && win.browser && win.browser.browsingContext) {
          name = win.name;
          break;
        }
      }
    }
  } catch (e) {}
  if (callback) {
    callback.onSuccess(name ? { isOpen: true, sessionId: name } : null);
  }
}
export const notifyListener = {
  onEvent(event, data, callback) {
    if (event === "MSBDWebApp:Tap") {
      notifyTapped(String(data.id), String(data.site)).catch(() => {});
    } else if (event === "GeckoView:ServiceWorkerOpenWindow") {
      notifyOpen(String(data.url), callback);
    } else if (data && data.flags & CLEARED_FLAGS) {   // (GeckoView:ClearData, GeckoView:ClearBaseDomainData; the engine's own listener clears)
      notifyForgetSites();
      notifyBus.sendRequest("MSBDWebApp:Cleared", {});
    }
  },
};
// (Only with the switch on.)
export function notifyStart(services, bus) {
  notifyServices = services;
  notifyBus = bus;
  bus.registerListener(notifyListener, ["MSBDWebApp:Tap", "GeckoView:ServiceWorkerOpenWindow", "GeckoView:ClearData", "GeckoView:ClearBaseDomainData"]);
  services.obs.addObserver({ observe() { notifyCheck().catch(() => {}); } }, "application-foreground");
  services.obs.addObserver(notifyKept, "perm-changed");
  notifyCheck().catch(() => {});
  bus.sendRequest("MSBDWebApp:Ready", {});
}

export const WebAppsPacerConstants = {
  PACED_HZ,
  HOLD_FULL_MS,
  HOLD_FLING_MS,
  WINDOW_MS,
  MIN_SPAN_MS,
  MIN_TURNS,
  TURN_GAP_MS,
  QUIET_MS,
  MAX_BADGE_SIDE,
  MAX_BADGE_AREA,
  MAX_STRIP_HEIGHT,
  applyParentRate,
};

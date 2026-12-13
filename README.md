<div align="center">

<img src="web/logo.png" alt="BarTab logo" width="120" />

# BarTab

**Know what you're paying before you go.**

Crowdsourced drink prices at bars, reported by people who were standing at the bar.

[![Website](https://img.shields.io/badge/website-bartap.info-orange)](https://bartap.info)
![Platform](https://img.shields.io/badge/platform-iOS%2016.2%2B-blue)
![Swift](https://img.shields.io/badge/Swift-SwiftUI-F05138)
![Backend](https://img.shields.io/badge/backend-Supabase-3ECF8E)

[**Website**](https://bartap.info) · [About](https://bartap.info/about) · [Privacy](https://bartap.info/privacy) · [Terms](https://bartap.info/terms) · [Support](mailto:support@bartap.info)

</div>

---

<p align="center">
  <img src="web/screenshots/discover.png" width="19%" alt="Discover" />
  <img src="web/screenshots/mapview.png" width="19%" alt="Map" />
  <img src="web/screenshots/barview.png" width="19%" alt="Bar page" />
  <img src="web/screenshots/compare.png" width="19%" alt="Compare" />
  <img src="web/screenshots/group.png" width="19%" alt="Groups" />
</p>

## About

The same pint can cost twice as much two streets apart, and you usually only find out when the bill arrives. BarTab is an iOS app where people report what they actually paid, so you can check before you order.

Every price on the map was reported by someone who paid it. Nothing is scraped and nothing comes from old menu photos. The app is free, has no ads, and bars can't pay to rank higher.

**Coming soon to the App Store.** Leave your email at [bartap.info](https://bartap.info) and you'll get a note when it's available in your city.

## Features

- Nearby bars on a map or in a list, filterable by distance, vibe and outdoor seating
- Price comparison for beer, wine and cocktails, with price history
- Price-per-100 ml normalisation so a 3 dl and a 5 dl pour can be compared fairly
- A coverage overview that shows which nearby areas still need price reports
- Reporting a price takes about ten seconds, with recent prices to confirm or reuse
- Price alerts when a nearby bar hits the price you set
- Following friends to see where they've been
- Group polls and bar hop planning for nights out
- Badges, a passport of visited bars and a leaderboard
- A home screen widget
- English, German, French and Italian

### How prices stay current

Older reports get a "still accurate?" prompt that anyone can confirm or correct, and prices nobody confirms for a while drop down in search. Prices are self-reported and not checked with the venues, so treat them as a good guess rather than a promise.

## Tech

- **App:** Swift, SwiftUI, MapKit, WidgetKit
- **Backend:** [Supabase](https://supabase.com) for auth, database and Edge Functions
- **Edge Functions:** TypeScript on Deno (`waitlist`, `price-alert`, `create-payment-intent`)
- **Payments:** Stripe, for the optional tip jar (fixed, server-validated tip amounts)
- **Website:** plain HTML and CSS in `web/`, served by nginx on Coolify behind Cloudflare
- **CI:** GitHub Actions builds the app on every push to `main` and `dev`

```
BarTab/              the iOS app
BarTabWidget/        home screen widget
BarTabTests/         unit tests
BarTabUITests/       UI tests
supabase/functions/  Edge Functions
web/                 the site at bartap.info
scripts/             maintenance scripts
```

## Running it yourself

You need a Mac with Xcode. The app targets iOS 16.2 and up.

```bash
git clone https://github.com/Swissschoggi/BarTab.git
cd BarTab
open BarTab.xcodeproj
```

Pick the BarTab scheme and run it on a simulator. To run the unit tests:

```bash
xcodebuild test \
  -project BarTab.xcodeproj \
  -scheme BarTab \
  -destination 'platform=iOS Simulator,name=iPhone 15'
```

The app talks to a Supabase backend. To use your own, set `projectURL` and `anonKey` in `BarTab/Models/SupbabaseClient.swift`. The tip jar also needs a Stripe publishable key in the same file, which you can leave empty if you don't need it. Keep secret keys (Supabase service role, Stripe secret) out of the repo and in your Supabase function secrets.

To deploy the Edge Functions:

```bash
supabase functions deploy waitlist
# Database Webhooks cannot send a JWT, so the caller is authenticated with a
# shared secret header instead (see the file header for setup).
supabase functions deploy price-alert --no-verify-jwt
supabase functions deploy create-payment-intent
```

`price-alert` needs a `PRICE_ALERT_WEBHOOK_SECRET` secret and a matching
`x-webhook-secret` header on the Database Webhook; without both, the function
rejects every request. `create-payment-intent` allows no browser origin by
default — add `ALLOWED_ORIGINS` only if a web client starts calling it.

To look at the website, open `web/index.html` in a browser.

### Secret scanning

Commits are scanned for keys and tokens before they land:

```bash
git config core.hooksPath .githooks   # enable the pre-commit hook (once per clone)
```

The hook at `.githooks/pre-commit` uses [gitleaks](https://github.com/gitleaks/gitleaks)
when it is installed and falls back to a built-in pattern check otherwise.
`.github/workflows/secret-scan.yml` runs the same scan in CI. Configuration
lives in `.gitleaks.toml`.

### Deploying the website

The site is static HTML and CSS in `web/`, served by nginx from a Coolify VPS behind Cloudflare.

- Coolify: Build Pack **Dockerfile**, base directory `web`, exposed port `80`. `web/Dockerfile` and `web/nginx.conf` handle clean URLs, caching, gzip, security headers and the `www` redirect.
- Add `www.bartap.info` to the Coolify app's domains so nginx can redirect it to the apex; otherwise use a Cloudflare Redirect Rule for the same thing.
- The canonical host is `https://bartap.info` (no `www`). Every page's canonical tag, the sitemap and `llms.txt` use it.
- The waitlist form posts to the Supabase `waitlist` edge function from the browser. Set its `ALLOWED_ORIGINS` secret to the origins you serve the site from.

## Privacy

Location is only used with your permission, to show nearby bars and to check you were close enough to submit a price. BarTab doesn't build a location history tied to your account. See the [privacy policy](https://bartap.info/privacy) and [terms](https://bartap.info/terms).

## Contributing

Bug reports and ideas are welcome, just open an issue. For bigger changes, please open one first so we can talk it through.

## Contact

Questions, or a price that's clearly wrong: [support@bartap.info](mailto:support@bartap.info)

Built in Zürich.

## AI notice

BarTab is heavily vibe-coded. Most of the app, the backend functions, the website and this README were written with AI assistants (including Claude) and directed, tested and reviewed by the maintainer rather than written line by line by hand.

Early development. BarTab is not on the App Store yet: I can't afford Apple's yearly developer fee right now. If you'd
like to help, you can donate at https://ko-fi.com/bartap.

## License

Copyright © 2026 Swissschoggi. All rights reserved.

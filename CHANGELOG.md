# Changelog

All notable changes to BarTab are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added
- Website: new `/about` page (why the app exists, how prices stay current, who builds it)
- Website: `llms.txt`, AI-crawler-friendly robots rules, HowTo and richer Organization/WebPage structured data
- Website: `web/Dockerfile` + `web/nginx.conf` for the Coolify deployment (security headers, caching, gzip, clean-URL and `www` redirects)

### Changed
- Website: canonical host standardised on `bartap.info`; `www` redirects to the apex domain
- Website: home title, description and hero copy now target "drink prices at bars near you"
- Website: removed the Zürich-only `/zurich` guide; the site now speaks to a global audience
- Website: branded consistently as BarTab (Bartap kept as an alternate name in structured data)

### Fixed
- Website: removed a placeholder App Store link and `apple-itunes-app` meta pointing at `id0000000000`
- Website: waitlist form calls the Supabase edge function directly, fixing signups that 404'd through `/api/waitlist`
- Website: `/zurich` price table reflows on mobile, and the page no longer clips horizontally
- Website: added a `<main>` landmark, underlined in-text links, and fixed the ToC highlight on the new pages
- Website: copy edit across all pages to remove AI-sounding phrasing and repair punctuation
- Website: `apple-app-site-association` bundle ID corrected to `com.bartap.ios` and served as `application/json`
- Website: removed Vercel analytics snippets and `vercel.json`, which never applied on the Coolify host

## [1.1.1] - 2026-10-28

### Changed
- Made "For you" deals togglable instead of always visible
- Fixed badge wrapping in Discovery
- Show stale prices on the map
- Improved Bars tab search and parity with Drinks tab

## [1.1.0] - 2026-10-28

### Added
- Price alerts for saved bars
- Live location sharing with friends
- Groups, polls, and events
- "For you" feed of personalized drink deals
- Best-value sort in Discovery
- Price freshness decay (stale prices dimmed)
- Proximity check for bar check-ins

### Changed
- Waitlist signups now route through a same-origin Vercel function to avoid CORS

### Fixed
- Waitlist duplicate email submissions no longer return HTTP 500
- Screenshot references corrected to `.png`

## [1.0.0] - 2026-09-23

### Added
- Initial iOS app: bar discovery, drink prices, price submission
- Crowdsourced price verification
- User profiles, follows, and bar ratings
- Supabase backend with Row-Level Security
- Marketing website with waitlist signup

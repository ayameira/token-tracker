# Token Tracker

A pixel-art macOS menu bar app that shows how much quota you have left in
Claude, Codex (ChatGPT), and Gemini in Antigravity. The orange percentage is
Claude’s five-hour quota, purple is Codex’s weekly quota, and blue is Gemini’s
five-hour quota.

<p align="center">
  <img src="docs/previews/menu-bar-overview.png" alt="Three menu bar percentages above the open Token Tracker popover, which shows five-hour and weekly quotas for Claude, Codex, and Gemini in Antigravity" width="420">
</p>

> **Unofficial tool** — not affiliated with or endorsed by Anthropic, OpenAI, or Google.
> It reads only your own usage data and relies on undocumented internals (see
> [Disclaimer](#disclaimer)), which may change without notice and break the
> app. Use at your own risk.

Click the menu bar item to see each service’s five-hour and weekly windows,
with reset times and plan badges when available. A full bar means 100% of the
quota remains. Bars turn yellow at 40% left and red at 15%. Under Gemini, open
**Token totals** to see recorded usage for today and the last seven days.

Refresh cadence: local files are checked every ~15 seconds. Claude usage is
requested directly every **60 seconds while active**, or every **5 minutes
when idle**. Recent keyboard/mouse activity (idle-time metadata only) or Claude
Code transcript writes count as activity. Opening the menu or clicking ⟳
requests a fresh reading with a 15-second cooldown. Server `Retry-After` and
failure backoff always take precedence, including for manual refresh.

Claude shows `LIVE · AS OF …` for a successful API reading, or
`DESKTOP SNAPSHOT · AS OF …` for a local fallback. The footer's `CHECKED` time
means the tracker ran; it does not change the age of the displayed data.

To change the active interval (minimum 30 seconds), run and restart the tracker:

```sh
defaults write local.tokentracker ClaudePollSeconds -int 60
```

## Where the data comes from

- **Claude live usage** — reads only the encrypted `sessionKey` cookie for
  `claude.ai` from Claude Desktop's local cookie database, decrypts it using
  `Claude Safe Storage` in macOS Keychain, and requests
  `https://claude.ai/api/organizations/{orgId}/usage?skip_spend=1`. The initial
  `/api/organizations` request validates the organization against Desktop's
  latest history sample. Multiple organizations are never selected arbitrarily.
  Membership is rechecked when the session cookie or selected organization changes.
  Cookie values and the decryption key remain in memory; no secret is logged or
  written to disk. Requests disable redirects, disk caching, and shared cookies.
- **Claude Desktop fallback** — reads five-hour (`fh`) and weekly (`sd`) samples
  from `~/Library/Application Support/Claude/plan-usage-history.json`. Desktop's
  background interval is normally 15 minutes; recent usage-tray interaction can
  shorten it to 5 minutes. The file has a 4½-minute minimum write interval in the
  inspected app version. It has no reset timestamps.
- **Gemini quota** — runs the installed Antigravity CLI’s
  `agy -p /usage --output-format json` command and displays the five-hour and
  weekly quotas and reset times it returns. Automatic checks resume after
  90 seconds on success or three minutes on failure. Opening the menu or
  clicking ⟳ can refresh sooner, once 30 seconds have passed since the last attempt.
- **Gemini token totals** — the Token totals menu sums input, cached-input and output tokens reported
  on Gemini planner responses in `~/.gemini/antigravity/brain/*/.system_generated/logs/transcript.jsonl`.
  The menu shows today's breakdown and a
  total for today plus the previous six calendar days, using the Mac's time zone.
  Only locally retained steps tagged with a Gemini model count. Missing model
  labels, other providers, and mirrored full transcripts are excluded.
  These figures measure recorded token volume. Account quotas and billing are separate.

  <p align="center">
    <img src="docs/previews/gemini-token-totals.gif" alt="Opening Token Tracker and selecting Token totals under Gemini to see today's input, cached input, and output counts and the seven-day total" width="420">
  </p>

- **Codex** — reads rate-limit events from the 16 most recently modified
  session logs under `~/.codex/sessions/`. It uses the latest reading for
  each overall or model-specific limit and groups windows by duration. Each
  bar shows the lowest remaining percentage reported for that duration.

When a Claude or Antigravity quota check fails, the tracker keeps the newest
available reading with its original timestamp and an error note. For Claude,
it rereads the Desktop cookie on each attempt to pick up login renewal.
If a Codex window's reset time has passed, it shows 0% used (`WINDOW RESET`).

## Build & run

```sh
./make-app.sh          # swift build + assemble TokenTracker.app
open TokenTracker.app
```

Requires macOS 13+ and Xcode command line tools (Swift 5.9+). For live Gemini
quota, the tracker looks for `agy` in `~/.gemini/bin`, `~/.local/bin`,
`/opt/homebrew/bin`, or `/usr/local/bin`. Gemini token totals are read
separately from local Antigravity transcripts.

Open `TokenTracker.app` from Finder to bring up the usage window, or click the
menu-bar readout for the popover. Closing the window keeps the tracker running.
The power button quits the app.

Click ⟳ to grant access to **Claude Safe Storage** when prompted by macOS.
Background checks never trigger Keychain prompts. The decryption key is reused
in memory for that run; a new build or changed Keychain permissions can require
another grant. Without access, local Desktop history remains available.

Validation:

```sh
swift test
.build/debug/TokenTracker --check-gemini   # token totals from local transcripts
.build/debug/TokenTracker --check-claude --allow-keychain-prompt
# Two real reads 60 seconds apart; prints only percentages and status:
.build/debug/TokenTracker --check-claude --allow-keychain-prompt --repeat
```

## Start at login

System Settings → General → Login Items → "+" → select `TokenTracker.app`.

## Disclaimer

Token Tracker is an independent project. Its usage readings depend on the
following provider interfaces and local formats, which may change without notice.

- Claude Desktop's local history and Chromium cookie formats, its Safe Storage
  Keychain item, and Claude's private organization/usage endpoints.
- The Codex CLI's local session-log format under `~/.codex/sessions/`.
- The Antigravity CLI’s `/usage` response and local planner transcript format.

## Limitations

- macOS 13+ only, and build-from-source: the bundle is ad-hoc signed, not
  notarized, so there is no downloadable release.
- The web endpoint can rate-limit requests or present a Cloudflare challenge.
  The tracker backs off and labels retained data; one successful probe does not
  guarantee future availability.
- A Desktop-history fallback may lag by 15 minutes or more. Signing out of
  Claude removes live access until you sign in again.
- Codex data is only as fresh as the last logged `token_count` event — if you
  haven't used Codex recently, the numbers reflect that older session.

## License

[MIT](LICENSE)

# ADR 0001: Sign in through the official tools

Status: Accepted. Scenarios in `docs/features/connect.feature`.

## Context

Summaries and answers can be written by This Mac (Apple's model), by Claude through Claude Code, and by ChatGPT through Codex on this Mac. Before this, Puma only checked that `claude` was installed, not that it was signed in, and had no way to sign in. People want one button that takes them through the provider's own sign-in and back, and they want the writer they enabled to write, with nothing cut off.

Anthropic's terms for Claude Code say developers "may not collect, store, or intermediate Claude.ai credentials or session tokens" (code.claude.com/docs/en/legal-and-compliance). OpenAI asks for its products to be named in words, not with its logos (openai.com/brand).

## Decision

1. **Puma has no sign-in of its own.** It runs the provider's own command line, unmodified. No client id and no OAuth code of Puma's. A missing command line is a step the card shows, with the official install page.
2. **Claude: the person's own Claude Code.** Connect runs `claude auth login`, Anthropic's own flow, which opens claude.ai. Puma stores and passes no Claude token, and reads `claude auth status` only. If the command line asks for a code on its input, Puma's Paste (or the clipboard, when the person comes back) hands that one code to it and keeps nothing. Summaries are written by the same unmodified `claude`, through the person's own subscription on their own Mac: no tools, settings, hooks or saved session.
3. **ChatGPT: Codex on this Mac.** Connect runs `codex login --device-auth` in a Codex home of Puma's own, whose `config.toml` sets `cli_auth_credentials_store = "keyring"`, so Codex keeps the login in the Keychain and no file holds it. It shows a code for auth.openai.com/codex/device that lasts 15 minutes; `codex login status` says 0 signed in, 1 not. When Puma's home is not signed in but the person's own Codex is, Connect finishes at once with theirs when their own `codex login status` finds a login and it is the only one, in the Keychain or in a file; with one in each, which may be two accounts, Puma does not guess and signs in in its own home. Summaries run `codex exec` with no tools, files, rules, settings or saved session, in an empty folder it may only read; since that leaves out the home's settings, it is told where that home keeps its login (`cli_auth_credentials_store`): the Keychain for Puma's own; for the person's, the one place where `codex login status`, told to look only there, finds their login. Status and summary look in the same place, and Puma reads no settings or login file of the person's. So a refreshed login is saved where their own `codex` looks, and nobody is signed out.
4. **Connected is the person's word, signed in is the tool's.** Preferences keep which providers the person connected, nothing else. Connecting makes that provider the writer; Disconnect stops sending at once and signs nobody out of anything. A provider that is connected but not chosen sends nothing.
5. **The flow is one enum in PumaCore**, `SignIn`, with a pure `next(event, at:)`: idle, checking, opening, waiting (a code to paste, or a code to enter with its expiry), checking the code, signed in, failed (missing tool, no network, took too long, signed out of a provider the person connected, refused with the tool's reason) and cancelled. A wrong code waits again for another. A step carries only what it has, so an impossible step does not compile. The port is `SignInTool`; its adapter `CLISignIn`, its stand-in `ScriptedSignIn`.
6. **One prompt, one path.** `WritingTask.summary(of:)` with `Material.meeting` is the only prompt and the only material for all three writers, and questions use the same writer. The material is `Material.Parts`: what is known (the meeting, guests and the person's notes) and what was said, read by every writer as one text. The whole transcript goes in; Apple's model, which reads a few pages at a time, boils down every piece of what was said in turn and keeps what is known as it is. A summary that takes longer than `Patience.summary` is stopped and says so; the note is kept. A list of meetings too long to read says how many it leaves out.
7. **Names in words.** Each provider is named in plain text with a neutral symbol, never a logo, and ChatGPT is worded as "ChatGPT, through Codex on this Mac". What is sent is said first, in one place (`Provider.material`, inside `Provider.sent`), wherever a writer can be picked; on the page Agents once, above the cards. NOTICE.md says Claude and ChatGPT are trademarks of their owners and Puma is not affiliated.

## Consequences

- No token in preferences, a file Puma writes, a log, a process argument or a picture. `SecItem` is not used: Codex and Claude Code keep their own logins.
- The command lines read the settings window being shown, never a timer: `status` is asked when Agents shows and once at start.
- With the person's own Codex home, Codex may still read what that home holds besides its settings, such as its own AGENTS.md. Connecting in Puma gives Puma's own home, which holds nothing else, and it goes first.
- Puma ignores a broken pipe, so a command line that stops before it read the meeting is a trouble the note shows, not a crash.
- The window comes back after the browser the same way it comes back after macOS's questions.
- Tests run every flow against stand-in command lines; the real sign-in is only ever the person's own click.

## Gates

| Gate | Checked by |
|---|---|
| Every `SignIn` transition: cancel, wrong code, no network, took too long, already signed in | `SignInTests` in PumaCoreTests |
| The command lines' own words are read: page, code, expiry, success, wrong code, offline | `CLISignInTests` with stand-in `claude` and `codex` |
| Enabled means it writes; Disconnect, Off and not chosen send nothing | `ConnectTests` in PumaUITests |
| The whole invented hour arrives; each trouble says why | `WriterTests` with stand-ins |
| Each writer for real, with the invented hour only | `PumaCheck write claude|chatgpt|mac` |
| Cards in the walk | `make walk` pictures `32-settings-summaries`, `33-connect-chatgpt`, `34-claude-signed-out` |

## Revisions

- 2026-12-30, Proposed: Claude through `claude setup-token`, the token in the Keychain through a `SecretStore` port.
- 2026-12-30, Accepted: Claude through `claude auth login` with no token in Puma, after Anthropic's terms; `SecretStore` and the Keychain adapter dropped. Codex may use the person's own login. One prompt for every writer.
- 2026-12-31, Revised after a second review: `SignIn.Failure.signedOut` for a connected provider whose command line signed out; `Material.Parts` instead of finding the transcript by its heading; a time limit on a summary; Puma's Codex home holds exactly its Keychain setting before every sign-in; the person's Codex is used only when `codex login status` finds exactly one login, in the Keychain or in a file, and then with that one; Puma reads none of their files.

# Overnight features: shared rules

Baseline commit: 4aed77f. Roblox game "Last Bus" (published as The Night Caller), Luau, built by Lune.

## Owner's rules
- Difficulty stays exactly as it is now. New features may scare, not make a night deadlier or easier overall.
- The killer is only ever called "The Night Caller".
- Bloodless, suitable for Roblox. Every attack still starts from his ordinary stare (Keeper), never from a new feature.
- Rounds start only when the host presses Start round. Don't touch that flow.
- Never publish the place, upload assets, push to git, or read/print any API key.
- Classic nights only unless your brief says otherwise. Hunter mode must be unaffected.

## Shared folder
All agents work in this one checkout. No worktrees, no branch switching, no stash, reset, checkout or clean.
- Your feature lives in your own new files. New files in src/server, src/client and src/shared are built automatically
  (Name.server.luau = Script, Name.client.luau = LocalScript, Name.luau = ModuleScript).
- Edits to shared files (Rounds, Keeper, Nightfall, Score, Config, Events, Regions, Haunts) must be small hooks. Re-read
  the lines right before each edit, use targeted edits, and never rewrite or reformat the file.
- assets/ and art/ belong to Astra. Build any small prop you need from code in your own files.
- Commit after each working step: `git commit -m "..." -- <only the paths you changed>`. Never `git add -A`.
  End the message with: Co-Authored-By: Claude Code <noreply@anthropic.com>

## Shared state (ReplicatedStorage.Night attributes)
- `Quiet` (number): server time until which optional scares hold off. Owned by the Director. 0 or nil = no hold.
- `ScareAt` (number): server time of the last optional scare. Any feature that stages one sets it.
- Before staging an optional scare, check now >= (Quiet or 0) and now - (ScareAt or 0) >= 12.
- The Director may ask for a double by setting player attribute `DoubleWanted` to a server time (valid for 20 s). The
  Double feature clears it when it acts. It must also work on its own if the Director never asks.
- Eliminated players: Status "Taken"/"Out" as Rounds defines them; "Escaped" players are not eliminated.

## Building and testing
- Build your own place: `tools/lune.exe run build LastBus_<Feature>.rbxl`. Never write LastBus.rbxl.
- Test: `pwsh -NoProfile -File scripts/runall.ps1 -Place <place> -Tests <name> -Agent <Feature> -Max 230`. Studio is
  shared through tools/studio.lock and a long regression is using it, so expect waits. Check syntax first with
  tools/luau-analyze.exe or luau-compile.exe, and run Studio only when you have something worth testing.
- Hidden Studio clients can receive zero render frames. See tests/frameDriver.luau and scripts/frameTests.ps1
  (it takes tests named x_*). Name your test x_<feature>.luau, modelled on tests/x_fear.luau.
- New behaviour stays off under workspace attribute LastBusTest unless `<Feature>InTests` is set, as Haunts does.
- All server remotes validate type, rate, phase and role. The server decides; clients only draw.
- Clean up on phase change, round reset, player leaving and character respawn.

## Report
Finish with: what players will see, files changed, hooks added to shared files, test output line, and anything unverified.

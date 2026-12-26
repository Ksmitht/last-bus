# Polish pass: shared rules

Baseline: LastBus_X6.rbxl. Read notes/overnight-contract.md first. Its owner's rules, shared-folder, building, testing and
report sections all apply, with the changes below.

## Owner's request
Guided first night, phone performance, sound captions and Roblox friend invites. Polish, not new content.

## Who owns what
| Agent | Work | New files |
| --- | --- | --- |
| Guide (Opus) | Guided first night | src/client/FirstNight.client.luau, tests/x_guide.luau |
| Captions (Opus) | Sound captions and their setting | src/client/Captions.client.luau, tests/x_captions.luau |
| Reach (Opus) | Friend invites, then runtime culling and GUI counts | src/client/Invite.client.luau, src/client/Cull.client.luau, tests/x_invite.luau, tests/x_cull.luau |
| Astra | Fewer parts and lights in the built world | assets/, art/, build geometry |

If you need something in another agent's area, put it in your report. Don't edit it.

## Rules for everyone
- No change to difficulty: AI, sight lines that matter, timers, loot, noise, speeds, hiding places and routes stay as they are.
- No new sound may be added or uploaded.
- UI: phone first. Check 667x375, 844x390, 1024x768 and 1280x720. Nothing may cover the touch controls, stamina, prompts or
  the Afterlife bar, or each other: guide prompts sit top centre, captions sit bottom centre above the prompts.
  Support keyboard, controller and touch wording, and respect ReducedMotion.
- Saved settings go through the existing Setting signal and Progress.luau whitelist. Old saves must load unchanged.
- Each feature is a no-op in Studio tests under LastBusTest unless its own <Feature>InTests attribute is set.
- Fixed limits in tests stay as they are. Report the numbers instead.
- Build only your own place, LastBus_<Agent>.rbxl. x_* tests run one per call:
  `& ./scripts/frameTests.ps1 -Place <place> -Tests x_name`. Older tests go through scripts/frameSuite.ps1. Four agents
  share tools/studio.lock, so run only what covers your change. The lead runs the full regression afterwards.

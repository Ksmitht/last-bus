# Last Bus

A co-op Roblox horror game. The power is out in Briar Glen, and the last bus won't leave until the lights come back on. Search dark houses for fuse boxes, light every district and get out before the Night Caller finds you. See [DESCRIPTION.md](DESCRIPTION.md) for the full pitch.

## Layout

| Path | What it holds |
| --- | --- |
| `src/` | Game code: `server/`, `client/` and `shared/` scripts plus the core modules (Keeper AI, Nightfall, Rounds, Score) |
| `build.luau` | Builds the town place |
| `assets/` | Procedural meshes and textures (`.glb`, `.png`) with the scripts that generate them, plus `manifest.json` |
| `art/` | Icon, thumbnails and badge art (HTML/JS sources and rendered PNGs) |
| `scripts/` | Asset uploader (Roblox Open Cloud) and test runner |
| `tests/` | Studio RunScript tests |
| `notes/` | Development notes |

## Running the tests

`studio.ps1 <test>` runs `tests/<test>.luau` in a hidden Roblox Studio and writes the log to `tools/<test>.log`. `scripts/runall.ps1 -Place <place>.rbxl -Tests a,b,...` runs several tests one at a time. If hidden Studio never draws a frame on your PC, use `scripts/frameSuite.ps1` (or `scripts/frameTests.ps1` for the `x_` tests), which drives the render callbacks in a temporary copy of each test.

## Uploading assets

`scripts/upload.luau` runs under [Lune](https://github.com/lune-org/lune). It needs:

- `LASTBUS_CREATOR_ID`: your Roblox user id
- an Open Cloud API key in `%LOCALAPPDATA%/LastBus/opencloud.key`, or a path to one in `LASTBUS_KEYFILE`

The ids in `src/shared/AssetIds.luau` point to the assets as they're already uploaded.

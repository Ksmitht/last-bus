--!nocheck
-- Last Bus asset uploader (Opus-P). Uploads assets/manifest.json entries to Roblox through Open Cloud and writes
-- src/shared/AssetIds.luau. Idempotent: scripts/upload-state.json maps "<type>:<sha256 of file>" -> asset record, so
-- unchanged files are never uploaded twice.
--
-- Usage (from the repo root):
--   tools/lune.exe run scripts/upload                 upload new/changed entries, poll pending ones, write AssetIds
--   tools/lune.exe run scripts/upload --dry-run       show what would happen; no network writes, no state change
--   tools/lune.exe run scripts/upload --check         key scope check only (introspect; the key is never printed)
--   tools/lune.exe run scripts/upload --poll          only re-poll pending operations / moderation, rewrite AssetIds
--   tools/lune.exe run scripts/upload --ids           only rewrite AssetIds from the state file (offline)
--   add --only Name1,Name2 to limit to some manifest names
--
-- Manifest (assets/manifest.json): an array, or {"assets": [...]}, of
--   {"name": "Bark", "file": "assets/tex/bark.png", "type": "Image"|"Model"|"Mesh"|"Audio", "dependsOn": ["..."]?,
--    "description": "..."?}
-- "file" is relative to the repo root (or to assets/). Image: png/jpg/bmp/tga. Model/Mesh: fbx/gltf/glb/rbxm/rbxmx.
-- Audio: mp3/ogg/wav/flac. Entries whose dependsOn names have no approved id yet are skipped this run ("blocked").
--
-- Key: read from %LOCALAPPDATA%\LastBus\opencloud.key (or env LASTBUS_KEYFILE). It is only placed in request headers
-- and scrubbed from anything printed or logged. Log: scripts/upload.log (gitignored).

local fs = require("@lune/fs")
local net = require("@lune/net")
local serde = require("@lune/serde")
local process = require("@lune/process")
local task = require("@lune/task")
local DateTime = require("@lune/datetime")

-- Your Roblox user id, kept out of the source: env LASTBUS_CREATOR_ID, else %LOCALAPPDATA%/LastBus/creator.id.
local CREATOR = process.env.LASTBUS_CREATOR_ID or ""
if CREATOR == "" then
	local ok, s = pcall(fs.readFile, (process.env.LOCALAPPDATA or ".") .. "/LastBus/creator.id")
	if ok then CREATOR = (s:gsub("%D", "")) end
end
local API = "https://apis.roblox.com"
local MANIFEST = "assets/manifest.json"
local STATE = "scripts/upload-state.json"
local OUT = "src/shared/AssetIds.luau"
local LOG = "scripts/upload.log"

local args = {}
for i, a in process.args do
	args[a] = true
	if a == "--only" then args.only = process.args[i + 1] end
	if a == "--manifest" then MANIFEST = process.args[i + 1] end -- testing
end
local dry = args["--dry-run"]

local function keyPath()
	local p = process.env.LASTBUS_KEYFILE
	if p and p ~= "" then return p end
	return (process.env.LOCALAPPDATA or ".") .. "/LastBus/opencloud.key"
end
local KEY = nil
local function key()
	if not KEY then
		local ok, s = pcall(fs.readFile, keyPath())
		if not ok then error("API key file not found at %LOCALAPPDATA%/LastBus/opencloud.key") end
		KEY = (s:gsub("[\r\n%s]", ""))
	end
	return KEY
end
local function scrub(s)
	s = tostring(s)
	if KEY and #KEY > 8 then
		local i = string.find(s, KEY, 1, true)
		while i do s = s:sub(1, i - 1) .. "<redacted>" .. s:sub(i + #KEY); i = string.find(s, KEY, 1, true) end
	end
	return s
end

local logLines = {}
local function log(...)
	local parts = {}
	for i = 1, select("#", ...) do parts[i] = scrub(select(i, ...)) end
	local line = table.concat(parts, " ")
	print(line)
	table.insert(logLines, DateTime.now():toIsoDate() .. " " .. line)
end
local function flushLog()
	if #logLines == 0 then return end
	local old = fs.isFile(LOG) and fs.readFile(LOG) or ""
	fs.writeFile(LOG, old .. table.concat(logLines, "\n") .. "\n")
	logLines = {}
end

local function request(method, url, body, headers)
	headers = headers or {}
	headers["x-api-key"] = key()
	local tries = 0
	while true do
		tries += 1
		local ok, res = pcall(net.request, { url = url, method = method, body = body, headers = headers })
		if not ok then
			if tries >= 4 then return { ok = false, statusCode = 0, body = scrub(res) } end
			task.wait(2 * tries)
		elseif res.statusCode == 429 or res.statusCode >= 500 then
			if tries >= 6 then return res end
			local wait = tonumber(res.headers and (res.headers["retry-after"] or res.headers["Retry-After"])) or 5 * tries
			log(("  HTTP %d, retrying in %ds"):format(res.statusCode, wait))
			task.wait(wait)
		else
			return res
		end
	end
end
local function json(res)
	local ok, v = pcall(serde.decode, "json", res.body or "")
	return ok and v or nil
end

-- ---------------------------------------------------------------- key check
local function introspect()
	local res = net.request({ url = API .. "/api-keys/v1/introspect", method = "POST",
		headers = { ["Content-Type"] = "application/json" }, body = serde.encode("json", { apiKey = key() }) })
	local v = json(res)
	if not v then return nil, "introspect HTTP " .. res.statusCode end
	local scopes = {}
	for _, s in v.scopes or {} do table.insert(scopes, s.name .. ":" .. table.concat(s.operations or {}, "+")) end
	return {
		scopes = scopes, enabled = v.enabled, expired = v.expired,
		canWrite = (function() for _, s in v.scopes or {} do if s.name == "asset" and table.find(s.operations or {}, "write") then return true end end return false end)(),
		canRead = (function() for _, s in v.scopes or {} do if s.name == "asset" and table.find(s.operations or {}, "read") then return true end end return false end)(),
		delivery = (function() for _, s in v.scopes or {} do if s.name:find("legacy%-asset") or s.name:find("asset%-delivery") then return true end end return false end)(),
	}
end

-- ---------------------------------------------------------------- manifest + state
local function readManifest()
	if not fs.isFile(MANIFEST) then return {} end
	local m = serde.decode("json", fs.readFile(MANIFEST))
	if m.assets then m = m.assets end
	return m
end
local function readState()
	if not fs.isFile(STATE) then return { records = {} } end
	local s = serde.decode("json", fs.readFile(STATE))
	s.records = s.records or {}
	return s
end
local function writeState(s)
	if dry then return end
	fs.writeFile(STATE, serde.encode("json", s, true) .. "\n")
end

local CONTENT = {
	png = "image/png", jpg = "image/jpeg", jpeg = "image/jpeg", bmp = "image/bmp", tga = "image/tga",
	fbx = "model/fbx", gltf = "model/gltf+json", glb = "model/gltf-binary", rbxm = "model/x-rbxm", rbxmx = "model/x-rbxm",
	mp3 = "audio/mpeg", ogg = "audio/ogg", wav = "audio/wav", flac = "audio/flac",
}
local KINDS = { Image = "Image", Decal = "Decal", Model = "Model", Mesh = "Model", Audio = "Audio" }
local MAX_BYTES = 20 * 1024 * 1024

local function resolveFile(f)
	if fs.isFile(f) then return f end
	if fs.isFile("assets/" .. f) then return "assets/" .. f end
	return nil
end

-- ---------------------------------------------------------------- upload + poll
local function upload(entry, path, data, assetType)
	local ext = path:match("%.([%w]+)$"):lower()
	local boundary = "LastBusBoundary" .. tostring(math.random(1e8, 9e8))
	if CREATOR == "" then error("Set LASTBUS_CREATOR_ID (or %LOCALAPPDATA%/LastBus/creator.id) to your Roblox user id before uploading") end
	local meta = serde.encode("json", {
		assetType = assetType,
		displayName = "LastBus_" .. entry.name,
		description = entry.description or ("Last Bus game asset " .. entry.name),
		creationContext = { creator = { userId = CREATOR } },
	})
	local body = table.concat({
		"--" .. boundary,
		'Content-Disposition: form-data; name="request"',
		"Content-Type: application/json",
		"",
		meta,
		"--" .. boundary,
		('Content-Disposition: form-data; name="fileContent"; filename="%s"'):format(path:match("[^/\\]+$")),
		"Content-Type: " .. CONTENT[ext],
		"",
		data,
		"--" .. boundary .. "--",
		"",
	}, "\r\n")
	local res = request("POST", API .. "/assets/v1/assets", body, { ["Content-Type"] = "multipart/form-data; boundary=" .. boundary })
	local v = json(res)
	if res.statusCode ~= 200 or not v or not v.path then
		return nil, ("HTTP %d %s"):format(res.statusCode, scrub((res.body or ""):sub(1, 300)))
	end
	return v.path:match("operations/(.+)$") or v.operationId
end

local function poll(opId, maxWait)
	local waited = 0
	while true do
		local res = request("GET", API .. "/assets/v1/operations/" .. opId)
		local v = json(res)
		if res.statusCode ~= 200 or not v then return nil, ("poll HTTP %d %s"):format(res.statusCode, scrub((res.body or ""):sub(1, 200))) end
		if v.done then
			if v.error then return nil, "operation error: " .. serde.encode("json", v.error) end
			return v.response or {}
		end
		if waited >= maxWait then return false end
		task.wait(2); waited += 2
	end
end

-- Refresh moderation state of an uploaded asset (needs asset:read).
local function assetInfo(id)
	local res = request("GET", API .. "/assets/v1/assets/" .. id .. "?readMask=moderationResult,assetType,displayName")
	if res.statusCode ~= 200 then return nil, res.statusCode end
	return json(res)
end

-- Asset delivery (needs the legacy asset scope): returns raw bytes of an asset version, or nil.
local function deliver(id)
	local res = request("GET", API .. "/asset-delivery-api/v1/assetId/" .. id)
	local v = json(res)
	if res.statusCode ~= 200 or not v or not v.location then return nil, "delivery HTTP " .. res.statusCode end
	local r2 = net.request({ url = v.location, method = "GET" })
	if r2.statusCode ~= 200 then return nil, "cdn HTTP " .. r2.statusCode end
	return r2.body
end

-- Decal fallback -> underlying image id; Mesh -> first MeshPart.MeshId inside the uploaded model.
local function resolveInner(rec)
	local data = deliver(rec.assetId)
	if not data then return nil end
	if rec.kind == "Decal" then
		local img = data:match("rbxassetid://(%d+)") or data:match("[?&]id=(%d+)")
		return img
	elseif rec.type == "Mesh" then
		local ok, roblox = pcall(require, "@lune/roblox")
		if not ok then return nil end
		local ok2, inst = pcall(roblox.deserializeModel, data)
		if not ok2 then return nil end
		for _, root in inst do
			local list = root:GetDescendants()
			table.insert(list, 1, root)
			for _, d in list do
				if d.ClassName == "MeshPart" then
					local mid = tostring(d.MeshId or ""):match("(%d+)")
					if mid then return mid end
				end
			end
		end
	end
	return nil
end

local function moderation(resp)
	local m = resp and resp.moderationResult
	return m and m.moderationState or "Unknown"
end

-- ---------------------------------------------------------------- AssetIds writer
local function writeIds(manifest, state)
	local lines = {
		"-- Generated by scripts/upload.luau (Opus-P). Do not edit by hand: run `tools/lune.exe run scripts/upload`.",
		"-- name -> \"rbxassetid://<id>\" for every manifest asset that is uploaded AND approved by moderation.",
		"-- A missing name (nil) means not uploaded yet, pending review, or rejected: callers must fall back to built-in looks.",
		"-- Mesh entries map to the mesh id when it could be resolved; ids._model[name] is the uploaded Model container",
		"-- (for InsertService:LoadAsset at runtime) when the mesh id could not be read.",
		"local ids = {}",
		"ids._model = {}",
	}
	-- Prefer the record for the file as it is now; while a changed file is still in review, keep the last approved
	-- version of the same name so the game never loses a look it already had.
	local latest, lastApproved = {}, {}
	for _, r in state.records do
		for _, n in r.names or { r.name } do
			if not latest[n] or (r.updated or "") > (latest[n].updated or "") then latest[n] = r end
			if r.moderation == "Approved" and r.assetId and (not lastApproved[n] or (r.updated or "") > (lastApproved[n].updated or "")) then lastApproved[n] = r end
		end
	end
	local count, pending = 0, 0
	for _, e in manifest do
		local cur = e._hash and state.records[e.type .. ":" .. e._hash] or latest[e.name]
		local r = (cur and cur.moderation == "Approved" and cur.assetId) and cur or lastApproved[e.name]
		if r then
			local id = r.innerId or ((r.kind ~= "Decal" and r.type ~= "Mesh") and r.assetId) or nil
			local note = r ~= cur and (" (older approved version; current " .. tostring(cur and cur.moderation or "not uploaded") .. ")") or ""
			if id then
				table.insert(lines, ("ids[%q] = \"rbxassetid://%s\" -- %s%s"):format(e.name, id, e.type, note)); count += 1
			else
				table.insert(lines, ("-- ids[%q] = nil -- %s uploaded as %s, inner id unresolved"):format(e.name, e.type, r.assetId)); pending += 1
			end
			if e.type == "Mesh" then table.insert(lines, ("ids._model[%q] = \"rbxassetid://%s\""):format(e.name, r.assetId)) end
		else
			local why = not cur and "not uploaded" or (cur.state == "failed" and ("failed: " .. tostring(cur.error):sub(1, 60)) or ("moderation " .. tostring(cur.moderation)))
			table.insert(lines, ("-- ids[%q] = nil -- %s %s"):format(e.name, e.type, (why:gsub("\n", " ")))); pending += 1
		end
	end
	table.insert(lines, "return ids")
	local text = table.concat(lines, "\n") .. "\n"
	if not dry then
		local old = fs.isFile(OUT) and fs.readFile(OUT) or ""
		if old ~= text then fs.writeFile(OUT, text) end
	end
	return count, pending
end

-- ---------------------------------------------------------------- main
local function main()
	local manifest = readManifest()
	local only = nil
	if args.only then only = {}; for n in args.only:gmatch("[^,]+") do only[n] = true end end
	local state = readState()

	-- hash every manifest file
	local missing = 0
	for _, e in manifest do
		local p = e.file and resolveFile(e.file)
		e._path = p
		if p then e._data = fs.readFile(p); e._hash = serde.hash("sha256", e._data) else missing += 1 end
	end

	-- Mesh ids without the asset-delivery scope: --mesh-script writes a Studio script (run it with
	-- `studio.ps1 scripts/meshids.luau`, logged in as the owner) that opens each uploaded Model and prints its MeshId;
	-- --mesh-log <log> reads those lines back into the state as inner ids.
	if args["--mesh-script"] then
		local rows = {}
		for _, r in state.records do
			if r.type == "Mesh" and r.assetId and r.moderation == "Approved" and not r.innerId then
				table.insert(rows, ('{%q,"%s"}'):format(r.name, r.assetId))
			end
		end
		fs.writeFile("scripts/meshids.luau", table.concat({
			"-- Generated by scripts/upload.luau --mesh-script. Studio RunScript: prints MESHID <name> <modelId> <meshId>.",
			"local list={" .. table.concat(rows, ",") .. "}",
			"for _,e in list do",
			" local mesh",
			" pcall(function() for _,o in game:GetObjects(\"rbxassetid://\"..e[2]) do local m=o:IsA(\"MeshPart\") and o or o:FindFirstChildWhichIsA(\"MeshPart\",true) if m and not mesh then mesh=m.MeshId end end end)",
			" if not mesh or mesh==\"\" then pcall(function() local m=game:GetService(\"InsertService\"):LoadAsset(tonumber(e[2])) local p=m:FindFirstChildWhichIsA(\"MeshPart\",true) mesh=p and p.MeshId end) end",
			" print(\"MESHID\",e[1],e[2],tostring(mesh))",
			"end",
			"print(\"MESHIDS DONE\",#list)",
		}, "\n") .. "\n")
		log(("mesh script: %d models -> scripts/meshids.luau"):format(#rows))
		flushLog()
		return 0
	end
	if args["--mesh-log"] then
		local path
		for i, a in process.args do if a == "--mesh-log" then path = process.args[i + 1] end end
		local n = 0
		for name, model, mesh in fs.readFile(path):gmatch("MESHID%s+(%S+)%s+(%d+)%s+(%S+)") do
			local id = mesh:match("(%d+)")
			for _, r in state.records do
				if r.assetId == model and id then r.innerId = id; n += 1; log(("  %s: mesh %s"):format(name, id)) end
			end
		end
		writeState(state)
		local c, p = writeIds(manifest, state)
		log(("mesh ids read: %d | AssetIds: %d ids, %d nil"):format(n, c, p))
		flushLog()
		return 0
	end
	if args["--ids"] then
		local c, p = writeIds(manifest, state)
		log(("AssetIds: %d ids, %d nil"):format(c, p))
		return
	end

	local info, err = introspect()
	if not info then log("key introspect failed: " .. tostring(err)); return 1 end
	log(("key: enabled=%s expired=%s scopes=[%s] assetWrite=%s assetRead=%s delivery=%s"):format(
		tostring(info.enabled), tostring(info.expired), table.concat(info.scopes, ", "), tostring(info.canWrite), tostring(info.canRead), tostring(info.delivery)))
	if args["--check"] then return info.canWrite and 0 or 2 end

	log(("manifest: %d entries (%d missing files)%s"):format(#manifest, missing, dry and " [dry run]" or ""))

	-- 1. poll pending operations / moderation of existing records
	for k, r in state.records do
		if only and not only[r.name] then continue end
		if r.state == "pending" and r.operationId and not dry and info.canWrite then
			local resp, perr = poll(r.operationId, 0)
			if resp then
				r.assetId = resp.assetId or r.assetId; r.moderation = moderation(resp); r.state = "uploaded"
				r.updated = DateTime.now():toIsoDate()
				log(("  %s: operation done, asset %s, moderation %s"):format(r.name, tostring(r.assetId), r.moderation))
			elseif perr then log(("  %s: %s"):format(r.name, perr)) end
		end
		if r.assetId and r.moderation ~= "Approved" and r.moderation ~= "Rejected" and info.canRead and not dry then
			local a = assetInfo(r.assetId)
			if a then
				local m = moderation(a)
				if m ~= r.moderation then log(("  %s: moderation %s -> %s"):format(r.name, tostring(r.moderation), m)); r.moderation = m; r.updated = DateTime.now():toIsoDate() end
			end
		end
		if r.assetId and r.moderation == "Approved" and not r.innerId and (r.kind == "Decal" or r.type == "Mesh") and info.delivery and not dry then
			local inner = resolveInner(r)
			if inner then r.innerId = inner; log(("  %s: inner id %s"):format(r.name, inner)) end
		end
	end
	writeState(state)

	if args["--poll"] then
		local c, p = writeIds(manifest, state)
		log(("AssetIds: %d ids, %d nil"):format(c, p)); flushLog(); return 0
	end

	-- 2. upload new / changed entries in dependency order
	local approved = {}
	for _, r in state.records do if r.moderation == "Approved" then for _, n in r.names or { r.name } do approved[n] = true end end end
	local uploaded, skipped, blocked, failed = 0, 0, 0, 0
	for _, e in manifest do
		if only and not only[e.name] then continue end
		if not e._path then log(("  %s: file %s missing, skipped"):format(tostring(e.name), tostring(e.file))); blocked += 1; continue end
		local kind = KINDS[e.type]
		local ext = e._path:match("%.([%w]+)$"):lower()
		if not kind or not CONTENT[ext] then log(("  %s: unsupported type/format %s/.%s"):format(e.name, tostring(e.type), ext)); failed += 1; continue end
		if #e._data > MAX_BYTES then log(("  %s: %d bytes > 20 MB limit"):format(e.name, #e._data)); failed += 1; continue end
		local k = e.type .. ":" .. e._hash
		local r = state.records[k]
		if r and r.state ~= "failed" then
			-- identical file under another name (e.g. shared roughness maps): reuse the same asset
			r.names = r.names or { r.name }
			if not table.find(r.names, e.name) then table.insert(r.names, e.name); writeState(state) end
			skipped += 1; continue
		end
		local wait = false
		for _, d in e.dependsOn or {} do if not approved[d] then wait = true end end
		if wait then log(("  %s: blocked on dependsOn"):format(e.name)); blocked += 1; continue end
		if dry then log(("  would upload %s (%s as %s, %d bytes)"):format(e.name, e._path, kind, #e._data)); uploaded += 1; continue end
		if not info.canWrite then log(("  %s: key lacks asset:write, not uploaded"):format(e.name)); blocked += 1; continue end
		log(("  uploading %s (%s as %s, %d bytes)"):format(e.name, e._path, kind, #e._data))
		local op, uerr = upload(e, e._path, e._data, kind)
		if not op and kind == "Image" and tostring(uerr):find("HTTP 400") then
			log("    Image rejected (" .. uerr .. "), retrying as Decal")
			kind = "Decal"
			op, uerr = upload(e, e._path, e._data, kind)
		end
		r = { name = e.name, names = { e.name }, type = e.type, kind = kind, file = e._path, hash = e._hash, updated = DateTime.now():toIsoDate() }
		state.records[k] = r
		if not op then
			r.state = "failed"; r.error = uerr; failed += 1
			log("    failed: " .. uerr)
		else
			r.operationId = op; r.state = "pending"
			local resp, perr = poll(op, 60)
			if resp then
				r.assetId = resp.assetId; r.moderation = moderation(resp); r.state = "uploaded"
				log(("    asset %s, moderation %s"):format(tostring(r.assetId), r.moderation))
				if r.moderation == "Approved" then approved[e.name] = true end
				if r.assetId and r.moderation == "Approved" and (kind == "Decal" or e.type == "Mesh") and info.delivery then
					r.innerId = resolveInner(r)
					if r.innerId then log("    inner id " .. r.innerId) else log("    inner id unresolved (asset delivery)") end
				end
			elseif perr then
				r.state = "failed"; r.error = perr; log("    " .. perr)
			else
				log("    still processing; re-run with --poll later")
			end
			uploaded += 1
		end
		writeState(state)
		task.wait(1.5) -- stay well under the create rate limit
	end
	local c, p = writeIds(manifest, state)
	log(("done: %d uploaded, %d unchanged, %d blocked, %d failed | AssetIds: %d ids, %d nil%s"):format(uploaded, skipped, blocked, failed, c, p, dry and " (dry run, nothing written)" or ""))
	return failed > 0 and 1 or 0
end

local ok, res = pcall(main)
if not ok then log("error: " .. scrub(res)) end
if not dry then flushLog() end
process.exit(ok and (res or 0) or 1)

-- Resolve approved containers when the uploader lacks asset delivery.
-- Feed tools/e_import.log to scripts/upload --mesh-log after this run.
local ids=require(game.ReplicatedStorage.AssetIds)
local n=0
for name,uri in ids._model do
 if ids[name] then continue end
 local modelId=assert(uri:match("%d+"))
 local mesh
 pcall(function()
  for _,o in game:GetObjects(uri) do
   local p=o:IsA("MeshPart") and o or o:FindFirstChildWhichIsA("MeshPart",true)
   if p then mesh=p.MeshId end
   o:Destroy()
  end
 end)
 if not mesh or mesh=="" then
  local model=game:GetService("InsertService"):LoadAsset(tonumber(modelId))
  mesh=model:FindFirstChildWhichIsA("MeshPart",true).MeshId
  model:Destroy()
 end
 assert(mesh and mesh:match("%d+"),name)
 print("MESHID",name,modelId,mesh)
 n+=1
end
print("Resolved",n,">> OK")

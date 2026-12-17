--!strict
-- Lets Lune load src/shared modules written Roblox-style (`require(script.Parent.X)`).
-- Folders/files act as fake Instances (tables with Name, Parent and children by name),
-- and require(node) runs that file with `script` set to the node.
-- Paths are relative to the repo root: run tests from there.
local fs = require("@lune/fs")
local luau = require("@lune/luau")

local Shim = {}

local cache: { [string]: any } = {}

-- Built eagerly: fs calls yield, which is not allowed inside an __index metamethod.
local function node(path: string, parent: any): any
	local name = (string.gsub(string.match(path, "([^/]+)$") :: string, "%.luau$", ""))
	local self: any = { Name = name, Parent = parent, __path = path }
	if fs.isDir(path) then
		for _, entry in fs.readDir(path) do
			local child = node(path .. "/" .. entry, self)
			self[child.Name] = child
		end
	end
	return self
end

function Shim.require(target: any): any
	local path = rawget(target, "__path") :: string
	if cache[path] == nil then
		local env = setmetatable({ script = target, require = Shim.require }, { __index = _G })
		cache[path] = luau.load(fs.readFile(path), { debugName = path, environment = env :: any })()
	end
	return cache[path]
end

-- Root node for a folder, e.g. Shim.root("src/shared").
function Shim.root(path: string): any
	return node(path, nil)
end

return Shim

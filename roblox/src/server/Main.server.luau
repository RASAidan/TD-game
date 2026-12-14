--!strict
-- Entry point for the server. Everything lives in the modules next to this script.
local GameSession = require(script.Parent:WaitForChild("GameSession"))
GameSession.start()

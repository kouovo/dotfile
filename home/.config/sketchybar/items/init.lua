-- require("items.spaces-new")
if require("helpers.wm").is_rift then
	require("items.spaces-rift")
else
	require("items.spaces")
end
require("items.front_app")
require("items.calendar")
require("items.widgets")
-- require("items.media")

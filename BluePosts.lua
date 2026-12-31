-- Copyright (C) 2026 boyaloxer
-- SPDX-License-Identifier: GPL-2.0-only
-- Blue Posts: what Blizzard writes on its forum. The Charging Dock brings it, in the addon WoWMobile_BluePostsData:
-- WoWMobile_BluePostsData = { v = 1, at = time, posts = { the newest first: { id, title, by, role, kind = "hotfix"|"post"|"news"|"reply", t, url, sum, pics,
--   body = { { k = "h" heading | "p" text | "l" point of a list (n: how deep) | "q" quote | "r" a line across, t = text, b = all bold, i = all slanted }, ... } }, ... } }
-- WoWMobile_BluePostsNew1 to 3 hold the newest dozen in the same form. The game reads an addon's file when it loads it, and only once: so each of
-- them can bring in, one time, what came since the last /reload.
if not WoWMobile:Supports(5) then return print("Blue Posts needs a newer WoW Mobile. Update that one too.") end
local UI = WoWMobile.UI
local X, SLOTS = 16, 20 -- (docks 0.27 to 0.30 made these; older ones 3, newer ones none)
local app = WoWMobile:RegisterApp({ id = "blueposts", name = "Blue Posts", icon = "Interface\\AddOns\\WoWMobile_BluePosts\\icon", mark = "Interface\\AddOns\\WoWMobile_BluePosts\\mark", marks = true, color = { .184, .345, .588 }, version = "0.5", author = "WoW Mobile", tablet = true })
local B = { posts = {}, by = {}, at = 0, slot = 0, slots = SLOTS }
app.blue = B

---------------------------------------------------------------------------
-- The posts
---------------------------------------------------------------------------
local function load(name)
	local f = C_AddOns and C_AddOns.LoadAddOn or LoadAddOn
	if f then pcall(f, name) end
	local D = rawget(_G, name)
	return type(D) == "table" and D.v == 1 and type(D.posts) == "table" and D or nil, tonumber(rawget(_G, name .. "_At"))
end
-- takes in what a file has. How many of them are new here, and the newest of those
local function take(D, at) -- at: when the dock looked last
	if not D then return 0 end
	B.real = true
	B.at, B.every = math.max(B.at, tonumber(D.at) or 0, at or 0), tonumber(D.every)
	local n, first = 0, nil
	for _, p in ipairs(D.posts) do
		if type(p) == "table" and p.id and p.title and type(p.body) == "table" then
			p.t = tonumber(p.t) or 0
			p.name = p.title -- without "WoW: Forever" in front: here it is all about that
			local rest = tostring(p.title):match("^T?h?e? ?WoW:? Forever:? (%u.+)$") or tostring(p.title):match("^T?h?e? ?World of Warcraft: Forever:? (%u.+)$")
			if rest and #rest > 6 then p.name = rest end
			local day = p.kind == "hotfix" and tostring(p.title):match("[Hh]otfixes.-(%u%l+ %d+)")
			if day then p.name = day .. " hotfixes" end -- the day is what tells them apart
			local was = B.by[p.id]
			if was then
				for i, o in ipairs(B.posts) do if o == was then B.posts[i] = p break end end -- (they may have changed it)
			else
				B.posts[#B.posts + 1] = p
				n, first = n + 1, first and first.t >= p.t and first or p
			end
			B.by[p.id] = p
		end
	end
	table.sort(B.posts, function(a, b) if a.t ~= b.t then return a.t > b.t end return tostring(a.id) < tostring(b.id) end)
	return n, first
end
local function unread(p) return not app.db.read[p.id] and p.t > app.db.since end
local function badge()
	local n = 0
	for _, p in ipairs(B.posts) do if unread(p) then n = n + 1 end end
	app:SetBadge(n)
	return n
end
local function read(p) app.db.read[p.id] = time() badge() end

-- the player's class, as Blizzard writes it
local function class()
	local ok, _, token = pcall(UnitClass, "player")
	token = ok and type(token) == "string" and token or ""
	return token ~= "" and token:sub(1, 1) .. token:sub(2):lower() or nil
end
-- which classes a post has something for: { { name, at = the number of its line }, ... }, the player's own first
local CLASSES = { "Druid", "Hunter", "Mage", "Paladin", "Priest", "Rogue", "Shaman", "Warlock", "Warrior" }
local function classOf(b)
	if b.k ~= "h" and not (b.k == "l" and b.b) or type(b.t) ~= "string" then return end
	local t = b.t:gsub(":$", "")
	for _, c in ipairs(CLASSES) do if t == c or t == c .. "s" then return c end end
end
local function classes(p)
	if not p.classes then
		local o, seen, own = {}, {}, class()
		for i, b in ipairs(p.body) do
			local c = classOf(b)
			if c and not seen[c] then
				seen[c] = true
				table.insert(o, c == own and 1 or #o + 1, { c, at = i })
			end
		end
		p.classes = o
	end
	return p.classes
end
-- what it says, in a line or two: the first of its own words
local function gist(p)
	local least
	for _, b in ipairs(p.body) do
		if (b.k == "p" or b.k == "l" and not b.b) and type(b.t) == "string" then
			if #b.t > 24 then return b.t end -- not just "Greetings!"
			least = least or b.t
		end
	end
	return least or ""
end

local function ago(t)
	local m = math.max(1, math.floor((time() - t) / 60))
	if m < 60 then return m == 1 and "a minute ago" or m .. " minutes ago" end
	local h = math.floor(m / 60)
	if h < 24 then return h == 1 and "an hour ago" or h .. " hours ago" end
	local d = math.floor(h / 24)
	if d < 7 then return d == 1 and "yesterday" or d .. " days ago" end
	return (date("%B %d", t):gsub(" 0", " "))
end

local function short(t) -- for the side of a row
	local m = math.max(1, math.floor((time() - t) / 60))
	return m < 60 and m .. " min" or m < 1440 and math.floor(m / 60) .. " h" or m < 7 * 1440 and math.floor(m / 1440) .. " d" or (date("%b %d", t):gsub(" 0", " "))
end

local function redraw()
	local n = app:CurrentScreen()
	local p = n and app.screens[n]
	if n == "main" and p and p.def.onShow then p.def.onShow(p.body) end
end
-- how many files are left: each is read only once, until the next /reload
local function left()
	local is = C_AddOns and C_AddOns.DoesAddOnExist
	while is and B.slots > B.slot and not is("WoWMobile_BluePostsNew" .. B.slots) do B.slots = B.slots - 1 end
	return B.slots - B.slot
end
-- the next of the files that weren't read yet. nil: there is none left
local function more(quiet)
	if left() < 1 then return end
	B.slot = B.slot + 1
	local n, p = take(load("WoWMobile_BluePostsNew" .. B.slot))
	B.looked = GetTime()
	if n > 0 then
		app.db.last = math.max(app.db.last or 0, p.t)
		if not quiet then app:Notify({ title = n == 1 and "New blue post" or n .. " new blue posts", text = p.name, screen = n == 1 and "post" or "main", arg = n == 1 and p.id or nil }) end
	end
	badge()
	redraw()
	return n
end
-- It looks by itself every 10 minutes, and when the page is opened. The last few files are kept for that and for Update; the older dock's 3 go a longer way.
local KEEP = 6
local function due()
	local since = GetTime() - (B.looked or B.start)
	if B.slots <= 3 then return since >= ({ 1200, 2400, 5400 })[B.slot + 1] end
	return left() > KEEP and since >= 600
end

app.onInit = function()
	local db = app.db
	if type(db.read) ~= "table" then db.read = {} end
	local first = db.since == nil
	db.since = tonumber(db.since) or time() - 2 * 86400 -- on the first day only the last two days are new
	for id, t in pairs(db.read) do if type(t) ~= "number" or time() - t > 90 * 86400 then db.read[id] = nil end end
	if B.real then return badge() end -- (switched off and on)
	take(load("WoWMobile_BluePostsData"))
	B.start = GetTime()
	left()
	badge()
	local n, last = 0, tonumber(db.last) or 0
	for _, p in ipairs(B.posts) do if p.t > last and unread(p) then n = n + 1 end end
	local top = B.posts[1]
	if top then
		if not first and n > 0 then app:Notify({ title = n == 1 and "New blue post" or n .. " new blue posts", text = top.name, screen = n == 1 and "post" or "main", arg = n == 1 and top.id or nil }) end
		db.last = math.max(last, top.t)
	end
	app:Every(30, function()
		if left() > 0 and due() and not InCombatLockdown() then more() end
	end)
end

---------------------------------------------------------------------------
-- The list
---------------------------------------------------------------------------
local KINDS = { { "all", "All" }, { "hotfix", "Hotfixes" }, { "post", "News" }, { "reply", "Replies" } }
local NAME = { hotfix = "Hotfixes", post = "News", news = "News", reply = "Reply" }
local GLYPH = { hotfix = "wrench", post = "news", news = "news", reply = "chat" }
local function shows(p, k) return k == "all" or p.kind == k or k == "post" and p.kind == "news" end

local function reload()
	if InCombatLockdown() then return app:Alert({ title = "You're in a fight", text = "Update again when it's over." }) end
	app:Alert({ title = "Update blue posts?", text = "Your screen reloads for a moment, and you come back here with the newest posts.",
		buttons = { { "Not now" }, { "Update", function() if C_UI and C_UI.Reload then C_UI.Reload() else ReloadUI() end end, primary = true } } })
end

-- the pictures of the classes in a post, beside each other
local function faces(parent, size)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(1, size)
	function f:Set(list)
		for i = 1, math.max(#list, #self) do
			if list[i] and not self[i] then
				self[i] = UI.Picture(self, size)
				self[i]:SetPoint("LEFT", self, "LEFT", (i - 1) * (size + 5), 0)
			end
			if self[i] then self[i]:SetShown(list[i] ~= nil) end
			if list[i] then self[i]:SetFile(UI.ClassIcon(list[i][1])) end
		end
		self:SetWidth(math.max(1, #list * (size + 5)))
		self:SetShown(#list > 0)
	end
	return f
end
-- a post in the list. big: the newest, on a card of its own
local function row(parent, W, big)
	local r = CreateFrame("Button", nil, parent)
	r:SetSize(W, 60)
	if big then UI.Box(r, 20, "surface") end
	r.line = r:CreateTexture(nil, "ARTWORK")
	r.line:SetTexture("Interface\\Buttons\\WHITE8X8")
	if UI.Hair then UI.Hair(r.line) else r.line:SetHeight(1) end
	r.line:SetPoint("TOPLEFT", r, "TOPLEFT", 62, 0)
	r.line:SetPoint("TOPRIGHT", r, "TOPRIGHT", -16, 0)
	UI.Paint(r.line, "SetVertexColor", "line")
	r.over = CreateFrame("Frame", nil, r)
	r.over:SetPoint("TOPLEFT", 5, -5)
	r.over:SetPoint("BOTTOMRIGHT", -5, 5)
	UI.Box(r.over, 15, "raised")
	r.over:Hide()
	local top = CreateFrame("Frame", nil, r) -- the words, over the light that shows where the pointer is
	top:SetAllPoints(r)
	top:SetFrameLevel(r:GetFrameLevel() + 3)
	local x = big and 16 or 62
	r.tile = UI.Tile(top, big and 44 or 34, "news")
	r.tile:SetPoint("TOPLEFT", r, "TOPLEFT", big and 16 or 14, big and -16 or -14)
	r.title = UI.Text(top, "", { size = big and 19 or 15, weight = big and "bold" or "medium", width = W - x - 16, lines = 3 })
	r.time = UI.Text(top, "", { size = 12, color = "sub", justify = "RIGHT" })
	r.sub = UI.Text(top, "", { size = big and 13 or 12, color = "sub", width = big and W - 160 or nil })
	r.gist = UI.Text(top, "", { size = big and 14 or 13, color = "sub", width = W - x - 16, lines = big and 3 or 2 })
	r.gist.gist = true -- (it may be longer than there is room for)
	if big then
		r.head = UI.Text(top, "", { size = 13, weight = "medium", color = "accent" })
		r.head:SetPoint("TOPLEFT", r, "TOPLEFT", 72, -20)
		r.sub:SetPoint("TOPLEFT", r, "TOPLEFT", 72, -39)
		r.title:SetPoint("TOPLEFT", r, "TOPLEFT", 16, -74)
	else
		r.title:SetPoint("TOPLEFT", r, "TOPLEFT", x, -13)
		r.sub:SetPoint("TOPLEFT", r.title, "BOTTOMLEFT", 0, -4)
	end
	r.time:SetPoint("TOPRIGHT", r, "TOPRIGHT", -16, big and -20 or -15)
	r.gist:SetPoint("TOPLEFT", big and r.title or r.sub, "BOTTOMLEFT", 0, big and -7 or -4)
	r.faces = faces(top, big and 26 or 20)
	r.faces:SetPoint("TOPLEFT", r.gist, "BOTTOMLEFT", 0, big and -12 or -9)
	r.dot = CreateFrame("Frame", nil, top) -- not read yet
	r.dot:SetSize(8, 8)
	UI.Box(r.dot, 4, "print")
	r.dot:SetPoint("RIGHT", r.time, "LEFT", -7, 0)
	r:RegisterForClicks("LeftButtonUp")
	r:SetScript("OnClick", function(self) app:PlaySound("tap") app:Open("post", self.p.id) end)
	r:SetScript("OnEnter", function(self) self.over:Show() end)
	r:SetScript("OnLeave", function(self) self.over:Hide() end)
	function r:Set(p, first)
		self.p = p
		local list, text = classes(p), gist(p)
		self.tile:SetGlyph(GLYPH[p.kind] or "news")
		self.time:SetText(short(p.t))
		if not big then self.title:SetWidth(W - x - 16 - self.time:GetStringWidth() - 24) end
		self.title:SetText(p.name)
		local who = big or p.kind ~= "hotfix" -- those are always from the same one
		self.sub:SetText(who and p.by or "")
		if not big then self.gist:SetPoint("TOPLEFT", who and self.sub or self.title, "BOTTOMLEFT", 0, -4) end
		self.gist:SetText(text)
		self.dot:SetShown(unread(p))
		self.faces:Set(list)
		self.line:SetShown(not big and not first)
		if big then self.head:SetText("Latest") end
		local high = (big and 74 or 13) + self.title:GetStringHeight() + (big and 0 or who and 4 + self.sub:GetStringHeight() or 0)
		if text ~= "" then high = high + (big and 7 or 4) + self.gist:GetStringHeight() end
		if #list > 0 then high = high + (big and 38 or 29) end
		self:SetHeight(high + (big and 17 or 14))
	end
	return r
end

app:AddScreen("main", { title = "Blue Posts", build = function(body)
	local W = body:GetWidth() - 2 * X
	local s = UI.Scroll(body)
	body.scroll = s
	body.up = UI.Button(body, { text = "Update", style = UI.IsGlass() and "soft" or "plain", width = 74, height = 30, size = 13, onClick = function()
		if body.told then return end -- it is still saying what it found
		local n = not InCombatLockdown() and more(true)
		if not n then return reload() end
		if n == 0 and time() - B.at > (B.every and 600 or 4000) then -- the file is an old one
			return app:Alert({ title = "Nothing newer", text = "The Charging Dock last looked " .. ago(B.at) .. ". Is it still open on your computer?", buttons = { { "OK", primary = true } } })
		end
		redraw()
		s:ScrollTo(0)
		-- the answer stands on the button itself, where the player is looking
		body.up:SetText(n == 0 and "Up to date" or n .. " new")
		body.up:SetWidth(98)
		body.told = true
		app:After(3, function() body.told = nil body.up:SetText("Update") body.up:SetWidth(74) end)
	end })
	body.up:SetPoint("BOTTOMRIGHT", body, "TOPRIGHT", -X, 11)
	body.up:SetFrameLevel(body:GetFrameLevel() + 20)
	body.kinds = s:Add(UI.Segment(s.body, { options = KINDS, width = W, get = function() return app.db.show or "all" end, set = function(v) app.db.show = v body.most = 20 body:Draw() s:ScrollTo(0, true) end }), 6, X)
	body.note = s:Add(UI.Text(s.body, "", { size = 12, color = "sub", width = W - 8, lines = 2 }), 10, X + 4)
	body.none = s:Add(UI.Empty(s.body, W, { icon = app.icon, mark = app.mark, marks = true }), 14, X)
	body.card = CreateFrame("Frame", nil, s.body)
	body.card:SetFrameLevel(s.body:GetFrameLevel())
	UI.Box(body.card, 20, "surface")
	body.rows, body.most = {}, 20
	body.more = s:Add(UI.Button(s.body, { text = "Show more", style = "soft", width = W, onClick = function() body.most = body.most + 20 body:Draw() end }), 12, X)
	body.all = s:Add(UI.Button(s.body, { text = "Mark all as read", style = "soft", width = W, onClick = function() for _, p in ipairs(B.posts) do if unread(p) then app.db.read[p.id] = time() end end badge() body:Draw() end }), 12, X)
	function body:Draw()
		local k, l = app.db.show or "all", {}
		for _, p in ipairs(B.posts) do if shows(p, k) then l[#l + 1] = p end end
		local n = math.min(#l, self.most)
		for i = 1, math.max(n, #self.rows) do
			local r = self.rows[i]
			if i <= n and not r then
				r = row(s.body, W, i == 1)
				r:SetFrameLevel(self.card:GetFrameLevel() + 3)
				table.insert(s.items, 3 + i, { w = r, gap = i < 3 and 12 or 0, left = X })
				self.rows[i] = r
			end
			r:SetShown(i <= n)
			if i <= n then r:Set(l[i], i == 2) end
		end
		self.card:SetShown(n > 1) -- (the first has its own)
		if n > 1 then
			self.card:SetPoint("TOPLEFT", self.rows[2], "TOPLEFT", 0, 0)
			self.card:SetPoint("BOTTOMRIGHT", self.rows[n], "BOTTOMRIGHT", 0, 0)
		end
		self.none:SetShown(n == 0)
		if B.real then self.none:Say("Nothing here", "Nothing of this kind lately.")
		else self.none:Say("Nothing here yet", "The Charging Dock on your computer brings the posts. Open it, wait a moment, then type /reload.") end
		self.more:SetShown(#l > n)
		local new = false
		for _, p in ipairs(B.posts) do new = new or unread(p) end
		self.all:SetShown(new and n > 0)
		self.note:SetShown(B.real or false)
		self.note:SetText("From Blizzard's forum, checked " .. ago(B.at) .. "." .. (left() < 1 and time() - B.at > 600 and " Press Update to look again." or ""))
		self.up:SetShown(B.real or false)
		s:Layout()
	end
end, onShow = function(body)
	-- opened: with what is newest now
	if B.real and not B.busy and not InCombatLockdown() and time() - B.at > 90 and GetTime() - (B.looked or -999) > 60 and left() > (B.slots > 3 and 0 or 1) then B.busy = true more(true) B.busy = nil end
	body:Draw()
end })

---------------------------------------------------------------------------
-- One post
---------------------------------------------------------------------------
app:AddScreen("post", { title = "Blue Posts", keep = function(id) return id end, restore = function(id) return B.by[id] and id or nil end, build = function(body)
	local W = body:GetWidth() - 2 * X
	local s = UI.Scroll(body)
	body.scroll = s
	local top = s:Add(CreateFrame("Frame", nil, s.body), 8, X)
	top:SetSize(W, 50)
	body.tile = UI.Tile(top, 50, "news")
	body.tile:SetPoint("LEFT", top, "LEFT", 0, 0)
	body.by = UI.Text(top, "", { size = 15, weight = "medium", width = W - 64 })
	body.by:SetPoint("LEFT", top, "LEFT", 64, 10)
	body.sub = UI.Text(top, "", { size = 12, color = "sub", width = W - 64 })
	body.sub:SetPoint("LEFT", top, "LEFT", 64, -10)
	body.title = s:Add(UI.Text(s.body, "", { size = 21, weight = "bold", width = W - 8, lines = 6 }), 14, X + 2)
	-- a press on a class goes to what it says about that one
	body.jump = s:Add(CreateFrame("Frame", nil, s.body), 14, X)
	body.jump:SetSize(W, 62)
	UI.Box(body.jump, 20, "surface")
	body.chips = {}
	body.fixed = #s.items
	body.cards = {}
	local function card(i)
		if not body.cards[i] then
			local c = CreateFrame("Frame", nil, s.body)
			c:SetFrameLevel(s.body:GetFrameLevel())
			UI.Box(c, 20, "surface")
			body.cards[i] = c
		end
		return body.cards[i]
	end
	-- what goes after the text
	body.pics = UI.Text(s.body, "It has pictures too. They are on the forum.", { size = 12, color = "sub", width = W - 8, lines = 2 })
	body.copy = UI.Button(s.body, { text = "Copy link", style = "soft", width = W, onClick = function()
		body.copy:Hide()
		body.link:Show()
		body.link:SetText(body.p.url)
		s:Layout()
		s:ScrollTo(1e6)
		body.link:SetFocus()
		body.link:HighlightText()
		body.hint:Show()
		s:Layout()
	end })
	body.link = UI.Input(s.body, { hint = "", width = W, onChange = function(t) if body.p and body.link:IsShown() and t ~= body.p.url then body.link:SetText(body.p.url) body.link:HighlightText() end end })
	body.hint = UI.Text(s.body, "Press Ctrl+C, then paste it in your browser.", { size = 12, color = "sub", width = W - 8, lines = 2 })
	local over = CreateFrame("Frame", nil, s.body) -- headings and paragraphs are words on the page itself: they go over the card
	over:SetAllPoints(s.body)
	over:SetFrameLevel(s.body:GetFrameLevel() + 3)
	local pool = { c = {}, h = {}, p = {}, l = {}, b = {}, q = {}, r = {} }
	local STYLE = { c = { size = 16, weight = "bold" }, h = { size = 16, weight = "bold" }, p = { size = 14 }, l = { size = 14 }, b = { size = 14, weight = "bold" }, q = { size = 13, color = "sub" } }
	local function piece(k, i)
		local f = pool[k][i]
		if f then return f end
		if k == "r" or k == "q" or k == "l" or k == "b" or k == "c" then
			f = CreateFrame("Frame", nil, s.body)
			f:SetSize(W - 32, 1)
		end
		if k == "r" or k == "q" then
			local t = f:CreateTexture(nil, "ARTWORK")
			t:SetTexture("Interface\\Buttons\\WHITE8X8")
			UI.Paint(t, "SetVertexColor", k == "q" and "faint" or "line")
			t:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
			t:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0)
			t:SetWidth(k == "q" and 2 or W - 32)
		end
		if k == "l" then
			f.dot = CreateFrame("Frame", nil, f)
			f.dot:SetSize(5, 5)
			UI.Box(f.dot, 2.5, "sub")
			f.dot:SetPoint("TOPLEFT", f, "TOPLEFT", 2, -7)
		end
		if k == "c" then -- a class
			f.icon = UI.Picture(f, 28)
			f.icon:SetPoint("LEFT", f, "LEFT", 0, 0)
		end
		if STYLE[k] then
			local o = STYLE[k]
			local t = UI.Text(f or over, "", { size = o.size, weight = o.weight, color = o.color, width = W - 32, lines = 60 })
			if t.SetSpacing then t:SetSpacing(2) end
			if f and k == "c" then f.t = t t:SetPoint("LEFT", f, "LEFT", 38, 0) elseif f then f.t = t t:SetPoint("TOPLEFT", f, "TOPLEFT", k == "l" and 16 or k == "b" and 0 or 12, 0) else f = t end
		end
		if f.SetFrameLevel then f:SetFrameLevel(s.body:GetFrameLevel() + 3) end
		pool[k][i] = f
		return f
	end
	function body:Draw(p)
		self.p = p
		self.title:SetText(p.name)
		self.tile:SetGlyph(GLYPH[p.kind] or "news")
		self.by:SetText(p.by .. (p.role and p.role ~= "" and p.role ~= p.by and ", " .. p.role or ""))
		self.sub:SetText(date("%B %d, %Y, ", p.t):gsub(" 0", " ") .. date("%I:%M %p", p.t):gsub("^0", ""))
		for i = #s.items, self.fixed + 1, -1 do s.items[i] = nil end
		for _, l in pairs(pool) do for _, f in ipairs(l) do f:Hide() end end
		for _, c in ipairs(self.cards) do c:Hide() end
		local used, target, cards, open = {}, {}, 0, nil -- each part under its own heading lies on its own card. open: the first piece of the one that is on
		local before, last
		local function close()
			if not open then return end
			cards = cards + 1
			local c = card(cards)
			c:SetPoint("TOP", open, "TOP", 0, 16)
			c:SetPoint("BOTTOM", last, "BOTTOM", 0, -16)
			c:SetPoint("LEFT", s.body, "LEFT", X, 0)
			c:SetPoint("RIGHT", s.body, "RIGHT", -X, 0)
			c:Show()
			open = nil
		end
		for i, b in ipairs(p.body) do
			local c = classOf(b)
			local k = c and "c" or b.k == "l" and b.b and "b" or b.k ~= "c" and pool[b.k] and b.k or "p" -- (b: a bold point, that others hang on)
			used[k] = (used[k] or 0) + 1
			local f = piece(k, used[k])
			local left = 16
			if b.k == "h" then close() end
			local t = f.t or f
			if k == "l" or k == "b" then
				local deep = math.max(1, math.min(5, tonumber(b.n) or 1)) - 1
				left = 16 + deep * 14
				t:SetWidth(W - 32 - deep * 14 - (k == "l" and 16 or 0))
				UI.Paint(t, "SetTextColor", b.i and "sub" or "text")
			elseif k == "c" then
				UI.Paint(t, "SetTextColor", UI.ClassColor(c))
				f.icon:SetFile(UI.ClassIcon(c))
				target[c] = target[c] or f
			elseif k == "q" then t:SetWidth(W - 44)
						elseif k == "p" then UI.Paint(t, "SetTextColor", b.i and "sub" or "text") end
			if t.SetText and b.t then t:SetText(b.t) end
			if f.t then f:SetSize(W - left - 16, k == "c" and 28 or f.t:GetStringHeight()) end
			f:Show()
			local gap = not open and (i == 1 and 30 or 44) or k == "c" and (before == "h" and 12 or 20) or k == "r" and 16 or k == "b" and before ~= "b" and before ~= "h" and before ~= "c" and 14 or (k == "l" or k == "b") and (before == "l" or before == "b") and 7 or k == "q" and before == "q" and 0 or 10
			s.items[#s.items + 1] = { w = f, gap = gap, left = X + left }
			open, before, last = open or f, k, f
		end
		close()
		local list = classes(p)
		self.jump:SetShown(#list > 1)
		local each = math.min(42, (W - 24) / math.max(1, #list))
		for i = 1, math.max(#list, #self.chips) do
			local b = self.chips[i]
			if list[i] and not b then
				b = CreateFrame("Button", nil, self.jump)
				b:SetSize(32, 32)
				b.icon = UI.Picture(b, 32)
				b.icon:SetPoint("CENTER")
				b.ring = CreateFrame("Frame", nil, b) -- the player's own
				b.ring:SetPoint("TOPLEFT", -3, 3)
				b.ring:SetPoint("BOTTOMRIGHT", 3, -3)
				UI.Ring(b.ring, 11)
				b:SetScript("OnClick", function(self)
					app:PlaySound("tap")
					s:ScrollTo((s.body:GetTop() or 0) - (body.target[self.class]:GetTop() or 0) - 14)
				end)
				self.chips[i] = b
			end
			if b then b:SetShown(list[i] ~= nil) end
			if list[i] then
				b.class = list[i][1]
				b.icon:SetFile(UI.ClassIcon(b.class))
				b.ring:SetShown(b.class == class())
				b:SetPoint("CENTER", self.jump, "LEFT", 14 + (i - .5) * each, 0)
			end
		end
		self.target = target
		local function tail(w, gap, left, on) w:SetShown(on) s.items[#s.items + 1] = { w = w, gap = gap, left = left } end
		tail(self.copy, 30, X, true)
		tail(self.link, 30, X, false)
		tail(self.hint, 8, X + 4, false)
		tail(self.pics, 12, X + 4, p.pics or false)
		s:Layout()
	end
end, onShow = function(body, id)
	local p = B.by[id] or body.p
	if not p then return app:Back() end
	local new = p ~= body.p
	body:SetTitle(NAME[p.kind] or "Blue Posts")
	body:Draw(p)
	if new then body.scroll:ScrollTo(0, true) end
	read(p)
end })

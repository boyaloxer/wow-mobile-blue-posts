-- Copyright (C) 2026 boyaloxer
-- SPDX-License-Identifier: GPL-2.0-only
-- Blue Posts: what Blizzard writes on its forum. The Charging Dock brings it, in the addon WoWMobile_BluePostsData:
-- WoWMobile_BluePostsData = { v = 1, at = time, posts = { the newest first: { id, title, by, role, kind = "hotfix"|"post"|"news"|"reply", t, url, sum, pics,
--   body = { { k = "h" heading | "p" text | "l" point of a list (n: how deep) | "q" quote | "r" a line across, t = text, b = all bold, i = all slanted }, ... } }, ... } }
-- WoWMobile_BluePostsNew1 to 3 hold the newest dozen in the same form. The game reads an addon's file when it loads it, and only once: so each of
-- them can bring in, one time, what came since the last /reload.
local UI = WoWMobile.UI
local X, SLOTS = 16, 3
local app = WoWMobile:RegisterApp({ id = "blueposts", name = "Blue Posts", icon = "Interface\\AddOns\\WoWMobile_BluePosts\\icon", mark = "Interface\\AddOns\\WoWMobile_BluePosts\\mark", marks = true, color = { .184, .345, .588 }, version = "0.2", author = "WoW Mobile", tablet = true })
local B = { posts = {}, by = {}, at = 0, slot = 0 }
app.blue = B

---------------------------------------------------------------------------
-- The posts
---------------------------------------------------------------------------
local function load(name)
	local f = C_AddOns and C_AddOns.LoadAddOn or LoadAddOn
	if f then pcall(f, name) end
	local D = rawget(_G, name)
	return type(D) == "table" and D.v == 1 and type(D.posts) == "table" and D or nil
end
-- takes in what a file has. How many of them are new here, and the newest of those
local function take(D)
	if not D then return 0 end
	B.real = true
	B.at = math.max(B.at, tonumber(D.at) or 0)
	local n, first = 0, nil
	for _, p in ipairs(D.posts) do
		if type(p) == "table" and p.id and p.title and type(p.body) == "table" then
			p.t = tonumber(p.t) or 0
			p.name = p.title -- without "WoW: Forever" in front: here it is all about that
			local rest = tostring(p.title):match("^T?h?e? ?WoW:? Forever:? (%u.+)$") or tostring(p.title):match("^T?h?e? ?World of Warcraft: Forever:? (%u.+)$")
			if rest and #rest > 6 then p.name = rest end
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
-- where a post has something for that class: the number of its line
local function mine(p)
	local c = class()
	if not c then return end
	for i, b in ipairs(p.body) do
		if (b.k == "h" or b.k == "l" and b.b) and b.t and (b.t == c or b.t == c .. "s" or b.t == c .. ":") then return i, c end
	end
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

local function redraw()
	local n = app:CurrentScreen()
	local p = n and app.screens[n]
	if n == "main" and p and p.def.onShow then p.def.onShow(p.body) end
end
-- the next of the files that weren't read yet. nil: there is none left
local function more(quiet)
	if B.slot >= SLOTS then return end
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
local LOOK = { 20 * 60, 60 * 60, 150 * 60 } -- when it looks by itself, after a /reload

app.onInit = function()
	local db = app.db
	if type(db.read) ~= "table" then db.read = {} end
	local first = db.since == nil
	db.since = tonumber(db.since) or time() - 2 * 86400 -- on the first day only the last two days are new
	for id, t in pairs(db.read) do if type(t) ~= "number" or time() - t > 90 * 86400 then db.read[id] = nil end end
	if B.real then return badge() end -- (switched off and on)
	take(load("WoWMobile_BluePostsData"))
	B.start = GetTime()
	badge()
	local n, last = 0, tonumber(db.last) or 0
	for _, p in ipairs(B.posts) do if p.t > last and unread(p) then n = n + 1 end end
	local top = B.posts[1]
	if top then
		if not first and n > 0 then app:Notify({ title = n == 1 and "New blue post" or n .. " new blue posts", text = top.name, screen = n == 1 and "post" or "main", arg = n == 1 and top.id or nil }) end
		db.last = math.max(last, top.t)
	end
	app:Every(30, function()
		local due = LOOK[B.slot + 1]
		if due and GetTime() - B.start >= due and not InCombatLockdown() then more() end
	end)
end

---------------------------------------------------------------------------
-- The list
---------------------------------------------------------------------------
local KINDS = { { "all", "All" }, { "hotfix", "Hotfixes" }, { "post", "News" }, { "reply", "Replies" } }
local NAME = { hotfix = "Hotfixes", post = "News", news = "News", reply = "Reply" }
local function shows(p, k) return k == "all" or p.kind == k or k == "post" and p.kind == "news" end

local function reload()
	if InCombatLockdown() then return app:Alert({ title = "You're in a fight", text = "Update again when it's over." }) end
	app:Alert({ title = "Update blue posts?", text = "Your screen reloads for a moment, and you come back here with the newest posts.",
		buttons = { { "Not now" }, { "Update", function() if C_UI and C_UI.Reload then C_UI.Reload() else ReloadUI() end end, primary = true } } })
end

local function row(parent, W)
	local r = CreateFrame("Button", nil, parent)
	r:SetSize(W, 60)
	r.line = CreateFrame("Frame", nil, r)
	r.line:SetHeight(1)
	r.line:SetPoint("TOPLEFT", r, "TOPLEFT", 16, 0)
	r.line:SetPoint("TOPRIGHT", r, "TOPRIGHT", -16, 0)
	local t = r.line:CreateTexture(nil, "ARTWORK")
	t:SetTexture("Interface\\Buttons\\WHITE8X8")
	t:SetAllPoints(r.line)
	UI.Paint(t, "SetVertexColor", "line")
	r.over = CreateFrame("Frame", nil, r)
	r.over:SetPoint("TOPLEFT", 5, -5)
	r.over:SetPoint("BOTTOMRIGHT", -5, 5)
	UI.Box(r.over, 15, "raised")
	r.over:Hide()
	local top = CreateFrame("Frame", nil, r) -- the words, over the light that shows where the pointer is
	top:SetAllPoints(r)
	top:SetFrameLevel(r:GetFrameLevel() + 3)
	r.title = UI.Text(top, "", { size = 15, weight = "medium", width = W - 58, lines = 3 })
	r.title:SetPoint("TOPLEFT", r, "TOPLEFT", 16, -13)
	r.sub = UI.Text(top, "", { size = 12, color = "sub" })
	r.sub:SetPoint("TOPLEFT", r.title, "BOTTOMLEFT", 0, -5)
	r.mine = UI.Text(top, "", { size = 12, weight = "medium", color = "accent", justify = "RIGHT" })
	r.mine:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", -16, 13)
	r.dot = UI.Text(top, "\226\128\162", { size = 24, weight = "bold", color = "accent", justify = "RIGHT" }) -- a round dot: not read yet
	r.dot:SetPoint("RIGHT", r, "TOPRIGHT", -15, -22)
	r:RegisterForClicks("LeftButtonUp")
	r:SetScript("OnClick", function(self) app:PlaySound("tap") app:Open("post", self.p.id) end)
	r:SetScript("OnEnter", function(self) self.over:Show() end)
	r:SetScript("OnLeave", function(self) self.over:Hide() end)
	function r:Set(p, first)
		self.p = p
		local new = unread(p)
		self.title:SetWidth(W - (new and 58 or 32))
		self.title:SetText(p.name)
		self.sub:SetText(p.by .. ", " .. ago(p.t))
		self.dot:SetShown(new)
		local at, c = mine(p)
		self.mine:SetText(at and c or "")
		UI.Paint(self.title, "SetTextColor", new and "text" or "sub")
		self.line:SetShown(not first)
		self:SetHeight(13 + self.title:GetStringHeight() + 5 + self.sub:GetStringHeight() + 13)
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
		if n == 0 and time() - B.at > 4000 then return reload() end -- that file is an old one: the dock writes at least once an hour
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
	body.none = s:Add(CreateFrame("Frame", nil, s.body), 14, X)
	body.none:SetSize(W, 10)
	UI.Box(body.none, 20, "surface")
	body.none.t = UI.Text(body.none, "", { size = 14, color = "sub", width = W - 32, lines = 6 })
	body.none.t:SetPoint("TOPLEFT", body.none, "TOPLEFT", 16, -16)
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
				r = row(s.body, W)
				r:SetFrameLevel(self.card:GetFrameLevel() + 3)
				table.insert(s.items, 3 + i, { w = r, gap = i == 1 and 10 or 0, left = X })
				self.rows[i] = r
			end
			r:SetShown(i <= n)
			if i <= n then r:Set(l[i], i == 1) end
		end
		self.card:SetShown(n > 0)
		if n > 0 then
			self.card:SetPoint("TOPLEFT", self.rows[1], "TOPLEFT", 0, 0)
			self.card:SetPoint("BOTTOMRIGHT", self.rows[n], "BOTTOMRIGHT", 0, 0)
		end
		self.none:SetShown(n == 0)
		self.none.t:SetText(not B.real and "Nothing here yet. The Charging Dock on your computer brings the posts. Open it, wait a moment, then type /reload." or "Nothing of this kind lately.")
		self.none:SetHeight(self.none.t:GetStringHeight() + 32)
		self.more:SetShown(#l > n)
		local new = false
		for _, p in ipairs(B.posts) do new = new or unread(p) end
		self.all:SetShown(new and n > 0)
		self.note:SetShown(B.real or false)
		self.note:SetText("From Blizzard's forum, checked " .. ago(B.at) .. ".")
		self.up:SetShown(B.real or false)
		s:Layout()
	end
end, onShow = function(body) body:Draw() end })

---------------------------------------------------------------------------
-- One post
---------------------------------------------------------------------------
app:AddScreen("post", { title = "Blue Posts", keep = function(id) return id end, restore = function(id) return B.by[id] and id or nil end, build = function(body)
	local W = body:GetWidth() - 2 * X
	local s = UI.Scroll(body)
	body.scroll = s
	body.title = s:Add(UI.Text(s.body, "", { size = 20, weight = "bold", width = W - 8, lines = 6 }), 6, X + 4)
	body.sub = s:Add(UI.Text(s.body, "", { size = 13, color = "sub", width = W - 8, lines = 2 }), 6, X + 4)
	body.jump = s:Add(UI.Button(s.body, { text = "", width = W, onClick = function() if body.goal then s:ScrollTo(body.goal()) end end }), 14, X)
	body.fixed = #s.items
	body.card = CreateFrame("Frame", nil, s.body)
	body.card:SetFrameLevel(s.body:GetFrameLevel())
	UI.Box(body.card, 20, "surface")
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
	over:SetFrameLevel(body.card:GetFrameLevel() + 3)
	local pool = { h = {}, p = {}, l = {}, b = {}, q = {}, r = {} }
	local STYLE = { h = { size = 16, weight = "bold" }, p = { size = 14 }, l = { size = 14 }, b = { size = 14, weight = "bold" }, q = { size = 13, color = "sub" } }
	local function piece(k, i)
		local f = pool[k][i]
		if f then return f end
		if k == "r" or k == "q" or k == "l" or k == "b" then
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
		if STYLE[k] then
			local o = STYLE[k]
			local t = UI.Text(f or over, "", { size = o.size, weight = o.weight, color = o.color, width = W - 32, lines = 60 })
			if t.SetSpacing then t:SetSpacing(2) end
			if f then f.t = t t:SetPoint("TOPLEFT", f, "TOPLEFT", k == "l" and 16 or k == "b" and 0 or 12, 0) else f = t end
		end
		if f.SetFrameLevel then f:SetFrameLevel(body.card:GetFrameLevel() + 3) end
		pool[k][i] = f
		return f
	end
	function body:Draw(p)
		self.p = p
		self.title:SetText(p.name)
		local role = p.role and p.role ~= "" and ", " .. p.role or ""
		self.sub:SetText(p.by .. role .. "\n" .. date("%B %d, %Y, ", p.t):gsub(" 0", " ") .. date("%I:%M %p", p.t):gsub("^0", ""))
		for i = #s.items, self.fixed + 1, -1 do s.items[i] = nil end
		for _, l in pairs(pool) do for _, f in ipairs(l) do f:Hide() end end
		local used, first, target = {}, nil, nil
		local at, c = mine(p)
		local before
		for i, b in ipairs(p.body) do
			local k = b.k == "l" and b.b and "b" or pool[b.k] and b.k or "p" -- (b: a bold point, that others hang on)
			used[k] = (used[k] or 0) + 1
			local f = piece(k, used[k])
			local own, left = i == at, 16
			local t = f.t or f
			if k == "l" or k == "b" then
				local deep = math.max(1, math.min(5, tonumber(b.n) or 1)) - 1
				left = 16 + deep * 14
				t:SetWidth(W - 32 - deep * 14 - (k == "l" and 16 or 0))
				UI.Paint(t, "SetTextColor", own and "accent" or b.i and "sub" or "text")
			elseif k == "q" then t:SetWidth(W - 44)
			elseif k == "h" then UI.Paint(t, "SetTextColor", own and "accent" or "text")
			elseif k == "p" then UI.Paint(t, "SetTextColor", b.i and "sub" or "text") end
			if t.SetText and b.t then t:SetText(b.t) end
			if f.t then f:SetSize(W - left - 16, f.t:GetStringHeight()) end
			f:Show()
			local gap = i == 1 and 30 or k == "h" and 22 or k == "r" and 16 or k == "b" and before ~= "b" and before ~= "h" and 14 or (k == "l" or k == "b") and (before == "l" or before == "b") and 7 or k == "q" and before == "q" and 0 or 10
			s.items[#s.items + 1] = { w = f, gap = gap, left = X + left }
			first = first or f
			before = k
			if own then target = f end
		end
		self.jump:SetShown(target ~= nil and at > 4)
		self.jump.label:SetText("Go to " .. (c or ""))
		local last = s.items[#s.items].w
		self.card:SetShown(first ~= nil)
		self.goal = function() return (s.body:GetTop() or 0) - (target:GetTop() or 0) - 14 end
		local function tail(w, gap, left, on) w:SetShown(on) s.items[#s.items + 1] = { w = w, gap = gap, left = left } end
		tail(self.copy, 30, X, true)
		tail(self.link, 30, X, false)
		tail(self.hint, 8, X + 4, false)
		tail(self.pics, 12, X + 4, p.pics or false)
		s:Layout()
		if first then
			self.card:SetPoint("TOP", first, "TOP", 0, 16)
			self.card:SetPoint("BOTTOM", last, "BOTTOM", 0, -16)
			self.card:SetPoint("LEFT", s.body, "LEFT", X, 0)
			self.card:SetPoint("RIGHT", s.body, "RIGHT", -X, 0)
		end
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

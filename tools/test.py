# Copyright (C) 2026 boyaloxer
# SPDX-License-Identifier: GPL-2.0-only
"""Checks of Blue Posts, in the phone's simulated WoW. python3 tools/test.py [folder]: with a folder, screenshots go there.
It needs the phone's repository (wow-mobile) beside this one, or its place in WOWMOBILE."""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(HERE)
PHONE = os.environ.get("WOWMOBILE") or os.path.join(ROOT, "..", "wow-mobile")
sys.path.insert(0, os.path.join(PHONE, "tools", "sim"))
import sim
from sim import Sim
sim.PLACES.update({"WoWMobile_BluePosts": ROOT})
OUT = sys.argv[1] if len(sys.argv) > 1 else None; done = 0; CUT = set()
def shot(s, n):
    for w in s.lua.eval("(function() local o={} for _,f in ipairs(SIM.all) do if f:IsVisible() then for _,r in ipairs(f.regions) do if r.kind=='FontString' and r.shown then r.cut=nil r:Lines() if r.cut and not r.gist then o[#o+1]=r.text end end end end end return o end)()").values(): CUT.add((n, w))
    if OUT: s.shot(n, OUT)
def check(s, what, code=None):
    global done
    if code is not None: assert s.lua.eval(code), f"FAILED: {what}   ({code})\n" + "\n".join(s.errors())
    assert not s.errors(), f"FAILED: {what}: Lua errors\n" + "\n".join(s.errors())
    done += 1; print("ok  ", what)
AD = ("WoWMobile", "WoWMobile_BluePosts")
ON = "WoWMobileDB={phone={welcomed=true,logins=9}%s} "
GO = "SIM.go(7) P.Phone.OpenApp('blueposts') SIM.go(1) A=P.apps.blueposts B=A.blue M=function() return A.screens.main.body end Q=function() return A.screens.post.body end "
# invented, in the shape of the real thing
LOAD = "LOADS={} C_AddOns={LoadAddOn=function(n) LOADS[n]=(LOADS[n] or 0)+1 local k=n:match('^WoWMobile_BluePostsNew(%d+)$') if k and NEW and NEW[tonumber(k)] then _G[n]=NEW[tonumber(k)]() end return true end} UnitClass=function() return 'Schurke','ROGUE' end "
BODY = """{{k='p',t='Here are the changes of today. They are live on every realm after the next restart.'},{k='h',t='Classes'},{k='l',n=1,b=true,t='Mage'},{k='l',n=2,t='Frostbolt now looks a little colder than before.'},{k='l',n=2,i=true,t="Developers' note: we like it cold, and we want to see how this plays out before we do more of it."},
 {k='l',n=1,b=true,t='Rogue'},{k='l',n=2,t='Stealth is quieter.'},{k='l',n=2,t='Fixed an issue where Vanish could be seen by people standing very close behind you in the rain.'},{k='l',n=3,t='This includes puddles.'},{k='h',t='Dungeons'},{k='l',n=1,t='The door in the deep hall opens again.'},{k='r'},{k='q',t='Will it stay open?'},{k='p',t='Yes. We hope || so.'}}"""
def P(i, title, kind, age, body="{{k='p',t='Something short that they wrote.'}}", by="Bluebell", more=""): return f"{{id='{i}',title='{title}',by='{by}',role='Community Manager',kind='{kind}',t=time()-{age},url='https://us.forums.blizzard.com/en/wow/t/{i.replace(':', '/')}',sum='x',body={body}{more}}}"
POSTS = [P("10:3", "Game Hotfixes - December 18, 2026", "hotfix", 1500, BODY, more=",pics=true"), P("20:1", "A Letter From the People Who Make the Game, and It Has a Long Title", "post", 7300), P("30:7", "Why is the sky so blue in the north?", "reply", 90000), P("https://news.blizzard.com/en-us/article/1/x", "A Big Day", "news", 200000, by="Blizzard")] + [P(f"{50 + i}:1", f"Older news {i}", "post", 400000 + i * 86400) for i in range(30)]
DATA = "WoWMobile_BluePostsData={v=1,at=time()-300,posts={" + ",".join(POSTS) + "}} "

s = Sim(saved=ON % "" + LOAD, addons=AD); s.do(GO); check(s, "with nothing from the dock it says what to do", "SIM.find('Nothing here yet') and SIM.find('The Charging Dock on your computer brings the posts. Open it, wait a moment, then type /reload.') and not M().up:IsShown() and A.badge==0"); shot(s, "0-empty")
s = Sim(saved=ON % "" + LOAD + DATA, addons=AD); s.do("SIM.go(7) A=P.apps.blueposts"); check(s, "the first time: the last two days are new, and no notification for them", "A.badge==3 and #P.notes==0"); s.do(GO)
check(s, "the newest first", "M().rows[1].title.text=='December 18 hotfixes' and M().rows[1].time.text=='25 min' and M().rows[3].sub.text=='Bluebell' and M().rows[3].time.text=='1 d' and M().rows[1].dot:IsShown() and not M().rows[4].dot:IsShown()")
check(s, "it shows which classes it is about, your own first in any language", "#M().rows[1].p.classes==2 and M().rows[1].p.classes[1][1]=='Rogue' and M().rows[1].faces:IsShown() and not M().rows[2].faces:IsShown()"); shot(s, "1-list")
check(s, "twenty, then more", "M().rows[20]:IsShown() and not M().rows[21]"); s.do("SIM.press('Show more') SIM.go(.3)"); check(s, "more", "M().rows[34]:IsShown() and not M().more:IsShown()")
s.do("SIM.press('Hotfixes') SIM.go(.3)"); check(s, "only hotfixes", "M().rows[1]:IsShown() and not M().rows[2]:IsShown()"); s.do("SIM.press('Replies') SIM.go(.3)"); check(s, "only replies", "M().rows[1].p.id=='30:7' and not M().rows[2]:IsShown()"); shot(s, "2-replies")
s.do("SIM.press('News') SIM.go(.3)"); check(s, "their news pages are news as well", "M().rows[2].p.kind=='news'"); s.do("SIM.press('All') SIM.go(.3)")
s.do("SIM.press('December 18 hotfixes') SIM.go(1)"); check(s, "a post, all of it", "A:CurrentScreen()=='post' and SIM.find('Stealth is quieter.') and SIM.find('Will it stay open?') and SIM.find('This includes puddles.')"); shot(s, "3-post")
check(s, "now it is read", "A.badge==2"); s.do("SIM.click(Q().chips[1]) SIM.go(1)"); check(s, "to your class with one click", "Q().scroll.at>40"); shot(s, "4-rogue")
s.do("Q().scroll:ScrollTo(1e6,true) SIM.go(.2)"); shot(s, "5-end"); s.do("SIM.press('Copy link') SIM.go(.6)"); check(s, "the link, ready to copy", "Q().link:IsShown() and Q().link:GetText()=='https://us.forums.blizzard.com/en/wow/t/10/3' and SIM.find('Press Ctrl+C, then paste it in your browser.')"); shot(s, "6-link")
s.do("Q().link:SetText('x') SIM.go(.1)"); check(s, "typing can't spoil it", "Q().link:GetText():find('^https')~=nil")
s.do("A:Back() SIM.go(1) SIM.press('Why is the sky so blue in the north?') SIM.go(1)"); check(s, "another one starts at its top, without the button for a class", "Q().scroll.at==0 and not Q().jump:IsShown() and not Q().link:IsShown() and Q().copy:IsShown() and not SIM.find('Stealth is quieter.')"); shot(s, "7-short")
s.do("A:Back() SIM.go(1) SIM.press('Mark all as read') SIM.go(.2)"); check(s, "all read", "A.badge==0 and not M().all:IsShown()")
# what comes in while you play
FRESH = "NEW={function() return {v=1,at=time(),posts={%s}} end,function() return {v=1,at=time(),posts={%s}} end} " % (P("10:4", "Game Hotfixes - December 19, 2026", "hotfix", 60), P("10:4", "Game Hotfixes - December 19, 2026", "hotfix", 60, "{{k='p',t='Changed since.'}}"))
N = "WoWMobile_BluePostsNew"; TWENTY = "C_AddOns.DoesAddOnExist=function(n) return (tonumber(n:match('%d+$')) or 0)<=20 end "
s = Sim(saved=ON % "" + LOAD + DATA + FRESH + TWENTY, addons=AD); s.do(GO); check(s, "opening it brings in what is new since the last /reload", f"LOADS.{N}1==1 and not LOADS.{N}2 and M().rows[1].p.id=='10:4' and SIM.find('From Blizzard\\'s forum, checked a minute ago.') and not P.notes[1]"); shot(s, "8-new")
s.do("A:Open('post','20:1') SIM.go(1) A:Back() SIM.go(1)"); check(s, "coming back a moment later doesn't use up another", f"not LOADS.{N}2")
s.do("SIM.press('Update') SIM.go(.5)"); check(s, "Update takes the next file: they changed it", f"LOADS.{N}2==1 and M().up.label.text=='Up to date' and B.by['10:4'].body[1].t=='Changed since.' and #B.posts==35 and not SIM.reloaded"); shot(s, "8b-uptodate"); s.do("SIM.go(4)"); check(s, "then the button is itself again", "M().up.label.text=='Update'")
s = Sim(saved=ON % "" + LOAD + DATA + FRESH + TWENTY, addons=AD); s.do("SIM.go(300)"); check(s, "closed: it doesn't look too early", f"not LOADS.{N}1"); s.do("SIM.go(400)"); check(s, "after ten minutes it does, and tells", f"LOADS.{N}1==1 and P.notes[1].text=='December 19 hotfixes'")
s.do("SIM.go(4*3600+120)"); check(s, "some are kept for opening it", f"LOADS.{N}14==1 and not LOADS.{N}15"); s.do("P.apps.blueposts.blue.at=time()-9000 "+GO); check(s, "and one goes for that", f"LOADS.{N}15==1 and not LOADS.{N}16")
s.do("SIM.press('Update') SIM.go(.5)"); check(s, "the dock doesn't run any more: it says so", "SIM.find('Nothing newer') and not SIM.reloaded"); s.do("SIM.press('OK') SIM.go(.5) B.slot=20 SIM.press('Update') SIM.go(.5)"); check(s, "when none is left it asks for a /reload", "SIM.find('Update blue posts?') and not SIM.reloaded"); shot(s, "9-reload"); s.do("SIM.press('Not now') SIM.go(.5) SIM.combat=true SIM.press('Update') SIM.go(.5)"); check(s, "not in a fight", "SIM.find(\"You're in a fight\")")
s = Sim(saved=ON % "" + LOAD + DATA + FRESH + TWENTY.replace("20", "3"), addons=AD); s.do(GO); check(s, "an older dock, with three: one for opening it", f"LOADS.{N}1==1 and B.slots==3"); s.do("SIM.go(9000)"); check(s, "the others last a while", f"LOADS.{N}2==1 and LOADS.{N}3==1")
s = Sim(saved=ON % "" + LOAD + DATA + FRESH + TWENTY.replace("20", "0"), addons=AD); s.do(GO); check(s, "with none of those files everything is there", f"not LOADS.{N}1 and M().rows[1]:IsShown()"); s.do("SIM.go(9000)"); check(s, "and it never looks for one", f"not LOADS.{N}1"); s.do("SIM.press('Update') SIM.go(.5)"); check(s, "Update asks for a /reload", "SIM.find('Update blue posts?') and not SIM.reloaded")
s = Sim(saved=ON % "" + LOAD + DATA + "WoWMobile_BluePostsData_At=time() ", addons=AD); s.do(GO); check(s, "looked just now, nothing new since: that is what it says", f"not LOADS.{N}1 and SIM.find('From Blizzard\\'s forum, checked a minute ago.')")
s = Sim(saved=ON % ",apps={blueposts={since=time()-9e6,last=time()-100000,read={['20:1']=1,['old']=time()-9e6}}}" + LOAD + DATA, addons=AD); s.do("SIM.go(7) A=P.apps.blueposts"); check(s, "at login it says what came since the last time", "P.notes[1].title=='New blue post' or P.notes[1].title:find('new blue posts')"); check(s, "what was read long ago is forgotten", "A.db.read.old==nil")
s.do("P.Set('theme','light') " + GO + "SIM.press('December 18 hotfixes') SIM.go(1)"); check(s, "in the light theme"); shot(s, "a-light")
r = Sim(saved=ON % "" + LOAD + DATA + "", addons=AD); r.do("SIM.go(7) P.Set('model','folio') SIM.go(.5) " + GO); check(r, "on a tablet", "M():GetWidth()>569"); shot(r, "b-tablet"); r.do("SIM.press('December 18 hotfixes') SIM.go(1)"); check(r, "a post there"); shot(r, "c-tablet-post")
for what, x in (("an older or newer kind of file is left alone", "WoWMobile_BluePostsData={v=2,posts={}} "), ("one that isn't a table", "WoWMobile_BluePostsData=5 "), ("and broken posts", "WoWMobile_BluePostsData={v=1,posts={{id='x'},5,{id='y',title='t',by='b',body={}},{id='z',title='t',by='b',t='q',url='u',body={{k='??',t='odd'}}}}} ")):
    s = Sim(saved=ON % "" + LOAD + x, addons=AD); s.do(GO); check(s, what)
s.do("A:Open('post','y') SIM.go(1) A:Back() SIM.go(1) A:Open('post','z') SIM.go(1)"); check(s, "even opened", "SIM.find('odd')"); s.do("A:Open('post','gone') SIM.go(1)"); check(s, "one that is gone")
if CUT: print("cut off:", sorted(CUT))
print(done, "checks passed")

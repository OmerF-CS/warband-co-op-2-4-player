-- Teste do mapa sem o jogo: carrega o lua/main.lua de verdade com um "game" de mentira (grupos numa tabela) e roda ticks.
--   (dentro de uma COPIA da pasta lua)   lua5.1 teste_mapa.lua <papel> <pid>
local papel, pid = arg[1], arg[2]
local agora, P, prox = 1000, {}, 700
local function W(n, t) local f = assert(io.open(n, "wb")); f:write(t); f:close() end
vector3 = { new = function(t) return t end }
function getTime() return agora end
local C = { p_main_party = 0, p_town_1 = 1, p_salt_mine = 130, pt_looters = 6, trp_looter = 20, trp_player = 0, fac_neutral = 0, fac_player_faction = 1,
  fac_player_supporters_faction = 14, fac_coop_outro_reino = 40, trp_coop_outro_jogador = 900, fac_kingdom_1 = 15, fac_kingdom_2 = 16, fac_kingdoms_end = 21, ai_bhvr_hold = 0 }
local nc = 300
setmetatable(C, { __index = function(t, k) if k:match("^skl_") or k:match("^ca_") or k:match("^wpt_") or k:match("^icon_") then nc = nc + 1; rawset(t, k, nc); return nc end end })
local function novo(id, nome) P[id] = { nome = nome or "g", slot = {}, x = 50, y = 50, n = 1, fac = 0 }; return P[id] end
novo(0, "Eu"); for i = 1, 10 do novo(i, "Cidade" .. i) end
P[0].slot[907] = 77
local rel = {}
game = { const = C, pos0 = { o = { x = 0, y = 0 } }, pos = { new = function(t) return t end }, reg0 = 0 }
local G = {}
function G.party_is_active(id) return P[id] ~= nil end
function G.party_get_slot(_, id, s) return P[id].slot[s] or 0 end
function G.party_set_slot(id, s, v) P[id].slot[s] = v end
function G.troop_get_slot() return 0 end
local F = {}
function G.faction_get_slot(_, f, s) return F[f .. "." .. s] or (s == 11 and -1) or 0 end
function G.faction_set_slot(f, s, v) F[f .. "." .. s] = v end
function G.party_get_position(_, id) game.pos0 = { o = { x = P[id].x, y = P[id].y } } end
function G.party_set_position(id, p) P[id].x, P[id].y = p.o.x, p.o.y end
function G.spawn_around_party() prox = prox + 1; novo(prox, "Saqueadores"); game.reg0 = prox end
function G.remove_party(id) P[id] = nil end
function G.party_set_name(id, n) P[id].nome = n end
function G.str_store_party_name(_, id) game.s5 = P[id].nome end
function G.str_store_troop_name() game.s5 = "Eu" end
function G.str_store_faction_name() game.s5 = "F" end
function G.party_clear(id) P[id].n = 0 end
function G.party_add_members(id, _, n) P[id].n = P[id].n + n end
function G.party_get_num_companions(_, id) return P[id].n end
function G.party_get_num_companion_stacks() return 0 end
function G.party_get_num_prisoner_stacks() return 0 end
function G.party_get_battle_opponent() return -1 end
function G.party_get_attached_to() return -1 end
function G.party_get_template_id() return 6 end
function G.store_faction_of_party(_, id) return P[id].fac end
function G.party_set_faction(id, f) P[id].fac = f end
function G.store_relation(_, a, b) return rel[a .. "," .. b] or 0 end
function G.set_relation(a, b, v) rel[a .. "," .. b], rel[b .. "," .. a] = v, v end
function G.multiplayer_is_dedicated_server() return false end
function G.key_is_down() return false end
setmetatable(game, { __index = function(_, k) if k:match("^[sr]%w*%d+$") then return 0 end return G[k] or function() return 0 end end })
W("coop_perfil.txt", "versao=1\r\nid=5\r\nnome=Eu\r\norigem=x\r\nsexo=0\r\n")
assert(loadfile("main.lua"))()
local seq = 0
local function status(extra)
  W("coop_status.txt", "state=connected\r\nrole=" .. papel .. "\r\npeer=1\r\nbeat=" .. os.time() .. "\r\npid=" .. pid .. "\r\ndono=1\r\nsaves=1\r\n" .. (extra or "")) end
local function outro(x) seq = seq + 1
  W("coop_in.txt", seq .. "|pos|" .. x .. "|50.00|5|clk|1.0|0.5|andando|own|host|0|1|0|ban|3|nm|Outro|mid|77\r\n") end
local function img(p, x, extra) seq = seq + 1; W("coop_x_" .. p .. ".txt", seq .. "|pos|" .. x .. "|60.00|12|ban|4|nm|Jog" .. p .. "|mid|77|oc|0" .. (extra or "") .. "\r\n") end
local data = 100
local function anda(n) for _ = 1, n do agora = agora + 20; data = data + 0.001; if _ % 20 == 0 then status() end; game.OnWorldTrigger(data) end end
local function acha(nome) local L = {}; for id, p in pairs(P) do if p.nome == nome then L[#L + 1] = id end end; return L[1], #L end
local function ok(c, t) if not c then local f = io.open("coop_lua_log.txt"); print(f:read("*a"):sub(-3000)); error("FALHOU: " .. t, 0) end print("ok    " .. papel .. pid .. ": " .. t) end
status(); coop_tick(); anda(100); outro("55.00")
local a, b = 3, 4
if papel == "join" then if pid == "3" then a, b = 2, 4 elseif pid == "4" then a, b = 2, 3 end end
img(a, "60.00"); img(b, "61.00")
anda(1000)                                    -- 20 s
local ia, na = acha("Jog" .. a); local ib, nb = acha("Jog" .. b)
ok(na == 1 and nb == 1, "ve os outros dois, um grupo cada")
ok(select(2, acha("Outro")) == 1, "o outro jogador de sempre continua la")
ok(math.abs(P[ia].x - 60) < 0.1 and P[ia].n == 12 and P[ia].slot[909] == 7348, "posicao, tropas e marca de imagem")
img(a, "62.00"); anda(200); ok(math.abs(P[ia].x - 62) < 0.1, "acompanha o movimento")
local r, txt = coop_encontro(ia, -1); ok(r == 1 and txt:find("Jog" .. a, 1, true), "clicar nele so mostra um aviso")
local g = acha("Outro"); r, txt = coop_encontro(g, -1)
if papel == "join" and tonumber(pid) >= 3 then ok(r == 1 and txt:find("3 e 4", 1, true), "jogador 3/4 nao abre o menu com o host") else ok(r == 4, "host/jogador 2: menu normal entre os dois") end
W("coop_x_" .. a .. ".txt", ""); anda(50); ok(select(2, acha("Jog" .. a)) == 0 and select(2, acha("Jog" .. b)) == 1, "saiu: some do mapa")
if papel == "join" then
  local t = io.open("coop_out.txt"):read("*a")
  outro("55.00"); agora = agora + 60000; anda(1500)
  t = io.open("coop_out.txt"):read("*a")
  if tonumber(pid) >= 3 then ok(not t:find("|own|join|", 1, true), "host calado: jogador 3/4 nao assume o mundo") end
end
if papel == "host" then
  for id = 810, 814 do
    local group = novo(id, "Saqueadores")
    group.x, group.y = 63, 63
  end
  local hash = 59894    -- modelo 6, sem heroi, sem casa, faccao neutra
  W("coop_snap_in.txt", string.format("1|1|join|E|0|0|#810:%d$\r\n", hash))
  W("coop_x_event_3.txt", string.format("2|1|join|E|0|0|#811:%d$\r\n", hash))
  W("coop_x_event_4.txt", string.format("3|1|join|E|0|0|#812:%d", hash))
  anda(20)
  ok(P[810] == nil and P[811] == nil and P[812] ~= nil, "aplica avisos completos e espera a gravacao parcial")
  W("coop_x_event_4.txt", string.format("3|1|join|E|0|0|#812:%d,%d:%d$\r\n", hash, ib, hash))
  W("coop_x_event_3.txt", string.format("4|2|join|E|1|0|#813:%d$\r\n", hash))
  anda(20)
  ok(P[812] == nil and P[813] ~= nil and P[ib] ~= nil, "aplica o segundo aviso sem tirar grupo de outra epoca ou jogador")
  W("coop_x_event_3.txt", string.format("5|3|join|E|0|0|#814:%d$\r\n", hash + 1))
  anda(20)
  ok(P[814] ~= nil, "preserva um grupo com id igual e identidade diferente")
end
local log = io.open("coop_lua_log.txt"):read("*a")
ok(not log:find("erro no mapa", 1, true) and not log:find("3-4 jogadores: erro", 1, true), "sem erro no log")
